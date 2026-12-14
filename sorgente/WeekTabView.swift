//
//  WeekTabView.swift
//  Step E2 – Scheda "Week" del dettaglio materia
//
//  • "Week 49 · ‹ 7–13 Dec ›": si scorre settimana per settimana.
//  • "Distribution of hours" (Swift Charts): una barra per giorno, alta
//    quanto le ore previste (scala in ore a sinistra, uguale per tutti i
//    giorni); la parte piena sono le ore delle task già spuntate.
//  • "Summary of subject": ore fatte / ore previste della settimana,
//    per ogni materia (prima quella aperta).
//  Le ore sono quelle stimate dal planner (più avanti da Apple Intelligence).
//

import SwiftUI
import SwiftData
import Charts

// MARK: - Minuti previsti e fatti

extension Subject {
    func plannedMinutes(on day: Date) -> Int {
        tasks(on: day).reduce(0) { $0 + $1.plannedMinutes }
    }

    func completedMinutes(on day: Date) -> Int {
        tasks(on: day).filter(\.isCompleted).reduce(0) { $0 + $1.plannedMinutes }
    }

    /// (fatti, previsti) nell'intervallo, in minuti.
    func minutes(in interval: DateInterval) -> (done: Int, planned: Int) {
        let list = tasks.filter { $0.day >= interval.start && $0.day < interval.end }
        let planned = list.reduce(0) { $0 + $1.plannedMinutes }
        let done = list.filter(\.isCompleted).reduce(0) { $0 + $1.plannedMinutes }
        return (done, planned)
    }
}

// MARK: - Vista

struct WeekTabView: View {
    let subject: Subject
    let subjects: [Subject]
    @Binding var weekOffset: Int
    var now: Date = .now

    private var calendar: Calendar { .current }
    private var accent: Color { Color.subject(subject.colorHex) }        // barre (brillante)
    private var accentFill: Color { Color.subjectFill(subject.colorHex) } // testo e riquadri

    private var referenceDate: Date {
        calendar.date(byAdding: .weekOfYear, value: weekOffset, to: now) ?? now
    }

    private var interval: DateInterval {
        calendar.dateInterval(of: .weekOfYear, for: referenceDate)
            ?? DateInterval(start: referenceDate.startOfDay, duration: 7 * 24 * 3600)
    }

