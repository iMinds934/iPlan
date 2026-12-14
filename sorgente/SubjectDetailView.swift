//
//  SubjectDetailView.swift
//  Step E1 – Dettaglio materia (sostituisce il segnaposto dello step D)
//
//  In alto: tutti gli anelli, quello della materia aperta in evidenza e gli
//  altri attenuati, con la % al centro. Gli anelli qui non si toccano
//  (si cambia materia dalla Home) e cambiano con la scheda:
//   • Today → giorno attivo del piano   • Week → settimana   • Month → mese
//  Mascotte accanto all'anello:
//   • Sleeping  → materia congelata
//   • Cheer     → nessuna task di oggi ancora spuntata (come nello Sketch)
//   • WelcomeBack che sbuca da destra → dopo la prima spunta di oggi.
//     A ogni spunta compare il fumetto (Good job! / Keep going! / Nice work! /
//     You're on a roll! / Almost there! / Amazing!, mai ripetuto nella giornata)
//     per 2 secondi, poi resta la posa senza fumetto.
//  Sotto: le schede Today / Week / Month. In Week e Month si scorre di
//  settimana / mese e gli anelli seguono il periodo mostrato.
//  "Delete Subject" (in fondo a Today) elimina la materia e il suo anello.
//  Le due mascotte (sveglia / che dorme) stanno nello stesso punto, tra gli
//  anelli e il bordo destro, alla stessa grandezza (DetailMascotLayout).
//

import SwiftUI
import SwiftData

// MARK: - Schede

enum DetailTab: String, CaseIterable, Identifiable {
    case today, week, month
    var id: String { rawValue }

    /// Cosa misurano gli anelli in questa scheda.
    var ringMetric: HomeRingMetric {
        switch self {
        case .today: return .today
        case .week:  return .week
        case .month: return .month
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .today: return "Today"
        case .week:  return "Week"
        case .month: return "Month"
        }
    }
}

// MARK: - Vista

struct SubjectDetailView: View {
    @Query(sort: \Subject.createdAt) private var subjects: [Subject]
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    private let selectedID: PersistentIdentifier
    @State private var tab: DetailTab = .today
    @State private var bubbleText: String?
    /// La mascotte "Comparsa" è già entrata da destra.
    @State private var comparsaVisible = false
    /// Momento in cui è stato premuto Freeze (per l'animazione "si addormenta").
    @State private var freezeStartedAt: Date?
    /// Start Session dopo un Freeze: la mascotte si sveglia (una volta sola).
    @State private var wakeStartedAt: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bubbleToken = UUID()
    @State private var showModify = false
    @State private var weekOffset = 0
    @State private var monthOffset = 0
    @State private var showMap = false
    @State private var showStudyPlan = false
    @State private var isDeleting = false
    /// Premio di fine sessione di studio (ultima task dell'ultimo giorno).
    @State private var showCelebration = false
    /// Tour guidato di Kappy (vedi Tutorial.swift).
    @AppStorage(TutorialStep.storageKey) private var tutorialStep = TutorialStep.off.rawValue

    /// Lato degli anelli (leggermente più grandi, così la % non li tocca).
    private let ringSide: CGFloat = 190

    /// Quanto resta visibile il fumetto della mascotte.
    private let bubbleDuration: Duration = .seconds(2)

    init(subject: Subject) {
        selectedID = subject.persistentModelID
    }

    private var subject: Subject? {
        subjects.first { $0.persistentModelID == selectedID }
    }

