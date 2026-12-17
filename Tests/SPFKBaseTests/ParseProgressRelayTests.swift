// Copyright Ryan Francesconi. All Rights Reserved.

import CoreGraphics
import Foundation
import SPFKBase
import Testing

@MainActor
@Suite
struct ParseProgressRelayTests {
    @MainActor
    final class RecordingProgress: ParseProgressAccess {
        var delivered: [Int] = []

        func parseProgressStart(itemCount: Int, cancellationHandler: (() -> Void)?) {}

        func parseProgressUpdate(filename: String, completed: Int, progress: UnitInterval, cgImage: CGImage?) {
            delivered.append(completed)
        }

        func parseProgressFinish() {}
    }

    private func tick(_ completed: Int) -> ParseProgressTick {
        ParseProgressTick(filename: "\(completed)", completed: completed, progress: 0, cgImage: nil)
    }

    /// Workers count and yield as two steps, so a lower tick can be yielded after a higher one.
    @Test func aLateLowerTickDoesNotReplaceAHigherOne() async {
        let recorder = RecordingProgress()
        let relay = ParseProgressRelay(delivering: recorder)

        relay.yield(tick(2))
        relay.yield(tick(1))
        await relay.finish()

        #expect(recorder.delivered.last == 2)
    }

    @Test func deliveredProgressNeverGoesBackwards() async {
        let recorder = RecordingProgress()
        let relay = ParseProgressRelay(delivering: recorder)

        for completed in [1, 3, 2, 5, 4] {
            relay.yield(tick(completed))
            await Task.yield()
        }
        await relay.finish()

        #expect(recorder.delivered == recorder.delivered.sorted())
        #expect(recorder.delivered.last == 5)
    }
}
