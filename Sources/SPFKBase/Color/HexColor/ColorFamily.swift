// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-base

import Foundation

/// The color a display name names once its qualifier is dropped: Dark Red, Red and Pale Red are
/// all ``red``, and Dark Gray, Gray and Light Gray are all ``gray``.
///
/// Derived from the same rule as ``HexColor/colorDisplayName``, so the two always agree. Search
/// uses ``ColorName``, whose thresholds differ.
public enum ColorFamily: String, CaseIterable, Sendable {
    case black
    case white
    case gray
    case red
    case orange
    case yellow
    case green
    case cyan
    case blue
    case purple
    case pink

    /// The unqualified name ``HexColor/colorDisplayName`` ends with. Not localized.
    public var displayName: String {
        rawValue.capitalized
    }
}
