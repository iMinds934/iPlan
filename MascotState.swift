//
//  MascotState.swift
//  Step 1 – Stati della mascotte
//
//  I nomi corrispondono agli imageset in Mascot.xcassets.
//

import SwiftUI
import UIKit

enum MascotState: String, CaseIterable, Identifiable {
    case idle
    case wave
    case welcomeBack
    case reading
    case thinking
    case cheer
    case sleeping

    var id: String { rawValue }

    /// Nome dell'immagine dentro Mascot.xcassets
    var imageName: String {
        switch self {
        case .idle:         return "MascotIdle"
        case .wave:         return "MascotWave"
        case .welcomeBack:  return "MascotWelcomeBack"
        case .reading:      return "MascotReading"
        case .thinking:     return "MascotThinking"
        case .cheer:        return "MascotCheer"
        case .sleeping:     return "MascotSleeping"
        }
    }

    /// Quando si usa (abbinamento approvato)
    var quandoSiUsa: String {
        switch self {
        case .idle:         return "Home, nessuna attività in corso"
        case .wave:         return "Login e primo saluto"
        case .welcomeBack:  return "Rientro dopo giorni di assenza; spunta di una task nel dettaglio (sbuca dal bordo, con fumetto)"
        case .reading:      return "Sessione di studio in corso"
        case .thinking:     return "Creazione/ricalcolo del piano"
        case .cheer:        return "Dettaglio materia, accanto all'anello (prima di spuntare)"
        case .sleeping:     return "Sessione congelata (Freeze)"
        }
    }

    /// WelcomeBack "sbuca" dal bordo destro: il lato destro dell'immagine resta
    /// a filo con lo spazio (e con lo schermo).
    var anchorsRightEdge: Bool { self == .welcomeBack }

    /// Area del fumetto vuoto dentro l'immagine, in coordinate 0...1
    /// (solo le pose con fumetto nell'immagine). Il testo si scrive in SwiftUI.
    var bubbleTextArea: CGRect? {
        switch self {
        case .thinking: return CGRect(x: 0.538, y: 0.008, width: 0.457, height: 0.453)
        default:        return nil
        }
    }

    /// Misure della posa (in frazioni dell'immagine), ricavate dalle immagini:
    /// larghezza del cappello, centro del cappello e linea dei piedi.
    /// Servono a disegnare tutte le pose alla STESSA grandezza (stesso cappello)
    /// con i piedi sempre sulla stessa linea e il corpo centrato.
    var metrics: MascotMetrics {
        switch self {
        case .idle:        return MascotMetrics(pixelSize: CGSize(width: 556, height: 640), hatWidth: 0.764, centerX: 0.490, feetY: 0.989)
        case .wave:        return MascotMetrics(pixelSize: CGSize(width: 900, height: 889), hatWidth: 0.670, centerX: 0.534, feetY: 0.999)
        case .thinking:    return MascotMetrics(pixelSize: CGSize(width: 1000, height: 747), hatWidth: 0.445, centerX: 0.284, feetY: 0.999)
        case .reading:     return MascotMetrics(pixelSize: CGSize(width: 396, height: 472), hatWidth: 0.770, centerX: 0.463, feetY: 0.998)
        case .cheer:       return MascotMetrics(pixelSize: CGSize(width: 103, height: 99), hatWidth: 0.718, centerX: 0.476, feetY: 0.990)
        case .sleeping:    return MascotMetrics(pixelSize: CGSize(width: 99, height: 119), hatWidth: 0.727, centerX: 0.485, feetY: 0.992)
        case .welcomeBack: return MascotMetrics(pixelSize: CGSize(width: 241, height: 283), hatWidth: 0.768, centerX: 0.500, feetY: 0.985)
        }
    }
}

/// Misure di un'immagine della mascotte (vedi MascotState.metrics).
struct MascotMetrics {
    let pixelSize: CGSize
    let hatWidth: CGFloat       // larghezza del cappello / larghezza immagine
    let centerX: CGFloat        // centro del cappello / larghezza immagine
    let feetY: CGFloat          // linea dei piedi / altezza immagine

}

// MARK: - Mascotte

