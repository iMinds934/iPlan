//
//  StudyPlanner.swift
//  Step B → Planner v2 – Divisione del materiale sui giorni
//  (iPhone senza Apple Intelligence; con Apple Intelligence il piano lo farà il modello)
//
//  Regole (concordate):
//  • Il tempo di ogni pagina (o slide, o argomento) è quello indicato
//    dall'utente: "How long does it take you to study one page?".
//  • Il piano copre SEMPRE tutto il periodo: dal giorno in cui viene creato
//    (oggi) al giorno prima dell'esame. Il materiale si divide su tutti i giorni
//    di studio di quel periodo (tolti ripassi, festivi, giorni in cui non ci sei),
//    in proporzione al tempo di ogni giorno (il weekend la metà).
//  • Study Mode = ore MASSIME al giorno: Chill 1h30, Focus 3h, Hard 5h nei
//    giorni feriali, la metà il sabato e la domenica. Se il materiale sta sotto
//    quel ritmo, ogni giorno si studia meno; se non ci sta, i minuti che mancano
//    si spalmano sugli stessi giorni (fino a 8 h, 4 h nel weekend); poi al
//    massimo -10 % di minuti per pagina; se non basta ancora, avviso e piano
//    con ciò che sta a 8 h al giorno.
//  • Ripasso: "At the end" = 2–7 giorni subito prima dell'esame (più materiale,
//    più giorni); "Once a week" = un giorno a settimana (mai la domenica) con il
//    materiale della settimana + 2 giorni prima dell'esame.
//  • Con Apple Intelligence i giorni e i minuti di studio li propone il modello;
//    il planner li controlla. Senza, lo fa l'algoritmo con le stesse regole.
//  • Niente studio nei festivi (se scelto), nei giorni in cui l'utente non c'è,
//    nei giorni bloccati dal Calendario (se sincronizzato) e nel giorno
//    d'esame di un'altra materia.
//  • Ogni giornata è divisa in blocchi da massimo 45 min e, dove il materiale
//    lo permette, in almeno 3 task.
//
//  È logica PURA: non tocca il database. Il salvataggio è in fondo (apply).
//

import Foundation
import SwiftData

// MARK: - Cosa studiare

/// Un pezzo di materiale: un argomento del sillabus, un gruppo di slide, ecc.
/// `weight` = quanto è "grosso" (pagine, slide, o punti di difficoltà). Minimo 1.
struct PlanUnit: Hashable {
    var title: String
    var weight: Int = 1
    var firstPage: Int? = nil       // capitoli di un PDF: pagine del capitolo
    var lastPage: Int? = nil
    var minutes: Int? = nil         // stima di Apple Intelligence (se c'è vince sul peso)
}

/// Quanto tempo c'è davvero, giorno per giorno.
struct DayAvailability {
    var excluded: Set<Date> = []            // festivi del Calendario, esami di altre materie
    var busyMinutes: [Date: Int] = [:]      // impegni personali (7–23)
    var othersMinutes: [Date: Int] = [:]    // studio già previsto per le altre materie
}

enum StudyMaterial {
    case pages(Int)                         // numero di pagine, PDF o slide (da pagina 1)
    case pageRange(first: Int, last: Int)   // solo le pagine rimaste (Edit del piano)
    case topics([PlanUnit])                 // sillabus / capitoli
}

// MARK: - Parametri (tutti in un posto, così si ritoccano facilmente)

struct PlannerConfig {
    /// Sabato e domenica si studia la metà (si possono avere impegni).
    /// Le ore di un giorno feriale sono quelle della Study Mode (StudyMode.dailyMinutes).
    var weekendFactor: Double = 0.5
    /// Il piano va da oggi fino all'esame, senza tetto (un anno al massimo).
    var maxSessionDays = 366
    /// Se il tempo non basta, i minuti per pagina calano al massimo del 10 %.
    var maxSpeedUp = 0.9

    /// Minuti per pagina (o slide, o argomento del sillabus): è la risposta
    /// dell'utente a "How long does it take you to study one page?".
    var minutesPerWeight: Double = 5
    var maxBlockMinutes = 45              // durata massima di una task
    var minTasksPerDay = 3                // task minime al giorno (se il materiale lo permette)
    var minBlockMinutes = 10              // un blocco non scende sotto questi minuti
    /// Massimo di studio in un giorno, sommando TUTTI gli esami (anche il ripasso): 8 h.
    var maxDailyMinutes = 8 * 60
    var wakingMinutes = 16 * 60           // giornata utile: dalle 7 alle 23
    var pageNoun = String(localized: "Page")      // "Slide" per le presentazioni
    var pagesNoun = String(localized: "Pages")    // "Slides" per le presentazioni
}

// MARK: - Risultato

struct PlannedItem: Identifiable {
    let id = UUID()
    var title: String
    var pageStart: Int?
    var pageEnd: Int?
    var minutes: Int
}

enum PlannedDayKind { case newMaterial, review }

struct PlannedDay: Identifiable {
    let id = UUID()
    var date: Date
    var kind: PlannedDayKind
    var items: [PlannedItem]
    var totalMinutes: Int { items.reduce(0) { $0 + $1.minutes } }
}

