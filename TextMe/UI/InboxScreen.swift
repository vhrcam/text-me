import SwiftUI

struct InboxScreen: View {
    @Environment(AppModel.self) private var model
    @FocusState private var searching: Bool
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            StatusBar()
            PixelRule()
            HStack(spacing: 0) {
                SenderList(searching: $searching) { focused = true }
                    .frame(width: 372)
                PixelRule(vertical: true)
                SenderDetail()
            }
            PixelRule()
            SoftKeys()
        }
        .overlay {
            if model.askingStopAll { StopAllConfirm() }
        }
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(.upArrow) { model.move(-1); return .handled }
        .onKeyPress(.downArrow) { model.move(1); return .handled }
        .onKeyPress(.leftArrow) { model.switchFolder(-1); return .handled }
        .onKeyPress(.rightArrow) { model.switchFolder(1); return .handled }
        .onKeyPress(.return) {
            if model.askingStopAll {
                Task { await model.stopAll() }
            } else if let sender = model.selected {
                Task { await model.stop(sender) }
            }
            return .handled
        }
        .onKeyPress(.escape) {
            model.askingStopAll = false
            return .handled
        }
        .onKeyPress("k") {
            if let sender = model.selected, !model.askingStopAll { model.toggleKeep(sender) }
            return .handled
        }
        .onAppear { focused = true }
    }
}

// The three buttons under the screen, like the soft keys on an old phone.
struct SoftKeys: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let sender = model.selected
        let targets = model.stopAllTargets.count
        HStack(spacing: 12) {
            HStack(spacing: 14) {
                Button(sender.map { model.kept.contains($0.id) } == true ? "Unkeep" : "Keep") {
                    if let sender { model.toggleKeep(sender) }
                }
                .buttonStyle(LCDButtonStyle())
                .disabled(sender == nil)
                Text("↑↓ pick  ←→ folders\n⏎ stop  K keep")
                    .font(.pixelSmall)
                    .foregroundStyle(Palette.inkSoft)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button(stopTitle(sender)) {
                if let sender { Task { await model.stop(sender) } }
            }
            .buttonStyle(LCDButtonStyle(primary: true))
            .disabled(sender == nil || model.sending.contains(sender?.id ?? ""))

            HStack {
                if targets > 1 {
                    Button("Stop all \(targets)") { model.askingStopAll = true }
                        .buttonStyle(LCDButtonStyle())
                        .disabled(model.progress != nil)
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .frame(height: 60)
    }

    private func stopTitle(_ sender: Sender?) -> String {
        guard let sender else { return "Send STOP" }
        if model.sending.contains(sender.id) { return "Sending…" }
        switch sender.status {
        case .notStopped: return "Send STOP"
        case .notSent: return "Try STOP again"
        default: return "Send STOP again"
        }
    }
}

struct StopAllConfirm: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let count = model.stopAllTargets.count
        ZStack {
            Palette.screen.opacity(0.82)
            VStack(spacing: 18) {
                Text("Send STOP to \(count) senders?")
                    .font(.pixelLarge)
                Text("Each one in Ads gets a text that says STOP, a couple of seconds apart. Alerts and kept senders aren't included.")
                    .font(.pixelSmall)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 16) {
                    Button("No") { model.askingStopAll = false }
                        .buttonStyle(LCDButtonStyle())
                    Button("Yes, send") { Task { await model.stopAll() } }
                        .buttonStyle(LCDButtonStyle(primary: true))
                }
            }
            .padding(28)
            .frame(width: 480)
            .background(PixelRect(steps: 3).fill(Palette.screen))
            .overlay(PixelRect(steps: 3).strokeBorder(Palette.ink, lineWidth: 2))
        }
    }
}

