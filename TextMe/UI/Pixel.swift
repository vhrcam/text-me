import SwiftUI

// A rectangle with stair-step corners, like boxes drawn on an old phone screen.
struct PixelRect: InsettableShape {
    var unit: CGFloat = 2
    var steps: Int = 1
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        let s = unit
        let n = CGFloat(steps)
        var p = Path()
        var point = CGPoint(x: r.minX + n * s, y: r.minY)
        p.move(to: point)

        func line(_ dx: CGFloat, _ dy: CGFloat) {
            point.x += dx
            point.y += dy
            p.addLine(to: point)
        }

        line(r.width - 2 * n * s, 0)
        for _ in 0..<steps { line(0, s); line(s, 0) }
        line(0, r.height - 2 * n * s)
        for _ in 0..<steps { line(-s, 0); line(0, s) }
        line(-(r.width - 2 * n * s), 0)
        for _ in 0..<steps { line(0, -s); line(-s, 0) }
        line(0, -(r.height - 2 * n * s))
        for _ in 0..<steps { line(s, 0); line(0, -s) }
        p.closeSubpath()
        return p
    }

    func inset(by amount: CGFloat) -> PixelRect {
        var copy = self
        copy.inset += amount
        return copy
    }
}

// Draws a tiny bitmap ("#" = lit pixel) in the current foreground color.
struct PixelIcon: View {
    let rows: [String]
    var unit: CGFloat = 2

    var body: some View {
        let width = CGFloat(rows.map(\.count).max() ?? 0) * unit
        Canvas { context, _ in
            for (y, row) in rows.enumerated() {
                for (x, pixel) in row.enumerated() where pixel == "#" {
                    let square = CGRect(x: CGFloat(x) * unit, y: CGFloat(y) * unit, width: unit, height: unit)
                    context.fill(Path(square), with: .foreground)
                }
            }
        }
        .frame(width: width, height: CGFloat(rows.count) * unit)
    }

    static let signal = PixelIcon(rows: [
        "........#",
        "......#.#",
        "....#.#.#",
        "..#.#.#.#",
        "#.#.#.#.#",
    ])

    static let envelope = PixelIcon(rows: [
        "###########",
        "##.......##",
        "#.#.....#.#",
        "#..#...#..#",
        "#...#.#...#",
        "#....#....#",
        "#.........#",
        "###########",
    ])

    static let check = PixelIcon(rows: [
        "..........#",
        ".........##",
        "#.......##.",
        "##.....##..",
        ".##...##...",
        "..##.##....",
        "...###.....",
        "....#......",
    ])

    static let alert = PixelIcon(rows: [
        ".....#.....",
        "....###....",
        "....#.#....",
        "...##.##...",
        "...##.##...",
        "..#######..",
        ".####.####.",
        "###########",
    ])

    static let lock = PixelIcon(rows: [
        "...#####...",
        "..##...##..",
        "..#.....#..",
        "..#.....#..",
        "###########",
        "###########",
        "#####.#####",
        "#####.#####",
        "###########",
        "###########",
    ], unit: 4)

    static let tailLeft = PixelIcon(rows: ["####", "###.", "##..", "#..."])
    static let tailRight = PixelIcon(rows: ["####", ".###", "..##", "...#"])
}

struct PixelRule: View {
    var vertical = false

    var body: some View {
        Rectangle()
            .fill(Palette.ink)
            .frame(width: vertical ? 2 : nil, height: vertical ? nil : 2)
    }
}

// Faint lines that make the screen read as a grid of LCD pixels.
struct PixelGrid: View {
    var body: some View {
        Canvas { context, size in
            var lines = Path()
            for x in stride(from: 0, through: size.width, by: 3) {
                lines.addRect(CGRect(x: x, y: 0, width: 0.5, height: size.height))
            }
            for y in stride(from: 0, through: size.height, by: 3) {
                lines.addRect(CGRect(x: 0, y: y, width: size.width, height: 0.5))
            }
            context.fill(lines, with: .color(Palette.ink.opacity(0.045)))
        }
    }
}

// Blinking block cursor, like waiting on an old phone.
struct BlinkingCursor: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.55)) { timeline in
            let on = Int(timeline.date.timeIntervalSinceReferenceDate / 0.55) % 2 == 0
            Rectangle()
                .frame(width: 9, height: 15)
                .opacity(on ? 1 : 0)
        }
    }
}

struct LCDButtonStyle: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let filled = primary != configuration.isPressed
        configuration.label
            .font(.pixel)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .foregroundStyle(filled ? Palette.screen : Palette.ink)
            .background(PixelRect(steps: 2).fill(filled ? Palette.ink : Palette.screen))
            .overlay(PixelRect(steps: 2).strokeBorder(Palette.ink, lineWidth: 2))
            .opacity(isEnabled ? 1 : 0.35)
            .contentShape(Rectangle())
    }
}
