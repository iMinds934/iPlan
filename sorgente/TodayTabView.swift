//
//  TodayTabView.swift
//  Step E1 – Scheda "Today" del dettaglio materia
//
//  Data di oggi e card colorata con le task da spuntare (come le liste di Note:
//  la task spuntata scivola in fondo e la prossima sale in cima).
//  Finite tutte le task, la card diventa "All tasks completed for today" con un
//  timer di 12 h: allo zero compaiono le task del giorno successivo del piano
//  (e così via: finito il giorno 2, il giorno 3 arriva dopo altre 12 h).
//  "Skip" (in basso a destra) le mostra subito, ma si può usare una sola
//  volta al giorno: dopo, anche lo stesso giorno, si aspettano le 12 h.
//  Il giorno attivo è il primo giorno del piano non ancora completato.
//  Spuntata l'ultima task dell'ultimo giorno del piano → il premio di fine
//  sessione (coppa, Kappy che esulta, coriandoli: StudyCompleteCelebration).
//  Il giorno dell'esame la task del giorno è l'esame ("Exam: <materia>") con
//  la spunta accanto; spuntata → sulla mappa la mascotte salta sul trofeo.
//  In fondo: "Delete Subject" per eliminare la materia (e il suo anello).
//  Sotto: la mini-mappa "Your Progress".
//  I bottoni Modify / Freeze (o Start) Session stanno in basso (SessionButtons).
//  I minuti di ogni task arrivano dal planner (più avanti da Apple Intelligence).
//

import SwiftUI
import SwiftData

struct TodayTabView: View {
    let subject: Subject
    /// "Adesso", aggiornato ogni minuto dal dettaglio materia.
    var now: Date = .now
    /// Chiamata dopo una spunta (non quando si toglie): task fatte e totali di oggi.
    var onTaskCompleted: (_ done: Int, _ total: Int) -> Void
    var onOpenMap: () -> Void
    /// Chiamata quando l'eliminazione è confermata.
    var onDelete: () -> Void = {}
    /// Chiamata quando si spunta l'esame.
    var onExamCompleted: () -> Void = {}
    /// Chiamata quando si spunta l'ultima task dell'ultimo giorno del piano (il premio).
    var onStudyFinished: () -> Void = {}
    @State private var showDeleteConfirm = false

    private var state: PlanDayState { subject.activePlanDay(at: now) }
    private var tasks: [StudyTask] { state.tasks }

    /// Prima le task da fare (nell'ordine del piano), poi quelle fatte
    /// (nell'ordine in cui sono state spuntate).
    private var orderedTasks: [StudyTask] {
        let todo = tasks.filter { !$0.isCompleted }
        let done = tasks.filter(\.isCompleted)
            .sorted { ($0.completedAt ?? .distantPast) < ($1.completedAt ?? .distantPast) }
        return todo + done
    }
    private var completedCount: Int { tasks.filter(\.isCompleted).count }
    private var allDone: Bool { !tasks.isEmpty && completedCount == tasks.count }
    private var accent: Color { Color.subjectFill(subject.colorHex) }   // riquadro con testo bianco
    private var cardColor: Color { subject.isFrozen ? AppColor.congelatoBanner : accent }

