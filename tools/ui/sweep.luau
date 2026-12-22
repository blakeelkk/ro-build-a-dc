--[[ UI sweep (plan Task 9): run on the Client in a playtest. It watches which panel is open and, for each, records
buttons under 44 px, text under 12 px, top-level pieces off-screen, overlaps between DataCenterUI's top-level pieces,
and tabs running past their bar. Open each panel (hotbar tiles, the gear, a rack's prompt), then read _G.sweep. ]]
local pg = game.Players.LocalPlayer:WaitForChild("PlayerGui")
local GuiService = game:GetService("GuiService")

local function shown(o: Instance): boolean
	local x: Instance? = o
	while x and not x:IsA("ScreenGui") do
		if x:IsA("GuiObject") and not x.Visible then
			return false
		end
		x = x.Parent
	end
	return x ~= nil and (x :: ScreenGui).Enabled
end

local function scaleOf(o: Instance): number
	local s, x = 1, o
	while x and not x:IsA("PlayerGui") do
		local u = x:FindFirstChildWhichIsA("UIScale")
		if u then
			s *= u.Scale
		end
		x = x.Parent :: Instance
	end
	return s
end

local function name(o: Instance): string
	return (o:GetFullName():gsub("^Players%.[^.]+%.PlayerGui%.", ""))
end

local function scan()
	local vp = workspace.CurrentCamera.ViewportSize
	local h = vp.Y - GuiService:GetGuiInset().Y
	local r = { small = {}, tiny = {}, off = {}, overlaps = {}, tabsOut = {} }
	for _, g in pg:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "Freecam" and g.Name ~= "TouchGui" then
			for _, o in g:GetDescendants() do
				if o:IsA("GuiObject") and shown(o) then
					if o:IsA("GuiButton") and (o.AbsoluteSize.Y < 43.5 or o.AbsoluteSize.X < 43.5) then
						r.small[name(o)] = `{math.floor(o.AbsoluteSize.X)}x{math.floor(o.AbsoluteSize.Y)}`
					end
					if (o:IsA("TextLabel") or o:IsA("TextButton")) and o.Text ~= "" and o.TextTransparency < 1 then
						local size = if o.TextScaled then o.TextBounds.Y / 1.15 else o.TextSize * scaleOf(o)
						if size < 11.5 then
							r.tiny[name(o)] = math.floor(size)
						end
					end
				end
			end
			for _, top in g:GetChildren() do
				if top:IsA("GuiObject") and top.Visible then
					local a, s = top.AbsolutePosition, top.AbsoluteSize
					if a.X < -1 or a.Y < -60 or a.X + s.X > vp.X + 1 or a.Y + s.Y > h + 1 then
						r.off[name(top)] = `{a} {s}`
					end
				end
			end
		end
	end
	local tops = {}
	for _, top in pg.DataCenterUI:GetChildren() do
		if top:IsA("GuiObject") and top.Visible and top.AbsoluteSize.Y > 0 then
			table.insert(tops, top)
		end
	end
	for i = 1, #tops do
		for j = i + 1, #tops do
			local a, b = tops[i], tops[j]
			local ap, as, bp, bs = a.AbsolutePosition, a.AbsoluteSize, b.AbsolutePosition, b.AbsoluteSize
			if ap.X < bp.X + bs.X - 2 and bp.X < ap.X + as.X - 2 and ap.Y < bp.Y + bs.Y - 2 and bp.Y < ap.Y + as.Y - 2 then
				r.overlaps[a.Name .. " x " .. b.Name] = true
			end
		end
	end
	for _, panel in pg.DataCenterUI:GetChildren() do
		local bar = panel:FindFirstChild("Bar")
		if panel:IsA("GuiObject") and panel.Visible and bar then
			for _, t in bar:GetChildren() do
				if t:IsA("GuiButton") and t.AbsolutePosition.X + t.AbsoluteSize.X > bar.AbsolutePosition.X + bar.AbsoluteSize.X + 1 then
					r.tabsOut[panel.Name .. "." .. t.Name] = true
				end
			end
		end
	end
	return r
end

-- which screen is open: a DataCenterUI panel, Settings, or the bare HUD
local function current(): string
	for _, panel in pg.DataCenterUI:GetChildren() do
		if panel:IsA("Frame") and panel.Visible and panel:FindFirstChild("Ribbon") then
			return panel.Name
		end
	end
	local settings = pg:FindFirstChild("Settings")
	return if settings and settings:FindFirstChild("Panel") and settings.Panel.Visible then "Settings" else "HUD"
end

_G.sweep = { viewport = tostring(workspace.CurrentCamera.ViewportSize) }
_G.sweepOn = true
task.spawn(function()
	while _G.sweepOn do
		task.wait(0.4) -- a panel's open tween (0.2 s) has settled by the next look
		local screen = current()
		_G.sweep[screen] = scan()
	end
end)
return "sweeping"