/// "Scatola" della mascotte: alta `height`, con i piedi sul fondo e il cappello
/// centrato. Tutte le pose hanno lo stesso cappello (stessa grandezza): ciò che
/// sporge (fumetto, cuscino, "zzz", segni del saluto) esce dalla scatola senza
/// spostare il resto della schermata.
struct MascotView: View {
    let state: MascotState
    var message: String? = nil          // testo nel fumetto (se la posa ha il fumetto)
    var height: CGFloat = 140
    /// Solo per Wave: rotazione della mano (gradi), il resto del corpo è fermo.
    var handAngle: Double = 0
    /// false: la posa resta sul primo frame (es. mascotte sulla mappa con Freeze).
    var isAnimated: Bool = true
    /// false: cambio di posa istantaneo, senza dissolvenza. Sulla mappa la
    /// dissolvenza rende i piedi trasparenti e il pallino si vede attraverso.
    var fadesBetweenPoses: Bool = true
    /// Solo per Thinking: prima saluta con questo fumetto (spritesheet "saluto
    /// a pensa"), poi diventa la mascotte che pensa senza stacchi.
    var greeting: String? = nil

    /// Rapporti della scatola rispetto al cappello (misurati sulla posa Idle).
    static let heightPerHat: CGFloat = 1.45
    static let widthPerHat: CGFloat = 1.3

    var body: some View {
        if state == .wave, let message {
            // Kappy si presenta: il fumetto sta a SINISTRA, all'altezza della
            // testa, con la codina in basso a destra verso la mascotte.
            // Misure in frazioni dell'altezza (spritesheet del saluto): la mano
            // sporge di 0.08 a sinistra della scatola, il disegno finisce a 0.874.
            // Il fumetto sta in alto a sinistra, sopra la mano, e la punta della
            // codina (a 0.48 della sua larghezza) arriva accanto al cappello.
            let bubbleWidth = height * 0.85
            let bubbleHeight = bubbleWidth * 453 / 636
            let bubbleLeft = -height * 0.35
            let tipY = height * 0.17
            // Centro dell'insieme (dal bordo sinistro del fumetto alla fine del
            // disegno) al centro dello spazio: si sposta tutto a destra di tanto.
            let groupCenter = (bubbleLeft + height * 0.874) / 2
            let boxCenter = height / Self.heightPerHat * Self.widthPerHat / 2
            pose
                .overlay(alignment: .topLeading) {
                    greetingBubble(message, width: bubbleWidth)
                        .offset(x: bubbleLeft, y: tipY - bubbleHeight)
                }
                .offset(x: boxCenter - groupCenter)
                // Il fumetto sporge sopra la scatola: lo spazio serve nel layout.
                .padding(.top, bubbleHeight - tipY)
        } else {
            pose
        }
    }

    private var pose: some View {
        Group {
            // Pose animate: se negli assets c'è lo spritesheet, la mascotte si
            // muove (legge e gira le pagine; dorme e russa con le "zzz").
            if state == .wave, let sprite = SpriteSheet.wave.frames {
                // Il saluto: lo spritesheet così com'è, più il respiro (WavingMascot).
                MascotImage(name: SpriteSheet.wave.name, metrics: SpriteSheet.wave.metrics, height: height) {
                    WavingMascot(frames: sprite, fps: SpriteSheet.wave.fps)
                }
            } else if state == .thinking, SpriteSheet.thinking.frames != nil {
                // Pensa: pallini e nuvoletta si disegnano una volta (spritesheet), poi loop vivo.
                MascotImage(name: SpriteSheet.thinking.name, metrics: SpriteSheet.thinking.metrics, height: height) {
                    ThinkingMascot(message: message, greeting: greeting)
                }
            } else if let sheet = SpriteSheet.for(state), let sprite = sheet.frames {
                MascotImage(name: sheet.name, metrics: sheet.metrics, height: height) {
                    SpriteSheetView(frames: sprite, fps: sheet.fps, isAnimated: isAnimated)
                        // Le "zzz" sono disegnate dall'app: compaiono una dopo l'altra.
                        .overlay { if state == .sleeping { SleepingZzz() } }
                }
            } else {
                staticPose
            }
        }
        .id(state)                  // cambia posa = nuova immagine
        // Se il cambio di posa è animato, le due pose si dissolvono una
        // nell'altra (sempre alla stessa grandezza); altrimenti taglio secco.
        .transition(fadesBetweenPoses ? .mascotPose : .identity)
        .accessibilityHidden(true)  // decorativa: VoiceOver la ignora
    }

