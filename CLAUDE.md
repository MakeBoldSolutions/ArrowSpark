# ArrowSpark Development Guidelines

<!-- DevSpark — © 2026 Make Bold Solutions. Source: https://dev.makeboldspark.com -->

Auto-generated from all feature plans. Last updated: 2026-09-27

## Active Technologies

- GDScript / Godot 4.4, Maaack's Game Template addon; Python 3.11+ headless regression launchers
- Static showcase site in `web/`: Astro + strict TypeScript (static output), Node/npm, Vitest; Godot Web export (no threads)

## Project Structure

```text
scripts/puzzle/     # domain: PuzzleDefinition, PuzzleState, PuzzleSolver, PuzzleAnalyzer, PuzzleCatalog,
                    #   PuzzlePackFormat (level packs), PuzzleGenerator (developer tooling)
levels/              # level data: catalog.json, packs/*.json (shipped), recipes/*.json (generator input)
scripts/             # PuzzleSession and other project scripts
scenes/              # presentation/menus (Godot scenes)
tests/               # GDScript headless checks + Python launchers (run_*.py)
addons/              # Maaack's Game Template
web/                 # static showcase site (Astro + TypeScript); vendored Make Bold theme in web/theme/
.knowledge/          # durable architecture/product/governance docs
.devspark.work/      # temporary specs/plans/tasks (ephemeral, never referenced by durable code)
```

## Commands

`python tests/run_puzzle_regressions.py --godot <executable>` and
`python tests/run_regressions.py --godot <executable>` — the two required headless regression
gates. Godot validation (`--headless --editor --quit`) and a desktop smoke test are also required
for gameplay changes (constitution Principle V); web builds also need a browser smoke test.
Site: `cd web && npm ci && npm run check && npm run build`.

## Code Style

GDScript: snake_case for new script filenames and functions (Godot-required names excepted);
prefer explicit types where they aid clarity; keep changes small and justify new abstractions.

## Recent Changes

- `tests/run_puzzle_regressions.py` retries one known Godot 4.4 crash in its headless `--import` step
  (progress dialog errors, then signal 11 or SIGABRT) up to twice, each shown as a GitHub Actions
  `::warning::`; any other import failure still fails at once (`tests/README.md`).
- Knot generator scheme gen3: `placement.method: "knot"` with `shape` (rectangle, heart, diamond, star,
  circle, hexagon, cross, arrowhead; `PuzzleGenerator.shape_mask`), `arrow_length` (long first, down to the
  minimum), `greedy` and `jitter`. Spread profiles keep gen1/gen2. `master_knots.json` adds 16 shaped knots
  (`knt_` ids, two per shape, titles from the recipe, not `level_names.py`) between `master_generated` and the
  Reference Knot: Master 66, catalog 204. The star profile allows 4.5 open per move, the others 4.0.
- Knot measure: `PuzzleAnalyzer.measure_knot(definition)` (separate from `analyze()`, about 1 s on the
  largest boards) replays a board with 12 seeded random players and reports `open_average`, `open_share`
  and `tight_share` (moves with 3 or fewer open). Generator profiles can range `knot_open_average` and
  `knot_tight_share` (measured only when ranged; scheme unchanged); the structural report prints it.
  Catalog medians loosen as tiers rise (Master about 11 open per move; Reference Knot 4.5).
- Advanced, Expert and Master hold 50 levels each (catalog 188). Generated boards are filled until no arrow fits
  (density 0.84 to 0.92), board size 11x10 up to 28x22; `master_generated.json` adds 49 Master levels (122 to
  189 arrows) before the Reference Knot. `tests/level_names.py [--write|--check]` gives the three tiers unique
  ski-run pun names (Dense Weave, Almost a Knot, Reference Knot keep theirs); rebuild packs after `--write`.
- Generated Intermediate (10) and Expert (45) levels join the Advanced ones: `intermediate_generated.json`
  and `expert_generated.json` (Expert: 72 to 111 arrows, density 0.80 to 0.88, depth 12 to 22), each rebuilt
  with `run_level_pack_build.py --recipe levels/recipes/<pack>.json [--check]`; build packs one at a time
  with the other listed packs present. The catalog is now 134 levels; the puzzle gate takes about 3.5 minutes.
- Generator `placement.depth_bias` (scheme gen2; profiles without it still give gen1 boards) builds
  deeper dependency chains, and `levels/packs/advanced_generated.json` adds 45 generated Advanced
  levels (30 to 69 arrows, depth 7 to 16) after the three original ones; rebuild or verify with
  `python tests/run_level_pack_build.py --godot <exe> --recipe levels/recipes/advanced_generated.json [--check]`.
  The catalog pins cover the original 34 levels by id; new levels are pinned by their recipe.

