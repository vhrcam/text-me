import SwiftUI

enum Palette {
    static let screen = Color(red: 0.722, green: 0.855, blue: 0.918)   // blue-backlit LCD #B8DAEA
    static let ink = Color(red: 0.055, green: 0.165, blue: 0.247)      // LCD pixels #0E2A3F
    static let inkSoft = ink.opacity(0.6)
    static let ghost = ink.opacity(0.13)                               // the faint shadow real LCD pixels cast
    static let plastic = Color(red: 0.106, green: 0.122, blue: 0.145)  // phone body #1B1F25
    static let bezel = Color(red: 0.051, green: 0.059, blue: 0.071)    // screen frame #0D0F12
    static let print = Color(red: 0.557, green: 0.600, blue: 0.651)    // logo printed on the body #8E99A6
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
