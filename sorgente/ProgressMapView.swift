//
//  ProgressMapView.swift
//  Step F – Mappa completa "Your Progress" (si apre toccando la mini-mappa di Today)
//
//  Tutti i giorni del piano lungo un sentiero tratteggiato bianco che scende a
//  serpentina (righe da sinistra a destra e ritorno, curve morbide), su sfondo
//  azzurro con le nuvole, come nello Sketch. L'ultimo nodo è il giorno
//  dell'esame, con la coppa: i nodi sono i giorni di studio + quello dell'esame,
//  e il sentiero finisce lì. All'apertura si vede subito il giorno della mascotte.
//  Barra in alto trasparente: solo "‹" e il testo "Your Progress".
//  • giorno attivo → mascotte sopra il cerchio (check quando è completato)
//  • giorno dopo   → stella (sblocco animato: vedi MapNodes.swift)
//  • passati       → check se completati, cerchio vuoto se saltati
//  • futuri        → lucchetto
//  • ultimo giorno di studio → coppa (senza scritta "Exam"). Spuntato l'esame
//    in Today, la mascotte salta direttamente sulla coppa.
//  All'apertura la mappa scorre fino al giorno attivo.
//

import SwiftUI
import SwiftData

struct ProgressMapView: View {
    let subject: Subject

    // Mascotte che cammina + sequenza stella / lucchetto (Step S e T)
    @State private var animator = MapAnimator()
    @State private var anchorIndex = 0
    @State private var isSetUp = false
    private let mapName = "full"

    private let nodeSize: CGFloat = 34
    private let trophySize: CGFloat = 46        // la coppa è un po' più grande
    private let rowGap: CGFloat = 210          // distanza tra due righe del sentiero
    private let topInset: CGFloat = 96          // spazio per la mascotte sopra Day 1

