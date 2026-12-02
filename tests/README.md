# Save and Input Regression Checks

**Pinned engine: Godot 4.4-stable** (`4.4.stable.official.4c311cbee`), downloaded from the
official GitHub release with SHA-512 verification. Both gates, `--headless --editor --quit`,
CI and the Web export all use this version; pass its executable as `--godot`. A newer local
editor does not establish compatibility with the pin. If the repository's `.godot/` cache was
written by a newer editor, run 4.4 from a copy of the project without `.godot/`.

Run `python tests/run_regressions.py` (Python 3 and Godot on PATH), or use
`python tests/run_regressions.py --godot C:/path/to/godot.exe`.

The runner copies the relevant production scripts into a temporary project and
isolates player data. Expected engine errors exercise failure handling; success
requires exit code zero and `REGRESSION_FAILURES=0`. Each Godot process has a
45-second timeout. The catalog check prints PASS lines only when `PUZZLE_CHECK_VERBOSE` is set (thousands of lines through captured stdout cost minutes) and prints `PUZZLE_CATALOG_CHECKS_PASSED=<n>`; it samples order-independence branches of the generated Advanced, Expert and Master levels, and the layout check plays only the first, middle and last of each generated set through the real scene. This suite also asserts that opening the arrow puzzle from
Play/New Game, or selecting a puzzle from Level Select, does not call
`GlobalState.reset()` or `GameState.start_game()` (the no-reset guarantee for
existing saved progress), and that New Game always sets `PuzzleSession` to
the first ArrowSpark level (`first_knot`) regardless of a prior Level Select choice
earlier in the same session. The isolated project also carries the puzzle scripts
`PuzzleCatalog` needs to read the level packs (`puzzle_definition.gd`, `puzzle_state.gd`,
`puzzle_solver.gd`, `puzzle_content_version.gd`, `puzzle_pack_format.gd`,
`puzzle_catalog.gd`), the `levels/` data itself and `scripts/puzzle_session.gd`, since
`main_menu_with_animations.gd`'s `new_game()`/Level Select handler now
reference `PuzzleCatalog`/`PuzzleSession` directly. The launcher also copies the
project's real `[input]` section into the isolated project so custom actions
(the canvas zoom/fit actions and movement) exist: the suite checks that the
additive zoom/fit actions appear in the inherited remap list, that a remapped
key, a gamepad-only remap and a mixed keyboard-plus-gamepad remap restore from
disk without duplicates, that reset-to-default restores them, that the
inherited options scenes do not hide them, that the `move_*` bindings are
unchanged, and that no viewport/camera field ever appears in saved settings.

Before releasing, manually check recovery-dialog layout and both choices,
keyboard/gamepad menu navigation, remapping across restart, and level progress
persistence on the supported Godot version. Headless regression checks do not
replace those interactive checks.

# Arrow Puzzle Regression Checks

Run `python tests/run_puzzle_regressions.py` (Python 3 and Godot on PATH), or
use `python tests/run_puzzle_regressions.py --godot C:/path/to/godot.exe`.

This runs twelve independent headless checks, in execution order:

1. Pure rule regressions (`tests/puzzle_regression.gd`) against an isolated,
   unique temporary project containing only the puzzle's core scripts
   (`scripts/puzzle/*.gd`, including `puzzle_solver.gd`) — no scenes, addons or
   autoloads. Covers geometry validation for single-cell, straight-tailed and
   multi-turn-tailed arrows; the blocking matrix (head- and tail-caused, all
   four directions, off-axis/behind/diagonal non-blocking, own-cell exclusion);
   whole-shape atomic removal; the shipped puzzle's witness solution and
   solvability analysis (including a deliberately unsolvable fixture and an
   order-independence check across every legal first move); ignored/inactive
   selections; counter invariants; 100 consecutive blocked selections; the
   blocked-cue duration cap; results arithmetic and one-decimal rounding
   (including the exact 6.25% -> 6.3% tie); zero-tap accuracy; completed-state
   ignoring; and fresh-state Replay reset. Success requires exit code zero and
   `PUZZLE_FAILURES=0`.
