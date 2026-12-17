// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-base

import Foundation

/// Carries parse workers' progress to a ``ParseProgressAccess`` without a worker ever waiting on
/// the main actor.
///
/// ``yield(_:)`` keeps only the newest tick, and a tick older than one already delivered is
/// dropped, so the reported progress never goes backwards. Call ``finish()`` before
/// `parseProgressFinish()` so the last tick lands first.
public final class ParseProgressRelay: Sendable {
    private let continuation: AsyncStream<ParseProgressTick>.Continuation
    private let drain: Task<Void, Never>

    @MainActor
    public init(delivering progressAccess: (any ParseProgressAccess)?) {
        let (stream, continuation) = AsyncStream.makeStream(
            of: ParseProgressTick.self,
            bufferingPolicy: .bufferingNewest(1)
        )

        self.continuation = continuation

        drain = Task { @MainActor in
            var delivered = 0

            for await tick in stream where tick.completed > delivered {
                delivered = tick.completed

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
        continuation.yield(tick)
    }

    /// Ends the stream and returns once every tick still buffered has been delivered.
    @MainActor
    public func finish() async {
        continuation.finish()
        await drain.value
    }
}
