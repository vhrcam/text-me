import Foundation
import Testing
@testable import TextMe

struct DemoDataTests {
    @Test func demoHasEveryKindOfSender() async throws {
        let fixture = try DemoData.makeDatabase()
        let senders = SenderFinder.senders(from: try await MessagesDB(path: fixture.path).load())

        #expect(senders.count == 12)
        #expect(senders.filter { $0.group == .alerts }.map(\.id).sorted() == ["+18445550123", "22395", "72000"])
        #expect(senders.first { $0.id == "34880" }?.isStopped == true)
        if case .stillTexting = senders.first(where: { $0.id == "82269" })?.status {} else { Issue.record("Taco Loco should still be texting") }
        #expect(senders.first { $0.id == "+13175550123" } == nil)
    }
}
