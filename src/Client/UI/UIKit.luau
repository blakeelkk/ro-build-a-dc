--!strict
-- UIKit: builds every UI part in docs/ui-style-guide.md (section 4) from Theme. Controllers make their screens only
-- from these, so every screen matches. Each builder takes its parent last and returns its root.
--
-- Image fallback: every sprite-backed part starts with a flat background in its own colour and turns it see-through
-- once the sprite has loaded, so a sprite that never loads still shows a readable flat block. Every sprite is loaded
-- once at startup: an image's own IsLoaded can turn true without its changed signal firing, which left blocks behind.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("DataCenterConfig"))
local Theme = require(script.Parent.Theme)
local AudioController = require(script.Parent.Parent.AudioController)

local UIKit = {}
UIKit.Theme = Theme
local C = Theme.Colour
local panels: { [GuiObject]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local tray: GuiObject? = nil -- the hotbar, once built: panels end above it

local function colourOf(name: string): Color3
	return C[name] or C.Steel
end

local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local i = Instance.new(className)
	for k, v in props do
		(i :: any)[k] = v
	end
	i.Parent = parent
	return i
end

local function corner(parent: Instance, radius: number?)
	new("UICorner", { CornerRadius = UDim.new(0, radius or Theme.Corner) }, parent)
end

local function tween(object: Instance, seconds: number, props: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Tween
	local t = TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local ready: { [string]: boolean } = {} -- by sprite id: loaded (true), failed (false), or still loading (nil)
local waiting: { [any]: string } = {} -- flat images and the id each waits for, until that load ends

-- The sprites, and the tier-up banner's icon, which nothing else shows first.
task.spawn(function()
	ContentProvider:PreloadAsync({ new("ImageLabel", { Image = Theme.Icon.upgrade }) })
end)
for _, s in Theme.Sprite do
	task.spawn(function()
		ContentProvider:PreloadAsync({ new("ImageLabel", { Image = s.id }) }, function(_, status: Enum.AssetFetchStatus)
			ready[s.id] = status == Enum.AssetFetchStatus.Success
			for img, id in waiting do
				if id == s.id then
					img.BackgroundTransparency = if ready[id] then 1 else 0
					waiting[img] = nil
				end
			end
		end)
	end)
end

-- A sprite drawn tinted; flat colour behind it until it loads (see the header).
local function sprite(className: string, name: string, colour: Color3, props: { [string]: any }, parent: Instance?): any
	local s = Theme.Sprite[name]
	local img = new(className, {
		Image = s.id,
		ImageColor3 = colour,
		BackgroundColor3 = colour,
		BackgroundTransparency = if ready[s.id] then 1 else 0,
		BorderSizePixel = 0,
		AutoButtonColor = if className == "ImageButton" then false else nil,
	}, nil)
	if s.slice then
		img.ScaleType = Enum.ScaleType.Slice
		img.SliceCenter = s.slice
	end
	for k, v in props do
		img[k] = v
	end
	if ready[s.id] == nil then
		waiting[img] = s.id
	end
	img.Parent = parent
	return img
end

-- A tiling texture over a frame (stripes, studs, dashes).
-- Short screens (landscape phones) get compact panels: smaller tabs, more room for the list.
local function short(): boolean
	local camera = Workspace.CurrentCamera
	return camera ~= nil and camera.ViewportSize.Y < 600
end

local function tile(name: string, transparency: number, parent: Instance, tileSize: number?): ImageLabel
	local s = Theme.Sprite[name]
	return new("ImageLabel", {
		Name = name,
		Image = s.id,
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(tileSize or 64, tileSize or 64),
		ImageTransparency = transparency,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 0,
	}, parent)
end

----- 2.6 skins -----

-- A skin's top edge: icicles, or an electric arc. Kept off the parent's rounded corners.
local function edge(skin: string, height: number, parent: Instance): ImageLabel
	local e = tile(Theme.Skin[skin].edge, 0, parent)
	e.TileSize, e.Size, e.Position, e.ZIndex = UDim2.fromOffset(height * 4, height), UDim2.new(1, -6, 0, height), UDim2.fromOffset(3, 0), 1
	return e
end

local function shade(skin: string, parent: Instance): UIGradient
	return new("UIGradient", { Color = ColorSequence.new(C.White, Theme.Skin[skin].shade), Rotation = 90 }, parent)
end

----- 7.1 sounds -----

-- Made at the start so the first press isn't late; the settings menu's Sound effects slider sets their volume.
local sounds: { [string]: Sound } = {}
for name, s in Theme.Sound do
	sounds[name] = new("Sound", { Name = "UI_" .. name, SoundId = s.id, Volume = s.volume, SoundGroup = AudioController.groups.effects }, SoundService)
end

-- name: "click", "refuse" or "money" (Theme.Sound)
function UIKit.play(name: string)
	local sound = sounds[name]
	sound.TimePosition = Theme.Sound[name].from
	sound:Play()
end

local function onPress(button: GuiButton, onClick: () -> ())
	button.Activated:Connect(function()
		UIKit.play("click")
		onClick()
	end)
end

----- 3 text -----

function UIKit.text(text: string, style: string, size: UDim2, parent: Instance, colour: Color3?): TextLabel
	local t = Theme.Text[style]
	local label = new("TextLabel", {
		Text = text,
		Size = size,
		BackgroundTransparency = 1,
		Font = Theme.Font,
		TextSize = t.size,
		TextColor3 = colour or C.White,
		TextWrapped = true,
	}, parent)
	new("UIStroke", { Color = C.Ink, Thickness = t.stroke, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, label)
	return label
end

----- 4.2 button -----

local enabledColour: { [Instance]: Color3 } = setmetatable({}, { __mode = "k" }) :: any

function UIKit.button(text: string, kind: string, size: UDim2, parent: Instance, onClick: () -> (), icon: string?): ImageButton
	local colour = colourOf(kind)
	local b = sprite("ImageButton", "slant_button", colour, { Name = text, Size = size }, nil)
	b:SetAttribute("Enabled", true)
	enabledColour[b] = colour
	local scale = new("UIScale", {}, b)
	local label = UIKit.text(text, "Body", UDim2.new(1, -12, 1, -6), b)
	label.Position = UDim2.fromOffset(6, 0)
	-- one line always: a long label shrinks (to Small) rather than wrapping in a narrow button
	label.TextWrapped, label.TextScaled = false, true
	new("UITextSizeConstraint", { MaxTextSize = Theme.Text.Body.size, MinTextSize = Theme.Text.Small.size }, label)
	if icon and Theme.Icon[icon] then
		label.TextXAlignment = Enum.TextXAlignment.Right
		label.Size = UDim2.new(1, -18, 1, -6)
		new("ImageLabel", { Image = Theme.Icon[icon], BackgroundTransparency = 1, Size = UDim2.fromOffset(28, 28), Position = UDim2.new(0, 12, 0.5, -17) }, b)
	end
	b.MouseEnter:Connect(function()
		if b:GetAttribute("Enabled") then
			b.ImageColor3 = colour:Lerp(C.White, 0.08)
		end
	end)
	b.MouseLeave:Connect(function()
		b.ImageColor3 = if b:GetAttribute("Enabled") then colour else C.Steel
		scale.Scale = 1
	end)
	b.MouseButton1Down:Connect(function()
		if b:GetAttribute("Enabled") then
			tween(scale, 0.08, { Scale = 0.95 })
		end
	end)
	b.MouseButton1Up:Connect(function()
		tween(scale, 0.08, { Scale = 1 })
	end)
	b.Activated:Connect(function()
		if b:GetAttribute("Enabled") then
			UIKit.play("click")
			onClick()
		end
	end)
	b.Parent = parent
	return b
end

function UIKit.setEnabled(button: ImageButton, enabled: boolean)
	button:SetAttribute("Enabled", enabled)
	local colour = if enabled then enabledColour[button] or C.Green else C.Steel
	button.ImageColor3 = colour
	button.BackgroundColor3 = colour
	button.ImageTransparency = if enabled then 0 else 0.4
end

----- 4.4 chip, badge, keybind -----

function UIKit.chip(text: string, colour: string, parent: Instance): ImageLabel
	local c = sprite("ImageLabel", "slant_chip", colourOf(colour), {
		Name = "Chip",
		Size = UDim2.fromOffset(0, 20),
		AutomaticSize = Enum.AutomaticSize.X,
	}, nil)
	new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, c)
	local label = UIKit.text(text, "Small", UDim2.fromScale(0, 1), c)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.TextWrapped = false
	c.Parent = parent
	return c
end

-- The dark strip above a placement bar, saying what's in hand.
function UIKit.strip(width: number, parent: Instance): TextLabel
	local label = UIKit.text("", "Body", UDim2.fromOffset(width, 32), parent)
	label.BackgroundColor3, label.BackgroundTransparency = C.NavyDeep, 0.1
	corner(label)
	return label
end

function UIKit.badge(parent: GuiObject): (count: number) -> ()
	local b = sprite("ImageLabel", "badge", C.White, {
		Name = "Badge",
		Size = UDim2.fromOffset(26, 26),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -4, 0, 4),
		ZIndex = 5,
		Visible = false,
	}, parent)
	b.BackgroundColor3 = C.Badge
	corner(b, 13)
	local scale = new("UIScale", {}, b)
	local label = UIKit.text("", "Small", UDim2.fromScale(1, 1), b)
	label.ZIndex = 6
	local last = 0
	return function(count: number)
		b.Visible = count > 0
		label.Text = if count > 99 then "99+" elseif count > 0 then tostring(count) else ""
		if count > last then
			scale.Scale = 0
			tween(scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
		end
		last = count
	end
end

function UIKit.keybind(key: string, parent: GuiObject): Frame
	local k = new("Frame", {
		Name = "Keybind",
		Size = UDim2.fromOffset(22, 22),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 2, 0, -6),
		BackgroundColor3 = C.White,
		ZIndex = 5,
	}, parent)
	corner(k, 4)
	local label = UIKit.text(key, "Small", UDim2.fromScale(1, 1), k, C.Ink)
	label.ZIndex = 6;
	(label:FindFirstChildWhichIsA("UIStroke") :: UIStroke).Enabled = false
	return k
end

----- 4.5 progress bar -----

-- Returns its setter and its frame; the setter's optional colour swaps the fill (e.g. Red when full).
function UIKit.bar(fill: string, size: UDim2, parent: Instance): ((value: number, max: number, text: string?, colour: string?) -> (), Frame)
	local track = new("Frame", { Name = "Bar", Size = size, BackgroundColor3 = C.NavyDeep, ClipsDescendants = true }, parent)
	corner(track, 4)
	local skin = if Theme.Skin[fill] then fill else nil
	if not skin then
		tile("dashes", 0, track, 16).TileSize = UDim2.fromOffset(32, 16)
	end
	local f = new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = colourOf(fill), ZIndex = 2 }, track)
	corner(f, 4)
	new("Frame", { Size = UDim2.fromScale(1, 0.33), BackgroundColor3 = C.White, BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 3 }, f)
	local label = UIKit.text("", "Small", UDim2.fromScale(1, 1), track)
	label.ZIndex = 4
	local dressing: { any } = {} -- the skin's parts, hidden while another colour (Red) takes over
	local fade: UIGradient? = nil
	if skin then
		track.BackgroundColor3 = C.NavyDeep:Lerp(colourOf(skin), 0.25) -- an empty bar still shows its skin
		local pattern = tile(Theme.Skin[skin].tile, 0, f, 32)
		pattern.ZIndex = 3
		local top = edge(skin, 8, track)
		top.ZIndex, top.ImageColor3 = 3, colourOf(skin):Lerp(C.White, 0.6)
		dressing, fade = { pattern, top }, shade(skin, f)
		if skin == "Volt" then -- a flash of current runs along the bar now and then
			local flash = new("Frame", { Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.White, ZIndex = 3 }, f)
			corner(flash, 4)
			local band = new("UIGradient", {
				Offset = Vector2.new(-1, 0),
				Rotation = 20,
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(0.6, 1), NumberSequenceKeypoint.new(1, 1) }),
			}, flash)
			TweenService:Create(band, TweenInfo.new(0.7, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1, false, 2.5), { Offset = Vector2.new(1, 0) }):Play()
			table.insert(dressing, flash)
		end
	end
	return function(value: number, max: number, text: string?, colour: string?)
		local p = if max > 0 then math.clamp(value / max, 0, 1) else 0
		tween(f, 0.3, { Size = UDim2.fromScale(p, 1) })
		label.Text = text or ""
		f.BackgroundColor3 = colourOf(colour or fill)
		for _, part in dressing do
			part.Visible = (colour or fill) == fill
		end
		if fade then
			fade.Enabled = (colour or fill) == fill
		end
	end, track