    /// Fumetto del saluto ("Hi, I'm Kappy!"): lo stesso fumetto disegnato della
    /// schermata della materia (codina rivolta verso la mascotte, nessun
    /// pallino), grande in proporzione alla mascotte.
    private func greetingBubble(_ text: String, width: CGFloat) -> some View {
        let bubbleHeight = width * 453 / 636
        return Image("ComparsaFumetto")
            .resizable()
            .interpolation(.high)
            .frame(width: width, height: bubbleHeight)
            .overlay {
                Text(text)
                    .font(.system(size: width * 0.13, weight: .semibold).italic())
                    .foregroundStyle(Color.black)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                    .frame(width: width * 0.74, height: bubbleHeight * 0.46)
                    .position(x: width * 0.5, y: bubbleHeight * 0.41)
            }
            .accessibilityHidden(true)
    }

    /// Quanto spostare la mascotte che pensa perché mascotte + nuvoletta stiano
    /// al centro (il cappello è al centro della scatola, la nuvoletta sporge a destra).
    static func thinkingCenteringOffset(height: CGFloat) -> CGFloat {
        let hat = height / heightPerHat
        let imageWidth = hat / SpriteSheet.thinking.metrics.hatWidth
        return (SpriteSheet.thinking.metrics.centerX - SpriteSheet.thinkingSceneCenterX) * imageWidth
    }

    private var staticPose: some View {
        MascotImage(name: state.imageName, metrics: state.metrics, height: height,
                    anchorsRightEdge: state.anchorsRightEdge) {
            if state == .wave {
                // Corpo fermo + mano che saluta (ruota attorno al polso).
                ZStack {
                    Image("MascotWaveBody").resizable().interpolation(.high)
                    Image("MascotWaveHand").resizable().interpolation(.high)
                        .rotationEffect(.degrees(handAngle), anchor: UnitPoint(x: 185.0 / 900, y: 410.0 / 889))
                }
            } else {
                Image(state.imageName).resizable().interpolation(.high)
                    .overlay { bubbleText }
            }
        }
    }

    @ViewBuilder
    private var bubbleText: some View {
        if let message, let area = state.bubbleTextArea {
            GeometryReader { geo in
                Text(message)
                    .font(.system(size: geo.size.height * 0.07, weight: .semibold))
                    .foregroundStyle(.black)
                    .multilineTextAlignment(.center)
                    .lineLimit(4)
                    .minimumScaleFactor(0.6)
                    .frame(width: geo.size.width * area.width * 0.7,
                           height: geo.size.height * area.height * 0.6)
                    .position(x: geo.size.width * area.midX,
                              y: geo.size.height * area.midY)
            }
        }
    }
}

/// Disegna un'immagine della mascotte nella sua scatola, secondo le misure.
struct MascotImage<Content: View>: View {
    let name: String
    let metrics: MascotMetrics
    let height: CGFloat
    var anchorsRightEdge = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        let hat = height / MascotView.heightPerHat
        let boxWidth = hat * MascotView.widthPerHat
        let width = hat / metrics.hatWidth
        let imageHeight = width * metrics.pixelSize.height / metrics.pixelSize.width
        let x = anchorsRightEdge ? boxWidth - width / 2 : boxWidth / 2 + (0.5 - metrics.centerX) * width
        let y = height - metrics.feetY * imageHeight + imageHeight / 2

        content()
            .frame(width: width, height: imageHeight)
            .position(x: x, y: y)
            .frame(width: boxWidth, height: height)
    }
}

/// Spazio riservato alla mascotte: i piedi poggiano sul fondo, il cappello è
/// centrato (WelcomeBack resta a filo a destra). Ciò che sporge non viene
/// tagliato, ma non sposta gli altri componenti.
struct MascotSlot: View {
    let state: MascotState
    var message: String? = nil
    var size: CGSize = CGSize(width: 110, height: 130)
    var handAngle: Double = 0
    var greeting: String? = nil

    var body: some View {
        MascotView(state: state, message: message, height: size.height, handAngle: handAngle,
                   greeting: greeting)
            .frame(width: size.width, height: size.height,
                   alignment: state.anchorsRightEdge ? .bottomTrailing : .bottom)
            .allowsHitTesting(false)    // non intercetta i tocchi dei componenti vicini
    }
}

// MARK: - Passaggio graduale da una posa all'altra

extension AnyTransition {
    /// Dissolvenza morbida, sempre alla stessa grandezza: la posa che esce
    /// sfuma e si sfoca, quella che entra compare dalla sfocatura.
    static var mascotPose: AnyTransition {
        .modifier(active: SoftFade(opacity: 0, radius: 6), identity: SoftFade(opacity: 1, radius: 0))
    }
}

