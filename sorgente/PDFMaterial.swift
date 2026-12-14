//
//  PDFMaterial.swift
//  Step G.1 – Lettura di PDF e slide + materiale per il planner
//
//  • Da un PDF legge il numero di pagine e, se c'è, l'indice (i capitoli con
//    le loro pagine). Se le pagine sono orizzontali lo considera una
//    presentazione: nel piano si parla di "Slides" invece che di "Pages".
//  • Con i capitoli, le task portano il nome del capitolo
//    ("Electric Field · 20 pages"); senza indice si divide per pagine/slide.
//  • Usato sia da "Create your study plan!" sia da "Edit your study plan!".
//

import Foundation
import PDFKit
import SwiftData

// MARK: - Capitoli

struct PDFChapter: Codable, Hashable {
    var title: String
    var firstPage: Int
    var lastPage: Int
    var pageCount: Int { lastPage - firstPage + 1 }
}

struct PDFInfo {
    var name: String
    var pageCount: Int
    var chapters: [PDFChapter]
    var isSlides: Bool
}

enum PDFReader {
    /// Legge un PDF scelto con il file importer (gestisce l'accesso sicuro al file).
    ///
    /// Il file viene copiato in una cartella temporanea, letto e la copia viene
    /// cancellata subito: l'app non tiene il PDF, salva solo nome, numero di
    /// pagine e capitoli. Il file originale dell'utente (in File) non viene toccato.
    static func read(_ url: URL) -> PDFInfo? {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }

        let copy = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("pdf")
        guard (try? FileManager.default.copyItem(at: url, to: copy)) != nil else { return nil }
        defer { try? FileManager.default.removeItem(at: copy) }

        guard let document = PDFDocument(url: copy), document.pageCount > 0 else { return nil }

        // Voci di primo livello dell'indice → (titolo, prima pagina)
        var starts: [(title: String, page: Int)] = []
        if let root = document.outlineRoot {
            for i in 0..<root.numberOfChildren {
                guard let item = root.child(at: i) else { continue }
                let title = (item.label ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let destination = item.destination ?? (item.action as? PDFActionGoTo)?.destination
                guard !title.isEmpty, let page = destination?.page else { continue }
                starts.append((title, document.index(for: page) + 1))
            }
        }
        starts.sort { $0.page < $1.page }

        var chapters: [PDFChapter] = []
        for (i, start) in starts.enumerated() {
            let last = i + 1 < starts.count ? starts[i + 1].page - 1 : document.pageCount
            if last >= start.page {
                chapters.append(PDFChapter(title: start.title, firstPage: start.page, lastPage: last))
            }
        }
        if chapters.count < 2 { chapters = [] }     // un solo capitolo non aiuta: si divide per pagine

        let bounds = document.page(at: 0)?.bounds(for: .mediaBox) ?? .zero
        return PDFInfo(name: url.lastPathComponent,
                       pageCount: document.pageCount,
                       chapters: chapters,
                       isSlides: bounds.width > bounds.height)
    }
}

// MARK: - Dati salvati sulla materia

extension Subject {
    /// Capitoli del PDF (vuoto se non c'era l'indice).
    var chapters: [PDFChapter] {
        get {
            guard let chaptersData else { return [] }
            return (try? JSONDecoder().decode([PDFChapter].self, from: chaptersData)) ?? []
        }
        set {
            chaptersData = newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue)
        }
    }
}

// MARK: - Materiale per il planner

enum MaterialBuilder {
    /// Parametri del planner in base al tipo di materiale e ai minuti per
    /// pagina (o slide, o argomento) indicati dall'utente.
    static func config(source: StudySource, isSlides: Bool, minutesPerUnit: Double,
                       syllabus: String? = nil) -> PlannerConfig {
        var config = PlannerConfig()
        config.minutesPerWeight = max(minutesPerUnit, 0.5)
        // Sillabus con le ore di lezione: la risposta è "minuti per ora di
        // lezione" e i pesi sono in decimi d'ora.
        if source == .syllabus, let syllabus, syllabusHasHours(syllabus) {
            config.minutesPerWeight = max(minutesPerUnit / 10, 0.1)
        }
        if source == .documentOrSlides && isSlides {
            config.pageNoun = String(localized: "Slide")
            config.pagesNoun = String(localized: "Slides")
        }
        return config
    }

