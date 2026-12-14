//
//  CalendarSync.swift
//  Step I – "Sync with iPhone calendar" (EventKit)
//
//  Se l'opzione è attiva per una materia:
//  • l'app crea (una volta) un calendario "Study Plan" nel Calendario di iPhone;
//  • per ogni giorno del piano mette un evento di tutto il giorno,
//    es. "Physics II · Study · 1h 30min", con le task del giorno nelle note;
//  • il giorno dell'esame mette "Physics II · Exam" con un promemoria
//    alle 9:00 del giorno prima.
//  Il calendario si aggiorna da solo quando il piano cambia (creazione,
//  Modify, Rebuild) e gli eventi spariscono se la materia viene eliminata.
//  Ogni evento porta un indirizzo "iplan://subject/<chiave>": così l'app
//  ritrova e sostituisce solo i propri eventi, senza toccare gli altri.
//
//  Step J – Lettura del Calendario per pianificare:
//  • impegni personali (eventi con orario, non "libero") → minuti occupati
//    tra le 7 e le 23, giorno per giorno;
//  • i calendari dei festivi (es. "Festività") sono ignorati: i festivi li
//    calcola l'app in base alla regione (HolidayCalendar.swift);
//  • eventi personali di tutto il giorno (es. vacanza) → giornata bloccata;
//  • eventi di un giorno, per la scheda Month.
//  Sono esclusi il calendario "Study Plan" dell'app e i compleanni.
//

import Foundation
import EventKit
import UIKit

@MainActor
final class CalendarSync {
    static let shared = CalendarSync()

    private let store = EKEventStore()
    private let calendarIDKey = "studyPlanCalendarID"

    private init() {}

    // MARK: Permesso

    /// Chiede l'accesso completo al Calendario (serve per aggiornare e
    /// cancellare gli eventi dell'app). true se concesso.
    func requestAccess() async -> Bool {
        if EKEventStore.authorizationStatus(for: .event) == .fullAccess { return true }
        do {
            return try await store.requestFullAccessToEvents()
        } catch {
            return false
        }
    }

    // MARK: Sincronizzazione

    /// Riscrive gli eventi della materia (o li toglie, se la sync è spenta).
    func sync(_ subject: Subject) async {
        let key = subject.calendarKey
        guard subject.syncWithCalendar else {
            removeEvents(key: key)
            return
        }
        guard await requestAccess(), let calendar = studyCalendar() else { return }

        removeEvents(key: key, commit: false)

        let url = eventURL(key)
        for day in subject.planDays {
            let tasks = subject.tasks(on: day)
            let minutes = tasks.reduce(0) { $0 + $1.plannedMinutes }
            let isReview = tasks.allSatisfy(\.isReview)

            let event = EKEvent(eventStore: store)
            event.calendar = calendar
            event.isAllDay = true
            event.startDate = day
            event.endDate = day
            event.title = isReview
                ? String(localized: "\(subject.name) · Review · \(minutes.durationText)")
                : String(localized: "\(subject.name) · Study · \(minutes.durationText)")
            event.notes = tasks.map { "• \($0.title) (\($0.plannedMinutes.durationText))" }
                               .joined(separator: "\n")
            event.url = url
            try? store.save(event, span: .thisEvent, commit: false)
        }

        // Giorno dell'esame, con promemoria alle 9:00 del giorno prima.
        let exam = EKEvent(eventStore: store)
        exam.calendar = calendar
        exam.isAllDay = true
        exam.startDate = subject.examDate
        exam.endDate = subject.examDate
        exam.title = String(localized: "\(subject.name) · Exam")
        exam.url = url
        exam.addAlarm(EKAlarm(relativeOffset: -15 * 60 * 60))
        try? store.save(exam, span: .thisEvent, commit: false)

        try? store.commit()
    }

    /// Toglie dal Calendario tutti gli eventi della materia.
    func removeEvents(key: String, commit: Bool = true) {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return }

