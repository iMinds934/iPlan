//
//  Tutorial.swift
//  Step X35 – Tour guidato con Kappy (subito dopo il benvenuto, solo la prima volta)
//
//  Kappy accompagna l'utente nel primo piano di studi, un passo alla volta:
//   1. Home: "+" in alto a destra per creare il piano (si tocca il "+")
//   2. Create your study plan: le sezioni del modulo spiegate una per una
//      (vedi CreatePlanTour), poi "Continue"
//   3. Home: la fiamma in alto a sinistra è la streak
//   4. Home: Customize Rings in basso a destra (colore, nome e simbolo dell'anello)
//   5. Home: toccando l'anello si aprono le task (si tocca l'anello)
//   6. Dettaglio: Today / Week / Month
//   7. Dettaglio: la card delle task di oggi, lo sblocco dopo 12 h e "Skip"
//   8. Dettaglio: il libro in alto a destra, il piano di studi creato
//   9. Dettaglio: Modify Session
//  10. Dettaglio: Freeze Session
//  11. Dettaglio: scorrendo in basso c'è il gioco, la mappa (si tocca la mappa)
//  12. Mappa a tutto schermo: Kappy avanza di giorno in giorno fino all'esame
//
//  Il tour (come il benvenuto) c'è solo al primo avvio: se l'app viene chiusa
//  a metà, alla riapertura non riparte (vedi RootView).
//
//  L'elemento di cui si parla è illuminato (il resto è scurito) con un bordo
//  che pulsa. Nei passi "da toccare" l'elemento illuminato funziona davvero;
//  negli altri si va avanti con "Next" e l'elemento non si attiva per sbaglio
//  (per esempio Freeze Session non congela niente).
//  "Skip tour" chiude il tour in qualunque momento.
//

import SwiftUI

// MARK: - Passi

enum TutorialStep: Int, CaseIterable {
    case off = 0
    case createPlus, form, streak, customize, ring, tabs, skip, studyPlan, modify, freeze, map, mapFull

    /// Passo salvato in UserDefaults (0 = tour finito o mai iniziato).
    static let storageKey = "tutorialStep"

    /// Cosa dice Kappy.
    var tip: String {
        switch self {
        case .off, .form:
            return ""
        case .createPlus:
            return String(localized: "Let's create your first study plan together! Tap + up here.")
        case .streak:
            return String(localized: "This flame is your streak: every day you open iPlan it grows!")
        case .customize:
            return String(localized: "Customize Rings: change your ring's colour, name and symbol whenever you want.")
        case .ring:
            return String(localized: "This is your ring: it fills up as you study. Tap it to see your tasks.")
        case .tabs:
            return String(localized: "Here you find what to study today, this week and this month.")
        case .skip:
            return String(localized: "Finished today's tasks? The next day unlocks after 12 hours. Can't wait? Tap Skip to unlock it right away: you can use it once a day.")
        case .studyPlan:
            return String(localized: "Tap the book up here to see the whole study plan you created.")
        case .modify:
            return String(localized: "Modify Session: change the session you set up before.")
        case .freeze:
            return String(localized: "Freeze Session: can't study for a day or more? Freeze your progress so you won't lose it!")
        case .map:
            return String(localized: "Scroll down: here's the game! Tap the map.")
        case .mapFull:
            return String(localized: "The map is full screen now: I'll move forward day by day until your exam!")
        }
    }

    /// Elemento illuminato.
    var target: TutorialTarget? {
        switch self {
        case .createPlus: return .plus
        case .streak:     return .streak
        case .customize:  return .customize
        case .ring:       return .ring
        case .tabs:       return .tabs
        case .skip:       return .todayCard
        case .studyPlan:  return .studyPlan
        case .modify:     return .modify
        case .freeze:     return .freeze
        case .map:        return .map
        case .off, .form, .mapFull: return nil
        }
    }

    /// Si va avanti toccando l'elemento illuminato (non con "Next").
    var advancesByTap: Bool { self == .createPlus || self == .ring || self == .map }

