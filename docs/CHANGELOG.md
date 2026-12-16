# Changelog

One line per release: git tag, Roblox place version, save version, and what changed.
Saves from v0.1 to v0.3 live in `DataCenter_test` and are wiped before v0.4, which moves to `DataCenter_live`.

| Tag | Place version | Save version | Change |
| --- | --- | --- | --- |
| v0.4 | not yet published | 1 | Manual placement: racks bought into the inventory and placed by hand on cleared tiles through a see-through preview (T1–T2 1×1, T3–T4 1×2 turnable, T5 2×2), picked up with a prompt; a tier-N rack has N slots and a tier-N server fills N; servers placed from a rack panel opened at the rack; wood stand and spawn moved outside the plot front; tutorial gains a "place your rack" step (9 steps); `save_v1` rewritten to the new rack format (still unpublished, so `SaveVersion` stays 1). Tutorial and shared zone: 8-step popup tutorial with skip, arrows and highlights; leaderboard shows lifetime earnings (`Earned`); swings on a neighbour's plot logged; AnalyticsService economy and onboarding events; example save `save_v1` checked on every Studio run; `/loadsave` and `/skiptutorial`. **Store switched to `DataCenter_live`: tester saves from v0.1 to v0.3 are wiped.** |
| v0.3 | not yet published | 1 | Forest: $0 start, 7 × 7 tile grid with trees by ring, one rack per cleared tile (floor space removed), Hand Axe / Steel Axe / Chainsaw, wood sold at a stand on each plot, hit sound, chips, tree fall and "tile cleared" pop; wood count in the HUD and an Axes shop tab. |
| v0.2 | not yet published | 1 | Power and heat: generator and cooling shop tabs (12 of each at most), placing needs spare power, a needed generator can't be sold, overheating slows income (20% floor) and turns server panels red, HUD power bar, heat and overheat banner; repair takes out servers beyond the power. |
| v0.1 | not yet published | 1 | Core loop: buy racks and servers, place servers in racks (1.5× when tiers match), income per second, floor space, offline earnings at 20% for up to 8 hours, HUD, shop and inventory UI, Studio debug commands. |
| v0.0 | not published | 1 | Foundations: saving with ProfileStore, 6 plots, request rate limits, logging, self-checks. |
