// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-base

import Foundation

/// Runs one owner's jobs in order on a thread of its own, which exits once the executor is released.
///
/// `@unchecked Sendable`: immutable, `queue` locks itself, and `thread` (not `Sendable`) is only
/// started here and read for its state.
public final class OwnThreadExecutor: SerialExecutor, @unchecked Sendable {
    /// `@unchecked Sendable`: `condition` guards `jobs`, `closed` and `executor`, and nothing touches
    /// them outside it.
    private final class Queue: @unchecked Sendable {
        private let condition = NSCondition()
        private var jobs: [UnownedJob] = []
        private var closed = false
        private var executor: UnownedSerialExecutor?

        func start(on executor: UnownedSerialExecutor) {
            update { $0.executor = executor }
        }

        func append(_ job: UnownedJob) {
            update { $0.jobs.append(job) }
        }

        func close() {
            update { $0.closed = true }
        }

        /// Runs jobs as they arrive until the queue is closed and drained.
        func drain() {
            while let (job, executor) = next() {
                job.runSynchronously(on: executor)
            }
        }

        private func next() -> (UnownedJob, UnownedSerialExecutor)? {
            condition.lock()
            defer { condition.unlock() }

            while jobs.isEmpty || executor == nil, !closed {
                condition.wait()
            }

            guard let executor, !jobs.isEmpty else { return nil }
            return (jobs.removeFirst(), executor)
        }

        private func update(_ change: (Queue) -> Void) {
            condition.lock()
            change(self)
            condition.signal()
            condition.unlock()
        }
    }

    private let queue = Queue()
    let thread: Thread

    public init(name: String, qualityOfService: QualityOfService) {
        let queue = queue
        thread = Thread { queue.drain() }
        thread.name = name
        thread.qualityOfService = qualityOfService

        // Unowned: a strong reference from the thread would keep the executor alive forever.
        queue.start(on: UnownedSerialExecutor(ordinary: self))
        thread.start()
    }

    /// Jobs hold their actor, and the actor holds this executor, so none are pending here.
    deinit {
        queue.close()
    }

    public func enqueue(_ job: UnownedJob) {
        queue.append(job)
    }

    /// By hand: the protocol's default needs macOS 14.
    public func asUnownedSerialExecutor() -> UnownedSerialExecutor {
        UnownedSerialExecutor(ordinary: self)
    }
}

extension QualityOfService {
    /// The class a task of `priority` runs at: task priorities share the QoS classes' raw values,
    /// apart from `medium`, which maps to `.default`.
    init(_ priority: TaskPriority) {
        self = QualityOfService(rawValue: Int(priority.rawValue)) ?? .default
    }
}