    private var days: [Date] {
        (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: interval.start) }
    }

    /// Prima la materia aperta, poi le altre in ordine di creazione.
    private var orderedSubjects: [Subject] {
        [subject] + subjects.filter { $0.persistentModelID != subject.persistentModelID }
    }

    var body: some View {
        VStack(spacing: AppSpacing.medio) {
            weekHeader
            hoursCard
            summaryCard
        }
        .saturation(subject.isFrozen ? 0 : 1)
    }

    // MARK: Intestazione

    private var weekHeader: some View {
        HStack(spacing: AppSpacing.piccolo) {
            Text("Week \(calendar.component(.weekOfYear, from: interval.start))")
                .font(AppFont.titolo)
            Spacer()
            Button { weekOffset -= 1 } label: {
                Image(systemName: "chevron.left")
            }
            .accessibilityLabel("Previous week")

            Text(rangeText)
                .font(AppFont.didascalia.weight(.semibold))
                .monospacedDigit()

            Button { weekOffset += 1 } label: {
                Image(systemName: "chevron.right")
            }
            .accessibilityLabel("Next week")
        }
        .font(.system(size: 14, weight: .semibold))
        .foregroundStyle(Color.primary)
        .buttonStyle(.plain)
    }

    private var rangeText: String {
        guard let last = days.last else { return "" }
        return (interval.start..<last).formatted(.interval.day().month(.abbreviated))
    }

    // MARK: Distribuzione delle ore (Swift Charts)

    private struct DayHours: Identifiable {
        let id: Date
        let label: String
        let planned: Double     // ore previste
        let done: Double        // ore delle task spuntate
        let isToday: Bool
    }

    private var hours: [DayHours] {
        days.map { day in
            DayHours(id: day,
                     label: day.formatted(.dateTime.weekday(.abbreviated)),
                     planned: Double(subject.plannedMinutes(on: day)) / 60,
                     done: Double(subject.completedMinutes(on: day)) / 60,
                     isToday: calendar.isDate(day, inSameDayAs: now))
        }
    }

    private var hoursCard: some View {
        let data = hours
        let total = days.reduce(0) { $0 + subject.plannedMinutes(on: $1) }
        // Scala in ore intere, almeno 1 h: le barre restano proporzionali tra loro.
        let yMax = max(1, (data.map(\.planned).max() ?? 0).rounded(.up))

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Distribution of hours").font(AppFont.corpoBold)
                Spacer()
                Text("\(total.durationText) in total")
                    .font(AppFont.didascalia)
                    .foregroundStyle(.secondary)
            }

            Chart(data) { day in
                // Ore previste (chiaro) e, sopra, ore fatte (pieno): partono entrambe da 0.
                BarMark(x: .value("Day", day.label),
                        yStart: .value("Hours", 0),
                        yEnd: .value("Hours", day.planned),
                        width: .ratio(0.6))
                    .foregroundStyle(accent.opacity(0.3))
                    .cornerRadius(6)

                BarMark(x: .value("Day", day.label),
                        yStart: .value("Hours", 0),
                        yEnd: .value("Hours", day.done),
                        width: .ratio(0.6))
                    .foregroundStyle(accent)
                    .cornerRadius(6)
            }
            .chartXScale(domain: data.map(\.label))
            .chartYScale(domain: 0...yMax)
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                    AxisValueLabel {
                        if let h = value.as(Double.self) {
                            Text("\(h, format: .number.precision(.fractionLength(0...1)))h")
                        }
                    }
                }
            }
            .chartXAxis {
                AxisMarks { value in
                    AxisValueLabel {
                        if let label = value.as(String.self) {
                            let isToday = data.first { $0.label == label }?.isToday ?? false
                            Text(label)
                                .font(.system(size: 10, weight: isToday ? .bold : .regular))
                                .foregroundStyle(isToday ? accentFill : Color.secondary)
                        }
                    }
                }
            }
            .frame(height: 170)
        }
        .padding(AppSpacing.medio)
        .background(AppColor.superficie, in: RoundedRectangle(cornerRadius: AppSpacing.raggioCard))
        .shadow(color: .black.opacity(0.06), radius: 10, y: 4)
    }

    // MARK: Riepilogo per materia

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Summary of subject").font(AppFont.corpoBold)

            ForEach(orderedSubjects) { item in
                let minutes = item.minutes(in: interval)
                let fraction = minutes.planned > 0 ? Double(minutes.done) / Double(minutes.planned) : 0

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(item.name)
                            .font(AppFont.didascalia.weight(.semibold))
                            .lineLimit(1)
                        Spacer()
                        Text("\(minutes.done.durationText)/\(minutes.planned.durationText)")
                            .font(AppFont.didascalia)
                            .monospacedDigit()
                    }
                    GeometryReader { geo in
                        Capsule()
                            .fill(Color.white.opacity(0.35))
                            .overlay(alignment: .leading) {
                                Capsule()
                                    .fill(Color.white)
                                    .frame(width: geo.size.width * min(max(fraction, 0), 1))
                            }
                    }
                    .frame(height: 4)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(item.name))
                .accessibilityValue(Text("\(minutes.done.durationText) of \(minutes.planned.durationText)"))
            }
        }
        .foregroundStyle(Color.white)
        .padding(AppSpacing.medio)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(accentFill, in: RoundedRectangle(cornerRadius: AppSpacing.raggioCard))
        .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
    }
}

#Preview {
    let container = HomePreviewData.container
    let subjects = (try? container.mainContext.fetch(FetchDescriptor<Subject>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
    ScrollView {
        if let first = subjects.first {
            WeekTabView(subject: first, subjects: subjects, weekOffset: .constant(0))
                .padding()
        }
    }
    .background(AppColor.sfondo)
    .modelContainer(container)
}
