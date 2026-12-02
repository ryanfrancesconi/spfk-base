// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-base

import Foundation

/// Broad color region names derived from HSB values. Used for search indexing
/// so users can find files by typing color names like "red" or "blue".
public enum ColorName: String, CaseIterable, Sendable {
    case red
    case orange
    case yellow
    case green
    case cyan
    case blue
    case purple
    case pink
    case brown
    case white
    case gray
    case black

    /// Initialize from HSB components. Hue is 0...360, saturation and brightness are 0...1.
    public init(hue: CGFloat, saturation: CGFloat, brightness: CGFloat) {
        // Very dark colors
        if brightness < 0.15 {
            self = .black
            return
        }

        // Very light, desaturated colors
        if saturation < 0.1, brightness > 0.85 {
            self = .white
            return
        }

        // Desaturated colors
        if saturation < 0.15 {
            self = .gray
            return
        }

        // Brown: low-to-medium brightness in the orange-yellow hue range
        if saturation > 0.2, brightness < 0.55, hue < 45 || hue >= 345 {
            self = .brown
            return
        }

        // Chromatic: bucket by hue
        switch hue {
        case 0 ..< 15: self = .red
        case 15 ..< 45: self = .orange
        case 45 ..< 70: self = .yellow
        case 70 ..< 160: self = .green
        case 160 ..< 195: self = .cyan
        case 195 ..< 245: self = .blue
        case 245 ..< 290: self = .purple
        case 290 ..< 345: self = .pink
        default: self = .red // 345-360 wraps back to red
        }
    }
}

extension HexColor {
    /// A human-readable color region name derived from this color's HSB values.
    /// Suitable for search indexing - e.g. "red", "blue", "gray".
    public var colorName: ColorName {
        let (h, s, b) = hsb
        return ColorName(hue: h, saturation: s, brightness: b)
    }

    /// A display-friendly color name with lightness/saturation qualifiers.
    ///
    /// Returns strings like "Dark Red", "Light Blue", "Pale Green", or just "Red"
    /// for mid-range colors. Achromatic colors (black, white, gray) are returned
    /// without qualifiers since their names already imply lightness.
    public var colorDisplayName: String {
        let (family, qualifier) = displayClassification

        guard let qualifier else { return family.displayName }
        return "\(qualifier) \(family.displayName)"
    }

    /// The family ``colorDisplayName`` names, without its qualifier.
    public var colorFamily: ColorFamily {
        displayClassification.family
    }

    /// The one rule behind both ``colorDisplayName`` and ``colorFamily``.
    private var displayClassification: (family: ColorFamily, qualifier: String?) {
        let (h, s, b) = hsb

        // Achromatic - black and white take no qualifier, the name itself implies lightness
        if b < 0.05 { return (.black, nil) }
        if s < 0.1, b > 0.85 { return (.white, nil) }
        if s < 0.15 {
            if b < 0.4 { return (.gray, "Dark") }
            if b < 0.65 { return (.gray, nil) }
            return (.gray, "Light")
        }

        // For chromatic colors, derive the hue name directly so that
        // dark warm colors (which colorName classifies as "brown") get
        // proper qualifiers like "Dark Red" instead of just "Brown".
        //
        // The blue/purple boundary is saturation-dependent: at hue ~240,
        // desaturated colors (lavender, periwinkle) read as purple while
        // saturated colors read as blue.
        let bluePurpleBoundary: CGFloat = s < 0.5 ? 235 : 245

        let family: ColorFamily =
            switch h {
            case 0 ..< 15: .red
            case 15 ..< 45: .orange
            case 45 ..< 70: .yellow
            case 70 ..< 160: .green
            case 160 ..< 195: .cyan
            case 195 ..< bluePurpleBoundary: .blue
            case bluePurpleBoundary ..< 290: .purple
            case 290 ..< 345: .pink
            default: .red // 345-360 wraps back to red
            }

        if b < 0.6 {
            return (family, "Dark")
        } else if s < 0.35, b > 0.7 {
            return (family, "Pale")
        } else if b > 0.8, s > 0.15, s < 0.65 {
            return (family, "Light")
        }

        return (family, nil)
    }
}
