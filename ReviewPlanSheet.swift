//
//  ReviewPlanSheet.swift
//  Step C – "Review Your Plan": riepilogo del piano prima di salvarlo
//  (aggiornato: niente Back, si torna al form trascinando giù lo sheet)
//

import SwiftUI

struct ReviewPlanSheet: View {
    let subjectName: String
    let iconName: String
    let colorHex: Int
    let plan: PlanResult
    let onConfirm: () -> Void

    private var accent: Color { Color.subjectFill(colorHex) }   // icona bianca e testo

    var body: some View {
        VStack(spacing: AppSpacing.medio) {
            Text("Review Your Plan")
                .font(AppFont.titolo)
                .padding(.top, AppSpacing.grande)

            summaryCard

            if plan.extraDays > 0, let start = plan.days.first?.date {
                Label(String(localized: "Your study starts on \(start.formatted(.dateTime.weekday(.wide).day().month(.wide))): until then you're free."),
                      systemImage: "sun.max")
                    .font(AppFont.didascalia)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }



            if !plan.warnings.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(plan.warnings, id: \.self) { warning in
                        Label(warning, systemImage: "exclamationmark.triangle.fill")
                            .font(AppFont.didascalia)
                            .foregroundStyle(AppColor.arancione)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    Text("Daily Schedule").font(AppFont.corpoBold)
                    ForEach(plan.days) { day in
                        dayRow(day)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Button("Confirm", action: onConfirm)
                .buttonStyle(PrimaryButtonStyle())
                .disabled(plan.days.isEmpty)
                .padding(.bottom, AppSpacing.piccolo)
        }
        .padding(.horizontal, AppSpacing.medio)
        .background(AppColor.sfondo.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    // MARK: Parti

    private var summaryCard: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: iconName)
                    .foregroundStyle(Color.white)
                    .frame(width: 32, height: 32)
                    .background(accent, in: Circle())
                Text(subjectName).font(AppFont.corpoBold)
                Spacer()
            }
            Text(perDayText)
                .font(AppFont.titoloGrande)
                .foregroundStyle(accent)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack {
                stat("Study days", "\(plan.newDays.count)")
                stat("Review days", "\(plan.reviewDays.count)")
                stat("Avg / day", durationText)
            }
        }
        .padding(AppSpacing.medio)
        .background(AppColor.superficie, in: RoundedRectangle(cornerRadius: AppSpacing.raggioCard))
    }

    private func stat(_ title: LocalizedStringKey, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(AppFont.corpoBold)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            Text(title)
                .font(AppFont.didascalia)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func dayRow(_ day: PlannedDay) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(day.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                    .font(AppFont.corpoBold)
                Spacer()
                Text(day.kind == .review ? "Review" : "Study")
                    .font(AppFont.didascalia)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(day.kind == .review ? AppColor.arancione : AppColor.celeste, in: Capsule())
                    .foregroundStyle(Color.white)
            }
            ForEach(day.items) { item in
                Text("\(item.title) · \(item.minutes) min")
                    .font(AppFont.didascalia)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(AppSpacing.piccolo + 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColor.superficie, in: RoundedRectangle(cornerRadius: 12))
    }

    private var perDayText: String {
        if let pages = plan.averagePagesPerDay { return String(localized: "\(pages) pages / day") }
        guard !plan.newDays.isEmpty else { return "–" }
        let items = plan.newDays.reduce(0) { $0 + $1.items.count }
        let average = Int((Double(items) / Double(plan.newDays.count)).rounded())
        return String(localized: "\(max(average, 1)) topics / day")
    }

    private var durationText: String {
        let minutes = plan.averageMinutesPerDay
        return minutes >= 60 ? "\(minutes / 60) h \(minutes % 60) min" : "\(minutes) min"
    }
}

// MARK: - Calcoli di riepilogo sul piano

extension PlanResult {
    var newDays: [PlannedDay] { days.filter { $0.kind == .newMaterial } }
    var reviewDays: [PlannedDay] { days.filter { $0.kind == .review } }

    var averageMinutesPerDay: Int {
        guard !days.isEmpty else { return 0 }
        return days.reduce(0) { $0 + $1.totalMinutes } / days.count
    }

    /// Solo se il materiale è a pagine (nil per i sillabus a argomenti).
    var averagePagesPerDay: Int? {
        guard !newDays.isEmpty else { return nil }
        var total = 0
        for day in newDays {
            for item in day.items {
                if let start = item.pageStart, let end = item.pageEnd {
                    total += end - start + 1
                }
            }
        }
        guard total > 0 else { return nil }
        return Int((Double(total) / Double(newDays.count)).rounded())
    }
}

#Preview {
    ReviewPlanSheet(
        subjectName: "Physics II",
        iconName: "atom",
        colorHex: 0x4EC2D7,
        plan: StudyPlanner.makePlan(
            material: .pages(700),
            startDate: .now,
            examDate: Calendar.current.date(byAdding: .day, value: 20, to: Date.now.startOfDay)!,
            examMode: .written,
            studyMode: .focus),
        onConfirm: {}
    )
}


