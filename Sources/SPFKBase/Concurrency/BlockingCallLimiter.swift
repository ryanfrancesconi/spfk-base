// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-base

import Foundation

/// Admits a bounded number of blocking framework calls at once, process-wide.
///
/// For a synchronous framework call that blocks its thread on work needing a cooperative thread of its
/// own: with every cooperative thread held in such calls, none can finish. Every such call counts against
/// `shared`, since a count per call site does not bound the sum; a limiter of a caller's own is built
/// `within: .shared`. This is the hard bound; a batch's own width is a throughput setting and may be lower.
///
/// Measured on 10 active cores: RAW thumbnail decodes holding all ten cooperative threads at once still
/// finished. Develop, Vision and encode calls at that occupancy are unmeasured.
public actor BlockingCallLimiter {
    public static let shared = BlockingCallLimiter(width: max(1, ProcessInfo.processInfo.activeProcessorCount - 2))

    private struct Waiter {
        let id: UUID
        let continuation: CheckedContinuation<Bool, Never>
    }

    public nonisolated let width: Int
    private nonisolated let parent: BlockingCallLimiter?
    private var running = 0
    private var waiters: [Waiter] = []

    /// - Parameter parent: a limiter each call also takes a slot of, its own slot first, so the calls
    ///   count against `parent`'s bound and wait in its queue without holding one of its slots.
    public init(width: Int, within parent: BlockingCallLimiter? = nil) {
        self.width = max(1, width)
        self.parent = parent
    }

    /// Runs `body` on the caller's isolation once a slot is free. `body` is synchronous, so it cannot wait
    /// on a second slot while holding one. Never call it from the main actor: `body` would block it.
    ///
    /// Waiting ignores cancellation, so `body` runs once a slot frees. ``BlockingCallAdmission/admit(_:)``
    /// skips the body of a call cancelled while it waits.
    public nonisolated(nonsending) func run<T>(_ body: () throws -> T) async rethrows -> T {
        _ = await acquire(cancellable: false)
        _ = await parent?.acquire(cancellable: false)
        return try await runHolding(body)
    }

    /// ``run(_:)``, except that a task cancelled before it has a slot throws `CancellationError` without
    /// running `body`.
    nonisolated(nonsending) func runUnlessCancelled<T>(_ body: () throws -> T) async throws -> T {
        guard await acquire(cancellable: true) else { throw CancellationError() }

        if let parent, await !parent.acquire(cancellable: true) {
            await release()
            throw CancellationError()
        }

        return try await runHolding(body)
    }

    private nonisolated(nonsending) func runHolding<T>(_ body: () throws -> T) async rethrows -> T {
        do {
            let result = try body()
            await releaseWithParent()
            return result
        } catch {
            await releaseWithParent()
            throw error
        }
    }

    private nonisolated(nonsending) func releaseWithParent() async {
        await parent?.release()
        await release()
    }

    /// False when `cancellable` and the task was cancelled before it resumed holding a slot.
    private func acquire(cancellable: Bool) async -> Bool {
        if cancellable, Task.isCancelled { return false }

        guard running >= width else {
            running += 1
            return true
        }

        let id = UUID()

        guard cancellable else {
            return await withCheckedContinuation { waiters.append(Waiter(id: id, continuation: $0)) }
        }

        let handedSlot = await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                guard !Task.isCancelled else { return continuation.resume(returning: false) }
                waiters.append(Waiter(id: id, continuation: continuation))
            }
        } onCancel: {
            Task { await self.cancelWaiter(id) }
        }

        // A release can hand the slot over before `cancelWaiter` reaches the actor.
        guard handedSlot, !Task.isCancelled else {
            if handedSlot { release() }
            return false
        }
        return true
    }

    private func cancelWaiter(_ id: UUID) {
        guard let index = waiters.firstIndex(where: { $0.id == id }) else { return }
        waiters.remove(at: index).continuation.resume(returning: false)
    }

    /// Hands the slot straight to the oldest waiter, so `running` counts it without a gap.
    private func release() {
        if waiters.isEmpty {
            running -= 1
        } else {
            waiters.removeFirst().continuation.resume(returning: true)
        }
    }
}
