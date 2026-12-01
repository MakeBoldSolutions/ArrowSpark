---
title: "A Reason to Come Back"
part: 13
slug: a-reason-to-come-back
description: "Three weeks that turned a set of levels into a game you can return to: a profile that stays on your device, five difficulty tiers, 170 new levels including sixteen shaped knots, a first numbered release, a lighter first load, and a written vision and roadmap for what comes next."
spoiler: false
status: published
sources:
  - label: "Local player profile pull request"
    url: https://github.com/MakeBoldSolutions/ArrowSpark/pull/20
  - label: "Mobile keyboard fix and profile score stats"
    url: https://github.com/MakeBoldSolutions/ArrowSpark/commit/2eb58a22f8c6b5b92af6e7af2ef620d619362a76
  - label: "The 34 levels regrouped into five difficulty tiers"
    url: https://github.com/MakeBoldSolutions/ArrowSpark/commit/80800b776c5851a8c05c1a77d3e73714afe31931
  - label: "Tier groups in Level Select; Play starts at the first level"
    url: https://github.com/MakeBoldSolutions/ArrowSpark/commit/4c18abcb16b009fdc97d5e61ad1e7896cf9cc292
  - label: "Generator depth lever and 45 Advanced levels pull request"
    url: https://github.com/MakeBoldSolutions/ArrowSpark/pull/21
  - label: "45 Expert and 10 Intermediate levels pull request"
    url: https://github.com/MakeBoldSolutions/ArrowSpark/pull/22
  - label: "Fifty levels on each hard tier, with ski-run names, pull request"
    url: https://github.com/MakeBoldSolutions/ArrowSpark/pull/28
  - label: "Release 0.1.0 pull request"
    url: https://github.com/MakeBoldSolutions/ArrowSpark/pull/24
  - label: "Release 0.1.0 changelog"
    url: https://github.com/MakeBoldSolutions/ArrowSpark/blob/0437f45eb511ef837fad75fb4ec7399481e73038/CHANGELOG.md
  - label: "Release, build id and build time in the site footer"
    url: https://github.com/MakeBoldSolutions/ArrowSpark/commit/6caeaed66e17441374bb1e7cbae2d86fb26a3269
  - label: "Compressed first load pull request"
    url: https://github.com/MakeBoldSolutions/ArrowSpark/pull/25
  - label: "Knot measure pull request"
    url: https://github.com/MakeBoldSolutions/ArrowSpark/pull/31
  - label: "Knot generator and sixteen shaped knots pull request"
    url: https://github.com/MakeBoldSolutions/ArrowSpark/pull/33
updated: 2026-12-01
---

[Part 12](/story/now-its-your-turn/) ended with a request: play it, then tell me what you think. This part covers what happened while I waited, between November 8th and November 30th. The short version is that I stopped treating ArrowSpark as one hard level with a ramp in front of it and started treating it as a game somebody might come back to.

## Choosing the next stretch

The evidence-first path was the obvious one: get outside players, see what they do, and only then build. I chose the other path. The game and its rules were settled and playable, and what was missing was the ordinary stuff of a game: somewhere to keep your progress, and enough levels to keep going.

That is the second time this series has gone ahead of its evidence. [Part 11](/story/from-one-level-to-a-game/) named the first, when the generator arrived before the players did. I wrote this one down as a decision with its reason, so it can be checked later rather than forgotten.

I made a second choice inside the first. Saved progress could have meant online accounts. That means picking a sign-in provider, writing a privacy policy and changing the Play page's promise of "no account, no tracking". So the profile came first and stays on your own device. Accounts wait until there is a reason to build them.

## A profile that stays on your device

Since November 8th, the game keeps a small profile: a name you choose, the levels you have finished, your best result on each, and a few play counts. It lives in the game's own storage, which on the web is your browser's, and it is never sent anywhere. Continue picks up after the last level you finished. Level Select shows "Best N of M" under each finished level, and a Profile menu lets you rename it, see a summary or delete it.

