# Work: Faster first load of the game (ps-011)

**Status**: In Progress
**Branch**: 023-work-ps-011-faster-first

## Intended outcome

A first-time visitor on a supported desktop or phone gets the game much sooner: the engine `.wasm`
(43.7 MB, served uncompressed) and `.pck` (1.4 MB) download compressed, the loading card shows real
byte progress, and the download starts early on screens that pass admission.

## Acceptance evidence

- Transferred bytes for `index.wasm` and `index.pck` before and after, on the deployed or preview site
  and on the owner's Pixel (post-deploy: provable only on a host that sets the headers).
- Both regression gates pass; desktop browser smoke test; repeat visits still use the cache.

## Material exclusions

No custom engine build (unless the compressed engine is still too big on a phone), no Level Select
work, no gameplay or rule change, no change to admission rules.

## Domain invariant

The game starts and plays the same as today on every device admitted now. The cache-forever
`/game/<build>/` paths and the admission rules stay unchanged.

## Operating assumptions

Hosting is Azure Static Web Apps behind `arrow.makeboldspark.com`. Owner decides on a CDN if one is needed.

## Material decisions

- 2026-11-29: Host check on production (build 6beb7dc): HTML and `index.js` come back `Content-Encoding: br`;
  `index.wasm` (43,682,606 bytes) and `index.pck` are sent as is, whatever `Accept-Encoding` asks for.
  So the platform compresses only some types, and a CDN is not needed first.
- Chosen approach: the export writes `index.wasm.gz` and `index.pck.gz`; `web/game-shell/packed-fetch.js`
  wraps `fetch` so the engine's own requests get the `.gz` unpacked with `DecompressionStream`, with a
  fallback to the plain file. Plain files stay in the build as that fallback. Chosen over brotli
  (6.3 MB, smaller) because `DecompressionStream('brotli')` is not widely available yet.

## Evidence so far

- Before (production, uncompressed): wasm 43,682,606 + pck 1,644,368 = 45.3 MB.
- After (local export, Chrome via Playwright): wasm.gz 9,477,730 + pck.gz 970,970 = 10.4 MB; the game reached
  `engine-state=started` with no console errors and no request for the plain files. With the `.gz` files
  blocked the game still starts from the plain files.
- `astro check` 0 errors, `check-content` ok, knowledge index check ok, `tests/run_regressions.py` passes.
- Unit tests in `web/tests/packed-fetch.test.ts` could not run here (vitest fails to start on Node 26.7.0,
  also on a clean `main`); the same seven cases pass as a plain Node script.

## Still open

- Deployed or preview measurement (does the host add `Content-Encoding` to `.gz`? the loader handles both),
  and the owner's Pixel.
- `tests/run_puzzle_regressions.py` not run (no game code changed).
- Not done: starting the download earlier, and a site loading card with byte progress. The game's own loading
  bar already shows real bytes inside the frame; the site card is only visible until the frame's HTML loads.
  Measure on a phone before deciding.

## Next useful action

Open a pull request, check the preview's transferred bytes and a repeat visit, then decide on the two open items.