2. Pure structural-analysis regressions (`tests/puzzle_analyzer_check.gd`)
   against the same bare temporary project as (1) (no scenes, fonts or
   `GameVisualStyle` dependency — `PuzzleAnalyzer` depends only on
   `PuzzleDefinition`/`PuzzleState`/`PuzzleSolver`). Fourteen hand-constructed
   synthetic fixtures with hand-computed expected values: an independent pair,
   a simple three-arrow chain, a deep four-arrow total-order chain, a
   branching/open puzzle, a three-way cascade, a two-blocker-on-one-arrow
   puzzle, a bent-tail dependency, a long-range blocker, a structurally
   invalid definition, a valid-but-unsolvable two-arrow cycle, a mixed
   acyclic-chain-plus-cyclic-component graph (proving the longest-simple-path
   search terminates and returns the exact documented value), determinism and
   non-mutation (including interleaved live gameplay), the null-definition
   precondition, and the occupancy-grid visualization helper; it also analyzes the
   `canvas_validation` catalog fixture (solvable, fifty-two-arrow witness, bent
   arrows counted). It also checks the knot measure (`measure_knot`): exact
   values on a forced chain and on free arrows, zero and incomplete for an
   invalid or unsolvable board, determinism, independence from the order
   arrows were added, and the Reference Knot measuring tighter than the
   loosest Master board. Success requires
   exit code zero and `PUZZLE_ANALYZER_FAILURES=0`.
3. Pack-format negative checks (`tests/puzzle_pack_format_check.gd`) against
   the same bare temporary project as (1), which also holds a copy of
   `levels/`: one failing case each for malformed JSON, a fractional or
   non-numeric coordinate or board size, a diagonal or zero-length vertex step,
   an unknown direction, an arrow that fails board validation, a missing listed
   pack (manifest fixtures written under the isolated `user://`), duplicate
   ids, duplicate boards, an unknown group and a stale content version. Each
   must produce an error naming the pack and level. It also checks that a
   well-formed pack parses and audits cleanly, that a missing pack named as
   `skip_pack` is not an error, and that serialize, parse and serialize again
   is byte-identical. Success requires exit code zero and
   `PUZZLE_PACK_FORMAT_FAILURES=0`.
4. Generator checks (`tests/puzzle_generator_check.gd`) against the same bare
   project: the same profile and seed give the same content version three
   times (for both layerings) and a different seed differs; a reachable profile
   returns a valid, solvable, in-range board with analyzer-derived metrics;
   the initial-playable cap is never exceeded by an `ok` result, with or
   without an `initial_playable` range, and an unreachable cap is a reported
   miss; an unreachable structural profile is a miss, not a rejection; a
   profile whose arrows rarely fit stops within its budget; every rejection
   rule (inverted range, out-of-range value, unknown key, no feasible board
   size) rejects before searching; and ranged board sizes draw only feasible
   sizes. Knot ranges (`knot_open_average`, `knot_tight_share`) are measured
   only when profiled, report the analyzer's value, keep a candidate at least
   as tight as the first one, report a miss when unreached, leave the scheme
   unchanged and reject out-of-range values. The knot method (gen3) builds a
   valid, solvable board for every shape with every arrow inside the shape and
   within its length range, filling most of it; it is deterministic, stops at
   the arrow maximum, is tighter than spread placement on the same board, is
   recorded as gen3, and rejects an unknown method or shape, options of the
   other method, one-cell arrows, a greedy sample of 0, a negative jitter and a
   shape too small for the minimum arrows. Profiles are small so the check
   stays fast. Success requires exit code zero and `PUZZLE_GENERATOR_FAILURES=0`.
