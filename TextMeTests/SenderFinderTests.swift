import Foundation
import Testing
@testable import TextMe

struct SenderFinderTests {
    private let now = Date()
    private var nextID: Int64 = 0

    private mutating func text(_ body: String, from chat: String = "30368", me: Bool = false, daysAgo: Double,
                               service: String = "SMS", failed: Bool = false) -> RawText {
        nextID += 1
        return RawText(id: nextID, chat: chat, chatGUID: "SMS;-;\(chat)", service: service, fromMe: me,
                       date: now.addingTimeInterval(-daysAgo * 86_400), body: body, failed: failed)
    }

    @Test mutating func findsShortCodeAds() throws {
        let texts = [
            text("Crust & Co: 40% off pizza tonight. Reply STOP to opt out", daysAgo: 20),
            text("Crust & Co: Free delivery this weekend only! Reply STOP to opt out", daysAgo: 10),
            text("Crust & Co: Last chance for BOGO pies", daysAgo: 1),
        ]
        let sender = try #require(SenderFinder.senders(from: texts, now: now).first)
        #expect(sender.name == "Crust & Co")
        #expect(sender.preview == "Last chance for BOGO pies")
        #expect(sender.kind == .shortCode)
        #expect(sender.group == .ads)
        #expect(sender.received == 3)
        #expect(sender.status == .notStopped)
    }

    @Test mutating func keepsLoginCodesInAlerts() throws {
        let texts = [text("Your verification code is 482913. Don't share it.", from: "22000", daysAgo: 2)]
        #expect(try #require(SenderFinder.senders(from: texts, now: now).first).group == .alerts)
    }

    @Test mutating func shipmentsAreAlerts() throws {
        let texts = [
            text("Parcel Pal: Your package was delivered. Track: example.com/t", from: "72000", daysAgo: 3),
            text("Parcel Pal: Your order #4821 has shipped", from: "72000", daysAgo: 5),
        ]
        #expect(try #require(SenderFinder.senders(from: texts, now: now).first).group == .alerts)
    }

    @Test mutating func skipsPeople() {
        let texts = [
            text("are we still on for tonight?", from: "+15555550123", daysAgo: 1),
            text("yes!", from: "+15555550123", me: true, daysAgo: 1),
        ]
        #expect(SenderFinder.senders(from: texts, now: now).isEmpty)
    }

    @Test mutating func skipsBusinessesYouTalkTo() {
        let shop = "+13175550100"
        let texts = [
            text("Hi it's Sam from the shop, your bike is ready. Reply STOP to opt out", from: shop, daysAgo: 4),
            text("Great, can I come by at 5?", from: shop, me: true, daysAgo: 4),
            text("Sounds good, see you then", from: shop, me: true, daysAgo: 4),
            text("Thanks again for fixing it", from: shop, me: true, daysAgo: 3),
        ]
        #expect(SenderFinder.senders(from: texts, now: now).isEmpty)
    }

    @Test mutating func findsTenDigitMarketing() throws {
        let texts = [text("Glow Bar: Book a facial, get 20% off. Msg&data rates may apply. Txt STOP to end", from: "+13175550199", daysAgo: 6)]
        let sender = try #require(SenderFinder.senders(from: texts, now: now).first)
        #expect(sender.kind == .number)
        #expect(sender.number == "(317) 555-0199")
        #expect(sender.name == "Glow Bar")
    }

    @Test mutating func skipsIMessageOnlyChats() {
        let texts = [text("lol reply STOP to opt out of my jokes", from: "+15555550123", daysAgo: 1, service: "iMessage")]
        #expect(SenderFinder.senders(from: texts, now: now).isEmpty)
    }

    @Test mutating func waitsForReplyAfterStop() throws {
        let texts = [text("Sale! Reply STOP to opt out", daysAgo: 3), text("STOP", me: true, daysAgo: 2)]
        let sender = try #require(SenderFinder.senders(from: texts, now: now).first)
        #expect(sender.status == .sent(now.addingTimeInterval(-2 * 86_400)))
        #expect(sender.isStopped)
    }

    @Test mutating func seesTheUnsubscribeReply() throws {
        let reply = "You have been unsubscribed and will receive no more messages."
        let texts = [text("Sale! Reply STOP to opt out", daysAgo: 3), text("Stop", me: true, daysAgo: 2), text(reply, daysAgo: 2)]
        let status = try #require(SenderFinder.senders(from: texts, now: now).first).status
        #expect(status == .unsubscribed(now.addingTimeInterval(-2 * 86_400), reply: reply))
    }

    @Test mutating func catchesTextsAfterStop() throws {
        let texts = [
            text("Sale! Reply STOP to opt out", daysAgo: 9),
            text("STOP", me: true, daysAgo: 8),
            text("You're unsubscribed. No more msgs.", daysAgo: 8),
            text("We miss you! 30% off", daysAgo: 1),
        ]
        let status = try #require(SenderFinder.senders(from: texts, now: now).first).status
        #expect(status == .stillTexting(now.addingTimeInterval(-86_400)))
    }

    @Test mutating func flagsAStopThatDidNotSend() throws {
        let texts = [text("Sale! Reply STOP to opt out", daysAgo: 3), text("STOP", me: true, daysAgo: 2, failed: true)]
        #expect(try #require(SenderFinder.senders(from: texts, now: now).first).status == .notSent(now.addingTimeInterval(-2 * 86_400)))
    }

    @Test mutating func startUndoesStop() throws {
        let texts = [
            text("Sale! Reply STOP to opt out", daysAgo: 5),
            text("STOP", me: true, daysAgo: 4),
            text("START", me: true, daysAgo: 3),
        ]
        #expect(try #require(SenderFinder.senders(from: texts, now: now).first).status == .notStopped)
    }

    @Test func readsBrandNames() {
        #expect(SenderFinder.brand(in: ["[Moonbean] Free latte Friday"]) == "Moonbean")
        #expect(SenderFinder.brand(in: ["SNEAKER VAULT - New drops are live"]) == "SNEAKER VAULT")
        #expect(SenderFinder.brand(in: ["Hi Sam: your table is ready"]) == nil)
        #expect(SenderFinder.brand(in: ["Reminder: sale ends tonight"]) == nil)
    }

    @Test func tellsNumbersApart() {
        #expect(SenderFinder.kind(of: "30368") == .shortCode)
        #expect(SenderFinder.kind(of: "+18885550100") == .tollFree)
        #expect(SenderFinder.kind(of: "+13175550100") == .number)
        #expect(SenderFinder.format("30368") == "30368")
        #expect(SenderFinder.format("+18885550100") == "(888) 555-0100")
    }
}
