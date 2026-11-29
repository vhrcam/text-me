import SwiftUI

// The whole window is the phone: plastic body, printed logo, framed LCD screen.
struct PhoneView<Screen: View>: View {
    @ViewBuilder var screen: Screen

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                Capsule()
                    .fill(Palette.bezel)
                    .frame(width: 84, height: 6)
                Text("text me")
                    .font(.pixelLarge)
                    .tracking(5)
                    .foregroundStyle(Palette.print)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 84)

            LCDPanel { screen }
                .padding(.horizontal, 26)
                .padding(.bottom, 26)
        }
        .background(Palette.plastic)
    }
}

struct LCDPanel<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        let glass = RoundedRectangle(cornerRadius: 8, style: .continuous)
        content
            .foregroundStyle(Palette.ink)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .compositingGroup()
            .shadow(color: Palette.ghost, radius: 0, x: 1.5, y: 1.5)
            .background(Palette.screen)
            .overlay { PixelGrid().allowsHitTesting(false) }
            .overlay {
                // Soft inner shadow so the screen sits below the bezel.
                glass.strokeBorder(Palette.ink.opacity(0.28), lineWidth: 4)
                    .blur(radius: 4)
                    .allowsHitTesting(false)
            }
            .clipShape(glass)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.bezel))
    }
}

struct LoadingScreen: View {
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("Reading your texts")
                .font(.pixel)
            BlinkingCursor()
        }
    }
}
