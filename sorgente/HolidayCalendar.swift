//
//  HolidayCalendar.swift
//  Step N – Festivi nazionali in base alla regione dell'iPhone
//
//  I festivi (giorni rossi nella scheda Month e giorni senza studio con
//  "Don't study on holidays") dipendono dalla regione impostata sull'iPhone
//  (Impostazioni › Generali › Lingua e zona), non dai calendari sincronizzati.
//  I nomi seguono la lingua dell'app (inglese di base, tradotti nel catalogo). Calcolati sul dispositivo, anche Pasqua
//  e le feste mobili: non serve il permesso del Calendario.
//
//  Regioni con l'elenco completo: IT, US, GB, FR, DE, ES.
//  Per le altre: Capodanno e Natale.
//

import Foundation

struct Holiday: Hashable {
    let date: Date          // mezzanotte del giorno
    let name: String        // in inglese
}

enum HolidayCalendar {

    /// Regione dell'iPhone (es. "IT").
    static var currentRegion: String {
        Locale.current.region?.identifier ?? "US"
    }

    /// Festivi tra due date (estremi inclusi), per la regione dell'iPhone.
    static func holidays(from start: Date, to end: Date, region: String = currentRegion) -> [Date: String] {
        let calendar = Calendar(identifier: .gregorian)
        let first = calendar.component(.year, from: start)
        let last = calendar.component(.year, from: end)
        var result: [Date: String] = [:]
        for year in first...max(first, last) {
            for holiday in holidays(year: year, region: region)
            where holiday.date >= start.startOfDay && holiday.date <= end {
                result[holiday.date] = holiday.name
            }
        }
        return result
    }

