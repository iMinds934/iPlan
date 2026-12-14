//
//  CreatePlanView.swift
//  Step C – Schermata "Create your study plan!"
//
//  Flusso: compili il form → Continue → il planner calcola il piano →
//  ReviewPlanSheet lo mostra → Confirm salva materia e task su SwiftData.
//
//  Aggiornato allo step D: niente Cancel (si chiude trascinando giù lo sheet),
//  colori presi da SubjectPalette, niente ColorPicker.
//

import SwiftUI
import SwiftData
import PDFKit
import UniformTypeIdentifiers
import UIKit

struct CreatePlanView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var allSubjects: [Subject]

    // Campi del form
    @State private var name = ""
    @State private var examDate = Calendar.current.date(byAdding: .day, value: 21, to: Date.now.startOfDay) ?? Date.now
    @State private var source: StudySource = .pageCount
    @State private var pageCount: Int? = nil       // vuoto: si scrive il numero
    @State private var syllabusText = ""
    @State private var documentName: String?
    @State private var documentPages: Int?
    @State private var documentChapters: [PDFChapter] = []
    @State private var documentIsSlides = false
    @State private var examMode: ExamMode = .written
    @State private var studyMode: StudyMode = .focus
    @State private var iconName = SubjectPalette.quickIcons[0]
    @State private var showAllIcons = false
    @State private var colorHex = 0x4EC2D7
    @State private var syncCalendar = false
    @State private var skipHolidays = AppSettings.skipHolidays
    @State private var minutesPerPage: Double = 5
    @State private var reviewStyle: ReviewStyle = .endOfSession
    @State private var awayDays = AppSettings.awayDays
    /// Spiegazione del bilanciamento con gli altri esami (alert, poi si chiude).
    @State private var balanceNote: String?

    // Stato della schermata
    @State private var showImporter = false
    @State private var plan: PlanResult?
    @State private var showReview = false
    @State private var unrealistic: UnrealisticPlan?
    @State private var calendarDenied = false
    @State private var isPlanning = false
    /// Secondo passaggio (dopo "Continue" nel riepilogo): con più esami il
    /// piano viene bilanciato con gli altri, e l'avviso lo dice.
    @State private var isBalancing = false

    // Tour guidato di Kappy: le sezioni spiegate una per una (Tutorial.swift).
    @AppStorage(TutorialStep.storageKey) private var tutorialStep = TutorialStep.off.rawValue
    @State private var tourSection: CreatePlanTourSection = .basics
    private var isTouring: Bool { tutorialStep == TutorialStep.form.rawValue }


    // MARK: Dati derivati

    private var tomorrow: Date {
        Calendar.current.date(byAdding: .day, value: 1, to: Date.now.startOfDay) ?? Date.now
    }

    private var cleanName: String { name.trimmingCharacters(in: .whitespaces) }

    /// Il materiale da dividere, in base alla voce scelta nel menu.
    /// PDF con indice → capitoli; PDF senza indice o slide → pagine.
    private var material: StudyMaterial? {
        MaterialBuilder.material(source: source,
                                 pageCount: source == .documentOrSlides ? (documentPages ?? 0) : (pageCount ?? 0),
                                 syllabus: syllabusText,
                                 chapters: source == .documentOrSlides ? documentChapters : [])
    }

    private var canContinue: Bool {
        !cleanName.isEmpty && material != nil && examDate >= tomorrow
    }

    // MARK: Tour

    /// Il fumetto di Kappy del tour del modulo.
    private func tourCard(_ proxy: ScrollViewProxy) -> CreatePlanTourCard {
        CreatePlanTourCard(section: tourSection,
                           onBack: { moveTour(by: -1, proxy: proxy) },
                           onNext: { moveTour(by: 1, proxy: proxy) },
                           onSkip: {
                               hideKeyboard()
                               tutorialStep = TutorialStep.off.rawValue
                           })
    }

    /// Sezione precedente / successiva del tour, scorrendo fin lì.
    private func moveTour(by step: Int, proxy: ScrollViewProxy) {
        // La tastiera copre il fumetto e i suoi tasti: si chiude a ogni passo.
        hideKeyboard()
        guard let section = CreatePlanTourSection(rawValue: tourSection.rawValue + step) else { return }
        // Il riquadro passa alla nuova sezione e la pagina la porta al centro. "Continue" invece si ferma in basso, appena sopra il fumetto:
        // la pagina non scende oltre.
        tourSection = section
        // Scorrimento morbido: il riquadro, agganciato alla sezione, scende
        // insieme alla pagina.
        withAnimation(.smooth(duration: 0.6)) {
            proxy.scrollTo(section, anchor: section == .finish ? .bottom : .center)
        }
    }

    // MARK: Vista

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            Form {
                Section {
                    TextField("Subject Name", text: $name)
                        .submitLabel(.done)
                        .id(CreatePlanTourSection.basics)
                        .tourRow(.basics)
                    DatePicker("Date Exam", selection: $examDate, in: tomorrow..., displayedComponents: .date)
                        .tourRow(.basics)
                }

                Section("Material") {
                    Picker("Study from", selection: $source) {
                        ForEach(StudySource.allCases) { Text($0.titolo).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .id(CreatePlanTourSection.material)
                    .tourRow(.material)
                    materialInput
                        .tourRow(.material)
                    StudyTimeQuestion(minutes: $minutesPerPage, source: source,
                                      isSlides: source == .documentOrSlides && documentIsSlides,
                                      perLectureHour: source == .syllabus && MaterialBuilder.syllabusHasHours(syllabusText))
                        .tourRow(.material)
                }

                Section {
                    Picker("Exam Mode", selection: $examMode) {
                        ForEach(ExamMode.allCases) { Text($0.titolo).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .id(CreatePlanTourSection.modes)
                    .tourRow(.modes)
                    StudyModePicker(selection: $studyMode, hardExam: allSubjects.otherHardExam())
                        .tourRow(.modes)
                    ReviewStylePicker(selection: $reviewStyle)
                        .tourRow(.modes)
                }

                Section {
                    // Giorni in cui non ci sei: niente studio (valgono per tutti gli esami).
                    AwayDaysRow(days: $awayDays)
                        .id(CreatePlanTourSection.away)
                        .tourRow(.away)
                    // Domeniche e festivi della regione dell'iPhone (il sabato si studia).
                    Toggle("Don't study on holidays", isOn: $skipHolidays)
                        .tint(AppColor.celeste)
                        .tourRow(.away)
                    Toggle("Sync with iPhone calendar", isOn: $syncCalendar)
                        .tint(AppColor.celeste)
                        .tourRow(.away)
                        .onChange(of: syncCalendar) { _, isOn in
                            guard isOn else { return }
                            Task {
                                // Chiede il permesso subito: se è negato il toggle torna spento.
                                if !(await CalendarSync.shared.requestAccess()) {
                                    syncCalendar = false
                                    calendarDenied = true
                                }
                            }
                        }
                }

                // Icona e colore dell'anello: per ultimi, dopo i giorni di assenza,
                // i festivi e il calendario.
                Section("Select Icon") { iconGrid.id(CreatePlanTourSection.look).tourRow(.look) }
                Section("Colour") { colorRow.tourRow(.look) }

                // "Continue" in fondo alla pagina: si vede scorrendo fino in basso.
                Section {
                    Button("Continue") { buildPlan() }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(!canContinue || isPlanning)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .id(CreatePlanTourSection.finish)
                        .tourRow(.finish)
                }
            }
            // Tour: tutto scurito tranne la sezione di cui parla Kappy; si può
            // toccare solo quella (e il fumetto di Kappy).
            .overlayPreferenceValue(CreatePlanTourAnchors.self) { anchors in
                if isTouring && !isPlanning && !showReview {
                    CreatePlanTourSpotlight(rows: anchors[tourSection] ?? [], section: tourSection)
                }
            }
            // Il fumetto di Kappy fisso in basso (anche per "Continue": la pagina
            // scorre e il tasto resta sopra il fumetto, libero da toccare).
            .safeAreaInset(edge: .bottom) {
                if isTouring && !isPlanning && !showReview {
                    tourCard(proxy)
                        .padding(.horizontal, AppSpacing.medio)
                        .padding(.bottom, AppSpacing.piccolo)
                        .transaction { $0.animation = nil }   // il fumetto non scende e risale
                }
            }
            // Spazio in fondo durante il tour: anche Icona/Colore e Continue
            // possono arrivare al centro dello schermo.
            .contentMargins(.bottom, isTouring ? 260 : 0, for: .scrollContent)
            }
            .scrollContentBackground(.hidden)
            .background(AppColor.sfondo)
            .keyboardDoneButton()
            .navigationTitle("Create your study plan!")
            // Titolo piccolo nella barra: anche tradotto ("Crea il tuo piano di
            // studio!") si legge tutto, senza i puntini alla fine.
            .navigationBarTitleDisplayMode(.inline)
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.pdf]) { result in
                importPDF(result)
            }
            .sheet(isPresented: $showReview) { reviewSheet }
            .overlay {
                if isPlanning { PlanningOverlay(isBalancing: isBalancing) }
            }
            .alert("Calendar access is off", isPresented: $calendarDenied) {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button("OK", role: .cancel) { }
            } message: {
                Text("To add your study plan to the iPhone calendar, allow full access to Calendars in Settings.")
            }
            .alert("Your plans were balanced",
                   isPresented: Binding(get: { balanceNote != nil },
                                        set: { if !$0 { balanceNote = nil; dismiss() } }),
                   presenting: balanceNote) { _ in
                Button("OK", role: .cancel) { }
            } message: { note in
                Text(note)
            }
            .alert("Unrealistic plan",
                   isPresented: Binding(get: { unrealistic != nil },
                                        set: { if !$0 { unrealistic = nil } }),
                   presenting: unrealistic) { _ in
                Button("OK", role: .cancel) { }
            } message: { info in
                Text(unrealisticMessage(info))
            }
        }
        .presentationDragIndicator(.visible)
    }

    // MARK: Parti del form

    /// Cambia in base alla voce scelta nel menu a tendina.
    @ViewBuilder
    private var materialInput: some View {
        switch source {
        case .pageCount:
            HStack {
                Text("Page Number")
                Spacer()
                TextField("0", value: $pageCount, format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 100)
            }
        case .syllabus:
            SyllabusEditor(text: $syllabusText)
        case .documentOrSlides:
            Button {
                showImporter = true
            } label: {
                Label(documentName ?? "Upload your file in .pdf",
                      systemImage: documentIsSlides ? "rectangle.on.rectangle" : "doc.fill")
            }
            if let pages = documentPages {
                Text(documentSummary(pages: pages))
                    .font(AppFont.didascalia)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// Le stesse icone, nello stesso ordine, di Customize Rings; "+" apre
    /// tutte le altre. Se ne scegli una dal "+", prende il posto dell'ultima.
    private var displayedIcons: [String] {
        if SubjectPalette.quickIcons.contains(iconName) { return SubjectPalette.quickIcons }
        return Array(SubjectPalette.quickIcons.dropLast()) + [iconName]
    }

    private var iconGrid: some View {
        HStack(spacing: 0) {
            ForEach(displayedIcons, id: \.self) { icon in
                Button {
                    iconName = icon
                } label: {
                    Image(systemName: icon)
                        .font(.system(size: 15))
                        .foregroundStyle(iconName == icon ? Color.white : Color.primary)
                        .frame(width: 36, height: 36)
                        .background(iconName == icon ? Color.subjectFill(colorHex) : Color(.systemGray6),
                                    in: Circle())
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
            }
            Button {
                showAllIcons = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 15))
                    .foregroundStyle(Color.primary)
                    .frame(width: 36, height: 36)
                    .background(Color(.systemGray6), in: Circle())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity)
            .accessibilityLabel("More icons")
        }
        .sheet(isPresented: $showAllIcons) {
            IconPickerSheet(selection: $iconName)
        }
    }

    /// I cerchi riempiono tutta la riga (ognuno al centro della sua parte),
    /// così a destra non resta spazio vuoto.
    private var colorRow: some View {
        HStack(spacing: 0) {
            ForEach(SubjectPalette.colors, id: \.self) { hex in
                Button {
                    colorHex = hex
                } label: {
                    Circle()
                        .fill(Color.subject(hex))
                        .frame(width: 40, height: 40)
                        .overlay {
                            if colorHex == hex {
                                Circle().stroke(Color.primary, lineWidth: 2).padding(-4)
                            }
                        }
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private var reviewSheet: some View {
        if let plan {
            ReviewPlanSheet(subjectName: cleanName,
                            iconName: iconName,
                            colorHex: colorHex,
                            plan: plan,
                            onConfirm: { save(plan) })
        }
    }

    // MARK: Azioni

    private func buildPlan() {
        hideKeyboard()
        guard let material else { return }
        // Minuti per pagina (o slide, o argomento) = risposta dell'utente.
        // Slide: nel piano "Slides" invece di "Pages".
        let config = MaterialBuilder.config(source: source, isSlides: documentIsSlides,
                                            minutesPerUnit: minutesPerPage, syllabus: syllabusText)
        // I giorni in cui non ci sei valgono subito per il nuovo piano.
        AppSettings.awayDays = awayDays

        isBalancing = false
        isPlanning = true
        Task {
            // Apple Intelligence (se c'è) costruisce il calendario, altrimenti
            // l'algoritmo; contano altri esami, giorni via, festivi e Calendario.
            let result = await PlanGenerator.makePlan(subjectName: cleanName,
                                                      material: material,
                                                      startDate: .now,
                                                      examDate: examDate,
                                                      examMode: examMode,
                                                      studyMode: studyMode,
                                                      reviewStyle: reviewStyle,
                                                      config: config,
                                                      useCalendar: syncCalendar,
                                                      skipHolidays: skipHolidays,
                                                      otherSubjects: allSubjects)
            isPlanning = false
            // Piano che non ci sta: avviso, niente riepilogo.
            if let info = result.unrealistic {
                unrealistic = info
                return
            }
            plan = result
            showReview = true
        }
    }

    private func unrealisticMessage(_ info: UnrealisticPlan) -> String {
        info.message
    }

    private func importPDF(_ result: Result<URL, Error>) {
        guard case .success(let url) = result, let info = PDFReader.read(url) else { return }
        documentPages = info.pageCount
        documentName = info.name
        documentChapters = info.chapters
        documentIsSlides = info.isSlides
        if info.isSlides { minutesPerPage = StudyTimeQuestion.defaultMinutes(source: .documentOrSlides, isSlides: true) }
    }

    private func documentSummary(pages: Int) -> String {
        if documentIsSlides { return String(localized: "\(pages) slides found") }
        if documentChapters.isEmpty { return String(localized: "\(pages) pages found") }
        return String(localized: "\(pages) pages · \(documentChapters.count) chapters found")
    }

    private func save(_ plan: PlanResult) {
        let totalPages: Int?
        switch source {
        case .pageCount:        totalPages = pageCount ?? 0
        case .documentOrSlides: totalPages = documentPages
        case .syllabus:         totalPages = nil
        }

        let subject = Subject(name: cleanName,
                              examDate: examDate,
                              colorHex: colorHex,
                              iconName: iconName,
                              source: source,
                              examMode: examMode,
                              studyMode: studyMode,
                              totalPages: totalPages,
                              syllabusText: source == .syllabus ? syllabusText : nil,
                              documentName: documentName,
                              syncWithCalendar: syncCalendar)
        subject.skipHolidays = skipHolidays
        subject.minutesPerPage = minutesPerPage
        subject.reviewStyle = reviewStyle
        if source == .documentOrSlides {
            subject.chapters = documentChapters
            subject.isSlideDeck = documentIsSlides
        }
        context.insert(subject)
        StudyPlanner.apply(plan, to: subject, in: context)
        try? context.save()
        if syncCalendar {
            Task { await CalendarSync.shared.sync(subject) }
        }
        // "Don't study on holidays" vale per tutta l'app.
        AppSettings.skipHolidays = skipHolidays
        showReview = false

        // Dal secondo esame in poi: bilanciamento di tutti gli esami (priorità
        // al più vicino, Study Mode invariate, mai oltre 8 h al giorno).
        let subjects = allSubjects.contains { $0.persistentModelID == subject.persistentModelID }
            ? allSubjects : allSubjects + [subject]
        let active = subjects.filter { !$0.isFrozen && $0.daysLeft > 0 }
        guard active.count >= 2 else {
            // Un solo esame: sposta comunque le sessioni da festivi e giorni via.
            Task { _ = await Replanner.moveOffHolidays(allSubjects: subjects, except: subject, in: context) }
            dismiss()
            return
        }
        isBalancing = true
        isPlanning = true
        Task {
            let result = await Replanner.rebalanceAll(subjects, in: context)
            isPlanning = false
            if let note = result.explanation {
                balanceNote = note      // alert, poi si chiude
            } else {
                dismiss()
            }
        }
    }
}

#Preview {
    CreatePlanView()
        .modelContainer(for: [Subject.self, StudyTask.self, StudySession.self], inMemory: true)
}

// MARK: - Mentre il piano viene creato (mascotte Thinking)

struct PlanningOverlay: View {
    /// true: il nuovo piano viene bilanciato con gli altri esami (non creato).
    var isBalancing = false

    private var title: LocalizedStringKey {
        isBalancing ? "We're balancing your plan" : "Kappy is creating your plan"
    }

    var body: some View {
        ZStack {
            // Velo leggero: il modulo resta visibile e sfocato dietro al vetro.
            Color.black.opacity(0.12).ignoresSafeArea()
            VStack(spacing: AppSpacing.medio) {
                // Mascotte + nuvoletta centrate nel riquadro (come nella Home).
                MascotSlot(state: .thinking,
                           message: isBalancing ? String(localized: "Balancing\nyour days…")
                                                : String(localized: "Planning\nyour days…"),
                           size: CGSize(width: 260, height: 120))
                    .offset(x: MascotView.thinkingCenteringOffset(height: 120))
                Text(title)
                    .font(AppFont.didascalia.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                ProgressView()
            }
            .padding(AppSpacing.grande)
            // Liquid Glass come i bottoni di sistema (non più la card bianca).
            .liquidGlass(in: RoundedRectangle(cornerRadius: 32, style: .continuous))
            .padding(.horizontal, AppSpacing.grande)
        }
        .transaction { $0.animation = nil }
    }
}