private struct SoftFade: ViewModifier {
    let opacity: Double
    let radius: CGFloat
    func body(content: Content) -> some View {
        content.opacity(opacity).blur(radius: radius)
    }
}


// MARK: - Animazioni a spritesheet ("la mascotte sembra viva")
//
// Uno spritesheet è un'unica immagine con tutti i frame in griglia.
// Basta aggiungerlo a Mascot.xcassets con il nome indicato qui sotto: se c'è,
// la posa si anima da sola; se manca, resta l'immagine ferma.
// Le misure di ogni frame (cappello, centro, piedi) stanno in `metrics`, così
// l'animazione ha la stessa grandezza e lo stesso appoggio delle altre pose.

struct SpriteSheet {
    let name: String            // nome dell'immagine negli assets
    let columns: Int
    let rows: Int
    let frameCount: Int
    let fps: Double
    /// Misure di ogni frame (misurate sullo spritesheet), così la mascotte
    /// animata ha la stessa grandezza e lo stesso appoggio della posa ferma.
    let metrics: MascotMetrics

    /// La mascotte ferma che respira e sbatte le palpebre (mascotte_ferma_spritesheet.json):
    /// 6 × 6, 36 frame 600 × 600 in loop, cappello largo 400 px centrato, piedi a 590 px.
    /// Sostituisce la posa Idle (Home con anelli, tour, mappa).
    static let idle = SpriteSheet(name: "mascotte_ferma_spritesheet",
                                  columns: 6, rows: 6, frameCount: 36, fps: 12,
                                  metrics: MascotMetrics(pixelSize: CGSize(width: 600, height: 600),
                                                         hatWidth: 400.0 / 600, centerX: 0.5, feetY: 590.0 / 600))

    /// La mascotte che "compare" nella schermata della materia, ora animata
    /// (mascotte_respira_spritesheet.json): 6 × 6, 36 frame 640 × 640 in loop,
    /// respiro leggero e battito di ciglia ai frame 24–26. Il disegno occupa
    /// x 17–622 e y 41–632 (unione dei frame), piedi a 0.9891, centro a 0.5.
    static let comparsa = SpriteSheet(name: "mascotte_respira_spritesheet",
                                      columns: 6, rows: 6, frameCount: 36, fps: 12,
                                      metrics: MascotMetrics(pixelSize: CGSize(width: 640, height: 640),
                                                             hatWidth: 0.81, centerX: 0.5, feetY: 0.9891))
    /// Larghezza del disegno nel frame (605 px su 640): serve a dargli la
    /// stessa grandezza della vecchia immagine "Comparsa".
    static let comparsaDrawingWidth: CGFloat = 605.0 / 640

    /// La mascotte che legge e gira le pagine (mascotte_legge_spritesheet.json).
    static let reading = SpriteSheet(name: "mascotte_legge_spritesheet",
                                     columns: 6, rows: 6, frameCount: 36, fps: 12,
                                     metrics: MascotMetrics(pixelSize: CGSize(width: 364, height: 364),
                                                            hatWidth: 0.545, centerX: 0.499, feetY: 0.981))

    /// La mascotte che dorme sul cuscino, con le "zzz" (mascotte_dorme_spritesheet.json):
    /// Freeze attivo, in Home e nella schermata della materia.
    static let sleeping = SpriteSheet(name: "mascotte_dorme_spritesheet",
                                      columns: 6, rows: 4, frameCount: 24, fps: 12,
                                      metrics: MascotMetrics(pixelSize: CGSize(width: 448, height: 448),
                                                             // 0.494: il corpo sdraiato è alto quanto la
                                                             // mascotte che legge (come richiesto in Home).
                                                             hatWidth: 0.494, centerX: 0.49, feetY: 0.98))

