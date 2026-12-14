//
//  StudyIntelligence.swift
//  Apple Intelligence (Foundation Models) + generatore del piano
//
//  Con Apple Intelligence (iOS 26+, iPhone compatibili, attiva nelle Impostazioni)
//  è il modello sul dispositivo a COSTRUIRE IL CALENDARIO: sceglie i giorni e i
//  minuti di studio, partendo dai minuti per pagina indicati dall'utente, dalle
//  ore della Study Mode (Chill 1h30, Focus 3h, Hard 5h; metà nel weekend, che
//  non si superano mai) e dal tempo libero di ogni giorno (8 h con gli altri esami).
//  La risposta viene controllata: se non rispetta le regole o si allontana troppo
//  dal piano dell'algoritmo, si usa l'algoritmo (stesse regole, stesso risultato
//  di massima). Tutto resta sul dispositivo: niente viene inviato in rete.
//

import Foundation
import SwiftData
#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - Apple Intelligence

enum StudyIntelligence {

    /// true se il modello di Apple Intelligence si può usare su questo iPhone.
    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability { return true }
        }
        #endif
        return false
    }

    /// Oltre questo numero di giorni si mandano al modello solo i primi
    /// (il modello sul dispositivo ha un contesto piccolo).
    /// Giorni mandati al modello (il piano va da oggi all'esame).
    private static let maxDays = 120

    /// Esito della richiesta al modello: il calendario (se valido) e una nota
    /// di diagnosi, mostrata nel riepilogo del piano solo nelle build di prova.
    struct Outcome {
        var schedule: [Date: Int]?
        var note: String
    }

    /// Perché Apple Intelligence non si può usare (per la diagnosi).
    static var unavailableReason: String {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available: return "disponibile"
            case .unavailable(let reason): return "non disponibile (\(reason))"
            @unknown default: return "non disponibile"
            }
        }
        return "non disponibile (serve iOS 26)"
        #else
        return "non disponibile (SDK senza Foundation Models)"
        #endif
    }

    /// Minuti di studio per giorno decisi dal modello, già controllati.
    /// schedule nil = niente Apple Intelligence o risposta non valida → algoritmo.
    /// - Parameter expectedDays: giorni di studio del piano dell'algoritmo:
    ///   il calendario del modello non deve allontanarsene troppo.
    static func schedule(subjectName: String,
                         slots: [StudySlot],
                         totalMinutes: Int,
                         expectedDays: Int,
                         examMode: ExamMode,
                         studyMode: StudyMode,
                         config: PlannerConfig) async -> Outcome {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            guard isAvailable else { return Outcome(note: "Apple Intelligence \(unavailableReason): piano dell'algoritmo.") }
            guard !slots.isEmpty, totalMinutes > 0 else { return Outcome(note: "Nessun giorno libero: piano dell'algoritmo.") }
            // Al modello vanno tutti i giorni da oggi al ripasso finale.
            let usable = Array(slots.prefix(maxDays))
            let list = usable.enumerated().map { index, slot in
                let weekday = Calendar.current.component(.weekday, from: slot.date)
                let weekend = weekday == 1 || weekday == 7 ? ", weekend" : ""
                return "\(index): \(slot.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))\(weekend), max \(slot.capacity) min"
            }.joined(separator: "\n")
            let prompt = """
                Subject: \(subjectName)
                Exam: \(examMode.titolo)
                Study Mode: \(studyMode.titolo): \(studyMode.dailyMinutes) minutes on weekdays, about half on Saturday and Sunday
                Total minutes of new material: \(totalMinutes)
                Days available from today (index: day, max minutes):
                \(list)
                Build the calendar: minutes of study for each day you use.
                """
            do {
                let session = LanguageModelSession(instructions: instructions)
                let answer = try await session.respond(to: prompt, generating: StudySchedule.self).content
                var minutes: [Int: Int] = [:]
                for day in answer.days where usable.indices.contains(day.index) {
                    minutes[day.index, default: 0] += max(0, day.minutes)
                }
                let proposedDays = minutes.values.filter { $0 > 0 }.count
                let proposedTotal = minutes.values.reduce(0, +)
                let answerText = "Il modello ha proposto \(proposedDays) giorni e \(proposedTotal) min in tutto (materiale: \(totalMinutes) min; algoritmo: \(expectedDays) giorni)."
                if let result = validated(minutes, slots: usable, totalMinutes: totalMinutes,
                                          expectedDays: expectedDays, config: config) {
                    let peak = result.values.max() ?? 0
                    return Outcome(schedule: result,
                                   note: answerText + " Accettato: \(result.count) giorni, giorno più carico \(peak) min.")
                }
                return Outcome(note: answerText + " Scartato (troppi o troppo pochi giorni, oppure il tempo libero non basta): piano dell'algoritmo.")
            } catch {
                return Outcome(note: "Errore del modello (\(error.localizedDescription)): piano dell'algoritmo.")
            }
        }
        #endif
        return Outcome(note: "Apple Intelligence \(unavailableReason): piano dell'algoritmo.")
    }

    /// Controlla il calendario del modello e lo sistema dove si può:
    /// niente giorno oltre il suo tempo libero (quindi mai oltre 8 h), somma
    /// uguale ai minuti del materiale, numero di giorni vicino a quello
    /// dell'algoritmo. nil se non è sistemabile.
    static func validated(_ proposal: [Int: Int], slots: [StudySlot], totalMinutes: Int,
                          expectedDays: Int, config: PlannerConfig) -> [Date: Int]? {
        var minutes = Array(repeating: 0.0, count: slots.count)
        for (index, value) in proposal where slots.indices.contains(index) && value >= config.minBlockMinutes {
            minutes[index] = Double(min(value, slots[index].capacity))
        }
        let chosen = minutes.indices.filter { minutes[$0] > 0 }
        // Giorni usati: vicini a quelli dell'algoritmo (± 25 %, almeno ± 2),
        // CONSECUTIVI (niente buchi: altrimenti il giorno dopo si sbloccherebbe
        // tra decine di ore) e a partire da oggi (il primo giorno della lista).
        // Così sillabus, PDF e numero di pagine seguono la stessa logica.
        let tolerance = max(2, Int((Double(expectedDays) * 0.25).rounded()))
        guard let first = chosen.first, let last = chosen.last,
              abs(chosen.count - expectedDays) <= tolerance,
              first == 0,
              chosen.count == last - first + 1 else { return nil }

        // La somma deve tornare ai minuti del materiale: proporzioni del
        // modello, poi il resto sui giorni scelti che hanno ancora spazio.
        let sum = minutes.reduce(0, +)
        for i in chosen { minutes[i] = min(minutes[i] * Double(totalMinutes) / sum, Double(slots[i].capacity)) }
        for _ in 0..<6 {
            let missing = Double(totalMinutes) - minutes.reduce(0, +)
            guard missing > 0.5 else { break }
            let room = chosen.filter { minutes[$0] < Double(slots[$0].capacity) }
            let space = room.reduce(0.0) { $0 + Double(slots[$1].capacity) - minutes[$1] }
            guard space > 0 else { return nil }
            for i in room {
                let free = Double(slots[i].capacity) - minutes[i]
                minutes[i] += min(free, missing * free / space)
            }
        }
        guard Double(totalMinutes) - minutes.reduce(0, +) <= 1 else { return nil }

        var result: [Date: Int] = [:]
        for i in chosen { result[slots[i].date] = Int(minutes[i].rounded(.up)) }
        return result
    }

    #if canImport(FoundationModels)
    private static let instructions = """
        You are a study-planning assistant for university students. \
        You build the calendar of a study plan: for each day you choose how many minutes \
        the student studies new material. Fixed rules: \
        the minutes of all the days must add up to the total minutes; \
        never use more minutes than a day's max minutes (the Study Mode hours are a maximum); \
        the study starts on the FIRST day of the list (today) and goes on until the LAST day of the list, \
        using every day, with no gaps: spread the material evenly over the whole period; \
        on Saturday and Sunday the student studies less, about half, because at the weekend \
        they may have other commitments; \
        for oral exams keep a steady pace.
        """
    #endif
}