    private var accent: Color { Color.subject(subject.colorHex) }
    /// Tour guidato di Kappy: ultimo passo (vedi Tutorial.swift).
    @AppStorage(TutorialStep.storageKey) private var tutorialStep = TutorialStep.off.rawValue

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            map(now: context.date)
        }
        // Tour: la mappa a tutto schermo, Kappy avanza fino all'esame.
        .tutorialOverlay($tutorialStep, showing: [.mapFull])
        .background(AppColor.sfondoMappa.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbarRole(.editor)
        .toolbarBackground(.hidden, for: .navigationBar)   // niente barra né linea sotto
        .modifier(MapTitleBar())
    }

    private func map(now: Date) -> some View {
        let days = subject.planDays
        // Il trofeo sta sull'ultimo giorno di studio (niente nodo "Exam" a parte).
        let lastIndex = max(days.count - 1, 0)
        // Esame spuntato: la mascotte salta sul trofeo (anche se mancavano giorni).
        let current = subject.examCompletedAt != nil ? lastIndex : (subject.activePlanDay(at: now).index ?? 0)

        return ScrollViewReader { proxy in
            ScrollView {
                GeometryReader { geo in
                    let points = (0...lastIndex).map { point(for: $0, width: geo.size.width) }
                    ZStack(alignment: .topLeading) {
                        // Con Freeze diventa grigio tutto tranne la mascotte.
                        Group {
                            clouds(width: geo.size.width, rows: lastIndex / 4 + 1)

                            trail(through: points, width: geo.size.width)
                                .stroke(AppColor.sentiero,
                                        style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [7, 7]))

                            ForEach(0...lastIndex, id: \.self) { i in
                                let look = animator.look(i, isDone: { subject.isPlanDayComplete(days[$0]) },
                                                         examIndex: lastIndex)
                                nodeView(index: i, look: look, isLast: i == lastIndex)
                                    .position(points[i])
                            }
                        }
                        .saturation(subject.isFrozen ? 0 : 1)

                        // La mascotte cammina sul sentiero; il trofeo lo raggiunge con un
                        // salto quando l'esame è spuntato.
                        MascotWalker(progress: animator.mascotProgress,
                                     points: points,
                                     height: 52, lift: 19,
                                     isWalking: animator.isWalking,
                                     isFrozen: subject.isFrozen)
                        .zIndex(1)      // sempre davanti ai pallini
                    }
                }
                .frame(height: point(for: lastIndex, width: 300).y + 120)
                .overlay(alignment: .topLeading) {
                    // Ancora invisibile sul giorno della mascotte (posizione nel layout,
                    // così ScrollViewReader la trova).
                    Color.clear
                        .frame(width: 1, height: 1)
                        .id("mascot")
                        .padding(.top, point(for: anchorIndex, width: 300).y)
                }
            }
            .scrollIndicators(.hidden)
            .task {
                // Si apre sul giorno a cui era rimasta la mascotte l'ultima volta;
                // se nel frattempo si è sbloccato un giorno nuovo, fa la sequenza fin lì.
                guard !isSetUp else { return }
                isSetUp = true
                let seen = MascotMemory.seenIndex(subjectKey: subject.calendarKey, map: mapName) ?? current
                let start = min(seen, current)
                animator.place(at: start)
                anchorIndex = start
                try? await Task.sleep(for: .milliseconds(50))
                proxy.scrollTo("mascot", anchor: .center)
                await walk(to: current, proxy: proxy, lastDay: lastIndex)
            }
            .onChange(of: current) { _, newValue in
                guard isSetUp else { return }
                Task { await walk(to: newValue, proxy: proxy, lastDay: lastIndex) }
            }
        }
    }

    /// Sequenza fino al giorno `target`; la mappa segue la mascotte.
    @MainActor
    private func walk(to target: Int, proxy: ScrollViewProxy, lastDay: Int) async {
        if target < animator.displayCurrent {
            animator.place(at: target)
            anchorIndex = target
        }
        if subject.examCompletedAt != nil {
            // Esame spuntato: salto diretto sul trofeo, senza passare dai giorni.
            await animator.jump(to: target, duringJump: { next in
                anchorIndex = next
                proxy.scrollTo("mascot", anchor: .center)
            })
        } else {
            await animator.advance(to: target, lastUnlockable: lastDay, duringWalk: { next in
                anchorIndex = next
                proxy.scrollTo("mascot", anchor: .center)
            })
        }
        MascotMemory.save(target, subjectKey: subject.calendarKey, map: mapName)
    }

    // MARK: Sentiero

    /// Righe di 4 giorni: la prima va da sinistra a destra, poi il sentiero
    /// gira sul bordo e la riga dopo torna indietro, e così via.
    /// Dentro la riga i nodi ondeggiano un po' su e giù.
    private func point(for index: Int, width: CGFloat) -> CGPoint {
        let row = index / 4
        let pos = index % 4
        let leftToRight = row.isMultiple(of: 2)

        let edge: CGFloat = 0.14
        let xs: [CGFloat] = [edge, 0.38, 0.62, 0.86]
        var fx = leftToRight ? xs[pos] : 1 - xs[pos]
        var y = topInset + CGFloat(row) * rowGap

        if pos == 0 && row > 0 {
            // Nodo di curva: sul bordo, a metà tra le due righe.
            fx = leftToRight ? 0.10 : 0.90
            y -= rowGap * 0.42
        } else {
            let wave: [CGFloat] = [0, -28, 12, -14]
            y += leftToRight ? wave[pos] : -wave[pos] * 0.6
        }
        return CGPoint(x: width * fx, y: y)
    }

    /// Curva morbida che passa per tutti i nodi (spline di Catmull-Rom):
    /// entra dal bordo sinistro e finisce sul giorno dell'esame.
    private func trail(through points: [CGPoint], width: CGFloat) -> Path {
        guard let first = points.first else { return Path() }
        let start = CGPoint(x: -20, y: first.y + 10)
        let all = [start] + points      // finisce sul giorno dell'esame

        return Path { p in
            p.move(to: all[0])
            for i in 0..<(all.count - 1) {
                let p0 = all[max(i - 1, 0)]
                let p1 = all[i]
                let p2 = all[i + 1]
                let p3 = all[min(i + 2, all.count - 1)]
                let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
                let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
                p.addCurve(to: p2, control1: c1, control2: c2)
            }
        }
    }

    private func clouds(width: CGFloat, rows: Int) -> some View {
        ForEach(0..<max(rows, 1), id: \.self) { i in
            Image(systemName: "cloud.fill")
                .font(.system(size: i.isMultiple(of: 2) ? 110 : 80))
                .foregroundStyle(AppColor.nuvola.opacity(i.isMultiple(of: 2) ? 0.85 : 0.6))
                .position(x: i.isMultiple(of: 2) ? width - 10 : 10,
                          y: topInset - 40 + CGFloat(i) * rowGap)
        }
        .accessibilityHidden(true)
    }

    // MARK: Nodi

    /// L'ultimo giorno di studio ha la coppa (un po' più grande), senza scritte in più.
    private func nodeView(index: Int, look: MapNodeLook, isLast: Bool) -> some View {
        VStack(spacing: 4) {
            MapNodeCircle(look: look, size: isLast ? trophySize : nodeSize, accent: accent)
            Text("Day \(index + 1)")
                .font(.system(size: 11, weight: isLast ? .semibold : .regular))
                .foregroundStyle(isLast ? AppColor.arancione : Color.primary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Day \(index + 1)"))
        .accessibilityValue(Text(accessibilityValue(look, index: index, isLast: isLast)))
    }

    private func accessibilityValue(_ look: MapNodeLook, index: Int, isLast: Bool) -> String {
        if isLast { return String(localized: "Last study day") }
        if index == animator.displayCurrent {
            return look == .check ? String(localized: "Today, completed") : String(localized: "Today")
        }
        switch look {
        case .check:                     return String(localized: "Completed")
        case .empty, .vanishingStar:     return String(localized: "Not completed")
        case .star, .unlocking:          return String(localized: "Next")
        case .locked:                    return String(localized: "Locked")
        case .trophy:                    return ""
        }
    }
}

// MARK: - Barra in alto: "‹" + testo "Your Progress" (non un bottone)

private struct MapTitleBar: ViewModifier {
    private var title: some View {
        Text("Your Progress")
            .font(AppFont.titolo)
            .foregroundStyle(.secondary)
            .fixedSize()
            .accessibilityAddTraits(.isHeader)
    }

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            // Su iOS 26 gli elementi della barra hanno la capsula di vetro: qui la togliamo,
            // e togliamo anche la sfumatura che compare scorrendo.
            content
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) { title }
                        .sharedBackgroundVisibility(.hidden)
                }
                .scrollEdgeEffectHidden(true, for: .top)
        } else {
            content
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) { title }
                }
        }
    }
}
