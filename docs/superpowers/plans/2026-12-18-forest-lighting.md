# Forest Lighting Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Apply a versioned forest lighting setup when the server starts: a low warm sun, green-tinted shade, haze and sun glow.

**Architecture:** One service with a table of values, called from `Main` at boot. There are no rules, so there is no Inventory change.

**Tech Stack:** Luau `--!strict`, Argon, Studio MCP.

**Spec:** `docs/superpowers/specs/2026-12-18-forest-lighting-design.md`

## Global Constraints

* `Lighting.Technology` is set by hand to `Future`. The script can't set it, and the README says so.
* No day–night cycle.

## Review Focus

1. **Shade too dark to find trees.** Screenshot from deep in the forest. Trunks must be clearly visible.
2. **Effects doubled.** Running `apply()` twice, or the place already having effects, must leave one of each.

---

### Task 1: LightingService

**Files:**
* Create: `src/Server/Services/LightingService.luau`
* Modify: `src/Server/Main.server.luau`, `README.md`

**Interfaces:** Produces `LightingService.apply()`, called once in `Main` after `PlotService.init()`.

- [ ] Implement `apply()`. It sets the Lighting properties from a `SETTINGS` table and creates or reuses one child of each effect class, by class name.
- [ ] Add the README setup line: set Lighting → Technology to Future by hand.
- [ ] Playtest:
  * `all passed` in Output.
  * One of each effect under `Lighting`.
  * Screenshots at the clearing, deep in the forest, and facing the sun.
- [ ] Tune `SETTINGS` by eye against the goals. Repeat the screenshots.
