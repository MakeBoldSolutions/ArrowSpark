---
id: web-showcase
type: architecture
title: ArrowSpark Web Showcase (Static Site and Browser Build)
appliesTo:
  - web/**
  - export_presets.cfg
  - .github/workflows/azure-static-web-apps-green-bay-09bdc1010.yml
---

# ArrowSpark Web Showcase (Static Site and Browser Build)

The public showcase at `https://arrow.makeboldspark.com` is a static site in
`web/` that lets a visitor play ArrowSpark in a browser (desktop, and mobile web in beta) and read how
it was built. It has two entry points of equal weight — **Try the Game**
(`/play/`) and **Built with DevSpark** (`/devspark/`) — that rejoin at the
**Journey** (`/journey/`), plus an Evidence page, the story chapters and a
licences page.

## Authorities

Responsibilities never overlap:

- **The site (Astro)** owns the shell, landing page, navigation, published
  content, the Journey and Evidence pages, the reaction forms and the page
  that hosts the game. It never recomputes a score or a rule.
- **The game (Godot)** owns gameplay, rules, score, puzzle state, session
  best and results. It never renders site content and never calls any API.
- **The MakeBoldSpark API** (a separate project) owns validating and storing
  a reaction. It never interprets gameplay.

## Stack and build

- Astro with strict TypeScript, `output: 'static'`, no adapter, no server
  functions and no UI framework (`web/astro.config.mjs`). Interactive parts
  are small bundled module scripts: the game host and bridge, the reaction
  forms, the unavailable-screen notice's copy button.
- Styles and scripts always ship as files, never inline
  (`build.inlineStylesheets: 'never'`, `vite.build.assetsInlineLimit: 0`),
  and no markup uses `style` attributes, so the production
  Content-Security-Policy needs no `'unsafe-inline'`.
- Markdown syntax highlighting is off, because highlighters emit `style`
  attributes the CSP would block.
- Dependencies are pinned exactly in `web/package.json` and
  `web/package-lock.json`. `npm run check` runs `astro check`, the Vitest
  suite (`web/tests/`) and the source publication checks;
  `npm run build` builds and then runs the publication checks on `web/dist`.
- Build-time settings (`web/src/env.d.ts`): `PUBLIC_GAME_BUILD` (the exported
  game's folder), `PUBLIC_REACTIONS_URL` (the reactions API base URL; unset
  means unreachable) and `PUBLIC_FEEDBACK_CLOSED`.

## Visual foundation

The Make Bold theme is vendored unchanged in `web/theme/make-bold/` (tokens,
base styles, readme, TTF fonts, peak mark); `web/THEME.md` records its
provenance, a SHA-256 list of every file and the extension rules. The site
imports the token files and `base.css` as-is from `web/src/styles/global.css`
and replaces only the theme's font-face file with WOFF2 faces of the same
families, weights and styles in `web/public/fonts/` (conversion documented in
`web/scripts/convert-fonts.md`). ArrowSpark-specific styling — the game
frame, the evidence beat rail, the Journey list and a screen-reader utility —
lives only in `web/src/styles/arrowspark.css`. Components in
`web/src/components/ui/` re-express the theme's Button, Card, Badge, Eyebrow
and Input prop sets in token-only scoped CSS, and `Icon.astro` inlines pinned
`lucide-static` outline icons (stroke width 2, `currentColor`) instead of
Unicode glyphs. The base layout keeps the theme's visible ember focus ring,
adds a skip link, and removes motion under `prefers-reduced-motion`. The
header's navigation collapses into a keyboard-reachable `<details>` menu on
narrow screens.

## The game in the page

- **Export.** `export_presets.cfg` defines one "Web" preset: no threads, no
  extensions, release, adaptive canvas resize, and the custom HTML shell
  `web/game-shell/shell.html`. Its include filter names the level data
  (`levels/catalog.json`, `levels/packs/*.json`) explicitly, so the packs the
  catalog reads always ship in the `.pck`, and its exclude filter drops
  `tests/*` and the generator recipes (`levels/recipes/*`). The engine is pinned to Godot 4.4-stable for
  the export, both regression gates and CI. `web/.gdignore` keeps Godot from
  importing the site tree. `node web/scripts/export-game.mjs --godot <4.4>`
  exports into `web/public/game/<build>/` (git-ignored; `<build>` defaults to
  the commit's short SHA), copies the shell's stylesheet and `packed-fetch.js`
  beside it, writes gzip copies `index.wasm.gz` and `index.pck.gz`, and prints
  the build id for `PUBLIC_GAME_BUILD`. Every build therefore gets a new
  path, so engine files can be cached as immutable.
- **Compressed loading.** The static host compresses HTML and JavaScript but
  serves `.wasm` and `.pck` as they are (about 45 MB). The shell loads
  `web/game-shell/packed-fetch.js` first; it wraps `fetch` so a request for
  `index.wasm` or `index.pck` downloads the `.gz` copy (about 10.4 MB) and
  unpacks it with `DecompressionStream` as it arrives. The engine's own
  progress callback therefore counts real unpacked bytes. If the browser has no
  `DecompressionStream`, or the `.gz` is missing or fails, the plain file is
  fetched instead; a host that already removed the gzip is detected from
  `Content-Encoding`. Covered by `web/tests/packed-fetch.test.ts`.
- **Shell.** The custom shell is Godot's default loader with three changes:
  its styles live in `web/game-shell/shell.css` (copied next to the export)
  so the shell keeps a single inline script; that script suppresses browser
  page zoom inside the game (ctrl+wheel, trackpad pinch, Safari gesture
  events, Ctrl/Cmd + `+`/`-`/`0`) without stopping game input; and it sets
  `document.body.dataset.engineState` to `loading`, then `started` or
  `failed`, which the synthetic check reads. The service-worker branch is
  removed (no PWA).
- **Host.** `web/src/components/play/GameFrame.astro` renders a dark frame
  with a title bar, a Fullscreen button (on the host) and a loading state,
  and a same-origin `<iframe>` whose source is `/game/<PUBLIC_GAME_BUILD>/index.html`
  with `allow="fullscreen; autoplay"`. The iframe source is set by script
  only on supported screens, so phones never download the engine. Clicking
  the frame focuses the game; the Play page says to click once for the
  keyboard. Audio starts on the first click, as browsers require.
- **Game UI scaling and launch.** Wide desktop retains the 1280x720 canvas_items/expand design. Touch uses iframe CSS dimensions as logical content size through AppTheme, independent of rendering density. Menus reflow instead of shrinking the desktop layout. Portrait keeps status at top and Menu/Open Move/Fit in a bottom strip, with an expanding board. The engine boot splash remains ink and the branded launch is unchanged. The owner has played the portrait layout on a real Pixel phone (2026-11-08); emulation is not device evidence.
- **Page zoom outside the game.** `web/src/scripts/page-zoom-guard.ts`
  suppresses ctrl+wheel and gesture zoom only while the pointer is over the
  game frame's own border and title bar; everywhere else on the page,
  browser zoom works normally. Events inside the iframe never reach the page,
  which is why the shell guards those.
- **Play admission (`web/src/scripts/play-admission.ts`).** A pure function of
  viewport size and input capabilities, never of the user agent, decides
  whether the Play page shows the game. The page script re-asks on resize and
  orientation change and sets `html[data-play]` (`play` or `larger`)
  and `html[data-touch]`; CSS shows the game, the beta note or the notice from
  those attributes. The engine downloads only when the verdict is `play`, and a
  loaded game stays loaded (hidden) if the verdict later changes, so an attempt
  survives a rotation.
  - *Desktop:* a fine pointer and at least 960 × 540 CSS px (unchanged).
  - *Mobile web beta:* a touch-capable screen in either orientation: portrait
    (taller than wide) at least 360 × 640 CSS px, landscape at least 640 × 320
    CSS px. Touch and a fine pointer are independent, so a hybrid device may
    qualify by either route; the page never switches mode on the last input.
  - *Otherwise:* screens below the applicable floor ask for a larger screen. `PlayUnavailableNotice.astro` shows the message,
    links to the story and offers to copy the link or open the visitor's own
    mail app with it. Nothing is collected.
- **Desktop browsers: supported and verified.** The supported desktop browsers are Firefox, Chrome, and Chrome-derived (Chromium-based) browsers, as defined in the constitution's verification principle. The game loads and plays, with mouse wheel zoom, middle-button drag and keyboard menu navigation, in Chrome, Firefox, and two Chromium-based browsers (the VS Code internal browser and Perplexity's browser); versions were not recorded. Edge is Chromium-based and so inside the supported set, but it has not been tested individually. Safari is outside the set and not claimed.
- **Mobile web beta: what is verified.** Public wording is "ArrowSpark now
  works on mobile web in beta. Portrait play is available. Support outside
  Pixel/Chrome, including iPhone Safari, is unverified." Real-device evidence so far is one Google Pixel 7
  Pro (Android 17) in Chrome 154 and Edge Beta 155: the game loads in the
  frame, taps select and remove arrows (the engine turns touch into the
  existing click path), the Zoom, Fit, Pan, Back and menu buttons work, play
  works in the page's full-screen mode, and gestures inside the game do not
  scroll or zoom the page (`touch-action: none` on the game shell). **iPhone
  Safari has not been verified on a real device** and is admitted by the same
  capability rule, not claimed as supported. Known limitation: fullscreen may be unavailable (the button is hidden
  when the browser refuses it). Modeless touch (tap on release, one-finger drag pans, pinch zooms; see `.knowledge/reference/touch-gestures.md`) has since been verified on the same Pixel 7 Pro in Chrome: pinch zoom and one-finger drag worked without issue, and every level, including the larger ones, was played through by tapping (before the change, pinch did not work). The build was reached over HTTPS on a local network, because Godot's loader refuses a non-secure origin; that limit affects local testing only. The owner then played the current build on the same Pixel, upright and sideways, and accepted it (reported 2026-11-08; the browser and per-control measurements were not recorded). Capability admission may admit iPhone Safari, but support outside Pixel/Chrome is unverified. The Play-page copy states that limitation. Touch frames use the dynamic visible height in both orientations, with a scroll-away page header, safe-area padding, and touch-action/overscroll suppression on the stage and shell. Optional fullscreen targets the host so its padding remains effective. These layout changes do not reload the iframe or create a new game session.


## Completion bridge

When an attempt is completed, the Web build posts one JSON string to the
hosting page (see `.knowledge/architecture/arrow-puzzle.md`, "Attempt timing
and the Web completion hand-off"). `web/src/scripts/game-bridge.ts` accepts a
message only if all of these hold, and otherwise ignores it silently:

1. `event.origin` equals the page's own origin;
2. `event.source` is the game iframe's window;
3. the data is a string of at most 1,024 characters;
4. it parses as a JSON object with exactly the eight contract properties:
   `type` `"arrowspark.attemptCompleted"`, `contractVersion` 1, `puzzleId`
   (`^[a-z0-9_-]{1,64}$`), `puzzleVersion` (`^g1-[0-9a-f]{12}$`), `mistakes`,
   `openMoveAssists` and `score` (integers 0–10,000) and `elapsedSeconds`
   (integer 0–86,400).

The latest valid attempt replaces any earlier one and is held in a module
variable for the page visit only. It is never written to browser storage,
never sent back to the game, and leaves the page only as the `attempt` of a
game reaction the visitor chooses to send. Production builds log nothing;
development builds log accepted attempts. Source of truth:
`web/tests/game-bridge.test.ts`.

## Reactions (client side)

Visitors can leave two optional, anonymous reactions: a game reaction on the
Play page (`ReactionForm.astro`: did you finish, satisfaction 1–5, play
another, read the story first, and "What did you notice?") and a story
reaction at the end of Built with DevSpark (`StoryReactionForm.astro`: made
sense, changed view, would use, and a comment). Beside each free-text box a
line says comments are anonymous and may be quoted publicly. An answer-less
form is not sent. A game reaction carries the bridge's latest attempt only if
the visitor completed one during this page visit.

- **Contract.** `web/src/scripts/reaction-schema.ts` mirrors the reactions
  API request schema exactly (two reaction types, fixed enums and ranges, no
  other properties, comments of 1–1,000 characters after trimming, bodies of
  at most 4,096 bytes). Only valid bodies are sent. Source of truth:
  `web/tests/reaction-schema.test.ts`.
- **Client.** `web/src/scripts/reaction-client.ts` POSTs to
  `${PUBLIC_REACTIONS_URL}/api/public/arrowspark/reactions` with
  `credentials: 'omit'`, no referrer, no headers beyond `Content-Type`, and an
  8-second timeout. `202` means sent; `400`, `413` and `415` mean invalid
  (dropped, never retried); every other outcome — `404`, `405`, `429`, `5xx`,
  network error, timeout, a CORS or CSP block, or an unset URL — means the
  endpoint is unavailable. Source of truth: `web/tests/reaction-client.test.ts`.
- **Pending queue.** `web/src/scripts/pending-queue.ts` keeps reactions the
  visitor tried to send while the endpoint was unavailable, in one
  browser-storage key (`arrowspark.pendingReactions`): at most 5 entries,
  each exactly `{ body, savedOn }`, where `body` is the request as it would
  be sent and `savedOn` the UTC day, used only to drop the entry unsent after
  7 days. A sixth reaction is refused with a notice; nothing is evicted. The
  queue is flushed only once per page load (`web/src/scripts/page-start.ts`,
  from the base layout) and just before a new submission: each entry is sent
  once, removed on sent or invalid, and the flush stops at the first
  unavailable outcome. Flushes are serialized across tabs with the Web Locks
  API; where it is missing, entries are claimed (taken out of storage) before
  sending and put back on an unavailable outcome. There are no identifiers,
  no timers, no service worker and no background sync. A visible "Discard
  unsent feedback" control clears it. If storage is blocked the form says
  feedback is temporarily unavailable; gameplay and the story are never
  affected. Source of truth: `web/tests/pending-queue.test.ts`.
- **Feedback closed.** Building with `PUBLIC_FEEDBACK_CLOSED=true` replaces
  both forms with "Feedback for this showcase has closed" and clears each
  visitor's queue on their next page load without sending it.
- **The endpoint is external.** Validation, storage, rate limiting and purge
  belong to the MakeBoldSpark API. For development,
  `npm run mock:reactions` (`web/scripts/mock-reactions.mjs`, never built
  into `dist`) runs a contract-validating stand-in on `localhost:8787` whose
  mode (`accept`, `invalid`, `unavailable`) can be switched while it runs and
  whose log shows every accepted body in order. It allows localhost origins
  only.

## Content model

Published story and method content lives in Astro content collections
(`web/src/content.config.ts`), one durable source per fact; pages render from
them and never restate a figure a collection holds. Any schema violation
fails the build.

- `chapters` (`web/src/content/chapters/NN-slug.md`): `title`, `part` (1–12),
  `slug`, `description`, `spoiler`, `status` (`draft` | `published`),
  `sources`, `updated`. Only `published` chapters are built; `/story/` lists
  them in order and `/story/<slug>/` renders each with `ArticleLayout.astro`.
- `beats` (`beats.yaml`): the Built with DevSpark sequence, each with an
  optional belief, the evidence, the next decision, at least one source and
  a `spoiler` flag.
- `journey` (`journey.yaml`): the shared, spoiler-light Journey — what
  changed and what was learned, with an optional chapter link shown only
  when that chapter is published.
- `lessons` (`lessons.yaml`): what worked and what didn't, at comparable
  weight, each item with a source.
- `evidence` (`evidence.yaml`): automated evidence (with the reproducing
  command where a number is derived), the human baseline, what is not
  claimed, and limitations classed as accepted limitation, deferred or not
  performed.
- `facts` (`facts.yaml`): Reference Knot board facts (rendered with the note
  that they describe the board and do not judge it) and the project clock,
  each item with the command that reproduces it, cut off at a named commit.

**Permanent sources.** Every source URL must be a permanent link
(`web/src/lib/content-rules.mjs`): a commit-pinned repository file
(`…/blob/<40-hex>/<path>`), a merged pull request, a commit, or an internal
site path. Durable knowledge and code are linked as commit-pinned
permalinks. Links into the temporary planning area are rejected in any URL
form. Temporary planning evidence may appear in prose only as a short
quotation or paraphrase supported by a link to the commit or pull request
that shows the resulting change. Commit subjects quoted in a chapter's
receipts table have internal planning identifiers replaced by a short
description.

**Play-first notes.** A chapter or beat that discusses how the Reference
Knot was designed is flagged `spoiler`, decided from its final text, and is
shown after `SpoilerGate.astro`, a play-first note with a Play link that
never hides or blocks the content. The board facts on the Built with
DevSpark and Evidence pages sit behind the same note.

**Pre-play vocabulary.** Content reachable before play — the landing page,
the Play page, the Journey and the site chrome — must not use the design
vocabulary listed in `web/src/lib/content-rules.mjs`; the publication check
below enforces it.

## Publication checks

`web/scripts/check-content.mjs`, with its shared rules in
`web/src/lib/content-rules.mjs`:

- **No planning links:** nothing in `web/src`, `web/public` text files or
  `web/dist` contains the temporary planning directory's name.
- **Theme literals:** no raw hex color, no `px` size and no font other than
  the theme tokens (or the two theme family names inside `@font-face`)
  anywhere in `web/src` except `web/src/styles/arrowspark.css`.
- **Content rules:** every source in a published chapter, beat, lesson,
  evidence item and fact is a permanent link; no author placeholder
  survives; every numeric fact has a source, and a command when derived.
  `--fetch-links` requests every external URL once; it runs before
  publication and on a schedule, never on every push.
- **Pre-play words:** a list of internal design vocabulary must not appear,
  whole-word and case-insensitive (plurals included), on any surface a
  visitor reaches before playing: the built landing, Play and Journey pages
  (with their header, footer and unavailable-screen notice), the game's loading
  shell, the text of `scenes/menus/**/*.tscn`, and the string literals in
  `scenes/menus/**/*.gd`. (The loading screen is the template addon's own, with
  no project text.) Only visible text is scanned (text nodes plus
  `alt`, `title` and `aria-label`).

## Hosting headers, caching and the Content-Security-Policy

The site is hosted on Azure Static Web Apps. `web/staticwebapp.config.json`
is a template; after `astro build`, `web/scripts/build-csp.mjs` writes the
deployed `web/dist/staticwebapp.config.json`:

- **Caching.** HTML gets `Cache-Control: no-cache`. Everything under
  `/game/*` and `/_astro/*` gets `public, max-age=31536000, immutable`, which
  is safe because both paths are unique per build (the game's folder is the
  build id; Astro's assets are content-hashed). A new deploy never serves
  stale engine files.
- **MIME types.** `.wasm` is served as `application/wasm`, `.pck` as
  `application/octet-stream`. Other headers: `X-Content-Type-Options:
  nosniff`, `Referrer-Policy: no-referrer`. No cookies are set.
- **What the game stores in the browser.** Settings, input remaps and the player
  profile (name, finished levels, best scores, play counts) live in the Godot Web
  build's own browser storage for the site (`user://`). Nothing there is sent
  anywhere, and no cookie is involved. The Play page's "What this page keeps"
  note and the footer say so, including that the profile stays in that browser
  and that clearing site data removes it. See
  `.knowledge/architecture/save-progression.md` for the profile and its limits.
- **Content-Security-Policy**, every directive explicit: `default-src
  'self'`; `script-src 'self' 'wasm-unsafe-eval'` plus the SHA-256 of the
  game shell's single inline bootstrap script, computed from the exported
  `index.html` at build; `style-src 'self'`; `img-src 'self' data: blob:`
  (`blob:` because the Godot runtime hands generated images, such as its
  window icon, to the browser as blob URLs); `font-src`, `worker-src`,
  `media-src`, `frame-src`, `form-action` and `base-uri 'self'`;
  `connect-src 'self'` plus the origin of `PUBLIC_REACTIONS_URL`, read from
  the same build setting as the reaction client so they cannot drift;
  `object-src 'none'`; `frame-ancestors 'self'`.
- **The build fails** if any built page or the exported game contains an
  inline `<style>`, a `style` attribute, or an inline `<script>` other than
  the shell's one hashed bootstrap. That is why Astro never inlines styles or
  scripts and markdown syntax highlighting (which emits style attributes) is
  off.

The policy is verified on a hosted preview carrying these exact headers,
never inferred from local development.

## Licences

`web/src/pages/licenses.astro` lists every redistributed component and its
licence: the Godot Engine (MIT, with a link to its third-party notices), the
Godot logo shown on the opening screen (CC BY 4.0), Maaack's Game Template
(MIT), Lucide (ISC), Be Vietnam Pro and Inter Tight (SIL OFL 1.1, full texts
served from `web/public/fonts/licenses/`) and Astro (MIT). The footer links
to it.

## Continuous integration and the synthetic check

`.github/workflows/azure-static-web-apps-green-bay-09bdc1010.yml` (the
workflow Azure generated when the Static Web App was linked to the
repository, kept under its generated name and job names) downloads Godot
4.4-stable and its export templates from the official release, verifies both against the release's
SHA-512 sums, caches them by version, runs both regression launchers,
validates an editor import on a fresh copy without `.godot` (one launch to
build the import cache, then a second that fails on any script error except
the template's known `opening.gd` "SceneLoader not declared" reports, which
Godot 4.4 emits on headless Linux even on `main`), exports the
game, then runs `npm ci`, `node scripts/audit-check.mjs`, `npm run check`
and `npm run build` in `web/`. `web/scripts/audit-check.mjs` runs
`npm audit --json` and fails on any high or critical advisory that is not in
its allowlist. Each allowed advisory carries its reason in the script and is
removed once a fixed version can be installed. The allowlist is currently
empty: `npm audit` reports no advisories for the locked dependencies. The
update procedure and any held-back packages are recorded in
`.knowledge/reference/web-dependency-updates.md`.

`web/scripts/synthetic-check.mjs` is one headless-browser visit with no
visitor data: it loads `/` and the story pages, then `/play/`, and waits for
the game iframe's `engineState` to become `started`. It fails on any console
error, page error or Content-Security-Policy violation (reported from every
document, including the iframe). The browser is launched with a software
WebGL backend (Chromium's ANGLE on SwiftShader) and logs the WebGL renderer
it got. If the runner cannot create a WebGL2 context at all, the result is
**inconclusive** (exit code 3, reported as a CI warning naming the cause),
never a failure or an outage. CI runs it against a local preview of each
build, then again against the deployment itself.

**Deployment.** The same job then uploads the prebuilt `web/dist` to Azure
Static Web Apps with the official deploy action (`skip_app_build`, because
the Godot export and Astro build must run first; secret
`AZURE_STATIC_WEB_APPS_API_TOKEN_GREEN_BAY_09BDC1010`, the deploy token Azure
created for this Static Web App; `PUBLIC_REACTIONS_URL` comes from a
repository variable). It is the only workflow that deploys the site. Fork
pull requests and manual runs build and check without deploying. `main` deploys production at
`https://arrow.makeboldspark.com`. The Static Web App is on the free plan,
which has a single staging slot, so every same-repository pull request to
`main` deploys to one named preview environment, `preview`
(`deployment_environment`): each push replaces the previous preview, the
newest push wins, and pull-request runs take turns through a shared
concurrency group. Nothing is created per pull request, so there is nothing
to close when one closes. If the slot is ever held by another environment,
the upload fails until that environment is deleted in the Azure portal. The synthetic check runs
against every deployment; a failure on a preview blocks the pull request. A
scheduled daily run checks production, but only while the repository
variable `SYNTHETIC_DAILY` is `true` (set for the learning window, then
switched off).
