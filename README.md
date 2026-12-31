# Endzone Flick

[![checks](https://github.com/Aim67TQ7/endzone-flick/actions/workflows/ci.yml/badge.svg)](https://github.com/Aim67TQ7/endzone-flick/actions/workflows/ci.yml)

A field-goal kicking game for iPhone, iPad, Apple Watch and Apple TV, written in SwiftUI with no third-party dependencies. One shared simulation drives all four platforms.

## Career · 2.0 (19)

Select Play to switch modes before a run. Clear 25 points in 10 kicks to unlock each of 30 fields, then continue through the circuit. Practice earns no coins. The daily challenge uses standard equipment. Upgrades, gear and career saves are local to each installation.

Rankings use the highest unlocked field and best posted score. Only target hits earn coins outside practice. High scores keeps the original top ten separate. Optional posting sends initials, run and player identifiers, device type, mode, date, scores and records. Each installation has a distinct identity. Scores are self-reported. Run `npm ci && node test-rankings.mjs` in Leaderboard for in-memory tests. Deploy both functions alongside the web client. Never send test scores to production.

## What is worth reading

**The kick simulation is closed-form.** [`Physics.swift`](EndzoneFlick/Physics.swift) models the ball with linear drag relative to moving air, so position at any time is a formula instead of a step-by-step integration. That makes a kick deterministic, cheap enough for a watch, and exactly reproducible in tests. Crosswind, per-stadium drag, upright and crossbar contact, and a bonus coin target are all resolved at the goal plane.

**The physics has no UI dependency.** `Physics.swift` imports only Foundation. The test script compiles it on its own with a fixture and runs tens of thousands of checks from the command line, with no simulator.

```sh
bash test-physics.sh
```

**Two input styles share one model.** Flick mode maps a swipe to speed and yaw. Timing mode uses two presses. Lock horizontal aim first, then set distance. Tap the field on Apple Watch or press Select on Apple TV. Both end in the same `KickFlight`.

**One codebase, three targets.** The `EndzoneFlick` scheme builds iOS and iPadOS 17 and embeds `FlickWatch` for watchOS 10. `FlickTV` builds tvOS 17. Platform differences are confined to [`Console.swift`](EndzoneFlick/Console.swift) and a second asset catalog.



## Layout

| File | Role |
| --- | --- |
| `Physics.swift` | Challenges, stadium climates, ball flight and result classification |
| `GameModel.swift` | Run state, scoring, gear, local persistence and leaderboard client |
| `StadiumView.swift` | Field and ball rendering |
| `ContentView.swift`, `TimingBars.swift` | Game screens and the timing control |
| `Console.swift` | Apple Watch and Apple TV front ends |
| `Tests/` | Command-line physics checks and simulator fixtures |

## Build

Open `EndzoneFlick.xcodeproj` in Xcode, choose your own development team under Signing & Capabilities, and run. See [BUILDING.md](BUILDING.md) for multi-platform notes.

The leaderboard client points at the live service. Use your own endpoint when experimenting.

## License

MIT. See [LICENSE](LICENSE).
