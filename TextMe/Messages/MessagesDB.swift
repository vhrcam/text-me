import Foundation
import SQLite3

struct RawText {
    let id: Int64
    let chat: String
    let chatGUID: String
    let service: String
    let fromMe: Bool
    let date: Date
    let body: String
    let failed: Bool
}

enum MessagesAccess: Error, Equatable {
    case denied
    case missing
    case broken(String)
}

// Read-only view of ~/Library/Messages/chat.db. Only one-to-one chats are read,
// and chats where you've sent lots of texts (real people) are skipped up front.
actor MessagesDB {
    static let defaultPath = NSHomeDirectory() + "/Library/Messages/chat.db"

    private let db: OpaquePointer

    init(path: String) throws {
        let folder = (path as NSString).deletingLastPathComponent
        do {
            _ = try FileManager.default.contentsOfDirectory(atPath: folder)
        } catch let error as NSError where error.code == NSFileReadNoSuchFileError {
            throw MessagesAccess.missing
        } catch {
            throw MessagesAccess.denied
        }
        guard FileManager.default.fileExists(atPath: path) else { throw MessagesAccess.missing }

        var handle: OpaquePointer?
        guard sqlite3_open_v2(path, &handle, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let handle else {
            sqlite3_close(handle)
            throw MessagesAccess.denied
        }
        var probe: OpaquePointer?
        defer { sqlite3_finalize(probe) }
        guard sqlite3_prepare_v2(handle, "SELECT ROWID FROM message LIMIT 1", -1, &probe, nil) == SQLITE_OK,
              sqlite3_step(probe) != SQLITE_ERROR else {
            let message = String(cString: sqlite3_errmsg(handle))
            sqlite3_close(handle)
            throw MessagesAccess.broken(message)
        }
        db = handle
    }

    deinit {
        sqlite3_close(db)
    }

    // Changes whenever Messages writes to the database.
    func version() -> Int64 {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, "PRAGMA data_version", -1, &statement, nil) == SQLITE_OK,
              sqlite3_step(statement) == SQLITE_ROW else { return 0 }
        return sqlite3_column_int64(statement, 0)
    }

    // The newest text's row number. It only changes when a text is added, not when one is marked read.
    func latestID() -> Int64 {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, "SELECT IFNULL(MAX(ROWID), 0) FROM message", -1, &statement, nil) == SQLITE_OK,
              sqlite3_step(statement) == SQLITE_ROW else { return 0 }
        return sqlite3_column_int64(statement, 0)
    }

    func load() throws -> [RawText] {
        let columns = columns(of: "message")
        var filters = [
            "c.style = 45",
            "c.chat_identifier NOT LIKE '%@%'",
            "c.chat_identifier NOT LIKE 'urn:%'",
            "c.chat_identifier NOT IN (SELECT ident FROM busy)",
        ]
        if columns.contains("associated_message_type") { filters.append("m.associated_message_type = 0") }
        if columns.contains("item_type") { filters.append("m.item_type = 0") }
        let body = columns.contains("attributedBody") ? "m.attributedBody" : "NULL"
        let error = columns.contains("error") ? "m.error" : "0"

        let sql = """
        WITH busy AS (
            SELECT c.chat_identifier AS ident
            FROM chat c
            JOIN chat_message_join j ON j.chat_id = c.ROWID
            JOIN message m ON m.ROWID = j.message_id
            WHERE c.style = 45 AND m.is_from_me = 1 AND length(c.chat_identifier) > 7
            GROUP BY c.chat_identifier
            HAVING COUNT(*) > 40
        )
        SELECT m.ROWID, c.chat_identifier, c.guid, IFNULL(m.service, IFNULL(c.service_name, '')),
               m.is_from_me, m.date, m.text, \(body), \(error)
        FROM chat c
        JOIN chat_message_join j ON j.chat_id = c.ROWID
        JOIN message m ON m.ROWID = j.message_id
        WHERE \(filters.joined(separator: " AND "))
        ORDER BY m.date, m.ROWID
        """

        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw MessagesAccess.broken(String(cString: sqlite3_errmsg(db)))
        }

        var texts: [RawText] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            var body = string(statement, 6) ?? ""
            if body.isEmpty, let blob = data(statement, 7) {
                body = TypedStream.string(from: blob) ?? ""
            }
            body = body.replacingOccurrences(of: "\u{FFFC}", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !body.isEmpty else { continue }

            texts.append(RawText(
                id: sqlite3_column_int64(statement, 0),
                chat: string(statement, 1) ?? "",
                chatGUID: string(statement, 2) ?? "",
                service: string(statement, 3) ?? "",
                fromMe: sqlite3_column_int(statement, 4) == 1,
                date: appleDate(sqlite3_column_int64(statement, 5)),
                body: body,
                failed: sqlite3_column_int(statement, 8) != 0
            ))
        }
        return texts
    }

    private func columns(of table: String) -> Set<String> {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, "PRAGMA table_info(\(table))", -1, &statement, nil) == SQLITE_OK else { return [] }
        var names: Set<String> = []
        while sqlite3_step(statement) == SQLITE_ROW {
            if let name = string(statement, 1) { names.insert(name) }
        }
        return names
    }

    private func string(_ statement: OpaquePointer?, _ column: Int32) -> String? {
        guard let text = sqlite3_column_text(statement, column) else { return nil }
        return String(cString: text)
    }

    private func data(_ statement: OpaquePointer?, _ column: Int32) -> Data? {
        let count = Int(sqlite3_column_bytes(statement, column))
        guard count > 0, let bytes = sqlite3_column_blob(statement, column) else { return nil }
        return Data(bytes: bytes, count: count)
    }

    // Messages stores dates as time since 2001, in nanoseconds on modern macOS and seconds on old ones.
    private func appleDate(_ value: Int64) -> Date {
        let seconds = abs(value) > 1_000_000_000_000 ? Double(value) / 1_000_000_000 : Double(value)
        return Date(timeIntervalSinceReferenceDate: seconds)
    }
}
