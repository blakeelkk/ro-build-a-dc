---
type: workflow
status: active
updated: 2026-12-16
tags:
  - build-a-data-center
  - workflow
---

# Repo and Tooling

- **Repo:** `C:\Users\Dee\BuildADataCentre` · GitHub `blakeelkk/ro-build-a-dc` · main branch `dev`
- **Sync:** Argon/Rojo syncs `src/` into Studio ([[Decision - Repo is the source of truth]])
  - `src/Shared` → ReplicatedStorage
  - `src/Server` → ServerScriptService
  - `src/Client` → StarterPlayerScripts
  - Run it with `argon serve` from the repo root (serves on `localhost:8000`), then Connect in Studio's Argon plugin.

> [!warning] Argon can miss changes
> On 2026-12-16 Argon missed a file edit, and later missed the files a branch switch and merge changed back. Studio kept running old scripts, so a self-check failed even though the code on disk was right. After switching branches or merging, check that Studio has the new code; if it doesn't, save the file again or restart `argon serve` and reconnect.
- **Packages:** Wally. ProfileStore goes in `[server-dependencies]` → `ServerPackages` ([[Decision - Use ProfileStore]])
- **PDF reader:** Poppler, installed 2026-12-16 so Claude can read PDF pages as images.

## Current state (2026-12-16)

- Code is still the Argon template (hello-world prints). Nothing built yet.
- The design PDF was merged into `dev` (PR #3).
- On branch `docs/game-design-doc` (already merged), **uncommitted**:
  - `docs/designs/build-a-data-center-v0.4.md`
  - `concepts_brief.md`, `design_draft.md`
  - the six review reports
- `wally.lock` is missing, though a commit says it's tracked.

> [!todo] To do
> - Commit the design doc on a fresh branch from `dev`.
> - Delete `design_draft.md` and the review reports once the doc is fixed; move `concepts_brief.md` to `docs/designs/` (C29).