/// Il piano non sta nei giorni disponibili neanche studiando 8 ore al giorno
/// (sessione di massimo 29 giorni). Il messaggio dice anche come renderlo realistico.
struct UnrealisticPlan: Equatable {
    var neededDays: Int         // giorni necessari a 8 h al giorno
    var availableDays: Int      // giorni disponibili (al massimo 29)
    var studyMode: StudyMode
    var sharedWithOtherExams = false    // parte del tempo è già presa da altri esami
    /// Soluzioni: materiale massimo che ci sta, minuti per unità che servirebbero,
    /// data d'esame da cui il piano ci sta.
    var maxUnits: Int = 0
    var currentUnits: Int = 0
    var unitNoun: String = String(localized: "pages")
    var unitSingular: String = String(localized: "page")
    var minutesPerUnitNeeded: Double? = nil
    var examDateThatFits: Date? = nil

    var message: String {
        var text = String(localized: "Even studying up to 8 hours a day, this plan needs about \(neededDays) days, but only \(availableDays) are available (a study plan lasts at most 29 days).")
        if sharedWithOtherExams {
            text += " " + String(localized: "Part of each day is already planned for your other exams.")
        }
        var fixes: [String] = []
        if let date = examDateThatFits {
            fixes.append(String(localized: "move the exam to \(date.formatted(.dateTime.day().month(.wide))) or later"))
        }
        if let minutes = minutesPerUnitNeeded, minutes >= 1 {
            fixes.append(String(localized: "if you're faster, set about \(Int(minutes)) min per \(unitSingular)"))
        }
        if sharedWithOtherExams {
            fixes.append(String(localized: "choose a lighter Study Mode for your other exams"))
        }
        if !fixes.isEmpty {
            text += "\n\n" + String(localized: "To make it realistic:") + "\n• " + fixes.joined(separator: "\n• ")
        }
        return text
    }
}

struct PlanResult {
    var days: [PlannedDay]
    var warnings: [String]
    var unrealistic: UnrealisticPlan? = nil
    var madeWithAppleIntelligence = false
    /// Giorni che avanzano prima dell'esame: liberi, fuori dal piano.
    var extraDays: Int = 0      // ora: giorni liberi PRIMA che la sessione cominci
    /// Diagnosi di Apple Intelligence (solo per i test, nel riepilogo in DEBUG).
    var intelligenceNote: String? = nil
    /// Le ore della Study Mode non bastavano: le giornate sono più lunghe (max 8 h).
    var isCompressed = false
    var studyDays: Int { days.filter { $0.kind == .newMaterial }.count }
}

/// Un giorno della finestra di studio con il tempo libero per questo esame.
struct StudySlot {
    var date: Date
    var capacity: Int
}

// MARK: - Il planner

enum StudyPlanner {

    /// Giorni utili da `startDate` al giorno prima dell'esame, tolti festivi
    /// (se scelto), giorni occupati, esami di altre materie.
    static func availableDates(startDate: Date, examDate: Date, restWeekdays: Set<Int>,
                               availability: DayAvailability) -> [Date] {
        let calendar = Calendar.current
        var dates: [Date] = []
        var cursor = startDate.startOfDay
        let exam = examDate.startOfDay
        while cursor < exam {
            if !restWeekdays.contains(calendar.component(.weekday, from: cursor)),
               !availability.excluded.contains(cursor) {
                dates.append(cursor)
            }
            cursor = calendar.date(byAdding: .day, value: 1, to: cursor)!
        }
        return dates
    }

    /// Tempo libero di un giorno per questo esame: 8 h meno lo studio già
    /// previsto per gli altri esami e, se sincronizzato, meno gli impegni (7–23).
    static func capacity(_ day: Date, availability: DayAvailability, config: PlannerConfig) -> Int {
        let others = availability.othersMinutes[day] ?? 0
        var value = config.maxDailyMinutes - others
        if let busy = availability.busyMinutes[day] {
            value = min(value, config.wakingMinutes - busy - others)
        }
        return value >= config.minBlockMinutes ? value : 0
    }

    /// Il materiale in piccoli pezzi, in ordine, con i loro minuti.
    /// I capitoli diventano una pagina per pezzo e gli argomenti del sillabus
    /// parti da circa 15 minuti: così un capitolo lungo si può dividere su più
    /// giorni e nessun giorno supera il suo tempo libero (mai oltre 8 h).
    /// `parents[i]` = capitolo/argomento a cui appartiene il pezzo i.
    static func unitMinutes(_ material: StudyMaterial, config: PlannerConfig)
        -> (units: [PlanUnit], minutes: [Int], firstPage: Int, parents: [Int], titles: [String]) {
        var units: [PlanUnit] = []
        var parents: [Int] = []
        var titles: [String] = []
        /// Divide `total` minuti in `n` parti intere che sommano a `total`.
        func shares(_ total: Int, _ n: Int) -> [Int] {
            (0..<n).map { k in total * (k + 1) / n - total * k / n }
        }
        switch material {
        case .pages(let total):
            units = (0..<max(total, 0)).map { PlanUnit(title: "Page \($0 + 1)") }
        case .pageRange(let first, let last):
            units = (first...max(first, last)).map { PlanUnit(title: "Page \($0)") }
        case .topics(let list):
            for (p, unit) in list.enumerated() {
                titles.append(unit.title)
                let total = unit.minutes ?? max(1, Int((Double(max(unit.weight, 1)) * config.minutesPerWeight).rounded()))
                if let a = unit.firstPage, let b = unit.lastPage, b >= a {
                    for (page, m) in zip(a...b, shares(total, b - a + 1)) {
                        units.append(PlanUnit(title: unit.title, firstPage: page, lastPage: page, minutes: m))
                        parents.append(p)
                    }
                } else {
                    let n = max(1, Int((Double(total) / 15).rounded()))
                    for m in shares(total, n) {
                        units.append(PlanUnit(title: unit.title, minutes: m))
                        parents.append(p)
                    }
                }
            }
        }
        let firstPage: Int
        if case .pageRange(let first, _) = material { firstPage = first } else { firstPage = 1 }
        let minutes = units.map { unit in
            unit.minutes ?? max(1, Int((Double(max(unit.weight, 1)) * config.minutesPerWeight).rounded()))
        }
        return (units, minutes, firstPage, parents, titles)
    }