    var body: some View {
        VStack(spacing: AppSpacing.medio) {
            Text(now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .font(AppFont.didascalia)
                .foregroundStyle(.secondary)

            taskCard
                .tutorialTarget(.todayCard)

            ProgressMapCard(subject: subject, now: now, action: onOpenMap)
                .tutorialTarget(.map)
                .id(TutorialTarget.map)

            // In fondo alla pagina, come "Delete Contact" in Contatti.
            Button(role: .destructive) { showDeleteConfirm = true } label: {
                Label("Delete Subject", systemImage: "trash")
                    .font(AppFont.corpo)
                    .foregroundStyle(Color.red)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
            }
            .buttonStyle(.plain)
            // La conferma è agganciata al tasto: su iOS 26 compare come popover
            // che parte da "Delete Subject" (non sopra la barra Today/Week/Month).
            .confirmationDialog(Text("Delete \(subject.name)?"),
                                isPresented: $showDeleteConfirm,
                                titleVisibility: .visible) {
                Button("Delete Subject", role: .destructive, action: onDelete)
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("Its ring, study plan and progress will be deleted. This can't be undone.")
            }
            .frozenLook(subject.isFrozen)       // da congelata non si elimina
            .padding(.top, AppSpacing.piccolo)
        }
    }

    // MARK: Task di oggi

    // MARK: Altezze fisse (il banner della mappa sotto non si sposta)

    private let rowHeight: CGFloat = 48

    /// Stessa altezza per la lista e per "All tasks completed": quando si passa
    /// da una all'altra (anche allo sblocco del giorno dopo) nulla sotto si muove.
    private func cardHeight(rows: Int) -> CGFloat {
        max(152, CGFloat(rows) * rowHeight + 8)
    }

    /// Altezza della card "All tasks completed": quella di 3 task, qualunque
    /// sia il numero di task del giorno.
    static let completedRows = 3

    /// Animazione della card completata solo se l'ultima spunta è appena avvenuta.
    private var justCompleted: Bool {
        guard let last = tasks.compactMap(\.completedAt).max() else { return false }
        return now.timeIntervalSince(last) < 5
    }

    /// Il giorno dell'esame (e dopo averlo spuntato) la task del giorno è l'esame.
    private var showsExam: Bool {
        subject.isExamDay(now) || subject.examCompletedAt != nil
    }

    private var taskCard: some View {
        Group {
            if showsExam {
                examContent
                    .frame(height: cardHeight(rows: Self.completedRows))
            } else if allDone {
                // Sempre compatta (come con 3 task): sotto si rivede la mini mappa.
                CompletedCardContent(unlockText: unlockText, animate: justCompleted)
                    .frame(height: cardHeight(rows: Self.completedRows))
                    .overlay(alignment: .bottomTrailing) { skipButton }
            } else if tasks.isEmpty {
                Text(emptyMessage)
                    .font(AppFont.corpo)
                    .foregroundStyle(Color.white)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .frame(height: cardHeight(rows: 0))
            } else {
                let list = orderedTasks
                VStack(spacing: 0) {
                    ForEach(list) { task in
                        taskRow(task)
                            .overlay(alignment: .top) {
                                if task.persistentModelID != list.first?.persistentModelID {
                                    Rectangle()
                                        .fill(Color.white.opacity(0.5))
                                        .frame(height: 1)
                                }
                            }
                    }
                }
                .padding(.vertical, 4)
                .frame(height: cardHeight(rows: list.count), alignment: .top)
            }
        }
        .padding(.horizontal, AppSpacing.medio)
        .background(cardColor, in: RoundedRectangle(cornerRadius: AppSpacing.raggioCard))
        .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
        .sensoryFeedback(trigger: completedCount) { old, new in
            new > old ? .success : nil
        }
        // Quando l'ultima task è spuntata la card si riduce con un'animazione
        // morbida e la mini mappa risale.
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: allDone)
    }

