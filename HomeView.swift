//
//  HomeView.swift
//  Step D – Home (versione 2: anelli sull'intero piano, massimo 3 materie)
//
//  Senza materie: Wave subito dopo l'onboarding (Kappy si presenta: "Hi, I'm Kappy!"),
//  poi Thinking con "Any exams? Click +".
//  Con materie: saluto, badge dei giorni consecutivi in cui apri l'app (fiocco di
//  neve se tutte le materie sono congelate), mascotte sopra gli anelli,
//  un anello per materia (tocco → dettaglio) e il bottone di Customize Rings.
//  Anello esterno = prima materia creata. Con 3 materie il "+" mostra un avviso.
//
//  Il bilanciamento tra esami avviene da solo quando si crea o modifica un esame.
//
//  Step G – Rientro dopo un'assenza (giorni senza aprire l'app):
//  • 2–6 giorni: anelli grigi e mascotte in basso con "Missed you! Let's start
//    again?". Toccandola (o toccando un anello) si riparte.
//  • 7 giorni o più (settimo incluso): "Rebuild your study plan!" per ogni
//    materia non congelata con l'esame ancora da fare: il piano si rifà da capo.
//

import SwiftUI
import SwiftData

struct HomeView: View {
    let userName: String

    @Query(sort: \Subject.createdAt) private var subjects: [Subject]

    @State private var isGreeting: Bool
    /// Appena finito il benvenuto: la mascotte saluta ("Hi!") e poi, con un
    /// saltello, diventa quella che pensa (spritesheet "saluto a pensa").
    @State private var greetsOnAppear: Bool
    /// Nome salvato: si modifica direttamente da "Hi, …" con la matita.
    @AppStorage(AppStorageKey.userName) private var storedName = ""
    @State private var isEditingName = false
    @State private var nameDraft = ""
    @FocusState private var nameFieldFocused: Bool
    /// Rotazione della mano nel saluto (solo la mano si muove).
    @State private var showCreatePlan = false
    @State private var showCustomizeRings = false
    @State private var showMaxRingsAlert = false
    @State private var selectedSubject: Subject?
    /// Tour guidato di Kappy (vedi Tutorial.swift).
    @AppStorage(TutorialStep.storageKey) private var tutorialStep = TutorialStep.off.rawValue

    // Rientro dopo un'assenza
    @AppStorage("lastActiveDay") private var lastActiveDay: Double = 0
    /// Esame finito ("Continue" nel premio): l'anello da eliminare tornando in Home.
    @AppStorage(RingRemoval.storageKey) private var ringToRemove = ""
    /// L'anello che sta sparendo in questo momento.
    @State private var removingRingKey: String?
    @State private var isRemovingRing = false

    /// Giorni in cui l'app è stata aperta (per la streak).
    @AppStorage(StudyStreak.storageKey) private var openDays: String = ""
    @Environment(\.scenePhase) private var scenePhase
    @State private var showMissedYou = false
    @State private var rebuildQueue: [Subject] = []
    @State private var rebuildSubject: Subject?

    @Environment(\.modelContext) private var context

    /// Giorni di assenza da cui scatta il Rebuild (settimo incluso).
    private let rebuildAfterDays = 7
    /// Giorni di assenza da cui compare "Missed you!".
    private let missedYouAfterDays = 2

    /// Gli anelli mostrano l'avanzamento dell'intero piano (approvato).
    private let ringMetric: HomeRingMetric = .overall

    /// Spazio fisso della mascotte nello stato vuoto (Thinking con fumetto).
    // Stessa grandezza per Wave e Thinking: il fumetto sporge a destra senza uscire dallo schermo.
    private let emptyMascotSize = CGSize(width: 340, height: 160)
    /// Spazio fisso della mascotte sopra gli anelli.
    private let ringsMascotSize = CGSize(width: 110, height: 120)