    var body: some View {
        Group {
            if let subject {
                content(subject)
            } else if isDeleting {
                Color.clear
            } else {
                ContentUnavailableView("Subject not found", systemImage: "questionmark.circle")
            }
        }
        .background(AppColor.sfondo.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarRole(.editor)                       // freccia indietro senza testo
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showStudyPlan = true
                } label: {
                    Image(systemName: "book")
                }
                .accessibilityLabel("Your Study Plan")
            }
        }
        .onAppear {
            // Tour: toccato l'anello in Home → si parte da Today/Week/Month.
            if tutorialStep == TutorialStep.ring.rawValue {
                tab = .today
                tutorialStep = TutorialStep.tabs.rawValue
            }
        }
        .navigationDestination(isPresented: $showMap) {
            if let subject {
                ProgressMapView(subject: subject)
            }
        }
        .sheet(isPresented: $showStudyPlan) {
            if let subject {
                StudyPlanSheet(subject: subject)
            }
        }
        // Premio a tutto schermo, sopra anche la barra in alto.
        .fullScreenCover(isPresented: $showCelebration) {
            if let subject {
                StudyCompleteCelebration(subjectName: subject.name,
                                         accent: Color.subject(subject.colorHex)) {
                    var noSlide = Transaction()
                    noSlide.disablesAnimations = true
                    withTransaction(noSlide) { showCelebration = false }
                    // Sessione finita: si torna alla Home, dove l'anello di questo
                    // esame si riavvolge, sparisce e viene eliminato (RingRemoval).
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(300))
                        finishSubject()
                    }
                }
                .presentationBackground(.clear)
            }
        }
        .sheet(isPresented: $showModify) {
            if let subject {
                EditPlanView(subject: subject, mode: .modify)
            }
        }
    }

    // MARK: Contenuto

    /// Si ridisegna ogni secondo: il conto alla rovescia di 1 minuto resta
    /// aggiornato e allo zero Today passa da solo al giorno successivo.
    private func content(_ subject: Subject) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            page(subject, now: context.date)
        }
    }

    private func page(_ subject: Subject, now: Date) -> some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: AppSpacing.medio) {
                header(subject, now: now)

                DetailTabPicker(selection: $tab)
                    .tutorialTarget(.tabs)
                    .padding(.horizontal, AppSpacing.medio)
                    // La mascotte poggia i piedi sopra la barra Today/Week/Month,
                    // a destra degli anelli (anche quella con il cuscino).
                    .overlay(alignment: .top) { mascot(subject, now: now) }
                    .zIndex(1)

                Group {
                    switch tab {
                    case .today:
                        TodayTabView(subject: subject,
                                     now: now,
                                     onTaskCompleted: { done, total in
                                         showBubble(done: done, total: total)
                                     },
                                     onOpenMap: {
                                         if tutorialStep == TutorialStep.map.rawValue {
                                             tutorialStep = TutorialStep.mapFull.rawValue
                                         }
                                         showMap = true
                                     },
                                     onDelete: deleteSubject,
                                     onExamCompleted: {
                                         showBubble(done: 1, total: 1)
                                     },
                                     onStudyFinished: {
                                         // Il premio dopo il fumetto della spunta.
                                         Task { @MainActor in
                                             try? await Task.sleep(for: .milliseconds(900))
                                             // Senza la salita dal basso: il premio entra da sé.
                                             var noSlide = Transaction()
                                             noSlide.disablesAnimations = true
                                             withTransaction(noSlide) { showCelebration = true }
                                         }
                                     })
                    case .week:
                        WeekTabView(subject: subject, subjects: subjects,
                                    weekOffset: $weekOffset, now: now)
                    case .month:
                        MonthTabView(subject: subject, subjects: subjects,
                                     monthOffset: $monthOffset, now: now)
                    }
                }
                .padding(.horizontal, AppSpacing.medio)
            }
            .padding(.bottom, AppSpacing.medio)
        }
        .scrollIndicators(.hidden)
        // Modify / Freeze (o Start) Session sempre in basso, solo nella scheda Today.
        .safeAreaInset(edge: .bottom) {
            if tab == .today {
                SessionButtons(subject: subject, onModify: { showModify = true })
                    .padding(.horizontal, AppSpacing.medio)
                    .padding(.top, AppSpacing.piccolo)
                    .padding(.bottom, AppSpacing.piccolo)
                    .background(AppColor.sfondo)
            }
        }
        // Tour: Today/Week/Month, la card di oggi con "Skip", il libro del piano,
        // Modify, Freeze e infine la mappa (scorrendo giù).
        .tutorialOverlay($tutorialStep, showing: [.tabs, .skip, .studyPlan, .modify, .freeze, .map],
                         isEnabled: !showModify && !showStudyPlan && !showMap)
        .onChange(of: tutorialStep) { _, step in
            guard step == TutorialStep.map.rawValue else { return }
            withAnimation(.easeInOut(duration: 0.6)) {
                proxy.scrollTo(TutorialTarget.map, anchor: .center)
            }
        }
        }
    }

    // MARK: Anelli + mascotte

    private func header(_ subject: Subject, now: Date) -> some View {
        ZStack {
            ConcentricRingsView(rings: ringData(now: now))
            .frame(width: ringSide, height: ringSide)
            .overlay {
                percentLabel(subject, now: now)
                    .allowsHitTesting(false)
            }

        }
        .frame(maxWidth: .infinity)
        .frame(height: ringSide + 24)
    }

    /// La % sta tutta dentro il foro centrale, con un margine dagli anelli.
    /// Mascotte sopra la barra delle schede.
    /// - Sessione attiva: la mascotte sveglia, con i piedi sulla barra; quando
    ///   dice una frase compare il fumetto sopra di lei.
    /// - Sessione congelata: la stessa mascotte si addormenta lì dov'è.
    private func mascot(_ subject: Subject, now: Date) -> some View {
        Group {
            if subject.isFrozen {
                // Freeze: la mascotte si addormenta nello stesso punto
                // (spritesheet "si addormenta"). Già in pausa quando si apre
                // la schermata: dorme e basta.
                FallAsleepMascot(startedAt: freezeStartedAt, ringSide: ringSide)
            } else if let wakeStartedAt {
                // Start Session: si sveglia, poi torna la mascotte che respira
                // (l'ultimo frame coincide con il suo primo: nessuno stacco).
                WakeUpMascot(startedAt: wakeStartedAt, ringSide: ringSide)
            } else {
                peekMascot
            }
        }
        .alignmentGuide(.top) { d in d[.bottom] }      // i piedi sul bordo alto della barra
        .allowsHitTesting(false)
        // Freeze / Start Session: passaggio veloce tra le due mascotte.
        .animation(.easeInOut(duration: 0.3), value: subject.isFrozen)
        .onChange(of: subject.isFrozen) { _, frozen in
            freezeStartedAt = frozen ? .now : nil
            guard !frozen, !reduceMotion, SpriteSheet.wakeUp.frames != nil else {
                wakeStartedAt = nil
                return
            }
            let start = Date.now
            wakeStartedAt = start
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(SpriteSheet.wakeUpDuration))
                // Senza animazione: cambia solo l'immagine, la posa è la stessa.
                var t = Transaction(); t.disablesAnimations = true
                withTransaction(t) { if wakeStartedAt == start { wakeStartedAt = nil } }
            }
        }
    }

    /// "Comparsa": la mascotte entra da destra appena si apre la schermata e
    /// resta tra gli anelli e il bordo (vedi DetailMascotLayout). Quando si
    /// spunta una task compare il fumetto sopra di lei, mai sopra gli anelli.
    private var peekMascot: some View {
        GeometryReader { geo in
            let layout = DetailMascotLayout(screenWidth: geo.size.width, ringSide: ringSide)
            let height = layout.bodyHeight
            let width = layout.bodyWidth
            let bubble = layout.bubbleSize
            let feetY = geo.size.height
            // Animata (respira e sbatte le palpebre), stessa grandezza e stessi
            // piedi della vecchia immagine ferma; con "Riduci movimento" è ferma.
            let sheetSide = width / SpriteSheet.comparsaDrawingWidth
            Group {
                if let frames = SpriteSheet.comparsa.frames {
                    SpriteSheetView(frames: frames, fps: SpriteSheet.comparsa.fps)
                } else {
                    Image("Comparsa").resizable().interpolation(.high)
                        .frame(width: width, height: height)
                }
            }
            .frame(width: sheetSide, height: sheetSide)
            .position(x: layout.bodyCenterX,
                      y: feetY - SpriteSheet.comparsa.metrics.feetY * sheetSide + sheetSide / 2)
                // Entra da destra appena si apre la schermata.
                .offset(x: comparsaVisible ? 0 : width + DetailMascotLayout.edgeMargin + AppSpacing.medio)

            if let bubbleText {
                // Il fumetto è un overlay: quando compare la mascotte resta ferma.
                // Nuvoletta con la codina sul lato sinistro, rivolta verso destra.
                Image("ComparsaFumetto")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: bubble.width, height: bubble.height)
                    .overlay {
                        Text(bubbleText)
                            .font(.system(size: bubble.width * 0.14, weight: .semibold).italic())
                            .foregroundStyle(Color.black)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.6)
                            .frame(width: bubble.width * 0.74, height: bubble.height * 0.46)
                            .position(x: bubble.width * 0.5, y: bubble.height * 0.41)
                    }
                    .position(x: geo.size.width - DetailMascotLayout.edgeMargin - bubble.width / 2,
                              y: feetY - height - 2 - bubble.height / 2)
                    // Compare dalla punta della codina; sparisce in dissolvenza
                    // rimpicciolendo verso destra (verso la mascotte), mai
                    // verso gli anelli.
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.5, anchor: UnitPoint(x: 0.48, y: 0.97)).combined(with: .opacity),
                        removal: .scale(scale: 0.85, anchor: .bottomTrailing).combined(with: .opacity)))
            }
        }
        .frame(height: DetailMascotLayout.containerHeight)
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: bubbleText)
        .onAppear {
            guard !comparsaVisible else { return }
            withAnimation(.spring(response: 0.55, dampingFraction: 0.75).delay(0.25)) {
                comparsaVisible = true
            }
        }
    }

    private func percentLabel(_ subject: Subject, now: Date) -> some View {
        let percent = Int((subject.ringProgress(tab.ringMetric, at: ringDate(now)) * 100).rounded())
        let hole = ConcentricRingsView.innerDiameter(side: ringSide, count: subjects.count)
        let width = hole * 0.72              // quadrato inscritto ≈ 0.71 del diametro
        return (Text("\(percent)") + Text("%").font(AppFont.didascalia.weight(.semibold)))
            .font(AppFont.numeroAnello)
            .foregroundStyle(Color.primary)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .frame(width: width, height: width)
            .contentTransition(.numericText(value: Double(percent)))
            .animation(.easeInOut(duration: 0.8), value: percent)
            .accessibilityHidden(true)             // la % la legge già l'anello
    }

    /// Tutti gli anelli: quello aperto a colore pieno, gli altri attenuati.
    private func ringData(now: Date) -> [RingData] {
        subjects.enumerated().map { index, item in
            RingData(id: "detail-\(index)",
                     label: item.name,
                     progress: item.ringProgress(tab.ringMetric, at: ringDate(now)),
                     color: Color.subject(item.colorHex),
                     iconName: item.iconName,
                     isFrozen: item.isFrozen,
                     dimmed: item.persistentModelID != selectedID,
                     animated: item.persistentModelID == selectedID)   // si anima solo quello aperto
        }
    }

    // MARK: Azioni

    private func showBubble(done: Int, total: Int) {
        // Mai la stessa frase due volte nella stessa giornata:
        // 1ª "Good job!", penultima "Almost there!", ultima "Amazing!",
        // in mezzo a rotazione "Keep going!", "Nice work!", "You're on a roll!".
        // Es. 4 task: Good job! → Keep going! → Almost there! → Amazing!
        let middle = [String(localized: "Keep going!"),
                      String(localized: "Nice work!"),
                      String(localized: "You're on a roll!")]
        let text: String
        if done >= total {
            text = String(localized: "Amazing!")
        } else if done == 1 {
            text = String(localized: "Good job!")
        } else if total - done == 1 {
            text = String(localized: "Almost there!")
        } else {
            text = middle[(done - 2) % middle.count]
        }
        bubbleText = text

        let token = UUID()
        bubbleToken = token
        Task { @MainActor in
            try? await Task.sleep(for: bubbleDuration)
            if bubbleToken == token { bubbleText = nil }
        }
    }

    /// Il periodo misurato dagli anelli: oggi, la settimana o il mese mostrati.
    private func ringDate(_ now: Date) -> Date {
        let calendar = Calendar.current
        switch tab {
        case .today: return now
        case .week:  return calendar.date(byAdding: .weekOfYear, value: weekOffset, to: now) ?? now
        case .month: return calendar.date(byAdding: .month, value: monthOffset, to: now) ?? now
        }
    }

    /// Elimina materia, task e sessioni (cascade) e torna alla Home.
    /// Fine del percorso: via dal Calendario, poi la Home fa sparire l'anello
    /// con un'animazione ed elimina la materia.
    private func finishSubject() {
        guard let subject else { return }
        if subject.syncWithCalendar {
            CalendarSync.shared.removeEvents(key: subject.calendarKey)
        }
        RingRemoval.request(subject.calendarKey)
        dismiss()
    }

    private func deleteSubject() {
        guard let subject else { return }
        if subject.syncWithCalendar {
            CalendarSync.shared.removeEvents(key: subject.calendarKey)   // via anche dal Calendario
        }
        isDeleting = true
        dismiss()
        context.delete(subject)
        try? context.save()
    }
}

