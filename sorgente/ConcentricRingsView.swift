//
//  ConcentricRingsView.swift
//  Step D – Anelli concentrici in stile Apple Fitness
//
//  Componente riutilizzabile: lo usano la Home (grande) e l'anteprima
//  di Customize Rings (piccolo). Le misure sono proporzionali al lato,
//  quindi funziona a qualunque dimensione.
//

import SwiftUI

// MARK: - Quale avanzamento mostrano gli anelli della Home

enum HomeRingMetric {
    case today      // task completate / task del giorno attivo (scheda Today)
    case week       // task completate della settimana / task della settimana (scheda Week)
    case month      // task completate del mese / task del mese (scheda Month)
    case overall    // task completate del piano / task totali (Home)
}

extension Subject {
    func ringProgress(_ metric: HomeRingMetric, at date: Date = .now) -> Double {
        switch metric {
        case .today:   return activePlanDay(at: date).progress   // giorno attivo di Today
        case .week:    return progress(in: .weekOfYear, of: date)
        case .month:   return progress(in: .month, of: date)
        case .overall: return overallProgress
        }
    }

    /// Avanzamento delle task che cadono nella settimana (o nel mese) di `date`.
    func progress(in component: Calendar.Component, of date: Date = .now) -> Double {
        guard let interval = Calendar.current.dateInterval(of: component, for: date) else { return 0 }
        let list = tasks.filter { $0.day >= interval.start && $0.day < interval.end }
        return Subject.weightedProgress(list)
    }
}

// MARK: - Dati di un anello

struct RingData: Identifiable {
    var id: String
    var label: String               // per VoiceOver
    var progress: Double            // 0...1
    var color: Color
    var iconName: String?
    var isFrozen = false            // grigio, come da schermate Freeze
    var isPlaceholder = false       // anello vuoto grigio senza materia
    var dimmed = false              // attenuato (anteprima di Customize Rings)
    var animated = true             // "cammina" come in Fitness; false = valore fisso
    /// Esame finito: al posto dell'anello compare `FarewellRing` (giro di luce, poi svanisce).
    var isRemoving = false

    static func placeholder(id: String) -> RingData {
        RingData(id: id, label: "", progress: 0, color: AppColor.congelatoAnello,
                 iconName: nil, isPlaceholder: true)
    }
}

// MARK: - Misure (proporzionali al lato disponibile)

private struct RingMetrics {
    let outerRadius: CGFloat
    let lineWidth: CGFloat
    let gap: CGFloat

    init(side: CGFloat, count: Int) {
        outerRadius = side / 2
        gap = side * 0.017
        let rings = CGFloat(max(count, 1))
        // Spessore da Sketch (~38 pt su ~355 pt), ridotto se gli anelli sono tanti.
        lineWidth = max(4, min(side * 0.107, (outerRadius * 0.8) / rings - gap))
    }

    /// Raggio della linea centrale dell'anello i (0 = il più esterno).
    func radius(at index: Int) -> CGFloat {
        outerRadius - lineWidth / 2 - CGFloat(index) * (lineWidth + gap)
    }
}

// MARK: - Vista

struct ConcentricRingsView: View {
    let rings: [RingData]

    /// Diametro dello spazio libero al centro (dentro l'anello più interno):
    /// serve per scrivere la % senza toccare gli anelli.
    static func innerDiameter(side: CGFloat, count: Int) -> CGFloat {
        let metrics = RingMetrics(side: side, count: count)
        let innerRadius = metrics.radius(at: max(count - 1, 0)) - metrics.lineWidth / 2
        return max(0, innerRadius * 2)
    }
    /// Indice dell'anello toccato (gli anelli segnaposto non rispondono).
    var onTap: ((Int) -> Void)? = nil

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let metrics = RingMetrics(side: side, count: rings.count)

