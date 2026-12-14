//
//  MonthTabView.swift
//  Step E3 – Scheda "Month" del dettaglio materia
//
//  • Calendario del mese (‹ ›  per scorrere): oggi in celeste, il giorno
//    d'esame di ogni materia cerchiato nel suo colore, e sotto ogni giorno
//    un puntino per ogni materia che ha task quel giorno.
//  • "Exam deadline": gli esami di tutte le materie, dal più vicino,
//    con quanti giorni mancano.
//  • Step J: toccando un giorno compaiono le sessioni di studio di quel giorno
//    (tutte le materie) e i tuoi impegni personali del Calendario.
//    I festivi (in base alla regione dell'iPhone, con il nome in inglese) sono in
//    rosso, le domeniche in grigio.
//

import SwiftUI
import SwiftData
import EventKit

struct MonthTabView: View {
    let subject: Subject
    let subjects: [Subject]
    @Binding var monthOffset: Int
    var now: Date = .now

    @State private var selectedDay: Date?
    @State private var dayEvents: [EKEvent] = []
    @State private var holidays: [Date: String] = [:]   // festivi della regione, in inglese
    /// Giorni in cui l'utente non c'è (scelti in Create / Modify): pallino grigio.
    @State private var awayDays: Set<Date> = AppSettings.awayDays
    @State private var hasCalendarAccess = CalendarSync.shared.hasFullAccess

    private var calendar: Calendar { .current }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    private var referenceDate: Date {
        calendar.date(byAdding: .month, value: monthOffset, to: now) ?? now
    }

    private var monthStart: Date {
        calendar.dateInterval(of: .month, for: referenceDate)?.start ?? referenceDate.startOfDay
    }

    /// Le celle del calendario: nil = casella vuota prima del giorno 1.
    private var cells: [Date?] {
        let count = calendar.range(of: .day, in: .month, for: monthStart)?.count ?? 30
        let weekday = calendar.component(.weekday, from: monthStart)
        let blanks = (weekday - calendar.firstWeekday + 7) % 7
        let days: [Date?] = (0..<count).map { calendar.date(byAdding: .day, value: $0, to: monthStart) }
        return Array(repeating: nil, count: blanks) + days
    }

