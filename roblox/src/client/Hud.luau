-- Everything flat on the screen: buttons, bars, the menus and the results.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Data = require(Shared.Data)
local Models = require(Shared.Models)
local Progress = require(Shared.Progress)
local Store = require(Shared.Store)
local Extra = require(Shared.Extra)
local Corner = require(Shared.Corner)
local Pages = require(script.Parent:WaitForChild("Pages"))
local Path = require(script.Parent:WaitForChild("Path"))
local Together = require(script.Parent:WaitForChild("Together"))
local Words = require(Shared.Words)
local Logo = require(game:GetService("ReplicatedFirst"):WaitForChild("Logo"))
local Market = game:GetService("MarketplaceService")
local GuiService = game:GetService("GuiService")
local Input = game:GetService("UserInputService")
local STUDIO = game:GetService("RunService"):IsStudio()

local Hud = {}
local INK, PAPER, SUN, RED, GREEN = Color3.fromHex("2c1a33"), Color3.fromHex("fff8ec"), Color3.fromHex("ffc62e"), Color3.fromHex("ff5a4a"), Color3.fromHex("6fd44a")
local HEAD, BODY = Enum.Font.FredokaOne, Enum.Font.GothamBold

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do
		o[k] = v
	end
	o.Parent = parent
	return o
end
Hud.make = make
local function round(o, r)
	make("UICorner", { CornerRadius = UDim.new(0, r or 12) }, o)
	return o
