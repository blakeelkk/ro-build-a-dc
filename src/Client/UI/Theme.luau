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
} :: { [string]: Color3 }
for _, name in { "Red", "Blue", "Gold", "Purple", "Pink", "Green", "Steel", "Wood", "NavyDeep" } do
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
} :: { [string]: { id: string, slice: Rect? } }

Theme.Icon = {} :: { [string]: string }
for name, id in {
	axe = 71757006410465, build = 115451003515220, cash = 120218418590315, check = 132716142895523,
	clock = 114044212308237, cooler = 110917049368842, floor = 137836172610939, generator = 126263820681030,
	gift = 131934805688329, heat = 71687481203116, income = 117725977851974, inventory = 115813741250920,
	lock = 125985417930153, power = 73482740081408, rack = 134199708261069, roof = 132285407638387,
	server = 135324355260282, settings = 110202510288532, shop = 89183296926708, upgrade = 130606792661145,
	wall = 95032315090753, wood = 122899868141304,
} do
	Theme.Icon[name] = "rbxassetid://" .. id
end

return Theme
