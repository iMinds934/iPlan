//
//  StudyPlanSheet.swift
//  Step G – "Your Study Plan" (icona libro del dettaglio) ed "Edit / Rebuild your study plan!"
//
//  • Your Study Plan: riepilogo del piano (pagine al giorno, studio medio,
//    data d'esame) e il calendario giorno per giorno. Solo lettura: il piano
//    si modifica da "Modify Session".
//  • Edit your study plan!: cambi nome, data, il materiale così come è stato
//    scelto alla creazione (numero di pagine, PDF, slide o sillabus), Exam e
//    Study Mode → "Update". Le task già completate restano; si ricalcola solo il
//    materiale rimasto, da oggi (da domani se oggi hai già studiato).
//  • Modify your study plan! (bottone "Modify Session" di Today): come Edit.
//  • Rebuild your study plan!: dopo 7 o più giorni di assenza il piano si
//    rifà da capo (tutte le task vengono ricreate). Non si può chiudere senza Update.
//  In entrambi i casi, se il piano non ci sta, compare "Unrealistic plan".
//  Da congelata la materia non si modifica.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import UIKit

// MARK: - Your Study Plan

struct StudyPlanSheet: View {
    let subject: Subject

    private var accent: Color {
        subject.isFrozen ? AppColor.congelatoBanner : Color.subjectFill(subject.colorHex)
    }

    private var newTasks: [StudyTask] { subject.tasks.filter { !$0.isReview } }

    private var newDays: Int { Set(newTasks.map(\.day)).count }

    /// "35 pages / day", "40 slides / day" oppure "3 tasks / day" (sillabus).
    private var perDayText: String {
        guard newDays > 0 else { return "–" }
        let pages = newTasks.reduce(0) { $0 + $1.pagesCount }
        if pages > 0 {
            let perDay = Int((Double(pages) / Double(newDays)).rounded())
            return subject.isSlideDeck
                ? String(localized: "\(perDay) slides / day")
                : String(localized: "\(perDay) pages / day")
        }
        let perDay = max(1, Int((Double(newTasks.count) / Double(newDays)).rounded()))
        return String(localized: "\(perDay) tasks / day")
    }

    private var averageMinutes: Int {
        let days = subject.planDays
        guard !days.isEmpty else { return 0 }
        return subject.tasks.reduce(0) { $0 + $1.plannedMinutes } / days.count
    }

    var body: some View {
        VStack(spacing: AppSpacing.medio) {
            Text("Your Study Plan")
                .font(AppFont.titolo)
                .padding(.top, AppSpacing.grande)

            ScrollView {
                VStack(spacing: AppSpacing.medio) {
                    summaryCard
                    scheduleCard
                }
                .padding(.bottom, AppSpacing.medio)
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, AppSpacing.medio)
        .background(AppColor.sfondo.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    // MARK: Riepilogo

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: subject.iconName)
                    .foregroundStyle(Color.white)
                    .frame(width: 34, height: 34)
                    .background(accent, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(subject.name).font(AppFont.corpoBold)
                    Text("\(subject.examMode.titolo) · \(subject.examDate.formatted(date: .long, time: .omitted))")
                        .font(AppFont.didascalia)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            Divider()
            VStack(alignment: .leading, spacing: 2) {
                Text(perDayText)
                    .font(AppFont.titoloGrande)
                    .foregroundStyle(accent)
                Text("Daily target to finish on time")
                    .font(AppFont.didascalia)
                    .foregroundStyle(.secondary)
            }
            HStack(alignment: .top) {
                stat(icon: "clock", value: averageMinutes.durationText, title: "Daily study")
                Spacer()
                stat(icon: "calendar",
                     value: subject.examDate.formatted(.dateTime.day().month(.wide)),
                     title: "Exam date")
            }
        }
        .padding(AppSpacing.medio)
        .background(AppColor.superficie, in: RoundedRectangle(cornerRadius: AppSpacing.raggioCard))
    }

    private func stat(icon: String, value: String, title: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Image(systemName: icon)
                .foregroundStyle(accent)
            Text(value).font(AppFont.corpoBold)
            Text(title)
                .font(AppFont.didascalia)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Calendario del piano

    private var scheduleCard: some View {
        let days = subject.planDays
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Daily Schedule").font(AppFont.corpoBold)
                Spacer()
                Text("\(days.count) days")
                    .font(AppFont.didascalia)
                    .foregroundStyle(.secondary)
            }
            ForEach(days, id: \.self) { day in
                scheduleRow(day)
            }
        }
        .padding(AppSpacing.medio)
        .background(AppColor.superficie, in: RoundedRectangle(cornerRadius: AppSpacing.raggioCard))
    }

