import Foundation

// Turns raw texts into the list of businesses texting you, and works out
// whether each one is ads or alerts and where its STOP stands.
enum SenderFinder {
    static func senders(from texts: [RawText], now: Date = Date()) -> [Sender] {
        Dictionary(grouping: texts, by: \.chat)
            .compactMap { sender(id: $0.key, texts: $0.value, now: now) }
            .sorted { $0.last > $1.last }
    }

    static func sender(id: String, texts: [RawText], now: Date = Date()) -> Sender? {
        let sorted = texts.sorted { ($0.date, $0.id) < ($1.date, $1.id) }
        let incoming = sorted.filter { !$0.fromMe }
        guard let latest = incoming.last, let first = incoming.first else { return nil }

        let kind = kind(of: id)
        let overSMS = incoming.contains { $0.service != "iMessage" }
        let optOut = incoming.contains { has(optOutPattern, in: $0.body) }
        guard kind == .shortCode || (overSMS && (optOut || kind == .tollFree)) else { return nil }

        // Real conversations (more than a few replies that aren't one-word keywords) belong to people.
        let replies = sorted.filter { $0.fromMe && !isKeyword($0.body) }.count
        guard kind == .shortCode || replies < 3 else { return nil }

        let bodies = incoming.map(\.body)
        let recentCutoff = now.addingTimeInterval(-90 * 86_400)
        let recent = incoming.filter { $0.date >= recentCutoff }.count
        let span = min(now.timeIntervalSince(first.date), 90 * 86_400)
        let weeks = max(span / (7 * 86_400), 1)

        return Sender(
            id: id,
            chatGUID: sorted.last { $0.service != "iMessage" }?.chatGUID ?? latest.chatGUID,
            kind: kind,
            name: brand(in: bodies),
            group: group(of: bodies),
            texts: sorted.map { SenderText(id: $0.id, date: $0.date, body: $0.body, fromMe: $0.fromMe, failed: $0.failed) },
            received: incoming.count,
            first: first.date,
            last: latest.date,
            perWeek: Double(recent) / weeks,
            status: status(of: sorted)
        )
    }

    // MARK: STOP status

    static func status(of sorted: [RawText]) -> StopStatus {
        guard let stopIndex = sorted.lastIndex(where: { $0.fromMe && isStopWord($0.body) }) else { return .notStopped }
        let stop = sorted[stopIndex]
        let after = sorted[(stopIndex + 1)...]
        if after.contains(where: { $0.fromMe && isRestartWord($0.body) }) { return .notStopped }
        if stop.failed { return .notSent(stop.date) }

        let answers = after.filter { !$0.fromMe }
        // Texts already on the way can land right after a STOP, so give them a day.
        let grace = stop.date.addingTimeInterval(86_400)
        if let ignored = answers.last(where: { $0.date > grace && !has(confirmPattern, in: $0.body) }) {
            return .stillTexting(ignored.date)
        }
        if let reply = answers.first(where: { has(confirmPattern, in: $0.body) || $0.date < stop.date.addingTimeInterval(600) }) {
            return .unsubscribed(reply.date, reply: reply.body)
        }
        return .sent(stop.date)
    }

    static func isStopWord(_ text: String) -> Bool {
        ["STOP", "STOPALL", "STOP ALL", "UNSUBSCRIBE", "UNSUB", "CANCEL", "END", "QUIT", "OPTOUT", "OPT OUT", "REVOKE"]
            .contains(keyword(text))
    }

    static func isRestartWord(_ text: String) -> Bool {
        ["START", "UNSTOP", "YES", "Y", "SUBSCRIBE", "RESUME", "JOIN"].contains(keyword(text))
    }

    private static func isKeyword(_ text: String) -> Bool {
        let word = keyword(text)
        return word.count <= 12 && !word.isEmpty && word.allSatisfy { $0.isLetter || $0.isNumber || $0 == " " } && word.split(separator: " ").count <= 2
    }