end

----- 4.6 item card -----

-- skin: Ice or Volt swaps the studs for that skin's pattern and edge; the tile keeps its rarity colour.
function UIKit.card(icon: string, rarity: number, parent: Instance, skin: string?): Frame
	local card = new("Frame", {
		Name = "Card",
		Size = UDim2.fromOffset(120, 120),
		BackgroundColor3 = Theme.Rarity[math.clamp(rarity, 1, #Theme.Rarity)],
	}, parent)
	corner(card)
	local stroke = new("UIStroke", { Color = C.Ink, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
	if skin then
		tile(Theme.Skin[skin].tile, 0, card, 48)
		edge(skin, 12, card)
	else
		tile("studs", 0.2, card, 32)
	end
	local scale = new("UIScale", {}, card)
	new("ImageLabel", {
		Name = "Icon",
		Image = Theme.Icon[icon] or "",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(0.7, 0.7),
		Position = UDim2.fromScale(0.15, 0.1),
		ZIndex = 2,
	}, card)
	local parts: { [string]: Instance } = {}
	local function chipAt(key: string, text: any, colour: string, anchor: Vector2, position: UDim2)
		if parts[key] then
			parts[key]:Destroy()
			parts[key] = nil
		end
		if type(text) == "string" and text ~= "" then
			local c = UIKit.chip(text, colour, card)
			c.AnchorPoint, c.Position, c.ZIndex = anchor, position, 3
			for _, d in c:GetDescendants() do
				if d:IsA("GuiObject") then
					d.ZIndex = 4
				end
			end
			parts[key] = c
		end
	end
	local function update()
		chipAt("Qty", card:GetAttribute("Qty"), "NavyDeep", Vector2.new(1, 0), UDim2.new(1, -4, 0, 4))
		chipAt("Rarity", card:GetAttribute("Rarity"), "NavyDeep", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -4))
		chipAt("Level", card:GetAttribute("Level"), "Purple", Vector2.new(0, 0), UDim2.fromOffset(4, 4))
		local state = card:GetAttribute("State")
		if parts.State then
			parts.State:Destroy()
			parts.State = nil
		end
		stroke.Color, stroke.Thickness, scale.Scale = C.Ink, 2, 1
		if state == "selected" then
			stroke.Color, scale.Scale = C.White, 1.04
		elseif state == "placed" then
			parts.State = new("ImageLabel", {
				Image = Theme.Icon.check,
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(30, 30),
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -2, 1, -22),
				ZIndex = 5,
			}, card)
		elseif state == "locked" then
			local shade = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.NavyDeep, BackgroundTransparency = 0.25, ZIndex = 5 }, card)
			corner(shade)
			new("ImageLabel", {
				Image = Theme.Icon.lock,
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(0.45, 0.45),
				Position = UDim2.fromScale(0.275, 0.2),
				ZIndex = 6,
			}, shade)
			parts.State = shade
		end
	end
	card.AttributeChanged:Connect(update)
	update()
	return card
