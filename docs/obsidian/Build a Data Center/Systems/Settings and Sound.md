---
type: system
status: built
version: v0.4
updated: 2026-12-23
tags:
  - build-a-data-center
  - system
---

# Settings and Sound

## The settings button

A small slanted gear (the settings icon on a dark square) sits in the top bar, just right of Roblox's chat button. It opens a steel Settings popup in the middle of the screen with three volume sliders: **Animal noises**, **Ambience** and **Sound effects** ([[UI and Style]]). On a short screen the popup shrinks to fit and its list scrolls.

- **Code:** `src/Client/SettingsController.luau`.
- **Placement:** the gear's ScreenGui uses `ScreenInsets = TopbarSafeInsets`, so Roblox puts it in the top bar's free space after its own buttons, wherever those are. It's 44 px, the size of Roblox's own top bar buttons.
- **Sliders:**
  - Press or drag anywhere along the 44 px tap area around the track.
  - Its own slider, not the kit's: it saves only when you let go, and follows the saved volume on join.
  - The volume changes at once while dragging.
  - Letting go sends all three volumes to the server with `SaveSettings` ([[Remotes and Security]]).
- **Saving:** the server checks the values (real numbers, clamped to 0–1) and keeps them in the save as `settings` ([[Save System]]). On join they are copied to the player attributes `AnimalVolume`, `AmbienceVolume` and `EffectsVolume` for the client to read. A self-check covers the checks and the old-save default.
- **Server code:** `src/Server/Services/SettingsService.luau`.

## Sound groups

`src/Client/AudioController.luau` makes three SoundGroups in SoundService, and the sliders set their volumes:

- **Animals:** every animal's call ([[Map and Terrain#Wildlife]]).
- **Ambience:** the forest bed below.
- **Effects:** the axe hits (the server marks each with an `Effect` attribute, and every client puts it in this group) and the chainsaw loop (volume 0.12, which levels its steady roar with a chop's peak). Also the UI's click, till and refusal sounds (`UIKit.play`, IDs in the style guide's section 7.1).

## Forest ambience

Two free Pro Sound Effects loops, in the style of a dense rainforest soundscape (birds near and far, insects, frogs). The owner's reference was a YouTube demo of the commercial "Amazon Jungle" sound library; its recordings aren't in the game.

| When | Sound | ID | Volume |
| --- | --- | --- | --- |
| Day | Jungle Ambience 3: near and distant birds, squawks, insects | 9112800896 | 0.45 |
| Night | Jungle Frogs 3: night frogs and insects | 9112808138 | 0.4 |

- **Crossfade:** the two crossfade with the day cycle, over 1.5 game hours either side of dusk (19:00) and dawn (5:30), the same times the owls come and go (`Config.NightStart`, `Config.NightEnd`).
- **Heard everywhere:** they play in SoundService, not in the world, so they sound the same everywhere on the map.
