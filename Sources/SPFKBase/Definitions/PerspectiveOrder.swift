// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-base

import Foundation

/// Which of a perspective correction's two rotations applies last, in the space its angles are in.
/// It matters only when both angles are set.
public enum PerspectiveOrder: String, Codable, Sendable, CaseIterable {
    /// The horizontal rotation, then the vertical: Photos' order for its sliders as shown.
    case verticalLast
    /// The vertical rotation, then the horizontal: what ``verticalLast`` becomes under a quarter turn.
    case horizontalLast

    /// The other order.
    public var flipped: PerspectiveOrder {
        self == .verticalLast ? .horizontalLast : .verticalLast
    }
}