    /// Minuti di studio di questo esame in un giorno: il ritmo della Study Mode
    /// (metà nel weekend), mai oltre il tempo libero del giorno (8 h con gli
    /// altri esami, impegni del Calendario).
    static func dayLoad(_ day: Date, mode: StudyMode, availability: DayAvailability,
                        config: PlannerConfig) -> Int {
        let free = capacity(day, availability: availability, config: config)
        let weekday = Calendar.current.component(.weekday, from: day)
        let pace = Double(mode.dailyMinutes) * (weekday == 1 || weekday == 7 ? config.weekendFactor : 1)
        let load = min(Int(pace.rounded()), free)
        return load >= config.minBlockMinutes ? load : 0
    }

    /// Primo giorno della sessione: oggi (il giorno in cui si crea il piano).
    static func sessionStart(_ startDate: Date, examDate: Date, config: PlannerConfig) -> Date {
        let earliest = Calendar.current.date(byAdding: .day, value: -config.maxSessionDays,
                                             to: examDate.startOfDay) ?? startDate
        return max(startDate.startOfDay, earliest)
    }

    /// Massimo di un giorno quando le ore della Study Mode non bastano:
    /// 8 h (4 h nel weekend), meno gli altri esami e gli impegni.
    static func maxLoad(_ day: Date, availability: DayAvailability, config: PlannerConfig) -> Int {
        let weekday = Calendar.current.component(.weekday, from: day)
        let top = Double(config.maxDailyMinutes) * (weekday == 1 || weekday == 7 ? config.weekendFactor : 1)
        let value = min(Int(top), capacity(day, availability: availability, config: config))
        return value >= config.minBlockMinutes ? value : 0
    }

    /// Giorni di ripasso settimanale: in ogni settimana (lun–dom) l'ultimo
    /// giorno disponibile che non sia domenica (di solito il sabato).
    static func weeklyReviewDays(in dates: [Date]) -> Set<Date> {
        var calendar = Calendar.current
        calendar.firstWeekday = 2
        var lastOfWeek: [Date: Date] = [:]
        for day in dates where calendar.component(.weekday, from: day) != 1 {
            guard let week = calendar.dateInterval(of: .weekOfYear, for: day)?.start else { continue }
            lastOfWeek[week] = max(lastOfWeek[week] ?? day, day)
        }
        return Set(lastOfWeek.values)
    }

    /// Giorni di ripasso subito prima dell'esame: da 2 a 7 con "At the end"
    /// (più materiale, più giorni: circa 1 ogni 4 giorni di studio), 2 con "Once a week".
    static func finalReviewCount(totalMinutes: Int, mode: StudyMode, style: ReviewStyle) -> Int {
        switch style {
        case .weekly:
            return 2
        case .endOfSession:
            let studyDays = Double(totalMinutes) / Double(mode.dailyMinutes)
            return min(7, max(2, Int((studyDays / 4).rounded(.up))))
        }
    }

    /// Giorni in cui Apple Intelligence può mettere lo studio (tolti il ripasso
    /// finale e i giorni di ripasso settimanale), con il massimo di minuti di
    /// ognuno (le ore della Study Mode, metà nel weekend, entro le 8 h).
    static func studySlots(material: StudyMaterial, startDate: Date, examDate: Date,
                           studyMode: StudyMode, reviewStyle: ReviewStyle,
                           availability: DayAvailability, config: PlannerConfig) -> [StudySlot] {
        let total = unitMinutes(material, config: config).minutes.reduce(0, +)
        let usable = availableDates(startDate: startDate, examDate: examDate, restWeekdays: [],
                                    availability: availability)
            .filter { dayLoad($0, mode: studyMode, availability: availability, config: config) > 0 }
        let finalCount = min(finalReviewCount(totalMinutes: total, mode: studyMode, style: reviewStyle),
                             max(0, usable.count - 1))
        let limit = Calendar.current.date(byAdding: .day, value: config.maxSessionDays, to: startDate.startOfDay) ?? examDate
        let body = Array(usable.dropLast(finalCount)).filter { $0 < limit }
        let weekly = reviewStyle == .weekly ? weeklyReviewDays(in: body) : []
        return body.filter { !weekly.contains($0) }.map {
            StudySlot(date: $0, capacity: dayLoad($0, mode: studyMode, availability: availability, config: config))
        }
    }

