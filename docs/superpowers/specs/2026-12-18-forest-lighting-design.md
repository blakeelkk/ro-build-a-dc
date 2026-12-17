# Forest lighting pass (short design)

* **Date:** 2026-12-18. Approved in chat: "start with your idea and iterate from there".
* **Why:** the forest should feel dense, vivid and alive, with sunlight breaking through the canopy as in a real forest. Today it gets dark under the thick canopy (handover 2026-12-18), and the lighting is unversioned Studio settings.
* **Goals:**
  * Light comes in low and warm.
  * Shade reads green, not black.
  * The distance fades into haze.
  * Facing the sun gives a glow.
* **Non-goals:**
  * Fake light-shaft beams. These are the next step if the result still lacks visible beams.
* **Anti-goals:**
  * A forest too dark to find trees in.
  * A noticeable frame-rate drop on phones.
* **Approaches:**
  1. Settings by hand in Studio. Rejected: unversioned, and breaks the files-are-the-source rule.
  2. A server script applies the lighting at start. **Chosen.**
  3. Per-player client settings. Rejected: nothing varies per player yet.
* **Design:**
  * A new `src/Server/Services/LightingService.luau` sets `Lighting` properties. It creates or reuses one each of `Atmosphere`, `SunRaysEffect`, `BloomEffect` and `ColorCorrectionEffect` under `Lighting`. `Main` calls `LightingService.apply()` at start.
  * The values live in one table at the top of the file, tuned by eye with screenshots.
  * `Lighting.Technology = Future` can't be set by a script. It is set by hand once, and the README setup steps say so.
* **Day and night** (added 2026-12-18, at the author's request):
  * A day lasts `Config.DayCycleMinutes` = 20 real minutes and starts at sunrise (`DayStartClockTime` = 6).
  * `Config.ClockTimeAt(serverTime)` gives the time of day. `src/Client/DayCycleController.luau` sets `Lighting.ClockTime` from `workspace:GetServerTimeNow()` every frame. Every player sees the same sun, it moves smoothly, and nothing is sent over the network.
  * The server no longer sets `ClockTime`.
* **Light through the forest** (tested 2026-12-18):
  * The canopy is closed, so the floor of an unchopped forest stays shaded at every sun height.
  * Around midday, felling one tile's worth of trees lights the floor where they stood. With a morning sun, light crosses several crowns, so it takes a long lane of felled trees.
  * Fewer shadows from filler trees and narrower crowns were both tried and dropped. This plot had no filler trees, and narrower crowns made the trees much shorter without opening the canopy.
* **Left to the builder:** the exact numbers.
