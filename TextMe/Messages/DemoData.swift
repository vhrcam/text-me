import Foundation

// Made-up businesses for demo mode (launch with -demo YES). Nothing here is a real sender.
enum DemoData {
    static var path: String {
        FileManager.default.temporaryDirectory.appendingPathComponent("text-me-demo/chat.db").path
    }

    static func makeDatabase(at path: String = DemoData.path, now: Date = Date()) throws -> FixtureDB {
        try FileManager.default.createDirectory(atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
        let db = try FixtureDB(path: path)

        func ago(days: Double = 0, hours: Double = 0) -> Date {
            now.addingTimeInterval(-(days * 86_400 + hours * 3_600))
        }

        func add(_ id: String, _ texts: [(String, Date)], service: String = "SMS") {
            let chat = db.addChat(id, service: service)
            for (body, date) in texts.sorted(by: { $0.1 < $1.1 }) {
                if body.hasPrefix(">") {
                    db.addText(chat: chat, String(body.dropFirst()), fromMe: true, date: date, service: service)
                } else {
                    db.addText(chat: chat, body, date: date, service: service)
                }
            }
        }

        add("30368", (0..<14).map { i in
            let offers = ["40% off any large pizza tonight", "Free garlic knots with any order", "2 medium pies for $15 this weekend",
                          "BOGO slices until 9pm", "Your $5 reward is waiting"]
            return ("Crust & Co: \(offers[i % offers.count]). Order: crust.example/o Reply STOP to opt out", ago(days: Double(i) * 6.5, hours: 2))
        })

        add("74121", (0..<22).map { i in
            let drops = ["New drops are live", "Restock alert on the Runner 2", "Members get early access at 10am",
                         "Last chance: 25% off ends tonight", "Free shipping on everything today only"]
            return ("SNEAKER VAULT - \(drops[i % drops.count]) sv.example/d Txt STOP to end", ago(days: Double(i) * 3.2, hours: 5))
        })

        add("25536", (0..<6).map { i in
            ("Bloom Florals: Roses from $29 for the holidays. Order by Friday! Reply STOP to unsubscribe", ago(days: 12 + Double(i) * 14))
        })

        add("+18885550142", (0..<9).map { i in
            ("Peak Outdoor: Winter gear sale, up to 50% off jackets & boots. Shop: peak.example Msg&data rates may apply. STOP to quit",
             ago(days: 1 + Double(i) * 8, hours: 3))
        })

        add("66932", (0..<11).map { i in
            ("[Moonbean] Free latte Friday for rewards members. Show this text. Reply STOP to opt out", ago(days: 2 + Double(i) * 7, hours: 1))
        })

        add("+13175550199", (0..<5).map { i in
            ("Glow Bar: Book a facial this week & get 20% off. Msg&data rates may apply. Txt STOP to end", ago(days: 4 + Double(i) * 11))
        })

        add("47836", (0..<8).map { i in
            ("Fresh Cart: $10 off your next grocery order of $50+. Use code SAVE10. Reply STOP to opt out", ago(days: 3 + Double(i) * 9, hours: 6))
        })

        add("34880", [
            ("FitHub: Join now for $0 enrollment! Reply STOP to opt out", ago(days: 30)),
            ("FitHub: Bring a friend free this week. Reply STOP to opt out", ago(days: 16)),
            ("FitHub: New year, new you. 3 months for $30. Reply STOP to opt out", ago(days: 4)),
            (">STOP", ago(days: 3)),
            ("FitHub: You have been unsubscribed and will receive no more messages.", ago(days: 3)),
        ])

        add("82269", [
            ("Taco Loco: Taco Tuesday! $1 tacos all day. Reply STOP to opt out", ago(days: 26)),
            ("Taco Loco: Free chips & salsa with any burrito. Reply STOP to opt out", ago(days: 19)),
            (">STOP", ago(days: 12)),
            ("Taco Loco: You're unsubscribed. No more msgs.", ago(days: 12)),
            ("Taco Loco: We miss you! Come back for 30% off. Reply STOP to opt out", ago(days: 2)),
        ])

        add("72000", (0..<7).map { i in
            let updates = ["Your package was delivered to the front door", "Your order #48\(i)1 has shipped", "Out for delivery today, arriving by 8pm"]
            return ("Parcel Pal: \(updates[i % updates.count]). Track: pp.example/t", ago(days: Double(i) * 5, hours: 8))
        })

        add("22395", (0..<5).map { i in
            ("Northway Bank: Your verification code is \(482913 + i * 1117). Don't share it with anyone.", ago(days: Double(i) * 9 + 1))
        })

        add("+18445550123", [
            ("SkyLane Air: Flight SL 482 to Denver is confirmed for Dec 3. Gate info 24h before.", ago(days: 6)),
            ("SkyLane Air: Check-in is open for flight SL 482. Reply STOP to opt out of alerts", ago(days: 1)),
        ])

        add("+13175550123", [
            ("are we still on for dinner?", ago(days: 1, hours: 4)),
            (">yes! 7 work?", ago(days: 1, hours: 4)),
            ("perfect see you there", ago(days: 1, hours: 3)),
            (">can't wait", ago(days: 1, hours: 3)),
            (">bringing the board game too", ago(days: 1, hours: 3)),
        ], service: "iMessage")

        return db
    }
}
