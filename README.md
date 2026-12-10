# SPFKBase
[![Version](https://img.shields.io/github/v/tag/ryanfrancesconi/spfk-base)](https://github.com/ryanfrancesconi/spfk-base/tags)
[![Swift](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fryanfrancesconi%2Fspfk-base%2Fbadge%3Ftype%3Dswift-versions)](https://swiftpackageindex.com/ryanfrancesconi/spfk-base)
[![Platforms](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fryanfrancesconi%2Fspfk-base%2Fbadge%3Ftype%3Dplatforms)](https://swiftpackageindex.com/ryanfrancesconi/spfk-base)

Foundation and standard library extensions shared by the Spongefork packages.

## Features

- Logging (`Log`)
- Small value types shared by audio, image and video code
- Cooperative stopping (`ParseStopSignal`) and progress reporting for parse passes
- Running a child process (`ProcessRunner`)
- Catching Objective-C exceptions from Swift (`ExceptionTrap`)

## Concurrency

Swift 6 language mode with strict concurrency checking. A synchronous framework call that blocks its
thread on other threads' work goes through `BlockingCallAdmission`: `.limited` waits for a slot of
the process-wide `BlockingCallLimiter`, `.limiter(_)` for a slot of a limiter of the caller's own,
for background work held to fewer slots than on-screen work gets (built within the shared limiter,
it takes a slot of each, so the process-wide bound holds), and `.ownThread` gives it a
thread of its own; the caller suspends either way, and one cancelled while it waits for a slot
throws without running the body. Calling a limiter's `run` directly runs the body
on the caller's isolation, so never from the main actor, and a caller waiting there for a slot is
not woken by cancellation. `ProcessRunner` waits on a child process without blocking a thread, and a
timeout or a cancel of the calling task ends it. `DebouncedTask` is `@MainActor`; each operation
starts only once the one it cancelled has ended, and sees the cancel only at its own checks.

## Notes

- `Log.buildConfig` defaults to `.debug`. Set it at launch, or a release build logs debug output.
- Stop a parse pass with `ParseStopSignal` rather than cancelling its task. Cancelling during an
  `AVAsset` load leaks the continuation behind it.

## About

[Spongefork](https://spongefork.com) is a small software studio in Portland, Oregon. Founded in [1999](https://spongefork.com/history/) by musician and developer [Ryan Francesconi](https://ryanfrancesconi.com/), Spongefork began as a live audio improvisation instrument of the same name. From 2026, it returns as a home for media tools and experiments for anyone curating collections of sound, photos or video. Alongside the apps, Spongefork shares open source components on [GitHub](https://github.com/ryanfrancesconi).