    private static func keyword(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)).uppercased()
    }

    // MARK: Ads or alerts

    static func group(of bodies: [String]) -> SenderGroup {
        var ads = 0
        var alerts = 0
        for body in bodies {
            // Anything that ever sent a login code stays out of "stop all".
            if has(codePattern, in: body) { return .alerts }
            let adScore = count(adPattern, in: body)
            let alertScore = count(alertPattern, in: body)
            if adScore > alertScore { ads += 1 } else if alertScore > 0 { alerts += 1 }
        }
        return alerts > ads ? .alerts : .ads
    }

    // MARK: Brand name

    // Most marketing texts start with the brand: "Brand: ...", "BRAND - ...", "[Brand] ...".
    static func brand(in bodies: [String]) -> String? {
        var counts: [String: Int] = [:]
        for body in bodies {
            if let name = brandPrefix(body) { counts[name, default: 0] += 1 }
        }
        guard let best = counts.max(by: { ($0.value, $1.key) < ($1.value, $0.key) }) else { return nil }
        return best.value >= 2 || best.value * 4 >= bodies.count ? best.key : nil
    }

    private static func brandPrefix(_ body: String) -> String? {
        let candidate = firstMatch(bracketBrandPattern, in: body) ?? firstMatch(brandPattern, in: body)
        guard var name = candidate?.trimmingCharacters(in: .whitespaces) else { return nil }
        name = name.trimmingCharacters(in: CharacterSet(charactersIn: ".:-"))
        let lower = name.lowercased()
        guard name.count >= 2,
              name.split(separator: " ").count <= 4,
              name.contains(where: \.isLetter),
              !lower.contains("http"), !lower.contains("www"),
              !notBrands.contains(lower),
              !["hi ", "hey ", "hello ", "dear ", "your "].contains(where: lower.hasPrefix) else { return nil }
        return name
    }

    private static let notBrands: Set<String> = [
        "hi", "hey", "hello", "dear", "reminder", "alert", "notice", "update", "reply", "msg", "txt", "text", "free",
        "new", "sale", "today", "now", "important", "congrats", "congratulations", "last chance", "hurry", "final hours",
        "psst", "ps", "good news", "heads up", "attention", "re", "fw", "fwd", "info", "note", "order", "order update",
        "delivery", "delivery update", "code", "verification code", "security code", "ends tonight", "flash sale",
        "black friday", "cyber monday", "just dropped", "breaking", "stop", "help", "reminder from",
    ]

    // MARK: Numbers

    static func kind(of id: String) -> SenderKind {
        let digits = id.filter(\.isNumber)
        if digits.count == id.replacingOccurrences(of: "+", with: "").count, (3...6).contains(digits.count) {
            return .shortCode
        }
        let national = digits.count == 11 && digits.hasPrefix("1") ? String(digits.dropFirst()) : digits
        if national.count == 10, ["800", "833", "844", "855", "866", "877", "888"].contains(String(national.prefix(3))) {
            return .tollFree
        }
        return .number
    }

    static func format(_ id: String) -> String {
        let digits = id.filter(\.isNumber)
        let national = digits.count == 11 && digits.hasPrefix("1") ? String(digits.dropFirst()) : digits
        guard national.count == 10, digits.count == id.replacingOccurrences(of: "+", with: "").count else { return id }
        let chars = Array(national)
        return "(\(String(chars[0..<3]))) \(String(chars[3..<6]))-\(String(chars[6..<10]))"
    }

    // MARK: Patterns

    private static func regex(_ pattern: String) -> NSRegularExpression {
        try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }

    private static let optOutPattern = regex(
        #"\b(reply|text|txt|send|msg)\s+["'“]?(stop|end|quit|cancel|unsubscribe|unsub|optout|stop2end|stopall)\b"#
        + #"|\bstop\s*(to|2|=)\s*(opt[\s-]?out|end|cancel|quit|unsubscribe|unsub|stop)\b"#
        + #"|\bopt[\s-]?out\b|\bunsubscribe\b|\bmsg\s*(&|and)\s*data\b|\bmessage\s*(&|and)\s*data\b"#
    )

    private static let confirmPattern = regex(
        #"\b(unsubscribed|opted[\s-]?out|been removed|removed from|no longer (receive|get)|will not (receive|get)|won['’]t (receive|get)|will receive no|have been stopped)\b"#
        + #"|\bno (more|further) (messages|msgs|texts|alerts|marketing)"#
    )

    private static let codePattern = regex(
        #"\b(verification|verify|one[- ]time|passcode|security code|login code|sign[- ]in code|authentication|2fa|otp|confirmation code|access code)\b"#
        + #"|\b(is your|your)\b[^.\n]{0,30}\bcode\b|\bcode\s*(is|:)\s*\d{4,8}\b|\b\d{4,8}\b\s+is your\b"#
    )

    private static let alertPattern = regex(
        #"\b(delivered|delivery|out for delivery|shipped|shipping|tracking|package|order\s*#|order number|your order|appointment|reminder|reservation|booking|flight|gate|boarding|balance|payment|bill|due|autopay|deposit|withdrawal|statement|transaction|purchase|card ending|fraud|alert|prescription|refill|pickup|pick up|ready for|account|password|outage|scheduled|confirmed|arriving|arrival|eta|driver|receipt)\b"#
    )

    private static let adPattern = regex(
        #"\d+\s?%|\$\d+\s?off|\b(sale|deals?|shop|shopping|offers?|promo|discounts?|coupons?|save|savings|exclusive|bogo|clearance|hurry|rewards?|points|vip|giveaway|sweepstakes|members?|free|win)\b"#
        + #"|free shipping|limited[- ]time|new arrivals|ends (tonight|today|soon|sunday|midnight)|today only|last chance|just dropped|black friday|cyber monday|don['’]t miss"#
    )

    private static let bracketBrandPattern = regex(#"^\s*\[([^\]\n]{2,28})\]"#)
    private static let brandPattern = regex(#"^\s*([A-Za-z0-9][^:\n]{0,26}?[A-Za-z0-9.!'’)])\s*(?::|\s[-–—|]\s)"#)

    private static func has(_ pattern: NSRegularExpression, in text: String) -> Bool {
        pattern.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    private static func count(_ pattern: NSRegularExpression, in text: String) -> Int {
        pattern.numberOfMatches(in: text, range: NSRange(text.startIndex..., in: text))
    }

    private static func firstMatch(_ pattern: NSRegularExpression, in text: String) -> String? {
        guard let match = pattern.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[range])
    }
}