end
local function edge(o, t, c)
	make("UIStroke", { Thickness = t or 3, Color = c or INK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
	return o
end
local function box(parent, props, r)
	props.BackgroundColor3 = props.BackgroundColor3 or INK
	props.BorderSizePixel = 0
	return round(make("Frame", props, parent), r)
end
local function text(parent, props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or HEAD
	props.TextColor3 = props.TextColor3 or PAPER
	props.TextSize = props.TextSize or 18
	return make("TextLabel", props, parent)
end
local function button(parent, props, fn)
	props.Font, props.TextColor3 = props.Font or HEAD, props.TextColor3 or INK
	props.BackgroundColor3 = props.BackgroundColor3 or SUN
	props.TextSize = props.TextSize or 24
	props.AutoButtonColor = true
	local b = edge(round(make("TextButton", props, parent), 14))
	b.Activated:Connect(fn)
	return b
end
Hud.button = button

-- A little 3D picture of a model
function Hud.icon(name, parent, props, bg)
	props.BackgroundColor3 = bg or Color3.fromHex("f3dfc4")
	props.BorderSizePixel = 0
	local v = round(make("ViewportFrame", props, parent), 8)
	v.Ambient, v.LightColor, v.LightDirection = Color3.fromRGB(170, 160, 175), Color3.new(1, 1, 1), Vector3.new(-1, -1.6, -1)
	Hud.fill(v, name)
	return v
end
local rough = setmetatable({}, { __mode = "k" }) -- pictures of the simple model, because the smooth one was not there yet
function Hud.redraw()
	for v, e in table.clone(rough) do
		Hud.fill(v, e.name, e.tint)
	end
end
function Hud.fill(v, name, tint)
	v:ClearAllChildren()
	round(v, 8)
	local m = Models.build(name, 1, v, tint)
	rough[v] = not m.smooth and { name = name, tint = tint } or nil
	local lo, hi = Vector3.new(1e9, 1e9, 1e9), Vector3.new(-1e9, -1e9, -1e9)
	for i, p in m.parts do
		local at, half = m.offs[i].Position, p.Size.Magnitude * (m.smooth and 0.3 or 0.36)
		lo, hi = lo:Min(at - Vector3.one * half), hi:Max(at + Vector3.one * half)
	end
	local mid, size = (lo + hi) / 2, (hi - lo).Magnitude
	local cam = make("Camera", { FieldOfView = 30 }, v)
	cam.CFrame = CFrame.lookAt(mid + Vector3.new(0.7, 0.55, 1).Unit * size * 1.75, mid)
	v.CurrentCamera = cam
end

-- Luau allows 200 locals in one function and this one is long, so most pages sit in a `do ... end` of their own.
-- Only what the rest of the menu needs is declared in front of it. tools/room.luau, run by build.sh, guards the limit
function Hud.new(send)
	local gui = make("ScreenGui", { Name = "HordeStreet", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 5 }, Players.LocalPlayer:WaitForChild("PlayerGui"))
	local self = { gui = gui, profile = nil, level = 1, inRun = false }
	-- Sizes are for a 900 x 500 phone; everything grows on bigger screens
	local scale = make("UIScale", { Scale = 1 }, nil)

	-- Things that belong to a spot in the world use the whole screen, also beside a notch. Bars and buttons keep clear of it
	local whole = make("ScreenGui", { Name = "HordeStreetWorld", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.None, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 4 }, gui.Parent)
	-- Everything below is written in English. Words puts it in the player's language as soon as it is on the screen
	Words.set(Words.locale())
	for _, root in { gui, whole, workspace:FindFirstChild("Street") } do
		Words.watch(root)
	end
	self.labels = make("Frame", { Name = "Labels", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, whole)
	local hud = make("Frame", { Name = "Run", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, gui)
	scale.Parent = hud
	self.hud = hud

	-- Top: goal and the next groceries
	local top = box(hud, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(300, 62), BackgroundTransparency = 0.12 })
	local goal = text(top, { Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 2), TextSize = 22 })
	local goalBar = box(top, { Position = UDim2.fromOffset(12, 32), Size = UDim2.new(1, -24, 0, 8), BackgroundColor3 = Color3.fromHex("6d4f7a") }, 4)
	local goalFill = box(goalBar, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = SUN }, 4)
	local next_ = text(top, { Position = UDim2.fromOffset(12, 42), Size = UDim2.fromOffset(110, 16), TextSize = 13, Font = BODY, TextXAlignment = Enum.TextXAlignment.Left, Text = "Next groceries" })
	local track = make("Frame", { Position = UDim2.fromOffset(128, 49), Size = UDim2.new(1, -150, 0, 2), BackgroundColor3 = Color3.fromHex("8a6a94"), BorderSizePixel = 0 }, top)
	local runner = Hud.icon("bag", track, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(26, 26) }, INK)
	runner.BackgroundTransparency = 1

	-- Left: health and what you carry
	local left = make("Frame", { Size = UDim2.fromOffset(200, 250), BackgroundTransparency = 1 }, hud)
	local hpBar = edge(box(left, { Position = UDim2.new(0, 16, 0, 66), Size = UDim2.fromOffset(190, 24) }, 12), 3)
	local hpFill = box(hpBar, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = GREEN, ZIndex = 2 }, 12)
	local hpText = text(hpBar, { Size = UDim2.fromScale(1, 1), TextSize = 16, ZIndex = 3 })
	local coins = text(left, { Position = UDim2.new(0, 16, 0, 94), Size = UDim2.fromOffset(190, 22), TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.4, TextStrokeColor3 = INK })
	local gear = {}
	for i = 1, Data.SLOTS * 2 do
		local x, y = (i - 1) % Data.SLOTS, (i - 1) // Data.SLOTS
		local v = make("ViewportFrame", { Position = UDim2.new(0, 16 + x * 42, 0, 120 + y * 42), Size = UDim2.fromOffset(38, 38), BackgroundColor3 = y == 0 and Color3.fromHex("f3dfc4") or Color3.fromHex("cfe3da"), BackgroundTransparency = 0.7, BorderSizePixel = 0 }, left)
		v.Ambient, v.LightDirection = Color3.fromRGB(170, 160, 175), Vector3.new(-1, -1.6, -1)
		round(v, 8)
		local n = text(left, { Position = v.Position + UDim2.fromOffset(20, 24), Size = UDim2.fromOffset(24, 16), TextSize = 13, ZIndex = 4, TextStrokeTransparency = 0, TextStrokeColor3 = INK, Text = "" })
		gear[i] = { v = v, n = n }
	end
	local streak = text(hud, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 82), Size = UDim2.fromOffset(300, 28), TextSize = 22, TextColor3 = SUN, TextStrokeTransparency = 0, TextStrokeColor3 = INK, Text = "" })

	-- A street favour: what to do, how far you are, how long you have
	local fav = edge(box(hud, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 82), Size = UDim2.fromOffset(300, 34), BackgroundColor3 = PAPER, Visible = false }), 3)
	local favFill = box(fav, { Position = UDim2.new(0, 8, 1, -9), Size = UDim2.new(0, 0, 0, 5), BackgroundColor3 = GREEN }, 3)
	local favText = text(fav, { Position = UDim2.fromOffset(10, 3), Size = UDim2.new(1, -96, 0, 22), TextSize = 15, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
	local favSide = text(fav, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 3), Size = UDim2.fromOffset(84, 22), TextSize = 15, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Right })
	local upright = false
	local function topRow() -- the row in a row, below the favour when there is one
		streak.Position = UDim2.new(0.5, upright and 112 or 0, 0, (upright and 90 or 82) + (fav.Visible and 38 or 0))
	end

	-- Banner, tip, and what is in the nearest bag
	local banner = text(hud, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 112), Size = UDim2.new(1, -40, 0, 44), TextSize = 36, TextStrokeTransparency = 0, TextStrokeColor3 = INK, Text = "", TextTransparency = 1 })
	local tip = edge(round(text(hud, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(350, 54), BackgroundTransparency = 0, BackgroundColor3 = PAPER, TextColor3 = INK, Font = BODY, TextSize = 16, TextWrapped = true, Visible = false })), 3)
	local offer = edge(box(hud, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(330, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = PAPER, Visible = false }), 3)
	make("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }, tip)
	make("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, offer)
	make("UIPadding", { PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, offer)

	-- The kick
	local kick = button(hud, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -28, 1, -36), Size = UDim2.fromOffset(92, 92), Text = "Kick", TextSize = 26 }, function()
		send("kick")
	end)
	kick:SetAttribute("Quiet", true) -- it has its own sound
	kick:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
	local leave = button(left, { Position = UDim2.new(0, 16, 0, 212), Size = UDim2.fromOffset(84, 30), Text = "Give up", TextSize = 16, BackgroundColor3 = PAPER }, function() end)
	local sure = 0
	leave.Activated:Connect(function() -- asks once before it ends your run
		if os.clock() - sure < 3 then
			sure = 0
			leave.Text = "Give up"
			send("leave")
		else
			sure = os.clock()
			leave.Text = "Sure?"
			task.delay(3, function()
				leave.Text = "Give up"
			end)
		end
	end)
	local quiet = button(left, { Position = UDim2.new(0, 108, 0, 212), Size = UDim2.fromOffset(92, 30), Text = "Sound on", TextSize = 15, BackgroundColor3 = PAPER }, function()
		send("sound")
	end)
	-- Down: use a revive, buy one, or let it go
	local upBox = edge(box(hud, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(330, 214), BackgroundColor3 = PAPER, Visible = false, ZIndex = 10 }, 18), 4)
	text(upBox, { Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 34), Text = "You are down", TextSize = 28, TextColor3 = Color3.fromHex("d9372c") })
	local upNote = text(upBox, { Position = UDim2.fromOffset(14, 44), Size = UDim2.new(1, -28, 0, 22), TextSize = 15, Font = BODY, TextColor3 = INK })
	local upHave, upId = 0, 0
	local upYes = button(upBox, { Position = UDim2.fromOffset(18, 74), Size = UDim2.fromOffset(294, 58), TextSize = 22, Text = "" }, function()
		if upHave > 0 then
			send("revive")
		else
			upId += 1 -- Roblox's window is open now, so stop the clock
			upNote.Text = "Waiting for Roblox"
			send("buy", "revive")
		end
	end)
	button(upBox, { Position = UDim2.fromOffset(18, 144), Size = UDim2.fromOffset(294, 54), TextSize = 19, Text = "No thanks", BackgroundColor3 = Color3.fromHex("f3dfc4") }, function()
		upId += 1
		upBox.Visible = false
		self.ui("close")
		send("stay")
	end)
	local prices = {} -- the real prices, asked from Roblox; false: not for sale. Until Roblox answers, no number is shown
	local function price(key)
		return Store.get(key).id == 0 and "Free test" or prices[key] and `{prices[key]} Robux` or prices[key] == false and "Not for sale now" or "See the price"
	end
	function self.setOfferUp(o)
		upId += 1
		local id = upId
		upHave = o.have
		upYes.Text = o.have > 0 and `Get back up ({o.have} left)` or prices.revive and `Get back up: {price("revive")}` or "Get back up"
		upBox.Visible = true
		self.ui("open")
		task.spawn(function()
			for t = math.ceil(o.secs), 1, -1 do
				if id ~= upId then
					return
				end
				upNote.Text = `Full health, right where you are. {t} seconds left`
				task.wait(1)
			end
			if id == upId then
				upBox.Visible = false
			end
		end)
	end
	local flash = make("Frame", { Name = "Hurt", Size = UDim2.fromScale(1, 1), BackgroundColor3 = RED, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 0 }, whole)

	-- ---------- Menus ----------
	-- The page in the middle; what you own and the pages to pick from stand beside it, or above and below on an upright phone.
	-- place() at the end of this part puts them there. On the Street page the paper is gone: logo, level and Play stand in the evening
	local menu = make("Frame", { Name = "Menu", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
	local mscale = make("UIScale", { Scale = 1 }, menu)
	local SAND, PLUM, BROWN, DULL = Color3.fromHex("f3dfc4"), Color3.fromHex("5a4366"), Color3.fromHex("8a5a1c"), Color3.fromHex("d8c7b0")
	local LEFT = Enum.TextXAlignment.Left
	local stage = make("Frame", { Name = "Stage", Size = UDim2.fromOffset(628, 374), BackgroundTransparency = 1 }, menu)
	local panel = edge(box(stage, { Name = "Panel", Size = UDim2.fromOffset(430, 374), BackgroundColor3 = PAPER }, 20), 4)
	local purseBox = edge(box(stage, { Name = "Purse", Position = UDim2.fromOffset(442, 0), Size = UDim2.fromOffset(186, 106), BackgroundColor3 = PAPER, Visible = false }, 20), 4)
	local rail = edge(box(stage, { Name = "Rail", Position = UDim2.fromOffset(442, 116), Size = UDim2.fromOffset(186, 258), BackgroundColor3 = PAPER, Visible = false }, 20), 4)
	local guest = Hud.icon("walker", stage, { Name = "Guest", Position = UDim2.fromOffset(-142, 64), Size = UDim2.fromOffset(230, 330), BackgroundTransparency = 1, ZIndex = 0, Visible = false }) -- looks around the corner of the Street page
	do
		local dusk = make("Frame", { Name = "Dusk", Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, ZIndex = -5 }, whole)
		Logo.sky(dusk, 0.12)
		menu:GetPropertyChangedSignal("Visible"):Connect(function()
			dusk.Visible = menu.Visible
		end)
	end
	local function label(parent, x, y, w, h, s, size, color, props)
		props = props or {}
		props.Position, props.Size, props.Text, props.TextSize, props.TextColor3 = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), s, size, color or INK
		return text(parent, props)
	end
	local function hue(q)
		return Color3.fromHex(Progress.QUALITY[q].color)
	end
	local function clear(o)
		for _, c in o:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
	end
	-- a square picture of one reward or piece of gear
	local function tile(parent, x, y, size, model, bg, tag, fn)
		local f = make("TextButton", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size), BackgroundColor3 = bg, BorderSizePixel = 0, Text = "", AutoButtonColor = fn ~= nil }, parent)
		edge(round(f, 10), 2)
		if model then
			Hud.icon(model, f, { Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 1, -4), Active = false, BackgroundTransparency = 1 })
		end
		if tag then
			label(f, 0, size - 18, size - 4, 16, tag, 14, PAPER, { TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0, TextStrokeColor3 = INK, ZIndex = 4 })
		end
		if fn then
			f.Activated:Connect(fn)
		end
		return f
	end
	local function rewardRow(parent, y, got, width, size)
		size = math.min(size, (width + 8) / math.max(#got, 1) - 8)
		local x = (width - #got * (size + 8) + 8) / 2
		for i, e in got do
			tile(parent, x + (i - 1) * (size + 8), y, size, e.gear or e.icon or Progress.ICONS[e.k], e.gear and hue(e.q) or SAND, e.gear and "New" or `+{e.n}`)
		end
	end

	local rankBox = box(purseBox, { Position = UDim2.fromOffset(13, 11), Size = UDim2.fromOffset(160, 32), BackgroundColor3 = INK }, 10)
	local rankText = label(rankBox, 0, 2, 0, 20, "", 16, PAPER, {})
	rankText.Size = UDim2.new(1, 0, 0, 20)
	local rankBar = box(rankBox, { Position = UDim2.fromOffset(10, 23), Size = UDim2.new(1, -20, 0, 5), BackgroundColor3 = Color3.fromHex("6d4f7a") }, 3)
	local rankFill = box(rankBar, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN }, 3)
	local purse, purseIcon = {}, {}
	for _, k in { "coins", "bolts", "wood", "gold" } do
		purseIcon[k] = Hud.icon(Progress.ICONS[k], purseBox, { Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 1 })
		purse[k] = label(purseBox, 0, 0, 54, 24, "", 17, INK, { TextXAlignment = LEFT })
	end

	local pages, tabs, tabNames = {}, {}, { "Street", "Gear", "Skills", "Crates", "Daily", "Shop" }
	local current, over, show = "Street", nil, nil
	local more -- weekly event, mastery, titles and encores: see Pages.luau
	local UNDER = { Spin = "Daily", Night = "Street", Today = "Street", Team = "Street", Giant = "Street", Friends = "Street", Week = "Daily", Mastery = "Daily", Titles = "Daily", Season = "Daily", SeasonPass = "Daily", Looks = "Daily" } -- pages behind a tab
	self.onSettings = function() end
	self.front = function() end -- the button to start on in a panel that lies over the menu
	self.ui = self.ui or function(_kind) end -- a menu sound, see Taps.luau. Main puts the real one here
	local news = make("Frame", { Name = "News", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 40 }, gui) -- messages: over the menu, and over your corner when you are there
	local nscale = make("UIScale", { Scale = 1 }, news)
	local TABICON = { Street = "hatcone", Gear = "hardhat", Skills = "boxgloves", Crates = "crate", Daily = "parcel", Shop = "bag" } -- a new page without one gets a star
	local pageX, newsY, toast, askBox = 14, 14, nil, nil
	local lastSize, newcomer = nil, true -- newcomer: has not played yet and sees only what is needed to start
	local function place() -- where everything stands on this screen. tools/look.py draws it
		if not lastSize then
			return
		end
		local real = lastSize
		pcall(function() -- without the notch
			local free = GuiService:GetInsetArea(Enum.ScreenInsets.DeviceSafeInsets)
			local size = free.Max - free.Min
			if size.X > 50 and size.Y > 50 and size.X <= real.X and size.Y <= real.Y then
				real = size
			end
		end)
		local tall, n = real.X < real.Y, #tabNames
		local cols = tall and math.max(3, math.ceil(n / 2)) or 2
		local rows = math.ceil(n / cols)
		local W, H, k, x, y
		if tall then
			W, H = 416, 374
			if not newcomer then
				H += 56 + 8 + rows * 59 + 13
			end
			k = math.clamp(math.min(real.X / 420, (real.Y - 70) / H), 0.4, 2.1)
			x, y = (real.X - W * k) / 2, math.max((real.Y - H * k) * 0.6, 62) -- a little lower: closer to the thumbs
		else
			W, H = newcomer and 430 or 628, 374
			k = math.clamp(math.min((real.X - 16) / 628, math.max(math.min(real.Y / 382, 1), real.Y * 0.8 / H)), 0.4, 2.1)
			x, y = (real.X - W * k) / 2, (real.Y - H * k) / 2
			if y < 62 and x < 124 then -- Roblox's own buttons are in the corner at the top left
				k = math.min(k, (real.X - 130) / W)
				x, y = real.X - W * k - 6, (real.Y - H * k) / 2
			end
		end
		mscale.Scale, nscale.Scale = k, k
		menu.Size, news.Size = UDim2.fromScale(1 / k, 1 / k), UDim2.fromScale(1 / k, 1 / k)
		stage.Position, stage.Size = UDim2.fromOffset(x / k, y / k), UDim2.fromOffset(W, H)
		local wide = tall and 416 or 186
		guest.Visible = not tall and current == "Street"
		purseBox.Position, purseBox.Size = UDim2.fromOffset(tall and 0 or 442, 0), UDim2.fromOffset(wide, tall and 48 or 106)
		panel.Position, panel.Size = UDim2.fromOffset(0, tall and not newcomer and 56 or 0), UDim2.fromOffset(tall and 416 or 430, 374)
		pageX = tall and 7 or 14
		for _, p in pages do
			p.Position = UDim2.new(0, pageX, p.Position.Y.Scale, p.Position.Y.Offset)
		end
		newsY = tall and 62 / k or 14
		if not self.away then
			toast.Position, askBox.Position = UDim2.new(0.5, 0, 0, newsY), UDim2.new(0.5, 0, 0, newsY)
		end
		rail.Position, rail.Size = UDim2.fromOffset(tall and 0 or 442, tall and 438 or 116), UDim2.fromOffset(wide, tall and rows * 59 + 13 or 258)
		rankBox.Position, rankBox.Size = UDim2.fromOffset(tall and 10 or 13, tall and 8 or 11), UDim2.fromOffset(tall and 112 or 160, 32)
		for i, key in { "coins", "bolts", "wood", "gold" } do
			local a = tall and ({ 134, 226, 300, 360 })[i] or i % 2 == 1 and 12 or 98
			local b = tall and 11 or i <= 2 and 47 or 74
			purseIcon[key].Position, purse[key].Position = UDim2.fromOffset(a, b), UDim2.fromOffset(a + 28, b + 1)
		end
		local w, h = (wide - 22 - (cols - 1) * 10) / cols, tall and 50 or (236 - (rows - 1) * 9) / rows
		for i, name in tabNames do
			local t = tabs[name]
			t.b.Position, t.b.Size = UDim2.fromOffset(11 + (i - 1) % cols * (w + 10), 11 + (i - 1) // cols * (h + 9)), UDim2.fromOffset(w, h)
			t.pad.PaddingTop = UDim.new(0, h - 21) -- the word stands below the picture
			local s = math.min(h - 19, 46)
			t.icon.Size, t.icon.Position = UDim2.fromOffset(s, s), UDim2.new(0.5, -s / 2, 0, 21 - h + (h - 19 - s) / 2)
			t.dot.Position = UDim2.new(1, -13, 0, 17 - h)
		end
	end
	local function open(name)
		if current and current ~= name then
			self.ui(name == "Street" and "close" or "open")
		end
		current = name
		for k, p in pages do
			p.Visible = k == name
			p.Position = UDim2.fromOffset(pageX, k == "Street" and 0 or 12)
		end
		guest.Visible = name == "Street" and stage.Size.X.Offset > stage.Size.Y.Offset and (lastSize == nil or lastSize.X > lastSize.Y)
		panel.BackgroundTransparency, panel:FindFirstChildOfClass("UIStroke").Enabled = name == "Street" and 1 or 0, name ~= "Street"
		for k, t in tabs do
			t.b.BackgroundColor3 = (k == name or UNDER[name] == k) and SUN or SAND
		end
		if show and self.profile then
			show()
		end
	end
	for i, name in tabNames do
		pages[name] = make("Frame", { Name = name, Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(402, name == "Street" and 374 or 350), BackgroundTransparency = 1, Visible = false }, panel)
		local b = button(rail, { Size = UDim2.fromOffset(80, 75), Text = name, TextSize = 15 }, function()
			open(name)
		end)
		tabs[name] = {
			b = b, pad = make("UIPadding", { PaddingTop = UDim.new(0, 54), PaddingBottom = UDim.new(0, 3) }, b),
			icon = Hud.icon(TABICON[name] or "star", b, { BackgroundTransparency = 1, Active = false }),
			dot = edge(box(b, { Size = UDim2.fromOffset(16, 16), BackgroundColor3 = RED, Visible = false }, 8), 2),
		}
	end

	-- Street: pick a level and play
	local home = pages.Street
	local logo = Logo.new(home, { "HORDE STREET" }, 58)
	logo.AnchorPoint, logo.Position = Vector2.new(0.5, 0.5), UDim2.fromOffset(201, 28)
	local card = edge(box(home, { Position = UDim2.fromOffset(0, 60), Size = UDim2.fromOffset(402, 132), BackgroundColor3 = PAPER }, 16), 4)
	local lvStreet = label(card, 62, 6, 278, 16, "", 14, PLUM, { Font = BODY })
	local lvName = label(card, 62, 21, 278, 32, "", 27)
	local lvGoal = label(card, 62, 51, 278, 18, "", 16, INK, { Font = BODY })
	local starText = {}
	local starWords = { "Half way", "Win", "Win with half health" }
	for i, s in starWords do
		local x = 10 + (i - 1) * 129
		local f = box(card, { Position = UDim2.fromOffset(x, 72), Size = UDim2.fromOffset(124, 42), BackgroundColor3 = SAND }, 10)
		starText[i] = { f = f, name = label(f, 2, 2, 120, 14, s, 11, INK, { Font = BODY }), gain = label(f, 2, 15, 120, 26, "", 15, Color3.fromHex("7a4a10"), { TextWrapped = true }) }
	end
	local soon = label(card, 10, 115, 382, 15, "", 13, Color3.fromHex("b83a0a")) -- what waits further on. Only its name: the rest is a surprise
	local SOON = {
		zombie = function(q)
			return `New zombie at level {q.level}: {q.name}`
		end,
		boss = function(q)
			return `New boss at level {q.level}: {q.name}`
		end,
		move = function(q)
			return `New special move at level {q.level}: {q.name}`
		end,
		buddy = function(q)
			return `New buddy at level {q.level}: {q.name}`
		end,
	}
	local prev, nxt
	local function showLevel()
		local P = self.profile
		if not P then
			return
		end
		self.level = math.clamp(self.level, 1, more.top(P))
		local lv = self.level
		local L = Data.LEVELS[lv]
		lvName.Text, lvStreet.Text, lvGoal.Text = `{lv}. {L.name}`, Data.look(lv).name .. (L.late and ", overtime" or L.hard and ", night shift" or "") .. `. Your strength: {Progress.score(P)}`, Data.goalText(lv) .. (L.twist and `. {Data.twist(L.twist).name}!` or "")
		local gain = { `{20 + lv * 4} coins`, L.goal == "boss" and "Golden key" or "Wooden key", `{6 + lv // 2} bolts` }
		for i, s in starText do
			local have = (P.stars[lv] or 0) >= i
			s.f.BackgroundColor3 = have and SUN or SAND
			s.gain.Text = have and "Done" or gain[i]
		end
		more.card(P, lv, { logo = logo, street = lvStreet, goal = lvGoal, cells = starText, words = starWords })
		prev.Visible, nxt.Visible = lv > 1, lv < more.top(P)
		local q = P.beaten < #Data.LEVELS and Data.nextNew(P.level)
		soon.Text = q and SOON[q.kind](q) or ""
		if self.onLevel then
			self.onLevel(lv)
		end
	end
	prev = button(card, { Position = UDim2.fromOffset(9, 10), Size = UDim2.fromOffset(50, 54), Text = "<", TextSize = 30, BackgroundColor3 = SAND }, function()
		self.level -= 1
		showLevel()
	end)
	nxt = button(card, { Position = UDim2.fromOffset(343, 10), Size = UDim2.fromOffset(50, 54), Text = ">", TextSize = 30, BackgroundColor3 = SAND }, function()
		self.level += 1
		showLevel()
	end)
	local playBtn = button(home, { Position = UDim2.fromOffset(0, 202), Size = UDim2.fromOffset(290, 58), Text = "Play", TextSize = 42 }, function()
		if self.profile then
			send("play", Extra.join(self.level, more.encore))
		end
	end)
	local nextSub, nextPage
	local nextBtn = button(home, { Position = UDim2.fromOffset(0, 270), Size = UDim2.fromOffset(294, 48), Text = "", TextSize = 16, BackgroundColor3 = Color3.fromHex("a8dc86"), Visible = false }, function()
		if nextPage == "Corner" then
			send("corner")
			return
		end
		if nextSub then
			self.pickSub(nextSub)
		end
		if nextPage then
			open(nextPage)
		end
	end)
	local homeNote = edge(round(label(home, 0, 270, 294, 48, "Loading your progress", 14, PLUM, { Font = BODY, TextWrapped = true, BackgroundTransparency = 0, BackgroundColor3 = PAPER }), 14))
	local setBtn = button(home, { Position = UDim2.fromOffset(302, 270), Size = UDim2.fromOffset(100, 48), Text = "Settings", TextSize = 15, BackgroundColor3 = SAND }, function()
		self.onSettings() -- Comfort.luau: picture, sound, shaking, buzzing
	end)
	self.invite = button(home, { Position = UDim2.fromOffset(314, 316), Size = UDim2.fromOffset(88, 30), Text = "Invite", TextSize = 14, BackgroundColor3 = Color3.fromHex("bfe3f0"), Visible = false }, function()
		if self.onInvite then
			self.onInvite()
		end
	end)

	-- All night: endless, with the world's longest nights
	pages.Night = make("Frame", { Name = "Night", Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(402, 350), BackgroundTransparency = 1, Visible = false }, panel)
	local nightBtn = button(home, { Position = UDim2.fromOffset(136, 326), Size = UDim2.fromOffset(130, 48), Text = "All night", TextSize = 16, BackgroundColor3 = PLUM, TextColor3 = PAPER }, function()
		open("Night")
	end)
	-- Your corner: a place of your own to walk around in (CornerView.luau)
	local cornerBtn = button(home, { Position = UDim2.fromOffset(272, 326), Size = UDim2.fromOffset(130, 48), Text = "Your corner", TextSize = 16, BackgroundColor3 = Color3.fromHex("a8dc86") }, function()
		if self.profile and self.profile.level < Corner.FROM then
			self.toast(`Opens at level {Corner.FROM}`)
			self.ui("bad")
		else
			send("corner")
		end
	end)
	local cornerDot = edge(box(cornerBtn, { Position = UDim2.new(1, -12, 0, -4), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = RED, Visible = false }, 7), 2)
	-- Your team: who is in it, who else is here, and looking for someone to play with
	pages.Team = make("Frame", { Name = "Team", Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(402, 350), BackgroundTransparency = 1, Visible = false }, panel)
	local SKY = Color3.fromHex("bfe3f0")
	self.invite.Parent = pages.Team
	self.invite.Position, self.invite.Size, self.invite.Text, self.invite.TextSize = UDim2.fromOffset(264, 302), UDim2.fromOffset(138, 48), "Ask friends", 17
	local teamBtn = button(home, { Position = UDim2.fromOffset(298, 202), Size = UDim2.fromOffset(104, 58), Text = "Team", TextSize = 18, BackgroundColor3 = SKY }, function()
		open("Team")
	end)
	label(pages.Team, 0, 0, 402, 26, "Your team", 24, PLUM)
	local crewRow = make("Frame", { Position = UDim2.fromOffset(0, 28), Size = UDim2.fromOffset(402, 74), BackgroundTransparency = 1 }, pages.Team)
	local teamText = label(pages.Team, 0, 103, 402, 20, "", 13, PLUM, { Font = BODY })
	local hereList = make("ScrollingFrame", { Position = UDim2.fromOffset(0, 180), Size = UDim2.fromOffset(402, 117), BackgroundColor3 = SAND, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = PLUM, CanvasSize = UDim2.new() }, pages.Team)
	round(hereList, 12)
	button(pages.Team, { Position = UDim2.fromOffset(0, 302), Size = UDim2.fromOffset(84, 48), Text = "Back", TextSize = 18, BackgroundColor3 = SAND }, function()
		open("Street")
	end)
	local lookBtn = button(pages.Team, { Position = UDim2.fromOffset(92, 302), Size = UDim2.fromOffset(164, 48), Text = "Find a team", TextSize = 18 }, function()
		send(self.crew and #self.crew.crew > 1 and "part" or "look")
	end)
	local asked = {} -- [user id] = when you invited them
	local function showTeam()
		local C = self.crew
		local id = Players.LocalPlayer.UserId
		clear(crewRow)
		clear(hereList)
		if not C then
			return
		end
		for i = 1, Data.TEAM do
			local q = C.crew[i]
			local f = box(crewRow, { Position = UDim2.fromOffset((i - 1) * 67.6, 0), Size = UDim2.fromOffset(64, 74), BackgroundColor3 = q and (q.id == id and SUN or SKY) or SAND }, 12)
			local n = label(f, 3, 8, 58, 24, "", 13, q and INK or BROWN, { TextTruncate = Enum.TextTruncate.AtEnd })
			n:SetAttribute("Raw", q ~= nil and q.id ~= id) -- a name: never translated
			n.Text = q and (q.id == id and "You" or q.name) or "Free spot"
			label(f, 3, 34, 58, 18, q and `Level {q.level}` or "", 11, INK, { Font = BODY })
			label(f, 3, 52, 58, 16, q and q.id == C.lead and #C.crew > 1 and "Leader" or "", 11, BROWN)
		end
		local many = #C.crew > 1
		teamText.Text = self.mates.teamText(C)
		lookBtn.Text = many and "Leave team" or C.looking and "Stop looking" or "Find a team"
		lookBtn.BackgroundColor3 = (many or C.looking) and SAND or SUN
		if #C.others == 0 then
			label(hereList, 10, 50, 382, 50, "Nobody else is here right now. Ask your friends to come and play", 15, BROWN, { Font = BODY, TextWrapped = true })
		end
		for i, q in C.others do
			local f = box(hereList, { Position = UDim2.fromOffset(6, 6 + (i - 1) * 56), Size = UDim2.fromOffset(382, 52), BackgroundColor3 = PAPER }, 10)
			local n = label(f, 12, 0, 150, 52, "", 16, INK, { TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd })
			n:SetAttribute("Raw", true)
			n.Text = q.name
			label(f, 166, 0, 110, 52, q.friend and `Friend, level {q.level}` or `Level {q.level}`, 13, q.friend and Color3.fromHex("2f8f4a") or BROWN, { Font = BODY, TextXAlignment = LEFT })
			local free = not q.busy and #C.crew < Data.TEAM and os.clock() - (asked[q.id] or -99) > 10
			button(f, { Position = UDim2.fromOffset(282, 2), Size = UDim2.fromOffset(97, 48), Text = q.busy and "Playing" or os.clock() - (asked[q.id] or -99) <= 10 and "Asked" or "Invite", TextSize = 14, BackgroundColor3 = free and SUN or DULL }, function()
				if free then
					asked[q.id] = os.clock()
					send("ask", q.id)
					showTeam()
				else
					self.ui("bad")
				end
			end)
		end
		hereList.CanvasSize = UDim2.fromOffset(0, 8 + #C.others * 56)
	end
	function self.setCrew(C)
		self.crew = C
		local lead = C.lead == Players.LocalPlayer.UserId
		teamBtn.Text = #C.crew > 1 and `Team {#C.crew}/{Data.TEAM}` or C.looking and "Looking" or "Team"
		teamBtn.BackgroundColor3 = #C.crew > 1 and Color3.fromHex("a8dc86") or SKY
		playBtn.Text = lead and "Play" or "Ready"
		if current == "Team" then
			showTeam()
		end
	end
	-- A short message on top of the menu, and the question when somebody invites you
	toast = edge(round(text(news, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(330, 38), BackgroundTransparency = 0, BackgroundColor3 = INK, TextSize = 16, Visible = false, ZIndex = 30 }), 12), 3)
	local toastId = 0
	function self.toast(s)
		if self.inRun then
			self.note(s)
			return
		end
		toastId += 1
		local id = toastId
		toast.Text, toast.Visible = s, true
		task.delay(3, function()
			if id == toastId then
				toast.Visible = false
			end
		end)
	end
	askBox = edge(box(news, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(360, 114), BackgroundColor3 = PAPER, Visible = false, ZIndex = 31 }, 16), 4)
	local askText = label(askBox, 12, 8, 336, 42, "", 17, INK, { TextWrapped = true })
	local waiting = {} -- invites you have not answered; one is shown at a time
	local function nextAsk()
		while waiting[1] and os.clock() - waiting[1].at > 50 do
			table.remove(waiting, 1)
		end
		local q = waiting[1]
		askBox.Visible = q ~= nil
		askText.Text = q and `{q.name} (level {q.level}) wants to play with you` or ""
	end
	local function answer(what)
		local q = table.remove(waiting, 1)
		if q then
			send(what, q.id)
		end
		nextAsk()
	end
	button(askBox, { Position = UDim2.fromOffset(14, 56), Size = UDim2.fromOffset(200, 48), Text = "Join", TextSize = 20 }, function()
		answer("yes")
	end)
	button(askBox, { Position = UDim2.fromOffset(224, 56), Size = UDim2.fromOffset(122, 48), Text = "No thanks", TextSize = 16, BackgroundColor3 = SAND }, function()
		self.ui("close")
		answer("no")
	end)
	function self.invited(q)
		for _, o in waiting do
			if o.id == q.id then
				return
			end
		end
		q.at = os.clock()
		if #waiting < 5 then
			table.insert(waiting, q)
		end
		nextAsk()
		task.delay(51, nextAsk)
	end
	-- Today: the daily challenge
	pages.Today = make("Frame", { Name = "Today", Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(402, 350), BackgroundTransparency = 1, Visible = false }, panel)
	local todayBtn = button(home, { Position = UDim2.fromOffset(0, 326), Size = UDim2.fromOffset(130, 48), Text = "Daily challenge", TextSize = 15, BackgroundColor3 = Color3.fromHex("ff9a3d") }, function()
		open("Today")
	end)
	label(pages.Today, 0, 0, 402, 32, "Daily challenge", 28, PLUM)
	label(pages.Today, 0, 32, 402, 20, `Survive {Data.DAILY_SECS} seconds with two twists. The whole world plays the same one`, 12, PLUM, { Font = BODY })
	local tw = {}
	for i = 1, 2 do
		local f = box(pages.Today, { Position = UDim2.fromOffset(0, 60 + (i - 1) * 78), Size = UDim2.fromOffset(402, 70), BackgroundColor3 = SAND }, 14)
		label(f, 14, 8, 60, 54, i == 1 and "First" or "Then", 16, BROWN, { TextXAlignment = LEFT })
		tw[i] = { a = label(f, 78, 8, 310, 26, "", 20, INK, { TextXAlignment = LEFT }), b = label(f, 78, 34, 310, 28, "", 13, PLUM, { Font = BODY, TextWrapped = true, TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top }) }
	end
	local tPrize = label(box(pages.Today, { Position = UDim2.fromOffset(0, 218), Size = UDim2.fromOffset(402, 60), BackgroundColor3 = PLUM }, 14), 10, 0, 382, 60, "", 15, PAPER, { TextWrapped = true })
	button(pages.Today, { Position = UDim2.fromOffset(0, 288), Size = UDim2.fromOffset(100, 58), Text = "Back", TextSize = 20, BackgroundColor3 = SAND }, function()
		open("Street")
	end)
	local todayPlay = button(pages.Today, { Position = UDim2.fromOffset(110, 288), Size = UDim2.fromOffset(292, 58), Text = "", TextSize = 26 }, function()
		if self.profile and self.profile.level >= Data.DAILY_FROM then
			send("play", -1)
		else
			self.ui("bad")
		end
	end)
	local function showToday(day)
		local P = self.profile
		local yes, won = P.level >= Data.DAILY_FROM, P.dailyDay >= day
		for i, T in { (Data.daily(day)) , (select(2, Data.daily(day))) } do
			tw[i].a.Text, tw[i].b.Text = T.name, T.text:sub(1, 1):upper() .. T.text:sub(2)
		end
		tPrize.Text = won and `Won today! Come back tomorrow for a new one. Won so far: {P.dailies}` or `First win of the day: a golden key and double coins. Won so far: {P.dailies}`
		todayPlay.Text = not yes and `Opens at level {Data.DAILY_FROM}` or won and "Play again" or "Start"
		todayPlay.BackgroundColor3 = yes and SUN or DULL
	end
	local nightPlay, showNight
	do
		label(pages.Night, 0, 0, 402, 32, "All night", 28, PLUM)
		local nBox = box(pages.Night, { Position = UDim2.fromOffset(0, 38), Size = UDim2.fromOffset(196, 240), BackgroundColor3 = SAND }, 14)
		label(nBox, 12, 8, 172, 66, "No end. Every minute brings a twist, every second minute a boss.", 13, PLUM, { Font = BODY, TextWrapped = true, TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top })
		local nBest = label(nBox, 0, 72, 196, 28, "", 21)
		local nGoals = {}
		for i, m in Progress.NIGHT_GOALS do
			local f = box(nBox, { Position = UDim2.fromOffset(10, 106 + (i - 1) * 32), Size = UDim2.fromOffset(176, 27), BackgroundColor3 = PAPER }, 8)
			label(f, 10, 0, 90, 27, `{m} minutes`, 14, INK, { TextXAlignment = LEFT })
			nGoals[i] = { f = f, t = label(f, 76, 0, 92, 27, "", 12, BROWN, { Font = BODY, TextXAlignment = Enum.TextXAlignment.Right }) }
		end
		local tBox = box(pages.Night, { Position = UDim2.fromOffset(206, 38), Size = UDim2.fromOffset(196, 240), BackgroundColor3 = PLUM }, 14)
		label(tBox, 0, 6, 196, 22, "Longest in the world", 16, SUN)
		local rows = {}
		for i = 1, 10 do
			rows[i] = {
				a = label(tBox, 12, 8 + i * 20, 128, 20, "", 13, PAPER, { Font = BODY, TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd }),
				b = label(tBox, 136, 8 + i * 20, 48, 20, "", 14, PAPER, { TextXAlignment = Enum.TextXAlignment.Right }),
			}
		end
		button(pages.Night, { Position = UDim2.fromOffset(0, 288), Size = UDim2.fromOffset(100, 58), Text = "Back", TextSize = 20, BackgroundColor3 = SAND }, function()
			open("Street")
		end)
		nightPlay = button(pages.Night, { Position = UDim2.fromOffset(110, 288), Size = UDim2.fromOffset(292, 58), Text = "", TextSize = 26 }, function()
			if self.profile and self.profile.level >= Data.NIGHT_FROM then
				send("play", 0)
			else
				self.ui("bad")
			end
		end)
		local best = {}
		function showNight()
			local P = self.profile
			local yes = P.level >= Data.NIGHT_FROM
			nBest.Text = P.night > 0 and `Your best: {Data.clock(P.night)}` or "Not tried yet"
			for i, g in nGoals do
				local done = P.night >= Progress.NIGHT_GOALS[i] * 60
				g.f.BackgroundColor3, g.t.Text = done and SUN or PAPER, done and "Done" or "Golden key"
			end
			for i, r in rows do
				local e = best[i]
				local mine = e and e.id == Players.LocalPlayer.UserId
				r.a:SetAttribute("Raw", e ~= nil) -- a player's name is never translated
				r.a.Text, r.b.Text = e and `{i}. {e.name}` or i == 1 and "Nobody yet. Be first!" or "", e and Data.clock(e.secs) or ""
				r.a.TextColor3, r.b.TextColor3 = mine and SUN or PAPER, mine and SUN or PAPER
			end
			nightPlay.Text = yes and "Start the night" or `Opens at level {Data.NIGHT_FROM}`
			nightPlay.BackgroundColor3 = yes and SUN or DULL
		end
		function self.setTop(list)
			best = list
			if self.profile and current == "Night" then
				showNight()
			end
		end
	end

	-- Gear: six things you wear, and everything else you found
	local isWorn, showGear
	do
		local gearPage, picked = pages.Gear, nil
		local wornRow = make("Frame", { Size = UDim2.fromOffset(402, 82), BackgroundTransparency = 1 }, gearPage)
		local bagList = make("ScrollingFrame", { Position = UDim2.fromOffset(0, 88), Size = UDim2.fromOffset(402, 148), BackgroundColor3 = SAND, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = PLUM, CanvasSize = UDim2.new() }, gearPage)
		round(bagList, 12)
		local detail = box(gearPage, { Position = UDim2.fromOffset(0, 242), Size = UDim2.fromOffset(402, 108), BackgroundColor3 = SAND }, 12)
		local gearKey -- what the lists show now, so pictures are only rebuilt when something changed
		function isWorn(P, g)
			return P.worn[Progress.GEAR[g.k].slot] == g.id
		end
		function showGear()
			local P = self.profile
			local sel
			for _, g in P.gear do
				if g.id == picked then
					sel = g
				end
			end
			if not sel then
				for _, g in P.gear do
					if isWorn(P, g) and (not sel or Progress.GEAR[g.k].slot == "tool") then
						sel = g
					end
				end
				picked = sel and sel.id
			end
			local key = tostring(picked)
			for _, g in P.gear do
				key ..= `|{g.id},{g.k},{g.q},{g.l},{isWorn(P, g)}`
			end
			if key ~= gearKey then
				gearKey = key
				clear(wornRow)
				clear(bagList)
				local at = bagList.CanvasPosition
				local function choose(g)
					return function()
						picked = g.id
						showGear()
					end
				end
				for i, slot in Progress.SLOTS do
					local g
					for _, q in P.gear do
						if q.id == P.worn[slot] then
							g = q
						end
					end
					local x = (i - 1) * 68
					local t = tile(wornRow, x + 1, 2, 60, g and g.k, g and hue(g.q) or DULL, g and tostring(g.l), g and choose(g) or nil)
					if g and g.id == picked then
						t:FindFirstChildOfClass("UIStroke").Thickness = 4
					end
					label(wornRow, x - 4, 64, 70, 16, Progress.SLOT_NAMES[slot], 11, PLUM, { Font = BODY })
				end
				local rest = {}
				for _, g in P.gear do
					if not isWorn(P, g) then
						table.insert(rest, g)
					end
				end
				table.sort(rest, function(a, b)
					if a.q ~= b.q then
						return a.q > b.q
					elseif a.k ~= b.k then
						return a.k < b.k
					end
					return a.l > b.l or a.l == b.l and a.id < b.id
				end)
				for i, g in rest do
					local t = tile(bagList, 9 + (i - 1) % 7 * 55, 9 + (i - 1) // 7 * 55, 48, g.k, hue(g.q), tostring(g.l), choose(g))
					if g.id == picked then
						t:FindFirstChildOfClass("UIStroke").Thickness = 4
					end
				end
				if #rest == 0 then
					label(bagList, 20, 50, 362, 44, "Win levels and open crates to find gear. Three of the same join into a better one.", 15, PLUM, { Font = BODY, TextWrapped = true })
				end
				bagList.CanvasSize = UDim2.fromOffset(0, math.ceil(#rest / 7) * 55 + 14)
				bagList.CanvasPosition = at
			end
			clear(detail)
			if not sel then
				return
			end
			local G, Q = Progress.GEAR[sel.k], Progress.QUALITY[sel.q]
			label(detail, 12, 5, 380, 22, `{Q.name} {string.lower(G.name)}, level {sel.l} of {Progress.cap(sel.q)}`, 18, INK, { TextXAlignment = LEFT })
			label(detail, 12, 26, 380, 18, `{Progress.statText(sel)}.  {Progress.perkText(sel)}`, 13, PLUM, { Font = BODY, TextXAlignment = LEFT })
			local c, b = Progress.upCost(sel)
			local full = sel.l >= Progress.cap(sel.q)
			local can = not full and P.coins >= c and P.bolts >= b
			button(detail, { Position = UDim2.fromOffset(8, 50), Size = UDim2.fromOffset(152, 50), Text = full and "Merge to go higher" or `Upgrade\n{c} coins, {b} bolts`, TextSize = 15, BackgroundColor3 = can and SUN or DULL }, function()
				send("up", sel.id)
			end)
			local n = math.min(#Progress.mates(P, sel), 2) + 1
			button(detail, { Position = UDim2.fromOffset(168, 50), Size = UDim2.fromOffset(86, 50), Text = sel.q >= 5 and "Best" or `Merge\n{n} of 3`, TextSize = 15, BackgroundColor3 = n >= 3 and sel.q < 5 and SUN or DULL }, function()
				send("merge", sel.id)
			end)
			if isWorn(P, sel) then
				button(detail, { Position = UDim2.fromOffset(262, 50), Size = UDim2.fromOffset(132, 50), Text = "Merge everything", TextSize = 15, BackgroundColor3 = Color3.fromHex("bfe3f0") }, function()
					send("mergeall")
				end)
			else
				button(detail, { Position = UDim2.fromOffset(262, 50), Size = UDim2.fromOffset(132, 50), Text = "Wear", TextSize = 20, BackgroundColor3 = GREEN }, function()
					send("wear", sel.id)
				end)
			end
		end
	end

	-- Talents: the first of the pages under Skills. The path itself is in Path.luau
	local skills, skillTab = pages.Skills, "Talents"
	local subs, subBtn = {}, {}
	local function pickSub(k)
		if k ~= skillTab then
			self.ui("open")
		end
		skillTab = k
		for q, f in subs do
			f.Visible, subBtn[q].BackgroundColor3 = q == k, q == k and SUN or SAND
		end
		if show and self.profile then
			show()
		end
	end
	self.pickSub = pickSub
	local subDot = {}
	for n, k in { "Talents", "Weapons", "Moves", "Buddies", "Album", "Hats" } do
		subs[k] = make("Frame", { Name = k, Position = UDim2.fromOffset(0, 54), Size = UDim2.fromOffset(402, 296), BackgroundTransparency = 1, Visible = k == skillTab }, skills)
		subBtn[k] = button(skills, { Position = UDim2.fromOffset((n - 1) * 68, 0), Size = UDim2.fromOffset(61, 48), Text = k, TextSize = 13, BackgroundColor3 = k == skillTab and SUN or SAND }, function()
			pickSub(k)
		end)
		subDot[k] = edge(box(subBtn[k], { Position = UDim2.new(1, -12, 0, -4), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = RED, Visible = false }, 7), 2)
	end
	local talentPage = subs.Talents
	local path = Path.new({ make = make, round = round, edge = edge, box = box, button = button, label = label, icon = Hud.icon, send = send, SUN = SUN, SAND = SAND, PLUM = PLUM, BROWN = BROWN, DULL = DULL, INK = INK, PAPER = PAPER }, talentPage)
	local function showTalents()
		path.show(self.profile)
	end

	-- Weapons: what you can find in the bags, what each one turns into, and who works with whom
	local armRows = {}
	local arms = make("ScrollingFrame", { Size = UDim2.fromOffset(406, 296), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = PLUM, CanvasSize = UDim2.fromOffset(0, #Data.WEAPON_ORDER * 83) }, subs.Weapons)
	for i, k in Data.WEAPON_ORDER do
		local W, mates = Data.WEAPONS[k], {}
		for _, T in Data.TEAMS do
			if T.a == k or T.b == k then
				table.insert(mates, Data.WEAPONS[T.a == k and T.b or T.a].name)
			end
		end
		local f = box(arms, { Position = UDim2.fromOffset(0, (i - 1) * 83), Size = UDim2.fromOffset(394, 78), BackgroundColor3 = SAND }, 12)
		Hud.icon(k, f, { Position = UDim2.fromOffset(6, 12), Size = UDim2.fromOffset(52, 52), BackgroundTransparency = 1 })
		label(f, 64, 4, 200, 20, W.name, 17, INK, { TextXAlignment = LEFT })
		label(f, 64, 23, 324, 16, W.text[1], 12, PLUM, { Font = BODY, TextXAlignment = LEFT })
		label(f, 64, 39, 324, 16, `Becomes: {W.evo[1].name} or {W.evo[2].name}`, 12, PLUM, { Font = BODY, TextXAlignment = LEFT })
		label(f, 64, 55, 324, 16, `Teams up with: {table.concat(mates, " and ")}`, 12, PLUM, { Font = BODY, TextXAlignment = LEFT })
		armRows[k] = { f = f, note = label(f, 268, 4, 118, 20, "", 14, PLUM, { TextXAlignment = Enum.TextXAlignment.Right }) }
	end
	local function showWeapons()
		for k, q in armRows do
			local open_ = Data.weaponOpen(k, self.profile.level)
			q.note.Text = open_ and "Open" or `From level {Data.WEAPONS[k].at}`
			q.note.TextColor3 = open_ and Color3.fromHex("1f6b35") or PLUM
			q.f.BackgroundColor3 = open_ and SAND or DULL
		end
	end

	-- Special moves: one button in the run, and here you choose what it does
	local showMoves
	do
		local moveRows = {}
		local moveList = make("ScrollingFrame", { Size = UDim2.fromOffset(408, 296), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = PLUM, CanvasSize = UDim2.fromOffset(0, #Data.MOVE_ORDER * 61) }, subs.Moves) -- the next row peeks out, so you see that there is more
		for i, k in Data.MOVE_ORDER do
			local M = Data.MOVES[k]
			local f = box(moveList, { Position = UDim2.fromOffset(0, (i - 1) * 61), Size = UDim2.fromOffset(392, 56), BackgroundColor3 = SAND }, 12)
			Hud.icon(M.icon, f, { Position = UDim2.fromOffset(6, 5), Size = UDim2.fromOffset(47, 47), BackgroundTransparency = 1 })
			label(f, 60, 4, 220, 20, M.name, 17, INK, { TextXAlignment = LEFT })
			label(f, 60, 23, 236, 32, `{M.text}. Ready every {M.cd} seconds`, 12, PLUM, { Font = BODY, TextWrapped = true, TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top })
			moveRows[k] = button(f, { Position = UDim2.fromOffset(298, 4), Size = UDim2.fromOffset(89, 48), Text = "", TextSize = 16 }, function()
				send("move", k)
			end)
		end
		function showMoves()
			local P = self.profile
			for k, b in moveRows do
				local at, mine = Data.MOVES[k].at, Progress.move(P) == k
				b.Text = mine and "Chosen" or P.level >= at and "Choose" or `Level {at}`
				b.BackgroundColor3 = mine and Color3.fromHex("a8dc86") or P.level >= at and SUN or DULL
			end
		end
	end
	-- Buddies: one of them comes along
	local pals = {}
	for i, k in Data.BUDDY_ORDER do
		local B = Data.BUDDIES[k]
		local f = box(subs.Buddies, { Position = UDim2.fromOffset(0, (i - 1) * 59.5), Size = UDim2.fromOffset(402, 56), BackgroundColor3 = SAND }, 12)
		Hud.icon(k, f, { Position = UDim2.fromOffset(6, 5), Size = UDim2.fromOffset(47, 47), BackgroundTransparency = 1 })
		pals[k] = {
			name = label(f, 60, 4, 160, 20, "", 16, INK, { TextXAlignment = LEFT }),
			text = label(f, 60, 23, 150, 32, B.text, 12, PLUM, { Font = BODY, TextWrapped = true, TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top }),
			feed = button(f, { Position = UDim2.fromOffset(214, 4), Size = UDim2.fromOffset(84, 48), Text = "", TextSize = 14 }, function()
				send("feed", k)
			end),
			pick = button(f, { Position = UDim2.fromOffset(307, 4), Size = UDim2.fromOffset(88, 48), Text = "", TextSize = 16 }, function()
				send("buddy", k)
			end),
		}
	end
	local function buddyReady(P)
		for k in Data.BUDDIES do
			local have, need = Progress.buddyNeed(P, k)
			if P.buddies[k] == 0 and have >= need then
				return true
			end
		end
		return false
	end
	local function showBuddies()
		local P = self.profile
		for k, q in pals do
			local lv = P.buddies[k]
			local have, need, words = Progress.buddyNeed(P, k)
			local open_ = lv > 0 or have >= need
			q.name.Text = lv > 0 and `{Data.BUDDIES[k].name} {lv}` or Data.BUDDIES[k].name
			q.text.Text = open_ and Data.BUDDIES[k].text or words
			q.feed.Visible, q.pick.Visible = lv > 0, open_
			local cost = lv > 0 and lv < Data.BUDDY_MAX and Progress.buddyCost(lv)
			q.feed.Text = cost and `Feed: {cost}` or "Full grown"
			q.feed.BackgroundColor3 = cost and P.coins >= cost and SUN or DULL
			q.pick.Text = lv == 0 and "Adopt" or P.buddy == k and "With you" or "Take"
			q.pick.BackgroundColor3 = P.buddy == k and Color3.fromHex("a8dc86") or SUN
		end
	end
	-- Hats: tap to wear, tap again to take it off
	local showHats
	do
		local hatTiles = {}
		local hatList = make("ScrollingFrame", { Size = UDim2.fromOffset(406, 296), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = PLUM, CanvasSize = UDim2.fromOffset(0, math.ceil(#Data.HATS / 4) * 104) }, subs.Hats)
		for i, T in Data.HATS do
			local f = make("TextButton", { Position = UDim2.fromOffset((i - 1) % 4 * 99, (i - 1) // 4 * 104), Size = UDim2.fromOffset(95, 99), BackgroundColor3 = SAND, BorderSizePixel = 0, Text = "", AutoButtonColor = true }, hatList)
			round(f, 12)
			f.Activated:Connect(function()
				send("hat", T.k)
			end)
			Hud.icon("hat" .. T.k, f, { Position = UDim2.fromOffset(24, 2), Size = UDim2.fromOffset(47, 47), BackgroundTransparency = 1, Active = false })
			label(f, 0, 50, 95, 16, T.name, 13)
			hatTiles[T.k] = { f = f, T = T, n = label(f, 2, 66, 91, 32, "", 11, PLUM, { Font = BODY, TextWrapped = true }) }
		end
		function showHats()
			local P = self.profile
			for k, q in hatTiles do
				local have, need, words = Progress.need(P, q.T.need)
				local mine = P.hats[k] or have >= need
				q.n.Text = P.hat == k and "Wearing it" or P.hats[k] and "Tap to wear" or mine and "Yours! Tap to wear" or words
				q.f.BackgroundColor3 = P.hat == k and Color3.fromHex("a8dc86") or mine and SUN or SAND
			end
		end
	end
	-- Album: everyone you have met. Tap a full one for its reward
	local albumReady, showAlbum
	do
		local album = {}
		local albumList = make("ScrollingFrame", { Size = UDim2.fromOffset(406, 296), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = PLUM, CanvasSize = UDim2.fromOffset(0, math.ceil(#Data.ALBUM / 5) * 104) }, subs.Album)
		for i, e in Data.ALBUM do
			local f = make("TextButton", { Position = UDim2.fromOffset((i - 1) % 5 * 79, (i - 1) // 5 * 104), Size = UDim2.fromOffset(74, 99), BackgroundColor3 = SAND, BorderSizePixel = 0, Text = "", AutoButtonColor = true }, albumList)
			round(f, 12)
			f.Activated:Connect(function()
				send("stamp", e[1])
			end)
			Hud.icon(e[1], f, { Position = UDim2.fromOffset(13, 2), Size = UDim2.fromOffset(47, 47), BackgroundTransparency = 1, Active = false })
			label(f, 0, 49, 74, 15, e[2], 12)
			local q = { f = f, n = label(f, 1, 64, 72, 22, "", 11, PLUM, { Font = BODY, TextWrapped = true }), dots = {} }
			for s = 1, 3 do
				q.dots[s] = box(f, { Position = UDim2.fromOffset(6 + (s - 1) * 21, 88), Size = UDim2.fromOffset(18, 7), BackgroundColor3 = DULL }, 4)
			end
			album[e[1]] = q
		end
		function albumReady(P)
			for _, e in Data.ALBUM do
				local n, need = Progress.stamp(P, e[1])
				if need and n >= need then
					return true
				end
			end
			return false
		end
		function showAlbum()
			local P = self.profile
			for k, q in album do
				local n, need, pay, have = Progress.stamp(P, k)
				local can = need and n >= need
				q.n.Text = can and `Take {pay[2]} {pay[1] == "gold" and "golden key" or pay[1]}` or need and `{n} of {need}` or `{n}, complete`
				q.f.BackgroundColor3 = can and SUN or SAND
				for s, d in q.dots do
					d.BackgroundColor3 = s <= have and GREEN or DULL
				end
			end
		end
	end

	-- Crates
	local cratePage, crates = pages.Crates, {}
	for i, which in { "wood", "gold" } do
		local C = Progress.CRATES[which]
		local f = box(cratePage, { Position = UDim2.fromOffset((i - 1) * 205, 0), Size = UDim2.fromOffset(197, 350), BackgroundColor3 = i == 1 and SAND or Color3.fromHex("ffe7a3") }, 16)
		label(f, 0, 10, 197, 26, C.name, 21)
		Hud.icon(i == 1 and "crate" or "toolbox", f, { Position = UDim2.fromOffset(44, 40), Size = UDim2.fromOffset(110, 100), BackgroundTransparency = 1 })
		local n = 0
		for q, o in C.odds do
			if o > 0 then
				label(f, 30, 144 + n * 19, 90, 18, Progress.QUALITY[q].name, 14, INK, { Font = BODY, TextXAlignment = LEFT })
				label(f, 108, 144 + n * 19, 60, 18, `{o}%`, 14, INK, { Font = BODY, TextXAlignment = Enum.TextXAlignment.Right })
				box(f, { Position = UDim2.fromOffset(16, 149 + n * 19), Size = UDim2.fromOffset(9, 9), BackgroundColor3 = hue(q) }, 5)
				n += 1
			end
		end
		local note = label(f, 12, 226, 173, 56, "", 13, PLUM, { Font = BODY, TextWrapped = true })
		crates[which] = { note = note, b = button(f, { Position = UDim2.fromOffset(14, 290), Size = UDim2.fromOffset(169, 48), Text = "", TextSize = 19 }, function()
			send("open", which)
		end) }
	end
	local function showCrates()
		local P = self.profile
		for k, c in crates do
			local n = P[Progress.CRATES[k].key]
			c.b.Text = n > 0 and `Open ({n} {n == 1 and "key" or "keys"})` or "No keys"
			c.b.BackgroundColor3 = n > 0 and SUN or DULL
		end
		crates.wood.note.Text = "Keys come from stars, ranks and daily jobs"
		crates.gold.note.Text = `Super or better within {10 - P.pity} {P.pity == 9 and "crate" or "crates"}. Keys come from bosses, full streets and daily jobs`
	end

	-- Daily: gift, jobs and the neighbourhood patrol
	local dailyPage = pages.Daily
	local function name(k, n)
		return `{n} {Progress.NAMES[k]}` .. ((k == "wood" or k == "gold" or k == "revives" or k == "event" or k == "look" or k == "hat") and n > 1 and "s" or "")
	end
	local lines = {}
	for i = 1, 6 do -- three rows, and the three jobs beside each other
		local job = i > 3
		local f = box(dailyPage, { Position = job and UDim2.fromOffset((i - 4) * 135, 181) or UDim2.fromOffset(0, (i - 1) * 55), Size = job and UDim2.fromOffset(132, 116) or UDim2.fromOffset(402, 50), BackgroundColor3 = SAND }, 12)
		local a = label(f, job and 4 or 12, job and 5 or 4, job and 124 or 270, job and 20 or 24, "", job and 15 or 18, INK, { TextXAlignment = not job and LEFT or nil })
		local b = label(f, job and 4 or 12, job and 25 or 27, job and 124 or 270, job and 34 or 18, "", job and 12 or 13, PLUM, { Font = BODY, TextWrapped = job, TextXAlignment = not job and LEFT or nil })
		local act = button(f, { Position = job and UDim2.fromOffset(12, 64) or UDim2.fromOffset(296, 1), Size = UDim2.fromOffset(job and 108 or 104, 48), Text = "Take", TextSize = 18 }, function()
			if i == 1 then
				open("Spin")
			elseif i == 2 then
				send("gift")
			elseif i == 3 then
				send("patrol")
			else
				send("quest", i - 3)
			end
		end)
		lines[i] = { a = a, b = b, act = act }
	end
	label(dailyPage, 0, 163, 402, 18, "Finish all three jobs for a golden key", 13, PLUM, { Font = BODY })
	local clockOff = 0 -- how far this device's clock is from the server's
	local function setLine(i, a, b, can, word)
		local l = lines[i]
		l.a.Text, l.b.Text, l.act.Text = a, b, word
		l.act.BackgroundColor3 = can and SUN or DULL
		return can
	end
	local function showDaily()
		local P, now = self.profile, os.time() + clockOff
		local day = math.floor(now / 86400)
		local open_ = P.giftDay < day
		local nextUp = open_ and (P.giftDay == day - 1 and P.streak % 7 + 1 or 1) or P.streak % 7 + 1
		local G = Progress.GIFTS[nextUp]
		local spins = Progress.spinsLeft(P)
		local any = setLine(1, "Daily spin", spins > 0 and `{spins} free {spins == 1 and "spin" or "spins"} left today` or "Come back tomorrow", spins > 0, spins > 0 and "Spin" or "Look")
		any = setLine(2, `Gift, day {nextUp} of 7`, (open_ and "" or "Tomorrow: ") .. name(G.k, Progress.giftSize(P, G)), open_, open_ and "Take" or "Taken") or any
		local c, b, h = Progress.patrol(P, now)
		any = setLine(3, "Neighbourhood patrol", `{c} coins, {b} bolts` .. (h >= 8 and " (full)" or `, {math.floor(h * 10) / 10} of 8 hours`), h >= 1 / 6, h >= 1 / 6 and "Take" or "Wait") and h >= 4 or any
		for i, Q in Progress.QUESTS do
			local ready = P.quests[i] >= Q.need and not P.claimed[i]
			any = setLine(i + 3, Q.text, `{P.quests[i]} of {Q.need}, gives {name(Q.k, Q.n)}`, ready, P.claimed[i] and "Taken" or ready and "Take" or "Not yet") or any
		end
		return any
	end

	-- Spin: a wheel of eight prizes. The server picks; the wheel only turns to where it says
	local showSpin, spinTo
	do
		pages.Spin = make("Frame", { Name = "Spin", Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(402, 350), BackgroundTransparency = 1, Visible = false }, panel)
		local wheel = edge(box(pages.Spin, { Position = UDim2.fromOffset(4, 20), Size = UDim2.fromOffset(240, 240), BackgroundColor3 = PLUM }, 120), 4)
		box(wheel, { Position = UDim2.fromOffset(92, 92), Size = UDim2.fromOffset(56, 56), BackgroundColor3 = SUN }, 28)
		box(pages.Spin, { Position = UDim2.fromOffset(117, 0), Size = UDim2.fromOffset(14, 34), BackgroundColor3 = RED, ZIndex = 8 }, 7)
		label(pages.Spin, 256, 6, 146, 24, "Chances", 19)
		local prizes, turn, spinning = {}, 0, false
		for i, e in Progress.SPIN do
			local what = e.gear and `{Progress.QUALITY[e.gear].name} gear` or name(e.k, e.n)
			local c = e.gear and hue(e.gear) or i % 2 == 0 and PAPER or SAND
			prizes[i] = tile(wheel, 0, 0, 56, e.gear and "toolbelt" or Progress.ICONS[e.k], c, e.n and e.n > 1 and tostring(e.n) or nil)
			label(pages.Spin, 256, 10 + i * 27, 104, 22, what, 14, INK, { Font = BODY, TextXAlignment = LEFT })
			label(pages.Spin, 356, 10 + i * 27, 44, 22, `{e.odds}%`, 14, INK, { Font = BODY, TextXAlignment = Enum.TextXAlignment.Right })
		end
		local function place() -- the first prize is under the pointer when turn is 0
			for i, t in prizes do
				local a = (i - 1) / #prizes * math.pi * 2 + turn
				t.Position = UDim2.fromOffset(92 + math.sin(a) * 84, 92 - math.cos(a) * 84)
			end
		end
		place()
		local spinBtn = button(pages.Spin, { Position = UDim2.fromOffset(110, 282), Size = UDim2.fromOffset(292, 58), Text = "", TextSize = 24 }, function()
			if not spinning and self.profile and Progress.spinsLeft(self.profile) > 0 then
				send("spin")
			else
				self.ui("bad")
			end
		end)
		button(pages.Spin, { Position = UDim2.fromOffset(0, 282), Size = UDim2.fromOffset(100, 58), Text = "Back", TextSize = 20, BackgroundColor3 = SAND }, function()
			open("Daily")
		end)
		function showSpin()
			local left = Progress.spinsLeft(self.profile)
			spinBtn.Text = spinning and "Good luck" or left > 0 and `Spin ({left} left)` or "Next spin tomorrow"
			spinBtn.BackgroundColor3 = left > 0 and not spinning and SUN or DULL
		end
		function spinTo(i, done)
			spinning = true
			showSpin()
			local from = turn % (math.pi * 2)
			local to = -(i - 1) / #prizes * math.pi * 2 + math.pi * 2 * 5
			local t0 = os.clock()
			task.spawn(function()
				while true do
					local u = math.clamp((os.clock() - t0) / 3.2, 0, 1)
					turn = from + (to - from) * (1 - (1 - u) ^ 3)
					place()
					if u >= 1 then
						break
					end
					task.wait()
				end
				task.wait(0.4)
				spinning = false
				showSpin()
				done()
			end)
		end
	end

	-- Shop: things for Robux
	local showShop
	do
		local shopPage, goods = pages.Shop, {}
		local shelf = make("ScrollingFrame", { Size = UDim2.fromOffset(402, 318), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = PLUM }, shopPage)
		label(shopPage, 0, 322, 402, 28, "You can finish every level without buying anything. The odds for spins and crates are on the Daily and Crates pages", 11, PLUM, { Font = BODY, TextWrapped = true })
		local spot = 0
		for _, key in Store.ORDER do
			local Q = Store.get(key)
			if Q.id ~= 0 or STUDIO then
				local f = box(shelf, { Position = UDim2.fromOffset(spot % 2 * 198, spot // 2 * 146), Size = UDim2.fromOffset(190, 138), BackgroundColor3 = Q.once and Color3.fromHex("ffe7a3") or SAND }, 12)
				Hud.icon(Q.icon, f, { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(46, 48), BackgroundTransparency = 1 })
				label(f, 56, 6, 130, 22, Q.name, 17, INK, { TextXAlignment = LEFT })
				label(f, 56, 28, 128, 54, Q.text, 12, PLUM, { Font = BODY, TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true })
				goods[key] = button(f, { Position = UDim2.fromOffset(10, 84), Size = UDim2.fromOffset(170, 48), Text = price(key), TextSize = 16 }, function()
					if Q.page then -- shows everything that is in it first
						open(Q.page)
						return
					end
					send("buy", key)
				end)
				spot += 1
			end
		end
		shelf.CanvasSize = UDim2.fromOffset(0, math.ceil(spot / 2) * 146)
		if spot == 0 then
			label(shopPage, 40, 130, 322, 50, "Nothing for sale yet", 20, PLUM)
		end
		function showShop()
			local P = self.profile
			for key, b in goods do
				local mine = P.passes[key] or Store.get(key).once and P.starter or Store.get(key).season and P.season.paid
				b.Text, b.BackgroundColor3 = mine and "Yours" or Store.get(key).page and "See what is inside" or price(key), mine and Color3.fromHex("a8dc86") or SUN
			end
		end
		for _, list in { Store.PRODUCTS, Store.PASSES } do
			for key, Q in list do
				if Q.id ~= 0 then
					task.spawn(function()
						for try = 1, 5 do
							local ok, info = pcall(function()
								return Market:GetProductInfoAsync(Q.id, list == Store.PASSES and Enum.InfoType.GamePass or Enum.InfoType.Product)
							end)
							if ok and info then
								prices[key] = info.IsForSale ~= false and info.PriceInRobux or false
								if self.profile then
									showShop()
								end
								return
							end
							task.wait(try * 4)
						end
					end)
				end
			end
		end
	end

	-- Results of a run, or what came out of a crate
	over = make("TextButton", { Name = "Result", Size = UDim2.fromScale(1, 1), BackgroundColor3 = PAPER, BorderSizePixel = 0, Text = "", AutoButtonColor = false, Visible = false, ZIndex = 20 }, stage)
	edge(round(over, 20), 4)
	local sheet = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(430, 374), BackgroundTransparency = 1 }, over)
	local oTitle = label(sheet, 0, 10, 430, 46, "", 42)
	local oText = label(sheet, 14, 56, 402, 60, "", 17, INK, { Font = BODY, TextWrapped = true })
	local oStars = make("Frame", { Position = UDim2.fromOffset(125, 118), Size = UDim2.fromOffset(180, 24), BackgroundTransparency = 1 }, sheet)
	local oGot = make("Frame", { Position = UDim2.fromOffset(24, 148), Size = UDim2.fromOffset(382, 76), BackgroundTransparency = 1 }, sheet)
	local oNames = label(sheet, 24, 226, 382, 44, "", 15, PLUM, { Font = BODY, TextWrapped = true })
	local again = button(sheet, { Position = UDim2.fromOffset(24, 300), Size = UDim2.fromOffset(382, 58), Text = "Continue", TextSize = 28 }, function()
		over.Visible = false
		self.ui("close")
	end)
	-- After a loss: once more from half way. And the silly award, or how full the never-give-up bar is
	local halfBtn = button(sheet, { Position = UDim2.fromOffset(24, 300), Size = UDim2.fromOffset(222, 58), Text = "From half way", TextSize = 24, Visible = false }, function()
		over.Visible = false
		send("again")
	end)
	local oFun = label(sheet, 24, 272, 382, 22, "", 15, BROWN, { TextTruncate = Enum.TextTruncate.AtEnd })
	local oBar = box(sheet, { Position = UDim2.fromOffset(65, 120), Size = UDim2.fromOffset(300, 22), BackgroundColor3 = DULL, Visible = false }, 8)
	local oFill = box(oBar, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = SUN }, 8)
	local oBarText = label(oBar, 0, 0, 300, 22, "", 13, INK, { ZIndex = 3 })
	self.parts = { top = top, hp = hpBar, streak = streak, left = left, over = over, text = oText, stars = oStars, got = oGot } -- what Feel.luau moves
	local function extras(r) -- r: what the server said about the run, or nil
		more.line(r, over)
		local A
		for _, q in r and r.award and Data.AWARDS or {} do
			A = q.k == r.award[1] and q or A
		end
		oFun.Text = A and `{A.name}: {r.award[2]} {A.text}` or ""
		oBar.Visible = r ~= nil and r.grit ~= nil
		oStars.Visible = not oBar.Visible
		if oBar.Visible then
			oFill.Size = UDim2.fromScale(math.clamp(r.grit / Progress.GRIT, 0.04, 1), 1)
			oBarText.Text = r.prize and "Bar full: a prize for not giving up!" or `Never-give-up prize: {r.grit} of {Progress.GRIT}`
		end
		local half = r ~= nil and r.half == true
		halfBtn.Visible = false
		again.Position, again.Size, again.TextSize = UDim2.fromOffset(half and 254 or 24, 300), UDim2.fromOffset(half and 152 or 382, 58), half and 20 or 28
		return half
	end
	local function result(title, color, s, got, stars)
		extras(nil)
		oTitle.Text, oTitle.TextColor3, oText.Text = title, color, s
		clear(oGot)
		clear(oStars)
		rewardRow(oGot, 0, got, 382, 72)
		for i = 1, stars and 3 or 0 do
			box(oStars, { Position = UDim2.fromOffset((i - 1) * 62, 4), Size = UDim2.fromOffset(56, 14), BackgroundColor3 = i <= stars and SUN or DULL }, 7)
		end
		local names = {}
		for _, e in got do
			table.insert(names, e.gear and `{Progress.QUALITY[e.q].name} {string.lower(Progress.GEAR[e.gear].name)}` or name(e.k, e.n))
		end
		oNames.Text = table.concat(names, ", ", 1, math.min(#names, 7)) .. (#names > 7 and " and more" or "")
		over.Visible = true
	end

	more = Pages.new(Together.take({
		make = make, round = round, box = box, button = button, label = label, icon = Hud.icon, send = send, open = open, panel = panel, pages = pages,
		INK = INK, PAPER = PAPER, SUN = SUN, GREEN = GREEN, SAND = SAND, PLUM = PLUM, BROWN = BROWN, DULL = DULL,
		dot = function(b)
			return edge(box(b, { Position = UDim2.new(1, -12, 0, -4), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = RED, Visible = false }, 7), 2)
		end,
		price = price, newLevel = function() -- another encore was picked
			self.level = more.top(self.profile)
			showLevel()
		end,
	}, self))
	local function layHome(P) -- only what you can use. Somebody who never played sees hardly more than Play
		newcomer = P.level == 1 and P.kills == 0
		purseBox.Visible, rail.Visible = not newcomer, not newcomer
		place()
		local open_ = {}
		for _, e in { { todayBtn, Data.DAILY_FROM }, { nightBtn, Data.NIGHT_FROM }, { cornerBtn, Corner.FROM } } do
			e[1].Visible = P.level >= e[2]
			if e[1].Visible then
				table.insert(open_, e[1])
			end
		end
		local w = math.min(197, (402 - (#open_ - 1) * 8) / math.max(#open_, 1)) -- never as wide as Play
		local from = (402 - #open_ * (w + 8) + 8) / 2
		for i, b in open_ do
			b.Position, b.Size = UDim2.fromOffset(from + (i - 1) * (w + 8), 326), UDim2.fromOffset(w, 48)
		end
		local few = #open_ == 0
		playBtn.Size, playBtn.TextSize = UDim2.fromOffset(few and 402 or 290, few and 84 or 58), few and 54 or 42
		teamBtn.Position, teamBtn.Size = UDim2.fromOffset(few and 196 or 298, few and 298 or 202), UDim2.fromOffset(few and 98 or 104, few and 48 or 58)
		setBtn.Position = UDim2.fromOffset(302, few and 298 or 270)
		nextBtn.Position, nextBtn.Size = UDim2.fromOffset(0, few and 298 or 270), UDim2.fromOffset(few and 188 or 294, 48)
		homeNote.Position, homeNote.Size = nextBtn.Position, nextBtn.Size
	end
	function show()
		local P = self.profile
		rankText.Text = `Rank {P.rank}`
		rankFill.Size = UDim2.fromScale(math.clamp(P.rxp / Progress.rankNeed(P.rank), 0, 1), 1)
		for k, t in purse do
			local v = P[k]
			t.Text = v >= 1e6 and `{math.floor(v / 1e5) / 10}m` or v >= 1e4 and `{math.floor(v / 100) / 10}k` or tostring(v)
		end
		homeNote.Text = P.saving and ((P.friends or 0) > 0 and `Friends here: {math.floor(Progress.friendBonus(P) * 100 - 99.5)}% more coins` or "Make a team for more coins") or "Progress is not being saved here"
		quiet.Text = P.mute and "Sound off" or "Sound on"
		layHome(P)
		cornerDot.Visible = Corner.todo(P, os.time() + clockOff) ~= nil
		if self.onSound then
			self.onSound(not P.mute)
		end
		-- a red dot where there is something to do
		local T = Progress.TALENTS[P.talents + 1]
		subDot.Talents.Visible = T ~= nil and P.rank >= T.rank and P.coins >= T.cost or Progress.talents.waiting(P) ~= nil
		subDot.Album.Visible = albumReady(P)
		tabs.Skills.dot.Visible = subDot.Talents.Visible or subDot.Album.Visible or buddyReady(P) or Progress.hatReady(P) ~= nil
		subDot.Hats.Visible = Progress.hatReady(P) ~= nil
		subDot.Buddies.Visible = buddyReady(P)
		tabs.Crates.dot.Visible = P.wood + P.gold > 0
		tabs.Daily.dot.Visible = showDaily()
		tabs.Daily.dot.Visible = more.ready(P) or tabs.Daily.dot.Visible
		local todo = false
		for _, g in P.gear do
			local c, b = Progress.upCost(g)
			todo = todo or isWorn(P, g) and g.l < Progress.cap(g.q) and P.coins >= c and P.bolts >= b or g.q < 5 and #Progress.mates(P, g) >= 2
		end
		tabs.Gear.dot.Visible = todo
		local words
		words, nextPage, nextSub = self.nextUp(P)
		nextBtn.Visible = words ~= nil and P.saving == true
		nextBtn.Text = words and `Next: {words}` or ""
		homeNote.Visible = not nextBtn.Visible
		if P.level == 1 and P.saving then
			homeNote.Text = "Welcome! Press Play to start"
		end
		if current == "Gear" then
			showGear()
		elseif current == "Skills" then
			showTalents()
			showWeapons()
			showMoves()
			showBuddies()
			showAlbum()
			showHats()
		elseif current == "Crates" then
			showCrates()
		elseif current == "Spin" then
			showSpin()
		elseif current == "Night" then
			showNight()
		elseif current == "Today" then
			showToday(math.floor((os.time() + clockOff) / 86400))
		elseif current == "Team" then
			showTeam()
		elseif current == "Shop" then
			showShop()
		else
			more.show(P, current, os.time() + clockOff)
			self.mates.show(P, current, os.time() + clockOff)
		end
	end
	task.spawn(function() -- the patrol keeps counting while the page is open
		while gui.Parent do
			task.wait(10)
			if self.profile and current == "Daily" and menu.Visible then
				showDaily()
			end
		end
	end)
	self.open = open
	open("Street")
	pcall(function() -- the notch may be known a moment later than the size
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	end)
	-- With a controller there is always one button picked, so the menus work without a mouse
	task.spawn(function()
		local mine = nil
		while gui.Parent do
			task.wait(0.25)
			local pad = Input:GetLastInputType().Name:sub(1, 7) == "Gamepad"
			local front = self.front()
			local want = pad and (front or upBox.Visible and upYes or menu.Visible and (over.Visible and (again.Visible and again or nil) or current == "Street" and playBtn or current == "Night" and nightPlay or current == "Today" and todayPlay or (current == "Team" and lookBtn or tabs[UNDER[current] or current].b))) or nil
			local now_ = GuiService.SelectedObject
			local area = front and front.Parent or upBox.Visible and upBox or menu.Visible and (over.Visible and over or stage) or nil
			if want and not (now_ and area and now_:IsDescendantOf(area)) then
				mine = want
				GuiService.SelectedObject = want
			elseif not want and now_ and (now_ == mine or now_:IsDescendantOf(gui)) then
				GuiService.SelectedObject = nil
			end
		end
	end)

	-- ---------- Updates ----------
	function self.fit(size)
		local k = math.clamp(math.min(size.X / 900, size.Y / 470), 0.45, 1.7)
		if size.X < size.Y then -- phone held upright
			k = math.clamp(size.X / 460, 0.6, 1.6)
		end
		scale.Scale, hud.Size, lastSize = k, UDim2.fromScale(1 / k, 1 / k), size
		place()
		local up = size.X < size.Y
		local bar = 0 -- Roblox's own buttons at the top: the health bar starts below them
		pcall(function()
			bar = GuiService:GetGuiInset().Y
		end)
		left.Position = UDim2.fromOffset(0, math.max(up and 26 or 0, (bar + 6) / k - 66))
		upright = up
		fav.Position, fav.Size = UDim2.new(0.5, up and 112 or 0, 0, up and 88 or 82), UDim2.fromOffset(up and 214 or 300, 34)
		favText.TextSize = up and 12 or 15
		topRow()
		banner.Position = UDim2.new(0.5, 0, 0, up and 280 or 144)
		banner.TextSize = up and 30 or 36
		-- upright there is no room beside the bag panel, so the kick button moves up
		kick.Position = size.X < size.Y and UDim2.new(1, -20, 1, -170) or UDim2.new(1, -28, 1, -36)
	end
	function self.setProfile(P, note)
		local first = self.profile == nil
		local grew = self.profile and P.level > self.profile.level
		self.profile = P
		if more.moved(P) then
			self.level = more.top(P)
		elseif first or grew then
			self.level, more.encore = P.level, 0
		end
		clockOff = P.now - os.time()
		showLevel()
		show()
		if note and note.did == "spin" and current == "Spin" and not self.inRun then
			spinTo(note.stop, function()
				if not self.inRun then
					result("You won", INK, "", note.got)
					self.ui("good") -- only now: the wheel has stopped
				end
			end)
		elseif note and #note.got > 0 and not self.inRun then
			self.ui("good")
			result(note.did == "open" and "You found" or note.did == "buy" and "Thank you" or (note.did == "merge" or note.did == "mergeall") and "Merged" or "Collected", INK, more.words(note), note.got)
		elseif note then
			self.ui(#note.got > 0 and "good" or "set")
		end
	end
	local shown = {}
	local inv = {} -- the weapons you carry
	function self.setMe(m)
		inv = m.inv
		local paired = {}
		for _, T in Data.teams(inv) do
			paired[T.a], paired[T.b] = true, true
		end
		local f = math.clamp(m.hp / m.max, 0, 1)
		hpFill.Size, hpFill.BackgroundColor3 = UDim2.fromScale(math.max(f, 0.02), 1), f > 0.35 and GREEN or RED
		if not m.down and upBox.Visible then
			upId += 1
			upBox.Visible = false
		end
		hpText.Text = m.down and (m.up > 0 and `Getting up {math.floor(m.up * 100)}%` or m.quit and "Waiting for friends" or "Down: a friend can help") or `{m.hp} / {m.max}`
		if os.clock() - sure >= 3 then
			leave.Text = m.quit and "To the menu" or "Give up"
		end
		coins.Text = `{m.coins} coins   {m.kills} cleared`
		goal.Text = m.goal
		if fav.Visible ~= (m.fav ~= nil) then
			fav.Visible = m.fav ~= nil
			topRow()
		end
		if m.fav then
			favText.Text, favSide.Text = m.fav.text, `{m.fav.n}  {m.fav.t}s`
			favFill.Size = UDim2.new(m.fav.done, -16 * m.fav.done, 0, 5)
		end
		goalFill.Size = UDim2.fromScale(m.done, 1)
		goalFill.BackgroundColor3 = m.boss and RED or SUN
		runner.Position = UDim2.fromScale(m.thanks, 0.5)
		next_.Text = m.thanks >= 1 and "Pick a bag" or "Next groceries"
		streak.Text = m.streak >= 20 and `{m.streak} in a row` or ""
		kick.Text = m.kick > 0 and tostring(math.ceil(m.kick)) or Data.MOVES[m.move or "kick"].short
		kick.BackgroundColor3 = m.kick > 0 and Color3.fromHex("c9a68a") or SUN
		local at = { 0, Data.SLOTS }
		for row, have in { m.inv, m.items } do
			local names = {}
			for k in have do
				table.insert(names, k)
			end
			table.sort(names)
			for _, k in names do
				at[row] += 1
				local g = gear[at[row]]
				if g then
					if shown[g] ~= k then
						shown[g] = k
						Hud.fill(g.v, k)
					end
					g.v.BackgroundTransparency = 0.05
					g.n.Text = m.evo[k] and "Max" or tostring(have[k])
					g.v.BackgroundColor3 = row == 2 and Color3.fromHex("cfe3da") or paired[k] and SUN or Color3.fromHex("f3dfc4") -- gold: teamed up
				end
			end
		end
	end
	function self.reset()
		for g in shown do
			g.v:ClearAllChildren()
			round(g.v, 8)
			g.v.BackgroundTransparency = 0.7
			g.n.Text = ""
		end
		shown, inv = {}, {}
		upId += 1
		upBox.Visible = false
		self.setOffer(nil)
	end
	local bannerId, bannerOn = 0, false
	function self.under(h) -- how low something this high must stay so it does not cover the message
		return bannerOn and (banner.Position.Y.Offset + 50) * scale.Scale + h or 0
	end
	-- Big messages wait for each other. rank 0: nice to know, dropped when it is busy; 1: normal; 2: a warning, shown at once
	local queue, since = {}, -9
	local showBanner
	function self.banner(s, rank)
		rank = rank or 1
		if bannerOn and os.clock() - since < 1.1 and rank < 2 then
			if rank == 0 then
				return
			end
			if #queue >= 2 then
				table.remove(queue, 1)
			end
			table.insert(queue, s)
			if #queue == 1 then
				task.delay(1.15 - (os.clock() - since), function()
					local q = table.remove(queue, 1)
					if q and self.inRun then
						bannerOn = false
						local rest = queue
						queue = {}
						showBanner(q)
						if rest[1] then
							self.banner(rest[1])
						end
					end
				end)
			end
			return
		end
		showBanner(s, rank == 0)
	end
	function showBanner(s, small)
		since = os.clock()
		banner.TextSize = small and 22 or upright and 30 or 36
		bannerId += 1
		local id = bannerId
		bannerOn = true
		banner.Text, banner.TextTransparency, banner.TextStrokeTransparency = s, 0, 0
		task.delay(2, function()
			if id == bannerId then
				bannerOn = false
				TweenService:Create(banner, TweenInfo.new(0.3), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			end
		end)
	end
	local tips, tipId, tipEnd = {}, 0, -9
	function self.tip(key, s)
		if tips[key] or tip.Visible or offer.Visible or key ~= s and os.clock() - tipEnd < 6 then -- a card is open, or there was one just now: try again later
			return
		end
		tips[key] = true
		tipId += 1
		local id = tipId
		tip.Text, tip.Visible = s, true
		task.delay(5, function()
			if id == tipId then
				tip.Visible = false
				tipEnd = os.clock()
			end
		end)
	end
	function self.quiet() -- nothing is being said right now
		return not tip.Visible and not offer.Visible
	end
	function self.note(s) -- a tip that may come more than once
		tips[s] = nil
		tip.Visible = false
		self.tip(s, s)
	end
	local offered
	function self.setOffer(items) -- what is in the bag you are nearest to
		if items == offered then
			return
		end
		offered = items
		offer.Visible = items ~= nil
		for _, c in offer:GetChildren() do
			if c:IsA("Frame") then
				c:Destroy()
			end
		end
		tip.Visible = tip.Visible and items == nil
		for i, o in items or {} do
			local name, what, tag = Data.describe(o)
			local hint, sure = Data.teamHint(inv, o)
			local r = make("Frame", { Size = UDim2.new(1, 0, 0, hint and 55 or 40), BackgroundTransparency = 1, LayoutOrder = i }, offer)
			Hud.icon(o.icon or o.k, r, { Size = UDim2.fromOffset(38, 38) })
			text(r, { Position = UDim2.fromOffset(46, 0), Size = UDim2.new(1, -46, 0, 18), Text = tag ~= "" and `{name} ({tag})` or name, TextColor3 = INK, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left })
			text(r, { Position = UDim2.fromOffset(46, 18), Size = UDim2.new(1, -46, 0, 22), Text = what, TextColor3 = INK, Font = BODY, TextSize = 12, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
			if hint then
				text(r, { Position = UDim2.fromOffset(46, sure and 38 or 40), Size = UDim2.new(1, -46, 0, 15), Text = hint, TextColor3 = sure and Color3.fromHex("c9372c") or Color3.fromHex("2f7f8f"), TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
			end
		end
	end
	function self.hurt()
		flash.BackgroundTransparency = 0.88 -- faint: the shapes on the ground are red too. Feel.luau colours the edges
		TweenService:Create(flash, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
	end
	function self.setRun(on)
		self.inRun = on
		hud.Visible, menu.Visible, news.Visible = on, not on and not self.away, not on
		if on then
			self.reset()
		end
	end
	function self.setAway(away) -- in a corner: no menu, and messages stand a little lower
		self.away = away
		menu.Visible = not self.inRun and not self.away
		toast.Position, askBox.Position = UDim2.new(0.5, 0, 0, away and 76 or newsY), UDim2.new(0.5, 0, 0, away and 76 or newsY)
	end
	function self.nextUp(P) -- the most useful thing to do now: words, page, part of the page
		if P.level == 1 then
			return nil
		elseif P.giftDay < math.floor((os.time() + clockOff) / 86400) then
			return "Take today's gift", "Daily"
		elseif P.wood + P.gold > 0 then
			return P.wood + P.gold > 1 and `Open your {P.wood + P.gold} crates` or "Open your crate", "Crates"
		end
		for _, k in Data.BUDDY_ORDER do
			local have, need = Progress.buddyNeed(P, k)
			if P.buddies[k] == 0 and have >= need then
				return `Adopt: {Data.BUDDIES[k].name}`, "Skills", "Buddies"
			end
		end
		local hat = Progress.hatReady(P)
		if hat then
			return `New hat: {hat.name}`, "Skills", "Hats"
		elseif P.level >= Data.DAILY_FROM and P.dailyDay < math.floor((os.time() + clockOff) / 86400) then
			return "Today's challenge", "Today"
		elseif self.mates.next(P, os.time() + clockOff) then
			return self.mates.next(P, os.time() + clockOff), "Giant"
		end
		local extra, where = more.next(P)
		if extra then
			return extra, where
		end
		local home_ = Corner.todo(P, os.time() + clockOff)
		if home_ then
			return home_, "Corner"
		elseif tabs.Gear.dot.Visible then
			return "Make your gear better", "Gear"
		elseif subDot.Talents.Visible then
			return Progress.talents.waiting(P) and "Choose your talents" or "Learn a new talent", "Skills", "Talents"
		elseif subDot.Album.Visible then
			return "Take an album reward", "Skills", "Album"
		elseif tabs.Daily.dot.Visible then
			return "Something daily is ready", "Daily"
		elseif P.level >= Data.NIGHT_FROM and P.night == 0 then
			return "Try All night", "Night"
		end
		return nil
	end
	local function newMove(lv) -- did this level open a weapon, a special move or a buddy?
		for _, W in Data.WEAPONS do
			if W.at == lv then
				return ` New weapon: {W.name}. Look for it in the bags.`
			end
		end
		for _, B in Data.BUDDIES do
			if B.need[1] == "level" and B.need[2] == lv then
				return ` {B.name} wants to join you. Look under Skills, Buddies.`
			end
		end
		for _, M in Data.MOVES do
			if M.at == lv then
				return ` New special move: {M.name}, under Skills.`
			end
		end
		return ""
	end
	function self.setOver(r)
		self.setRun(false)
		open(r.level == 0 and "Night" or r.level == -1 and "Today" or "Street")
		if r.level == -1 then
			result(r.won and "Challenge won" or "Overrun", r.won and Color3.fromHex("2f8f4a") or Color3.fromHex("d9372c"), `You cleared {r.kills} zombies.` .. (r.first and " That was your first win today!" or r.won and "" or " You can try again as often as you like."), r.got)
		elseif r.level == 0 then
			result(r.record and "New record" or "Morning came early", r.record and Color3.fromHex("2f8f4a") or PLUM, `You held out for {Data.clock(r.secs)} and cleared {r.kills} zombies.` .. (r.record and "" or ` Your best is {Data.clock(self.profile and self.profile.night or r.secs)}.`), r.got)
		else
		result(r.won and `Level {r.level} clear` or "Overrun", r.won and Color3.fromHex("2f8f4a") or Color3.fromHex("d9372c"), `You cleared {r.kills} zombies.` .. (r.opened and ` Level {r.level + 1} is open.` or "") .. (r.ups > 0 and ` You are now rank {r.rank}.` or "") .. (r.opened and newMove(r.level + 1) or "") .. (r.guest and ` You helped on level {r.level}: that is above your own level, so it does not count for you yet.` or "") .. (r.team and " First win of the day as a team!" or "") .. (r.won and "" or " Better gear and talents make the next try easier."), r.got, r.stars)
		if not r.won and (r.done or 0) >= 0.2 then
			oTitle.Text = r.done >= 0.8 and "So close!" or "Overrun"
			oText.Text = `You got {math.floor(r.done * 100)}% of the way! ` .. oText.Text
		end
		end
		local title, words = more.over(r, self.profile)
		if title then
			oTitle.Text, oText.Text = title, words
		end
		oTitle.Text, oText.Text = self.mates.over(r, oTitle.Text, oText.Text)
		local half = extras(r)
		again.Visible = false
		task.delay(1.2, function()
			again.Visible = true
			halfBtn.Visible = half
		end)
	end
	function self.lobby() -- the results sheet stays until you close it
		if self.inRun then
			self.setRun(false)
			open("Street")
		end
	end
	return self
end

return Hud