end

----- 4.7 currency bar -----

function UIKit.currencyBar(icon: string, parent: Instance, onPlus: (() -> ())?): { root: Frame, set: (amount: number) -> () }
	local root = new("Frame", { Name = "Currency", Size = UDim2.fromOffset(230, 44), BackgroundTransparency = 1 }, nil)
	local back = sprite("ImageLabel", "slant_bar", C.NavyDeep, { Size = UDim2.new(1, -18, 0, 40), Position = UDim2.fromOffset(18, 2) }, root)
	local amount = UIKit.text("0", "Heading", UDim2.new(1, -(if onPlus then 84 else 46), 1, 0), back)
	amount.Position = UDim2.fromOffset(34, 0)
	amount.TextXAlignment = Enum.TextXAlignment.Right
	amount.TextWrapped = false
	amount.TextScaled = false
	new("ImageLabel", { Name = "Icon", Image = Theme.Icon[icon] or "", BackgroundTransparency = 1, Size = UDim2.fromOffset(52, 52), Position = UDim2.fromOffset(-4, -4), ZIndex = 2 }, root)
	if onPlus then
		local plus = sprite("ImageButton", "slant_square", C.Green, { Name = "Plus", Size = UDim2.fromOffset(34, 34), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0) }, back)
		UIKit.text("+", "Heading", UDim2.fromScale(1, 1), plus)
		onPress(plus, onPlus)
	end
	local shown = new("NumberValue", { Value = 0 }, root)
	shown.Changed:Connect(function(v: number)
		amount.Text = Config.FormatNumber(v)
	end)
	root.Parent = parent
	return {
		root = root,
		set = function(value: number)
			tween(shown, 0.3, { Value = value })
		end,
	}
