import Foundation
import SQLite3

// A small stand-in for chat.db with the same table and column names.
// Used by the tests and by demo mode, so the app can run without touching real texts.
final class FixtureDB {
    let path: String
    private var db: OpaquePointer?
    private var nextGUID = 0

    init(path: String) throws {
        self.path = path
        for suffix in ["", "-wal", "-shm"] { try? FileManager.default.removeItem(atPath: path + suffix) }
        guard sqlite3_open(path, &db) == SQLITE_OK else { throw MessagesAccess.broken("Couldn't create \(path)") }
        run("""
        PRAGMA journal_mode = WAL;
        CREATE TABLE handle (ROWID INTEGER PRIMARY KEY AUTOINCREMENT UNIQUE, id TEXT NOT NULL, service TEXT NOT NULL, UNIQUE (id, service));
        CREATE TABLE chat (ROWID INTEGER PRIMARY KEY AUTOINCREMENT, guid TEXT UNIQUE NOT NULL, style INTEGER, chat_identifier TEXT, service_name TEXT);
        CREATE TABLE message (ROWID INTEGER PRIMARY KEY AUTOINCREMENT, guid TEXT UNIQUE NOT NULL, text TEXT, handle_id INTEGER DEFAULT 0,
            service TEXT, date INTEGER, is_from_me INTEGER DEFAULT 0, error INTEGER DEFAULT 0, attributedBody BLOB,
            associated_message_type INTEGER DEFAULT 0, item_type INTEGER DEFAULT 0);
        CREATE TABLE chat_message_join (chat_id INTEGER, message_id INTEGER, message_date INTEGER DEFAULT 0, PRIMARY KEY (chat_id, message_id));
        CREATE TABLE chat_handle_join (chat_id INTEGER, handle_id INTEGER, UNIQUE (chat_id, handle_id));
        """)
    }

    deinit {
        sqlite3_close(db)
    }

    @discardableResult
    func addChat(_ identifier: String, service: String = "SMS", group: Bool = false) -> Int64 {
        run("INSERT OR IGNORE INTO handle (id, service) VALUES (?, ?)", identifier, service)
        run("INSERT INTO chat (guid, style, chat_identifier, service_name) VALUES (?, ?, ?, ?)",
            "\(service);\(group ? "+" : "-");\(identifier)", group ? 43 : 45, identifier, service)
        let chat = sqlite3_last_insert_rowid(db)
        run("INSERT INTO chat_handle_join (chat_id, handle_id) SELECT ?, ROWID FROM handle WHERE id = ? AND service = ?",
            chat, identifier, service)
        return chat
    }

    @discardableResult
    func addText(chat: Int64, _ text: String?, body: Data? = nil, fromMe: Bool = false, date: Date,
                 service: String = "SMS", error: Int = 0, reaction: Bool = false) -> Int64 {
        nextGUID += 1
        let nanos = Int64(date.timeIntervalSinceReferenceDate * 1_000_000_000)
        run("""
        INSERT INTO message (guid, text, service, date, is_from_me, error, attributedBody, associated_message_type)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        """, "fixture-\(UUID().uuidString)-\(nextGUID)", text, service, nanos, fromMe ? 1 : 0, error, body, reaction ? 2000 : 0)
        let message = sqlite3_last_insert_rowid(db)
        run("INSERT INTO chat_message_join (chat_id, message_id, message_date) VALUES (?, ?, ?)", chat, message, nanos)
        return message
    }

    func chatID(for identifier: String) -> Int64? {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, "SELECT ROWID FROM chat WHERE chat_identifier = ? ORDER BY ROWID DESC LIMIT 1", -1, &statement, nil) == SQLITE_OK else { return nil }
        sqlite3_bind_text(statement, 1, identifier, -1, Self.transient)
        return sqlite3_step(statement) == SQLITE_ROW ? sqlite3_column_int64(statement, 0) : nil
    }

    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    private func run(_ sql: String) {
        sqlite3_exec(db, sql, nil, nil, nil)
    }

    private func run(_ sql: String, _ values: Any?...) {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { return }
        for (index, value) in values.enumerated() {
            let slot = Int32(index + 1)
            switch value {
            case let text as String: sqlite3_bind_text(statement, slot, text, -1, Self.transient)
            case let number as Int: sqlite3_bind_int64(statement, slot, Int64(number))
            case let number as Int64: sqlite3_bind_int64(statement, slot, number)
            case let data as Data: _ = data.withUnsafeBytes { sqlite3_bind_blob(statement, slot, $0.baseAddress, Int32(data.count), Self.transient) }
            default: sqlite3_bind_null(statement, slot)
            }
        }
        sqlite3_step(statement)
    }
}