    /// La mascotte che pensa: Home senza esami e creazione del piano.
    /// Spritesheet disegnato dall'app a partire dal corpo nitido (MascotThinkingBody,
    /// con il laccio giallo corretto) componendo pallini + nuvoletta vettoriali
    /// (stessa tecnica "unione di cerchi con alone nero" usata altrove) e un
    /// respiro continuo del corpo, così resta sempre nitido a qualunque dimensione.
    /// Frame 0–17 una volta (i due pallini compaiono uno alla volta, poi la
    /// nuvoletta si gonfia dal basso verso l'alto), poi loop sui frame 18–41
    /// (il corpo respira appena, nuvoletta e pallini restano fermi). Vedi ThinkingMascot.
    /// La mascotte che pensa (spritesheet dell'utente, 10 × 5, frame 640 × 488,
    /// mascotte_pensa_spritesheet.json): frame 0–25 una volta (i pallini uno
    /// alla volta, poi la nuvoletta si disegna), poi loop sui frame 26–49.
    /// Nome uguale all'image set (UIImage(named:) cerca quello).
    static let thinking = SpriteSheet(name: "mascotte_pensa_spritesheet",
                                      columns: 10, rows: 5, frameCount: 50, fps: 12,
                                      metrics: MascotMetrics(pixelSize: CGSize(width: 640, height: 488),
                                                             hatWidth: 0.51, centerX: 0.298, feetY: 0.958))
    /// Saluto che diventa la mascotte che pensa (mascotte_saluto_a_pensa_spritesheet.json):
    /// 17 frame una sola volta (saluta, la mano scende, saltello a sinistra fino
    /// al posto della mascotte che pensa); subito dopo parte `thinking` dal
    /// frame 0. Stesso frame 640 × 488 e stesse misure della mascotte che pensa,
    /// così il passaggio è continuo.
    static let waveToThink = SpriteSheet(name: "mascotte_saluto_a_pensa_spritesheet",
                                         columns: 6, rows: 3, frameCount: 17, fps: 12,
                                         metrics: MascotMetrics(pixelSize: CGSize(width: 640, height: 488),
                                                                hatWidth: 0.51, centerX: 0.298, feetY: 0.958))
    /// Nel saluto la mano è su fino al frame 10: lì resta il fumetto "Hi!".
    static let waveToThinkWavingFrames = 11
    static let thinkingIntroFrames = 26
    static let thinkingLoopFrames = 24
    /// Spazio libero dentro la nuvoletta per il testo (bubble_text_area del JSON:
    /// x, y, larghezza, altezza come frazioni del frame).
    static let thinkingTextArea = CGRect(x: 0.57, y: 0.09, width: 0.361, height: 0.328)
    /// Nel loop la nuvoletta "respira" su e giù di qualche pixel: spostamento
    /// verticale (frazione del frame) dei frame 26–49, misurato sullo
    /// spritesheet. La scritta lo segue, così resta dentro la vignetta.
    static let thinkingCloudLift: [CGFloat] = [0.0, -0.0002, -0.0005, -0.001, -0.0017, -0.0024, -0.0033, -0.0041, -0.0049, -0.0054, -0.0061, -0.0064, -0.0065, -0.0064, -0.0061, -0.0054, -0.0049, -0.0041, -0.0033, -0.0024, -0.0017, -0.001, -0.0005, -0.0002]
    /// Centro orizzontale di tutta la scena (mascotte + nuvoletta) nel frame:
    /// serve per centrarla quando sta da sola (Home senza esami).
    static let thinkingSceneCenterX: CGFloat = 0.495
    /// Colore del contorno della nuvoletta (outline_color del JSON): anche il testo.
    static let thinkingInk = Color(red: 0.067, green: 0.067, blue: 0.067)

    /// La mascotte si addormenta (mascotte_si_addormenta_spritesheet.json):
    /// frame 0–38 una volta, poi loop sui frame 39–62 (le "zzz" sono già
    /// disegnate). Frame 600 × 600 ad alta risoluzione, stessa tela della sveglia:
    /// il frame 0 coincide con l'ultimo della sveglia (e con la mascotte che
    /// respira), il loop con il primo. Usata nella schermata della materia
    /// quando si preme Freeze (vedi FallAsleepMascot).
    static let fallAsleep = SpriteSheet(name: "mascotte_si_addormenta_spritesheet",
                                        columns: 10, rows: 7, frameCount: 63, fps: 12,
                                        metrics: MascotMetrics(pixelSize: CGSize(width: 600, height: 600),
                                                               hatWidth: 400.0 / 600, centerX: 0.514, feetY: 0.982))