end

----- 4.8 hotbar -----

-- Phones: the tool tiles are smaller and have no name.
function UIKit.compact(): boolean
	local camera = Workspace.CurrentCamera
	return short() or (camera ~= nil and camera.ViewportSize.X < 800)
end

-- The bottom centre: a tray of screens and a tray of tools, side by side. In portrait the tools go underneath, and
-- the gap lifts the screens above the jump button.
function UIKit.hotbar(parent: Instance): (Frame, ImageLabel, ImageLabel)
	local bar = new("Frame", {
		Name = "Hotbar",
		AutomaticSize = Enum.AutomaticSize.X,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		BackgroundTransparency = 1,
	}, parent)
	tray = bar
	local row = new("UIListLayout", {
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, bar)
	local function newTray(name: string, order: number): ImageLabel
		local t_ = sprite("ImageLabel", "slant_bar", C.NavyDeep, { Name = name, LayoutOrder = order, AutomaticSize = Enum.AutomaticSize.X }, bar)
		new("UIPadding", { PaddingLeft = UDim.new(0, 26), PaddingRight = UDim.new(0, 26), PaddingTop = UDim.new(0, 6) }, t_)
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Top,
			Padding = UDim.new(0, 12),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}, t_)
		return t_
	end
	local screens, tools = newTray("Screens", 1), newTray("Tools", 2)
	local function place()
		local stacked = UIKit.compact() and not short()
		local gap, high, low = if stacked then 24 else 0, if short() then 68 else 84, if UIKit.compact() then 60 else 84
		row.FillDirection = if stacked then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal
		row.Padding = UDim.new(0, gap)
		screens.Size, tools.Size = UDim2.fromOffset(0, high), UDim2.fromOffset(0, low)
		bar.Size = UDim2.fromOffset(0, if stacked then high + gap + low else high)
		UIKit.fitPanels()
	end
	place()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end
	return bar, screens, tools
end

-- How far up from the bottom edge the hotbar reaches, its icons included.
function UIKit.hotbarTop(): number
	return if tray then tray.Size.Y.Offset - tray.Position.Y.Offset + 14 else 0
end

-- The bottom-left spot for something this wide, bottom-left anchored: the corner itself, lifted above the thumbstick
-- on touch, and above the hotbar where the two would meet.
function UIKit.bottomLeft(width: number): UDim2
	local up = if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then 16 elseif short() then 104 else 186
	if tray then
		local gui = tray:FindFirstAncestorWhichIsA("ScreenGui") :: ScreenGui
		local scale = (gui:FindFirstChild("KitScale") :: UIScale).Scale
		if 16 + width + 8 > (tray.AbsolutePosition.X - gui.AbsolutePosition.X) / scale then
			up = math.max(up, UIKit.hotbarTop() + 4)
		end
	end
	return UDim2.new(0, 16, 1, -up)
end

-- A square tile in its accent with the icon poking out of the top. The returned button carries the name (the
-- tutorial outlines it); its holder sits in the tray's layout so the tile can rise inside it.
-- small: 48 px and without the name (the tools on phones)
function UIKit.hotbarTile(text: string, icon: string, accent: string, parent: Instance, onClick: () -> (), small: boolean?): ImageButton
	local side = if small then 48 elseif short() then 56 else 72 -- compact on landscape phones
	local holder = new("Frame", { Name = text .. "Slot", Size = UDim2.fromOffset(side, side), BackgroundTransparency = 1 }, parent)
	local t = new("ImageButton", { Name = text, Size = UDim2.fromScale(1, 1), BackgroundColor3 = colourOf(accent), AutoButtonColor = false, ImageTransparency = 1 }, holder)
	corner(t)
	tile("stripes", 0, t, 64)
	new("UIScale", {}, t)
	new("UIStroke", { Name = "InHand", Color = C.White, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Enabled = false }, t)
	new("ImageLabel", { Name = "Icon", Image = Theme.Icon[icon] or "", BackgroundTransparency = 1, Size = UDim2.fromScale(0.89, 0.89), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -side / 6), ZIndex = 2 }, t)
	if not small then
		local chip = UIKit.chip(text, accent .. "Dark", t)
		chip.AnchorPoint, chip.Position, chip.ZIndex = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, 6), 3
	end
	onPress(t, onClick)
	return t
end

-- The open screen's tile, or the tool in hand, rises 12 px and grows to 1.15. outline: also a white edge (tools).
function UIKit.setTileOpen(t: ImageButton, open: boolean, outline: boolean?)
	(t:FindFirstChild("InHand") :: UIStroke).Enabled = open and outline == true
	tween(t, 0.15, { Position = UDim2.fromOffset(0, if open then -12 else 0) }, Enum.EasingStyle.Back)
	tween(t:FindFirstChildWhichIsA("UIScale") :: UIScale, 0.15, { Scale = if open then 1.15 else 1 }, Enum.EasingStyle.Back)
end

----- 4.12 prompt card -----

