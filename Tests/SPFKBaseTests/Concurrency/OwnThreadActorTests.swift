// Copyright Ryan Francesconi. All Rights Reserved.

import Foundation
import os
import Testing

@testable import SPFKBase

@Suite("OwnThreadActor")
struct OwnThreadActorTests {
    private actor Owner: OwnThreadActor {
        nonisolated let ownThread = OwnThreadExecutor(name: "OwnThreadActorTests", qualityOfService: .userInitiated)
        private var calls = 0

        /// Counts calls in actor state across the body, which only the owner's isolation allows.
        func call(_ admission: BlockingCallAdmission, _ body: () -> Bool) async -> (Bool, calls: Int) {
            await admitted(admission) {
                calls += 1
                return (body(), calls)
            }
        }
    }

    private final class Gate: Sendable {
        private let released = Flag()
        private let enteredCount = OSAllocatedUnfairLock(initialState: 0)

        var entered: Int { enteredCount.withLock { $0 } }

        func hold() {
            enteredCount.withLock { $0 += 1 }
            _ = blockUntil(timeout: 30) { released.isSet }
        }

        func release() { released.set() }
    }

    private func waitUntil(_ condition: () -> Bool, _ what: Comment) async throws {
        let deadline = ContinuousClock.now + .seconds(5)
        while !condition() {
            guard ContinuousClock.now < deadline else {
                Issue.record(what)
                return
            }
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    @Test func ownersHoldingEverySlotLeaveThePoolFree() async throws {
        let width = BlockingCallLimiter.shared.width
        let admission = BlockingCallAdmission.limiter(BlockingCallLimiter(width: width))
        let blockers = try await PoolBlockers(count: max(0, ProcessInfo.processInfo.activeProcessorCount - width))
        defer { blockers.release() }

        let barrier = Barrier(count: width)

        let finished = await withTaskGroup(of: Bool.self) { group in
            for _ in 0 ..< width {
                group.addTask {
                    await Owner().call(admission) {
                        barrier.arriveAndWait(timeout: 5) && aStartedTaskRuns(timeout: 5)
                    }.0
                }
            }
            return await group.reduce(0) { $0 + ($1 ? 1 : 0) }
        }

        #expect(finished == width, "a task started inside an owner's body never ran")
    }

    @Test func aLimiterAdmissionWaitsForThatLimitersSlot() async throws {
        let limiter = BlockingCallLimiter(width: 1)
        let gate = Gate()
        let ran = Flag()
        let holder = Task { await limiter.run { gate.hold() } }
        try await waitUntil({ gate.entered == 1 }, "the holder never took the slot")

        let owner = Owner()
        let call = Task {
            await owner.call(.limiter(limiter)) {
                ran.set()
                return true
            }
        }

        try await Task.sleep(for: .milliseconds(100)) // the window in which it must not run
        #expect(!ran.isSet, "the owner's body ran while its limiter's only slot was held")

        gate.release()
        await holder.value
        _ = await call.value
        #expect(ran.isSet)
        #expect(await limiter.run { true }, "the owner's slot came back")
    }

    @Test func anOwnThreadAdmissionRunsWithEverySharedSlotHeld() async throws {
        let width = BlockingCallLimiter.shared.width
        let gate = Gate()
        defer { gate.release() }

        let holders = (0 ..< width).map { _ in
            Task { await BlockingCallLimiter.shared.run { gate.hold() } }
        }
        try await waitUntil({ gate.entered == width }, "the holders never took every shared slot")

        let result = await Owner().call(.ownThread) { true }
        #expect(result.0)

        gate.release()
        for holder in holders { await holder.value }
    }

    @Test func callsOnOneOwnerRunInTurnOnItsThread() async {
        let owner = Owner()

        let results = await withTaskGroup(of: (Bool, calls: Int).self) { group in
            for _ in 0 ..< 6 {
                group.addTask {
                    await owner.call(.ownThread) { Thread.current.name == "OwnThreadActorTests" }
                }
            }
            return await group.reduce(into: []) { $0.append($1) }
        }

        let onOwnThread = results.allSatisfy { $0.0 }
        let counts = results.map { $0.calls }.sorted()
        #expect(onOwnThread, "a body ran off the owner's thread")
        #expect(counts == Array(1 ... 6))
    }

    @Test func aReleasedOwnersThreadExits() async throws {
        weak var released: Owner?
        let thread: Thread

        do {
            let owner = Owner()
            _ = await owner.call(.ownThread) { true }
            thread = owner.ownThread.thread
            released = owner
        }

        #expect(released == nil, "the owner outlived its last reference")
        try await waitUntil({ thread.isFinished }, "the owner's thread never exited")
    }
}