    /// Giorni senza studio con "Don't study on holidays": domeniche e festivi
    /// (il sabato si studia).
    static func restDays(from start: Date, to end: Date) -> Set<Date> {
        var days = Set(holidays(from: start, to: end).keys)
        var day = start.startOfDay
        while day <= end {
            if Calendar.current.component(.weekday, from: day) == 1 { days.insert(day) }
            guard let next = Calendar.current.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return days
    }

    static func name(of day: Date, region: String = currentRegion) -> String? {
        holidays(from: day.startOfDay, to: day.startOfDay, region: region)[day.startOfDay]
    }

    // MARK: Elenchi per regione

    static func holidays(year: Int, region: String) -> [Holiday] {
        let easter = easterSunday(year)
        func fixed(_ month: Int, _ day: Int, _ name: String) -> Holiday? {
            date(year, month, day).map { Holiday(date: $0, name: name) }
        }
        func fromEaster(_ offset: Int, _ name: String) -> Holiday? {
            Calendar.current.date(byAdding: .day, value: offset, to: easter)
                .map { Holiday(date: $0.startOfDay, name: name) }
        }
        func nth(_ n: Int, _ weekday: Int, of month: Int, _ name: String) -> Holiday? {
            nthWeekday(n, weekday, month, year).map { Holiday(date: $0, name: name) }
        }

        let list: [Holiday?]
        switch region {
        case "IT":
            list = [fixed(1, 1, String(localized: "New Year's Day")), fixed(1, 6, String(localized: "Epiphany")),
                    fromEaster(0, String(localized: "Easter Sunday")), fromEaster(1, String(localized: "Easter Monday")),
                    fixed(4, 25, String(localized: "Liberation Day")), fixed(5, 1, String(localized: "Labour Day")),
                    fixed(6, 2, String(localized: "Republic Day")), fixed(8, 15, String(localized: "Assumption Day")),
                    fixed(11, 1, String(localized: "All Saints' Day")), fixed(12, 8, String(localized: "Immaculate Conception")),
                    fixed(12, 25, String(localized: "Christmas Day")), fixed(12, 26, String(localized: "St. Stephen's Day"))]
        case "US":
            list = [fixed(1, 1, String(localized: "New Year's Day")),
                    nth(3, 2, of: 1, String(localized: "Martin Luther King Jr. Day")),
                    nth(3, 2, of: 2, String(localized: "Presidents' Day")),
                    nth(-1, 2, of: 5, String(localized: "Memorial Day")),
                    fixed(6, 19, String(localized: "Juneteenth")), fixed(7, 4, String(localized: "Independence Day")),
                    nth(1, 2, of: 9, String(localized: "Labor Day")), nth(2, 2, of: 10, String(localized: "Columbus Day")),
                    fixed(11, 11, String(localized: "Veterans Day")), nth(4, 5, of: 11, String(localized: "Thanksgiving Day")),
                    fixed(12, 25, String(localized: "Christmas Day"))]
        case "GB":
            list = [fixed(1, 1, String(localized: "New Year's Day")), fromEaster(-2, String(localized: "Good Friday")),
                    fromEaster(1, String(localized: "Easter Monday")), nth(1, 2, of: 5, String(localized: "Early May Bank Holiday")),
                    nth(-1, 2, of: 5, String(localized: "Spring Bank Holiday")), nth(-1, 2, of: 8, String(localized: "Summer Bank Holiday")),
                    fixed(12, 25, String(localized: "Christmas Day")), fixed(12, 26, String(localized: "Boxing Day"))]
        case "FR":
            list = [fixed(1, 1, String(localized: "New Year's Day")), fromEaster(1, String(localized: "Easter Monday")),
                    fixed(5, 1, String(localized: "Labour Day")), fixed(5, 8, String(localized: "Victory in Europe Day")),
                    fromEaster(39, String(localized: "Ascension Day")), fromEaster(50, String(localized: "Whit Monday")),
                    fixed(7, 14, String(localized: "Bastille Day")), fixed(8, 15, String(localized: "Assumption Day")),
                    fixed(11, 1, String(localized: "All Saints' Day")), fixed(11, 11, String(localized: "Armistice Day")),
                    fixed(12, 25, String(localized: "Christmas Day"))]
        case "DE":
            list = [fixed(1, 1, String(localized: "New Year's Day")), fromEaster(-2, String(localized: "Good Friday")),
                    fromEaster(1, String(localized: "Easter Monday")), fixed(5, 1, String(localized: "Labour Day")),
                    fromEaster(39, String(localized: "Ascension Day")), fromEaster(50, String(localized: "Whit Monday")),
                    fixed(10, 3, String(localized: "German Unity Day")), fixed(12, 25, String(localized: "Christmas Day")),
                    fixed(12, 26, String(localized: "Second Day of Christmas"))]
        case "ES":
            list = [fixed(1, 1, String(localized: "New Year's Day")), fixed(1, 6, String(localized: "Epiphany")),
                    fromEaster(-2, String(localized: "Good Friday")), fixed(5, 1, String(localized: "Labour Day")),
                    fixed(8, 15, String(localized: "Assumption Day")), fixed(10, 12, String(localized: "National Day of Spain")),
                    fixed(11, 1, String(localized: "All Saints' Day")), fixed(12, 6, String(localized: "Constitution Day")),
                    fixed(12, 8, String(localized: "Immaculate Conception")), fixed(12, 25, String(localized: "Christmas Day"))]
        default:
            list = [fixed(1, 1, String(localized: "New Year's Day")), fixed(12, 25, String(localized: "Christmas Day"))]
        }
        return list.compactMap { $0 }
    }

    // MARK: Utilità sulle date

    private static func date(_ year: Int, _ month: Int, _ day: Int) -> Date? {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day))?.startOfDay
    }

    /// n-esimo giorno della settimana del mese (n = -1 → l'ultimo).
    /// weekday: 1 = domenica, 2 = lunedì, ... 7 = sabato.
    private static func nthWeekday(_ n: Int, _ weekday: Int, _ month: Int, _ year: Int) -> Date? {
        let calendar = Calendar.current
        guard let first = date(year, month, 1),
              let days = calendar.range(of: .day, in: .month, for: first) else { return nil }
        let matches = days.compactMap { day -> Date? in
            guard let d = date(year, month, day), calendar.component(.weekday, from: d) == weekday else { return nil }
            return d
        }
        if n == -1 { return matches.last }
        return matches.indices.contains(n - 1) ? matches[n - 1] : nil
    }

    /// Pasqua (calendario gregoriano, algoritmo di Meeus/Jones/Butcher).
    static func easterSunday(_ year: Int) -> Date {
        let a = year % 19, b = year / 100, c = year % 100
        let d = b / 4, e = b % 4, f = (b + 8) / 25, g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4, k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let month = (h + l - 7 * m + 114) / 31
        let day = ((h + l - 7 * m + 114) % 31) + 1
        return date(year, month, day) ?? .now
    }
}
