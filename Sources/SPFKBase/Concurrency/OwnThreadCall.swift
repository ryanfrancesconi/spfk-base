// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-base

import Foundation

/// Runs one blocking call on a thread of its own, inside the calling task so the body still sees its
/// cancellation. The thread ends with the call.
actor OwnThreadCall {
    private nonisolated let executor: OwnThreadExecutor

    nonisolated var unownedExecutor: UnownedSerialExecutor { executor.asUnownedSerialExecutor() }

    init(priority: TaskPriority) {
        executor = OwnThreadExecutor(name: "SPFKBase blocking call", qualityOfService: QualityOfService(priority))
    }

    static func perform<T, E: Error>(_ body: @Sendable () throws(E) -> sending T) async throws(E) -> sending T {
        try await OwnThreadCall(priority: Task.currentPriority).perform(body)
    }

    private func perform<T, E: Error>(_ body: @Sendable () throws(E) -> sending T) throws(E) -> sending T {
        try body()
    }
}
