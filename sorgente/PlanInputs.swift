//
//  PlanInputs.swift
//  Step W – Domande comuni di "Create your study plan!" e "Modify your study plan!"
//
//  • StudyTimeQuestion: "How long does it take you to study one page of this
//    subject?" → minuti per pagina (o slide, o argomento). Il piano si basa
//    su questa risposta, con e senza Apple Intelligence.
//  • AwayDaysRow: giorni in cui non ci sei (calendario a scelta multipla in un
//    piccolo pop-up). Valgono per tutta l'app: niente studio in quei giorni e,
//    nella scheda Month, un pallino grigio.
//  • Un solo esame Hard alla volta (per non sovraccaricare lo studio).
//

import SwiftUI
import SwiftData
import UIKit

// MARK: - Minuti per pagina

struct StudyTimeQuestion: View {
    @Binding var minutes: Double
    var source: StudySource
    var isSlides: Bool
    /// Sillabus con le ore di lezione dei moduli: si chiede il tempo per ora di lezione.
    var perLectureHour: Bool = false

    private var question: LocalizedStringKey {
        switch source {
        case .syllabus where perLectureHour:
            return "How long does it take you to study one hour of lecture of this subject?"
        case .syllabus: return "How long does it take you to study one topic of this subject?"
        case .documentOrSlides where isSlides: return "How long does it take you to study one slide of this subject?"
        default: return "How long does it take you to study one page of this subject?"
        }
    }

    private var range: ClosedRange<Double> { source == .syllabus ? 10...600 : 1...60 }
    private var step: Double { source == .syllabus ? 5 : 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(question)
                .font(AppFont.didascalia)
                .foregroundStyle(.secondary)
            Stepper(value: $minutes, in: range, step: step) {
                Text(Int(minutes.rounded()).durationText)
                    .font(AppFont.corpoBold)
                    .monospacedDigit()
            }
        }
        .onAppear { minutes = min(max(minutes, range.lowerBound), range.upperBound) }
        .onChange(of: source) { _, _ in minutes = StudyTimeQuestion.defaultMinutes(source: source, isSlides: isSlides) }
        // Comparse le ore di lezione: si parte da 1 h di studio per ora di lezione.
        .onChange(of: perLectureHour) { _, perHour in
            if perHour && minutes == StudyTimeQuestion.defaultMinutes(source: .syllabus, isSlides: false) { minutes = 60 }
        }
        .accessibilityElement(children: .combine)
    }

    /// Valore di partenza: 5 min a pagina, 2 a slide, 45 ad argomento.
    static func defaultMinutes(source: StudySource, isSlides: Bool) -> Double {
        switch source {
        case .syllabus: return 45
        case .documentOrSlides where isSlides: return 2
        default: return 5
        }
    }
}

// MARK: - Giorni in cui non ci sei

extension AppSettings {
    static let awayDaysKey = "awayDays"

    /// Giorni in cui l'utente non c'è (inizio del giorno). Vale per tutti gli esami.
    static var awayDays: Set<Date> {
        get {
            let values = UserDefaults.standard.array(forKey: awayDaysKey) as? [Double] ?? []
            return Set(values.map { Date(timeIntervalSince1970: $0).startOfDay })
        }
        set {
            // I giorni passati non servono più.
            let today = Date.now.startOfDay
            let values = newValue.filter { $0 >= today }.map(\.timeIntervalSince1970).sorted()
            UserDefaults.standard.set(values, forKey: awayDaysKey)
        }
    }
}

/// Riga del modulo: "Days you're away" con il numero di giorni scelti; un
/// tocco apre un piccolo calendario dove si selezionano i giorni.
struct AwayDaysRow: View {
    @Binding var days: Set<Date>
    @State private var showPicker = false

