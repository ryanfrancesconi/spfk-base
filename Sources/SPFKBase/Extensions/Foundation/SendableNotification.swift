// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-base

import Foundation

/// `@unchecked Sendable` as a single-owner handoff: each wrapped notification goes to exactly one consumer.
public struct SendableNotification: @unchecked Sendable {
    public let notification: Notification?

    public init(_ notification: Notification?) {
        self.notification = notification
    }
}