            ZStack {
                ForEach(Array(rings.enumerated()), id: \.element.id) { index, ring in
                    Group {
                        if ring.isRemoving {
                            // Vista nuova: le sue animazioni partono in onAppear,
                            // come quelle degli anelli di Today.
                            FarewellRing(ring: ring,
                                         radius: metrics.radius(at: index),
                                         lineWidth: metrics.lineWidth)
                        } else {
                            SingleRing(ring: ring,
                                       radius: metrics.radius(at: index),
                                       lineWidth: metrics.lineWidth)
                        }
                    }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(ring.label))
                        .accessibilityValue(Text(ring.progress.formatted(.percent.precision(.fractionLength(0)))))
                        .accessibilityAddTraits(ring.isPlaceholder || onTap == nil ? [] : .isButton)
                        .accessibilityHidden(ring.isPlaceholder)
                        .accessibilityAction { onTap?(index) }
                }
            }
            .frame(width: side, height: side)
            .contentShape(Circle())
            .onTapGesture { location in
                handleTap(at: location, side: side, metrics: metrics)
            }
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    /// Trova l'anello in base alla distanza del tocco dal centro.
    private func handleTap(at point: CGPoint, side: CGFloat, metrics: RingMetrics) {
        guard let onTap else { return }
        let distance = hypot(point.x - side / 2, point.y - side / 2)
        let tolerance = (metrics.lineWidth + metrics.gap) / 2
        for (index, ring) in rings.enumerated() where !ring.isPlaceholder {
            if abs(distance - metrics.radius(at: index)) <= tolerance {
                onTap(index)
                return
            }
        }
    }
}

// MARK: - Un singolo anello

private struct SingleRing: View {
    let ring: RingData
    let radius: CGFloat
    let lineWidth: CGFloat

    /// Avanzamento disegnato: parte da 0 e "cammina" fino al valore vero,
    /// come gli anelli di Fitness; a ogni cambio scorre fino al nuovo valore
    /// (anche all'indietro, quando la settimana o il mese calano).
    @State private var shown: Double = 0
    /// Giro di luce quando l'anello arriva al 100% (come la chiusura in Fitness):
    /// -1 = spento, da 0 a 1.2 = la scia percorre l'anello.
    @State private var sweep: Double = -1
    /// Ultima fase dell'eliminazione: l'anello vuoto si restringe e svanisce.

    private var mainColor: Color {
        ring.isFrozen ? AppColor.congelatoBanner : ring.color
    }

    private var trackColor: Color {
        (ring.isFrozen || ring.isPlaceholder) ? AppColor.congelatoAnello : ring.color.opacity(0.35)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(trackColor, lineWidth: lineWidth)

            if !ring.isPlaceholder {
                Circle()
                    .trim(from: 0, to: min(max(shown, 0), 1))
                    .stroke(mainColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))

                // Scia di luce che fa un giro completo.
                SweepArc(sweep: sweep)
                    .stroke(Color.white.opacity(0.75),
                            style: StrokeStyle(lineWidth: lineWidth * 0.45, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .allowsHitTesting(false)
            }

            // Icona della materia all'inizio dell'anello (ore 12), come in Sketch
            if let icon = ring.iconName, !ring.isPlaceholder {
                Image(systemName: icon)
                    .font(.system(size: lineWidth * 0.5, weight: .medium))
                    .foregroundStyle(Color.black.opacity(ring.isFrozen ? 0.5 : 1))
                    .offset(y: -radius)
            }
        }
        .frame(width: radius * 2, height: radius * 2)
        .opacity(ring.dimmed ? 0.35 : 1)
        .onAppear {
            guard ring.animated else { shown = ring.progress; return }
            withAnimation(.easeOut(duration: 1.0)) { shown = ring.progress }
            if ring.progress >= 0.999 { playSweep(after: 1.0) }
        }
        .onChange(of: ring.progress) { oldValue, newValue in
            guard ring.animated else {
                var t = Transaction(); t.disablesAnimations = true
                withTransaction(t) { shown = newValue }
                return
            }
            withAnimation(.easeInOut(duration: 0.8)) { shown = newValue }
            if oldValue < 0.999 && newValue >= 0.999 { playSweep(after: 0.8) }
        }
        .sensoryFeedback(.success, trigger: sweep > 0)
    }

