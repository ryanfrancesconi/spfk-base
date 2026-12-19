// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-base

import Foundation

/// How a synchronous framework call that blocks its thread on other threads' work is kept from
/// occupying every cooperative thread.
public enum BlockingCallAdmission: Sendable {
    /// Takes a ``BlockingCallLimiter/shared`` slot, queueing behind other blocking calls. For
    /// throughput work.
    case limited

    /// Runs on a thread of its own, so it never queues and nothing bounds it. For a call that must
    /// not wait behind other work, such as a playback feed.
    case ownThread

    /// Takes a slot of the given limiter. For background work held to fewer slots than on-screen
    /// work gets; a limiter built `within: .shared` also counts against the hard bound.
    case limiter(BlockingCallLimiter)

    /// The limiter this admission takes a slot of; nil for `.ownThread`.
    var limiter: BlockingCallLimiter? {
        switch self {
        case .limited: .shared
        case let .limiter(limiter): limiter
        case .ownThread: nil
        }
    }

    /// Runs `body` under this admission while the caller suspends. A call cancelled while it waits for
    /// a limiter's slot throws `CancellationError` without running `body`.
    public func admit<T: Sendable>(_ body: @Sendable () throws -> T) async throws -> T {
        switch self {
        case .limited:
            try await BlockingCallLimiter.shared.runUnlessCancelled { try body() }

        case let .limiter(limiter):
            try await limiter.runUnlessCancelled { try body() }

        case .ownThread:
            try await OwnThreadCall.perform { try body() }
        }
    }
}