    /// Passo successivo (dopo l'ultimo il tour è finito).
    var next: TutorialStep { TutorialStep(rawValue: rawValue + 1) ?? .off }
}

/// Elementi che il tour può illuminare.
enum TutorialTarget: Hashable {
    case plus, streak, customize, ring, tabs, todayCard, studyPlan, modify, freeze, map
}

// MARK: - Posizione degli elementi

struct TutorialAnchorKey: PreferenceKey {
    static var defaultValue: [TutorialTarget: Anchor<CGRect>] { [:] }
    static func reduce(value: inout [TutorialTarget: Anchor<CGRect>],
                       nextValue: () -> [TutorialTarget: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    /// Segna questa vista come elemento che il tour può illuminare.
    func tutorialTarget(_ target: TutorialTarget) -> some View {
        anchorPreference(key: TutorialAnchorKey.self, value: .bounds) { [target: $0] }
    }

    /// Mostra Kappy e l'elemento illuminato quando il passo salvato è uno di `steps`
    /// e `isEnabled` è vero (per esempio: niente tour durante il saluto della Home).
    func tutorialOverlay(_ stepRaw: Binding<Int>,
                         showing steps: Set<TutorialStep>,
                         isEnabled: Bool = true) -> some View {
        overlayPreferenceValue(TutorialAnchorKey.self) { anchors in
            if isEnabled, let step = TutorialStep(rawValue: stepRaw.wrappedValue), steps.contains(step) {
                TutorialSpotlight(step: step, anchors: anchors,
                                  onNext: { stepRaw.wrappedValue = step.next.rawValue },
                                  onSkip: { stepRaw.wrappedValue = TutorialStep.off.rawValue })
                    .id(step)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: stepRaw.wrappedValue)
    }
}

// MARK: - Velo con il "buco" sull'elemento + Kappy

struct TutorialSpotlight: View {
    let step: TutorialStep
    let anchors: [TutorialTarget: Anchor<CGRect>]
    let onNext: () -> Void
    let onSkip: () -> Void

    var body: some View {
        // Margini di sicurezza veri (barra in alto e in basso), letti prima di
        // allargare il velo a tutto lo schermo.
        GeometryReader { safe in
            let insets = safe.safeAreaInsets
        GeometryReader { geo in
            // Il buco è un po' più grande dell'elemento (8 pt per lato), uguale per
            // tutti i bottoni del tour, anche per il libro nella barra.
            let hole = (step.target.flatMap { anchors[$0] }.map { geo[$0] }
                        ?? fallbackRect(geo: geo, insets: insets))?.insetBy(dx: -8, dy: -8)
            let cardBelow = hole.map { $0.midY < geo.size.height * 0.5 } ?? false

            ZStack {
                // Velo scuro con il buco. Fuori dal buco i tocchi si fermano; nel
                // buco passano all'elemento solo nei passi "da toccare".
                SpotlightShape(hole: hole)
                    // Senza elemento (mappa a tutto schermo) il velo è leggero: si vede tutto.
                    .fill(Color.black.opacity(hole == nil ? 0.12 : 0.5), style: FillStyle(eoFill: true))
                    .contentShape(SpotlightShape(hole: step.advancesByTap ? hole : nil), eoFill: true)
                    .onTapGesture { }

                if let hole {
                    PulsingBorder(cornerRadius: cornerRadius(hole))
                        .frame(width: hole.width, height: hole.height)
                        .position(x: hole.midX, y: hole.midY)
                }

                kappyCard
                    .padding(.horizontal, AppSpacing.medio)
                    .padding(.top, cardBelow ? (hole?.maxY ?? 0) + 14 : 0)
                    .padding(.bottom, cardBelow ? 0 : bottomSpace(hole: hole, geo: geo, insets: insets))
                    .frame(maxWidth: .infinity, maxHeight: .infinity,
                           alignment: cardBelow ? .top : .bottom)
            }
        }
        .ignoresSafeArea()
        }
    }

    /// Senza elemento il fumetto sta in basso; altrimenti appena sopra l'elemento.
    private func bottomSpace(hole: CGRect?, geo: GeometryProxy, insets: EdgeInsets) -> CGFloat {
        guard let hole else { return insets.bottom + AppSpacing.grande }
        return geo.size.height - hole.minY + 14
    }

    /// Elementi della barra di navigazione (il libro di "Your Study Plan"):
    /// la barra non passa la loro posizione, quindi il buco va dove sta il
    /// bottone, a destra nella barra in alto.
    private func fallbackRect(geo: GeometryProxy, insets: EdgeInsets) -> CGRect? {
        guard step.target == .studyPlan else { return nil }
        let side: CGFloat = 44
        // Su iOS 26 il bottone sta un po' più in alto del centro della barra:
        // misurato sullo schermo, 8 pt sopra.
        return CGRect(x: geo.size.width - AppSpacing.medio - side,
                      y: insets.top - side - 8, width: side, height: side)
    }

    /// Bottoni tondi → bordo tondo; il resto → angoli morbidi.
    private func cornerRadius(_ rect: CGRect) -> CGFloat {
        abs(rect.width - rect.height) < 12 ? min(rect.width, rect.height) / 2 : 22
    }

    private var kappyCard: some View {
        HStack(alignment: .center, spacing: 12) {
            MascotView(state: .idle, height: 70)
                .frame(width: 66)
            VStack(alignment: .leading, spacing: 10) {
                Text(step.tip)
                    .font(AppFont.corpoBold)
                    .foregroundStyle(Color.primary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button("Skip tour", action: onSkip)
                        .font(AppFont.didascalia.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if !step.advancesByTap {
                        Button(step == .mapFull ? LocalizedStringKey("Got it!") : LocalizedStringKey("Next"), action: onNext)
                            .font(AppFont.corpoBold)
                            .buttonStyle(.borderedProminent)
                            .buttonBorderShape(.capsule)
                            .tint(AppColor.celeste)
                    }
                }
            }
        }
        .padding(14)
        .background(AppColor.superficie.opacity(0.82),
                    in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .liquidGlass(in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .accessibilityElement(children: .contain)
    }
}

/// Rettangolo grande con un buco arrotondato (riempito con la regola pari/dispari).
struct SpotlightShape: Shape {
    var hole: CGRect?

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        if let hole {
            let radius = abs(hole.width - hole.height) < 12 ? min(hole.width, hole.height) / 2 : 22
            path.addRoundedRect(in: hole, cornerSize: CGSize(width: radius, height: radius), style: .continuous)
        }
        return path
    }
}

// MARK: - Create your study plan: le sezioni spiegate una per una

/// Sezioni del modulo "Create your study plan!" nell'ordine del tour.
enum CreatePlanTourSection: Int, CaseIterable {
    case basics, material, modes, away, look, finish

    var tip: String {
        switch self {
        case .basics:
            return String(localized: "First, write the subject's name and pick the exam date.")
        case .material:
            return String(localized: "What do you study from? Pages, chapters or a PDF: I'll split it into days. Then tell me how long one page takes you.")
        case .modes:
            return String(localized: "Written or oral exam, how hard to study and how you like to review.")
        case .away:
            return String(localized: "Days you're away, no studying on holidays and your plan in the iPhone calendar.")
        case .look:
            return String(localized: "Last step: pick an icon and a colour for your ring.")
        case .finish:
            return String(localized: "All set! Tap Continue and I'll create your plan.")
        }
    }
}

/// Fumetto di Kappy in basso nel modulo: Back / Next scorrono le sezioni.
struct CreatePlanTourCard: View {
    let section: CreatePlanTourSection
    let onBack: () -> Void
    let onNext: () -> Void
    let onSkip: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            MascotView(state: .idle, height: 64)
                .frame(width: 60)
            VStack(alignment: .leading, spacing: 8) {
                Text(section.tip)
                    .font(AppFont.corpoBold)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 12) {
                    Button("Skip tour", action: onSkip)
                        .font(AppFont.didascalia.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if section != .basics {
                        Button(action: onBack) {
                            Image(systemName: "chevron.left")
                        }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.circle)
                        .accessibilityLabel(Text("Back"))
                    }
                    if section != .finish {
                        Button("Next", action: onNext)
                            .font(AppFont.corpoBold)
                            .buttonStyle(.borderedProminent)
                            .buttonBorderShape(.capsule)
                            .tint(AppColor.celeste)
                    }
                }
            }
        }
        .padding(14)
        .background(AppColor.superficie.opacity(0.82),
                    in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .liquidGlass(in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

// MARK: - Create your study plan: velo con il buco sulla sezione

/// Posizione delle righe di ogni sezione del modulo (una sezione = più righe).
struct CreatePlanTourAnchors: PreferenceKey {
    static var defaultValue: [CreatePlanTourSection: [Anchor<CGRect>]] { [:] }
    static func reduce(value: inout [CreatePlanTourSection: [Anchor<CGRect>]],
                       nextValue: () -> [CreatePlanTourSection: [Anchor<CGRect>]]) {
        value.merge(nextValue()) { $0 + $1 }
    }
}

extension View {
    /// Questa riga fa parte della sezione `section` del tour del modulo.
    func tourRow(_ section: CreatePlanTourSection) -> some View {
        anchorPreference(key: CreatePlanTourAnchors.self, value: .bounds) { [section: [$0]] }
    }
}

/// Il modulo scurito tranne il riquadro della sezione spiegata, con il bordo
/// bianco che pulsa (come nel tour del dettaglio). Fuori dal riquadro non si
/// tocca niente; dentro si compila. Il riquadro passa alla sezione successiva
/// e la segue mentre la pagina scorre fin lì.
struct CreatePlanTourSpotlight: View {
    let rows: [Anchor<CGRect>]
    /// Sezione spiegata: quando cambia, il riquadro passa alla nuova sezione
    /// (senza scivolare) e il bordo bianco compare lì in dissolvenza.
    let section: CreatePlanTourSection

    var body: some View {
        GeometryReader { geo in
            let hole = holeRect(geo)
            ZStack {
                SpotlightShape(hole: hole)
                    .fill(Color.black.opacity(0.45), style: FillStyle(eoFill: true))
                    .contentShape(SpotlightShape(hole: hole), eoFill: true)
                    .onTapGesture { }
                    .gesture(DragGesture())          // niente scorrimento fuori dal riquadro
                if let hole {
                    PulsingBorder(cornerRadius: 22)
                        .frame(width: hole.width, height: hole.height)
                        .position(x: hole.midX, y: hole.midY)
                        .id(section)
                        .transition(.opacity)
                }
            }
            .animation(.easeIn(duration: 0.3), value: section)   // solo la dissolvenza del bordo
        }
        .ignoresSafeArea()
    }

    /// Il riquadro grigio della sezione: unione delle sue righe, largo come le card del modulo.
    private func holeRect(_ geo: GeometryProxy) -> CGRect? {
        let rects = rows.map { geo[$0] }
        guard var union = rects.first else { return nil }
        for rect in rects.dropFirst() { union = union.union(rect) }
        let side: CGFloat = 16
        return CGRect(x: side, y: union.minY - 12,
                      width: geo.size.width - side * 2, height: union.height + 24)
    }
}

/// Bordo bianco che "respira" attorno all'elemento illuminato: lo stesso in
/// tutto il tour (Home, modulo, dettaglio), allo stesso ritmo. Il respiro segue
/// l'orologio, quindi ogni bordo è sempre in fase con gli altri.
struct PulsingBorder: View {
    let cornerRadius: CGFloat
    /// Durata di un respiro completo (dentro e fuori).
    static let period: Double = 1.8

    var body: some View {
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let breath = (sin(t * 2 * .pi / Self.period) + 1) / 2      // 0…1
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(Color.white, lineWidth: 3)
                .scaleEffect(1 + 0.04 * breath)
                .opacity(1 - 0.5 * breath)
        }
        .allowsHitTesting(false)
    }
}