    var body: some View {
        Button {
            showPicker = true
        } label: {
            HStack {
                Label("Days you're away", systemImage: "calendar.badge.minus")
                    .foregroundStyle(Color.primary)
                Spacer()
                Text(summary)
                    .foregroundStyle(.secondary)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .sheet(isPresented: $showPicker) {
            AwayDaysPicker(days: $days)
        }
    }

    private var summary: String {
        let upcoming = days.filter { $0 >= Date.now.startOfDay }.count
        return upcoming == 0 ? String(localized: "None") : String(localized: "\(upcoming) days")
    }
}

/// Calendario a scelta multipla dei giorni in cui sei occupato.
/// In alto: "Clear" · titolo · ✓ (conferma); sotto il titolo la spiegazione.
struct AwayDaysPicker: View {
    @Binding var days: Set<Date>
    @Environment(\.dismiss) private var dismiss
    @State private var selection: Set<DateComponents> = []

    private let calendar = Calendar.current

    var body: some View {
        VStack(spacing: AppSpacing.piccolo) {
            ZStack {
                Text("Days you're away")
                    .font(.headline)
                HStack {
                    Button("Clear") { selection = [] }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .tint(Color.secondary)
                        .disabled(selection.isEmpty)
                    Spacer()
                    Button {
                        days = Set(selection.compactMap { calendar.date(from: $0)?.startOfDay })
                        dismiss()
                    } label: {
                        Image(systemName: "checkmark")
                            .font(.system(size: 17, weight: .semibold))
                            .frame(width: 22, height: 22)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.circle)
                    .tint(AppColor.celeste)
                    .accessibilityLabel(Text("Done"))
                }
            }
            .padding(.top, AppSpacing.medio)

            Text("Tap the days when you're busy or away: no study will be planned on those days.")
                .font(AppFont.didascalia)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, AppSpacing.piccolo)

            MultiDatePicker("Days you're away", selection: $selection, in: Date.now.startOfDay...)
                .tint(AppColor.celeste)
                .labelsHidden()

            Spacer(minLength: 0)
        }
        .padding(.horizontal, AppSpacing.medio)
        // Alto quanto serve: titolo, spiegazione e mese intero si leggono
        // senza dover tirare su il foglio.
        .presentationDetents([.height(600)])
        .presentationDragIndicator(.visible)
        .onAppear {
            selection = Set(days.map { calendar.dateComponents([.calendar, .era, .year, .month, .day], from: $0) })
        }
    }
}

// MARK: - Un solo esame Hard

extension Array where Element == Subject {
    /// Un altro esame attivo (non congelato, esame non passato) già in Hard.
    func otherHardExam(excluding subject: Subject? = nil) -> Subject? {
        first { other in
            other.persistentModelID != subject?.persistentModelID
                && other.studyMode == .hard && !other.isFrozen && other.daysLeft >= 0
        }
    }
}

/// Picker della Study Mode: Hard non si può scegliere se c'è già un altro esame Hard.
struct StudyModePicker: View {
    @Binding var selection: StudyMode
    var hardExam: Subject?

    var body: some View {
        // Il ritmo della modalità scelta sta sotto "Study Mode", nella stessa riga.
        Picker(selection: $selection) {
            ForEach(StudyMode.allCases) { mode in
                Text(mode.titolo).tag(mode)
                    .selectionDisabled(mode == .hard && hardExam != nil)
            }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text("Study Mode")
                Text(selection.paceText)
                    .font(AppFont.didascalia)
                    .foregroundStyle(.secondary)
            }
        }
        .pickerStyle(.menu)
        if let hardExam {
            Text("Only one exam can be in Hard mode at a time: \(hardExam.name) is already Hard.")
                .font(AppFont.didascalia)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Quando ripassare

/// "Review": alla fine della sessione (3–7 giorni) o una volta a settimana
/// (mai la domenica, + al massimo 2 giorni prima dell'esame).
struct ReviewStylePicker: View {
    @Binding var selection: ReviewStyle

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Review")
                .font(AppFont.didascalia)
                .foregroundStyle(.secondary)
            Picker("Review", selection: $selection) {
                ForEach(ReviewStyle.allCases) { Text($0.titolo).tag($0) }
            }
            .pickerStyle(.segmented)
            Text(selection.detail)
                .font(AppFont.didascalia)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Sillabus: un unico testo con gli argomenti

/// Il sillabus è un unico testo: si può incollare tutto quello del corso
/// oppure scrivere gli argomenti a mano, uno per riga. Il riquadro si allunga
/// a ogni "a capo". Sotto: quanti argomenti l'app ha trovato (gli elenchi
/// puntati o numerati vengono riconosciuti da soli, vedi MaterialBuilder.topics).
struct SyllabusEditor: View {
    @Binding var text: String

    var body: some View {
        TextField("Paste your course syllabus or write the topics, one per line",
                  text: $text, axis: .vertical)
            .lineLimit(4...)
            .textInputAutocapitalization(.sentences)
        let count = MaterialBuilder.topics(from: text).count
        let modules = MaterialBuilder.modules(from: text).count
        if modules > 0 {
            Text("\(modules) modules · \(count) topics found")
                .font(AppFont.didascalia)
                .foregroundStyle(.secondary)
        } else if count > 0 {
            Text("\(count) topics found")
                .font(AppFont.didascalia)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Tastiera

/// Chiude la tastiera, qualunque campo sia attivo.
@MainActor
func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),
                                    to: nil, from: nil, for: nil)
}

extension View {
    /// La tastiera si chiude: scorrendo il modulo, con "Done" sopra la tastiera
    /// (serve per il tastierino numerico e il syllabus, che non hanno Invio)
    /// e toccando un punto vuoto del modulo.
    func keyboardDoneButton() -> some View {
        self.scrollDismissesKeyboard(.immediately)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { hideKeyboard() }
                        .fontWeight(.semibold)
                }
            }
    }
}