    static func units(from chapters: [PDFChapter]) -> [PlanUnit] {
        chapters.map { PlanUnit(title: $0.title, weight: $0.pageCount,
                                firstPage: $0.firstPage, lastPage: $0.lastPage) }
    }

    // MARK: Sillabus

    /// Un modulo del sillabus ("Modulo 1 – Introduzione ai DBMS (12 ore)")
    /// con i suoi argomenti (la descrizione divisa alle virgole).
    struct SyllabusModule {
        var label: String          // "Modulo 1" (per i titoli delle task)
        var title: String          // titolo senza le ore
        var hours: Double?         // ore di lezione, se scritte
        var subtopics: [String]
    }

    /// Righe che aprono un modulo: "Modulo 1", "Module 2", "Unità 3", "Capitolo 4",
    /// "Chapter 5", "Lezione 6", "Parte 7", "Settimana 8", "Week 9", "Unit 10"…
    private static let headerPattern =
        #"^(modulo|module|unit[àa]|unit|capitolo|chapter|lezione|lecture|parte|part|settimana|week|sezione|section|tema)\s*\d+"#
    /// Ore di lezione: "(12 ore)", "12 h", "18 hours", "10 ore".
    private static let hoursPattern = #"\(?\s*(\d+(?:[.,]\d+)?)\s*(ore|ora|h|hours?|hrs?)\b\s*\)?"#