    /// Kappy con la coppa (mascotte_coppa_spritesheet.json): 10 × 5, 42 frame
    /// 600 × 600; frame 0–17 una volta (saltello con la coppa), poi loop 18–41
    /// (luccichii). Premio "You did it!". Disegno (unione dei frame): x 30–556, y 75–589.
    static let trophy = SpriteSheet(name: "mascotte_coppa_spritesheet",
                                    columns: 10, rows: 5, frameCount: 42, fps: 12,
                                    metrics: MascotMetrics(pixelSize: CGSize(width: 600, height: 600),
                                                           hatWidth: 400.0 / 600, centerX: 0.5, feetY: 590.0 / 600))
    static let trophyIntroFrames = 18
    static let trophyLoopFrames = 24
    static let trophyDrawing = CGRect(x: 30.0 / 600, y: 75.0 / 600, width: 526.0 / 600, height: 514.0 / 600)

    /// La mascotte si sveglia (mascotte_si_sveglia_spritesheet.json): 10 × 3,
    /// 29 frame 600 × 600, una volta sola (Start Session dopo un Freeze).
    /// Frame 0 = la mascotte che dorme, frame 28 = la posa felice, uguale al
    /// primo frame della mascotte che respira (mascotte_respira).
    /// Ultimo frame: disegno x 78–539 (largo 0.768), centro 0.514, piedi 0.982.
    static let wakeUp = SpriteSheet(name: "mascotte_si_sveglia_spritesheet",
                                    columns: 10, rows: 3, frameCount: 29, fps: 12,
                                    metrics: MascotMetrics(pixelSize: CGSize(width: 600, height: 600),
                                                           hatWidth: 400.0 / 600, centerX: 0.514, feetY: 0.982))
    static let wakeUpDrawingWidth: CGFloat = 461.0 / 600
    static var wakeUpDuration: Double { Double(wakeUp.frameCount) / wakeUp.fps }

    /// La mascotte che saluta con la mano (mascotte_saluto_spritesheet.json):
    /// onboarding e primo saluto in Home. Vedi WavingMascot.
    static let wave = SpriteSheet(name: "mascotte_saluto_spritesheet",
                                  columns: 6, rows: 4, frameCount: 24, fps: 12,
                                  metrics: MascotMetrics(pixelSize: CGSize(width: 448, height: 448),
                                                         hatWidth: 0.62, centerX: 0.51, feetY: 0.982))

    /// Frame da mostrare per le animazioni "apertura una volta, poi loop":
    /// i primi `introFrames` scorrono una sola volta a partire da `elapsed`
    /// (nil = apertura già vista), poi i `loopFrames` successivi si ripetono.
    static func introThenLoop(elapsed: TimeInterval?, now: Date, fps: Double,
                              introFrames: Int, loopFrames: Int) -> Int {
        if let elapsed, elapsed * fps < Double(introFrames) {
            return max(0, Int(elapsed * fps))
        }
        let tick = Int(now.timeIntervalSinceReferenceDate * fps)
        return introFrames + tick % loopFrames
    }

    /// Lo spritesheet di una posa, se esiste.
    static func `for`(_ state: MascotState) -> SpriteSheet? {
        switch state {
        case .idle:     return .idle
        case .reading:  return .reading
        case .sleeping: return .sleeping
        default:        return nil
        }
    }

    /// I frame ritagliati (calcolati una volta sola); nil se l'immagine non c'è.
    var frames: [UIImage]? {
        if let cached = SpriteSheet.cache[name] { return cached }
        guard let sheet = UIImage(named: name)?.cgImage else { return nil }
        let frameWidth = sheet.width / columns
        let frameHeight = sheet.height / rows
        var result: [UIImage] = []
        for index in 0..<min(frameCount, columns * rows) {
            let rect = CGRect(x: (index % columns) * frameWidth, y: (index / columns) * frameHeight,
                              width: frameWidth, height: frameHeight)
            if let frame = sheet.cropping(to: rect) { result.append(UIImage(cgImage: frame)) }
        }
        guard !result.isEmpty else { return nil }
        SpriteSheet.cache[name] = result
        return result
    }

    private static var cache: [String: [UIImage]] = [:]
}

/// Riproduce i frame in loop. Con "Riduci movimento" attivo resta sul primo frame.
struct SpriteSheetView: View {
    let frames: [UIImage]
    let fps: Double
    var isAnimated: Bool = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if reduceMotion || !isAnimated || frames.count == 1 {
            Image(uiImage: frames[0]).resizable().interpolation(.high)
        } else {
            TimelineView(.animation(minimumInterval: 1 / fps)) { context in
                let index = Int(context.date.timeIntervalSinceReferenceDate * fps) % frames.count
                Image(uiImage: frames[index]).resizable().interpolation(.high)
            }
        }
    }
}

