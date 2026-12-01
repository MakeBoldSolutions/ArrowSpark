---
id: ps-009
title: Reliable CI and PR previews
status: active
order: 15
depends_on: []
delivery:
  - "PR #27 (f9a7c4e): pull requests build and check but no longer deploy previews (one free-plan slot)"
---

# ps-009: Reliable CI and PR previews

## Outcome

A failed CI run means something is wrong. (The original second half, a working site preview for every
pull request, was dropped on 2026-11-29: the free Azure plan has one slot, used by production.)

## Current Reality

As of `45dc94a` (2026-12-01): the Godot `--import` step still crashes now and then and passes on
re-run with no code change: signal 11 on PR #31, and SIGABRT (signal 6) on PR #33, both after every
gate had passed. A retry guard must cover both signals. The preview half is settled by
decision instead of a fix: the free Azure Static Web Apps plan has one slot, used by production, so
since PR #27 pull requests build and run every check but never deploy, and no red check comes from
preview uploads any more. What remains of this item is the import crash.

## Scope and Independence

In scope: making import reliable or making the known crash retry safely without hiding real failures,
and clearing stale staging environments with a way to keep them from building up.

Out of scope: changing what the gates test.

Standalone boundary: with later items canceled, CI is trustworthy on its own.

## Future Health

Profile and level work will add more gates and longer runs, so a false red becomes more expensive. A
retry must only cover the identified crash, so a real import failure still fails the run.

## Dependencies and Decisions

No delivered prerequisites. Clearing the staging environments needs the owner's Azure access. Check
why previews from closed pull requests are not being removed before adding anything new.

## Completion Expectations

A real import failure still fails the run and the known crash no longer does. (Previews: dropped on
the free plan, 2026-11-29; they come back only with a paid plan or another host.)
