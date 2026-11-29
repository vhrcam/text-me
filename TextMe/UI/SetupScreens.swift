import SwiftUI

struct AccessScreen: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        SetupCard(icon: .lock, title: "text me needs Full Disk Access") {
            Text("It reads the Messages database on this Mac to find the businesses texting you. Your texts never leave this Mac.")
            Steps(lines: [
                "Click Open Settings.",
                "Turn on text me. If it's not in the list, click + and pick text me from Applications.",
                "Come back here. text me checks again on its own.",
            ])
            if model.accessChecks > 1 {
                Text("Already turned it on? Quit text me and open it again.")
            }
        } buttons: {
            Button("Open Settings") {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!)
            }
            .buttonStyle(LCDButtonStyle(primary: true))
            Button("Check again") { Task { await model.checkAgain() } }
                .buttonStyle(LCDButtonStyle())
        }
    }
}

struct NoTextsScreen: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        SetupCard(icon: .envelope, title: "No texts on this Mac yet") {
            Text("text me reads the texts that sync from your iPhone to this Mac. On your iPhone:")
            Steps(lines: [
                "Settings > Apps > Messages > Text Message Forwarding. Turn on this Mac.",
                "Settings > your name > iCloud > Messages in iCloud. Turn it on so older texts come over too.",
            ])
            Text("It can take a few minutes for texts to show up.")
        } buttons: {
            Button("Check again") { Task { await model.checkAgain() } }
                .buttonStyle(LCDButtonStyle(primary: true))
        }
    }
}

struct BrokenScreen: View {
    @Environment(AppModel.self) private var model
    let message: String

    var body: some View {
        SetupCard(icon: .alert, title: "Couldn't read your texts") {
            Text(message)
        } buttons: {
            Button("Check again") { Task { await model.checkAgain() } }
                .buttonStyle(LCDButtonStyle(primary: true))
        }
    }
}

struct SetupCard<Body: View, Buttons: View>: View {
    let icon: PixelIcon
    let title: String
    @ViewBuilder var content: Body
    @ViewBuilder var buttons: Buttons

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            icon
            Text(title)
                .font(.pixelLarge)
            VStack(alignment: .leading, spacing: 14) {
                content
            }
            .font(.pixel)
            .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 14) {
                buttons
            }
            .padding(.top, 6)
        }
        .frame(maxWidth: 600, alignment: .leading)
        .padding(40)
    }
}

struct Steps: View {
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(index + 1).")
                    Text(line)
                }
            }
        }
    }
}
