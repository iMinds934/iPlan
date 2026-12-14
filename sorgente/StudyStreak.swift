//
//  StudyStreak.swift
//  Step K – Streak della Home ("🔥 12 Days")
//
//  Conta i giorni solari CONSECUTIVI in cui l'utente apre l'app, fino a oggi.
//  Il primo giorno vale 0; se salta un giorno la serie riparte da 0.
//  I giorni di apertura sono salvati sul dispositivo (UserDefaults), come
//  elenco di date "yyyy-MM-dd" separate da virgole.
//  Con tutte le materie congelate (Freeze) il fuoco diventa un fiocco di neve.
//

import Foundation

enum StudyStreak {
    /// Chiave usata con @AppStorage nella Home.
    static let storageKey = "appOpenDays"

    /// Quanti giorni tenere in memoria (bastano per qualunque serie realistica).
    private static let keepDays = 400

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static func days(in raw: String) -> Set<String> {
        Set(raw.split(separator: ",").map(String.init))
    }

    /// Aggiunge oggi all'elenco dei giorni di apertura (se non c'è già).
    static func registering(_ date: Date, in raw: String) -> String {
        var list = days(in: raw)
        list.insert(formatter.string(from: date))
        let recent = list.sorted().suffix(keepDays)
        return recent.joined(separator: ",")
    }

    /// Giorni consecutivi di apertura fino a oggi, senza contare il primo:
    /// il giorno in cui si apre l'app per la prima volta la streak è 0,
    /// il giorno dopo 1, e così via.
    static func days(from raw: String, today: Date = .now) -> Int {
        let opened = days(in: raw)
        let calendar = Calendar.current
        var day = today.startOfDay
        var count = 0
        while opened.contains(formatter.string(from: day)) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return max(0, count - 1)
    }
}