-- What the player can do with the thing they stand at: its icon and name on a slanted ribbon, and a row per action.
-- Returns the card, the header's setter, and a fit to call after adding or removing rows (it hides when empty).
function UIKit.promptCard(width: number, parent: Instance): (Frame, (title: string, icon: string, accent: string) -> (), () -> ())
	local card = new("Frame", { Name = "PromptCard", AnchorPoint = Vector2.new(0, 1), BackgroundColor3 = C.Navy, Visible = false }, parent)
	corner(card)
	local frame = new("UIStroke", { Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
	tile("stripes", 0.85, card, 64)
	local ribbon = sprite("ImageLabel", "slant_ribbon", C.Steel, { Name = "Ribbon", Size = UDim2.new(1, -20, 0, 40), Position = UDim2.fromOffset(12, -18), ZIndex = 2 }, card)
	local name = UIKit.text("", "Heading", UDim2.new(1, -72, 1, 0), ribbon)
	name.Position, name.TextXAlignment, name.ZIndex = UDim2.fromOffset(54, 0), Enum.TextXAlignment.Left, 3
	name.TextWrapped, name.TextScaled = false, true
	new("UITextSizeConstraint", { MaxTextSize = Theme.Text.Heading.size }, name)
	local art = new("ImageLabel", { Name = "Icon", BackgroundTransparency = 1, Size = UDim2.fromOffset(68, 68), Position = UDim2.fromOffset(-8, -36), ZIndex = 4 }, card)
	local rows = new("Frame", { Name = "Rows", Size = UDim2.new(1, -20, 1, -40), Position = UDim2.fromOffset(10, 32), BackgroundTransparency = 1, ZIndex = 2 }, card)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, rows)
	return card, function(title: string, icon: string, accent: string)
		name.Text, art.Image = title, Theme.Icon[icon] or ""
		ribbon.ImageColor3, ribbon.BackgroundColor3, frame.Color = colourOf(accent), colourOf(accent), colourOf(accent .. "Dark")
	end, function()
		local count = 0
		for _, child in rows:GetChildren() do
			count += if child:IsA("GuiObject") then 1 else 0
		end
		card.Size = UDim2.fromOffset(width, 34 + count * (Theme.Tap + 6))
		card.Visible = count > 0
	end
end

-- One action on a prompt card: a button with its key on the left (nil on touch). Returns the button and the strip that
-- fills while it is held.
function UIKit.promptRow(text: string, kind: string, key: string?, card: Frame): (ImageButton, Frame)
	local row = UIKit.button(text, kind, UDim2.new(1, 0, 0, Theme.Tap), (card :: any).Rows, function() end)
	if key then
		local label = row:FindFirstChildWhichIsA("TextLabel") :: TextLabel
		label.TextXAlignment, label.Position, label.Size = Enum.TextXAlignment.Left, UDim2.fromOffset(52, 0), UDim2.new(1, -64, 1, -6)
		local k = UIKit.keybind(key, row)
		k.AnchorPoint, k.Position, k.Size = Vector2.new(0, 0.5), UDim2.new(0, 16, 0.5, -3), UDim2.fromOffset(26, 26)
	end
	local left = if key then 52 else 18 -- in line with the words
	local track = new("Frame", { Name = "Track", Size = UDim2.new(1, -left - 18, 0, 4), Position = UDim2.new(0, left, 1, -11), BackgroundTransparency = 1 }, row)
	return row, new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.White, BorderSizePixel = 0, ZIndex = 3 }, track)
end

----- 4.11 banner -----

-- A slanted ribbon across the top centre in the event's colour, the icon breaking out of its left end. Hidden
-- until shown; the setter changes its words.
-- big: the full-width celebration size (tier-up), with Title type; without it, the pinned size (overheating).
function UIKit.banner(icon: string, colour: string, parent: Instance, big: boolean?): (ImageLabel, (title: string, subtitle: string?) -> ())
	local camera = Workspace.CurrentCamera
	local narrow = camera ~= nil and camera.ViewportSize.X < 700
	local height, art, left, titleHeight, subHeight = 60, 76, 70, 30, 20
	if big then
		height, art, left, titleHeight, subHeight = 120, if narrow then 92 else 150, if narrow then 82 else 142, 44, 40
	end
	local top = if big then (height - titleHeight - subHeight) / 2 else 4
	local b = sprite("ImageLabel", "slant_ribbon", colourOf(colour), {
		Name = "Banner",
		Size = if big then UDim2.new(0.9, 0, 0, height) else UDim2.fromOffset(460, height),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Visible = false,
		ZIndex = 8,
	}, parent)
	new("ImageLabel", { Name = "Icon", Image = Theme.Icon[icon] or "", BackgroundTransparency = 1, Size = UDim2.fromOffset(art, art), Position = UDim2.fromOffset(-14, (height - art) / 2 - 4), ZIndex = 9 }, b)
	local title = UIKit.text("", if big then "Title" else "Heading", UDim2.new(1, -left - 20, 0, titleHeight), b)
	title.Position, title.TextXAlignment, title.ZIndex = UDim2.fromOffset(left, top), Enum.TextXAlignment.Left, 9
	local sub = UIKit.text("", if big then "Body" else "Small", UDim2.new(1, -left - 20, 0, subHeight), b)
	sub.Position, sub.TextXAlignment, sub.ZIndex = UDim2.fromOffset(left, top + titleHeight), Enum.TextXAlignment.Left, 9
	if big then -- a narrow screen shrinks the text to fit
		title.TextScaled, sub.TextScaled = true, true
		new("UITextSizeConstraint", { MaxTextSize = Theme.Text.Title.size, MinTextSize = Theme.Text.Body.size }, title)
		new("UITextSizeConstraint", { MaxTextSize = Theme.Text.Body.size, MinTextSize = Theme.Text.Small.size }, sub)
	end
	return b, function(t: string, subtitle: string?)
		title.Text, sub.Text = t, subtitle or ""
		title.Position = UDim2.fromOffset(left, if subtitle then top else (height - titleHeight) / 2)
	end
end

