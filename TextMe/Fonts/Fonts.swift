import CoreText
import SwiftUI

enum Fonts {
    static func register() {
        guard let url = Bundle.main.url(forResource: "DepartureMono-Regular", withExtension: "otf") else { return }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }
}

extension Font {
    // Departure Mono is pixel-perfect at multiples of 11.
    static let pixelSmall = Font.custom("DepartureMono-Regular", fixedSize: 11)
    static let pixel = Font.custom("DepartureMono-Regular", fixedSize: 16.5)
    static let pixelLarge = Font.custom("DepartureMono-Regular", fixedSize: 22)
    static let pixelHuge = Font.custom("DepartureMono-Regular", fixedSize: 33)
}