/// La mascotte che saluta: i frame dello spritesheet in ordine, uno per volta
/// (12 fps, in loop), così la mano saluta come nello spritesheet. In più un
/// respiro leggero: si allunga e si allarga appena dai piedi, senza spostarsi.
/// Con "Riduci movimento" resta ferma sul primo frame.
struct WavingMascot: View {
    let frames: [UIImage]
    let fps: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let breathPeriod: Double = 3.0      // secondi per un respiro

    var body: some View {
        if reduceMotion || frames.count == 1 {
            Image(uiImage: frames[0]).resizable().interpolation(.high)
        } else {
            TimelineView(.animation) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                let index = Int(t * fps) % frames.count
                let breath = sin(t.truncatingRemainder(dividingBy: breathPeriod) / breathPeriod * 2 * .pi)
                Image(uiImage: frames[index]).resizable().interpolation(.high)
                    .scaleEffect(x: 1 - 0.008 * breath, y: 1 + 0.015 * breath, anchor: .bottom)
            }
        }
    }
}

/// La mascotte che pensa: spritesheet animato. I pallini compaiono uno alla
/// volta e la nuvoletta si disegna (frame 0–25, una sola volta), poi va in
/// loop sui frame 26–49. Il testo compare in dissolvenza sopra la nuvoletta
/// solo quando questa è completa.
/// Con "Riduci movimento" mostra subito il primo frame del loop, col testo.
struct ThinkingMascot: View {
    let message: String?
    /// Se c'è: prima saluta (con questo fumetto), poi pensa. Vedi `SpriteSheet.waveToThink`.
    var greeting: String? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()

    private static let fps = SpriteSheet.thinking.fps
    private static let introFrames = SpriteSheet.thinkingIntroFrames
    private static let loopFrames = SpriteSheet.thinkingLoopFrames

    var body: some View {
        if let frames = SpriteSheet.thinking.frames, frames.count >= Self.introFrames + Self.loopFrames {
            if reduceMotion {
                frame(frames[Self.introFrames], index: Self.introFrames, textOpacity: 1)
            } else {
                let prelude = greeting == nil ? nil : SpriteSheet.waveToThink.frames
                let preludeCount = prelude?.count ?? 0
                TimelineView(.animation(minimumInterval: 1 / Self.fps)) { context in
                    let total = context.date.timeIntervalSince(start)
                    if let prelude, total * Self.fps < Double(preludeCount) {
                        // 1) Saluto, poi il saltello fino al posto della mascotte che pensa.
                        let index = Int(total * Self.fps)
                        greetingFrame(prelude[index], index: index)
                    } else {
                        // 2) La mascotte che pensa, dal frame 0 (subito dopo il saluto).
                        let elapsed = total - Double(preludeCount) / Self.fps
                        let index = SpriteSheet.introThenLoop(elapsed: elapsed, now: context.date, fps: Self.fps,
                                                              introFrames: Self.introFrames, loopFrames: Self.loopFrames)
                        // Il testo compare solo a nuvoletta già completa (fine intro), non mentre si gonfia.
                        let textOpacity = min(1, max(0, (elapsed * Self.fps - Double(Self.introFrames)) / 4))
                        frame(frames[index], index: index, textOpacity: textOpacity)
                    }
                }
            }
        }
    }

