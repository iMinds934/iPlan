//
//  SubjectPalette.swift
//  Step D – Icone e colori disponibili per personalizzare le materie
//
//  Icone della riga rapida prese da "Customize Rings" in Sketch.
//  Colori: lista chiusa (niente ColorPicker), scelti per reggere il testo bianco.
//  Usata sia da Customize Rings sia da "Create your study plan!".
//

import Foundation
import SwiftData

enum SubjectPalette {
    /// Le 7 icone della riga rapida (ordine di Sketch).
    static let quickIcons = ["atom", "laptopcomputer", "stethoscope", "camera",
                             "leaf", "movieclapper", "doc.text"]

    /// Tutte le icone, mostrate premendo "+".
    static let allIcons = quickIcons + [
        "book.fill", "function", "sum", "testtube.2", "brain.head.profile",
        "pencil.and.ruler.fill", "globe.europe.africa.fill", "paintpalette.fill",
        "building.columns.fill", "chart.bar.fill", "eurosign.circle", "scalemass",
        "music.note", "hammer", "cpu", "graduationcap", "character.book.closed", "globe"
    ]

    /// I colori disponibili. Sono gli id salvati nelle materie (non cambiano,
    /// così le materie già create restano dello stesso colore): ognuno ha due
    /// toni, vedi `tone(for:)`.
    static let colors: [Int] = [
        0x4EC2D7,   // celeste
        0xFF821D,   // arancione
        0x2F6FDB,   // blu
        0x2E8B57,   // verde
        0x6437DB,   // viola
        0xC2307A    // rosa
    ]

    /// Due toni per colore:
    /// - `ring`: brillante, per anelli, pallini, barre, scelta del colore;
    /// - `fill`: più scuro e saturo, per i riquadri con il testo bianco e per
    ///   il testo colorato su sfondo chiaro (contrasto con il bianco ≥ 4.5, WCAG).
    struct Tone { let ring: Int; let fill: Int }

    static func tone(for hex: Int) -> Tone {
        switch hex {
        //                          brillante        scuro (contrasto col bianco)
        case 0x4EC2D7: return Tone(ring: 0x3CCFEA, fill: 0x0F7F96)   // celeste   4.7
        case 0xFF821D: return Tone(ring: 0xFF8A1F, fill: 0xC25100)   // arancione 4.6
        case 0x2F6FDB: return Tone(ring: 0x3D8BFF, fill: 0x2563EB)   // blu       5.2
        case 0x2E8B57: return Tone(ring: 0x2DCB75, fill: 0x15803D)   // verde     5.0
        case 0x6437DB: return Tone(ring: 0x8B5CF6, fill: 0x6D28D9)   // viola     7.1
        case 0xC2307A: return Tone(ring: 0xF2449A, fill: 0xBE1E6E)   // rosa      5.8
        default:       return Tone(ring: hex, fill: hex)
        }
    }

    /// Numero massimo di materie (e quindi di anelli) seguite insieme.
    static let maxSubjects = 3
}

// MARK: - Modifica dello stile, bloccata se la materia è congelata

extension Subject {
    /// Cambia nome, icona e colore della materia. Non fa nulla se la materia è
    /// congelata: il blocco vale a livello di dati, non solo nella grafica.
    /// Un nome vuoto viene ignorato (resta quello di prima).
    func updateStyle(name: String, iconName: String, colorHex: Int) {
        guard !isFrozen else { return }
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanName.isEmpty { self.name = cleanName }
        self.iconName = iconName
        self.colorHex = colorHex
    }
}