        let url = eventURL(key)
        let now = Date.now
        // EventKit cerca al massimo 4 anni per volta: 1 anno indietro, 2 avanti.
        let start = Calendar.current.date(byAdding: .year, value: -1, to: now) ?? now
        let end = Calendar.current.date(byAdding: .year, value: 2, to: now) ?? now
        // Tutti i calendari: l'indirizzo dell'evento basta a riconoscere i nostri.
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)

        for event in store.events(matching: predicate) where event.url == url {
            try? store.remove(event, span: .thisEvent, commit: false)
        }
        if commit { try? store.commit() }
    }

    // MARK: Lettura per il piano e per la scheda Month

    var hasFullAccess: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }

    private func isHolidayCalendar(_ calendar: EKCalendar) -> Bool {
        let title = calendar.title.lowercased()
        let keywords = ["holiday", "festiv", "feiertag", "férié", "feriado"]
        return keywords.contains { title.contains($0) }
    }

    /// Calendari dell'utente: niente "Study Plan", compleanni e festivi.
    private var personalCalendars: [EKCalendar] {
        let ownID = UserDefaults.standard.string(forKey: calendarIDKey)
        return store.calendars(for: .event).filter {
            $0.calendarIdentifier != ownID && $0.type != .birthday && !isHolidayCalendar($0)
        }
    }

    /// Minuti occupati da impegni personali, per giorno, dentro la fascia 7–23.
    func busyMinutes(from start: Date, to end: Date) -> [Date: Int] {
        guard hasFullAccess, !personalCalendars.isEmpty else { return [:] }
        let calendar = Calendar.current
        let predicate = store.predicateForEvents(withStart: start.startOfDay, end: end, calendars: personalCalendars)
        let events = store.events(matching: predicate).filter { !$0.isAllDay && $0.availability != .free }

        // Intervalli per giorno, ritagliati sulla fascia 7–23 e poi uniti (niente doppi conteggi).
        var intervals: [Date: [(Date, Date)]] = [:]
        for event in events {
            var day = event.startDate.startOfDay
            while day < event.endDate {
                guard let from = calendar.date(bySettingHour: 7, minute: 0, second: 0, of: day),
                      let to = calendar.date(bySettingHour: 23, minute: 0, second: 0, of: day) else { break }
                let a = max(event.startDate, from), b = min(event.endDate, to)
                if b > a { intervals[day, default: []].append((a, b)) }
                guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                day = next
            }
        }

        var result: [Date: Int] = [:]
        for (day, list) in intervals {
            var total: TimeInterval = 0
            var current: (Date, Date)?
            for item in list.sorted(by: { $0.0 < $1.0 }) {
                if let c = current, item.0 <= c.1 {
                    current = (c.0, max(c.1, item.1))
                } else {
                    if let c = current { total += c.1.timeIntervalSince(c.0) }
                    current = item
                }
            }
            if let c = current { total += c.1.timeIntervalSince(c.0) }
            result[day] = Int(total / 60)
        }
        return result
    }

    /// Giorni coperti da eventi personali di tutto il giorno (es. "Vacanza"):
    /// in quei giorni non si studia.
    func allDayBlockedDays(from start: Date, to end: Date) -> Set<Date> {
        guard hasFullAccess, !personalCalendars.isEmpty else { return [] }
        let calendar = Calendar.current
        let predicate = store.predicateForEvents(withStart: start.startOfDay, end: end, calendars: personalCalendars)
        var days = Set<Date>()
        for event in store.events(matching: predicate) where event.isAllDay {
            var day = event.startDate.startOfDay
            while day < event.endDate {
                days.insert(day)
                guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                day = next
            }
        }
        return days
    }

    /// Impegni personali di un giorno (scheda Month). I festivi dei calendari
    /// sincronizzati non si mostrano: quelli dell'app sono per regione e in inglese.
    func events(on day: Date) -> [EKEvent] {
        guard hasFullAccess else { return [] }
        let start = day.startOfDay
        guard let end = Calendar.current.date(byAdding: .day, value: 1, to: start) else { return [] }
        let calendars = personalCalendars
        guard !calendars.isEmpty else { return [] }
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: calendars)
        return store.events(matching: predicate)
            .sorted { ($0.isAllDay ? 0 : 1, $0.startDate) < ($1.isAllDay ? 0 : 1, $1.startDate) }
    }


    // MARK: Calendario "Study Plan"

    private func eventURL(_ key: String) -> URL? {
        URL(string: "iplan://subject/\(key)")
    }

    private func existingCalendar() -> EKCalendar? {
        guard let id = UserDefaults.standard.string(forKey: calendarIDKey) else { return nil }
        return store.calendar(withIdentifier: id)
    }

    /// Il calendario "Study Plan" (creato la prima volta, color celeste).
    /// Se non si può creare, usa il calendario predefinito.
    private func studyCalendar() -> EKCalendar? {
        if let calendar = existingCalendar() { return calendar }

        let calendar = EKCalendar(for: .event, eventStore: store)
        calendar.title = String(localized: "Study Plan")
        calendar.cgColor = UIColor(red: 0x4E / 255, green: 0xC2 / 255, blue: 0xD7 / 255, alpha: 1).cgColor
        calendar.source = store.defaultCalendarForNewEvents?.source
            ?? store.sources.first { $0.sourceType == .local }
        guard calendar.source != nil else { return store.defaultCalendarForNewEvents }

        do {
            try store.saveCalendar(calendar, commit: true)
            UserDefaults.standard.set(calendar.calendarIdentifier, forKey: calendarIDKey)
            return calendar
        } catch {
            return store.defaultCalendarForNewEvents
        }
    }
}
