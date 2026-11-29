# Release 0.1.0 — summary (2026-11-29)

First release; no prior tag, so the window is the full history (240 commits, 2026-09-26 to 2026-11-29).

## Gates (Godot 4.4.1, main at 605bfef)

- Editor validation: passed
- `run_regressions.py`: passed
- `run_puzzle_regressions.py`: passed
- Web `npm run check`: 0 errors, 62 of 62 tests passed
- Knowledge build (`build_knowledge_index.py --check`): passes
- Site-audit knowledge scope: no open KNOW1-KNOW9 findings (record archived under `audit/2026-11-29_results.md`)
- Not run: desktop smoke test, web export, browser smoke test

## Archived

Manifest: `release/archive-manifest-0.1.0.json` (34 items, 830 files, validate OK).

- 19 complete specs (001-004, 006-010, 012-014, 016-022)
- All audit and PR-review records present at release time
- 12 files that referenced the moved paths now point at the archived copies

## Left in place for a decision

- Orphaned and not Complete: specs 005, 011, 023 (untracked) and `master`; quickfix 015
- Uncategorized work areas (no taxonomy registry): `development`, `governance`, `research`, `templates`
- Roadmap item `ps-001` (complete) was not included in the archive

## Version

`project.godot` already read 0.1.0; no source version file needed a bump. `.devspark/VERSION` is the
framework stamp and is unchanged.
