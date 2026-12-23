// Copyright Ryan Francesconi. All Rights Reserved.

import Foundation
import os
import Testing

@testable import SPFKBase

/// A limiter built within a parent takes a slot of each, so its calls count against the parent's bound.
@Suite("BlockingCallLimiter within a parent")
struct BlockingCallLimiterParentTests {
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

    private final class Occupancy: Sendable {
        private struct State {
            var parent = 0
            var child = 0
            var parentPeak = 0
            var childPeak = 0
        }

        private let state = OSAllocatedUnfairLock(initialState: State())

        var parentPeak: Int { state.withLock { $0.parentPeak } }
        var childPeak: Int { state.withLock { $0.childPeak } }

        func enter(isChild: Bool) {
            state.withLock {
                $0.parent += 1
                $0.parentPeak = max($0.parentPeak, $0.parent)
                if isChild {
                    $0.child += 1
                    $0.childPeak = max($0.childPeak, $0.child)
                }
            }
        }

        func leave(isChild: Bool) {
            state.withLock {
                $0.parent -= 1
                if isChild { $0.child -= 1 }
            }
        }
    }

    private func waitUntilEntered(_ gate: Gate) async throws {
        while !gate.entered {
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    @Test func aChildCallWaitsForAParentSlot() async throws {
        let parent = BlockingCallLimiter(width: 1)
        let child = BlockingCallLimiter(width: 1, within: parent)
        let gate = Gate()

        let holder = Task { await parent.run { gate.hold() } }
        try await waitUntilEntered(gate)

        let queued = Task { await child.run { gate.markRan() } }

        let blockedWindow: Duration = .milliseconds(50)
        try await Task.sleep(for: blockedWindow)
        #expect(!gate.ran, "the child ran while the parent's only slot was held")

        gate.release()
        await holder.value
        await queued.value

        #expect(gate.ran)
        // Both slots came back.
        #expect(await child.run { true })
        #expect(await parent.run { true })
    }

    @Test func childAndParentCallsTogetherStayWithinBothWidths() async {
        let parent = BlockingCallLimiter(width: 3)
        let child = BlockingCallLimiter(width: 2, within: parent)
        let occupancy = Occupancy()

        await withTaskGroup(of: Void.self) { group in
            for index in 0 ..< 16 {
                let isChild = index.isMultiple(of: 2)
                let limiter = isChild ? child : parent
                group.addTask {
                    await limiter.run {
                        occupancy.enter(isChild: isChild)
                        Thread.sleep(forTimeInterval: 0.01)
                        occupancy.leave(isChild: isChild)
                    }
                }
            }
        }

        #expect(occupancy.parentPeak <= 3)
        #expect(occupancy.childPeak <= 2)
    }

    /// Cancelled holding the child's slot while it waits for the parent's: neither slot stays taken.
    @Test func anAdmissionCancelledWaitingForTheParentReleasesBothSlots() async throws {
        let parent = BlockingCallLimiter(width: 1)
        let child = BlockingCallLimiter(width: 1, within: parent)
        let admission = BlockingCallAdmission.limiter(child)
        let gate = Gate()

        let holder = Task { await parent.run { gate.hold() } }
        try await waitUntilEntered(gate)

        let queued = Task { try await admission.admit { gate.markRan() } }

        try await Task.sleep(for: .milliseconds(50))
        queued.cancel()
        let outcome = await queued.result

        #expect(throws: CancellationError.self) { try outcome.get() }
        #expect(!gate.ran)

        gate.release()
        await holder.value

        #expect(try await admission.admit { true })
        #expect(await parent.run { true })
    }

    @Test func aThrowingChildBodyReleasesBothSlots() async {
        let parent = BlockingCallLimiter(width: 1)
        let child = BlockingCallLimiter(width: 1, within: parent)
        struct Failure: Error {}

        await #expect(throws: Failure.self) {
            try await child.run { throw Failure() }
        }

        #expect(await child.run { true })
        #expect(await parent.run { true })
    }
}
