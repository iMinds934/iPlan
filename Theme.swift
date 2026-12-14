//
//  Theme.swift
//  Step 1 – Design system: colori e font
//

import SwiftUI

// MARK: - Color da codice HEX

extension Color {
    /// Uso: Color(hex: 0x4EC2D7)
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red:   Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8)  & 0xFF) / 255,
            blue:  Double( hex        & 0xFF) / 255,
            opacity: opacity
        )
    }
}

// MARK: - Modalità scura

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red:   CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8)  & 0xFF) / 255,
                  blue:  CGFloat( hex        & 0xFF) / 255,
                  alpha: alpha)
    }

    /// Stesso colore, un po' più scuro e meno acceso: per la modalità scura.
    func softenedForDarkMode() -> UIColor {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard getHue(&h, saturation: &s, brightness: &b, alpha: &a) else { return self }
        return UIColor(hue: h, saturation: s * 0.92, brightness: b * 0.84, alpha: a)
    }
}

extension Color {
    /// Un colore per il tema chiaro e uno per quello scuro.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }

    /// Colore di una materia (anello, card, barre): quello scelto, e in
    /// modalità scura lo stesso tono un po' più scuro, così resta in armonia
    /// con gli sfondi scuri senza essere pesante.
    /// Il colore della materia nel tono BRILLANTE: anelli, pallini, barre,
    /// mappa, scelta del colore. Per testo e riquadri con testo: `subjectFill`.
    static func subject(_ hex: Int) -> Color {
        let ring = SubjectPalette.tone(for: hex).ring
        return Color(uiColor: UIColor { traits in
            let base = UIColor(hex: UInt32(ring))
            return traits.userInterfaceStyle == .dark ? base.softenedForDarkMode() : base
        })
    }

    /// Il colore della materia nel tono SCURO: riquadri con il testo bianco
    /// (task di Today, settimana, conto alla rovescia…) e testo colorato su
    /// sfondo chiaro. È già scuro: uguale anche nella modalità scura.
    static func subjectFill(_ hex: Int) -> Color {
        Color(uiColor: UIColor(hex: UInt32(SubjectPalette.tone(for: hex).fill)))
    }
}

// MARK: - Palette
//
// Ogni colore ha la sua versione per la modalità scura: stessi toni, un po'
// più scuri; sfondi grigio-blu scuri (non nero pieno), così l'insieme resta
// leggero.

enum AppColor {
    // Colori di brand (da te)
    static let celeste   = Color(light: 0x4EC2D7, dark: 0x3FA8BC)
    static let arancione = Color(light: 0xFF821D, dark: 0xE8761C)

    // Sfondo dell'app (da te)
    static let sfondo = Color(light: 0xF5F5F7, dark: 0x121318)

    // Colori ricavati dagli screen (stimati: da confermare)
    static let sfondoMappa   = Color(light: 0xE8F5FD, dark: 0x16293A) // solo mappa progressi
    static let stella        = Color(light: 0xF5B400, dark: 0xDDA300) // stella dei giorni completati (mappa)

    // Mappa: nuvole, sentiero e pallini
    static let nuvola        = Color(light: 0xFFFFFF, dark: 0x24394B)
    static let sentiero      = Color(light: 0xFFFFFF, dark: 0x5C7A8E)
    static let nodo          = Color(light: 0xFFFFFF, dark: 0x1F2A36)

    // Stato "Freeze session" (schermate grigie)
    static let congelatoAnello = Color(light: 0xDFE3E6, dark: 0x3A4045)
    static let congelatoBanner = Color(light: 0xAAB5B7, dark: 0x5D686B)

    // Testi e superfici (card): bianche di giorno, grigio scuro la sera
    static let superficie = Color(light: 0xFFFFFF, dark: 0x1E2026)
}

// MARK: - Liquid Glass

extension View {
    /// Vetro "Liquid Glass" di iOS 26 nella forma indicata; sulle versioni
    /// precedenti un materiale traslucido di sistema (stesso effetto sfocato).
    @ViewBuilder
    func liquidGlass<S: Shape>(in shape: S) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: shape)
        } else {
            self.background(.regularMaterial, in: shape)
        }
    }
}

// MARK: - Font (SF Pro = font di sistema)

enum AppFont {
    static let titoloGrande = Font.system(size: 28, weight: .bold)
    static let titolo       = Font.system(size: 20, weight: .semibold)
    static let corpo        = Font.system(size: 16, weight: .regular)
    static let corpoBold    = Font.system(size: 16, weight: .semibold)
    static let didascalia   = Font.system(size: 12, weight: .regular)
    /// Numeri dentro gli anelli (es. "80%")
    static let numeroAnello = Font.system(size: 22, weight: .bold, design: .rounded)
}

// MARK: - Durate (es. 90 → "1h 30min")

extension Int {
    /// Minuti scritti come nello Sketch: "45min", "1h", "1h 30min".
    var durationText: String {
        let hours = self / 60, minutes = self % 60
        if hours == 0 { return "\(minutes)min" }
        return minutes == 0 ? "\(hours)h" : "\(hours)h \(minutes)min"
    }
}

// MARK: - Misure ricorrenti

enum AppSpacing {
    static let piccolo: CGFloat = 8
    static let medio: CGFloat = 16
    static let grande: CGFloat = 24
    static let raggioCard: CGFloat = 16
}

// MARK: - Stato "Freeze"

extension View {
    /// Desaturato e non modificabile. Si applica ai componenti che si possono
    /// modificare (spunte, "Modify session", ecc.), NON al bottone "Start session"
    /// e NON ai link di navigazione: le altre pagine restano visitabili.
    func frozenLook(_ isFrozen: Bool) -> some View {
        self.saturation(isFrozen ? 0 : 1)
            .disabled(isFrozen)
    }
}

// MARK: - Bottone principale (celeste, es. "Continue")

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppFont.corpoBold)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(
                AppColor.celeste.opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4),
                in: RoundedRectangle(cornerRadius: 14)
            )
    }
}
