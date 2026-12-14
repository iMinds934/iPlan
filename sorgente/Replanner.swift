//
//  Replanner.swift
//  Step L – Ricalcolo di un piano già esistente con i suoi dati salvati
//
//  Serve quando una regola che vale per TUTTE le materie cambia, per esempio
//  "Don't study on holidays" (domeniche e festivi): le altre materie che hanno sessioni in quei giorni
//  vengono ricalcolate (le task completate restano). Se per una materia il
//  ricalcolo non è realistico, quella materia resta com'era e viene segnalata.
//
//  "Don't study on holidays" è un'impostazione unica dell'app (UserDefaults),
//  mostrata sia in Create sia in Modify.
//

import Foundation
import SwiftData

enum AppSettings {
    static let skipHolidaysKey = "skipHolidays"

    static var skipHolidays: Bool {
        get { UserDefaults.standard.bool(forKey: skipHolidaysKey) }
        set { UserDefaults.standard.set(newValue, forKey: skipHolidaysKey) }
    }
}

extension Subject {
    /// Parametri del planner con i minuti per pagina della materia.
    var plannerConfig: PlannerConfig {
        MaterialBuilder.config(source: source, isSlides: isSlideDeck, minutesPerUnit: minutesPerPage,
                               syllabus: syllabusText)
    }

    /// Minuti di studio ancora da fare, giorno per giorno (per capire se il
    /// bilanciamento ha cambiato qualcosa).
    var openMinutesByDay: [Date: Int] {
        var result: [Date: Int] = [:]
        for task in tasks where !task.isCompleted { result[task.day.startOfDay, default: 0] += task.plannedMinutes }
        return result
    }

    /// Materiale non ancora studiato, con i dati salvati della materia.
    var remainingMaterial: StudyMaterial? {
        switch source {
        case .pageCount, .documentOrSlides where chapters.isEmpty:
            let total = totalPages ?? 0
            let first = firstPageToStudy
            return first <= total ? .pageRange(first: first, last: total) : nil
        case .documentOrSlides:
            let left = chapters.filter { !isTopicDone($0.title) }
            return left.isEmpty ? nil : .topics(MaterialBuilder.units(from: left))
        case .syllabus:
            let left = MaterialBuilder.syllabusUnits(from: syllabusText ?? "").filter { !isTopicDone($0.title) }
            return left.isEmpty ? nil : .topics(left)
        }
    }

    /// Da oggi; da domani se oggi ha già completato qualcosa.
    var replanStartDate: Date {
        let today = Date.now.startOfDay
        let studiedToday = tasks.contains { $0.isCompleted && Calendar.current.isDate($0.day, inSameDayAs: today) }
        return studiedToday ? (Calendar.current.date(byAdding: .day, value: 1, to: today) ?? today) : today
    }

    /// Ha task da fare in uno di questi giorni?
    func hasOpenTasks(on days: Set<Date>) -> Bool {
        tasks.contains { !$0.isCompleted && days.contains($0.day.startOfDay) }
    }
}

enum Replanner {
    /// Ricalcola le altre materie che hanno sessioni in giorni in cui non si
    /// studia: festivi (se "Don't study on holidays" è attivo) e giorni in cui
    /// l'utente non c'è. Restituisce i nomi delle materie che non è stato
    /// possibile spostare.
    @MainActor
    static func moveOffHolidays(allSubjects: [Subject], except excluded: Subject?,
                                in context: ModelContext) async -> [String] {
        var failed: [String] = []

        for subject in allSubjects where subject.persistentModelID != excluded?.persistentModelID
                                       && !subject.isFrozen && subject.daysLeft > 0 {
            let start = subject.replanStartDate
            var blocked = AppSettings.awayDays
            if AppSettings.skipHolidays {
                blocked.formUnion(HolidayCalendar.restDays(from: start, to: subject.examDate))
            }
            guard subject.hasOpenTasks(on: blocked), let material = subject.remainingMaterial else { continue }

            let others = allSubjects.filter { $0.persistentModelID != subject.persistentModelID }
            let plan = await PlanGenerator.makePlan(
                subjectName: subject.name, material: material,
                startDate: start, examDate: subject.examDate, examMode: subject.examMode,
                studyMode: subject.studyMode, reviewStyle: subject.reviewStyle,
                config: subject.plannerConfig,
                useCalendar: subject.syncWithCalendar, skipHolidays: AppSettings.skipHolidays,
                otherSubjects: others)

            guard plan.unrealistic == nil else {
                failed.append(subject.name)
                continue
            }
            for task in Array(subject.tasks) where !task.isCompleted {
                context.delete(task)
            }
            subject.skippedUnlockDay = nil
            try? context.save()
            StudyPlanner.apply(plan, to: subject, in: context)
            try? context.save()
            if subject.syncWithCalendar {
                await CalendarSync.shared.sync(subject)
            }
        }
        return failed
    }
}