    /// Crea sempre un piano, senza mai superare 8 h al giorno:
    /// 1) studio da oggi (entro 29 giorni) alle ore della Study Mode (o di Apple
    ///    Intelligence), ripasso negli ultimi giorni prima dell'esame;
    ///    se i giorni non bastano, giornate più lunghe fino a 8 h;
    /// 2) se non basta, minuti per pagina ridotti al massimo del 10 %;
    /// 3) se non basta ancora, avviso e piano a 8 h con i giorni che ci sono.
    /// - Parameter schedule: minuti di studio per giorno decisi da Apple
    ///   Intelligence (già controllati). Senza, il calendario lo fa l'algoritmo.
    static func makePlan(material: StudyMaterial,
                         startDate: Date,
                         examDate: Date,
                         examMode: ExamMode,
                         studyMode: StudyMode,
                         reviewStyle: ReviewStyle = .endOfSession,
                         restWeekdays: Set<Int> = [],
                         availability: DayAvailability = DayAvailability(),
                         config: PlannerConfig = PlannerConfig(),
                         schedule: [Date: Int]? = nil) -> PlanResult {
        func run(speed: Double = 1, partial: Bool = false, schedule: [Date: Int]? = nil) -> PlanResult {
            attempt(material: material, startDate: startDate, examDate: examDate, examMode: examMode,
                    studyMode: studyMode, reviewStyle: reviewStyle, restWeekdays: restWeekdays,
                    availability: availability, config: config, schedule: schedule,
                    speed: speed, partial: partial)
        }
        let first = run(schedule: schedule)
        guard first.unrealistic != nil else { return first }

        // 2) Minuti per pagina al massimo il 10 % in meno.
        let faster = run(speed: config.maxSpeedUp)
        if faster.unrealistic == nil {
            let before = config.minutesPerWeight
            return adjusted(faster, String(localized: "To fit everything before the exam, the plan gives about \(formatMinutes(before * config.maxSpeedUp)) per \(unitName(material, config: config)) instead of \(formatMinutes(before))."))
        }

        // 3) Piano a 8 h al giorno con i giorni che ci sono (avviso nel risultato).
        let partial = run(speed: config.maxSpeedUp, partial: true)
        return partial.days.isEmpty ? first : adjusted(partial, nil)
    }

    private static func unitPlural(_ material: StudyMaterial, config: PlannerConfig) -> String {
        if case .topics(let list) = material, list.allSatisfy({ $0.firstPage == nil }) {
            return String(localized: "topics")
        }
        return config.pagesNoun.lowercased()
    }

    private static func unitName(_ material: StudyMaterial, config: PlannerConfig) -> String {
        if case .topics(let list) = material, list.allSatisfy({ $0.firstPage == nil }) {
            return String(localized: "topic")
        }
        return config.pageNoun.lowercased()
    }

    private static func formatMinutes(_ value: Double) -> String {
        value >= 1 ? Int(value.rounded()).durationText : String(localized: "less than 1 min")
    }

    /// Piano adattato: avviso in cima e niente calendario di Apple Intelligence.
    private static func adjusted(_ plan: PlanResult, _ note: String?) -> PlanResult {
        var result = plan
        if let note { result.warnings.insert(note, at: 0) }
        result.isCompressed = true
        return result
    }

