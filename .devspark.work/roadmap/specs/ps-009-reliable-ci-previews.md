---
id: ps-009
title: Reliable CI and PR previews
status: active
order: 15
depends_on: []
delivery:
  - "PR #27 (f9a7c4e): pull requests build and check but no longer deploy previews (one free-plan slot)"
  - "PR #35 (16cd762): retry of the known import crash in tests/run_puzzle_regressions.py"
---

# ps-009: Reliable CI and PR previews

## Outcome

A failed CI run means something is wrong. (The original second half, a working site preview for every
pull request, was dropped on 2026-11-29: the free Azure plan has one slot, used by production.)

## Current Reality

As of `16cd762` (2026-12-10): the crash is one known Godot 4.4 bug, not two. On PR #31 (Azure workflow) and PR #33
(regression workflow) the log is the same: `editor/progress_dialog.cpp` errors ("Do not use progress
dialog (task) while flushing the message queue"), then "handle_crash: Program crashed with signal 11",
and Godot's crash handler aborts, so Python sees SIGABRT. It happens in the real-project `--import`
step of `tests/run_puzzle_regressions.py`, after the pure checks pass and before any scene check. The
launcher now retries that exact crash (both log markers, import step only) up to twice, each retry
shown as a GitHub Actions warning; any other import failure or crash still fails at once. Verified by
a simulation with the real CI log text and by the full local gate, and merged in PR #35 (2026-12-02).
The two regression runs since (the PR and its merge to `main`) passed without the crash, so a retry
on a real CI crash has not been seen yet; nothing else has run the gate since. The Azure workflow's own fresh-copy editor validation already tolerates its first
launch. The preview half is settled by
decision instead of a fix: the free Azure Static Web Apps plan has one slot, used by production, so
since PR #27 pull requests build and run every check but never deploy, and no red check comes from
preview uploads any more. What remains of this item is seeing the retry absorb a real CI crash. The staging-environment
cleanup in scope below no longer matters while pull requests do not deploy.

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