#if canImport(FoundationModels)
@available(iOS 26.0, *)
@Generable
nonisolated struct ScheduleDay {
    @Guide(description: "The index of the day in the list")
    var index: Int
    @Guide(description: "Minutes of study of new material on this day", .range(0...480))
    var minutes: Int
}

@available(iOS 26.0, *)
@Generable
nonisolated struct StudySchedule {
    @Guide(description: "The days used for study, in order")
    var days: [ScheduleDay]
}
#endif

// MARK: - Generatore del piano (Create, Modify, Rebuild, bilanciamento)

enum PlanGenerator {
    /// 1) disponibilità: altri esami, giorni in cui non ci sei, festivi, impegni
    /// 2) calendario: Apple Intelligence (se c'è) oppure l'algoritmo
    /// 3) planner: divide il materiale sui giorni e crea le task
    @MainActor
    static func makePlan(subjectName: String,
                         material: StudyMaterial,
                         startDate: Date,
                         examDate: Date,
                         examMode: ExamMode,
                         studyMode: StudyMode,
                         reviewStyle: ReviewStyle,
                         config: PlannerConfig,
                         useCalendar: Bool,
                         skipHolidays: Bool,
                         otherSubjects: [Subject]) async -> PlanResult {
        // 1) Disponibilità.
        let availability = await DayAvailability.build(from: startDate, to: examDate,
                                                       useCalendar: useCalendar,
                                                       skipHolidays: skipHolidays,
                                                       otherSubjects: otherSubjects)

        // 2) Piano dell'algoritmo (serve anche da riferimento per Apple Intelligence).
        let algorithm = StudyPlanner.makePlan(material: material, startDate: startDate, examDate: examDate,
                                              examMode: examMode, studyMode: studyMode, reviewStyle: reviewStyle,
                                              availability: availability, config: config)
        var fallback = algorithm
        guard algorithm.unrealistic == nil else {
            fallback.intelligenceNote = "Piano non realistico: lo decide l'algoritmo."
            return fallback
        }
        // Giornate già allungate fino a 8 h: niente margine per il modello.
        guard !algorithm.isCompressed else { return fallback }
        guard StudyIntelligence.isAvailable else {
            fallback.intelligenceNote = "Apple Intelligence \(StudyIntelligence.unavailableReason): piano dell'algoritmo."
            return fallback
        }

        // 3) Calendario di Apple Intelligence sulla stessa finestra di studio.
        let slots = StudyPlanner.studySlots(material: material, startDate: startDate, examDate: examDate,
                                            studyMode: studyMode, reviewStyle: reviewStyle,
                                            availability: availability, config: config)
        let total = StudyPlanner.unitMinutes(material, config: config).minutes.reduce(0, +)
        let outcome = await StudyIntelligence.schedule(subjectName: subjectName, slots: slots,
                                                       totalMinutes: total,
                                                       expectedDays: algorithm.studyDays,
                                                       examMode: examMode, studyMode: studyMode,
                                                       config: config)
        fallback.intelligenceNote = outcome.note
        guard let schedule = outcome.schedule else { return fallback }
        var plan = StudyPlanner.makePlan(material: material, startDate: startDate, examDate: examDate,
                                         examMode: examMode, studyMode: studyMode, reviewStyle: reviewStyle,
                                         availability: availability, config: config, schedule: schedule)
        guard plan.unrealistic == nil, !plan.days.isEmpty, plan.madeWithAppleIntelligence else {
            fallback.intelligenceNote = outcome.note + " Il planner non è riuscito a usarlo: piano dell'algoritmo."
            return fallback
        }
        plan.intelligenceNote = outcome.note
        return plan
    }
}

