import SwiftUI

@main
struct TextMeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel()

    init() {
        Fonts.register()
    }

    var body: some Scene {
        Window("text me", id: "main") {
            PhoneView {
                Screen()
            }
            .environment(model)
            .task { await model.start() }
            .frame(minWidth: 940, minHeight: 640)
            .ignoresSafeArea()
            .containerBackground(Palette.plastic, for: .window)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .windowBackgroundDragBehavior(.enabled)
        .defaultSize(width: 1060, height: 720)
    }
}

struct Screen: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        switch model.phase {
        case .loading:
            LoadingScreen()
        case .ready:
            InboxScreen()
        case .needsAccess:
            Text("text me needs Full Disk Access to read your texts.")
                .font(.pixel)
        case .noTexts:
            Text("No texts on this Mac yet.")
                .font(.pixel)
        case .broken(let message):
            Text("Couldn't read your texts: \(message)")
                .font(.pixel)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        Snapshot.takeIfAsked()
        #endif
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
