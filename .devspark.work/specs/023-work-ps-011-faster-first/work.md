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

## Open question (settle first)

Does Azure Static Web Apps serve pre-compressed files (or compress `application/wasm`)? If not: the
loader decompresses in the browser, or a CDN sits in front.

## Next useful action

`/devspark-implement`: test the host's compression behavior first, then choose the approach.