Two details matter more than they look. A profile that can't be read is copied aside to a recovery file rather than thrown away. And only finished attempts are saved, never a board half played, so a crash can't leave you with a broken save.

The phone found the first bug the next morning. Typing a name opens the on-screen keyboard, and the keyboard shrinks the visible page. On a portrait Pixel that pushed the screen under the height the Play page admits, so the page hid the game, which closed the keyboard. You couldn't type your name. The fix judges a touch screen by its height before the keyboard opened, as long as only the height shrank. The commit says plainly that it was not yet checked on a real phone. I confirmed it on the Pixel the day after.

## Five tiers instead of four histories

The level groups still described how the project was built: Foundations, Puzzle Lab, ArrowSpark Levels and Generated Levels. Those names mean something to me and nothing to a player.

On November 9th every level moved into one of five difficulty tiers: Getting Started, Intermediate, Advanced, Expert and Master. Each level was placed by what `PuzzleAnalyzer` measures, mainly how deep its chain of dependencies runs and how many arrows can move at the start, rather than by feel. Level ids and boards did not change, so a saved profile reads exactly as before. Play now starts at the first level of Getting Started.

The regroup also showed how lopsided the game was. Of the 34 levels, 28 fell into the two easiest tiers.

## A hundred more, at the hard end

So the new levels went to the top. The generator from Part 11 could only reach about 20 arrows at moderate density, so it got one new setting, a depth bias. When it places an arrow, it sometimes puts the head right in front of the current chain, so the chains of "this arrow first, then that one" grow longer. Older recipes without that setting still rebuild their boards byte for byte.

From recipes in the repository it built:

- **45 Advanced levels**, 30 to 69 arrows, density 0.5 to 0.8, dependency depth 7 to 16. I played a sample of them and approved the difficulty.
- **45 Expert levels**, 72 to 111 arrows, density 0.80 to 0.88, depth 12 to 22.
- **10 more Intermediate levels**, 10 to 24 arrows.

That brings the catalog to 134. I have to be exact about the evidence. The Advanced sample was played and accepted. For the Expert and new Intermediate sets I asked for the work to be merged, and the sample play was not separately recorded. All of them are proven solvable and rebuild from their recipes, which shows they are valid. It doesn't show they are any good.

The gates felt the size too. The catalog check had been printing one PASS line per assertion, and at 134 levels that output alone took minutes. It now prints a total, and the densest generated boards are sampled rather than exhaustively replayed. The puzzle gate takes about three and a half minutes, up from under half a minute.

At that point Master held one level, the Reference Knot.

## Fifty on every hard slope

On November 29th the three hardest tiers were filled to 50 levels each, which brings the catalog to 188. The generator didn't need a new setting for this, only bigger boards and a different rule for when to stop. It now keeps placing arrows until no more fit, so every generated board in those tiers is 84 to 92 percent full. The boards grow tier by tier, from 11 by 10 up to 28 by 22:

- **Advanced**: the 47 generated levels were rebuilt, now 29 to 73 arrows.
- **Expert**: the 48 generated levels were rebuilt, now 67 to 121 arrows.
- **Master**: 49 new levels, 122 to 189 arrows, and the Reference Knot stays the last of them.

Rebuilding has a cost. The Advanced sample I approved was of the old boards, and those boards are gone. A saved best on a rebuilt level no longer counts, because the board it was set on has changed. None of the new boards had a recorded sample play before they were merged.

They also got names. The three tiers are runs on one giant ski mountain. Advanced levels are the black runs, Expert levels the double-black steeps, and Master levels the summits. Each name is an archery pun on the terrain, so the mountain has Quiver Me Timbers, Couloir Me Crazy and Kilimanjarrow. A small script picks the names the same way every time, keeps every one unique, and checks the recipes and packs still carry them. Dense Weave, Almost a Knot and the Reference Knot keep the names the story already uses.