    /// Il sillabus diviso in moduli, se il testo è organizzato a moduli
    /// (una riga di titolo e sotto la descrizione). Il titolo del corso o
    /// altre righe prima del primo modulo vengono ignorati.
    /// Vuoto se non ci sono moduli (allora vale un argomento per riga).
    static func modules(from syllabus: String) -> [SyllabusModule] {
        let lines = syllabus.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        func isHeader(_ line: String) -> Bool {
            line.range(of: headerPattern, options: [.regularExpression, .caseInsensitive]) != nil
        }
        guard lines.contains(where: isHeader) else { return [] }

        var result: [SyllabusModule] = []
        var description: [String] = []
        func closeModule() {
            guard !result.isEmpty else { return }
            let text = description.joined(separator: ", ")
            result[result.count - 1].subtopics += splitList(text)
            description = []
        }
        for line in lines {
            if isHeader(line) {
                closeModule()
                // "Modulo 1 – Titolo (12 ore): descrizione"
                var header = line
                var inline = ""
                if let colon = header.firstIndex(of: ":") {
                    inline = String(header[header.index(after: colon)...])
                    header = String(header[..<colon])
                }
                var hours: Double? = nil
                if let range = header.range(of: hoursPattern, options: [.regularExpression, .caseInsensitive]) {
                    let digits = header[range].filter { $0.isNumber || $0 == "." || $0 == "," }
                    hours = Double(digits.replacingOccurrences(of: ",", with: "."))
                    header.removeSubrange(range)
                }
                header = header.trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: "–—-:.")))
                // Etichetta corta per le task: la parte prima del trattino ("Modulo 1").
                var label = header
                for separator in [" – ", " — ", " - "] {
                    if let range = label.range(of: separator) { label = String(label[..<range.lowerBound]) }
                }
                label = label.trimmingCharacters(in: .whitespaces)
                result.append(SyllabusModule(label: String(label.prefix(24)), title: header,
                                             hours: hours, subtopics: []))
                if !inline.trimmingCharacters(in: .whitespaces).isEmpty { description.append(inline) }
            } else if !result.isEmpty {
                description.append(line)
            }
        }
        closeModule()
        return result
    }

    /// Testo diviso alle virgole, ai ";" e ai punti elenco, ma non dentro le
    /// parentesi: "raggruppamenti (GROUP BY, HAVING)" resta un argomento solo.
    private static func splitList(_ text: String) -> [String] {
        var parts: [String] = []
        var current = ""
        var depth = 0
        for ch in text {
            if depth == 0 && ",;•◦▪\n".contains(ch) {
                parts.append(current); current = ""
                continue
            }
            if ch == "(" || ch == "[" { depth += 1 }
            if ch == ")" || ch == "]" { depth = max(0, depth - 1) }
            current.append(ch)
        }
        parts.append(current)
        return parts.map(cleanTopic).filter { $0.count > 1 }
    }

    /// Ci sono le ore di lezione dei moduli: il tempo si chiede per ora di lezione.
    static func syllabusHasHours(_ syllabus: String) -> Bool {
        modules(from: syllabus).contains { $0.hours != nil }
    }

    /// Pezzi di studio del sillabus.
    /// • A moduli: ogni argomento del modulo è un pezzo ("Modulo 1 · Architettura
    ///   di un DBMS"), così un modulo si divide da solo su più giorni. Con le ore
    ///   di lezione il peso è in decimi d'ora (vedi `config`): un modulo da 18 ore
    ///   pesa più di uno da 10.
    /// • Senza moduli: un argomento per riga (o per punto elenco / ";").
    static func syllabusUnits(from syllabus: String) -> [PlanUnit] {
        let mods = modules(from: syllabus)
        guard !mods.isEmpty else {
            let separators = CharacterSet.newlines.union(CharacterSet(charactersIn: "•◦▪;"))
            return syllabus.components(separatedBy: separators)
                .map(cleanTopic)
                .filter { !$0.isEmpty }
                .map { PlanUnit(title: $0) }
        }
        let known = mods.compactMap(\.hours)
        let usesHours = !known.isEmpty
        let averageHours = usesHours ? known.reduce(0, +) / Double(known.count) : 0
        var units: [PlanUnit] = []
        for module in mods {
            let pieces = module.subtopics.isEmpty ? [module.title] : module.subtopics
            let weight: Int
            if usesHours {
                let tenths = (module.hours ?? averageHours) * 10
                weight = max(1, Int((tenths / Double(pieces.count)).rounded()))
            } else {
                weight = 1
            }
            for piece in pieces {
                let title = module.subtopics.isEmpty ? module.title : "\(module.label) · \(piece)"
                units.append(PlanUnit(title: title, weight: weight))
            }
        }
        return units
    }

    /// Titoli degli argomenti del sillabus (gli stessi delle task di studio).
    static func topics(from syllabus: String) -> [String] {
        syllabusUnits(from: syllabus).map(\.title)
    }

    private static func cleanTopic(_ raw: String) -> String {
        var topic = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        // "1." "12)" "(3)" "a)" "b." "-" "–" "*" "·" all'inizio.
        if let range = topic.range(of: #"^(\(?\d{1,3}[.)]|[a-zA-Z][.)]\s|[-–—*·])\s*"#,
                                   options: .regularExpression) {
            topic.removeSubrange(range)
        }
        topic = topic.trimmingCharacters(in: .whitespaces)
        if topic.hasSuffix(".") { topic.removeLast() }
        return topic.trimmingCharacters(in: .whitespaces)
    }

    /// Tutto il materiale (nuovo piano).
    static func material(source: StudySource, pageCount: Int,
                         syllabus: String, chapters: [PDFChapter]) -> StudyMaterial? {
        switch source {
        case .pageCount:
            return pageCount > 0 ? .pages(pageCount) : nil
        case .syllabus:
            let list = syllabusUnits(from: syllabus)
            return list.isEmpty ? nil : .topics(list)
        case .documentOrSlides:
            if !chapters.isEmpty { return .topics(units(from: chapters)) }
            return pageCount > 0 ? .pages(pageCount) : nil
        }
    }
}

// MARK: - Cosa è già stato studiato (Edit del piano)

extension Subject {
    /// Un capitolo/argomento è fatto se tutte le sue task di studio
    /// (anche "(1/2)", "(2/2)" e "· 20 pages") sono completate.
    func isTopicDone(_ topic: String) -> Bool {
        let all = tasks.filter {
            !$0.isReview && ($0.title == topic
                             || $0.title.hasPrefix(topic + " (")
                             || $0.title.hasPrefix(topic + " ·"))
        }
        return !all.isEmpty && all.allSatisfy(\.isCompleted)
    }

    /// Prima pagina (o slide) non ancora studiata: si studia in ordine.
    var firstPageToStudy: Int {
        var done = Set<Int>()
        for task in tasks where task.isCompleted && !task.isReview {
            if let a = task.pageStart, let b = task.pageEnd, b >= a { done.formUnion(a...b) }
        }
        var page = 1
        while done.contains(page) { page += 1 }
        return page
    }
}
