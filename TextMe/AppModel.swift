import SwiftUI

@MainActor
@Observable
final class AppModel {
    enum Phase: Equatable {
        case loading
        case needsAccess
        case noTexts
        case ready
        case broken(String)
    }

    enum Folder: String, CaseIterable, Identifiable {
        case ads, alerts, stopped, kept
        var id: Self { self }
        var title: String { rawValue.capitalized }
    }

    var phase: Phase = .loading
    var senders: [Sender] = []
    var folder: Folder = .ads
    var search = "" { didSet { keepSelection(near: 0) } }
    var selectedID: String?
    var lastScan: Date?

    let demo = UserDefaults.standard.bool(forKey: "demo")
    private var db: MessagesDB?
    private var demoDB: FixtureDB?
    private var lastVersion: Int64 = 0
    private var scanning = false
    private var watcher: Task<Void, Never>?

    static var isTesting: Bool {
        ProcessInfo.processInfo.environment.keys.contains { $0.hasPrefix("XCTest") }
    }

    func start() async {
        guard !Self.isTesting, db == nil else { return }
        do {
            let path: String
            if demo {
                let fixture = try DemoData.makeDatabase()
                demoDB = fixture
                path = fixture.path
            } else {
                path = MessagesDB.defaultPath
            }
            let db = try MessagesDB(path: path)
            self.db = db
            lastVersion = await db.version()
            await scan()
            watch()
            #if DEBUG
            if let name = UserDefaults.standard.string(forKey: "folder"), let folder = Folder(rawValue: name) { open(folder) }
            if let id = UserDefaults.standard.string(forKey: "select") { selectedID = id }
            #endif
        } catch MessagesAccess.denied {
            phase = .needsAccess
        } catch MessagesAccess.missing {
            phase = .noTexts
        } catch {
            phase = .broken(describe(error))
        }
    }

    func scan() async {
        guard let db, !scanning else { return }
        scanning = true
        defer { scanning = false }
        do {
            let raw = try await db.load()
            let found = await Task.detached(priority: .userInitiated) { SenderFinder.senders(from: raw) }.value
            let index = visible.firstIndex { $0.id == selectedID }
            senders = found
            lastScan = Date()
            phase = raw.isEmpty ? .noTexts : .ready
            keepSelection(near: index)
        } catch {
            phase = .broken(describe(error))
        }
    }

    // Messages bumps the database version on every write, so a cheap check every
    // couple of seconds catches new texts and replies to a STOP.
    private func watch() {
        watcher?.cancel()
        watcher = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                await self?.checkForChanges()
            }
        }
    }

    private func checkForChanges() async {
        guard let db, !scanning else { return }
        let version = await db.version()
        guard version != lastVersion else { return }
        lastVersion = version
        await scan()
    }

    // MARK: Folders

    func folder(of sender: Sender) -> Folder {
        if sender.isStopped { return .stopped }
        return sender.group == .ads ? .ads : .alerts
    }

    func senders(in folder: Folder) -> [Sender] {
        senders.filter { self.folder(of: $0) == folder }
    }

    var visible: [Sender] {
        let list = senders(in: folder)
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return list }
        return list.filter {
            $0.title.localizedCaseInsensitiveContains(query) || $0.id.contains(query)
                || $0.texts.contains { $0.body.localizedCaseInsensitiveContains(query) }
        }
    }

    var selected: Sender? {
        visible.first { $0.id == selectedID }
    }

    func open(_ folder: Folder) {
        self.folder = folder
        selectedID = visible.first?.id
    }

    func switchFolder(_ offset: Int) {
        let all = Folder.allCases
        let index = all.firstIndex(of: folder) ?? 0
        open(all[(index + offset + all.count) % all.count])
    }

    func move(_ offset: Int) {
        let list = visible
        guard !list.isEmpty else { return }
        let current = list.firstIndex { $0.id == selectedID } ?? -1
        selectedID = list[min(max(current + offset, 0), list.count - 1)].id
    }

    // When the selected sender leaves the list (stopped, kept, filtered), select its neighbor.
    private func keepSelection(near index: Int?) {
        let list = visible
        if list.contains(where: { $0.id == selectedID }) { return }
        selectedID = list.isEmpty ? nil : list[min(index ?? 0, list.count - 1)].id
    }

    private func describe(_ error: Error) -> String {
        if case MessagesAccess.broken(let message) = error { return message }
        return error.localizedDescription
    }
}