    init(userName: String, showGreeting: Bool = false) {
        self.userName = userName
        _isGreeting = State(initialValue: showGreeting)
        _greetsOnAppear = State(initialValue: showGreeting)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                if subjects.isEmpty {
                    Spacer(minLength: 0)
                } else {
                    ringsContent
                }
            }
            // Senza esami la mascotte sta al centro di tutto lo schermo
            // (non solo dello spazio sotto l'intestazione).
            .overlay {
                if subjects.isEmpty { emptyState }
            }
            .background(AppColor.sfondo.ignoresSafeArea())
            // Tour: "+", la fiamma della streak, Customize Rings, l'anello (dopo il saluto di Kappy).
            .tutorialOverlay($tutorialStep,
                             showing: subjects.isEmpty ? [.createPlus] : [.streak, .customize, .ring],
                             isEnabled: !isGreeting && !showCreatePlan && selectedSubject == nil)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $selectedSubject) { subject in
                SubjectDetailView(subject: subject)
            }
        }
        .sheet(isPresented: $showCreatePlan, onDismiss: {
            // Tour: modulo chiuso senza creare il piano → di nuovo il "+".
            if subjects.isEmpty && tutorialStep == TutorialStep.form.rawValue {
                tutorialStep = TutorialStep.createPlus.rawValue
            }
        }) {
            CreatePlanView()
        }
        // Tour: creato il primo piano → la streak.
        .onChange(of: subjects.count) { _, count in
            // Il saluto c'è solo la prima volta, non se si torna senza esami.
            if count > 0 { greetsOnAppear = false }
            if count > 0 && tutorialStep == TutorialStep.form.rawValue {
                tutorialStep = TutorialStep.streak.rawValue
            }
        }
        .sheet(isPresented: $showCustomizeRings) {
            CustomizeRingsSheet(subjects: subjects, metric: ringMetric)
        }
        .alert("Max rings reached", isPresented: $showMaxRingsAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("You can follow up to \(SubjectPalette.maxSubjects) exams at the same time.")
        }
        .sheet(item: $rebuildSubject, onDismiss: showNextRebuild) { subject in
            EditPlanView(subject: subject, mode: .rebuild)
        }
        .task {
            guard isGreeting else { return }
            // Il saluto dura quanto lo spritesheet (17 frame a 12 fps, circa
            // 1,4 s): poi la mascotte pensa e può partire il tour.
            let sheet = SpriteSheet.waveToThink
            try? await Task.sleep(for: .seconds(Double(sheet.frameCount) / sheet.fps))
            isGreeting = false
        }
        .onAppear(perform: checkAbsence)
        .onAppear(perform: removeFinishedRing)
        .onChange(of: ringToRemove) { _, _ in removeFinishedRing() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { checkAbsence() }
        }
    }

    // MARK: Rientro dopo un'assenza

    private func checkAbsence() {
        let today = Date.now.startOfDay
        // Streak: oggi l'app è stata aperta.
        openDays = StudyStreak.registering(today, in: openDays)
        defer { lastActiveDay = today.timeIntervalSince1970 }
        guard lastActiveDay > 0, !subjects.isEmpty else { return }

        let last = Date(timeIntervalSince1970: lastActiveDay)
        let gap = Calendar.current.dateComponents([.day], from: last, to: today).day ?? 0

        if gap >= rebuildAfterDays {
            rebuildQueue = subjects.filter { !$0.isFrozen && $0.daysLeft > 0 }
            showMissedYou = false
            showNextRebuild()
        } else if gap >= missedYouAfterDays {
            showMissedYou = true
        }
    }

    /// Un Rebuild alla volta, una materia dopo l'altra.
    private func showNextRebuild() {
        guard !rebuildQueue.isEmpty else { return }
        rebuildSubject = rebuildQueue.removeFirst()
    }

    /// Anelli grigi durante "Missed you!" e finché c'è un Rebuild da fare.
    private var isAwayLook: Bool { showMissedYou || rebuildSubject != nil }

    // MARK: Intestazione

    /// Nome mostrato: quello salvato, oppure "User" (o il nome delle anteprime).
    private var displayName: String { storedName.isEmpty ? userName : storedName }

    /// "Hi, Marco." con la matita; toccandola il nome diventa una casella di testo.
    private var greeting: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if isEditingName {
                Text("Hi,")
                    .font(AppFont.titoloGrande)
                // La casella è larga quanto il testo: il ✓ segue il nome mentre scrivi.
                ZStack(alignment: .leading) {
                    Text(nameDraft.isEmpty ? String(localized: "Your name") : nameDraft)
                        .font(AppFont.titoloGrande)
                        .lineLimit(1)
                        .padding(.trailing, 2)
                        .hidden()
                    TextField("Your name", text: $nameDraft)
                        .font(AppFont.titoloGrande)
                        .textContentType(.givenName)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .focused($nameFieldFocused)
                        .onSubmit(saveName)
                        .onAppear { nameFieldFocused = true }   // tastiera subito aperta
                }
                .fixedSize(horizontal: true, vertical: false)
                Button(action: saveName) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(AppColor.celeste)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Done"))
            } else {
                Text("Hi, \(displayName).")
                    .font(AppFont.titoloGrande)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Button {
                    nameDraft = storedName
                    withAnimation(.snappy) { isEditingName = true }
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(6)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Edit name"))
            }
        }
        .onChange(of: nameFieldFocused) { _, focused in
            // Toccando fuori dalla casella il nome si salva.
            if !focused && isEditingName { saveName() }
        }
    }

    /// Salva il nome (vuoto = "User") e torna al testo normale.
    private func saveName() {
        storedName = nameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        nameFieldFocused = false
        withAnimation(.snappy) { isEditingName = false }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: AppSpacing.piccolo) {
            HStack(alignment: .top) {
                greeting
                Spacer()
                circleButton("plus", label: "Create a study plan") {
                    if subjects.count >= SubjectPalette.maxSubjects {
                        showMaxRingsAlert = true
                    } else {
                        if tutorialStep == TutorialStep.createPlus.rawValue {
                            tutorialStep = TutorialStep.form.rawValue
                        }
                        showCreatePlan = true
                    }
                }
                .tutorialTarget(.plus)
            }
            // Sempre visibile: a 0 solo la fiamma, poi il conteggio dei giorni.
            streakBadge(StudyStreak.days(from: openDays))
                .tutorialTarget(.streak)
        }
        .padding(.horizontal, AppSpacing.medio)
        .padding(.top, AppSpacing.piccolo)
    }

    /// Tutte le materie congelate → il fuoco diventa un fiocco di neve.
    private var isStreakFrozen: Bool {
        !subjects.isEmpty && subjects.allSatisfy(\.isFrozen)
    }

    private func streakBadge(_ days: Int) -> some View {
        // Animazioni (Step T): quando i giorni aumentano il fuoco rimbalza e il
        // numero scorre; con il Freeze il fuoco si trasforma in fiocco di neve.
        HStack(spacing: 4) {
            Image(systemName: isStreakFrozen ? "snowflake" : "flame.fill")
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: days)
            if days > 0 {
                Text(days == 1 ? "1 Day" : "\(days) Days")
                    .contentTransition(.numericText(value: Double(days)))
            }
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.6), value: days)
        .animation(.easeInOut(duration: 0.5), value: isStreakFrozen)
        .font(AppFont.didascalia.weight(.semibold))
        .foregroundStyle(isStreakFrozen ? AppColor.congelatoBanner : AppColor.arancione)
        .padding(.horizontal, 12)
        .frame(height: 30)
        .background(Color(.systemGray5), in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(isStreakFrozen ? "Streak paused: \(days) days" : "Streak: \(days) days"))
    }

    // MARK: Nessuna materia

    /// Senza esami la mascotte che pensa (con la nuvoletta) sta al centro
    /// dello schermo, in orizzontale e in verticale.
    private var emptyState: some View {
        VStack {
            Spacer()
            // Una sola animazione continua: saluto → saltello → pensa (stesso
            // frame 640 × 488, stesse misure), quindi niente dissolvenze.
            MascotSlot(state: .thinking,
                       message: String(localized: "Any exams?\nClick \"+\""),
                       size: emptyMascotSize,
                       greeting: greetsOnAppear ? String(localized: "Hi!") : nil)
                // Il cappello è al centro dello slot, la nuvoletta sporge a destra:
                // si sposta tutto a sinistra perché la scena intera sia centrata.
                .offset(x: thinkingCenteringOffset)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Quanto spostare la mascotte che pensa perché mascotte + nuvoletta
    /// stiano al centro (in punti, per l'altezza dello slot della Home).
    private var thinkingCenteringOffset: CGFloat {
        MascotView.thinkingCenteringOffset(height: emptyMascotSize.height)
    }

    // MARK: Anello di un esame finito

    /// Tornati in Home dopo "Continue" nel premio, l'anello dell'esame si
    /// riavvolge e svanisce sotto gli occhi dell'utente; poi la materia viene
    /// eliminata e gli altri anelli si allargano a prendere il posto.
    private func removeFinishedRing() {
        let key = ringToRemove
        guard !key.isEmpty, removingRingKey == nil, !isRemovingRing else { return }
        guard let subject = subjects.first(where: { $0.calendarKey == key }) else {
            ringToRemove = ""
            return
        }
        isRemovingRing = true       // onAppear e onChange possono arrivare insieme: una volta sola
        Task { @MainActor in
            // Il tempo di chiudere la schermata della materia e vedere la Home.
            try? await Task.sleep(for: .milliseconds(600))
            // L'anello lascia il posto a FarewellRing: pieno, giro di luce, svanisce.
            removingRingKey = key
            try? await Task.sleep(for: .seconds(RingRemoval.duration + 0.1))
            // Via la materia: gli altri anelli si allargano a prendere il posto.
            withAnimation(.spring(response: 0.6, dampingFraction: 0.85)) {
                context.delete(subject)
                try? context.save()
            }
            removingRingKey = nil
            ringToRemove = ""
            isRemovingRing = false
        }
    }

    // MARK: Con materie

    private var ringsContent: some View {
        VStack(spacing: 0) {
            Spacer(minLength: AppSpacing.medio)

            // La mascotte "poggia" sull'anello esterno, senza coprirlo.
            // Durante "Missed you!" la mascotte sta in basso: qui resta lo spazio.
            // Tutte le mascotte della Home: piedi sull'anello esterno, al centro.
            if showMissedYou {
                missedYou
            } else if isAwayLook || mascotState == .sleeping {
                // Con il Freeze la mascotte dorme DENTRO gli anelli (vedi sotto):
                // qui resta lo spazio, così gli anelli non si spostano.
                Color.clear.frame(width: ringsMascotSize.width, height: ringsMascotSize.height)
            } else {
                MascotSlot(state: mascotState, size: ringsMascotSize)
            }

            ConcentricRingsView(rings: ringData) { index in
                guard subjects.indices.contains(index) else { return }
                showMissedYou = false
                selectedSubject = subjects[index]
            }
            .tutorialTarget(.ring)
            .overlay {
                if mascotState == .sleeping && !isAwayLook && !showMissedYou {
                    SleepingOnRing(ringCount: ringData.count,
                                   maxFrameWidth: ringsMascotSize.height / MascotView.heightPerHat
                                       / SpriteSheet.sleeping.metrics.hatWidth)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: 360)
            .padding(.horizontal, AppSpacing.grande)

            Spacer()

            HStack(alignment: .bottom) {
                Spacer()
                VStack(spacing: AppSpacing.piccolo) {
                    circleButton("slider.horizontal.3", label: "Customize rings") {
                        showCustomizeRings = true
                    }
                    .tutorialTarget(.customize)
                }
            }
            .padding(.horizontal, AppSpacing.medio)
            .padding(.bottom, AppSpacing.piccolo)
        }
    }

    /// Mascotte sull'anello con il fumetto: toccandola si riparte.
    private var missedYou: some View {
        Button {
            showMissedYou = false
        } label: {
            // La mascotte resta al centro sull'anello; il fumetto le sta accanto.
            MascotSlot(state: .idle, size: ringsMascotSize)
                .overlay(alignment: .topLeading) {
                    SpeechBubble(text: String(localized: "Missed you!\nLet's start again?"),
                                 fontSize: 13, tail: .bottomLeading)
                        .fixedSize()
                        .alignmentGuide(.leading) { _ in -ringsMascotSize.width * 0.8 }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Missed you! Let's start again"))
    }

    /// Reading come in Sketch; Sleeping se tutte le materie sono congelate.
    private var mascotState: MascotState {
        subjects.allSatisfy(\.isFrozen) ? .sleeping : .reading
    }

    /// Un anello per ogni materia creata, niente anelli vuoti.
    /// La prima creata sta all'esterno, le successive verso il centro.
    private var ringData: [RingData] {
        subjects.map { subject -> RingData in
            // Id stabile (non l'indice): quando un anello viene eliminato,
            // gli altri si allargano con un'animazione invece di cambiare identità.
            let removing = subject.calendarKey == removingRingKey
            return RingData(id: "subject-\(subject.calendarKey)",
                            label: subject.name,
                            progress: removing ? 1 : subject.ringProgress(ringMetric),
                            color: Color.subject(subject.colorHex),
                            iconName: subject.iconName,
                            isFrozen: removing ? false : (subject.isFrozen || isAwayLook),
                            isRemoving: removing)
        }
    }

    // MARK: Bottone tondo grigio ("+" e Customize Rings)

    private func circleButton(_ systemImage: String,
                              label: LocalizedStringKey,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .regular))
                .foregroundStyle(Color.primary)
                .frame(width: 44, height: 44)
                .background(Color(.systemGray5), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }
}

// MARK: - Dati finti per le preview (in memoria)

@MainActor
enum HomePreviewData {
    static let container: ModelContainer = {
        let container = try! ModelContainer(
            for: Subject.self, StudyTask.self, StudySession.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext

        // (nome, colore, icona, titoli delle task di oggi, task completate oggi)
        let specs: [(String, Int, String, [String], Int)] = [
            ("Physics II", 0x4EC2D7, "atom",
             ["Cap. 5: Electric Field · 20 pages", "Cap. 7: Kirchhoff's law · 10 pages",
              "Cap. 10: Maxwell equation · 5 pages"], 1),
            ("Programming", 0xFF821D, "laptopcomputer",
             ["Cap. 2: Scheduling · 20 pages", "Cap. 3: Signal and wait · 10 pages",
              "Cap. 4: Threads · 5 pages"], 0)
        ]
        let minutes = [90, 45, 15]
        for (offset, spec) in specs.enumerated() {
            let exam = Calendar.current.date(byAdding: .day, value: 20 + offset * 5, to: .now)!
            let subject = Subject(name: spec.0, examDate: exam, colorHex: spec.1, iconName: spec.2)
            context.insert(subject)

            // Ieri (completato), oggi e i prossimi 3 giorni
            for dayOffset in -1...3 {
                let day = Calendar.current.date(byAdding: .day, value: dayOffset, to: .now)!
                for (n, title) in spec.3.enumerated() {
                    let task = StudyTask(title: title, day: day,
                                         plannedMinutes: minutes[n], sortOrder: n)
                    context.insert(task)
                    task.subject = subject
                    if dayOffset < 0 || (dayOffset == 0 && n < spec.4) {
                        task.isCompleted = true
                        task.completedAt = day
                    }
                }
            }
        }
        return container
    }()
}

#Preview("With subjects") {
    HomeView(userName: "Marco")
        .modelContainer(HomePreviewData.container)
}

#Preview("With subjects – dark") {
    HomeView(userName: "Marco")
        .modelContainer(HomePreviewData.container)
        .preferredColorScheme(.dark)
}

#Preview("Empty – greeting") {
    HomeView(userName: "Marco", showGreeting: true)
        .modelContainer(for: [Subject.self, StudyTask.self, StudySession.self], inMemory: true)
}

#Preview("Empty") {
    HomeView(userName: "Marco")
        .modelContainer(for: [Subject.self, StudyTask.self, StudySession.self], inMemory: true)
}