    /// "Skip" in basso a destra della card completata.
    @ViewBuilder
    private var skipButton: some View {
            if state.canSkip && !subject.isFrozen {
                Button {
                    withAnimation(.snappy) { subject.skipUnlockTimer(at: now) }
                } label: {
                    Text("Skip")
                        .font(AppFont.didascalia.weight(.semibold))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.25), in: Capsule())
                }
                .buttonStyle(.plain)
                .padding(.bottom, 12)
                .accessibilityHint(Text("Shows the next day's tasks now"))
            }
    }

    /// Es. "Day 2 unlocks in 11h 38m" (sotto il minuto: "45s").
    private var unlockText: String {
        guard let unlockAt = state.unlockAt, let next = state.nextIndex else {
            // Dopo il ripasso, i giorni fino all'esame sono liberi.
            return subject.daysLeft > 1
                ? String(localized: "You have completed your study plan! Use the days before the exam to repeat freely.")
                : String(localized: "You have completed your study plan!")
        }
        let seconds = max(0, Int(unlockAt.timeIntervalSince(now).rounded(.up)))
        let h = seconds / 3600, m = (seconds % 3600) / 60, sec = seconds % 60
        let time: String
        if h > 0 { time = "\(h)h \(m)m" }
        else if m > 0 { time = "\(m)m \(sec)s" }
        else { time = "\(sec)s" }
        return String(localized: "Day \(next + 1) unlocks in \(time)")
    }

    private func taskRow(_ task: StudyTask) -> some View {
        Button {
            toggle(task)
        } label: {
            HStack(spacing: AppSpacing.piccolo) {
                Text(task.title)
                    .font(AppFont.didascalia.weight(.medium))
                    .strikethrough(task.isCompleted, color: .white)   // spuntata = barrata
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(task.plannedMinutes.durationText)
                    .font(AppFont.didascalia)
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18))
            }
            .foregroundStyle(Color.white)
            .frame(height: rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(subject.isFrozen)
        .accessibilityLabel(Text("\(task.title), \(task.plannedMinutes.durationText)"))
        .accessibilityAddTraits(task.isCompleted ? .isSelected : [])
    }

    // MARK: Esame

    /// "Exam day! Good luck." e la task "Exam: <materia>" con la spunta.
    private var examContent: some View {
        let done = subject.examCompletedAt != nil
        return VStack(spacing: AppSpacing.piccolo) {
            Image(systemName: done ? "trophy.fill" : "graduationcap.fill")
                .font(.system(size: 30))
                .contentTransition(.symbolEffect(.replace))
            Text(done ? LocalizedStringKey("Exam done! Well done.") : LocalizedStringKey("Exam day! Good luck."))
                .font(AppFont.corpoBold)
            Button(action: toggleExam) {
                HStack(spacing: AppSpacing.piccolo) {
                    Text("Exam: \(subject.name)")
                        .font(AppFont.didascalia.weight(.medium))
                        .strikethrough(done, color: .white)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: done ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 18))
                }
                .padding(.horizontal, 12)
                .frame(height: 40)
                .background(Color.white.opacity(0.18), in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(subject.isFrozen)
            .accessibilityAddTraits(done ? .isSelected : [])
        }
        .foregroundStyle(Color.white)
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.success, trigger: done) { _, new in new }
    }

    private func toggleExam() {
        let willComplete = subject.examCompletedAt == nil
        withAnimation(.snappy) { subject.examCompletedAt = willComplete ? now : nil }
        if willComplete { onExamCompleted() }
    }

    private var emptyMessage: LocalizedStringKey {
        if subject.daysLeft <= 0 { return "Exam day! Good luck." }
        if let start = state.startsOn {
            return "Your study plan starts on \(start.formatted(.dateTime.weekday(.wide).day().month(.wide))).\nUntil then, enjoy your free days!"
        }
        return "No tasks for today.\nEnjoy your break!"
    }

    // MARK: Azioni

    private func toggle(_ task: StudyTask) {
        let willComplete = !task.isCompleted
        withAnimation(.snappy) {
            task.setCompleted(willComplete)
        }
        guard willComplete, task.isCompleted else { return }
        onTaskCompleted(completedCount, tasks.count)
        // Ultima task dell'ultimo giorno di studio: il premio per aver finito.
        if allDone, let index = state.index, index == subject.planDays.count - 1 {
            onStudyFinished()
        }
    }
}

// MARK: - Card "All tasks completed for today" (animata)
//
// Il sigillo entra ruotando con un rimbalzo, i testi salgono e la card fa un
// piccolo "respiro". Si anima solo se l'ultima task è stata appena spuntata.

private struct CompletedCardContent: View {
    let unlockText: String
    let animate: Bool
    @State private var appeared = false

    var body: some View {
        VStack(spacing: AppSpacing.piccolo) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 34))
                .scaleEffect(appeared ? 1 : 0.3)
                .rotationEffect(.degrees(appeared ? 0 : -90))
                .symbolEffect(.bounce, value: appeared)
            Text("All tasks completed for today")
                .font(AppFont.corpoBold)
                .multilineTextAlignment(.center)
                .offset(y: appeared ? 0 : 10)
                .opacity(appeared ? 1 : 0)
            Text(unlockText)
                .font(AppFont.didascalia)
                .opacity(appeared ? 0.85 : 0)
                .multilineTextAlignment(.center)
                .monospacedDigit()
        }
        .foregroundStyle(Color.white)
        .frame(maxWidth: .infinity)
        .scaleEffect(appeared ? 1 : 0.94)
        .accessibilityElement(children: .combine)
        .onAppear {
            guard animate else { appeared = true; return }
            withAnimation(.spring(response: 0.55, dampingFraction: 0.6)) { appeared = true }
        }
    }
}