// MARK: - Riequilibra tutti gli esami

extension Replanner {
    struct RebalanceResult {
        var updated: [String] = []
        var failed: [String] = []
        /// Esami il cui calendario è cambiato davvero, in ordine di scadenza.
        var changed: [String] = []
        /// Esami attivi, dal più vicino.
        var order: [String] = []
    }

    /// Ricalcola insieme tutti gli esami attivi (non congelati, esame non ancora
    /// passato) per distribuire meglio il carico giorno per giorno.
    /// Per ogni esame si riparte dal suo stato attuale (task completate e dati
    /// dell'ultimo Update) e restano uguali Study Mode, minuti per pagina, tipo
    /// di esame e Calendario: cambia solo la distribuzione dello studio.
    /// Il totale di un giorno, sommando tutti gli esami, resta entro 8 h.
    /// Si parte dall'esame più vicino; ogni esame vede solo quelli già
    /// ricalcolati, così nessuno resta schiacciato da carichi vecchi.
    @MainActor
    static func rebalanceAll(_ allSubjects: [Subject], in context: ModelContext) async -> RebalanceResult {
        var result = RebalanceResult()
        let active = allSubjects
            .filter { !$0.isFrozen && $0.daysLeft > 0 }
            .sorted { $0.examDate < $1.examDate }
        result.order = active.map(\.name)
        var done: [Subject] = []

        for subject in active {
            guard let material = subject.remainingMaterial else {
                done.append(subject)
                continue
            }
            let before = subject.openMinutesByDay
            let plan = await PlanGenerator.makePlan(
                subjectName: subject.name, material: material,
                startDate: subject.replanStartDate, examDate: subject.examDate,
                examMode: subject.examMode, studyMode: subject.studyMode,
                reviewStyle: subject.reviewStyle, config: subject.plannerConfig,
                useCalendar: subject.syncWithCalendar, skipHolidays: AppSettings.skipHolidays,
                otherSubjects: done)

            guard plan.unrealistic == nil else {
                // Resta il piano di prima; conta comunque come carico per i successivi.
                result.failed.append(subject.name)
                done.append(subject)
                continue
            }
            for task in Array(subject.tasks) where !task.isCompleted {
                context.delete(task)
            }
            subject.skippedUnlockDay = nil
            try? context.save()
            StudyPlanner.apply(plan, to: subject, in: context)
            try? context.save()
            if subject.syncWithCalendar {
                await CalendarSync.shared.sync(subject)
            }
            result.updated.append(subject.name)
            if subject.openMinutesByDay != before { result.changed.append(subject.name) }
            done.append(subject)
        }
        return result
    }
}

extension Replanner.RebalanceResult {
    /// Spiegazione per l'utente di cosa ha fatto il bilanciamento (nil se nessun
    /// calendario è cambiato).
    var explanation: String? {
        guard !changed.isEmpty, let first = order.first else { return nil }
        let moved = changed.filter { $0 != first }
        var text = String(localized: "To keep your study under 8 hours a day, your exams have been balanced. \(first) comes first because its exam is the closest.")
        if !moved.isEmpty {
            text += " " + String(localized: "\(moved.formatted(.list(type: .and))) now use the free time left on each day, so some sessions moved or the plan got a few more days.")
        }
        text += " " + String(localized: "Study Modes have not changed and completed tasks are kept.")
        if !failed.isEmpty {
            text += " " + String(localized: "\(failed.formatted(.list(type: .and))) could not be balanced and kept its plan.")
        }
        return text
    }
}