    /// Un tentativo di piano con un ritmo (speed < 1 = meno minuti per pagina);
    /// `partial` = se non ci sta tutto, si pianifica ciò che sta a 8 h al giorno.
    private static func attempt(material: StudyMaterial,
                         startDate: Date,
                         examDate: Date,
                         examMode: ExamMode,
                         studyMode: StudyMode,
                         reviewStyle: ReviewStyle = .endOfSession,
                         restWeekdays: Set<Int> = [],      // 1 = domenica ... 7 = sabato
                         availability: DayAvailability = DayAvailability(),
                         config baseConfig: PlannerConfig = PlannerConfig(),
                         schedule: [Date: Int]? = nil,
                         speed: Double = 1,
                         partial: Bool = false) -> PlanResult {
        var config = baseConfig
        config.minutesPerWeight = max(0.1, baseConfig.minutesPerWeight * speed)

        // 1) Giorni disponibili da `startDate` al giorno prima dell'esame.
        let dates = availableDates(startDate: startDate, examDate: examDate,
                                   restWeekdays: restWeekdays, availability: availability)

        // 2) Il materiale in pezzi con i loro minuti (minuti per pagina = risposta dell'utente).
        let (units, minutes, firstPage, parents, titles) = unitMinutes(material, config: config)
        guard !units.isEmpty else {
            return PlanResult(days: [], warnings: [String(localized: "There is nothing to study yet.")])
        }
        let totalMinutes = minutes.reduce(0, +)

        func load(_ day: Date) -> Int {
            dayLoad(day, mode: studyMode, availability: availability, config: config)
        }

        func unrealistic() -> PlanResult {
            let finalCount = finalReviewCount(totalMinutes: totalMinutes, mode: studyMode, style: reviewStyle)
            let studyCapacity = dates.dropLast(finalCount).reduce(0) {
                $0 + maxLoad($1, availability: availability, config: config)
            }
            let shared = dates.contains { (availability.othersMinutes[$0] ?? 0) > 0 }
            // Giorni necessari a 8 h al giorno (in media 7 h con il weekend più leggero).
            let needed = Int((Double(totalMinutes) / (Double(config.maxDailyMinutes) * 6 / 7)).rounded(.up)) + finalCount

            // Quanto materiale ci sta, quanto si è già inserito.
            let units: Int
            let noun: String
            var singular = config.pageNoun.lowercased()
            switch material {
            case .pages(let n): units = n; noun = config.pagesNoun.lowercased()
            case .pageRange(let a, let b): units = b - a + 1; noun = config.pagesNoun.lowercased()
            case .topics(let list):
                let pages = list.compactMap { t -> Int? in
                    guard let a = t.firstPage, let b = t.lastPage else { return nil }
                    return b - a + 1
                }.reduce(0, +)
                if pages > 0 { units = pages; noun = config.pagesNoun.lowercased() }
                else { units = list.count; noun = String(localized: "topics"); singular = String(localized: "topic") }
            }
            let perUnit = Double(totalMinutes) / Double(max(units, 1))
            let maxUnits = perUnit > 0 ? Int(Double(studyCapacity) / perUnit) : 0
            let neededPerUnit = units > 0 ? Double(studyCapacity) / Double(units) : nil

            // Data d'esame da cui il piano ci starebbe (entro i 29 giorni).
            var fitsOn: Date? = nil
            let sessionDays = Calendar.current.dateComponents([.day], from: sessionStart(startDate, examDate: examDate, config: config),
                                                              to: examDate.startOfDay).day ?? 0
            if sessionDays < config.maxSessionDays {
                var extra = 0
                var capacityTotal = studyCapacity
                var cursor = examDate.startOfDay
                while capacityTotal < totalMinutes && sessionDays + extra < config.maxSessionDays {
                    // Ogni giorno in più prima del ripasso: fino a 8 h (4 h nel weekend).
                    let weekday = Calendar.current.component(.weekday, from: cursor)
                    capacityTotal += Int(Double(config.maxDailyMinutes) * (weekday == 1 || weekday == 7 ? config.weekendFactor : 1))
                    cursor = Calendar.current.date(byAdding: .day, value: 1, to: cursor) ?? cursor
                    extra += 1
                }
                if capacityTotal >= totalMinutes { fitsOn = Calendar.current.date(byAdding: .day, value: extra, to: examDate.startOfDay) }
            }
            return PlanResult(days: [], warnings: [],
                              unrealistic: UnrealisticPlan(neededDays: max(needed, dates.count + 1),
                                                           availableDays: dates.count,
                                                           studyMode: studyMode,
                                                           sharedWithOtherExams: shared,
                                                           maxUnits: maxUnits,
                                                           currentUnits: units,
                                                           unitNoun: noun,
                                                           unitSingular: singular,
                                                           minutesPerUnitNeeded: neededPerUnit.map { $0 < perUnit ? $0 : 0 },
                                                           examDateThatFits: fitsOn))
        }

        // 3) Ripasso: gli ultimi 2–7 giorni prima dell'esame. Studio: da oggi,
        //    nei primi 29 giorni, fino al giorno prima del ripasso.
        let usableDates = dates.filter { load($0) > 0 }
        guard !usableDates.isEmpty else { return unrealistic() }
        let wantedFinals = finalReviewCount(totalMinutes: totalMinutes, mode: studyMode, style: reviewStyle)
        let finalCount = min(wantedFinals, max(0, usableDates.count - 1))
        let finals = Array(usableDates.suffix(finalCount))
        let limit = Calendar.current.date(byAdding: .day, value: config.maxSessionDays, to: startDate.startOfDay) ?? examDate
        let body = Array(usableDates.dropLast(finalCount)).filter { $0 < limit }
        guard !body.isEmpty else { return unrealistic() }
        let weekly = reviewStyle == .weekly ? weeklyReviewDays(in: body) : []

        /// Giorni dal primo disponibile: studio alle ore della Study Mode e,
        /// con "Once a week", un giorno di ripasso a settimana. Si ferma quando
        /// il materiale è finito (`needed`), altrimenti usa tutti i giorni.
        func layout(needed: Int?, loadOf: (Date) -> Int) -> (study: [Date], reviews: [Date], capacity: Int) {
            var study: [Date] = []
            var reviews: [Date] = []
            var capacityTotal = 0
            var studiedSinceReview = false
            for day in body {
                if let needed, capacityTotal >= needed { break }
                if weekly.contains(day) && studiedSinceReview {
                    reviews.append(day)
                    studiedSinceReview = false
                } else {
                    study.append(day)
                    capacityTotal += loadOf(day)
                    studiedSinceReview = true
                }
            }
            return (study, reviews, capacityTotal)
        }

        var studyDates: [Date] = []
        var weeklyReviewDates: [Date] = []
        var weights: [Int] = []
        var usedAI = false
        var compressed = false
        var studyMinutes = minutes          // materiale pianificato (ridotto solo con `partial`)
        var leftover = 0                    // pezzi che non ci stanno (solo con `partial`)

        if let schedule, !schedule.isEmpty {
            // a) Calendario di Apple Intelligence: giorni consecutivi da oggi e i loro
            //    minuti (mai oltre le ore della Study Mode); ripassi con le stesse regole.
            studyDates = body.filter { (schedule[$0] ?? 0) > 0 && !weekly.contains($0) }
            weights = studyDates.map { min(schedule[$0] ?? 0, load($0)) }
            if weights.reduce(0, +) >= totalMinutes, let last = studyDates.last {
                var studied = false
                for day in body where day <= last {
                    if studyDates.contains(day) { studied = true }
                    else if weekly.contains(day) && studied { weeklyReviewDates.append(day); studied = false }
                }
                usedAI = true
            } else {
                studyDates = []
            }
        }

        if !usedAI {
            let atPace = layout(needed: nil, loadOf: load)
            if atPace.capacity >= totalMinutes {
                // b) Algoritmo: tutti i giorni da oggi all'esame. Il materiale si
                //    divide in proporzione al tempo di ogni giorno (weekend la
                //    metà), quindi ogni giorno ha un po' meno delle ore massime
                //    della Study Mode quando il materiale non le riempie.
                studyDates = atPace.study
                weeklyReviewDates = atPace.reviews
                let scale = Double(totalMinutes) / Double(max(atPace.capacity, 1))
                weights = studyDates.map { day in
                    let share = Int((Double(load(day)) * scale).rounded(.up))
                    return load(day) > 0 ? max(share, 1) : 0
                }
            } else {
                // c) Mancano giorni: i minuti che non ci stanno si spalmano su tutti
                //    i giorni di studio (stesse proporzioni, weekend più leggero),
                //    fino a 8 h al giorno con gli altri esami.
                let all = layout(needed: nil, loadOf: load)
                let caps = all.study.map { maxLoad($0, availability: availability, config: config) }
                var capTotal = caps.reduce(0, +)
                if capTotal < totalMinutes {
                    guard partial, capTotal > 0 else { return unrealistic() }
                    // Si pianifica il materiale che sta a 8 h al giorno.
                    var sum = 0
                    var fit = 0
                    while fit < minutes.count && sum + minutes[fit] <= capTotal { sum += minutes[fit]; fit += 1 }
                    leftover = minutes.count - fit
                    studyMinutes = Array(minutes.prefix(fit))
                    capTotal = max(sum, 1)
                    guard fit > 0 else { return unrealistic() }
                }
                let needed = studyMinutes.reduce(0, +)
                let base = all.study.map(load)
                var low = 1.0, high = 20.0
                for _ in 0..<40 {
                    let k = (low + high) / 2
                    let sum = zip(base, caps).reduce(0.0) { $0 + min(Double($1.1), Double($1.0) * k) }
                    if sum >= Double(needed) { high = k } else { low = k }
                }
                studyDates = all.study
                weeklyReviewDates = all.reviews
                weights = zip(base, caps).map { min($0.1, Int((Double($0.0) * high).rounded(.up))) }
                compressed = true
            }
        }

        // 4) Il materiale sui giorni di studio, in proporzione ai minuti di ogni giorno.
        guard let spread = spreadUnits(minutes: studyMinutes, over: studyDates, weights: weights) else {
            return unrealistic()
        }

        // 5) Ripassi: ogni giorno di ripasso ha le stesse ore di un giorno di studio.
        //    Settimanale: il materiale della settimana. Finale: tutto il materiale.
        var reviewGroups: [(date: Date, group: [Int])] = []
        var pending: [Int] = []
        var reviewCursor = weeklyReviewDates.sorted().makeIterator()
        var nextReview = reviewCursor.next()
        for (date, group) in zip(spread.dates, spread.groups) {
            while let review = nextReview, review < date {
                if !pending.isEmpty { reviewGroups.append((review, pending)); pending = [] }
                nextReview = reviewCursor.next()
            }
            pending += group
        }
        while let review = nextReview {
            if !pending.isEmpty { reviewGroups.append((review, pending)); pending = [] }
            nextReview = reviewCursor.next()
        }
        let finalGroups = distribute(weights: studyMinutes.map { max($0, 1) }, into: min(finals.count, studyMinutes.count))
        for (date, group) in zip(finals.suffix(finalGroups.count), finalGroups) {
            reviewGroups.append((date, group))
        }

        // 6) Gruppi → task divise in blocchi.
        var days: [PlannedDay] = []
        let reviewPrefix = String(localized: "Review: ")
        func factor(_ group: [Int], to day: Date) -> Double {
            let wanted = Double(group.reduce(0) { $0 + minutes[$1] })
            return wanted > 0 ? Double(load(day)) / wanted : 1
        }
        switch material {
        case .pages, .pageRange:
            func pageItems(_ group: [Int], factor: Double, prefix: String) -> [PlannedItem] {
                splitPages(first: group.first! + firstPage, last: group.last! + firstPage,
                           minutesPerPage: config.minutesPerWeight * factor, prefix: prefix, config: config)
            }
            for (date, group) in zip(spread.dates, spread.groups) {
                days.append(PlannedDay(date: date, kind: .newMaterial, items: pageItems(group, factor: 1, prefix: "")))
            }
            for review in reviewGroups {
                days.append(PlannedDay(date: review.date, kind: .review,
                                       items: pageItems(review.group, factor: factor(review.group, to: review.date), prefix: reviewPrefix)))
            }
        case .topics:
            let study = labelled(spread.groups.map { topicBlocks($0, factor: 1, units: units, minutes: minutes, parents: parents, config: config) },
                                 titles: titles, prefix: "", config: config)
            for (date, items) in zip(spread.dates, study) {
                days.append(PlannedDay(date: date, kind: .newMaterial, items: items))
            }
            let blocks = reviewGroups.map {
                topicBlocks($0.group, factor: factor($0.group, to: $0.date), units: units, minutes: minutes, parents: parents, config: config)
            }
            let review = labelled(blocks, titles: titles, prefix: reviewPrefix, config: config)
            for (entry, items) in zip(reviewGroups, review) {
                days.append(PlannedDay(date: entry.date, kind: .review, items: items))
            }
        }
        days.sort { $0.date < $1.date }

        // Giorni liberi prima che la sessione cominci.
        let freeBefore = dates.filter { $0 < (days.first?.date ?? startDate) }.count
        var warnings: [String] = []
        if leftover > 0 {
            warnings.append(String(localized: "Even at 8 hours a day there isn't time for everything before the exam: the plan covers the material that fits and the last \(leftover) \(leftover == 1 ? unitName(material, config: config) : unitPlural(material, config: config)) stay out. A later exam date would let you study it all."))
        }
        if compressed {
            let weekdays = zip(studyDates, weights).filter {
                let w = Calendar.current.component(.weekday, from: $0.0); return w != 1 && w != 7
            }.map(\.1)
            let average = weekdays.isEmpty ? 0 : weekdays.reduce(0, +) / weekdays.count
            warnings.append(String(localized: "There aren't enough days at the \(studyMode.titolo) pace: you'll study about \(average.durationText) on weekdays instead of \(studyMode.dailyMinutes.durationText), never more than 8 hours a day with your other exams."))
        }
        return PlanResult(days: days, warnings: warnings, madeWithAppleIntelligence: usedAI,
                          extraDays: freeBefore, isCompressed: compressed)
    }

