// Copyright Ryan Francesconi. All Rights Reserved.

import Foundation
import os
import Testing

@testable import SPFKBase

@Suite("BlockingCallLimiter")
struct BlockingCallLimiterTests {
    private final class Occupancy: Sendable {
        private struct State {
            var current = 0
            var peak = 0
        }

        private let state = OSAllocatedUnfairLock(initialState: State())

        var peak: Int { state.withLock { $0.peak } }

        func enter() {
            state.withLock { state in
                state.current += 1
                state.peak = max(state.peak, state.current)
            }
        }

        func leave() { state.withLock { $0.current -= 1 } }
    }

    /// A body that holds its slot until the test lets it go.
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

    /// Lets callers through once `count` have arrived, or reports false at the deadline.
    private final class Barrier: Sendable {
        private let arrived = OSAllocatedUnfairLock(initialState: 0)
        private let count: Int

        init(count: Int) { self.count = count }

        func arriveAndWait(timeout: TimeInterval) -> Bool {
            arrived.withLock { $0 += 1 }
            return BlockingCallLimiterTests.poll(timeout: timeout) { self.arrived.withLock { $0 >= self.count } }
        }
    }

    private final class Flag: Sendable {
        private let state = OSAllocatedUnfairLock(initialState: false)
        var isSet: Bool { state.withLock { $0 } }
        func set() { state.withLock { $0 = true } }
    }

    /// Blocks its thread until `condition` holds; false at the deadline.
    fileprivate static func poll(timeout: TimeInterval, until condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() {
            guard Date() < deadline else { return false }
            Thread.sleep(forTimeInterval: 0.005)
        }
        return true
    }

    @Test func noMoreThanTheWidthRunAtOnce() async {
        let limiter = BlockingCallLimiter(width: 2)
        let occupancy = Occupancy()

        await withTaskGroup(of: Void.self) { group in
            for _ in 0 ..< 8 {
                group.addTask {
                    await limiter.run {
                        occupancy.enter()
                        Thread.sleep(forTimeInterval: 0.02)
                        occupancy.leave()
                    }
                }
            }
        }

        #expect(occupancy.peak == 2)
    }

    @Test func aThrowingBodyReleasesItsSlot() async {
        let limiter = BlockingCallLimiter(width: 1)
        struct Failure: Error {}

        await #expect(throws: Failure.self) {
            try await limiter.run { throw Failure() }
        }

        #expect(await limiter.run { true })
    }

    /// A task cancelled while queued for a slot gets one, and a body checking on entry throws there.
    @Test func aBodyCheckingCancellationThrowsForATaskCancelledWhileQueued() async throws {
        let limiter = BlockingCallLimiter(width: 1)
        let gate = Gate()

        let holder = Task { await limiter.run { gate.hold() } }

        while !gate.entered {
            try await Task.sleep(for: .milliseconds(5))
        }

        let queued = Task {
            try await limiter.run {
                try Task.checkCancellation()
                gate.markRan()
            }
        }

        try await Task.sleep(for: .milliseconds(50))
        queued.cancel()
        gate.release()
        await holder.value

        await #expect(throws: CancellationError.self) { try await queued.value }
        #expect(!gate.ran)
        #expect(await limiter.run { true })
    }

    /// Bodies holding every slot leave cooperative threads free: each starts a task that still runs
    /// while the rest of the pool is held by blocking work outside the limiter.
    @Test func admittedBodiesHoldingEverySlotLeaveThePoolFree() async throws {
        let width = BlockingCallLimiter.shared.width
        let limiter = BlockingCallLimiter(width: width)
        let outsiders = max(0, ProcessInfo.processInfo.activeProcessorCount - width)
        let gate = Gate()
        let outsidersEntered = OSAllocatedUnfairLock(initialState: 0)
        defer { gate.release() }

        for _ in 0 ..< outsiders {
            Task.detached {
                outsidersEntered.withLock { $0 += 1 }
                gate.hold()
            }
        }

        while outsidersEntered.withLock({ $0 }) < outsiders {
            try await Task.sleep(for: .milliseconds(5))
        }

        let barrier = Barrier(count: width)

        let finished = await withTaskGroup(of: Bool.self) { group in
            for _ in 0 ..< width {
                group.addTask {
                    await limiter.run {
                        guard barrier.arriveAndWait(timeout: 5) else { return false }
                        let ran = Flag()
                        Task.detached { ran.set() }
                        return Self.poll(timeout: 5) { ran.isSet }
                    }
                }
            }
            return await group.reduce(0) { $0 + ($1 ? 1 : 0) }
        }

        #expect(finished == width, "a task started inside an admitted body never ran")
    }

    // MARK: - BlockingCallAdmission

    /// Past the limiter's width, which only bodies that take no slot can exceed.
    @Test func ownThreadBodiesAllRunAtOnce() async throws {
        let count = BlockingCallLimiter.shared.width + 4
        let occupancy = Occupancy()
        let gate = Gate()

        try await withThrowingTaskGroup(of: Void.self) { group in
            for _ in 0 ..< count {
                group.addTask {
                    try await BlockingCallAdmission.ownThread.admit {
                        occupancy.enter()
                        gate.hold()
                        occupancy.leave()
                    }
                }
            }

            while occupancy.peak < count {
                try await Task.sleep(for: .milliseconds(5))
            }

            gate.release()
            try await group.waitForAll()
        }

        #expect(occupancy.peak == count)
    }

    @Test func anOwnThreadBodyRethrowsAndReturns() async throws {
        struct Failure: Error {}

        await #expect(throws: Failure.self) {
            try await BlockingCallAdmission.ownThread.admit { throw Failure() }
        }

        #expect(try await BlockingCallAdmission.ownThread.admit { 7 } == 7)
    }

    @Test func limitedBodiesStayWithinTheSharedWidth() async throws {
        let width = BlockingCallLimiter.shared.width
        let occupancy = Occupancy()

        try await withThrowingTaskGroup(of: Void.self) { group in
            for _ in 0 ..< width + 4 {
                group.addTask {
                    try await BlockingCallAdmission.limited.admit {
                        occupancy.enter()
                        Thread.sleep(forTimeInterval: 0.02)
                        occupancy.leave()
                    }
                }
            }

            try await group.waitForAll()
        }

        #expect(occupancy.peak <= width)
    }

    /// A body admitted through a limiter of its own queues on that limiter, not on the shared one.
    @Test func aLimiterAdmissionWaitsForThatLimitersSlot() async throws {
        let limiter = BlockingCallLimiter(width: 1)
        let gate = Gate()
        let holder = Task { await limiter.run { gate.hold() } }

        while !gate.entered {
            try await Task.sleep(for: .milliseconds(5))
        }

        let admitted = Task { try await BlockingCallAdmission.limiter(limiter).admit { gate.markRan() } }

        try await Task.sleep(for: .milliseconds(100))
        #expect(!gate.ran)
        #expect(await BlockingCallLimiter.shared.run { true })

        gate.release()
        await holder.value
        try await admitted.value
        #expect(gate.ran)
    }
}
