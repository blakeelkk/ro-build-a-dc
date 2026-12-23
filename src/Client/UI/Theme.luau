--!strict
-- Theme: every colour, font, size and asset the UI uses, from docs/ui-style-guide.md (section numbers below).
-- Controllers never set these by hand: they build from UIKit, which reads them here. A missing value is added here
-- and to the guide, never inline.

local Theme = {}

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

-- 2.1 base, 2.2 accents, 2.3 button meanings. Every accent gets a `<name>Dark` partner, 35% darker.
Theme.Colour = {
	Navy = hex("1E2235"),
	NavyDeep = hex("151827"),
	NavyRow = hex("262B42"),
	Line = hex("3A4160"),
	Ink = hex("141623"),
	White = Color3.new(1, 1, 1),
	Muted = hex("9AA3BF"),
	Red = hex("E5484D"),
	Blue = hex("3FAAE8"),
	Gold = hex("F2B22E"),
	Purple = hex("8A5CE6"),
	Pink = hex("EC4FA3"),
	Green = hex("6CC93E"),
	Steel = hex("5C6787"),
	Wood = hex("B07A43"),
	Badge = hex("E83B3B"),
	Ice = hex("5CCBEF"),
	Volt = hex("FFC91F"),
} :: { [string]: Color3 }
for _, name in { "Red", "Blue", "Gold", "Purple", "Pink", "Green", "Steel", "Wood", "NavyDeep", "Ice", "Volt" } do
	Theme.Colour[name .. "Dark"] = Theme.Colour[name]:Lerp(Color3.new(0, 0, 0), 0.35)
end

-- 2.4 rarity, by tier 1..6 (Common, Uncommon, Rare, Epic, Legendary, Mythical)
Theme.Rarity = { hex("D9DCE3"), hex("8ED65A"), hex("4AB4F0"), hex("A673F0"), hex("F4B53A"), hex("F06BAA") }

-- 3 type: one font; size sets the hierarchy; every text has a stroke in Ink
Theme.Font = Enum.Font.FredokaOne
Theme.Text = {
	Title = { size = 34, stroke = 2 },
	Heading = { size = 22, stroke = 2 },
	Body = { size = 16, stroke = 1.5 },
	Small = { size = 13, stroke = 1 },
} :: { [string]: { size: number, stroke: number } }

Theme.Tap = 44 -- the smallest tap target, in points (6)
Theme.Corner = 6

-- 9 assets: white sprites (tinted with ImageColor3), sliced horizontally only so slanted ends stay whole
local function sprite(id: number, slice: Rect?): { id: string, slice: Rect? }
	return { id = "rbxassetid://" .. id, slice = slice }
end
Theme.Sprite = {
	slant_button = sprite(100756883856163, Rect.new(14, 0, 114, 64)),
	slant_ribbon = sprite(125018076437542, Rect.new(14, 0, 242, 64)),
	slant_bar = sprite(117007812329714, Rect.new(11, 0, 245, 48)),
	slant_chip = sprite(87304246561923, Rect.new(7, 0, 57, 24)),
	slant_square = sprite(94956407159203, Rect.new(14, 0, 50, 64)),
	stripes = sprite(73827407978270),
	studs = sprite(106947325813018),
	dashes = sprite(88778218668233),
	badge = sprite(78061347409948),
	frost = sprite(132156592160020),
	bolts = sprite(98375370220761),
	icicles = sprite(94088832213709),
	arc = sprite(88090591855874),
} :: { [string]: { id: string, slice: Rect? } }

-- 2.6 skins, by colour name: a tab, bar, card or row in one of these colours gets its pattern and top edge, and tabs and bars a
-- shade towards the bottom. Cooling is Ice and power is Volt, everywhere.
Theme.Skin = {
	Ice = { tile = "frost", edge = "icicles", shade = hex("9FC4FF") },
	Volt = { tile = "bolts", edge = "arc", shade = hex("FFD28A") },
} :: { [string]: { tile: string, edge: string, shade: Color3 } }

