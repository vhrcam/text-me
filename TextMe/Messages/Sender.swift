import Foundation

enum SenderKind {
    case shortCode
    case tollFree
    case number
}

enum SenderGroup {
    case ads
    case alerts
}

enum StopStatus: Hashable {
    case notStopped
    case sent(Date)
    case unsubscribed(Date, reply: String)
    case stillTexting(Date)
    case notSent(Date)
}

struct SenderText: Identifiable, Hashable {
    let id: Int64
    let date: Date
    let body: String
    let fromMe: Bool
    let failed: Bool
}

struct Sender: Identifiable, Hashable {
    let id: String
    let chatGUID: String
    let kind: SenderKind
    let name: String?
    let group: SenderGroup
    let texts: [SenderText]
    let received: Int
    let first: Date
    let last: Date
    let perWeek: Double
    let status: StopStatus

    var number: String { SenderFinder.format(id) }
    var title: String { name ?? number }
    var latest: SenderText? { texts.last { !$0.fromMe } }

    // The latest text without the "Brand:" it starts with, since the name is already shown.
    var preview: String {
        guard let body = latest?.body else { return "" }
        guard let name else { return body }
        var rest = Substring(body).drop { $0 == "[" || $0 == " " }
        guard rest.hasPrefix(name) else { return body }
        rest = rest.dropFirst(name.count).drop { " :-–—|]".contains($0) }
        return rest.isEmpty ? body : String(rest)
    }

    var isStopped: Bool {
        switch status {
        case .sent, .unsubscribed: true
        default: false
        }
    }
}
