# Roadmap: ArrowSpark

Destination: [Vision](vision.md).

## Direction

ArrowSpark has a playable game and settled mechanics. The next stretch turns it into a fuller game
that gives a returning player a reason to come back: a player profile on their own device with
progress and scores that last, and far more levels. Online accounts come later, so that progress does
not wait on choosing an authentication provider.

Outcomes that matter over this horizon:

- A player has a profile with no sign-in, and can leave and return without losing their place or
  their best scores.
- The catalog is large enough to feel like a full game, and stays provably solvable.
- Later, with logins: a player's scores and progress can follow an online account, players can compare
  results, and the project can see how the game is played, under terms stated plainly to players.

The promise that defines the game does not change: you can always keep going, and the only cost of
being wrong is score. Every level remains proven solvable by `PuzzleSolver`.

## Current Baseline

As of `main` at `16cd762` (reviewed 2026-12-10). Release 0.1.0 (tag `v0.1.0`) is the last release;
everything below the 0.1.0 line in `CHANGELOG.md` is unreleased. Since the review of `45dc94a`
(2026-12-01): site evidence, journey and chapter 13 brought up to 204 levels (PR #34), and the puzzle
launcher retries the known Godot 4.4 import crash (PR #35, ps-009). Before that, since `6beb7dc` (2026-11-29):
compressed first load (PR #25), no PR previews (PR #27), site content through 0.1.0 (PR #26), Advanced,
Expert and Master filled to 50 levels with ski-run names (PR #28), site and story updates for 188 levels
and the compressed load (PRs #29, #30), a knot measure in the analyzer and generator (PR #31), a
roadmap sync (PR #32), and a knot generator scheme with 16 shaped knots in Master (PR #33).

- **Game:** Godot 4.4 and GDScript. Multi-cell bent arrows, Open Move assist, zoom and pan on mouse,
  keyboard, gamepad and touch. The rule core is RefCounted and independent of scenes
  (`scripts/puzzle/`). No gameplay or rule change since 0.1.0.
- **Levels:** 204 in five difficulty tiers (Getting Started 13, Intermediate 25, Advanced 50, Expert
  50, Master 66), stored as JSON packs (`levels/catalog.json`, `levels/packs/`); 174 are generated.
  Advanced, Expert and the 49 summit Master levels have unique ski-run names from
  `tests/level_names.py`; the 16 shaped knots (`master_knots.json`, ids `knt_`) are named in their
  recipe.
- **Generator:** `PuzzleGenerator` is developer tooling with two placement methods. Spread placement
  (gen1/gen2) fills boards until no arrow fits (density 0.84 to 0.92), growing by tier from 11x10 to
  28x22; Master's 49 summit boards have 122 to 189 arrows. The knot method (gen3, PR #33) lays long
  lines first, each where it blocks the most free arrows, inside one of eight shapes. The Advanced and
  Expert boards were rebuilt in PR #28, so the owner's earlier Advanced sample approval no longer
  covers any current board.
- **Knot measure:** `PuzzleAnalyzer.measure_knot` counts open arrows per move over 12 seeded random
  plays; generator profiles can range it (`knot_open_average`, `knot_tight_share`). The spread-built
  tiers loosen as they rise: median open arrows per move are about 1.9 (Getting Started), 5.9
  (Advanced), 8.6 (Expert) and 10.9 (summit Master boards), against 4.5 for the Reference Knot. The
  16 shaped knots measure 1.45 to 4.25 (100 to 124 arrows, boards 37x31 to 68x59). Nobody has played
  them yet. A scratchpad prototype (not in the repo) also built fully forced boards with one legal
  move every turn (53 to 77 arrows, about two-thirds full).
- **Scores and profile:** a local player profile (name, finished levels, best results, simple counts)
  persists on the device in `user://` (browser storage on web) and is never sent anywhere. Session
  scoring is unchanged (`scripts/player_profile.gd`, `scripts/puzzle_scoreboard.gd`).
- **Web:** Astro static site with a Godot Web export at https://arrow.makeboldspark.com. The host still
  sends `.wasm` and `.pck` as is, so the export also writes gzip copies and `web/game-shell/packed-fetch.js`
  loads and unpacks them in the browser, falling back to the plain files. The live site serves a 9.5 MB
  engine and 1.0 MB of game data (about 10.5 MB, was about 45 MB); the first load is not yet timed on a
  phone. Mobile web
  is a beta, played by the owner on one Pixel in portrait and landscape. A rough test on one iPhone
  in portrait (owner report, 2026-11-08) found the game playable; fuller iPhone testing is still to
  come, and the site and docs still say iPhone is unverified (`web/src/content/evidence.yaml`).
- **API:** the only player-facing endpoint is anonymous, write-only reactions, in
  `MakeBoldSolutions/MakeBoldSpark.com` (.NET, `src/MakeBoldSpark.Api/Features/ArrowSparkReactions/`).
  The reaction contract forbids accounts and identifiers. That API already has authentication for
  its admin routes and a database, but no player accounts. The game itself never calls an API; the
  web page does.
- **Public promises today:** the Play page says "No account, no tracking and no visitor ID"
  (`web/src/pages/play.astro`) and describes the local profile.
- **Testing:** the owner has done nearly all the playing. No first-time player has been observed
  finding their way. Regression gates pass in CI (51,537 passing checks at `45dc94a`; the puzzle gate
  takes about 6 minutes locally, and the catalog check about 87 s of its 180 s limit). A recurring
  Godot 4.4 import crash (progress dialog, signal 11 ending in SIGABRT; PRs #31 and #33) is now
  retried by the puzzle launcher, that crash only (ps-009, PR #35). The two regression runs since
  (PR #35 and its merge to `main`) passed without hitting it, so no retry has been seen on CI yet. Pull requests build and run checks but are not deployed: the free Azure plan has
  one slot, which production uses (PR #27).

## Themes

In priority order.

- **Local player profile (delivered):**
  [ps-001 Local player profile with saved progress](specs/complete/ps-001-local-player-profile.md)
- **A reason to come back:**
  [ps-012 Player achievements and badges](specs/ps-012-player-achievements.md)
- **Much more levels, then knottier ones:**
  [ps-005 First large level pack](specs/ps-005-first-large-level-pack.md),
  [ps-006 Hard-tier level generation](specs/ps-006-hard-tier-generation.md)
- **Reach and confidence:**
  [ps-011 Faster first load of the game](specs/ps-011-faster-first-load.md),
  [ps-007 iPhone Safari](specs/ps-007-iphone-safari.md),
  [ps-010 Easier arrow selection on touch](specs/ps-010-touch-selection.md),
  [ps-008 First outside playtest](specs/ps-008-first-outside-playtest.md),
  [ps-009 Reliable CI and PR previews](specs/ps-009-reliable-ci-previews.md)
- **Online accounts (later):**
  [ps-002 Online player accounts and sign-in](specs/ps-002-player-profiles.md),
  [ps-003 Scores and progress follow the account](specs/ps-003-profile-progress-sync.md),
  [ps-004 Player activity tracking](specs/ps-004-player-activity-tracking.md)

## Decisions

- **2026-12-10: Tracker reviewed against code (`16cd762`).** No item is complete, so nothing moves to
  `specs/complete/`. ps-009 stays active: the retry shipped (PR #35) but has not yet met a real CI
  crash. ps-005, ps-006 and ps-011 stay active, each waiting on owner play or a phone measurement, not
  on code. ps-012 joins the themes as proposed. No unplanned work since the last review.
- **2026-12-03: Achievements and badges on the device (ps-012).** Owner choice: badges live in the local
  profile, an earned badge is kept with its date (not re-derived, so board rebuilds never remove one),
  and there are no streaks or badges lost by taking a break. Basis: the Vision's returning-player
  outcome and its calm attribute.
- **2026-11-08: Local player profiles first, online accounts later.** No login in the first profile
  work. Basis: the owner wants to make more progress and delay the authentication provider issues.
  This replaces the profile API part of the "come next" decision below. Storage follows best practice
  (the game's device storage, no cookies), with one profile per device; edge cases such as shared
  devices are left for accounts. Server-side tracking and comparing players also wait for logins.
- **2026-11-08: Build toward a fuller game now.** The owner chose this over an evidence-first
  direction. Basis: the game and mechanics are playable, and tracking, persisted scoring and many
  more levels are what is missing. This is the separate product decision that the gameplay contract
  says durable progression requires. It replaces "saved progress is out of scope" and "do not add
  another scoring or progression system" in the earlier planning notes.
- **2026-11-08: Saved progress and the profile API come next, alongside many more levels.** Owner
  priority.
- **2026-11-08: Outside playtesting waits.** The owner judges the game not ready for it yet.
- **2026-11-08: More iPhone testing comes later.** A rough test found the game playable, and the owner
  will schedule fuller testing later.

- **2026-11-30: Knotted boards join Master as their own pack, in eight shapes.** Owner choice: a new
  pack (`master_knots`, 16 levels) between the summit boards and the Reference Knot rather than
  replacing summit boards, so saved bests stay valid; shapes rectangle, circle, hexagon, cross,
  diamond, heart, star and arrowhead. Master grows past 50 to 66.
- **2026-11-30: Tracker reviewed against code (`630fad8`).** ps-006 moves to active: Master holds 49
  generated levels (PR #28) and the knot measure exists (PR #31), but the Master boards are not yet
  knotted and the owner has not played a sample. ps-011 stays active until the first load is measured
  on the Pixel. ps-005 stays active until Level Select at 188 levels is examined and the owner plays a
  sample of the rebuilt boards. ps-009 moves to active and narrows to the import crash (PR previews are dropped, below).
- **2026-11-30: Knottiness is the next difficulty lever.** Basis: the owner's observation that many
  open arrows make play repetitive, confirmed by the knot measure (open arrows per move rise with the
  tier). Open: the target band (fully forced, one move a turn, may play as a hunt rather than an
  untangle), and whether tier assignment uses the knot measure alongside depth and openings.
- **2026-11-29: Advanced, Expert and Master hold 50 levels each.** Owner request; generated boards
  are filled as full as they go, all generated Advanced and Expert levels were rebuilt (saved bests on
  them stop counting), and the three tiers get punny ski-run names, keeping Dense Weave, Almost a Knot
  and the Reference Knot.
- **2026-11-29: No PR previews on the free Azure plan.** The plan has one slot, used by production, so
  pull requests build and check but never deploy (PR #27).
- **2026-11-29: Tracker reviewed against code.** Release 0.1.0 shipped; ps-011 moved to active (work record
  `023-work-ps-011-faster-first`, no implementation yet). Other statuses unchanged: ps-005 stays active
  until Level Select at 134 levels is examined and the owner has played a sample.
- **2026-11-10: First-load speed gets its own item.** Basis: the deployed engine file is 43.7 MB and
  served uncompressed; compressing it is the largest single saving for new players (ps-011).

## Delivered

- ps-001 Local player profile with saved progress: PR #20 and `2eb58a2`, confirmed on the owner's
  Pixel on 2026-11-10 (status: complete).
- Release 0.1.0 (2026-11-29, tag `v0.1.0`): first tracked release of the game and showcase site. This
  is a release, not a roadmap item.
