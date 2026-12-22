--[[ UI gallery: one of every UIKit part, for checking the kit by eye (docs/ui-style-guide.md, plan Task 3).
Run in a playtest with the Studio MCP's execute_luau on the Client. Set BROKEN = true to point the button sprite at a bad
asset and check that buttons fall back to flat colour with readable text (plan Review Focus 4). Run again to rebuild;
it replaces its own ScreenGui. ]]
local BROKEN = false

local Players = game:GetService("Players")
local player = Players.LocalPlayer
local kitModule = player:WaitForChild("PlayerScripts"):FindFirstChild("UIKit", true)
assert(kitModule, "UIKit not found: is src/Client/UI/UIKit.luau synced?")
local UIKit = require(kitModule)
local Theme = require(kitModule.Parent:FindFirstChild("Theme"))
if BROKEN then
	Theme.Sprite.slant_button.id = "rbxassetid://1"
end

local pg = player:WaitForChild("PlayerGui")
for _, g in pg:GetChildren() do -- hide the game's own UI so the gallery stands alone
	if g:IsA("ScreenGui") and g.Name ~= "UIGallery" and g.Name ~= "Toasts" then
		g.Enabled = false
	end
end
local old = pg:FindFirstChild("UIGallery")
if old then
	old:Destroy()
end
local gui = Instance.new("ScreenGui")
gui.Name = "UIGallery"
gui.ResetOnSpawn = false
gui.DisplayOrder = 10 -- the panel layer; toasts (20) draw above it
gui.Parent = pg
UIKit.scaled(gui)

-- left column: buttons, chips, bars, toggle, slider, row
local left = Instance.new("Frame")
left.BackgroundTransparency = 1
left.Position = UDim2.fromOffset(16, 70)
left.Size = UDim2.fromOffset(420, 620)
left.Parent = gui
local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0, 8)
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = left

local buttons = Instance.new("Frame")
buttons.BackgroundTransparency = 1
buttons.Size = UDim2.new(1, 0, 0, 44)
buttons.Parent = left
local h = Instance.new("UIListLayout")
h.FillDirection = Enum.FillDirection.Horizontal
h.Padding = UDim.new(0, 6)
h.Parent = buttons
for _, kind in { "Green", "Red", "Blue", "Gold", "Wood" } do
	UIKit.button(kind, kind, UDim2.fromOffset(76, 44), buttons, function() end)
end
local off = UIKit.button("Not yet", "Steel", UDim2.fromOffset(110, 44), left, function() end)
UIKit.setEnabled(off, false)
UIKit.button("100", "Green", UDim2.fromOffset(140, 44), left, function() end, "cash")

local chips = Instance.new("Frame")
chips.BackgroundTransparency = 1
chips.Size = UDim2.new(1, 0, 0, 24)
chips.Parent = left
local hc = h:Clone()
hc.Parent = chips
UIKit.chip("x3 left", "NavyDeep", chips)
UIKit.chip("Legendary", "Gold", chips)
UIKit.chip("Lv 25", "Purple", chips)

for _, fill in { "Blue", "Green", "Gold", "Red" } do
	local set = UIKit.bar(fill, UDim2.new(1, 0, 0, 18), left)
	set(620, 1000, "620 / 1,000 XP")
end
UIKit.toggle(left, true, function() end)
UIKit.toggle(left, false, function() end)
UIKit.slider(left, 0.7, function() end)
local actions = UIKit.row("Sound effects", "Clicks, hatches, rewards", left, 99)
UIKit.button("Reset", "Red", UDim2.fromOffset(90, 44), actions, function() end)

-- right: currency bars with a huge number, a panel with tabs and three cards, a badge, a toast
local cash = UIKit.currencyBar("cash", gui, function() end)
cash.root.Position = UDim2.new(1, -250, 0, 16)
cash.set(1.23e15)
local wood = UIKit.currencyBar("wood", gui, nil)
wood.root.Position = UDim2.new(1, -250, 0, 64)
wood.set(999999)

local panel, items, bar = UIKit.panel("Shop", "shop", "Red", gui)
panel.Position = UDim2.fromScale(0.62, 0.58)
for i, spec in { { "Racks", "rack", "Red" }, { "Servers", "server", "Blue" }, { "Power", "power", "Gold" } } do
	local tab = UIKit.tab(spec[1], spec[2], spec[3], bar, function() end)
	UIKit.selectTab(tab, i == 1)
end
items:FindFirstChildWhichIsA("UIListLayout"):Destroy() -- the panel's list is a column; cards want a grid
local grid = Instance.new("UIGridLayout")
grid.CellSize = UDim2.fromOffset(120, 120)
grid.CellPadding = UDim2.fromOffset(10, 10)
grid.Parent = items
for i, spec in { { "server", 1, "Common" }, { "rack", 3, "Rare" }, { "gift", 5, "Legendary" } } do
	local card = UIKit.card(spec[1], spec[2], items)
	card:SetAttribute("Qty", "x" .. i .. " left")
	card:SetAttribute("Rarity", spec[3])
	card:SetAttribute("Level", "Lv " .. i * 5)
	card:SetAttribute("State", if i == 3 then "selected" elseif i == 1 then "placed" else nil)
end
local locked = UIKit.card("lock", 4, items)
locked:SetAttribute("State", "locked")
UIKit.open(panel)

local setBadge = UIKit.badge(cash.root)
setBadge(3)
UIKit.keybind("E", wood.root)
UIKit.toast("Not enough cash", "refusal")
return "gallery built"