// MARK: - Giorni del piano e giorno attivo

/// Il giorno mostrato in Today.
struct PlanDayState {
    var index: Int?             // indice del giorno nel piano (0 = Day 1)
    var tasks: [StudyTask]      // le sue task
    var unlockAt: Date?         // se c'è: timer verso il giorno dopo
    var nextIndex: Int?         // il giorno che si sbloccherà
    var canSkip = false         // "Skip" disponibile
    var startsOn: Date?         // il piano comincia più avanti (giorni liberi prima)

    var progress: Double { Subject.weightedProgress(tasks) }
}

extension Subject {
    /// Oggi è il giorno dell'esame.
    func isExamDay(_ now: Date = .now) -> Bool {
        Calendar.current.isDate(now, inSameDayAs: examDate)
    }

    /// Timer tra la fine di un giorno e lo sblocco del successivo.
    static let unlockDelay: TimeInterval = 12 * 60 * 60

    /// I giorni che hanno almeno una task, in ordine (Day 1, Day 2, ...).
    var planDays: [Date] {
        Array(Set(tasks.map(\.day))).sorted()
    }

    func isPlanDayComplete(_ day: Date) -> Bool {
        let list = tasks(on: day)
        return !list.isEmpty && list.allSatisfy(\.isCompleted)
    }

    /// Giorno attivo = primo giorno del piano non ancora completato
    /// (le task saltate restano finché non si completano).
    /// Finito un giorno il successivo si sblocca sempre dopo 12 h (qualunque sia
    /// la sua data nel piano); "Skip" lo sblocca subito, una volta al giorno.
    func activePlanDay(at now: Date = .now) -> PlanDayState {
        let days = planDays
        guard !days.isEmpty else { return PlanDayState(index: nil, tasks: []) }

        // Il piano parte più avanti (si comincia il più tardi possibile):
        // Day 1 si vede dal giorno prima, come gli altri giorni.
        if let first = days.first, tasks(on: first).allSatisfy({ !$0.isCompleted }),
           let dayBefore = Calendar.current.date(byAdding: .day, value: -1, to: first),
           now.startOfDay < dayBefore {
            return PlanDayState(index: nil, tasks: [], startsOn: first)
        }

        guard let current = days.firstIndex(where: { !isPlanDayComplete($0) }) else {
            // Piano finito: resta l'ultimo giorno, completato.
            let last = days.count - 1
            return PlanDayState(index: last, tasks: tasks(on: days[last]))
        }

        if current > 0 {
            let previous = tasks(on: days[current - 1])
            if let finishedAt = previous.compactMap(\.completedAt).max() {
                let calendar = Calendar.current
                let nextDay = days[current]
                // "Skip" una sola volta al giorno (di calendario).
                let canSkip = !(lastSkipAt.map { calendar.isDate($0, inSameDayAs: now) } ?? false)
                let skipped = skippedUnlockDay.map { calendar.isDate($0, inSameDayAs: nextDay) } ?? false
                let unlockAt = finishedAt.addingTimeInterval(Self.unlockDelay)

                if !skipped && now < unlockAt {
                    return PlanDayState(index: current - 1, tasks: previous,
                                        unlockAt: unlockAt, nextIndex: current,
                                        canSkip: canSkip)
                }
            }
        }
        return PlanDayState(index: current, tasks: tasks(on: days[current]))
    }

    /// "Skip": mostra subito le task del giorno successivo.
    func skipUnlockTimer(at now: Date = .now) {
        guard !isFrozen else { return }
        let state = activePlanDay(at: now)
        guard state.canSkip, let next = state.nextIndex else { return }
        skippedUnlockDay = planDays[next]
        lastSkipAt = now
    }
}

// MARK: - Bottoni in basso: Modify Session / Freeze (o Start) Session

struct SessionButtons: View {
    let subject: Subject
    var onModify: () -> Void

    private var accent: Color { Color.subjectFill(subject.colorHex) }   // testo dei bottoni