-- A burst of gold and white sparks flying out from behind an icon (7: rewards and tier-ups).
function UIKit.sparkle(icon: GuiObject)
	local count = 16
	local centre = icon.Position + UDim2.fromOffset(icon.Size.X.Offset / 2, icon.Size.Y.Offset / 2)
	for i = 1, count do
		local angle = (i + math.random() * 0.6) / count * 2 * math.pi
		local reach = icon.Size.X.Offset * (0.8 + math.random() * 0.6)
		local size = math.random(12, 22)
		local spark = new("Frame", {
			Name = "Spark",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = centre,
			Size = UDim2.fromOffset(size, size),
			Rotation = 45,
			BackgroundColor3 = if i % 2 == 0 then C.Gold else C.White,
			BorderSizePixel = 0,
			ZIndex = icon.ZIndex - 1,
		}, icon.Parent)
		new("UIStroke", { Color = C.Ink, Thickness = 1.5 }, spark)
		local flight = tween(spark, 0.7 + math.random() * 0.5, {
			Position = centre + UDim2.fromOffset(math.cos(angle) * reach, math.sin(angle) * reach),
			Size = UDim2.fromOffset(0, 0),
			Rotation = 225,
		})
		flight.Completed:Once(function()
			spark:Destroy()
		end)
	end
end

----- 4.9 toggle and slider -----

function UIKit.toggle(parent: Instance, value: boolean, onChange: (boolean) -> ()): ImageButton
	local on = value
	local t = sprite("ImageButton", "slant_chip", if on then C.Green else C.NavyDeep, { Name = "Toggle", Size = UDim2.fromOffset(72, 32) }, nil)
	local knob = new("Frame", { Size = UDim2.fromOffset(24, 24), AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = C.White, ZIndex = 2 }, t)
	corner(knob, 4)
	local label = UIKit.text("", "Small", UDim2.new(0, 36, 1, 0), t)
	local function show(animate: boolean)
		local colour = if on then C.Green else C.NavyDeep
		t.ImageColor3, t.BackgroundColor3 = colour, colour
		label.Text = if on then "ON" else "OFF"
		label.TextColor3 = if on then C.White else C.Muted
		label.Position = UDim2.fromOffset(if on then 8 else 30, 0)
		local target = UDim2.new(0, if on then 42 else 6, 0.5, 0)
		if animate then
			tween(knob, 0.12, { Position = target })
		else
			knob.Position = target
		end
	end
	show(false)
	onPress(t, function()
		on = not on
		show(true)
		onChange(on)
	end)
	t.Parent = parent
	return t
end

function UIKit.slider(parent: Instance, value: number, onChange: (number) -> ()): Frame
	local root = new("Frame", { Name = "Slider", Size = UDim2.new(1, 0, 0, Theme.Tap), BackgroundTransparency = 1 }, parent)
	local track = new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.new(1, -64, 0, 18), Position = UDim2.new(0, 0, 0.5, -9), BackgroundColor3 = C.NavyDeep }, root)
	corner(track, 4)
	tile("dashes", 0, track, 16).TileSize = UDim2.fromOffset(32, 16)
	local fill = new("Frame", { Size = UDim2.fromScale(value, 1), BackgroundColor3 = C.Blue, ZIndex = 2 }, track)
	corner(fill, 4)
	local knob = new("Frame", { Size = UDim2.fromOffset(18, 28), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(value, 0.5), BackgroundColor3 = C.White, ZIndex = 3 }, track)
	corner(knob, 4)
	local label = UIKit.text(math.round(value * 100) .. "%", "Body", UDim2.new(0, 56, 1, 0), root)
	label.Position = UDim2.new(1, -56, 0, 0)
	local dragging = false
	local function setFromX(x: number)
		local v = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		fill.Size = UDim2.fromScale(v, 1)
		knob.Position = UDim2.fromScale(v, 0.5)
		label.Text = math.round(v * 100) .. "%"
		onChange(v)
	end
	track.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromX(input.Position.X)
		end
	end)
	track.InputChanged:Connect(function(input: InputObject)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			setFromX(input.Position.X)
		end
	end)
	track.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	return root
end

----- 4.10 row -----

function UIKit.row(title: string, subtitle: string?, parent: GuiObject, order: number, icon: string?, rarity: number?, skin: string?): Frame
	local left = if icon then 64 else 12
	local stacked = icon ~= nil and parent.AbsoluteSize.X < 420 -- portrait phones: no room beside the text, so the buttons go under it
	local share = if stacked then 1 else 0.55
	local row = new("Frame", { Name = title, Size = UDim2.new(1, -8, 0, (if subtitle then 60 else Theme.Tap + 12) + (if stacked then Theme.Tap + 6 else 0)), BackgroundColor3 = C.NavyRow, LayoutOrder = order }, parent)
	corner(row)
	new("UIStroke", { Color = if skin then colourOf(skin .. "Dark") else C.Line, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, row)
	if skin then
		local top = edge(skin, 12, row)
		top.ImageColor3, top.ImageTransparency = colourOf(skin), 0.5
	end
	if icon then
		local card = UIKit.card(icon, rarity or 1, row, skin)
		card.Size, card.Position = UDim2.fromOffset(48, 48), UDim2.fromOffset(8, 6)
	end
	local t = UIKit.text(title, "Body", UDim2.new(share, -left, 0, 24), row)
	t.Position = UDim2.fromOffset(left, if subtitle then 7 else 16)
	t.TextXAlignment = Enum.TextXAlignment.Left
	if subtitle then
		local s = UIKit.text(subtitle, "Small", UDim2.new(share, -left, 0, 22), row, C.Muted)
		s.Position = UDim2.fromOffset(left, 31)
		s.TextXAlignment = Enum.TextXAlignment.Left
	end
	local actions = new("Frame", { Name = "Actions", Size = UDim2.new(0.45, -10, 0, Theme.Tap), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.55, 0, 0.5, 0), BackgroundTransparency = 1 }, row)
	if stacked then
		actions.Size, actions.AnchorPoint, actions.Position = UDim2.new(1, -16, 0, Theme.Tap), Vector2.new(0, 1), UDim2.new(0, 8, 1, -6)
	end
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, actions)
	return actions
