---
type: workflow
status: active
updated: 2026-12-24
tags:
  - build-a-data-center
  - workflow
---

# Repo and Tooling

- **Repo:** GitHub `blakeelkk/ro-build-a-dc` · main branch `dev`. Work on a `feat/...` or `docs/...` branch and merge into `dev` through a GitHub pull request, as every change since #15 has. Commit and push only when asked, and **fetch `origin/dev` before starting**. The repo has no automatic checks, so the self-checks in a playtest are the only gate ([[Logging and Self-checks]]).
- **Studio place:** "Build a Data Centre [DEV]" (Team Create, place 106851535833226).
- **Sync:** Argon syncs `src/` into Studio ([[Decision - Repo is the source of truth]])
  - `src/Shared` → ReplicatedStorage
  - `src/Server` → ServerScriptService
  - `src/Client` → StarterPlayerScripts
  - Run `wally install`, then `argon serve` from the repo root (serves on `localhost:8000`), then Connect in Studio's Argon plugin.

> [!warning] Argon can miss changes, or sync backwards
> Argon has missed file edits and branch switches, so Studio kept running old scripts. It has also synced from Studio back to disk and undone edits. After editing, check the script's `Source` in Studio matches the file; if not, save the file again or restart `argon serve` and reconnect.
> - It can leave **duplicate copies** of a script in Studio, and a stale one can run instead of the synced one (a stale `BuildController` did, 2026-12-22). Delete stale duplicates in Studio.
> - It also rewrites files with different **line endings**, so `git status` shows them modified with no real change. Check with `git diff --ignore-cr-at-eol`; if empty, `git checkout -- <file>` loses nothing.
> - On 2026-12-23 `argon serve` stopped noticing edits after running for hours: the plugin said "Synced" but sent old scripts, and saving the files again didn't help. **Restarting `argon serve`** did.
> - Keep **one Argon plugin** installed, the version that matches the server (2.0.23). The Creator Store copy was 2.0.17, and it's easy to connect the wrong one: check the version number in the panel.
> - **One person connects Argon to the shared place at a time**, after pulling the latest `dev`. On 2026-12-23 the place filled with 21 December scripts while two people were in the session, and some modules ended up there twice. Before a playtest or publish, check that Studio's scripts match the repo and that none is doubled.
> - On 2026-12-22 it wrote pre-warehouse copies of three server services back to disk, which broke the game until they were restored from git.

- **Packages:** Wally. ProfileStore goes in `[server-dependencies]` → `ServerPackages` ([[Decision - Use ProfileStore]]).
- **Models:** Blender 5.3 with the Blender MCP; scripts in `tools/blender/` ([[Voxel Models]]). If the MCP isn't connected, Blender runs headless: `blender.exe -b --factory-startup --python <script> -- export`.
- **UI art and checks:** `tools/ui/` ([[UI and Style]]). `make_sprites.py` draws the sprites with Pillow (`py -m pip install --user pillow`); `render_icons.py` renders the icon models in `tools/blender/models/icons/` (built with the faceted stud models skill) to PNGs; `render_item_icons.py` renders the shop item icons; `gallery.luau` and `sweep.luau` run in a playtest to show every part and to list layout problems.
- **Studio MCP:** Claude drives Studio (run Luau, playtest, screenshots, Open Cloud uploads, save the place). Testing tips are in the latest handover in `docs/handovers/`.
- **PDF reader:** Poppler, so Claude can read PDF pages as images.

## Current state (2026-12-24)

- Everything up to [[v0.5 Building]] is merged into `dev`, through PR #36. What each pull request did is in the latest handover.
- Nothing is published yet, so v0.4 and v0.5 will go out together. Before publishing: set Max Players to 8 and turn on API access in Studio, then run the README's release checklist.
- Leftover design-stage files sit in the repo root: `concepts_brief.md` and the six `*_report.md` review reports.

> [!todo] To do
> - Delete the review reports once nobody needs them; move `concepts_brief.md` to `docs/designs/` (C29).