- Local player profile (no sign-in): `PlayerProfile` (`scripts/player_profile.gd`) saves a name,
  finished levels, best result per level and simple play counts to `user://player_profile.json`
  (browser storage on web, never sent anywhere), separate from settings and the template save.
  `PuzzleScoreboard` stays the comparator and is seeded from it; Continue, a Profile menu and
  "Best N of M" in Level Select use it. An unreadable file is copied to `.recovery`, not discarded.
  Only finished attempts are saved, never an unfinished board. Verified on desktop; the web build
  and real phones are covered in the work record, not assumed.

- Levels are data: every catalog level lives in committed JSON level packs under `levels/`
  (`catalog.json` lists the packs in order), read and audited by `PuzzlePackFormat`;
  `PuzzleCatalog` keeps its API and loads the packs. A seeded `PuzzleGenerator` (developer
  tooling only, measured solely through `PuzzleSolver`/`PuzzleAnalyzer`) and
  `python tests/run_level_pack_build.py --godot <exe> --recipe levels/recipes/<pack>.json
  [--check]` build reproducible packs. The four generated sample levels now live in the
  difficulty-tier packs with their generator provenance (seed and profile) kept.

- Mobile web beta on the showcase Play page: `web/src/scripts/play-admission.ts` decides from viewport
  and input capabilities (not the user agent) whether the game shows (desktop: fine pointer and
  at least 960 × 540; touch: portrait at least 360 × 640 or landscape at least 640 × 320), and
  the beta is verified on one real Android phone only, in both orientations (iPhone not yet
  verified).

- Modeless touch gestures in `PuzzleBoard` (tap acts on release, one-finger drag pans, two-finger
  pinch zooms, no Pan mode needed) plus `touch-action: none` on the Play page's game stage;
  design and Godot practices in `.knowledge/reference/touch-gestures.md`. Verified on a real Pixel 7 Pro in
  Chrome (pinch and drag work); other devices and browsers are untested.

- Levels are grouped into five difficulty tiers (Getting Started, Intermediate, Advanced, Expert,
  Master), assigned from `PuzzleAnalyzer` measurements, one pack per tier, easiest first within each.
  Ids and boards are unchanged, so saved profiles are unaffected; Play starts the first level of
  Getting Started. Tiers are metadata only, no rule changes; they replaced the earlier purpose groups
  (Foundations, Puzzle Lab, ArrowSpark Levels).

- `PuzzleState` has a deterministic Open Move lookup/assist counter and a
  revised score formula, plus a
  session-lifetime `PuzzleScoreboard` class for per-puzzle best scores and an
  overall session score — no new persistence, no second rules engine.

- Added `PuzzleAnalyzer` (headless structural/dependency-graph analysis sibling to `PuzzleSolver`), six new experimental `PuzzleCatalog` puzzles (8 → 14), an extended catalog regression gate, and a non-gating developer comparison report — no gameplay rule, rendering, or persistence changes.

<!-- MANUAL ADDITIONS START -->
<!-- MANUAL ADDITIONS END -->

<!-- DEVSPARK SHARED CONTEXT:START -->
# AGENTS.md

## DevSpark

- DevSpark framework files live in `.devspark/`.
- Temporary plans and team overrides live in `.devspark.work/`.
- Determine `{git-user}` from `git config user.name`: lowercase, replace spaces with hyphens, and strip non-alphanumeric/hyphen characters.
- Resolve DevSpark commands through the first existing file:
  1. `.devspark.work/{git-user}/commands/devspark.{name}.md`
  2. `.devspark.work/commands/devspark.{name}.md`
  3. `.devspark/defaults/commands/devspark.{name}.md`
- Preserve user work in `.devspark.work/` and `.knowledge/`; upgrades refresh `.devspark/` only.
- Project principles and technology are defined in `.knowledge/governance/constitution.md`.

## Active Technologies

- Godot 4.4 and GDScript with Maaack's Game Template; Python 3.11+ regression launchers.
- Static showcase site in `web/`: Astro and strict TypeScript (static output only), Node/npm, Vitest; the game ships to it as a Godot Web export (no threads). Run `npm run check` in `web/` for site changes; web builds also need a browser smoke test.
- Puzzle rules use RefCounted classes independently of scenes and input. Preserve this boundary when extending the rule core.
- Run `python tests/run_puzzle_regressions.py --godot <executable>` and `python tests/run_regressions.py --godot <executable>` for isolated regression checks; gameplay changes also require Godot validation and desktop smoke testing.
<!-- DEVSPARK SHARED CONTEXT:END -->