end

----- 4.3 tab -----

function UIKit.tab(text: string, icon: string, colour: string, parent: Instance, onClick: () -> ()): ImageButton
	local t = new("ImageButton", { Name = text, Size = UDim2.new(0, 96, 1, -4), BackgroundColor3 = colourOf(colour), AutoButtonColor = false, ImageTransparency = 1 }, nil)
	corner(t)
	new("UIFlexItem", { FlexMode = Enum.UIFlexMode.Shrink }, t) -- narrower than 96 when a narrow panel can't fit them all
	if Theme.Skin[colour] then
		tile(Theme.Skin[colour].tile, 0, t, 64)
		edge(colour, 16, t)
		shade(colour, t)
	else
		tile("stripes", 0, t, 64)
	end
	new("UIScale", {}, t)
	new("UIStroke", { Color = C.White, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Enabled = false }, t)
	new("ImageLabel", { Name = "Icon", Image = Theme.Icon[icon] or "", BackgroundTransparency = 1, Size = UDim2.fromScale(0.75, 0.75), SizeConstraint = Enum.SizeConstraint.RelativeYY, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -6), ZIndex = 2 }, t)
	local chip = UIKit.chip(text, colour .. "Dark", t)
	chip.AnchorPoint, chip.Position, chip.ZIndex = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, 4), 3
	onPress(t, onClick)
	t.Parent = parent
	return t
end

function UIKit.selectTab(tab: ImageButton, selected: boolean)
	(tab:FindFirstChildWhichIsA("UIStroke") :: UIStroke).Enabled = selected
	tween(tab:FindFirstChildWhichIsA("UIScale") :: UIScale, 0.12, { Scale = if selected then 1.06 else 1 })
end

----- 4.1 panel -----

local running: { [Instance]: Tween } = setmetatable({}, { __mode = "k" }) :: any

-- On a tall screen a panel ends 8 px above the hotbar and grows up from there (to its 720 x 480 cap). On short
-- screens it stays centred and the screen hides the hotbar while it is open.
local function fitPanel(frame: GuiObject)
	if tray and not short() then
		local clear = -tray.Position.Y.Offset + tray.Size.Y.Offset + 8
		-- where a centred 720 px panel can't clear the 232 px HUD column on both sides, it stays below the HUD
		local camera = Workspace.CurrentCamera
		local top = if camera and camera.ViewportSize.X < 720 + 2 * (232 + 18) then 200 else 56
		frame.AnchorPoint = Vector2.new(0.5, 1)
		frame.Position = UDim2.new(0.5, 0, 1, -clear)
		frame.Size = UDim2.new(0.92, 0, 1, -(clear + top))
	end
end

-- The hotbar calls this when it changes shape.
function UIKit.fitPanels()
	for frame in panels do
		fitPanel(frame)
	end
end

function UIKit.panel(title: string, icon: string, accent: string, parent: Instance): (Frame, ScrollingFrame, Frame)
	local colour, dark = colourOf(accent), colourOf(accent .. "Dark")
	local frame = new("Frame", {
		Name = title,
		Size = UDim2.fromScale(0.92, if short() then 0.8 else 0.72),
		Position = UDim2.fromScale(0.5, 0.55),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = C.Navy,
		Visible = false,
		ZIndex = 5,
	}, parent)
	new("UISizeConstraint", { MaxSize = Vector2.new(720, 480) }, frame)
	corner(frame)
	new("UIStroke", { Color = dark, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)
	new("UIScale", {}, frame)
	tile("stripes", 0.85, frame, 64)
	local band = new("Frame", { Name = "Band", Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = colour, BorderSizePixel = 0, ZIndex = 5 }, frame)
	corner(band, 4)
	local ribbon = sprite("ImageLabel", "slant_ribbon", colour, { Name = "Ribbon", Size = UDim2.fromOffset(250, 56), Position = UDim2.fromOffset(18, -30), ZIndex = 6 }, frame)
	local shadow = UIKit.text(title, "Title", UDim2.new(1, -86, 1, 0), ribbon, C.Ink)
	shadow.Position, shadow.TextTransparency, shadow.TextXAlignment, shadow.ZIndex = UDim2.fromOffset(70, 3), 0.6, Enum.TextXAlignment.Left, 6
	local name = UIKit.text(title, "Title", UDim2.new(1, -86, 1, 0), ribbon)
	name.Position, name.TextXAlignment, name.ZIndex = UDim2.fromOffset(68, 0), Enum.TextXAlignment.Left, 7
	for _, t in { shadow, name } do -- long titles shrink to fit the ribbon instead of wrapping out of it
		t.TextWrapped, t.TextScaled = false, true
		new("UITextSizeConstraint", { MaxTextSize = Theme.Text.Title.size }, t)
	end
	new("ImageLabel", { Name = "Icon", Image = Theme.Icon[icon] or "", BackgroundTransparency = 1, Size = UDim2.fromOffset(84, 84), Position = UDim2.fromOffset(-10, -48), ZIndex = 8 }, frame)
	local close = sprite("ImageButton", "slant_square", C.NavyDeep, { Name = "Close", Size = UDim2.fromOffset(Theme.Tap, Theme.Tap), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 14, 0, -20), ZIndex = 8 }, frame)
	local x = UIKit.text("X", "Heading", UDim2.fromScale(1, 1), close)
	x.ZIndex = 9
	onPress(close, function()
		UIKit.close(frame)
	end)
	local barHeight = if short() then 52 else 76
	local bar = new("Frame", { Name = "Bar", Size = UDim2.new(1, -24, 0, barHeight), Position = UDim2.fromOffset(12, 38), BackgroundTransparency = 1, ZIndex = 6 }, frame)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Left,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, bar)
	local list = new("ScrollingFrame", {
		Name = "List",
		Size = UDim2.new(1, -24, 1, -(barHeight + 54)),
		Position = UDim2.fromOffset(12, barHeight + 44),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = C.Line,
		ZIndex = 6,
	}, frame)
	-- With no tabs the list moves up into the tab bar's place.
	local function relayout()
		local top = if bar:FindFirstChildWhichIsA("GuiObject") then barHeight + 44 else 40
		list.Position, list.Size = UDim2.fromOffset(12, top), UDim2.new(1, -24, 1, -(top + 10))
	end
	bar.ChildAdded:Connect(relayout)
	bar.ChildRemoved:Connect(relayout)
	relayout()
	panels[frame] = true
	fitPanel(frame)
	new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 10) }, list)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	return frame, list, bar
