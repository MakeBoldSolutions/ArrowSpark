# Changelog

All notable changes to ArrowSpark are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [0.1.0] - 2026-11-29

First tracked release.

### Added

- Arrow puzzle game for Godot 4.4: a board of multi-cell arrows, each with a head, a direction and
  an ordered tail, that fly off the board when their path is clear. Departure follows the arrow's
  own path, and arrows are drawn as continuous shapes.
- A deterministic rules core (`PuzzleState`, `PuzzleSolver`, `PuzzleAnalyzer`) separate from scenes
  and input, with a solver that proves each level is solvable and an analyzer that measures
  structure and dependency depth.
- 134 levels in five difficulty tiers (Getting Started, Intermediate, Advanced, Expert, Master),
  stored as JSON level packs under `levels/` and checked by the pack format audit. Many are
  produced by a seeded, reproducible level generator and rebuilt with
  `tests/run_level_pack_build.py`.
- Open Move assist and a scoring formula, with a per-session scoreboard.
- Large zoomable board with mouse and keyboard, and modeless touch gestures: tap to act, one-finger
  drag to pan, two-finger pinch to zoom.
- Local player profile with no sign-in: a name, finished levels, best result per level and simple
  play counts, saved on the device only. Includes Continue, a Profile menu and "Best N of M" in
  Level Select.
- Static showcase site in `web/` (Astro, TypeScript) with the game embedded as a Godot Web export,
  admission rules for desktop and touch devices, and the project's build story.
- Headless regression gates: `tests/run_puzzle_regressions.py` and `tests/run_regressions.py`.

### Known limitations

- The mobile web beta has been verified on one real Android phone (Chrome), in both orientations.
  iPhone and other devices and browsers are untested.
- Progress on the web is kept in browser storage and is never sent anywhere.