// MARK: - Selettore Today / Week / Month (capsula bianca come nello Sketch)

struct DetailTabPicker: View {
    @Binding var selection: DetailTab

    var body: some View {
        HStack(spacing: 4) {
            ForEach(DetailTab.allCases) { tab in
                let isSelected = tab == selection
                Button {
                    selection = tab
                } label: {
                    Text(tab.title)
                        .font(AppFont.didascalia.weight(isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? AppColor.celeste : Color.primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .background(isSelected ? Color(.systemGray5) : Color.clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(AppColor.superficie, in: Capsule())
    }
}

// MARK: - Fumetto della mascotte che sbuca

struct SpeechBubble: View {
    let text: String
    var fontSize: CGFloat = 12
    /// Dove sta la codina (verso la mascotte).
    var tail: Alignment = .bottomTrailing

    var body: some View {
        Text(text)
            .font(.system(size: fontSize, weight: .semibold))
            .foregroundStyle(Color.black)
            .multilineTextAlignment(.center)
            .fixedSize()
            .padding(.horizontal, fontSize * 1.4)
            .padding(.vertical, fontSize * 1.1)
            .background {
                Ellipse()
                    .fill(Color.white)
                    .overlay(Ellipse().stroke(Color.black, lineWidth: 1))
            }
            // Codina del fumetto verso la mascotte
            .overlay(alignment: tail) {
                Circle()
                    .fill(Color.white)
                    .overlay(Circle().stroke(Color.black, lineWidth: 1))
                    .frame(width: fontSize * 0.6, height: fontSize * 0.6)
                    .offset(x: tail == .bottomLeading ? -4 : 4, y: 4)
            }
            .accessibilityHidden(true)             // la mascotte è decorativa
    }
}

#Preview {
    let container = HomePreviewData.container
    let subjects = (try? container.mainContext.fetch(FetchDescriptor<Subject>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
    NavigationStack {
        if let first = subjects.first {
            SubjectDetailView(subject: first)
        }
    }
    .modelContainer(container)
}



/// Posizione comune delle due mascotte della schermata della materia
/// (quella sveglia che entra da destra e quella che si addormenta con il Freeze):
/// stessa grandezza, stesso centro e stessa linea dei piedi, così passando
/// dall'una all'altra la mascotte non si sposta. Sta tutta sullo schermo, tra
/// gli anelli e il bordo destro, e diventa più grande se lo schermo è più largo.
struct DetailMascotLayout {
    let screenWidth: CGFloat
    let ringSide: CGFloat

    /// Distanza dal bordo destro dello schermo.
    static let edgeMargin: CGFloat = 8
    /// Altezza del contenitore (i piedi stanno sul suo fondo; ciò che sporge non viene tagliato).
    static let containerHeight: CGFloat = 120
    /// Nello spritesheet "si addormenta" la mascotte sveglia (frame 0) occupa
    /// il 77,3 % della larghezza del frame; centro del corpo e piedi nel frame.
    // Spritesheet "si addormenta" e "si sveglia" (stessa tela 600 × 600): la
    // mascotte sveglia è larga 461 px (0.768), centrata a 0.514, piedi a 0.982.
    static let sleepDrawingWidth: CGFloat = 461.0 / 600
    static let sleepBodyCenterX: CGFloat = 0.514
    static let sleepFeetY: CGFloat = 0.982

    /// Spazio libero tra l'anello esterno e il bordo dello schermo.
    private var gap: CGFloat { screenWidth / 2 - ringSide / 2 }

    /// Altezza della mascotte sveglia (88 pt circa su iPhone Pro, prima era 64).
    /// Calcolata sullo spazio libero, così né lei né il cuscino toccano gli anelli.
    var bodyHeight: CGFloat { min(100, max(64, gap * 0.86)) }
    var bodyWidth: CGFloat { bodyHeight * 1097 / 1055 }
    /// Centro del corpo, uguale per le due mascotte.
    var bodyCenterX: CGFloat { screenWidth - Self.edgeMargin - bodyWidth / 2 }

    /// Fumetto proporzionato alla mascotte, sopra di lei: non arriva mai sopra gli anelli.
    var bubbleSize: CGSize {
        let width = max(56, min(bodyHeight * 1.05, gap - 14))
        return CGSize(width: width, height: width * 453 / 636)
    }

    /// Lato del frame dello spritesheet "si addormenta" alla stessa grandezza.
    var sleepFrameSide: CGFloat { bodyWidth / Self.sleepDrawingWidth }
}

/// Today/Week/Month con il Freeze: la mascotte si addormenta.
/// Frame 0–38 una volta (da sveglia, arriva il cuscino, si addormenta), poi in
/// loop i frame 39–62 (dorme) con le "zzz" disegnate dall'app.
/// Il frame 0 è la stessa posa della mascotte che entra da destra: stessa
/// grandezza e stessa posizione (DetailMascotLayout), quindi non si sposta.
/// Nello spritesheet il corpo resta centrato in tutti i frame (misurato), così
/// anche mentre si sdraia non scivola di lato.
/// La mascotte si sveglia dopo un Freeze (spritesheet "si sveglia", una volta):
/// stessa grandezza, stesso centro e stessi piedi della mascotte che dorme
/// (all'inizio) e di quella che respira (alla fine).
struct WakeUpMascot: View {
    let startedAt: Date
    let ringSide: CGFloat

    var body: some View {
        GeometryReader { geo in
            let layout = DetailMascotLayout(screenWidth: geo.size.width, ringSide: ringSide)
            let sheet = SpriteSheet.wakeUp
            let side = layout.bodyWidth / SpriteSheet.wakeUpDrawingWidth
            if let frames = sheet.frames {
                TimelineView(.animation(minimumInterval: 1 / sheet.fps)) { context in
                    let index = min(frames.count - 1,
                                    max(0, Int(context.date.timeIntervalSince(startedAt) * sheet.fps)))
                    Image(uiImage: frames[index])
                        .resizable()
                        .interpolation(.high)
                        .frame(width: side, height: side)
                        .position(x: layout.bodyCenterX + (0.5 - sheet.metrics.centerX) * side,
                                  y: geo.size.height - sheet.metrics.feetY * side + side / 2)
                }
            }
        }
        .frame(height: DetailMascotLayout.containerHeight)
    }
}

struct FallAsleepMascot: View {
    var startedAt: Date?
    let ringSide: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let fps = 12.0
    private static let introFrames = 39
    private static let loopFrames = 24

    var body: some View {
        GeometryReader { geo in
            let layout = DetailMascotLayout(screenWidth: geo.size.width, ringSide: ringSide)
            let side = layout.sleepFrameSide
            let frameCenterX = layout.bodyCenterX + (0.5 - DetailMascotLayout.sleepBodyCenterX) * side
            let frameCenterY = geo.size.height - DetailMascotLayout.sleepFeetY * side + side / 2
            if let frames = SpriteSheet.fallAsleep.frames, frames.count >= Self.introFrames + Self.loopFrames {
                TimelineView(.animation(minimumInterval: 1 / Self.fps)) { context in
                    let index = reduceMotion
                        ? Self.introFrames
                        : SpriteSheet.introThenLoop(elapsed: startedAt.map { context.date.timeIntervalSince($0) },
                                                    now: context.date, fps: Self.fps,
                                                    introFrames: Self.introFrames, loopFrames: Self.loopFrames)
                    Image(uiImage: frames[index])
                        .resizable()
                        .interpolation(.high)
                        .frame(width: side, height: side)
                        .position(x: frameCenterX, y: frameCenterY)
                }
            } else {
                // Senza spritesheet: la mascotte che dorme di prima, alla stessa altezza.
                let height = layout.bodyHeight
                let boxWidth = height / MascotView.heightPerHat * MascotView.widthPerHat
                MascotSlot(state: .sleeping, size: CGSize(width: boxWidth, height: height))
                    .position(x: layout.bodyCenterX, y: geo.size.height - height / 2)
            }
        }
        .frame(height: DetailMascotLayout.containerHeight)
    }
}
