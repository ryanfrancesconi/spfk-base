// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-base

import Foundation

// MARK: - Shorthand/convenience

extension Collection {
    /// Useful for messages to the user describing the array size.
    ///
    /// 12 coconut\(s)
    public var pluralString: String {
        count != 1 ? "s" : ""
    }
}
