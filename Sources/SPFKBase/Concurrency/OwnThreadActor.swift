// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-base

import Foundation

/// An actor whose isolation is a thread of its own, so a blocking call it makes holds that thread
/// and never a cooperative one. For an actor owning a non-Sendable framework resource.
public protocol OwnThreadActor: Actor {
    /// Stored as a `let`: the actor's thread for its whole life.
    nonisolated var ownThread: OwnThreadExecutor { get }
}

extension OwnThreadActor {
    public nonisolated var unownedExecutor: UnownedSerialExecutor {
        ownThread.asUnownedSerialExecutor()
    }

    /// Runs `body` on this actor's thread under `admission`: `.limited` and `.limiter` wait for a slot,
    /// `.ownThread` takes none and runs at once.
    ///
    /// Waiting ignores cancellation, as ``BlockingCallLimiter/run(_:)`` does, unlike
    /// ``BlockingCallAdmission/admit(_:)``; `body` runs in the calling task and sees its cancellation.
    public func admitted<T, E: Error>(
        _ admission: BlockingCallAdmission = .limited,
        _ body: () throws(E) -> T
    ) async throws(E) -> T {
        guard let limiter = admission.limiter else { return try body() }

        await limiter.acquireWithParent()

        do {
            let result = try body()
            await limiter.releaseWithParent()
            return result
        } catch {
            await limiter.releaseWithParent()
            throw error
        }
    }
}
