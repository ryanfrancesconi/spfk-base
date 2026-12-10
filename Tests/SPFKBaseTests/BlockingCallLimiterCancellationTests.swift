// Copyright Ryan Francesconi. All Rights Reserved.

import Foundation
import os
import Testing

@testable import SPFKBase

/// A call admitted through a limiter that is cancelled while it waits for a slot never runs its body.
@Suite("BlockingCallLimiter cancellation")
struct BlockingCallLimiterCancellationTests {
    private final class Gate: Sendable {
        private struct State {
            var entered = false
            var released = false
            var ran = false
        }

        private let state = OSAllocatedUnfairLock(initialState: State())

        var entered: Bool { state.withLock { $0.entered } }
        var ran: Bool { state.withLock { $0.ran } }

        func hold() {
            state.withLock { $0.entered = true }
            while !state.withLock({ $0.released }) {
                Thread.sleep(forTimeInterval: 0.005)
            }
        }

        func release() { state.withLock { $0.released = true } }
        func markRan() { state.withLock { $0.ran = true } }
    }

    @Test func anAdmissionCancelledWhileQueuedNeverRunsItsBody() async throws {
        let limiter = BlockingCallLimiter(width: 1)
        let admission = BlockingCallAdmission.limiter(limiter)
        let gate = Gate()

        let holder = Task { await limiter.run { gate.hold() } }

        while !gate.entered {
            try await Task.sleep(for: .milliseconds(5))
        }

        let queued = Task { try await admission.admit { gate.markRan() } }

        try await Task.sleep(for: .milliseconds(50))
        queued.cancel()
        #expect(!gate.ran, "the queued body ran while the slot was still held")

        gate.release()
        await holder.value
        let outcome = await queued.result

        #expect(!gate.ran)
        #expect(throws: CancellationError.self) { try outcome.get() }
        // The cancelled waiter left no slot taken.
        #expect(try await admission.admit { true })
    }
}