struct StatusBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 10) {
            PixelIcon.signal
            Text("text me")
                .font(.pixel)
            if model.demo {
                Text("DEMO")
                    .font(.pixelSmall)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .foregroundStyle(Palette.screen)
                    .background(PixelRect().fill(Palette.ink))
            }
            Spacer()
            if let progress = model.progress {
                Text("Sending STOP \(progress.done + 1)/\(progress.total)")
                    .font(.pixelSmall)
            } else if let lastScan = model.lastScan {
                Text("Checked \(Dates.short(lastScan))")
                    .font(.pixelSmall)
                    .foregroundStyle(Palette.inkSoft)
            }
            PixelIcon.envelope
            Text("\(model.senders(in: .ads).count)")
                .font(.pixel)
        }
        .padding(.horizontal, 16)
        .frame(height: 40)
    }
}

struct SenderList: View {
    @Environment(AppModel.self) private var model
    var searching: FocusState<Bool>.Binding
    var onPick: () -> Void

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ForEach(AppModel.Folder.allCases) { folder in
                    FolderTab(title: folder.title, count: model.senders(in: folder).count, on: model.folder == folder) {
                        model.open(folder)
                        onPick()
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)

            HStack(spacing: 8) {
                Text("Find")
                    .font(.pixelSmall)
                    .foregroundStyle(Palette.inkSoft)
                TextField("", text: $model.search, prompt: Text("name, number or words").foregroundStyle(Palette.inkSoft))
                    .textFieldStyle(.plain)
                    .font(.pixel)
                    .focused(searching)
                    .onExitCommand {
                        model.search = ""
                        onPick()
                    }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .overlay(PixelRect(steps: 2).strokeBorder(Palette.ink, lineWidth: 2))
            .padding(12)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(model.visible) { sender in
                            SenderRow(sender: sender, selected: sender.id == model.selectedID,
                                      sending: model.sending.contains(sender.id), failed: model.problems[sender.id] != nil)
                                .id(sender.id)
                                .onTapGesture {
                                    model.selectedID = sender.id
                                    onPick()
                                }
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 8)
                }
                .scrollIndicators(.hidden)
                .onChange(of: model.selectedID) { _, id in proxy.scrollTo(id) }
            }
            .overlay {
                if model.visible.isEmpty {
                    Text(emptyText)
                        .font(.pixelSmall)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Palette.inkSoft)
                        .padding(24)
                }
            }
        }
    }

    private var emptyText: String {
        if !model.search.isEmpty { return "Nothing matches \"\(model.search)\"" }
        switch model.folder {
        case .ads: return "No ad senders"
        case .alerts: return "No alert senders"
        case .stopped: return "Senders you STOP show up here"
        case .kept: return "Senders you keep show up here.\ntext me leaves them alone."
        }
    }
}

struct FolderTab: View {
    let title: String
    let count: Int
    let on: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("\(title) \(count)")
                .font(.pixelSmall)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .foregroundStyle(on ? Palette.screen : Palette.ink)
                .background(PixelRect().fill(on ? Palette.ink : Palette.screen))
                .overlay(PixelRect().strokeBorder(Palette.ink, lineWidth: 2))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct SenderRow: View {
    let sender: Sender
    let selected: Bool
    var sending = false
    var failed = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            icon
                .padding(.top, 4)
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) {
                    Text(sender.title)
                        .font(.pixel)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Text(Dates.short(sender.last))
                        .font(.pixelSmall)
                }
                if let note {
                    Text(note)
                        .font(.pixelSmall)
                }
                Text(sender.preview)
                    .font(.pixelSmall)
                    .lineLimit(2)
                    .opacity(0.72)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(selected ? Palette.screen : Palette.ink)
        .background(PixelRect(steps: 2).fill(selected ? Palette.ink : Color.clear))
        .contentShape(Rectangle())
    }

    private var icon: PixelIcon {
        if failed { return .alert }
        switch sender.status {
        case .sent, .unsubscribed: return .check
        case .stillTexting, .notSent: return .alert
        case .notStopped: return .envelope
        }
    }

    private var note: String? {
        if sending { return "Sending STOP…" }
        if failed { return "STOP didn't send" }
        switch sender.status {
        case .stillTexting: return "Still texting after STOP"
        case .notSent: return "STOP didn't send"
        case .sent: return "STOP sent, no reply yet"
        default: return nil
        }
    }
}