    /// Intestazioni dei giorni, a partire dal primo giorno della settimana locale.
    private var weekdaySymbols: [String] {
        let symbols = calendar.shortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first]).map { $0.uppercased() }
    }

    var body: some View {
        VStack(spacing: AppSpacing.medio) {
            calendarCard
            if let selectedDay {
                dayCard(selectedDay)
            }
            deadlineCard
        }
        .saturation(subject.isFrozen ? 0 : 1)
        .task(id: monthStart) { loadHolidays(); awayDays = AppSettings.awayDays }
        .task(id: selectedDay) { loadEvents() }
    }

    // MARK: Calendario di iPhone

    private func loadHolidays() {
        guard let end = calendar.date(byAdding: .month, value: 1, to: monthStart) else { holidays = [:]; return }
        holidays = HolidayCalendar.holidays(from: monthStart, to: end)
    }

    private func loadEvents() {
        guard let selectedDay, hasCalendarAccess else { dayEvents = []; return }
        dayEvents = CalendarSync.shared.events(on: selectedDay)
    }

    /// Rosso = festivo. La domenica non è un festivo: è solo in grigio.
    private func isHoliday(_ date: Date) -> Bool {
        holidays[date.startOfDay] != nil
    }

    private func isSunday(_ date: Date) -> Bool {
        calendar.component(.weekday, from: date) == 1
    }

    // MARK: Dettaglio del giorno

    private func dayCard(_ day: Date) -> some View {
        let sessions = subjects.flatMap { item in item.tasks(on: day).map { (item, $0) } }

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .font(AppFont.corpoBold)
                Spacer()
                Button {
                    selectedDay = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
            }

            // Festivo (regione dell'iPhone, nome in inglese)
            if let holiday = holidays[day.startOfDay] {
                Label(holiday, systemImage: "flag.fill")
                    .font(AppFont.didascalia.weight(.semibold))
                    .foregroundStyle(Color.red)
            }

            // Giorno in cui non ci sei
            if awayDays.contains(day.startOfDay) {
                Label("You're away: no study planned", systemImage: "calendar.badge.minus")
                    .font(AppFont.didascalia.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            // Sessioni di studio
            Text("Study sessions")
                .font(AppFont.didascalia.weight(.semibold))
                .foregroundStyle(.secondary)
            if sessions.isEmpty {
                Text(isHoliday(day) ? "Holiday" : "No study sessions")
                    .font(AppFont.didascalia)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(sessions, id: \.1.persistentModelID) { pair in
                    let item = pair.0, task = pair.1
                    HStack(spacing: AppSpacing.piccolo) {
                        Circle()
                            .fill(Color.subject(item.colorHex))
                            .frame(width: 8, height: 8)
                        Text(task.title)
                            .font(AppFont.didascalia)
                            .strikethrough(task.isCompleted)
                            .lineLimit(1)
                        Spacer()
                        Text(task.plannedMinutes.durationText)
                            .font(AppFont.didascalia)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            Divider()

            // Impegni personali
            Text("Your events")
                .font(AppFont.didascalia.weight(.semibold))
                .foregroundStyle(.secondary)
            if !hasCalendarAccess {
                Button("Show my calendar events") {
                    Task {
                        hasCalendarAccess = await CalendarSync.shared.requestAccess()
                        loadHolidays()
                        loadEvents()
                    }
                }
                .font(AppFont.didascalia.weight(.semibold))
                .foregroundStyle(AppColor.celeste)
            } else if dayEvents.isEmpty {
                Text("No events")
                    .font(AppFont.didascalia)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(dayEvents, id: \.eventIdentifier) { event in
                    HStack(spacing: AppSpacing.piccolo) {
                        Circle()
                            .fill(Color(cgColor: event.calendar.cgColor))
                            .frame(width: 8, height: 8)
                        Text(event.title ?? "")
                            .font(AppFont.didascalia)
                            .foregroundStyle(Color.primary)
                            .lineLimit(1)
                        Spacer()
                        Text(eventTime(event))
                            .font(AppFont.didascalia)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(AppSpacing.medio)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColor.superficie, in: RoundedRectangle(cornerRadius: AppSpacing.raggioCard))
        .shadow(color: .black.opacity(0.06), radius: 10, y: 4)
    }

    private func eventTime(_ event: EKEvent) -> String {
        if event.isAllDay { return String(localized: "All day") }
        let start = event.startDate.formatted(date: .omitted, time: .shortened)
        let end = event.endDate.formatted(date: .omitted, time: .shortened)
        return "\(start)–\(end)"
    }

    // MARK: Calendario

    private var calendarCard: some View {
        VStack(spacing: 12) {
            HStack {
                HStack(spacing: 4) {
                    Text(monthStart.formatted(.dateTime.month(.wide).year()))
                        .font(AppFont.corpoBold)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppColor.celeste)
                        .accessibilityHidden(true)
                }
                Spacer()
                HStack(spacing: AppSpacing.grande) {
                    Button { monthOffset -= 1 } label: { Image(systemName: "chevron.left") }
                        .accessibilityLabel("Previous month")
                    Button { monthOffset += 1 } label: { Image(systemName: "chevron.right") }
                        .accessibilityLabel("Next month")
                }
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(AppColor.celeste)
                .buttonStyle(.plain)
            }

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(weekdaySymbols.indices, id: \.self) { i in
                    Text(weekdaySymbols[i])
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                ForEach(cells.indices, id: \.self) { i in
                    if let date = cells[i] {
                        dayCell(date)
                    } else {
                        Color.clear.frame(height: 42)
                    }
                }
            }
        }
        .padding(AppSpacing.medio)
        .background(AppColor.superficie, in: RoundedRectangle(cornerRadius: AppSpacing.raggioCard))
        .shadow(color: .black.opacity(0.06), radius: 10, y: 4)
    }

    private func dayCell(_ date: Date) -> some View {
        let isToday = calendar.isDate(date, inSameDayAs: now)
        let exam = subjects.first { calendar.isDate($0.examDate, inSameDayAs: date) }
        let studying = subjects.filter { !$0.tasks(on: date).isEmpty }
        let examColor = exam.map { Color.subject($0.colorHex) }

        let isSelected = selectedDay.map { calendar.isDate($0, inSameDayAs: date) } ?? false
        // Numero del giorno: tono scuro, si legge sul cerchietto chiaro.
        let dayColor: Color = exam.map { Color.subjectFill($0.colorHex) }
            ?? (isToday ? AppColor.celeste
                : isHoliday(date) ? Color.red
                : isSunday(date) ? Color.secondary
                : Color.primary)

        return VStack(spacing: 2) {
            Text("\(calendar.component(.day, from: date))")
                .font(.system(size: 15, weight: (isToday || exam != nil || isSelected) ? .semibold : .regular))
                .foregroundStyle(dayColor)
                .frame(width: 34, height: 34)
                .background {
                    if let examColor {
                        Circle().fill(examColor.opacity(0.22))
                    } else if isToday {
                        Circle().fill(AppColor.celeste.opacity(0.15))
                    }
                }
                .overlay {
                    if isSelected {
                        Circle().stroke(Color.primary.opacity(0.6), lineWidth: 1.5)
                    }
                }

            HStack(spacing: 2) {
                ForEach(studying.prefix(3)) { item in
                    Circle()
                        .fill(Color.subject(item.colorHex))
                        .frame(width: 4, height: 4)
                }
                // Occupato: pallino grigio.
                if awayDays.contains(date.startOfDay) {
                    Circle()
                        .fill(Color.secondary)
                        .frame(width: 5, height: 5)
                }
            }
            .frame(height: 5)
        }
        .frame(height: 42)
        .contentShape(Rectangle())
        .onTapGesture { selectedDay = date }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(Text(date.formatted(.dateTime.weekday(.wide).day().month(.wide))))
        .accessibilityValue(Text(cellAccessibilityValue(date: date, exam: exam, studying: studying)))
    }

    private func cellAccessibilityValue(date: Date, exam: Subject?, studying: [Subject]) -> String {
        var parts: [String] = []
        if let exam { parts.append(String(localized: "\(exam.name) exam")) }
        if !studying.isEmpty { parts.append(studying.map(\.name).joined(separator: ", ")) }
        if awayDays.contains(date.startOfDay) { parts.append(String(localized: "You're away")) }
        return parts.joined(separator: ". ")
    }

    // MARK: Scadenze degli esami

    private var deadlineCard: some View {
        let exams = subjects.sorted { $0.examDate < $1.examDate }

        return VStack(alignment: .leading, spacing: 12) {
            Text("Exam deadline").font(AppFont.corpoBold)

            ForEach(exams) { item in
                HStack(spacing: AppSpacing.piccolo) {
                    Text("\(item.examDate.formatted(.dateTime.month(.wide).day())) · \(item.name)")
                        .font(AppFont.didascalia.weight(.medium))
                        .lineLimit(1)
                    Spacer()
                    Text(countdownText(item))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.subjectFill(item.colorHex), in: Capsule())
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(AppSpacing.medio)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColor.superficie, in: RoundedRectangle(cornerRadius: AppSpacing.raggioCard))
        .shadow(color: .black.opacity(0.06), radius: 10, y: 4)
    }

    private func countdownText(_ item: Subject) -> String {
        let days = item.daysLeft
        switch days {
        case ..<0: return String(localized: "Done")
        case 0:    return String(localized: "Today")
        case 1:    return String(localized: "Tomorrow")
        default:   return String(localized: "in \(days) days")
        }
    }
}

#Preview {
    let container = HomePreviewData.container
    let subjects = (try? container.mainContext.fetch(FetchDescriptor<Subject>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
    ScrollView {
        if let first = subjects.first {
            MonthTabView(subject: first, subjects: subjects, monthOffset: .constant(0))
                .padding()
        }
    }
    .background(AppColor.sfondo)
    .modelContainer(container)
}