    /// Fa partire il giro di luce quando l'anello ha finito di riempirsi.
    private func playSweep(after delay: Double) {
        guard !ring.isFrozen, !ring.isPlaceholder else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(delay))
            var t = Transaction(); t.disablesAnimations = true
            withTransaction(t) { sweep = 0 }
            withAnimation(.easeInOut(duration: 1.0)) { sweep = 1.2 }
            try? await Task.sleep(for: .seconds(1.05))
            withTransaction(t) { sweep = -1 }
        }
    }
}

// MARK: - Anello di un esame finito

/// L'ultimo saluto di un anello (esame finito, "Continue" nel premio): pieno,
/// fa il giro di luce come gli anelli di Today (con la vibrazione), resta un
/// attimo chiuso e poi svanisce allargandosi appena. Tempi in `RingRemoval`.
private struct FarewellRing: View {
    let ring: RingData
    let radius: CGFloat
    let lineWidth: CGFloat

    @State private var sweep: Double = -1
    @State private var faded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle()
                .stroke(ring.color.opacity(0.35), lineWidth: lineWidth)
            Circle()
                .stroke(ring.color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            SweepArc(sweep: sweep)
                .stroke(Color.white.opacity(0.75),
                        style: StrokeStyle(lineWidth: lineWidth * 0.45, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if let icon = ring.iconName {
                Image(systemName: icon)
                    .font(.system(size: lineWidth * 0.5, weight: .medium))
                    .foregroundStyle(Color.black)
                    .offset(y: -radius)
            }
        }
        .frame(width: radius * 2, height: radius * 2)
        .scaleEffect(faded ? 1.08 : 1)
        .opacity(faded ? 0 : 1)
        .sensoryFeedback(.success, trigger: sweep > 0)
        .onAppear {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(RingRemoval.lead))
                if !reduceMotion {
                    // Lo stesso giro di luce di SingleRing.playSweep.
                    var t = Transaction(); t.disablesAnimations = true
                    withTransaction(t) { sweep = 0 }
                    withAnimation(.easeInOut(duration: RingRemoval.sweep)) { sweep = 1.2 }
                    try? await Task.sleep(for: .seconds(RingRemoval.sweep + 0.05))
                    withTransaction(t) { sweep = -1 }
                    try? await Task.sleep(for: .seconds(RingRemoval.hold))
                }
                withAnimation(.easeIn(duration: RingRemoval.fade)) { faded = true }
            }
        }
    }
}

#Preview {
    ConcentricRingsView(rings: [
        RingData(id: "a", label: "Physics II", progress: 0.8, color: AppColor.celeste, iconName: "atom"),
        RingData(id: "b", label: "Programming", progress: 0.65, color: AppColor.arancione, iconName: "laptopcomputer"),
        .placeholder(id: "c")
    ])
    .padding(24)
    .background(AppColor.sfondo)
}

/// Prova veloce della scomparsa: l'anello esterno fa il giro di luce e svanisce
/// (riavvia la preview per rivederlo).
#Preview("Esame finito: giro di luce") {
    ConcentricRingsView(rings: [
        RingData(id: "a", label: "Physics II", progress: 1, color: AppColor.celeste,
                 iconName: "atom", isRemoving: true),
        RingData(id: "b", label: "Programming", progress: 0.65, color: AppColor.arancione,
                 iconName: "laptopcomputer")
    ])
    .padding(24)
    .background(AppColor.sfondo)
}

/// Scia di luce: un pezzo d'anello lungo il 20% che avanza con `sweep`
/// (animabile, così SwiftUI la fa scorrere lungo tutto il giro).
private struct SweepArc: Shape {
    var sweep: Double

    var animatableData: Double {
        get { sweep }
        set { sweep = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let from = min(max(sweep - 0.2, 0), 1)
        let to = min(max(sweep, 0), 1)
        guard to > from else { return Path() }
        return Circle().path(in: rect).trimmedPath(from: from, to: to)
    }
}