Full is not the same as hard, though. A generated Master board packed to the edge has more arrows than the Reference Knot and still leaves 15 to 25 moves open at the start, so a player has plenty of choices. The Reference Knot is 92 percent full and leaves only a handful. The generator can make a board bigger, but not yet that tight. The puzzle gate grew again too, to about four and a half minutes, and the catalog check got its own longer time limit.

## A first numbered release

On November 29th the project got its first version number, 0.1.0, with a changelog. The changelog lists what is in the game and, in its own section, the known limits. The site footer now shows the release, the build and when it was built, so a screenshot or a bug report can say exactly which game it came from.

The same day I wrote down where this is meant to go. That is a short product vision, and a roadmap I checked against the code rather than against my memory of it. The [Journey](/journey/) carries both in plain words.

## A lighter first load

The first load is the next thing a new player meets, and it was slow. The game engine is a 43.7 MB file, and the host sends it as it is, without compressing it. So the build now writes compressed copies next to it, and the game's loader fetches those and unpacks them as they arrive. A browser that can't unpack them, or a copy that fails to load, falls back to the plain file.

That change went live on November 29th. The deployed site now sends a 9.5 MB engine and 1.0 MB of game data, about 10.5 MB in all, where it used to send about 45 MB. I checked that the live site serves the compressed files. I have not timed a first load on a phone, so how much faster it feels there is still unmeasured.

## Measuring the knot, then tying it

Bigger boards still felt repetitive to play. When many arrows are free at once, you just pick them off, and nothing needs untangling. So on November 30th the analyzer got a new measure. It plays each board twelve times with random legal moves and counts how many arrows are free to move at every turn.

The numbers confirmed the feeling, and they ran the wrong way. The tiers get looser as they climb. A typical Getting Started board has about two arrows free at each turn, Advanced about six, Expert about nine and the generated Master boards about eleven. The Reference Knot has four and a half. The biggest boards had the most free choices.

A number the generator can read is a number it can aim for. The generator learned a second way to place arrows. It lays the long lines first, puts each one where it blocks the most arrows that are still free, and grows the knot outward from the middle. It can also work inside a shape. The cells outside the shape stay empty, so the rules and the level format didn't change.

Sixteen of these knots now sit in Master, two each of square, circle, hexagon, cross, diamond, heart, star and arrowhead. They come after the summit boards and before the Reference Knot, which brings the game to 204. Each has 100 to 124 arrows, and they average from about one and a half to just over four free arrows per turn. The tightest, Square Knot, has 62 turns in a row with only one arrow free. They join the tier rather than replacing anything, so no saved best was lost. The star and arrowhead boards are large, up to 68 by 59 cells, and much of that is empty space around the shape.

## What this part does not claim

- **It does not claim anyone else has played the new levels.** The one Advanced sample I approved was of boards that have since been rebuilt.
- **It does not claim the generated levels are good.** All 174 are valid and solvable, and none of the current boards has a recorded sample play.
- **It does not claim the knots are harder.** The measure shows they leave fewer arrows free at each turn. Nobody has played one yet, and the largest have not been tried on a phone.
- **It does not claim the profile follows you.** It lives in one browser on one device, and clearing that browser's storage removes it.
- **It does not claim the game loads quickly.** The download is about a quarter of its old size, and the first load has not been timed on a phone.
- **It does not claim iPhone support.** An informal test on one iPhone, held upright, found the game playable. It was not a structured test.

## What it taught us

1. **Going ahead of the evidence is a decision, not a drift.** Write it down with its reason, and it can be checked.
2. **The smallest version of a feature can avoid the hardest decision.** A local profile gave players saved progress without choosing a sign-in provider.
3. **The phone finds what the desktop can't.** The keyboard bug existed only on a real touch screen.
4. **Scale shows up in the tests first.** A hundred levels cost nothing to play and minutes to check.
5. **Bigger is not harder.** Until the knot was measured, the generator made boards larger and looser. A number it could aim at is what let it make them tighter.

The request from Part 12 still stands. [Play it](/play/), and tell us what you think. A returning player now keeps their place.
