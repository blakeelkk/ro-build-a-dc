---
type: workflow
status: active
updated: 2026-12-18
tags:
  - build-a-data-center
  - workflow
---

# Repo and Tooling

- **Repo:** GitHub `blakeelkk/ro-build-a-dc` · main branch `dev`. Work on a `feat/...` branch, merge into `dev` with `--no-ff`, delete the branch. Push only when asked. Some work has also come in through GitHub pull requests into `dev` (#12–#14), so **fetch and merge `origin/dev` before pushing**.
- **Studio place:** "Build a Data Centre [DEV]" (Team Create, place 106851535833226).
- **Sync:** Argon syncs `src/` into Studio ([[Decision - Repo is the source of truth]])
  - `src/Shared` → ReplicatedStorage
  - `src/Server` → ServerScriptService
  - `src/Client` → StarterPlayerScripts
  - Run `wally install`, then `argon serve` from the repo root (serves on `localhost:8000`), then Connect in Studio's Argon plugin.

> [!warning] Argon can miss changes, or sync backwards
> Argon has missed file edits and branch switches, so Studio kept running old scripts. It has also synced from Studio back to disk and undone edits. After editing, check the script's `Source` in Studio matches the file; if not, save the file again or restart `argon serve` and reconnect.

- **Packages:** Wally. ProfileStore goes in `[server-dependencies]` → `ServerPackages` ([[Decision - Use ProfileStore]]).
- **Models:** Blender 5.3 with the Blender MCP; scripts in `tools/blender/` ([[Voxel Models]]). If the MCP isn't connected, Blender runs headless: `blender.exe -b --factory-startup --python <script> -- export`.
- **Studio MCP:** Claude drives Studio (run Luau, playtest, screenshots, Open Cloud uploads, save the place). Testing tips are in the latest handover in `docs/handovers/`.
- **PDF reader:** Poppler, so Claude can read PDF pages as images.

## Current state (2026-12-18)

- v0.0–v0.4, manual rack placement, voxel racks, servers and trees, and eight 11 × 11 forest plots are all merged into `dev`.
- v0.4 isn't published yet. Before publishing: set Max Players to 8 and turn on API access in Studio, then run the README's release checklist.
- Leftover design-stage files sit in the repo root: `concepts_brief.md` and the six `*_report.md` review reports.

> [!todo] To do
> - Delete the review reports once the design doc is final; move `concepts_brief.md` to `docs/designs/` (C29).
