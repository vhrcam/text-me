import AppKit

protocol Messenger {
    @MainActor func send(_ text: String, to sender: Sender) async throws
}

struct SendError: LocalizedError {
    let errorDescription: String?
}

// Sends through the Messages app with AppleScript, the same as typing it in Messages on this Mac.
// SMS goes out through your iPhone, so Text Message Forwarding has to be on for this Mac.
struct MessagesApp: Messenger {
    @MainActor
    func send(_ text: String, to sender: Sender) async throws {
        let source = """
        tell application "Messages"
            try
                send "\(escape(text))" to chat id "\(escape(sender.chatGUID))"
            on error
                send "\(escape(text))" to participant "\(escape(sender.id))" of (1st account whose service type = SMS)
            end try
        end tell
        """
        var info: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&info)
        guard let info else { return }

        switch info[NSAppleScript.errorNumber] as? Int ?? 0 {
        case -1743:
            throw SendError(errorDescription: "text me isn't allowed to use Messages yet. Turn it on in System Settings > Privacy & Security > Automation > text me > Messages.")
        case -1728:
            throw SendError(errorDescription: "Messages couldn't find a way to text this number. On your iPhone, turn on Settings > Apps > Messages > Text Message Forwarding for this Mac.")
        default:
            let message = info[NSAppleScript.errorMessage] as? String ?? "unknown error"
            throw SendError(errorDescription: "Messages couldn't send it (\(message)).")
        }
    }

    private func escape(_ value: String) -> String {
        value.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    }
}

// Demo mode never texts anyone. It writes the STOP into the demo database
// and has the "business" reply a couple of seconds later.
struct DemoMessenger: Messenger {
    let db: FixtureDB

    @MainActor
    func send(_ text: String, to sender: Sender) async throws {
        guard let chat = db.chatID(for: sender.id) else { return }
        db.addText(chat: chat, text, fromMe: true, date: Date())
        let name = sender.name ?? "This sender"
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            db.addText(chat: chat, "\(name): You're unsubscribed and won't get more texts. Reply START to rejoin.", date: Date())
        }
    }
}
