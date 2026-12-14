//
//  StudyModels.swift
//  Step A – Modello dati (SwiftData)
//
//  Tre "tabelle": Subject (materia), StudyTask (cosa studiare in un giorno),
//  StudySession (una sessione di studio svolta, per la sezione Month).
//

import Foundation
import SwiftData

// MARK: - Utilità sulle date

extension Date {
    /// Mezzanotte del giorno: serve per confrontare i giorni ignorando l'orario.
    var startOfDay: Date { Calendar.current.startOfDay(for: self) }
}

// MARK: - Da dove arriva il materiale (il menu a tendina)

enum StudySource: String, Codable, CaseIterable, Identifiable {
    case pageCount          // "Salva il numero di pagine"
    case syllabus           // "Il sillabus del corso"
    case documentOrSlides   // "PDF o slide"

    var id: String { rawValue }

    var titolo: String {
        switch self {
        case .pageCount:        return String(localized: "Page count")
        case .syllabus:         return String(localized: "Course syllabus")
        case .documentOrSlides: return String(localized: "PDF or slides")
        }
    }
}

// MARK: - Tipo di esame e modalità di studio (i due menu a tendina)

enum ExamMode: String, Codable, CaseIterable, Identifiable {
    case oral, written
    var id: String { rawValue }
    var titolo: String { self == .oral ? String(localized: "Oral exam") : String(localized: "Written exam") }
}

enum StudyMode: String, Codable, CaseIterable, Identifiable {
    case chill, focus, hard
    var id: String { rawValue }
    var titolo: String {
        switch self {
        case .chill: return String(localized: "Chill")
        case .focus: return String(localized: "Focus")
        case .hard:  return String(localized: "Hard")
        }
    }

    /// Minuti di studio in un giorno feriale (sabato e domenica: la metà).
    var dailyMinutes: Int {
        switch self {
        case .chill: return 90
        case .focus: return 180
        case .hard:  return 300
        }
    }

    /// Es. "Up to 1h 30min a day" (per il picker): è il massimo, il piano
    /// divide il materiale su tutti i giorni fino all'esame.
    var paceText: String {
        String(localized: "Up to \(dailyMinutes.durationText) a day · half at weekends")
    }
}

/// Quando si ripassa.
enum ReviewStyle: String, Codable, CaseIterable, Identifiable {
    /// Da 3 a 7 giorni di ripasso alla fine, prima dell'esame.
    case endOfSession
    /// Un giorno di ripasso ogni settimana (mai la domenica) + al massimo 2 alla fine.
    case weekly

    var id: String { rawValue }
    var titolo: String {
        switch self {
        case .endOfSession: return String(localized: "At the end")
        case .weekly:       return String(localized: "Once a week")
        }
    }
    var detail: String {
        switch self {
        case .endOfSession: return String(localized: "2 to 7 review days right before the exam.")
        case .weekly:       return String(localized: "One review day every week (never on Sunday), plus up to 2 days before the exam.")
        }
    }
}

// MARK: - Materia

@Model
final class Subject {
    var name: String
    var examDate: Date
    var colorHex: Int               // es. 0x4EC2D7
    var iconName: String            // nome SF Symbol
    var source: StudySource
    var examMode: ExamMode
    var studyMode: StudyMode
    var totalPages: Int?            // usato se source == .pageCount (o PDF/slide)
    var syllabusText: String?       // usato se source == .syllabus
    var documentName: String?       // nome del PDF/slide importato
    var syncWithCalendar: Bool      // "Sync with iPhone calendar"
    var isFrozen: Bool              // "Freeze session"
    var frozenAt: Date?
    var createdAt: Date
    /// Giorno del piano sbloccato in anticipo con "Skip" (senza aspettare il timer).
    var skippedUnlockDay: Date? = nil
    /// Quando è stato usato "Skip" l'ultima volta: si può usare una volta al giorno.
    var lastSkipAt: Date? = nil
    /// Il piano attuale l'ha fatto Apple Intelligence (non l'algoritmo dell'app).
    var madeWithAppleIntelligence: Bool = false
    /// Quando è stata spuntata la task dell'esame (il giorno dell'esame).
    var examCompletedAt: Date? = nil
    /// Capitoli letti dall'indice del PDF (JSON di [PDFChapter]); nil se non c'erano.
    var chaptersData: Data? = nil
    /// Il PDF è una presentazione (pagine orizzontali): nel piano "Slides".
    var isSlideDeck: Bool = false
    /// Chiave fissa della materia per ritrovare i suoi eventi nel Calendario.
    var calendarKey: String = UUID().uuidString
    /// "Don't study on holidays": niente sessioni nei festivi del Calendario.
    var skipHolidays: Bool = false
    /// Non più usato (il vecchio "Subject type"): resta per i dati già salvati.
    var densityRaw: String? = nil
    /// Risposta a "How long does it take you to study one page?": minuti per
    /// pagina (o slide, o argomento del sillabus). Il piano si basa su questo.
    var minutesPerPage: Double = 5
    /// "Review": alla fine della sessione o una volta a settimana.
    var reviewStyleRaw: String = ReviewStyle.endOfSession.rawValue
    var reviewStyle: ReviewStyle {
        get { ReviewStyle(rawValue: reviewStyleRaw) ?? .endOfSession }
        set { reviewStyleRaw = newValue.rawValue }
    }

