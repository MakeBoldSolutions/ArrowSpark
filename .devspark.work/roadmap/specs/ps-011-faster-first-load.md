---
id: ps-011
title: Faster first load of the game
status: active
order: 25
depends_on: []
delivery:
  - "PR #25 (41d0ab0): gzip copies of the engine and game data, unpacked in the browser by web/game-shell/packed-fetch.js"
  - "Work record .devspark.work/specs/023-work-ps-011-faster-first/work.md"
---

# ps-011: Faster first load of the game

## Outcome

A first-time visitor on a supported desktop or phone sees the game start much sooner and sees honest
progress while it loads. Repeat visits stay fast.

## Current Reality

As of `16cd762` (2026-12-10, unchanged since 2026-11-30): the host still sends `.wasm` and `.pck` as is (it compresses only some
types), so the export writes `index.wasm.gz` and `index.pck.gz` and `web/game-shell/packed-fetch.js`
fetches and unpacks them with `DecompressionStream`, falling back to the plain files (PR #25). On
2026-11-29 the live site (build `3d3a795`) served the `.gz` copies: 9.5 MB engine plus 1.0 MB game
data, about 10.5 MB in place of about 45 MB. That was checked by requesting the files, not by timing a
load in a browser on the deployed site. Still open: the first load timed on the owner's Pixel, starting
the download earlier, and byte progress in the site's loading card (the game's own loading bar
already shows real bytes inside the frame). Files under `/game/<build>/` stay cached immutably for a
year.

## Scope and Independence

In scope: serving the engine and game data compressed, real byte progress in the loading card, and
starting the download early on screens that pass admission. A custom smaller engine build is in scope
only if the compressed engine is still too large on a phone.

Out of scope: gameplay, rules, Level Select changes (ps-005), and changes to which screens are admitted.

Standalone boundary: with later items canceled, the game loads faster and behaves as before on every
device admitted today.

## Future Health

Keep the build-unique cache-forever paths and the admission rules. Anything that depends on a Godot
version (a custom engine build) must be reproducible in CI and not block ordinary Godot upgrades.

## Dependencies and Decisions

No prerequisites. Answered 2026-11-29: Azure Static Web Apps does not compress `.wasm` or `.pck`, so
the loader decompresses in the browser; no CDN is needed for now. Open: whether the early download
and the site card's byte progress are worth doing once the Pixel load is measured.

## Completion Expectations

Transferred bytes for the engine and game data are measured before and after on the deployed or preview
site and on the owner's Pixel. Both regression gates and a browser smoke test pass, and repeat visits
still use the cache.
