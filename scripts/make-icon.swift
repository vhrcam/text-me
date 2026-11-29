// Draws the app icon: a 32x32 pixel LCD with a speech bubble that says STOP.
// Run from the project folder: swift scripts/make-icon.swift
import AppKit

let screen = NSColor(srgbRed: 0.776, green: 0.835, blue: 0.639, alpha: 1)
let ink = NSColor(srgbRed: 0.125, green: 0.173, blue: 0.110, alpha: 1)
let plastic = NSColor(srgbRed: 0.157, green: 0.165, blue: 0.180, alpha: 1)
let bezel = NSColor(srgbRed: 0.082, green: 0.086, blue: 0.094, alpha: 1)

// P plastic, B bezel, L screen, I ink
var map = Array(repeating: Array(repeating: Character("P"), count: 32), count: 32)

func box(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ c: Character) {
    for y in y0...y1 {
        for x in x0...x1 where !((x == x0 || x == x1) && (y == y0 || y == y1)) { map[y][x] = c }
    }
}

box(2, 2, 29, 29, "B")
box(3, 3, 28, 28, "L")
box(7, 9, 25, 19, "I")
for (x, y) in [(9, 20), (10, 20), (11, 20), (9, 21), (10, 21), (9, 22)] { map[y][x] = "I" }

let letters: [[String]] = [
    ["###", "#..", "###", "..#", "###"],  // S
    ["###", ".#.", ".#.", ".#.", ".#."],  // T
    ["###", "#.#", "#.#", "#.#", "###"],  // O
    ["###", "#.#", "###", "#..", "#.."],  // P
]
for (i, letter) in letters.enumerated() {
    for (row, line) in letter.enumerated() {
        for (col, pixel) in line.enumerated() where pixel == "#" { map[12 + row][9 + i * 4 + col] = "L" }
    }
}

func render(_ size: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let u = CGFloat(size) / 32
    func rect(_ x: Int, _ y: Int, dx: CGFloat = 0, dy: CGFloat = 0) -> NSRect {
        NSRect(x: CGFloat(x) * u + dx, y: CGFloat(31 - y) * u - dy, width: u, height: u)
    }
    let colors: [Character: NSColor] = ["P": plastic, "B": bezel, "L": screen, "I": ink]
    for y in 0..<32 { for x in 0..<32 { colors[map[y][x]]!.setFill(); rect(x, y).fill() } }

    if u >= 8 {
        // LCD ghosting: a faint copy of the dark pixels, shifted down and right.
        ink.withAlphaComponent(0.14).setFill()
        for y in 0..<32 { for x in 0..<32 where map[y][x] == "I" {
            let ghost = rect(x, y, dx: u * 0.14, dy: u * 0.14)
            if (x + 1 < 32 && map[y][x + 1] == "L") || (y + 1 < 32 && map[y + 1][x] == "L") { ghost.fill(using: .sourceOver) }
        } }
        for y in 0..<32 { for x in 0..<32 where map[y][x] == "I" { ink.setFill(); rect(x, y).fill() } }
        for (i, letter) in letters.enumerated() {
            for (row, line) in letter.enumerated() {
                for (col, pixel) in line.enumerated() where pixel == "#" { screen.setFill(); rect(9 + i * 4 + col, 12 + row).fill() }
            }
        }
        // Faint pixel grid over the screen.
        ink.withAlphaComponent(0.06).setFill()
        let line = max(u * 0.06, 1)
        for i in 3...29 {
            NSRect(x: CGFloat(i) * u, y: 3 * u, width: line, height: 26 * u).fill(using: .sourceOver)
            NSRect(x: 3 * u, y: CGFloat(32 - i) * u, width: 26 * u, height: line).fill(using: .sourceOver)
        }
    }
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let folder = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "TextMe/Assets.xcassets/AppIcon.appiconset"
for (name, size) in [("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64), ("128x128", 128), ("128x128@2x", 256),
                     ("256x256", 256), ("256x256@2x", 512), ("512x512", 512), ("512x512@2x", 1024)] {
    let data = render(size).representation(using: .png, properties: [:])!
    try! data.write(to: URL(fileURLWithPath: "\(folder)/icon_\(name).png"))
}
print("icons written to \(folder)")