    @Relationship(deleteRule: .cascade, inverse: \StudyTask.subject)
    var tasks: [StudyTask] = []

    @Relationship(deleteRule: .cascade, inverse: \StudySession.subject)
    var sessions: [StudySession] = []

    init(name: String,
         examDate: Date,
         colorHex: Int = 0x4EC2D7,
         iconName: String = "book.fill",
         source: StudySource = .pageCount,
         examMode: ExamMode = .written,
         studyMode: StudyMode = .focus,
         totalPages: Int? = nil,
         syllabusText: String? = nil,
         documentName: String? = nil,
         syncWithCalendar: Bool = false) {
        self.name = name
        self.examDate = examDate.startOfDay
        self.colorHex = colorHex
        self.iconName = iconName
        self.source = source
        self.examMode = examMode
        self.studyMode = studyMode
        self.totalPages = totalPages
        self.syllabusText = syllabusText
        self.documentName = documentName
        self.syncWithCalendar = syncWithCalendar
        self.isFrozen = false
        self.frozenAt = nil
        self.createdAt = .now
    }
}

// MARK: - Task giornaliera

@Model
final class StudyTask {
    var title: String               // capitolo / argomento / slide
    var day: Date                   // giorno in cui va studiata (a mezzanotte)
    var pageStart: Int?
    var pageEnd: Int?
    var plannedMinutes: Int
    var isCompleted: Bool
    var completedAt: Date?
    var sortOrder: Int              // ordine nella lista del giorno
    var isReview: Bool              // true = giorno di ripasso (fine piano)
    var subject: Subject?

    init(title: String,
         day: Date,
         pageStart: Int? = nil,
         pageEnd: Int? = nil,
         plannedMinutes: Int = 60,
         sortOrder: Int = 0,
         isReview: Bool = false) {
        self.title = title
        self.day = day.startOfDay
        self.pageStart = pageStart
        self.pageEnd = pageEnd
        self.plannedMinutes = plannedMinutes
        self.isCompleted = false
        self.completedAt = nil
        self.sortOrder = sortOrder
        self.isReview = isReview
    }

    var pagesCount: Int {
        guard let s = pageStart, let e = pageEnd, e >= s else { return 0 }
        return e - s + 1
    }

    /// Spunta / de-spunta la task (ricorda anche quando è stata completata).
    /// Non fa nulla se la materia è congelata.
    func setCompleted(_ done: Bool) {
        guard subject?.isFrozen != true else { return }
        isCompleted = done
        completedAt = done ? .now : nil
    }
}

// MARK: - Sessione di studio svolta

@Model
final class StudySession {
    var startedAt: Date
    var endedAt: Date?
    var pagesStudied: Int
    var subject: Subject?

    init(startedAt: Date = .now, endedAt: Date? = nil, pagesStudied: Int = 0) {
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.pagesStudied = pagesStudied
    }

    var duration: TimeInterval {
        (endedAt ?? .now).timeIntervalSince(startedAt)
    }
}

// MARK: - Calcoli usati da ring, mascotte e calendario

extension Subject {
    /// Freeze: tutto resta com'è (nessun ricalcolo del piano), ma non si può
    /// aggiungere, modificare o spuntare nulla finché non si riprende.
    func freeze() {
        guard !isFrozen else { return }
        isFrozen = true
        frozenAt = .now
    }

    /// Si chiama dal bottone "Start session": riprende lo studio.
    func resume() {
        isFrozen = false
        frozenAt = nil
    }

    /// Task di un giorno, nell'ordine scelto.
    func tasks(on day: Date) -> [StudyTask] {
        tasks.filter { Calendar.current.isDate($0.day, inSameDayAs: day) }
             .sorted { $0.sortOrder < $1.sortOrder }
    }

    /// Avanzamento di un giorno, da 0 a 1.
    func progress(on day: Date) -> Double {
        Subject.weightedProgress(tasks(on: day))
    }

    /// Avanzamento complessivo del piano, da 0 a 1 (anelli della Home).
    var overallProgress: Double {
        Subject.weightedProgress(tasks)
    }

    /// Avanzamento pesato sui minuti: una task da 45 min conta più di una da 15,
    /// così l'anello "cammina" in proporzione al lavoro fatto (come in Fitness).
    static func weightedProgress(_ list: [StudyTask]) -> Double {
        let planned = list.reduce(0) { $0 + max($1.plannedMinutes, 1) }
        guard planned > 0 else { return 0 }
        let done = list.filter(\.isCompleted).reduce(0) { $0 + max($1.plannedMinutes, 1) }
        return Double(done) / Double(planned)
    }

    /// Giorni mancanti all'esame (0 se è oggi, negativo se passato).
    var daysLeft: Int {
        Calendar.current.dateComponents([.day], from: Date.now.startOfDay, to: examDate).day ?? 0
    }
}