5. Pure catalog/session regressions (`tests/puzzle_catalog_check.gd`) against
   the same bare temporary project as (1), extended with
   `scripts/puzzle/puzzle_catalog.gd`, `scripts/puzzle/puzzle_analyzer.gd` and
   `scripts/puzzle_session.gd` (no scenes, fonts or `GameVisualStyle`
   dependency — `PuzzleCatalog` depends only on the puzzle domain scripts and
   the level packs). First the pack gate: the catalog loads with no
   `load_errors()`, and `PuzzlePackFormat.audit_levels` over every packed level
   (valid, solvable, stored content version equal to its geometry, unique ids
   and boards, known group) finds nothing. Pins the
   original 14 entries' ids, order, dimensions and exact arrow/tail content by
   fingerprint, checks the appended `canvas_validation` fixture (40x30, fifty-two
   arrows, long bent arrows, all four directions, a tail-caused dependency, a
   top-left open move, occupied corners) and the Next flow from puzzle 14, and
   enumerates all 34 catalog entries (eight baseline puzzles, six
   structural experiments, one large-canvas fixture, six Gordian Knot
   experiments, eight progression levels, the Reference Knot and four generated
   sample levels) in five difficulty tiers asserting, for each: a unique, non-empty stable id
   independent of array position; structural validity via
   `PuzzleDefinition.is_valid()`; solver-confirmed solvability via
   `PuzzleSolver.analyze()`; the returned witness replays against a fresh
   `PuzzleState` clearing with zero mistakes; and no difficulty-tier wording in
   any title. Checks order independence along each entry's witness: at every
   branching state, forcing any other legal arrow still reaches a mistake-free
   completion; for the densest board, `reference_knot`, every sixth branching
   state is sampled to stay within the launcher's time limit. Pins the Reference
   Knot's puzzle content version (`PuzzleContentVersion`) to a literal value, so
   any geometry change fails here. Also asserts each of the six structural experimental entries meets
   its own exact `PuzzleAnalyzer`-derived threshold (dependency depth, cascade
   fan-out, density, bent-tail dependency, blocker distance, board/edge count
   — see `.knowledge/architecture/arrow-puzzle.md`'s "Structural Analysis"
   section). Also covers `PuzzleCatalog.ids()/index_of()/get_definition()`
   independent-copy and unknown-id sentinel behavior, fresh-and-isolated
   `get_definition()` per call (including cross-id independence), and
   `PuzzleSession`'s default/set/advance/has-next behavior including the
   last-entry no-op and the invalid-id fallback. Fails loudly (never partially
   skips a malformed entry) if any authored puzzle is malformed or unsolvable.
   Success requires exit code zero and `PUZZLE_CATALOG_FAILURES=0`.
6. Pure scoreboard checks (`tests/puzzle_scoreboard_check.gd`) against the
   same bare temporary project: first completions establish session bests,
   higher scores replace them, and tied or lower scores preserve them. Checks
   also cover stored result fields, overall session score and independent
   result copies. No scene, font or puzzle-rule dependency is required.
   Success requires exit code zero and `PUZZLE_SCOREBOARD_FAILURES=0`.
7. Pure route-geometry regressions (`tests/arrow_departure_geometry_check.gd`)
   against a second isolated, unique temporary project containing only
   `scripts/presentation/arrow_departure_geometry.gd` — no scenes, addons,
   fonts or GameVisualStyle dependency, since the helper takes its style-ratio
   constants (head base offset, tail cap radius) as constructor arguments
   rather than referencing a presentation resource directly. Covers all four
   directions, the synthetic single-cell shaft, straight/one-bend/multi-bend
   routes, cumulative length, exact-vertex and corner-adjacent sampling, the
   analytic forward-ray extension beyond the head, coincident-point and
   short-residual-segment safety, explicit invalid-construction reporting,
   equal/reversed interval-endpoint handling, the constant unclipped
   centerline length invariant across departure distances, forward-grid
   clearance in all four directions, and the tail-cap-dominance style-ratio
   guard. Success requires exit code zero and
   `ARROW_DEPARTURE_GEOMETRY_FAILURES=0`.
8. Pure viewport-transform regressions (`tests/puzzle_viewport_transform_check.gd`)
   against another isolated, unique temporary project containing only
   `scripts/presentation/puzzle_viewport_transform.gd`: fit margins and
   containment, logical/local inverse round trips, cell hit resolution, focal
   zoom anchors and 1.2x steps, saturation at the fit and 192-pixel bounds,
   no-op bounds never leaving fit mode, per-axis pan clamps, fit/manual resize
   policy, invalid/non-finite areas, padded head reveal and the World
   projection. Success requires exit code zero and `PUZZLE_VIEWPORT_FAILURES=0`.
