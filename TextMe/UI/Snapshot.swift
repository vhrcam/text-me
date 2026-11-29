#if DEBUG
import AppKit

// Debug helper: launch with `-snapshot /path/to/file.png` to save the window as a PNG and quit.
// Used with `-demo YES` to check the look without real texts.
@MainActor
enum Snapshot {
    static func takeIfAsked() {
        guard let path = UserDefaults.standard.string(forKey: "snapshot") else { return }
        let delay = max(UserDefaults.standard.double(forKey: "snapshotDelay"), 2)
        Task { @MainActor in
            // If another copy of the app is open, this one's window can start hidden.
            try? await Task.sleep(for: .seconds(0.5))
            let window = NSApp.windows.max { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }
            window?.orderFrontRegardless()
            try? await Task.sleep(for: .seconds(delay))
            guard let view = window?.contentView,
                  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(1) }
            view.cacheDisplay(in: view.bounds, to: rep)
            let image = NSImage(size: view.bounds.size)
            image.addRepresentation(rep)
            // Saved at 1x to keep the file small.
            let small = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(view.bounds.width), pixelsHigh: Int(view.bounds.height),
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: small)
            image.draw(in: NSRect(origin: .zero, size: view.bounds.size))
            NSGraphicsContext.restoreGraphicsState()
            let scale = UserDefaults.standard.bool(forKey: "snapshot2x")
            try? (scale ? rep : small).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
            exit(0)
        }
    }
}
#endif
