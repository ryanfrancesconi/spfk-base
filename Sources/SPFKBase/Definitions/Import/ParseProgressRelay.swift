// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-base

import Foundation
import os

/// Carries parse workers' progress to a ``ParseProgressAccess`` without a worker ever waiting on
/// the main actor.
///
/// The stream buffers only the newest tick, and ``yield(_:)`` drops any tick not past the highest
/// already accepted, so a late lower tick can neither replace a higher one nor move progress
/// backwards. Call ``finish()`` before `parseProgressFinish()` so the last tick lands first.
public final class ParseProgressRelay: Sendable {
    private let continuation: AsyncStream<ParseProgressTick>.Continuation
    private let drain: Task<Void, Never>
    private let highestAccepted = OSAllocatedUnfairLock(initialState: 0)

    @MainActor
    public init(delivering progressAccess: (any ParseProgressAccess)?) {
        let (stream, continuation) = AsyncStream.makeStream(
            of: ParseProgressTick.self,
            bufferingPolicy: .bufferingNewest(1)
        )

        self.continuation = continuation

        drain = Task { @MainActor in
            for await tick in stream {
                progressAccess?.parseProgressUpdate(
                    filename: tick.filename,
                    completed: tick.completed,
                    progress: tick.progress,
                    cgImage: tick.cgImage
                )
            }
        }
    }

    public func yield(_ tick: ParseProgressTick) {
        highestAccepted.withLock { highest in
            guard tick.completed > highest else { return }
            highest = tick.completed
            continuation.yield(tick)
        }
    }

    /// Ends the stream and returns once every tick still buffered has been delivered.
    @MainActor
    public func finish() async {
        continuation.finish()
        await drain.value
    }
}