    /// Frame del saluto: finché la mano è su, il fumetto "Hi!" a destra della
    /// mascotte (dove poi comparirà la nuvoletta), con la codina verso di lei.
    private func greetingFrame(_ image: UIImage, index: Int) -> some View {
        Image(uiImage: image).resizable().interpolation(.high)
            .overlay {
                if let greeting {
                    GeometryReader { geo in
                        let waving = index < SpriteSheet.waveToThinkWavingFrames
                        // Fumetto disegnato (nessun pallino), largo circa 3/4
                        // dell'altezza della mascotte; specchiato, così la codina
                        // punta in basso a sinistra, verso il cappello.
                        let width = geo.size.height * 0.6
                        let height = width * 453 / 636
                        let tip = CGPoint(x: geo.size.width * 0.62, y: geo.size.height * 0.27)
                        Image("ComparsaFumetto")
                            .resizable()
                            .interpolation(.high)
                            .scaleEffect(x: -1, y: 1)
                            .frame(width: width, height: height)
                            .overlay {
                                Text(greeting)
                                    .font(.system(size: width * 0.16, weight: .semibold).italic())
                                    .foregroundStyle(Color.black)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.6)
                                    .frame(width: width * 0.74, height: height * 0.46)
                                    .position(x: width * 0.5, y: height * 0.41)
                            }
                            // La punta della codina (a metà circa del bordo
                            // basso) cade accanto al cappello.
                            .position(x: tip.x - width * 0.02, y: tip.y - height / 2)
                            .opacity(waving ? 1 : 0)
                            .scaleEffect(waving ? 1 : 0.6, anchor: UnitPoint(x: tip.x / geo.size.width,
                                                                             y: tip.y / geo.size.height))
                            .animation(.easeOut(duration: 0.2), value: waving)
                    }
                }
            }
    }

    /// La scritta fa parte della vignetta: stesso nero del contorno (#111111),
    /// carattere arrotondato e pieno come il tratto del disegno, centrata
    /// nell'area libera della nuvoletta, mai fino al bordo.
    private func frame(_ image: UIImage, index: Int, textOpacity: Double) -> some View {
        Image(uiImage: image).resizable().interpolation(.high)
            .overlay {
                if let message {
                    GeometryReader { geo in
                        let area = SpriteSheet.thinkingTextArea
                        let lifts = SpriteSheet.thinkingCloudLift
                        let lift = index >= Self.introFrames
                            ? lifts[min(index - Self.introFrames, lifts.count - 1)] : 0
                        Text(message)
                            .font(.system(size: geo.size.height * area.height * 0.25,
                                          weight: .bold, design: .rounded))
                            .foregroundStyle(SpriteSheet.thinkingInk)
                            .multilineTextAlignment(.center)
                            .lineSpacing(-1)
                            .lineLimit(3)
                            .minimumScaleFactor(0.55)
                            // Un po' più stretta dell'area: non tocca le gobbe della nuvoletta.
                            .frame(width: geo.size.width * area.width * 0.86,
                                   height: geo.size.height * area.height * 0.8)
                            .position(x: geo.size.width * area.midX,
                                      y: geo.size.height * (area.midY + lift))
                            .opacity(textOpacity)
                    }
                }
            }
    }
}

/// Le "zzz" della mascotte che dorme: tre lettere, dalla più piccola alla più
/// grande, che compaiono UNA DOPO L'ALTRA salendo verso destra, poi svaniscono
/// insieme e il ciclo ricomincia (3 s). Le posizioni sono in frazioni del frame.
struct SleepingZzz: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let letters: [(x: CGFloat, y: CGFloat, size: CGFloat)] = [
        (0.72, 0.20, 0.075),
        (0.80, 0.12, 0.095),
        (0.89, 0.04, 0.115)
    ]
    private let cycle: Double = 3.0
    private let step: Double = 0.6           // ritardo tra una "z" e la successiva
    private let color = Color(red: 0.17, green: 0.19, blue: 0.28)

    var body: some View {
        GeometryReader { geo in
            if reduceMotion {
                zzz(in: geo.size, visibility: letters.map { _ in 1 })
            } else {
                TimelineView(.animation) { context in
                    let t = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: cycle)
                    zzz(in: geo.size, visibility: letters.indices.map { visibility(of: $0, at: t) })
                }
            }
        }
        .allowsHitTesting(false)
    }

    /// `visibility[i]`: quanto è visibile la lettera i (0…1), già calcolato.
    private func zzz(in size: CGSize, visibility: [Double]) -> some View {
        ZStack {
            ForEach(letters.indices, id: \.self) { index in
                let letter = letters[index]
                let v = visibility[index]
                Text(verbatim: "z")
                    .font(.system(size: size.width * letter.size, weight: .heavy, design: .rounded))
                    .foregroundStyle(color)
                    .opacity(v)
                    .scaleEffect(0.6 + 0.4 * v)
                    .position(x: size.width * letter.x,
                              y: size.height * letter.y + (1 - v) * size.height * 0.03)
            }
        }
    }

    /// 0 → 1 quando la lettera compare (0,35 s), resta, poi tutte svaniscono
    /// insieme alla fine del ciclo (ultimi 0,5 s).
    private func visibility(of index: Int, at t: Double) -> Double {
        let start = Double(index) * step
        let fadeOutStart = cycle - 0.5
        if t < start { return 0 }
        let appear = min(1, (t - start) / 0.35)
        let disappear = t > fadeOutStart ? max(0, 1 - (t - fadeOutStart) / 0.5) : 1
        return appear * disappear
    }
}