Theme.Icon = {} :: { [string]: string }
for name, id in {
	axe = 71757006410465, build = 115451003515220, cash = 102195319028571, check = 132716142895523,
	clock = 114044212308237, cooler = 110917049368842, floor = 137836172610939, generator = 126263820681030,
	gift = 131934805688329, heat = 71687481203116, income = 117725977851974, inventory = 115813741250920,
	lock = 125985417930153, power = 73482740081408, rack = 134199708261069, roof = 132285407638387,
	server = 135324355260282, settings = 110202510288532, shop = 89183296926708, upgrade = 130606792661145,
	wall = 95032315090753, wood = 119272046178782,
	-- One per shop item, by item id; an item without one shows its category's
	rack_frame = 115128175441995, rack_small = 89135567478909, rack_standard = 117421367343490, rack_dense = 70945639605760, rack_quantum = 113869115594904,
	srv_basic = 104150616850184, srv_blade = 70983712183870, srv_gpu = 101401781868689, srv_ai = 118019774509053, srv_quantum = 136959773322752,
	gen_solar = 94270976770142, gen_gas = 125826052812122, gen_nuclear = 80253869376585,
	cool_fan = 71499184258821, cool_ac = 137772104096143, cool_immersion = 134246169708876, cool_liquid = 73971553919821, cool_thermo = 101349699484192,
	axe_hand = 133901304717358, axe_steel = 77349691613695, chainsaw = 114997901112351,
	wall_wood_solid = 85786857196585, wall_wood_window = 125864897497175, wall_wood_doorway = 136027191083644, wall_wood_loading = 114605203769798,
	wall_stone_solid = 134557834370923, wall_stone_window = 82136627122795, wall_stone_doorway = 78782159504764, wall_stone_loading = 108666503977168,
	wall_industrial_solid = 125979863633395, wall_industrial_window = 108656410419979, wall_industrial_doorway = 91888884182217, wall_industrial_loading = 82292645343597,
	roof_wood_flat = 73859024808854, roof_wood_skylight = 114711693903994, roof_wood_slope = 107432274251733, roof_wood_ridge = 86867187277888,
	roof_wood_outer = 127515288497980, roof_wood_inner = 136795930100756, roof_wood_gable = 73200341456275, roof_wood_eave = 84684430876904,
	roof_stone_flat = 112206261197782, roof_stone_skylight = 135618766711432, roof_stone_slope = 127098254563896, roof_stone_ridge = 113424670997311,
	roof_stone_outer = 107577411263962, roof_stone_inner = 121168072468598, roof_stone_gable = 105794989832448, roof_stone_eave = 125756862506693,
	roof_industrial_flat = 123801037567624, roof_industrial_skylight = 73583080750381, roof_industrial_slope = 128901151139826, roof_industrial_ridge = 76416590320399,
	roof_industrial_outer = 128089123236077, roof_industrial_inner = 138619736343262, roof_industrial_gable = 110403005837037, roof_industrial_eave = 111731007176814,
} do
	Theme.Icon[name] = "rbxassetid://" .. id
end

-- 7.1 sounds, played by UIKit.play in the Effects volume group. Volumes even out how loud each recording is; from skips a
-- silent start, in seconds.
Theme.Sound = {
	click = { id = "rbxassetid://15675032796", volume = 1, from = 0 }, -- "Roblox_UI_Small_Click", by Roblox (free)
	refuse = { id = "rbxassetid://15675062723", volume = 0.25, from = 0 }, -- "Roblox_UI_Whistle_Low", by Roblox (free)
	money = { id = "rbxassetid://9113728049", volume = 0.7, from = 0.3 }, -- "Cash Register 2", Pro Sound Effects (free)
} :: { [string]: { id: string, volume: number, from: number } }

return Theme
