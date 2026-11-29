import Foundation
import Testing
@testable import TextMe

struct TypedStreamTests {
    // Messages saves attributedBody with NSArchiver, so archiving here gives the same bytes it writes.
    private func archived(_ text: String) -> Data {
        NSArchiver.archivedData(withRootObject: NSAttributedString(string: text))
    }

    @Test func readsShortText() {
        #expect(TypedStream.string(from: archived("Reply STOP to opt out")) == "Reply STOP to opt out")
    }

    @Test func readsLongText() {
        let long = String(repeating: "Big sale this weekend only! ", count: 12)
        #expect(TypedStream.string(from: archived(long)) == long)
    }

    @Test func readsEmoji() {
        #expect(TypedStream.string(from: archived("50% off 🍕 tonight")) == "50% off 🍕 tonight")
    }

    @Test func ignoresJunk() {
        #expect(TypedStream.string(from: Data([1, 2, 3])) == nil)
    }
}

struct MessagesDBTests {
    private func makeFixture() throws -> FixtureDB {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("textme-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return try FixtureDB(path: folder.appendingPathComponent("chat.db").path)
    }

    @Test func readsOneToOneTexts() async throws {
        let fixture = try makeFixture()
        let now = Date()
        let shop = fixture.addChat("30368")
        fixture.addText(chat: shop, "Deals: 40% off. Reply STOP to opt out", date: now.addingTimeInterval(-60))
        fixture.addText(chat: shop, nil, body: NSArchiver.archivedData(withRootObject: NSAttributedString(string: "Last chance!")), date: now)
        fixture.addText(chat: shop, "Loved \"Last chance!\"", fromMe: true, date: now, reaction: true)

        let group = fixture.addChat("chat123", group: true)
        fixture.addText(chat: group, "group text", date: now)
        let email = fixture.addChat("friend@example.com", service: "iMessage")
        fixture.addText(chat: email, "hey", date: now)

        let texts = try await MessagesDB(path: fixture.path).load()
        #expect(texts.map(\.body) == ["Deals: 40% off. Reply STOP to opt out", "Last chance!"])
        #expect(texts.allSatisfy { $0.chat == "30368" && $0.chatGUID == "SMS;-;30368" && !$0.fromMe })
        #expect(abs(texts[1].date.timeIntervalSince(now)) < 0.001)
    }

    @Test func skipsChatsYouTextALot() async throws {
        let fixture = try makeFixture()
        let friend = fixture.addChat("+15555550123")
        for i in 0..<41 { fixture.addText(chat: friend, "see you soon \(i)", fromMe: true, date: Date()) }
        fixture.addText(chat: friend, "Reply STOP to stop my texts lol", date: Date())

        #expect(try await MessagesDB(path: fixture.path).load().isEmpty)
    }

    @Test func noticesNewTexts() async throws {
        let fixture = try makeFixture()
        let shop = fixture.addChat("30368")
        let db = try MessagesDB(path: fixture.path)
        let before = await db.version()
        let id = fixture.addText(chat: shop, "New arrivals", date: Date())
        #expect(await db.version() != before)
        #expect(await db.latestID() == id)
    }

    @Test func reportsMissingDatabase() {
        #expect(throws: MessagesAccess.missing) {
            try MessagesDB(path: "/tmp/textme-nowhere-\(UUID().uuidString)/chat.db")
        }
    }
}
