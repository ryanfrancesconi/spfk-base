// Copyright Ryan Francesconi. All Rights Reserved.

import Foundation
import os

/// Blocks its thread until `condition` holds; false at the deadline.
func blockUntil(timeout: TimeInterval, _ condition: () -> Bool) -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    while !condition() {
        guard Date() < deadline else { return false }
        Thread.sleep(forTimeInterval: 0.005)
    }
    return true
}

/// Lets callers through once `count` have arrived, or reports false at the deadline.
final class Barrier: Sendable {
    private let arrived = OSAllocatedUnfairLock(initialState: 0)
    private let count: Int

    init(count: Int) { self.count = count }

    func arriveAndWait(timeout: TimeInterval) -> Bool {
        arrived.withLock { $0 += 1 }
        return blockUntil(timeout: timeout) { arrived.withLock { $0 >= count } }
    }
}

final class Flag: Sendable {
    private let state = OSAllocatedUnfairLock(initialState: false)
    var isSet: Bool { state.withLock { $0 } }
    func set() { state.withLock { $0 = true } }
}

/// Holds `count` cooperative threads in blocking work outside any limiter until `release()`.
final class PoolBlockers: Sendable {
    private let entered = OSAllocatedUnfairLock(initialState: 0)
    private let released = Flag()

    init(count: Int) async throws {
        for _ in 0 ..< count {
            Task.detached { [entered, released] in
                entered.withLock { $0 += 1 }
                _ = blockUntil(timeout: 30) { released.isSet }
            }
        }

        while entered.withLock({ $0 }) < count {
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    func release() { released.set() }
}

/// Starts a task and reports whether it ran before the deadline, blocking the calling thread.
func aStartedTaskRuns(timeout: TimeInterval) -> Bool {
    let ran = Flag()
    Task.detached { ran.set() }
    return blockUntil(timeout: timeout) { ran.isSet }
}
