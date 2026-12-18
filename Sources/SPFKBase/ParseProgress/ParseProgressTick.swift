// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-base

import CoreGraphics
import Foundation

/// One parsed file, as a parse worker reports it to ``ParseProgressRelay``.
public struct ParseProgressTick: Sendable {
    public let filename: String

    /// Files this parse has completed, this one included.
    public let completed: Int

    public let progress: UnitInterval
    public let cgImage: CGImage?

    public init(filename: String, completed: Int, progress: UnitInterval, cgImage: CGImage?) {
        self.filename = filename
        self.completed = completed
        self.progress = progress
        self.cgImage = cgImage
    }
}