9. A scene-based HUD/board layout and feedback-duration check
   (`tests/puzzle_layout_check.gd`) against the real project — so the full
   scene/addon dependency graph is available — with `APPDATA`/`XDG_DATA_HOME`
   redirected to an isolated temporary directory so no player save/settings
   data is read or written. Asserts the HUD and board rects never overlap and
   both stay visible at 1280x720 and 960x540, exercises synthetic head/tail
   clicks and multi-departure draining, resize at 960x540/1280x720/800x800,
   resize and zero-extent recovery while paused, a combined concurrent-
   departure/pause/resize/resume scenario, setup-replacement disposal of
   in-flight departures, and that the blocked-cue duration constant does not
   exceed its coded cap. Also covers every `PuzzleCatalog`
   entry played start-to-finish through the real scene (active view count,
   HUD puzzle label, unchanged scoring for a zero-mistake witness); Level
   Select's listing/ordering/titles, its initial keyboard/gamepad focus
   placement on the first entry, and selecting a non-first entry
   loading that exact puzzle; and, driving the real
   `SceneLoader.reload_current_scene()`/`change_scene_to_packed()` path
   directly, that Replay/pause-menu Restart reload the currently selected
   non-first puzzle with fresh state and no carried-over departing views,
   that Next Puzzle advances to the following catalog entry with fresh
   state, and that the last catalog puzzle's results omit `%NextPuzzleButton`.
   It also checks the branded Main Menu and Level Select: the hero wordmark
   reads the configured product name, the hero ignores input and holds nothing
   focusable, New Game is the single primary action, the actions keep their
   order, and every Level Select entry is a grid card in its group's accent
   variation under a heading-style header.
   Success requires exit code zero and `PUZZLE_LAYOUT_FAILURES=0`.
10. Integrated canvas checks (`tests/puzzle_canvas_check.gd`) against the real
   project and the same isolated user-data root: fit and layout of the large
   fixture and all original puzzles at 1280x720, 960x540, 800x800 and 1920x1080
   (no overlap, readable without navigation), wheel/middle-drag/button
   navigation and limits, corner reachability at the working scale, invariance
   of rule state and view identity, the toolbar focus loop and D-pad exits,
   focused zoom/fit/pan actions and their remap safety, drag cancellation on
   pause/focus loss/results, transformed head/tail/empty/departed hits with
   blocked and removed selections, pan gestures that never select, Open Move
   reveal (overview, off-screen, long arrow, pending during an invalid area),
   state/results/solver/analyzer/scoreboard parity across navigation, concurrent
   long departures under navigation/resize/pause/zero-area/replacement with
   exactly-once completion, results gating, per-attempt view reset,
   unchanged saved bytes, and a touch slop that stays in physical pixels at a
   stretch scale of 2 (a drift under it still taps, a drag past it pans). Success requires exit code zero and
   `PUZZLE_CANVAS_FAILURES=0`.
11. Real-scene presentation checks (`tests/puzzle_presentation_check.gd`):
   ordered continuous geometry, cardinal heads, defensive copying, whole-cell
   GUI events, owner hover, interrupted red pulses, immediate normalized
   departures (including duplicate-start guards and exactly-once completion),
   path-following departure geometry (initial silhouette equivalence,
   head/body overlap, cardinal orientation in all four directions,
   equal-delta-partition speed and full-tail finish), fonts, tabular numerics
   and scoped themes. Text/control bounds and visible focus styles are
   checked at both supported sizes. Its hover/input mechanics check
   explicitly loads `PuzzleDefinition.create_fixed()` into the instantiated
   real scene's board/state (rather than whichever catalog entry
   `PuzzleSession` defaults to), so its exact-cell-position assertions stay
   independent of the authored catalog content — the layout check above is the
   catalog-generality coverage instead. Requires exit zero and
   `PUZZLE_PRESENTATION_FAILURES=0`.