end

-- Changes the title in a panel's ribbon, and widens the ribbon to hold an item's name on one line.
function UIKit.setTitle(frame: Frame, title: string)
	local ribbon = frame:FindFirstChild("Ribbon") :: ImageLabel
	ribbon.Size = UDim2.fromOffset(350, 56)
	for _, t in ribbon:GetChildren() do
		if t:IsA("TextLabel") then -- the title and its shadow
			t.Text = title
		end
	end
end

-- A small centred panel for one message and its buttons (guide 4.11): no tabs, no close button, above other
-- panels and not moved by fitPanels. Returns the frame and its list to fill.
function UIKit.popup(title: string, icon: string, accent: string, parent: Instance): (Frame, ScrollingFrame)
	local frame, list = UIKit.panel(title, icon, accent, parent)
	panels[frame] = nil
	frame.AnchorPoint, frame.Position, frame.Size, frame.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(360, 230), 10;
	(frame:FindFirstChild("Close") :: GuiObject).Visible = false
	return frame, list
end

-- Opens a panel with a pop, cancelling any open or close still running (spam-clicking never leaves it half-way).
function UIKit.open(frame: GuiObject)
	local scale = frame:FindFirstChildWhichIsA("UIScale") :: UIScale
	if running[frame] then
		running[frame]:Cancel()
	end
	frame.Visible = true
	scale.Scale = 0.85
	running[frame] = tween(scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
end

function UIKit.close(frame: GuiObject)
	local scale = frame:FindFirstChildWhichIsA("UIScale") :: UIScale
	if running[frame] then
		running[frame]:Cancel()
	end
	if not frame.Visible then
		return
	end
	local t = tween(scale, 0.12, { Scale = 0.9 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	running[frame] = t
	t.Completed:Connect(function(state: Enum.PlaybackState)
		if state == Enum.PlaybackState.Completed then
			frame.Visible = false
			scale.Scale = 1
		end
	end)
end

----- 4.11 toast -----

local toastGui: ScreenGui? = nil
local toastToken = 0

function UIKit.toast(text: string, kind: string)
	if kind == "refusal" then
		UIKit.play("refuse")
	end
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	if not toastGui or not toastGui.Parent then
		toastGui = new("ScreenGui", { Name = "Toasts", ResetOnSpawn = false, DisplayOrder = 20 }, pg)
		UIKit.scaled(toastGui :: ScreenGui)
	end
	local gui = toastGui :: ScreenGui
	local old = gui:FindFirstChild("Toast") -- one toast at a time; the gui keeps its scale
	if old then
		old:Destroy()
	end
	local edge = if kind == "refusal" then C.Red elseif kind == "success" then C.Green else C.Blue
	local box = new("Frame", {
		Name = "Toast",
		Size = UDim2.fromOffset(340, Theme.Tap + 8),
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 40),
		BackgroundColor3 = C.Navy,
	}, gui)
	corner(box)
	new("UIStroke", { Color = C.Line, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, box)
	local strip = new("Frame", { Size = UDim2.new(0, 6, 1, 0), BackgroundColor3 = edge, BorderSizePixel = 0 }, box)
	corner(strip, 4)
	local label = UIKit.text(text, "Body", UDim2.new(1, -24, 1, 0), box)
	label.Position = UDim2.fromOffset(16, 0)
	toastToken += 1
	local mine = toastToken
	-- above the hotbar while it shows; otherwise at the bottom edge on short screens
	local rest = if tray and tray.Visible then tray.Position.Y.Offset - tray.Size.Y.Offset - 8 elseif short() then -12 else -110
	tween(box, 0.2, { Position = UDim2.new(0.5, 0, 1, rest) }, Enum.EasingStyle.Back)
	task.delay(2.5, function()
		if toastToken == mine and box.Parent then
			tween(box, 0.2, { Position = UDim2.new(0.5, 0, 1, 40) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
	end)
end

----- 6 scaling -----

-- One UIScale per ScreenGui: the shortest screen side / 1080, never below 1 (so taps stay 44 points on phones,
-- where panels fit by their scale sizes instead) and at most 1.2.
UIKit.short = short

function UIKit.scaled(gui: ScreenGui)
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- a child draws over its parent, whatever its ZIndex
	if gui:FindFirstChild("KitScale") then
		return
	end
	local scale = new("UIScale", { Name = "KitScale" }, gui)
	local function update()
		local camera = Workspace.CurrentCamera
		if camera then
			local v = camera.ViewportSize
			scale.Scale = math.clamp(math.min(v.X, v.Y) / 1080, 1, 1.2)
		end
	end
	update()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	end
end

return UIKit