    /// Spalma i pezzi del materiale sui giorni, in proporzione ai pesi.
    /// Regola del punto medio: un pezzo va nel giorno che contiene la sua metà.
    static func spreadUnits(minutes: [Int], over days: [Date], weights: [Int]) -> (dates: [Date], groups: [[Int]])? {
        let totalMinutes = minutes.reduce(0, +)
        let totalWeight = weights.reduce(0, +)
        guard !days.isEmpty, totalWeight > 0, totalWeight >= totalMinutes else { return nil }
        var bounds: [Double] = []
        var accumulated = 0
        for w in weights {
            accumulated += w
            bounds.append(Double(totalMinutes) * Double(accumulated) / Double(totalWeight))
        }
        var groupsByDay = Array(repeating: [Int](), count: days.count)
        var cumulative = 0.0
        var index = 0
        for i in minutes.indices {
            let midpoint = cumulative + Double(minutes[i]) / 2
            while index < bounds.count - 1 && (midpoint > bounds[index] || weights[index] == 0) {
                index += 1
            }
            groupsByDay[index].append(i)
            cumulative += Double(minutes[i])
        }
        let pairs = zip(days, groupsByDay).filter { !$0.1.isEmpty }
        return (pairs.map(\.0), pairs.map(\.1))
    }

