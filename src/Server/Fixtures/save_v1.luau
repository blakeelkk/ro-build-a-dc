--!strict
-- Example save, version 1 (the first public layout, v0.4). Never edit it once v0.4 is published:
-- the self-checks upgrade it to the current version on every Studio run, so it proves old saves still load.
-- (Rewritten in place for manual placement while v0.4 was still unpublished.)
-- A mid-game player: three racks of different tiers and sizes, spare servers, extra cleared tiles.
-- Racks are keyed by their anchor tile; servers by their start slot.
-- Power 45 for 36 drawn; cooling 55 for 47 heat.

return {
	version = 1,
	cash = 1234.5,
	lifetimeEarned = 9876.25,
	lastSeen = 1797000000,
	items = {
		rack_frame = 1,
		rack_small = 1,
		rack_standard = 1,
		srv_basic = 3, -- two wait in the inventory
		srv_blade = 2, -- one waits in the inventory
		srv_gpu = 1,
		gen_diesel = 1,
		gen_solar = 1,
		cool_fan = 1,
		cool_ac = 1,
	},
	placements = {
		p1 = "gen_diesel",
		p2 = "gen_solar",
		c1 = "cool_fan",
		c2 = "cool_ac",
		["3,4"] = { rack = "rack_small", turned = false, servers = { ["1"] = "srv_blade" } },
		["4,4"] = { rack = "rack_frame", turned = false, servers = { ["1"] = "srv_basic" } },
		["5,4"] = { rack = "rack_standard", turned = false, servers = { ["1"] = "srv_gpu" } }, -- covers 5,4 and 5,5
	},
	clearedTiles = { ["3,4"] = true, ["4,4"] = true, ["5,4"] = true, ["4,5"] = true, ["5,5"] = true },
	wood = 12,
	tool = "axe_steel",
	tutorialDone = { chop = true, sellWood = true, buyRack = true, placeRack = true, buyServer = true, placeServer = true, power = true },
}