    private func scheduleRow(_ day: Date) -> some View {
        let list = subject.tasks(on: day)
        let minutes = list.reduce(0) { $0 + $1.plannedMinutes }
        let done = subject.isPlanDayComplete(day)
        let isReview = list.allSatisfy(\.isReview)

        return HStack(alignment: .top, spacing: 12) {
            Text(day.formatted(.dateTime.day().month(.abbreviated)))
                .font(AppFont.didascalia.weight(.semibold))
                .foregroundStyle(accent)
                .frame(width: 56, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                if isReview {
                    Text("Review")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(AppColor.arancione)
                }
                Text(list.map(\.title).joined(separator: " · "))
                    .font(AppFont.didascalia)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(minutes.durationText)
                .font(AppFont.didascalia)
                .foregroundStyle(.secondary)
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(done ? accent : Color.secondary)
        }
        .padding(10)
        .background(AppColor.sfondo, in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Edit / Rebuild your study plan!

struct EditPlanView: View {
    /// edit = dall'icona libro, modify = da "Modify Session" (stesso comportamento),
    /// rebuild = dopo 7+ giorni di assenza (da capo).
    enum Mode { case edit, modify, rebuild }

    let subject: Subject
    let mode: Mode
    var onDone: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var allSubjects: [Subject]

    @State private var name: String
    @State private var syncCalendar: Bool
    @State private var skipHolidays: Bool
    @State private var calendarDenied = false
    @State private var isPlanning = false
    @State private var holidayNote: String?
    @State private var minutesPerPage: Double
    @State private var reviewStyle: ReviewStyle
    @State private var awayDays: Set<Date>
    /// Spiegazione del bilanciamento con gli altri esami (alert, poi si chiude).
    @State private var balanceNote: String?
    /// true mentre l'interruttore dei festivi viene rimesso com'era (niente nuovo ricalcolo).
    @State private var revertingHolidays = false
    @State private var examDate: Date
    @State private var pageCount: Int
    @State private var syllabusText: String
    @State private var examMode: ExamMode
    @State private var studyMode: StudyMode
    // PDF / slide
    @State private var documentName: String?
    @State private var documentPages: Int
    @State private var documentChapters: [PDFChapter]
    @State private var documentIsSlides: Bool
    @State private var showImporter = false

    @State private var unrealistic: UnrealisticPlan?

    init(subject: Subject, mode: Mode, onDone: @escaping () -> Void = {}) {
        self.subject = subject
        self.mode = mode
        self.onDone = onDone
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date.now.startOfDay) ?? .now
        _name = State(initialValue: subject.name)
        _syncCalendar = State(initialValue: subject.syncWithCalendar)
        _skipHolidays = State(initialValue: AppSettings.skipHolidays)
        _minutesPerPage = State(initialValue: subject.minutesPerPage)
        _reviewStyle = State(initialValue: subject.reviewStyle)
        _awayDays = State(initialValue: AppSettings.awayDays)
        _examDate = State(initialValue: max(subject.examDate, tomorrow))
        _pageCount = State(initialValue: subject.totalPages ?? 0)
        _syllabusText = State(initialValue: subject.syllabusText ?? "")
        _examMode = State(initialValue: subject.examMode)
        _studyMode = State(initialValue: subject.studyMode)
        _documentName = State(initialValue: subject.documentName)
        _documentPages = State(initialValue: subject.totalPages ?? 0)
        _documentChapters = State(initialValue: subject.chapters)
        _documentIsSlides = State(initialValue: subject.isSlideDeck)
    }

    private var tomorrow: Date {
        Calendar.current.date(byAdding: .day, value: 1, to: Date.now.startOfDay) ?? .now
    }

    private var cleanName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var topics: [String] { MaterialBuilder.topics(from: syllabusText) }

    private var canUpdate: Bool {
        guard !cleanName.isEmpty, examDate >= tomorrow, !subject.isFrozen else { return false }
        switch subject.source {
        case .pageCount:        return pageCount > 0
        case .syllabus:         return !topics.isEmpty
        case .documentOrSlides: return documentPages > 0
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Subject Name") {
                        TextField("Subject Name", text: $name)
                            .multilineTextAlignment(.trailing)
                            .submitLabel(.done)
                    }
                    DatePicker("Date Exam", selection: $examDate, in: tomorrow..., displayedComponents: .date)
                    materialRows
                    StudyTimeQuestion(minutes: $minutesPerPage, source: subject.source,
                                      isSlides: subject.source == .documentOrSlides && documentIsSlides,
                                      perLectureHour: subject.source == .syllabus && MaterialBuilder.syllabusHasHours(syllabusText))
                    Picker("Exam Mode", selection: $examMode) {
                        ForEach(ExamMode.allCases) { Text($0.titolo).tag($0) }
                    }
                    .pickerStyle(.menu)
                    StudyModePicker(selection: $studyMode,
                                    hardExam: allSubjects.otherHardExam(excluding: subject))
                    ReviewStylePicker(selection: $reviewStyle)
                }

                Section {
                    // Giorni in cui non ci sei: niente studio (valgono per tutti gli esami).
                    AwayDaysRow(days: $awayDays)
                    Toggle("Don't study on holidays", isOn: $skipHolidays)
                        .tint(AppColor.celeste)
                        .onChange(of: skipHolidays) { previous, isOn in
                            if revertingHolidays { revertingHolidays = false; return }
                            Task {
                                // Il piano si aggiorna subito, saltando (o no) domeniche e festivi.
                                await holidaysChanged(previous: previous)
                            }
                        }
                    if let holidayNote {
                        Label(holidayNote, systemImage: "info.circle.fill")
                            .font(AppFont.didascalia)
                            .foregroundStyle(AppColor.celeste)
                    }
                    Toggle("Sync with iPhone calendar", isOn: $syncCalendar)
                        .tint(AppColor.celeste)
                        .onChange(of: syncCalendar) { _, isOn in
                            guard isOn else { return }
                            Task {
                                if !(await CalendarSync.shared.requestAccess()) {
                                    syncCalendar = false
                                    calendarDenied = true
                                }
                            }
                        }
                }

                if mode == .rebuild {
                    Section {
                        Text("You've been away for a week: your plan will be rebuilt from today.")
                            .font(AppFont.didascalia)
                            .foregroundStyle(.secondary)
                    }
                }

                // "Update" in fondo alla pagina: si vede scorrendo fino in basso.
                Section {
                    Button("Update") { update() }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(!canUpdate || isPlanning)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppColor.sfondo)
            .keyboardDoneButton()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)   // come "Create your study plan!": il titolo tradotto non si taglia
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.pdf]) { result in
                guard case .success(let url) = result, let info = PDFReader.read(url) else { return }
                documentName = info.name
                documentPages = info.pageCount
                documentChapters = info.chapters
                documentIsSlides = info.isSlides
            }
            .overlay {
                if isPlanning { PlanningOverlay() }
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
                                        set: { if !$0 { balanceNote = nil; onDone(); dismiss() } }),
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
                Text(info.message)
            }
        }
        .interactiveDismissDisabled(mode == .rebuild)
        .presentationDragIndicator(mode == .rebuild ? .hidden : .visible)
    }

    private var title: LocalizedStringKey {
        switch mode {
        case .edit:    return "Edit your study plan!"
        case .modify:  return "Modify your study plan!"
        case .rebuild: return "Rebuild your study plan!"
        }
    }

    /// Il materiale si mostra come è stato scelto in "Create your study plan!".
    @ViewBuilder
    private var materialRows: some View {
        switch subject.source {
        case .pageCount:
            LabeledContent("Page Number") {
                TextField("0", value: $pageCount, format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 100)
            }
        case .syllabus:
            Text("Syllabus")
                .font(AppFont.didascalia)
                .foregroundStyle(.secondary)
            SyllabusEditor(text: $syllabusText)
        case .documentOrSlides:
            LabeledContent(documentIsSlides ? "Slides" : "PDF") {
                Button {
                    showImporter = true
                } label: {
                    Label(documentName ?? String(localized: "Upload your file in .pdf"),
                          systemImage: documentIsSlides ? "rectangle.on.rectangle" : "doc.fill")
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Text(documentSummary)
                .font(AppFont.didascalia)
                .foregroundStyle(.secondary)
        }
    }

    private var documentSummary: String {
        if documentIsSlides { return String(localized: "\(documentPages) slides · tap the file to replace it") }
        if documentChapters.isEmpty { return String(localized: "\(documentPages) pages · tap the file to replace it") }
        return String(localized: "\(documentPages) pages · \(documentChapters.count) chapters · tap the file to replace it")
    }

    // MARK: Ricalcolo

    /// Nuovo piano con i valori del modulo (non salva nulla).
    private func makeNewPlan() async -> PlanResult {
        let keepCompleted = mode != .rebuild
        let completed = keepCompleted ? subject.tasks.filter(\.isCompleted) : []
        let config = MaterialBuilder.config(source: subject.source, isSlides: documentIsSlides,
                                            minutesPerUnit: minutesPerPage, syllabus: syllabusText)

        // Materiale ancora da studiare (tutto, se è Rebuild o se il file è cambiato).
        let material: StudyMaterial?
        switch subject.source {
        case .pageCount:
            let first = keepCompleted ? subject.firstPageToStudy : 1
            material = first <= pageCount ? .pageRange(first: first, last: pageCount) : nil
        case .syllabus:
            let units = MaterialBuilder.syllabusUnits(from: syllabusText)
            let left = keepCompleted ? units.filter { !subject.isTopicDone($0.title) } : units
            material = left.isEmpty ? nil : .topics(left)
        case .documentOrSlides:
            let sameFile = documentName == subject.documentName
            let resume = keepCompleted && sameFile
            if !documentChapters.isEmpty {
                let left = resume ? documentChapters.filter { !subject.isTopicDone($0.title) } : documentChapters
                material = left.isEmpty ? nil : .topics(MaterialBuilder.units(from: left))
            } else {
                let first = resume ? subject.firstPageToStudy : 1
                material = first <= documentPages ? .pageRange(first: first, last: documentPages) : nil
            }
        }
        guard let material else { return PlanResult(days: [], warnings: []) }

        // Da oggi; da domani se oggi hai già completato qualcosa.
        let today = Date.now.startOfDay
        let studiedToday = completed.contains { Calendar.current.isDate($0.day, inSameDayAs: today) }
        let start = studiedToday ? (Calendar.current.date(byAdding: .day, value: 1, to: today) ?? today) : today

        // Gli altri esami contano per distribuire il carico (questa materia no:
        // le sue task da rifare vengono sostituite).
        let others = allSubjects.filter { $0.persistentModelID != subject.persistentModelID }

        // I giorni in cui non ci sei valgono subito per il nuovo piano.
        AppSettings.awayDays = awayDays
        return await PlanGenerator.makePlan(subjectName: cleanName, material: material,
                                            startDate: start,
                                            examDate: examDate, examMode: examMode,
                                            studyMode: studyMode, reviewStyle: reviewStyle, config: config,
                                            useCalendar: syncCalendar, skipHolidays: skipHolidays,
                                            otherSubjects: others)
    }

    private func update() {
        guard canUpdate else { return }
        isPlanning = true
        Task {
            let plan = await makeNewPlan()
            isPlanning = false
            if let info = plan.unrealistic {
                unrealistic = info
                return
            }
            apply(plan, keepCompleted: mode != .rebuild, closeWhenDone: false)
            await balanceOthers()
        }
    }

    /// Interruttore dei festivi: ricalcola subito. Se il piano diventerebbe
    /// irrealistico, l'interruttore torna com'era e il piano non cambia.
    private func holidaysChanged(previous: Bool) async {
        guard canUpdate else { revertHolidays(to: previous); return }
        holidayNote = nil
        isPlanning = true
        let plan = await makeNewPlan()
        if let info = plan.unrealistic {
            isPlanning = false
            revertHolidays(to: previous)
            unrealistic = info
            return
        }
        apply(plan, keepCompleted: mode != .rebuild, closeWhenDone: false)

        // Vale per tutta l'app: sposta anche le altre materie fuori dai festivi.
        AppSettings.skipHolidays = skipHolidays
        var failed: [String] = []
        if skipHolidays {
            failed = await Replanner.moveOffHolidays(allSubjects: allSubjects, except: subject, in: context)
        }
        isPlanning = false

        if !failed.isEmpty {
            holidayNote = String(localized: "Plan updated. \(failed.joined(separator: ", ")) still has sessions on holidays: moving them would make that plan unrealistic.")
        } else {
            holidayNote = skipHolidays
                ? String(localized: "Plan updated: no study on holidays")
                : String(localized: "Plan updated: holidays included")
        }
    }

    /// Dopo l'Update: con 2 o più esami si bilanciano tutti (priorità al più
    /// vicino, Study Mode invariate, mai oltre 8 h al giorno) e un alert spiega
    /// cosa è cambiato. Con un solo esame si spostano solo le sessioni finite in
    /// giorni via o festivi.
    private func balanceOthers() async {
        let active = allSubjects.filter { !$0.isFrozen && $0.daysLeft > 0 }
        isPlanning = true
        if active.count >= 2 {
            let result = await Replanner.rebalanceAll(allSubjects, in: context)
            isPlanning = false
            if let note = result.explanation {
                balanceNote = note      // alert, poi si chiude
                return
            }
        } else {
            _ = await Replanner.moveOffHolidays(allSubjects: allSubjects, except: subject, in: context)
            isPlanning = false
        }
        onDone()
        dismiss()
    }

    private func revertHolidays(to value: Bool) {
        guard skipHolidays != value else { return }
        revertingHolidays = true
        skipHolidays = value
    }

    private func apply(_ plan: PlanResult, keepCompleted: Bool, closeWhenDone: Bool) {

        // Applica: via le task da rifare, nuovi dati, nuovo piano.
        for task in Array(subject.tasks) where !(keepCompleted && task.isCompleted) {
            context.delete(task)
        }
        subject.updateStyle(name: cleanName, iconName: subject.iconName, colorHex: subject.colorHex)
        subject.examDate = examDate.startOfDay
        subject.examMode = examMode
        subject.studyMode = studyMode
        subject.skippedUnlockDay = nil
        let wasSyncing = subject.syncWithCalendar
        subject.syncWithCalendar = syncCalendar
        subject.skipHolidays = skipHolidays
        subject.minutesPerPage = minutesPerPage
        subject.reviewStyle = reviewStyle
        AppSettings.skipHolidays = skipHolidays
        switch subject.source {
        case .pageCount:
            subject.totalPages = pageCount
        case .syllabus:
            subject.syllabusText = syllabusText
        case .documentOrSlides:
            subject.totalPages = documentPages
            subject.documentName = documentName
            subject.chapters = documentChapters
            subject.isSlideDeck = documentIsSlides
        }
        try? context.save()
        StudyPlanner.apply(plan, to: subject, in: context)
        try? context.save()
        if subject.syncWithCalendar || wasSyncing {
            // Il Calendario segue il nuovo piano (o si svuota se la sync è stata spenta).
            Task { await CalendarSync.shared.sync(subject) }
        }

        if closeWhenDone {
            onDone()
            dismiss()
        }
    }
}

#Preview("Your Study Plan") {
    let container = HomePreviewData.container
    let subjects = (try? container.mainContext.fetch(FetchDescriptor<Subject>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
    Color.clear
        .sheet(isPresented: .constant(true)) {
            if let first = subjects.first { StudyPlanSheet(subject: first) }
        }
        .modelContainer(container)
}
