import Foundation
import Testing
@testable import TextMe

@MainActor
struct DemoDataTests {
    private func makeDemo() throws -> FixtureDB {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("textme-demo-\(UUID().uuidString)/chat.db").path
        return try DemoData.makeDatabase(at: path)
    }

    @Test func demoHasEveryKindOfSender() async throws {
        let fixture = try makeDemo()
        let senders = SenderFinder.senders(from: try await MessagesDB(path: fixture.path).load())

        #expect(senders.count == 12)
        #expect(senders.filter { $0.group == .alerts }.map(\.id).sorted() == ["+18445550123", "22395", "72000"])
        #expect(senders.first { $0.id == "34880" }?.isStopped == true)
        if case .stillTexting = senders.first(where: { $0.id == "82269" })?.status {} else { Issue.record("Taco Loco should still be texting") }
        #expect(senders.first { $0.id == "+13175550123" } == nil)
    }

    @Test func demoStopGetsAReply() async throws {
        let fixture = try makeDemo()
        let db = try MessagesDB(path: fixture.path)
        func crust() async throws -> Sender? { SenderFinder.senders(from: try await db.load()).first { $0.id == "30368" } }

        try await DemoMessenger(db: fixture).send("STOP", to: try #require(await crust()))
        if case .sent = try await crust()?.status {} else { Issue.record("STOP should be sent") }

        try await Task.sleep(for: .seconds(2.5))
        if case .unsubscribed = try await crust()?.status {} else { Issue.record("the reply should count as unsubscribed") }
    }
}
