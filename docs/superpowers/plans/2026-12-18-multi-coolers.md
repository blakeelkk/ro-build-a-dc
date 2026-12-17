# Several coolers per rack: plan

**Spec:** `docs/superpowers/specs/2026-12-18-rack-cooling-design.md`, section "Revision". Executed inline on `feat/rack-cooling`.

1. **Config.** `unit` on cooling items, Thermonuclear Cooling, Liquid Cooling to 1,300. `RackPlacement.coolers: {string}?` replaces `cooler`. `Config.CoolerOutput(coolerId, rackId)` (half per tier gap), `Config.CoolerLayout(rackId, coolers)` → list of `{ id, face, offset, size }` in the rack's own frame, or nil if one doesn't fit. `ComputeStats` sums `CoolerOutput`. Remove `CoolerMount`. SelfChecks: tier rule numbers, 2 fans fit a rack_frame top and a third doesn't, 3 tanks fit a quantum back, sides share between AC and liquid.
2. **Inventory.** `fitCooler` appends when the layout fits, else "No room on this rack"; `removeCooler(data, anchor, index)`; `placedCount`, `sell` and `repair` read the list; repair converts `cooler`. SelfChecks: fit twice, no room, take off by index, sell, old `cooler` converts.
3. **Requests and panel.** `removeCooler` takes the index; state sends `coolers`; the panel lists each cooler with its cooling here and Take off, and Fit per inventory cooler (or "No room").
4. **Drawing.** `PlotService` draws `CoolerLayout` spots, scaling templates evenly; side spots on −X turned half round; liquid and Thermonuclear get a `PointLight`.
5. **Model.** Thermonuclear in `coolers.py`; upload only after the owner's yes; template `cool_thermo`; liquid template turned so every side template faces +X.
6. **Playtest** with screenshots, self-checks, docs.