    var body: some View {
        HStack(spacing: 12) {
            pillButton("Modify Session",
                       color: subject.isFrozen ? Color.primary : accent,
                       action: onModify)
                .frozenLook(subject.isFrozen)
                .tutorialTarget(.modify)

            // Resta attivo da congelata: serve per riprendere.
            pillButton(subject.isFrozen ? "Start Session" : "Freeze Session",
                       color: subject.isFrozen ? Color.primary : accent) {
                // I colori virano al grigio (o tornano) e la mascotte si
                // addormenta (o si sveglia) con un passaggio graduale.
                withAnimation(.easeInOut(duration: 1.0)) {
                    if subject.isFrozen { subject.resume() } else { subject.freeze() }
                }
            }
            .tutorialTarget(.freeze)
        }
    }

    private func pillButton(_ title: LocalizedStringKey,
                            color: Color,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(AppFont.corpoBold)
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(AppColor.superficie, in: Capsule())
                .shadow(color: .black.opacity(0.06), radius: 8, y: 2)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Mini-mappa "Your Progress"
//
// Un pezzo del sentiero con 4 giorni alla volta. Il sentiero è continuo:
// la mascotte cammina da un giorno all'altro e, arrivata all'ultimo giorno
// visibile, il sentiero scorre verso sinistra di 3 giorni, lasciando visibile
// il giorno appena completato (finestre 1–4, 4–7, 7–10, ...).
// Il banner resta fermo: si muovono solo la mascotte e il sentiero.
// Allo sblocco: la stella sparisce → la mascotte cammina → il lucchetto
// successivo si apre e diventa stella (vedi MapNodes.swift).
// Toccandola si apre la mappa completa.

struct ProgressMapCard: View {
    let subject: Subject
    var now: Date = .now
    var action: () -> Void

    @State private var animator = MapAnimator()
    @State private var windowStart = 0
    @State private var isSetUp = false

    /// Altezze a zig-zag dei nodi, come nello Sketch (si ripetono lungo il sentiero).
    private let offsets: [CGFloat] = [10, 40, 4, 32]
    private let visibleDays = 4
    private let nodeSize: CGFloat = 26
    private let mapName = "mini"

    private var accent: Color { Color.subject(subject.colorHex) }
    private var planDays: [Date] { subject.planDays }
    private var frozenSaturation: Double { subject.isFrozen ? 0 : 1 }

    /// Il trofeo sta sull'ultimo giorno di studio.
    private var lastIndex: Int { max(planDays.count - 1, 0) }

    /// Giorno attivo di Today; esame spuntato → il trofeo.
    private var currentIndex: Int? {
        subject.examCompletedAt != nil ? lastIndex : subject.activePlanDay(at: now).index
    }

    /// Prima casella della finestra che contiene il giorno (0, 3, 6, 9, ...).
    private func windowStart(for index: Int) -> Int {
        let start = index <= 3 ? 0 : 3 * ((index - 1) / 3)
        return min(start, max(0, planDays.count - visibleDays))
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Your Progress")
                    .font(AppFont.corpoBold)
                    .foregroundStyle(Color.primary)
                    .padding([.horizontal, .top], AppSpacing.medio)
                trail
                    .padding(.bottom, AppSpacing.medio)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 170)                     // altezza fissa: il banner non si muove
            // Con Freeze diventa grigio tutto tranne la mascotte (vedi `trail`).
            .background(alignment: .topTrailing) {
                Image(systemName: "cloud.fill")
                    .font(.system(size: 46))
                    .foregroundStyle(AppColor.nuvola)
                    .padding(10)
                    .saturation(frozenSaturation)
            }
            .background(alignment: .bottomLeading) {
                Image(systemName: "cloud.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(AppColor.nuvola.opacity(0.8))
                    .offset(x: 10, y: 22)
                    .saturation(frozenSaturation)
            }
            .background { AppColor.sfondoMappa.saturation(frozenSaturation) }
            .clipShape(RoundedRectangle(cornerRadius: AppSpacing.raggioCard))
            .shadow(color: .black.opacity(0.06), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(accessibilityText))
        .accessibilityHint(Text("Opens your progress map"))
        .onAppear(perform: setUp)
        .onChange(of: currentIndex) { _, newValue in
            guard isSetUp, let newValue else { return }
            Task { await walk(to: newValue) }
        }
    }

    private var accessibilityText: String {
        guard let current = currentIndex else { return String(localized: "Your Progress") }
        return String(localized: "Your Progress: day \(current + 1) of \(planDays.count)")
    }

    // MARK: Sentiero continuo

    private var trail: some View {
        GeometryReader { geo in
            let days = planDays
            let step = geo.size.width / CGFloat(visibleDays)
            let points = days.indices.map { i in
                CGPoint(x: step * (CGFloat(i) + 0.5), y: offsets[i % offsets.count] + 40)
            }

            ZStack(alignment: .topLeading) {
                TrailCurve.path(through: points)
                    .stroke(Color.secondary.opacity(0.35),
                            style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [2, 5]))

                ForEach(days.indices, id: \.self) { i in
                    nodeView(i, look: animator.look(i, isDone: { subject.isPlanDayComplete(days[$0]) },
                                                    examIndex: days.count - 1))
                        .position(x: points[i].x, y: points[i].y + 6)
                        .saturation(frozenSaturation)
                }

                if !points.isEmpty {
                    MascotWalker(progress: animator.mascotProgress, points: points,
                                 height: 34, lift: 8, isWalking: animator.isWalking,
                                 isFrozen: subject.isFrozen)
                        .zIndex(1)      // sempre davanti ai pallini
                }
            }
            .frame(width: step * CGFloat(max(days.count, visibleDays)), height: geo.size.height,
                   alignment: .topLeading)
            .offset(x: -step * CGFloat(windowStart))
        }
        .frame(height: 116)
        .clipped()
        .accessibilityHidden(true)
    }

    private func nodeView(_ index: Int, look: MapNodeLook) -> some View {
        VStack(spacing: 3) {
            MapNodeCircle(look: look, size: nodeSize, accent: accent)
            Text("Day \(index + 1)")
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.secondary)
        }
    }

