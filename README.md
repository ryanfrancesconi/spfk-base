# SPFKBase
[![Version](https://img.shields.io/github/v/tag/ryanfrancesconi/spfk-base)](https://github.com/ryanfrancesconi/spfk-base/tags)
[![Swift](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fryanfrancesconi%2Fspfk-base%2Fbadge%3Ftype%3Dswift-versions)](https://swiftpackageindex.com/ryanfrancesconi/spfk-base)
[![Platforms](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fryanfrancesconi%2Fspfk-base%2Fbadge%3Ftype%3Dplatforms)](https://swiftpackageindex.com/ryanfrancesconi/spfk-base)

Foundation and standard library extensions shared by the Spongefork packages.

## Features

- Logging (`Log`)
- Small value types shared by audio, image and video code (image and video edit geometry is in [spfk-visual-base](https://github.com/ryanfrancesconi/spfk-visual-base))
- Catching Objective-C exceptions from Swift (`ExceptionTrap`)

A second library, `SPFKBaseTesting`, holds the base classes for test suites (`TestCaseModel`, `BinTestCase`) and a wait for a notification; link it from test targets only.

## Concurrency

Swift 6 language mode with strict concurrency checking. A synchronous framework call that blocks its
thread on other threads' work goes through `BlockingCallAdmission`: `.limited` waits for a slot of
the process-wide `BlockingCallLimiter`, `.limiter(_)` for a slot of a limiter of the caller's own,
for background work held to fewer slots than on-screen work gets (built within the shared limiter,
it takes a slot of each, so the process-wide bound holds), and `.ownThread` gives it a
thread of its own; the caller suspends either way, and one cancelled while it waits for a slot
throws without running the body. Every admitted body runs on a thread of its own, so a held slot
never holds a cooperative thread. Calling a limiter's `run` directly takes a `@Sendable` body, and a
caller waiting there for a slot is not woken by cancellation.

An actor owning a non-Sendable framework resource that it calls into with blocking calls conforms to
`OwnThreadActor`: its isolation is a thread of its own, and `admitted(_:_:)` runs a plain body on it
under a `BlockingCallAdmission`.

## Notes

- `Log.buildConfig` defaults to `.debug`. Set it at launch, or a release build logs debug output.

## About

[Spongefork](https://spongefork.com) is a small software studio in Portland, Oregon. Founded in [1999](https://spongefork.com/history/) by musician and developer [Ryan Francesconi](https://ryanfrancesconi.com/), Spongefork began as a live audio improvisation instrument of the same name. From 2026, it returns as a home for media tools and experiments for anyone curating collections of sound, photos or video. Alongside the apps, Spongefork shares open source components on [GitHub](https://github.com/ryanfrancesconi).
