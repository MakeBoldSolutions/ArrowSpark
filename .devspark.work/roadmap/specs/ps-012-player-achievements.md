---
id: ps-012
title: Player achievements and badges
status: proposed
order: 30
depends_on: [ps-001]
delivery: []
---

# ps-012: Player achievements and badges

## Outcome

A returning player earns badges for milestones in progress, skill and challenge. A short notice in
the game marks each new badge, and the Profile menu shows every badge, earned and still to earn. A
badge, once earned, is kept with the date it was earned. Everything stays on the device.

## Vision Gap

"A returning player has a reason to come back." Today the reasons are best scores and "Best N of M" in
Level Select.

## Current Reality

`PlayerProfile` (`scripts/player_profile.gd`, format version 1) saves to `user://player_profile.json`,
which is the browser's own storage (IndexedDB) in the Web build. It already keeps finished levels,
the best result on each (score, total arrows, mistakes, Open Move assists, accuracy, content version)
and total attempts, mistakes and assists. A best result whose board has since changed is ignored, so
the PR #28 rebuild cancelled saved bests on every Advanced and Expert level. The catalog has 204
levels in five tiers, including 16 shaped knots (`knt_` ids) and the Reference Knot. There are no
badges or unlock notices.

## Scope and Independence

In scope: a badge list kept as data (like the level packs), earned badges saved in the profile with
their dates (format version 2; version 1 profiles still load), badges that existing progress already
qualifies for granted on first load, an unlock notice in the game, a badges view in the Profile menu,
and badges deleted along with a profile reset. Example badges, all from data the profile already
keeps: first level finished, each tier completed, 50, 100 and all levels finished, a perfect level
(no mistakes, no assists), 10 perfect levels, a tier with no assists, a shaped knot, all knots, the
Reference Knot. Which badges count, and their names, are settled in delivery.

Out of scope: any network call, a badge page on the site, leaderboards, streaks or any badge that can
be lost by taking a break, and any change to scoring or the rules.

Standalone boundary: with every later item canceled, this is a complete offline feature. "No account,
no tracking and no visitor ID" stays true.

## Future Health

Key earned badges by stable badge id, so ps-003 can merge them into an online account later. Badges
are recorded, not re-derived, so a later board rebuild or catalog change never takes one away; a badge
whose rule later names more levels (for example "all levels") is still kept by players who earned it.
Constitution Principle VI applies: existing profiles and saves keep loading, and a corrupt profile
follows the existing recovery behavior.

## Dependencies and Decisions

Depends on ps-001 (complete). Decided by the owner on 2026-12-03:

- Badges stay on the device, in the existing profile.
- A badge, once earned, is kept with its date.
- No streaks: badges reward progress and skill, never returning on a schedule.

Known limit to state to players: badges live only in that browser or install, clearing site data
removes them, and Safari may clear site-written storage after a period without a visit.

## Completion Expectations

Earning a badge shows a notice once, and the badge is still there after a restart on desktop and a
reload in the browser and on the owner's phone. A version 1 profile loads and is granted the badges
its progress qualifies for. A reset removes badges. Nothing leaves the device. Required regression
gates and smoke tests pass. It should teach whether badges give the owner (and later, playtesters) a
reason to come back, which informs ps-008.
