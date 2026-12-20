---
type: system
status: built
version: v0.4
updated: 2026-12-21
tags:
  - build-a-data-center
  - system
---

# Lighting and Sky

- **Lighting** is set once at server start by `src/Server/Services/LightingService.luau`: a warm morning sun, green-tinted shade, haze for depth (`Atmosphere`), sun rays, bloom and colour correction. Design: `docs/superpowers/specs/2026-12-18-forest-lighting-design.md`.
- **Day and night:** one full day takes `Config.DayCycleMinutes` (20). The time comes from the server's clock (`Config.ClockTimeAt`), so every player sees the same sun. The client moves it every frame (`src/Client/DayCycleController.luau`), so the sun glides instead of stepping.
- **Clouds:** a `Clouds` object under `Terrain` (cover 0.55, density 0.6), drifting on a light `Workspace.GlobalWind` of (6, 0, 3). Only the clouds feel that wind: grass blades are off, and the particles don't opt in with `WindAffectsDrag`.
- **Set by hand in Studio** (scripts can't): `Lighting.Technology = Future`, and `Terrain.Decoration` off ([[Map and Terrain]]).

> [!tip] Screenshots at night
> The day cycle sets the time every frame, so a playtest is often at night. Overriding `ClockTime` from a test script doesn't hold. Wait for daytime, or temporarily change `Config.DayStartClockTime`.