12. Real-project app theme checks (`tests/app_theme_check.gd`): the startup
   `AppTheme` autoload installs the brand theme in the engine default theme
   (including for a Label under a CanvasLayer) and points the scene loader at
   the branded loading screen; every standard control type has brand styles
   and a visible ember focus ring; buttons, toggles, dropdowns, line edits and
   sliders are at least 48 px tall; body text is at least 18 px and the menu
   title at least 64 px; and every text/background pair the theme uses,
   including text over the menu backdrop motif, meets WCAG AA. Requires exit
   zero and `APP_THEME_FAILURES=0`.

The real-project scene checks (layout, canvas, presentation, app theme) load
the project's display stretch setting and autoloads. The launcher imports the
real project before all four scene checks, sharing one
temporary APPDATA/XDG_DATA_HOME root across import and scene processes. The
pure-rule copy list remains independent of scenes and fonts. Each real-project
process has a 300-second timeout (the layout check takes about 140 seconds and the canvas check about 35 on an idle workstation, and longer under load); missing markers, script errors and nonzero
exit codes fail the run. No test reads or writes personal player data.

One exception, for the import step only: Godot 4.4's headless `--import`
sometimes crashes on CI runners with no fault in the project (progress dialog
errors from `editor/progress_dialog.cpp`, then "handle_crash: Program crashed
with signal 11", ending as SIGABRT or signal 11). That exact crash is retried up
to twice, each retry printed as a GitHub Actions `::warning::`. Any other import
failure, including a crash without the progress dialog errors, still fails at
once, and no scene check is ever retried.

## Developer Structural Report (non-gating)

`python tests/run_puzzle_structural_report.py --godot C:/path/to/godot.exe`
runs `tests/puzzle_structural_report.gd` in the same bare-isolated-project
pattern as the pure checks above, and prints a deterministic per-puzzle
structural breakdown (board scale, geometry, dependency graph, cascade,
blocker distance) plus a nine-question catalog-comparison summary (deepest
chain, fewest initial legal arrows, widest branching, largest cascade,
longest forced run, highest density, most bends, longest blocker distance,
largest board). Unlike the checks above, this is **not a pass/fail
gate** — it has no `check()`/failure counter and no `PUZZLE_*_FAILURES=0`
marker, and always exits 0 on successful completion. It exists for
developers comparing puzzles during authoring/review, never as an in-game
screen, and its output contains no difficulty label, tier, or composite
score.

## Level Names (developer tooling, non-gating)

```
python tests/level_names.py            # print the name each level gets
python tests/level_names.py --write    # write names into the recipes and hand-built packs
python tests/level_names.py --check    # exit 1 unless they already carry them
```

Names the Advanced, Expert and Master levels as runs on one giant ski mountain:
black-diamond runs, double-black steeps, then summits. Each tier uses its own
hand-written puns first, then pairs an archery word with that tier's terrain,
alliterating pairs first. Order comes from a SHA-256 ranking of the text, so
the result is the same on every machine. Names are unique across the catalog,
fit the Level Select button, never contain difficulty wording, and an archery
word is paired at most once per tier. `dense_weave`, `almost_a_knot` and
`reference_knot` keep their titles. Titles do not change a board's content
version, so renaming never affects saved results. After `--write`, rebuild the
generated packs so they pick up the recipe titles.

## Level Pack Build Tool (developer tooling, non-gating)

```
python tests/run_level_pack_build.py --godot C:/path/to/godot.exe --recipe levels/recipes/<pack>.json
python tests/run_level_pack_build.py --godot C:/path/to/godot.exe --recipe levels/recipes/<pack>.json --check
```

Builds one level pack from a recipe with `PuzzleGenerator`, running
`tests/level_pack_build.gd` in a bare isolated temp project with the puzzle
scripts, the shared report printer (`tests/puzzle_report_format.gd`, also used
by the structural report), the current `levels/` and the recipe. The pack must
already be listed in `levels/catalog.json`. Its current file is skipped while
the other packs load, so a first build works. Every level must meet its
profile, and the pack audit runs over the other packs plus the new levels. It
prints a structural report per level, a profile line with score, attempts and
misses, and a `level: <id> <content_version>` line. Only when nothing failed
does it write `levels/packs/<pack>.json`: to a temp file beside it, flushed to
disk, then replaced in one step, so a failed or interrupted build leaves an
existing pack byte-identical. `--check` never writes and exits 0 only when a
fresh build is byte-identical to the committed pack. Generation runs in
developer tooling only; the game reads the committed packs.

Geometry assertions do not establish rendered seam/antialias quality. Inspect
straight, bent and single-cell silhouettes, negative space, typography, hover,
red feedback and results on a desktop display. Synthetic events do not replace
physical keyboard/gamepad navigation, remapping, pause/Restart/Replay and menu
roundtrips. Record the actual Godot version; testing on a newer engine alone
does not establish compatibility with the declared 4.4 baseline.

Before releasing, manually perform the full desktop smoke matrix (window
resizing, rapid head/tail clicks, 100 mistakes, all-departures completion,
Replay, pause-menu Restart, Next Puzzle through the last catalog puzzle,
Level Select, and menu transitions with mouse/keyboard/gamepad) on the
supported Godot version — the headless checks above are the automated proxy
for the feedback-duration, HUD/board layout, and reload-selection constraints,
not a replacement for interactive verification. In particular, exercise Level
Select and Next Puzzle with keyboard-only and (if available) gamepad-only
navigation per constitution Principle III.

## Manual Visual Fixture: Path-Following Arrow Departure

The shipped board (`PuzzleDefinition.create_fixed()`) does not include a
one-bend shape or a long multi-bend path, so `tests/arrow_departure_visual_check.gd`
loads a separate, synthetic fixture definition — single-cell, straight,
one-bend and long multi-bend shapes, one of each cardinal direction — into a
bare `PuzzleBoard`, without altering shipped `PuzzleDefinition` content.

Launch it non-headless so the window is visible:

```
godot --path . --script res://tests/arrow_departure_visual_check.gd
```

Each fixture arrow departs in a staggered sequence a half-second apart so
several departures overlap onscreen. While it runs, visually confirm:
readable feeding motion and speed (continuous forward progress, no visible
stutter, freeze or backward step); fixed bends with no diagonal cuts; the
tail cap traversing each bend with no visible skip or jump; connected
head/body with no initial jump; progressive clipping at the grid edge with
no spill; and simultaneous departures overlapping without visual corruption.
Close the window when done. This fixture writes no player save/settings
data and never touches the isolated headless-check temporary directories
above.

## Manual Visual Fixture: Canvas Navigation Performance and Captures

`tests/puzzle_canvas_visual_check.gd` is a non-headless desktop driver, not a gate.
It loads the 40x30 `canvas_validation` puzzle at 1280x720, starts eight overlapping
departures, waits 2 seconds, then drives 10 seconds of
continuous wheel zoom and middle-drag pan through the board's real input handler,
recording navigation-handler time and frame time (budgets: handler p95 <= 2 ms,
frame p95 <= 33.3 ms, no frame >= 100 ms). It repeats the measurement,
informationally, on a synthetic 600-arrow dense board that is never added to the
catalog, and saves rendered PNG captures at overview, the 64-pixel working scale
and maximum zoom for a human antialiasing/readability review.

```
godot --path . --script res://tests/puzzle_canvas_visual_check.gd -- <output-directory>
```

Run it with `APPDATA`/`XDG_DATA_HOME` redirected to a temporary directory (it
writes no player data itself, but the project autoloads may) and record the
machine, engine version and viewport with the numbers.

## Portrait presentation checks

The app-theme check covers responsive logical sizing without claiming device evidence. Layout checks measure board fraction and three-action target bounds in portrait, including bottom action placement. Canvas checks cover cancelled touch and valid resize interruption while preserving rule state. The browser smoke runner in web/scripts/check-portrait-play.mjs takes a candidate Play URL and an output directory, loads the actual export at the portrait/DPR/landscape/desktop matrix, and checks frame bounds and iframe retention. These automated checks do not replace real fingers or physical gamepad navigation. The owner accepted portrait and landscape play on a real Pixel phone on 2026-11-08; other devices remain unchecked.

`portrait_menu_check.gd` renders the narrow main menu, Level Select and each Options tab, checking 44-pixel action targets, 16-pixel text, horizontal bounds and vertical scroll reachability. The puzzle regression launcher includes this check.