    // MARK: Capitoli e argomenti → blocchi

    /// Un blocco di studio di un capitolo/argomento, prima di avere il titolo.
    struct TopicBlock {
        var parent: Int
        var firstPage: Int?
        var lastPage: Int?
        var minutes: Double
    }

    /// Pezzi di un giorno → blocchi: i pezzi consecutivi dello stesso capitolo
    /// si uniscono, poi ogni parte va in blocchi da massimo 45 min e, se
    /// possibile, la giornata ha almeno 3 task.
    static func topicBlocks(_ group: [Int], factor: Double, units: [PlanUnit], minutes: [Int],
                            parents: [Int], config: PlannerConfig) -> [TopicBlock] {
        var segments: [TopicBlock] = []
        for i in group {
            let m = Double(minutes[i]) * factor
            if let last = segments.last, last.parent == parents[i] {
                segments[segments.count - 1].minutes += m
                if let page = units[i].lastPage { segments[segments.count - 1].lastPage = page }
            } else {
                segments.append(TopicBlock(parent: parents[i], firstPage: units[i].firstPage,
                                           lastPage: units[i].lastPage, minutes: m))
            }
        }
        var parts = segments.map { max(1, Int(($0.minutes / Double(config.maxBlockMinutes)).rounded(.up))) }
        func canSplit(_ i: Int) -> Bool { segments[i].minutes / Double(parts[i] + 1) >= Double(config.minBlockMinutes) }
        while parts.reduce(0, +) < config.minTasksPerDay {
            let candidates = segments.indices.filter(canSplit)
            guard let longest = candidates.max(by: {
                segments[$0].minutes / Double(parts[$0]) < segments[$1].minutes / Double(parts[$1])
            }) else { break }
            parts[longest] += 1
        }
        return segments.indices.flatMap { i -> [TopicBlock] in
            let segment = segments[i]
            let n = parts[i]
            guard n > 1 else { return [segment] }
            var ranges: [(Int?, Int?)] = Array(repeating: (nil, nil), count: n)
            if let a = segment.firstPage, let b = segment.lastPage, b - a + 1 >= n {
                let groups = distribute(weights: Array(repeating: 1, count: b - a + 1), into: n)
                if groups.count == n { ranges = groups.map { (a + $0.first!, a + $0.last!) } }
            }
            return (0..<n).map { k in
                TopicBlock(parent: segment.parent, firstPage: ranges[k].0, lastPage: ranges[k].1,
                           minutes: segment.minutes / Double(n))
            }
        }
    }

