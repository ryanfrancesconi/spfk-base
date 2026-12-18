// Copyright Ryan Francesconi. All Rights Reserved.

import Foundation
import Testing

@testable import SPFKBase

@Suite
struct ColorFamilyTests {
    @Test func grayQualifiersShareOneFamily() {
        let shades = [
            HexColor(hue: 0, saturation: 0, brightness: 0.3),
            HexColor(hue: 0, saturation: 0, brightness: 0.5),
            HexColor(hue: 0, saturation: 0, brightness: 0.75),
        ]

        #expect(shades.map(\.colorDisplayName) == ["Dark Gray", "Gray", "Light Gray"])
        #expect(shades.map(\.colorFamily) == [.gray, .gray, .gray])
    }

    @Test func qualifiedHuesKeepTheirFamily() {
        let darkRed = HexColor(hue: 5, saturation: 0.8, brightness: 0.4)
        let paleBlue = HexColor(hue: 215, saturation: 0.25, brightness: 0.95)

        #expect(darkRed.colorDisplayName == "Dark Red")
        #expect(darkRed.colorFamily == .red)
        #expect(paleBlue.colorDisplayName == "Pale Blue")
        #expect(paleBlue.colorFamily == .blue)
    }

    @Test func familyIsTheDisplayNameWithoutItsQualifier() {
        for color in Self.sweep {
            let unqualified = color.colorDisplayName.split(separator: " ").last.map(String.init)
            #expect(unqualified == color.colorFamily.displayName, "\(color.stringValue)")
        }
    }

    @Test func displayNameIsUnchanged() {
        for color in Self.sweep {
            #expect(color.colorDisplayName == Self.oracleDisplayName(color), "\(color.stringValue)")
        }
    }

    // MARK: - Fixtures

    /// Hues every 5 degrees, saturations and brightnesses every 0.05.
    static let sweep: [HexColor] = {
        var colors: [HexColor] = []

        for hue in stride(from: 0.0, to: 360, by: 5) {
            for s in 0 ... 20 {
                for b in 0 ... 20 {
                    colors.append(HexColor(hue: hue, saturation: Double(s) / 20, brightness: Double(b) / 20))
                }
            }
        }

        return colors
    }()

    /// `colorDisplayName` as it was before the family was factored out of it.
    static func oracleDisplayName(_ color: HexColor) -> String {
        let (h, s, b) = color.hsb

        if b < 0.05 { return "Black" }
        if s < 0.1, b > 0.85 { return "White" }
        if s < 0.15 {
            if b < 0.4 { return "Dark Gray" }
            if b < 0.65 { return "Gray" }
            return "Light Gray"
        }

        let bluePurpleBoundary: CGFloat = s < 0.5 ? 235 : 245

        let hueName: String =
            switch h {
            case 0 ..< 15: "Red"
            case 15 ..< 45: "Orange"
            case 45 ..< 70: "Yellow"
            case 70 ..< 160: "Green"
            case 160 ..< 195: "Cyan"
            case 195 ..< bluePurpleBoundary: "Blue"
            case bluePurpleBoundary ..< 290: "Purple"
            case 290 ..< 345: "Pink"
            default: "Red"
            }

        if b < 0.6 {
            return "Dark \(hueName)"
        } else if s < 0.35, b > 0.7 {
            return "Pale \(hueName)"
        } else if b > 0.8, s > 0.15, s < 0.65 {
            return "Light \(hueName)"
        }

        return hueName
    }
}
