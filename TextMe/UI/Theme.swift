import SwiftUI

enum Palette {
    static let screen = Color(red: 0.776, green: 0.835, blue: 0.639)   // backlit LCD #C6D5A3
    static let ink = Color(red: 0.125, green: 0.173, blue: 0.110)      // LCD pixels #202C1C
    static let inkSoft = ink.opacity(0.6)
    static let ghost = ink.opacity(0.13)                               // the faint shadow real LCD pixels cast
    static let plastic = Color(red: 0.157, green: 0.165, blue: 0.180)  // phone body #282A2E
    static let bezel = Color(red: 0.082, green: 0.086, blue: 0.094)    // screen frame #151618
    static let print = Color(red: 0.56, green: 0.58, blue: 0.62)       // logo printed on the body
}

enum Dates {
    static func short(_ date: Date, now: Date = Date()) -> String {
        let calendar = Calendar.current
        if calendar.isDate(date, inSameDayAs: now) { return date.formatted(date: .omitted, time: .shortened) }
        if calendar.isDate(date, equalTo: now, toGranularity: .year) { return date.formatted(.dateTime.month(.abbreviated).day()) }
        return date.formatted(.dateTime.month(.abbreviated).year())
    }

    static func full(_ date: Date, now: Date = Date()) -> String {
        if Calendar.current.isDate(date, equalTo: now, toGranularity: .year) {
            return date.formatted(.dateTime.month(.abbreviated).day().hour().minute())
        }
        return date.formatted(.dateTime.month(.abbreviated).day().year().hour().minute())
    }

    static func month(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).year())
    }

    static func rate(perWeek: Double) -> String {
        let week = Int(perWeek.rounded())
        if week >= 2 { return "about \(week) a week" }
        if week == 1 { return "about once a week" }
        let month = Int((perWeek * 52 / 12).rounded())
        if month >= 2 { return "about \(month) a month" }
        if month == 1 { return "about once a month" }
        return "less than once a month"
    }
}
