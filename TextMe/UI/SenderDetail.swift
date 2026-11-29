import SwiftUI

struct SenderDetail: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let sender = model.selected {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(sender.title)
                        .font(.pixelLarge)
                        .lineLimit(1)
                    Text(kindLine(sender))
                        .font(.pixelSmall)
                    Text(statsLine(sender))
                        .font(.pixelSmall)
                        .foregroundStyle(Palette.inkSoft)
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 14)

                StatusBox(sender: sender, sending: model.sending.contains(sender.id), problem: model.problems[sender.id])
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)

                PixelRule()
                    .opacity(0.35)

                ScrollView {
                    LazyVStack(spacing: 16) {
                        ForEach(sender.texts.suffix(60)) { text in
                            Bubble(text: text)
                        }
                    }
                    .padding(20)
                }
                .defaultScrollAnchor(.bottom)
                .scrollIndicators(.hidden)
                .id(sender.id)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            Text(model.visible.isEmpty ? "" : "Pick a sender")
                .font(.pixel)
                .foregroundStyle(Palette.inkSoft)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func kindLine(_ sender: Sender) -> String {
        let group = sender.group == .ads ? "Ads" : "Alerts"
        switch sender.kind {
        case .shortCode: return "Short code \(sender.number) · \(group)"
        case .tollFree: return "Toll-free \(sender.number) · \(group)"
        case .number: return "\(sender.number) · \(group)"
        }
    }

    private func statsLine(_ sender: Sender) -> String {
        let texts = sender.received == 1 ? "1 text" : "\(sender.received) texts"
        return "\(texts) · since \(Dates.month(sender.first)) · \(Dates.rate(perWeek: sender.perWeek))"
    }
}

struct StatusBox: View {
    let sender: Sender
    var sending = false
    var problem: String?

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            icon
                .padding(.top, 3)
            Text(message)
                .font(.pixelSmall)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .overlay(PixelRect(steps: 2).strokeBorder(Palette.ink, lineWidth: 2))
    }

    private var icon: PixelIcon {
        if problem != nil { return .alert }
        switch sender.status {
        case .sent, .unsubscribed: return .check
        case .stillTexting, .notSent: return .alert
        case .notStopped: return .envelope
        }
    }

    private var message: String {
        if sending { return "Sending STOP through Messages…" }
        if let problem { return problem }
        switch sender.status {
        case .notStopped where sender.group == .alerts:
            return "Not stopped. This one sends alerts or codes, so Stop all skips it. Only stop it if you're sure."
        case .notStopped:
            return "Not stopped yet."
        case .sent(let date):
            return "STOP sent \(Dates.full(date)). Waiting for their reply."
        case .unsubscribed(let date, _):
            return "Unsubscribed. They replied \(Dates.full(date))."
        case .stillTexting(let date):
            return "Still texting after your STOP. Last text \(Dates.full(date)). Try sending STOP again."
        case .notSent(let date):
            return "STOP didn't send (\(Dates.full(date))). Keep your iPhone nearby with Text Message Forwarding on for this Mac, then try again."
        }
    }
}

struct Bubble: View {
    let text: SenderText

    var body: some View {
        let mine = text.fromMe
        VStack(alignment: mine ? .trailing : .leading, spacing: 6) {
            Text(Dates.full(text.date))
                .font(.pixelSmall)
                .foregroundStyle(Palette.inkSoft)
            VStack(alignment: mine ? .trailing : .leading, spacing: 0) {
                Text(text.body)
                    .font(.pixel)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .foregroundStyle(mine ? Palette.screen : Palette.ink)
                    .background(PixelRect(steps: 2).fill(mine ? Palette.ink : Palette.screen))
                    .overlay(PixelRect(steps: 2).strokeBorder(Palette.ink, lineWidth: 2))
                (mine ? PixelIcon.tailRight : PixelIcon.tailLeft)
                    .padding(.horizontal, 14)
                    .offset(y: -1)
            }
            .frame(maxWidth: 440, alignment: mine ? .trailing : .leading)
            if text.failed {
                Text("Not delivered")
                    .font(.pixelSmall)
            }
        }
        .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
    }
}