/// Freeze in Home: la mascotte dorme appoggiata all'anello più interno
/// (1 anello → sul primo, 2 → sul secondo, 3 → sul terzo). Il cuscino poggia
/// sul bordo interno, in basso, e i piedi finiscono sopra l'anello.
/// Grande quanto la mascotte che legge, rimpicciolita solo se non entra nel
/// cerchio libero al centro (con 3 anelli).
struct SleepingOnRing: View {
    let ringCount: Int
    let maxFrameWidth: CGFloat

    /// Nel frame dello spritesheet: fondo del cuscino, centro del corpo,
    /// larghezza del disegno (misurati sull'immagine).
    private let pillowBottomY: CGFloat = 0.78
    private let bodyCenterX: CGFloat = 0.507
    private let drawingWidth: CGFloat = 0.77

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let innerRadius = ConcentricRingsView.innerDiameter(side: side, count: max(ringCount, 1)) / 2
            let frameWidth = min(maxFrameWidth, innerRadius * 2 / drawingWidth)
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            Group {
                if let frames = SpriteSheet.sleeping.frames {
                    SpriteSheetView(frames: frames, fps: SpriteSheet.sleeping.fps)
                        .overlay { SleepingZzz() }
                } else {
                    Image(MascotState.sleeping.imageName).resizable().interpolation(.high)
                }
            }
            .frame(width: frameWidth, height: frameWidth)
            .position(x: center.x + (0.5 - bodyCenterX) * frameWidth,
                      // fondo del cuscino sul bordo interno dell'anello più interno
                      y: center.y + innerRadius - pillowBottomY * frameWidth + frameWidth / 2)
        }
        .accessibilityHidden(true)
    }
}
