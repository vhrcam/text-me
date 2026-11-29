import SwiftUI

@main
struct TextMeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        Fonts.register()
    }

    var body: some Scene {
        Window("text me", id: "main") {
            PhoneView {
                LoadingScreen()
            }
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

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        Snapshot.takeIfAsked()
        #endif
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