extension DayAvailability {
    /// Raccoglie il tempo già occupato: studio delle altre materie (non congelate),
    /// i loro giorni d'esame, i giorni in cui l'utente non c'è, domeniche e festivi (se l'utente non vuole studiarci)
    /// e, solo con la sync del Calendario attiva, i suoi impegni: eventi con orario
    /// e giorni bloccati da eventi di tutto il giorno (es. vacanza).
    @MainActor
    static func build(from start: Date, to end: Date,
                      useCalendar: Bool, skipHolidays: Bool,
                      otherSubjects: [Subject]) async -> DayAvailability {
        var result = DayAvailability()
        for subject in otherSubjects where !subject.isFrozen && subject.daysLeft >= 0 {
            for task in subject.tasks where !task.isCompleted {
                result.othersMinutes[task.day, default: 0] += task.plannedMinutes
            }
            result.excluded.insert(subject.examDate.startOfDay)
        }
        // Giorni in cui l'utente non c'è (scelti in Create / Modify).
        result.excluded.formUnion(AppSettings.awayDays)
        // Domeniche e festivi della regione dell'iPhone (niente permesso necessario).
        if skipHolidays {
            result.excluded.formUnion(HolidayCalendar.restDays(from: start, to: end))
        }
        // Impegni personali SOLO con "Sync with iPhone calendar" attivo.
        // Senza sync il mese è considerato libero: si studia ogni giorno
        // (tranne domeniche e festivi, se "Don't study on holidays" è attivo).
        if useCalendar, await CalendarSync.shared.requestAccess() {
            result.busyMinutes = CalendarSync.shared.busyMinutes(from: start, to: end)
            result.excluded.formUnion(CalendarSync.shared.allDayBlockedDays(from: start, to: end))
        }
        return result
    }
}