    /// Titoli dei blocchi: "Capitolo · 20 pages" se il capitolo sta in un
    /// blocco solo, altrimenti "Capitolo (2/5) · 6 pages" contando le parti
    /// su tutti i giorni.
    static func labelled(_ days: [[TopicBlock]], titles: [String], prefix: String,
                         config: PlannerConfig) -> [[PlannedItem]] {
        var totals: [Int: Int] = [:]
        for block in days.joined() { totals[block.parent, default: 0] += 1 }
        var counters: [Int: Int] = [:]
        return days.map { blocks in
            blocks.map { block in
                counters[block.parent, default: 0] += 1
                let count = totals[block.parent] ?? 1
                var title = prefix + titles[block.parent]
                if count > 1 { title += " (\(counters[block.parent]!)/\(count))" }
                if let a = block.firstPage, let b = block.lastPage, b >= a {
                    let n = b - a + 1
                    title += " · \(n) " + (n == 1 ? config.pageNoun : config.pagesNoun).lowercased()
                }
                return PlannedItem(title: title, pageStart: block.firstPage, pageEnd: block.lastPage,
                                   minutes: max(1, Int(block.minutes.rounded())))
            }
        }
    }

    // MARK: Regola del punto medio
    //
    // Divide i pesi, IN ORDINE, in `days` gruppi di peso simile.
    // Ogni unità va nel giorno che contiene il suo punto medio.
    // Così nessuna unità viene spezzata, l'ordine resta quello del materiale
    // e la somma torna sempre al totale.
    static func distribute(weights: [Int], into days: Int) -> [[Int]] {
        guard days > 0, !weights.isEmpty else { return [] }
        let total = Double(weights.reduce(0, +))
        let target = total / Double(days)
        var cumulative = 0.0
        var groups = Array(repeating: [Int](), count: days)

        for (index, weight) in weights.enumerated() {
            let midpoint = cumulative + Double(weight) / 2
            let day = min(days - 1, Int(midpoint / target))
            groups[day].append(index)
            cumulative += Double(weight)
        }
        return groups.filter { !$0.isEmpty }
    }

    // MARK: Blocchi della giornata

    /// Quanti blocchi per una giornata: almeno `minTasksPerDay`, nessuno oltre
    /// `maxBlockMinutes`, nessuno sotto `minBlockMinutes`.
    private static func blockCount(minutes: Double, maxParts: Int, config: PlannerConfig) -> Int {
        let byLength = Int((minutes / Double(config.maxBlockMinutes)).rounded(.up))
        let byMinimum = Int(minutes / Double(config.minBlockMinutes))
        let wanted = max(config.minTasksPerDay, byLength)
        return max(1, min(wanted, max(byMinimum, byLength), maxParts))
    }

    /// Pagine first...last divise in blocchi uguali ("Pages 1–12", "Pages 13–24", ...).
    private static func splitPages(first: Int, last: Int, minutesPerPage: Double,
                                   prefix: String, config: PlannerConfig) -> [PlannedItem] {
        let count = last - first + 1
        let parts = blockCount(minutes: Double(count) * minutesPerPage, maxParts: count, config: config)
        let groups = distribute(weights: Array(repeating: 1, count: count), into: parts)
        return groups.map { group in
            let a = first + group.first!
            let b = first + group.last!
            let title = a == b ? "\(prefix)\(config.pageNoun) \(a)" : "\(prefix)\(config.pagesNoun) \(a)–\(b)"
            return PlannedItem(title: title, pageStart: a, pageEnd: b,
                               minutes: max(1, Int((Double(group.count) * minutesPerPage).rounded())))
        }
    }

    // MARK: Salvataggio su SwiftData

    static func apply(_ plan: PlanResult, to subject: Subject, in context: ModelContext) {
        // Così "Your Study Plan" sa se mostrare "Created with Apple Intelligence".
        subject.madeWithAppleIntelligence = plan.madeWithAppleIntelligence
        for day in plan.days {
            for (order, item) in day.items.enumerated() {
                let task = StudyTask(title: item.title,
                                     day: day.date,
                                     pageStart: item.pageStart,
                                     pageEnd: item.pageEnd,
                                     plannedMinutes: item.minutes,
                                     sortOrder: order,
                                     isReview: day.kind == .review)
                context.insert(task)
                task.subject = subject
            }
        }
    }
}
