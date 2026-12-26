-- Everything flat on the screen: buttons, bars, the map menu, upgrades and results.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Data = require(Shared.Data)
local Models = require(Shared.Models)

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
function Hud.fill(v, name)
	v:ClearAllChildren()
	round(v, 8)
	local m = Models.build(name, 1, v)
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

function Hud.new(send)
	local gui = make("ScreenGui", { Name = "HordeStreet", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 5 }, Players.LocalPlayer:WaitForChild("PlayerGui"))
	local self = { gui = gui, profile = nil, level = 1, inRun = false }
	-- Sizes are for a 900 x 500 phone; everything grows on bigger screens
	local scale = make("UIScale", { Scale = 1 }, nil)

	self.labels = make("Frame", { Name = "Labels", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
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
	local hpFill = box(hpBar, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = GREEN }, 12)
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

	-- Banner, tip, and what is in the nearest bag
	local banner = text(hud, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 112), Size = UDim2.new(1, -40, 0, 44), TextSize = 36, TextStrokeTransparency = 0, TextStrokeColor3 = INK, Text = "", TextTransparency = 1 })
	local tip = edge(round(text(hud, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -120), Size = UDim2.fromOffset(320, 54), BackgroundTransparency = 0, BackgroundColor3 = PAPER, TextColor3 = INK, Font = BODY, TextSize = 16, TextWrapped = true, Visible = false })), 3)
	local offer = edge(box(hud, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(330, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = PAPER, Visible = false }), 3)
	make("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, offer)
	make("UIPadding", { PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, offer)

	-- The kick
	local kick = button(hud, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -28, 1, -36), Size = UDim2.fromOffset(92, 92), Text = "Kick", TextSize = 26 }, function()
		send("kick")
	end)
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
	local flash = make("Frame", { Name = "Hurt", Size = UDim2.fromScale(1, 1), BackgroundColor3 = RED, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 0 }, gui)

	-- ---------- Menus ----------
	local menu = make("Frame", { Name = "Menu", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
	local mscale = make("UIScale", { Scale = 1 }, menu)
	local function sheet(h)
		local f = edge(box(menu, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 14), Size = UDim2.fromOffset(430, h), BackgroundColor3 = PAPER, Visible = false }, 20), 4)
		return f
	end

	local home = sheet(392)
	text(home, { Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 52), Text = "HORDE STREET", TextSize = 46, TextColor3 = Color3.fromHex("e8432f") })
	local wallet = text(home, { Position = UDim2.fromOffset(0, 62), Size = UDim2.new(1, 0, 0, 22), TextColor3 = Color3.fromHex("8a5a1c"), TextSize = 19, Text = "Loading" })
	local card = box(home, { Position = UDim2.fromOffset(20, 94), Size = UDim2.new(1, -40, 0, 132), BackgroundColor3 = Color3.fromHex("f3dfc4") }, 16)
	local lvName = text(card, { Position = UDim2.fromOffset(60, 10), Size = UDim2.new(1, -120, 0, 40), TextColor3 = INK, TextSize = 34 })
	local lvStreet = text(card, { Position = UDim2.fromOffset(60, 50), Size = UDim2.new(1, -120, 0, 22), TextColor3 = Color3.fromHex("7a5a86"), Font = BODY, TextSize = 16 })
	local lvGoal = text(card, { Position = UDim2.fromOffset(60, 76), Size = UDim2.new(1, -120, 0, 44), TextColor3 = INK, Font = BODY, TextSize = 17, TextWrapped = true })
	local prev, nxt
	local function showLevel()
		local P = self.profile
		if not P then
			return
		end
		self.level = math.clamp(self.level, 1, P.level)
		local lv = self.level
		lvName.Text, lvStreet.Text, lvGoal.Text = `Level {lv}`, Data.look(lv).name, Data.goalText(lv)
		prev.Visible, nxt.Visible = lv > 1, lv < P.level
		if self.onLevel then
			self.onLevel(lv)
		end
	end
	prev = button(card, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(44, 60), Text = "<", TextSize = 30 }, function()
		self.level -= 1
		showLevel()
	end)
	nxt = button(card, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(44, 60), Text = ">", TextSize = 30 }, function()
		self.level += 1
		showLevel()
	end)
	button(home, { Position = UDim2.fromOffset(20, 240), Size = UDim2.new(1, -40, 0, 64), Text = "Play", TextSize = 36 }, function()
		send("play", self.level)
	end)
	text(home, { Position = UDim2.fromOffset(20, 366), Size = UDim2.new(1, -40, 0, 18), Text = "Everyone on this server plays together", TextSize = 13, Font = BODY, TextColor3 = Color3.fromHex("7a5a86") })

	local shop = sheet(430)
	text(shop, { Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 36), Text = "Upgrades", TextSize = 32, TextColor3 = INK })
	local purse = text(shop, { Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 0, 20), TextSize = 18, TextColor3 = Color3.fromHex("8a5a1c") })
	local rows = {}
	for i, k in Data.SHOP_ORDER do
		local r = box(shop, { Position = UDim2.fromOffset(16, 70 + (i - 1) * 49), Size = UDim2.new(1, -32, 0, 45), BackgroundColor3 = Color3.fromHex("f3dfc4") }, 10)
		local a = text(r, { Position = UDim2.fromOffset(12, 3), Size = UDim2.new(1, -130, 0, 22), TextColor3 = INK, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left })
		text(r, { Position = UDim2.fromOffset(12, 23), Size = UDim2.new(1, -130, 0, 18), TextColor3 = Color3.fromHex("5a4366"), TextSize = 13, Font = BODY, TextXAlignment = Enum.TextXAlignment.Left, Text = Data.SHOP[k].text })
		local b = button(r, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(100, 34), TextSize = 17, Text = "" }, function()
			send("buy", k)
		end)
		rows[k] = { a = a, b = b }
	end

	local over = sheet(300)
	local oTitle = text(over, { Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 48), TextSize = 40, TextColor3 = INK })
	local oText = text(over, { Position = UDim2.fromOffset(24, 76), Size = UDim2.new(1, -48, 0, 110), TextSize = 20, Font = BODY, TextColor3 = INK, TextWrapped = true })

	local function open(which)
		home.Visible, shop.Visible, over.Visible = which == home, which == shop, which == over
	end
	button(home, { Position = UDim2.fromOffset(20, 316), Size = UDim2.new(1, -40, 0, 44), Text = "Upgrades", BackgroundColor3 = Color3.fromHex("bfe3f0") }, function()
		open(shop)
	end)
	button(shop, { Position = UDim2.fromOffset(16, 372), Size = UDim2.new(1, -32, 0, 44), Text = "Back" }, function()
		open(home)
	end)
	local again = button(over, { Position = UDim2.fromOffset(24, 224), Size = UDim2.new(1, -48, 0, 56), Text = "Continue", TextSize = 28 }, function()
		open(home)
	end)
	open(home)

	-- ---------- Updates ----------
	function self.fit(size)
		local k = math.clamp(math.min(size.X / 900, size.Y / 470), 0.45, 1.7)
		if size.X < size.Y then -- phone held upright
			k = math.clamp(size.X / 460, 0.6, 1.6)
		end
		scale.Scale, mscale.Scale = k, math.min(k, size.X / 450, size.Y / 480)
		hud.Size, menu.Size = UDim2.fromScale(1 / k, 1 / k), UDim2.fromScale(1 / mscale.Scale, 1 / mscale.Scale)
		local up = size.X < size.Y
		left.Position = UDim2.fromOffset(0, up and 26 or 0)
		streak.Position, banner.Position = UDim2.new(0.5, up and 100 or 0, 0, up and 90 or 82), UDim2.new(0.5, 0, 0, up and 280 or 112)
		banner.TextSize = up and 30 or 36
		-- upright there is no room beside the bag panel, so the kick button moves up
		kick.Position = size.X < size.Y and UDim2.new(1, -20, 1, -170) or UDim2.new(1, -28, 1, -36)
	end
	function self.setProfile(P)
		local first = self.profile == nil
		local grew = self.profile and P.level > self.profile.level
		self.profile = P
		if first or grew then
			self.level = P.level
		end
		wallet.Text = `{P.coins} coins   {P.kills} zombies cleared`
		purse.Text = `{P.coins} coins`
		for k, r in rows do
			local S, own = Data.SHOP[k], P.shop[k]
			local cost, full = Data.price(k, own), own >= S.max
			r.a.Text = `{S.name}  {own}/{S.max}`
			r.b.Text = full and "Full" or `{cost} coins`
			r.b.BackgroundColor3 = (not full and P.coins >= cost) and SUN or Color3.fromHex("d8c7b0")
		end
		showLevel()
	end
	local shown = {}
	function self.setMe(m)
		local f = math.clamp(m.hp / m.max, 0, 1)
		hpFill.Size, hpFill.BackgroundColor3 = UDim2.fromScale(math.max(f, 0.02), 1), f > 0.35 and GREEN or RED
		hpText.Text = m.down and (m.up > 0 and `Getting up {math.floor(m.up * 100)}%` or "Down: a friend can help") or `{m.hp} / {m.max}`
		coins.Text = `{m.coins} coins   {m.kills} cleared`
		goal.Text = m.goal
		goalFill.Size = UDim2.fromScale(m.done, 1)
		goalFill.BackgroundColor3 = m.boss and RED or SUN
		runner.Position = UDim2.fromScale(m.thanks, 0.5)
		next_.Text = m.thanks >= 1 and "Pick a bag" or "Next groceries"
		streak.Text = m.streak >= 20 and `{m.streak} in a row` or ""
		kick.Text = m.kick > 0 and tostring(math.ceil(m.kick)) or "Kick"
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
		shown = {}
		self.setOffer(nil)
	end
	local bannerId = 0
	function self.banner(s)
		bannerId += 1
		local id = bannerId
		banner.Text, banner.TextTransparency, banner.TextStrokeTransparency = s, 0, 0
		task.delay(2, function()
			if id == bannerId then
				TweenService:Create(banner, TweenInfo.new(0.3), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			end
		end)
	end
	local tips, tipId = {}, 0
	function self.tip(key, s)
		if tips[key] or tip.Visible then
			return
		end
		tips[key] = true
		tipId += 1
		local id = tipId
		tip.Text, tip.Visible = s, not offer.Visible
		task.delay(5, function()
			if id == tipId then
				tip.Visible = false
			end
		end)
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
			local r = make("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, LayoutOrder = i }, offer)
			Hud.icon(o.k, r, { Size = UDim2.fromOffset(38, 38) })
			text(r, { Position = UDim2.fromOffset(46, 0), Size = UDim2.new(1, -46, 0, 18), Text = tag ~= "" and `{name} ({tag})` or name, TextColor3 = INK, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left })
			text(r, { Position = UDim2.fromOffset(46, 18), Size = UDim2.new(1, -46, 0, 22), Text = what, TextColor3 = INK, Font = BODY, TextSize = 12, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
		end
	end
	function self.hurt()
		flash.BackgroundTransparency = 0.72
		TweenService:Create(flash, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
	end
	function self.setRun(on)
		self.inRun = on
		hud.Visible, menu.Visible = on, not on
		if on then
			self.reset()
		end
	end
	function self.setOver(r)
		self.setRun(false)
		oTitle.Text = r.won and `Level {r.level} clear` or "Overrun"
		oTitle.TextColor3 = r.won and Color3.fromHex("2f8f4a") or Color3.fromHex("d9372c")
		oText.Text = `You cleared {r.kills} zombies and earned {r.coins} coins.` .. (r.opened and `\nLevel {r.level + 1} is open.` or r.won and "" or "\nUpgrades make the next try easier.")
		again.Visible = false
		open(over)
		task.delay(1.2, function()
			again.Visible = true
		end)
	end
	function self.lobby() -- the results sheet stays until you close it
		if self.inRun then
			self.setRun(false)
			open(home)
		end
	end
	return self
end

return Hud
