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
    var sending: Set<String> = []
    var problems: [String: String] = [:]
    var askingStopAll = false
    var progress: (done: Int, total: Int)?
    var accessChecks = 0

    let demo = UserDefaults.standard.bool(forKey: "demo")
    var kept: Set<String> = [] {
        didSet { if !demo { UserDefaults.standard.set(Array(kept), forKey: "kept") } }
    }
    private var db: MessagesDB?
    private var messenger: Messenger = MessagesApp()
    private var requested: [String: Date] = [:]
    private var lastVersion: Int64 = 0
    private var lastTextID: Int64 = 0
    private var scanning = false
    private var watcher: Task<Void, Never>?

    static var isTesting: Bool {
        ProcessInfo.processInfo.environment.keys.contains { $0.hasPrefix("XCTest") }
    }

    init() {
        if !demo { kept = Set(UserDefaults.standard.stringArray(forKey: "kept") ?? []) }
    }

    func start() async {
        guard !Self.isTesting, db == nil else { return }
        do {
            let path: String
            if demo {
                let fixture = try DemoData.makeDatabase()
                messenger = DemoMessenger(db: fixture)
                path = fixture.path
            } else {
                path = MessagesDB.defaultPath
            }
            let db = try MessagesDB(path: path)
            self.db = db
            lastVersion = await db.version()
            lastTextID = await db.latestID()
            await scan()
            watch()
            #if DEBUG
            if let name = UserDefaults.standard.string(forKey: "folder"), let folder = Folder(rawValue: name) { open(folder) }
            if let id = UserDefaults.standard.string(forKey: "select") { selectedID = id }
            askingStopAll = UserDefaults.standard.bool(forKey: "confirm")
            #endif
        } catch MessagesAccess.denied {
            accessChecks += 1
            phase = .needsAccess
        } catch MessagesAccess.missing {
            phase = .noTexts
        } catch {
            phase = .broken(describe(error))
        }
    }

    func checkAgain() async {
        if db == nil { await start() } else { await scan() }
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
            clearFinishedSends()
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
        // Read receipts and other edits also bump the version. Only rescan for new texts,
        // or for any change while a STOP is still waiting to show up (it can be marked failed).
        let latest = await db.latestID()
        guard latest != lastTextID || !requested.isEmpty else { return }
        lastTextID = latest
        await scan()
    }

    // MARK: STOP

    @discardableResult
    func stop(_ sender: Sender) async -> Bool {
        guard !sending.contains(sender.id) else { return true }
        sending.insert(sender.id)
        problems[sender.id] = nil
        requested[sender.id] = Date()
        do {
            try await messenger.send("STOP", to: sender)
        } catch {
            sending.remove(sender.id)
            requested[sender.id] = nil
            problems[sender.id] = error.localizedDescription
            return false
        }
        // The watcher sees the STOP land in the database. If it never shows up, say so.
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(30))
            guard let self, self.sending.contains(sender.id) else { return }
            self.sending.remove(sender.id)
            self.problems[sender.id] = "Messages never showed the STOP. Open Messages on this Mac to check it."
        }
        return true
    }

    // Stop all only covers the Ads folder, so senders of codes and alerts are never included.
    var stopAllTargets: [Sender] {
        guard folder == .ads else { return [] }
        return visible.filter { !sending.contains($0.id) }
    }

    func stopAll() async {
        askingStopAll = false
        let targets = stopAllTargets
        for (index, sender) in targets.enumerated() {
            progress = (index, targets.count)
            guard await stop(sender) else { break }
            if index < targets.count - 1 { try? await Task.sleep(for: .seconds(1.5)) }
        }
        progress = nil
    }

    private func clearFinishedSends() {
        for sender in senders {
            guard let asked = requested[sender.id] else { continue }
            let landed = sender.texts.contains {
                $0.fromMe && $0.date >= asked.addingTimeInterval(-10) && SenderFinder.isStopWord($0.body)
            }
            if landed {
                requested[sender.id] = nil
                sending.remove(sender.id)
            }
        }
    }

    // MARK: Folders

    // Kept senders are ones you want to hear from. They stay out of every other folder and Stop all.
    func toggleKeep(_ sender: Sender) {
        let index = visible.firstIndex { $0.id == sender.id }
        if kept.contains(sender.id) { kept.remove(sender.id) } else { kept.insert(sender.id) }
        keepSelection(near: index)
    }

    func folder(of sender: Sender) -> Folder {
        if kept.contains(sender.id) { return .kept }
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