    // MARK: Camminata

    /// Al primo disegno la mascotte parte dall'ultimo giorno visto e, se nel
    /// frattempo si è sbloccato un nuovo giorno, fa la sequenza fin lì.
    private func setUp() {
        guard !isSetUp, let current = currentIndex else { return }
        isSetUp = true
        let seen = MascotMemory.seenIndex(subjectKey: subject.calendarKey, map: mapName) ?? current
        let start = min(seen, current)
        animator.place(at: start)
        windowStart = windowStart(for: start)
        if start < current {
            Task { await walk(to: current) }
        } else {
            MascotMemory.save(current, subjectKey: subject.calendarKey, map: mapName)
        }
    }

    @MainActor
    private func walk(to target: Int) async {
        if target < animator.displayCurrent {
            animator.place(at: target)
            windowStart = windowStart(for: target)
        }
        if subject.examCompletedAt != nil {
            // Esame spuntato: il sentiero mostra il trofeo e la mascotte ci salta.
            let newStart = windowStart(for: target)
            if newStart > windowStart {
                withAnimation(.easeInOut(duration: 0.6)) { windowStart = newStart }
                try? await Task.sleep(for: .milliseconds(650))
            }
            await animator.jump(to: target)
            MascotMemory.save(target, subjectKey: subject.calendarKey, map: mapName)
            return
        }
        await animator.advance(to: target, lastUnlockable: planDays.count - 1,
                               beforeWalk: { next in
            // Arrivata all'ultimo giorno visibile: il sentiero scorre a sinistra.
            let newStart = windowStart(for: next)
            if newStart > windowStart {
                withAnimation(.easeInOut(duration: 0.6)) { windowStart = newStart }
                try? await Task.sleep(for: .milliseconds(650))
            }
        })
        MascotMemory.save(target, subjectKey: subject.calendarKey, map: mapName)
    }
}

#Preview {
    let container = HomePreviewData.container
    let subjects = (try? container.mainContext.fetch(FetchDescriptor<Subject>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
    ScrollView {
        if let first = subjects.first {
            TodayTabView(subject: first, onTaskCompleted: { _, _ in }, onOpenMap: {})
                .padding()
        }
    }
    .background(AppColor.sfondo)
    .modelContainer(container)
}
