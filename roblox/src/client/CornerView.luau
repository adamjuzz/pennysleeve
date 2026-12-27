-- "Your corner", drawn on this device and only while you are in one: the island, the things, the buddies, the buttons.
-- The server (src/server/Corners.luau) says whose corner it is and what stands there. The list of things is src/shared/Corner.luau.
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Actions = game:GetService("ContextActionService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Data = require(Shared.Data)
local Corner = require(Shared.Corner)
local Models = require(Shared.Models)
local Meshes = require(Shared.Meshes)
local Words = require(Shared.Words)
local Animate = require(script.Parent:WaitForChild("Animate"))
local View = {}
for _, k in { "{1} went home", "{1} says your corner is nice! +{2} coins" } do -- texts with a player's name in them
	Words.PEOPLE[k] = true
end

local INK, PAPER, SUN, RED, GREEN, SAND = Color3.fromHex("2c1a33"), Color3.fromHex("fff8ec"), Color3.fromHex("ffc62e"), Color3.fromHex("ff5a4a"), Color3.fromHex("6fd44a"), Color3.fromHex("f3dfc4")
local PLUM, SKY, PINK, WHITE = Color3.fromHex("5a4366"), Color3.fromHex("bfe3f0"), Color3.fromHex("ff8fc0"), Color3.new(1, 1, 1)
local PARTY = { SUN, RED, GREEN, PINK, Color3.fromHex("4bd5f0") }
local HEAD, BODY = Enum.Font.FredokaOne, Enum.Font.GothamBold
local A, V = CFrame.Angles, CFrame.new
local sin, cos, abs, max, min, exp = math.sin, math.cos, math.abs, math.max, math.min, math.exp
local TAU = math.pi * 2
local AT = Corner.AT
local NIGHT = { clock = 21.2, bright = 1.1, ambient = "5a5f96", outdoor = "6a72ac", haze = "3a4a86", tint = "dfe4ff" } -- while you look through the telescope

-- c: hud, make, button, fill, send, play, burst, ring, pose, poseRig, J, rootOf, look(L or nil), street() -> models the street needs
function View.new(c)
	local self = { id = nil } -- id: whose corner we are in
	local hud, make, button, send, play, J = c.hud, c.make, c.button, c.send, c.play, c.J
	local me = Players.LocalPlayer

	-- ---------- Buttons and lists ----------
	local gui = make("ScreenGui", { Name = "HordeStreetCorner", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 4 }, hud.gui.Parent)
	hud.watch(gui)
	local page = make("Frame", { Name = "Corner", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, gui)
	local scale = make("UIScale", { Scale = 1 }, page)
	local shade = make("ScreenGui", { Name = "HordeStreetCurtain", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.None, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 7 }, hud.gui.Parent)
	local curtain = make("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK, TextColor3 = SUN, Font = HEAD, TextSize = 28, Text = "", BorderSizePixel = 0, Visible = false }, shade)
	Words.watch(gui)
	Words.watch(shade)
	local function box(parent, x, y, w, h, color, r, props)
		local f = make("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = color, BorderSizePixel = 0 }, parent)
		for k, v in props or {} do
			f[k] = v
		end
		make("UICorner", { CornerRadius = UDim.new(0, r or 12) }, f)
		return f
	end
	local function edge(o, t)
		make("UIStroke", { Thickness = t or 3, Color = INK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
		return o
	end
	local function label(parent, x, y, w, h, s, size, color, props)
		local t = make("TextLabel", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, Font = HEAD, TextSize = size, TextColor3 = color or INK }, parent)
		for k, v in props or {} do
			t[k] = v
		end
		t.Text = s
		return t
	end
	local LEFT = Enum.TextXAlignment.Left

	local plate = edge(box(page, 0, 0, 240, 50, INK, 14, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12) }), 3)
	local plateTop = label(plate, 6, 4, 228, 24, "", 20, SUN, { TextTruncate = Enum.TextTruncate.AtEnd })
	local plateSub = label(plate, 6, 27, 228, 18, "", 13, PAPER, { Font = BODY })
	local side = make("Frame", { Size = UDim2.fromOffset(180, 100), BackgroundTransparency = 1 }, page)
	button(side, { Position = UDim2.fromOffset(14, 0), Size = UDim2.fromOffset(164, 40), Text = "Back to the street", TextSize = 16 }, function()
		send("cornerleave")
	end)
	local openVisits, openPicker
	button(side, { Position = UDim2.fromOffset(14, 48), Size = UDim2.fromOffset(164, 36), Text = "Visit others", TextSize = 16, BackgroundColor3 = SKY }, function()
		openVisits()
	end)
	local nice = button(page, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -120), Size = UDim2.fromOffset(92, 92), Text = "Nice!", TextSize = 24, BackgroundColor3 = PINK, Visible = false }, function()
		send("cornernice")
	end)
	nice:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
	-- What you stand in front of
	local bar = edge(box(page, 0, 0, 330, 86, PAPER, 16, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Visible = false }), 3)
	local barText = label(bar, 10, 5, 310, 26, "", 18, INK)
	local use = button(bar, { Position = UDim2.fromOffset(12, 36), Size = UDim2.fromOffset(150, 40), Text = "", TextSize = 18, BackgroundColor3 = GREEN }, function()
		self.use()
	end)
	use:SetAttribute("Quiet", true) -- the thing you play with has its own sound
	local change = button(bar, { Position = UDim2.fromOffset(168, 36), Size = UDim2.fromOffset(150, 40), Text = "", TextSize = 18, BackgroundColor3 = SAND }, function()
		self.change()
	end)
	-- A list over everything: things to put down, or people to visit
	local panel = edge(box(page, 0, 0, 424, 420, PAPER, 18, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Visible = false, ZIndex = 20, Active = true }), 4)
	local head = label(panel, 16, 10, 300, 28, "", 22, INK, { TextXAlignment = LEFT })
	local sub = label(panel, 16, 38, 300, 20, "", 14, PLUM, { Font = BODY, TextXAlignment = LEFT })
	local close = button(panel, { Position = UDim2.fromOffset(326, 12), Size = UDim2.fromOffset(84, 40), Text = "Close", TextSize = 17, BackgroundColor3 = SAND }, function()
		self.close()
	end)
	local list = make("ScrollingFrame", { Position = UDim2.fromOffset(10, 66), Size = UDim2.fromOffset(404, 344), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = PLUM, CanvasSize = UDim2.fromOffset(0, 0), ScrollingDirection = Enum.ScrollingDirection.Y }, panel)

	-- ---------- The place ----------
	local place -- { folder, floor, spots = { [i] = thing }, pals, plant, clouds, bits }
	local seen -- the last message about this corner
	local build = 0 -- goes up when what we were building is not wanted any more
	local base = {} -- [model] = true: was there before, so it is not ours to throw away
	for _, T in Corner.THINGS do
		for _, name in Corner.models(T) do
			base[name] = Meshes.has(name)
		end
	end
	for k in Data.BUDDIES do
		base[k] = Meshes.has(k)
	end
	local function fetch(names) -- smooth models, a few each frame. Without them the simple ones are used
		for _, name in names do
			Meshes.hold[name] = true
		end
		if Meshes.on then
			Meshes.load(names)
		end
	end
	local function letGo()
		local mine = {}
		for name in Meshes.hold do
			if not base[name] then
				table.insert(mine, name)
			end
		end
		table.clear(Meshes.hold)
		Meshes.free(mine, c.street())
	end
	local function draw(m, at)
		if m.rig then
			c.poseRig(m, at)
		else
			c.pose(m, at)
		end
	end
	local function set(name, size, at, tint)
		local m = Models.build(name, size, place.folder, tint)
		if tint and not m.smooth then
			for _, p in m.parts do
				p.Color = Color3.fromHex(tint):Lerp(p.Color, 0.25)
			end
		end
		table.clear(J)
		draw(m, at)
		return m
	end
	local function drop(m)
		if m then
			for _, p in m.parts do
				p:Destroy()
			end
		end
	end
	local function glow(o, color, range) -- a warm light on a thing
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = color, range, 1.4, false
		l.Parent = o.m.parts[#o.m.parts]
		return l
	end
	local function float(x, y, z, color, size, up, life) -- bubbles, hearts and stars on their way up
		if #place.bits < 40 then
			local p = Models.part({ "ball", "ffffff", 0, 0, 0, 1, 1, 1 }, 1)
			p.Color, p.Size, p.CastShadow, p.Transparency = color, Vector3.one * size, false, 0.15
			p.Parent = place.folder
			table.insert(place.bits, { p = p, x = x, y = y, z = z, up = up, t = 0, life = life, s = math.random() * TAU })
		end
	end
	local function party(o, n)
		for _, color in PARTY do
			c.burst(o.x, o.y + 3, o.z, color, n or 4, 20, 0.7)
		end
	end

	-- What a thing does. o: x, y, z, m, act, tapped. t: seconds since somebody touched it. Fills J and may return a movement.
	-- ACT.x = { how long, every frame, when touched, always = it also moves by itself }
	local ACT = {}
	local function wobble(t)
		return A(0, 0, sin(t * 19) * 0.13 * exp(-3 * t)) * A(sin(t * 15) * 0.05 * exp(-3 * t), 0, 0)
	end
	ACT.wobble = { 1.4, function(_, t)
		return wobble(t)
	end, function()
		play("boing")
	end }
	ACT.petals = { 1.4, ACT.wobble[2], function(o)
		c.burst(o.x, 4, o.z, PINK, 8, 12, 0.6)
		c.burst(o.x, 4, o.z, SUN, 4, 12, 0.5)
		play("slip")
	end }
	ACT.light = { 0.8, ACT.wobble[2], function(o)
		o.dark = not o.dark
		o.light.Enabled = not o.dark
		play("coin")
	end, new = function(o)
		o.light = glow(o, Color3.fromHex("ffdf9a"), 26)
	end }
	ACT.nap = { 1, function(_, t)
		return wobble(t * 1.4)
	end, function(o)
		play("slip")
		local q = place.pals[1]
		if q then -- somebody goes to bed
			q.path, q.wait, q.nap = { { o.x, o.z } }, 0, 6
		end
	end }
	ACT.sing = { 3, function(o, _, now)
		return Animate.thing(J, { kind = "gnome", phase = 0, m = o.m }, now)
	end, function(o)
		play("tune")
		for i = 1, 4 do
			task.delay(i * 0.5, function()
				if place and self.id then
					float(o.x, o.y + 4, o.z, PARTY[i], 0.7, 5, 1.6)
				end
			end)
		end
	end }
	ACT.party = { 7, function(o, t, now)
		if (o.beat or 0) < now then
			o.beat = now + 0.476
			play("beat")
		end
		return Animate.thing(J, { kind = "boombox", phase = 0, m = o.m }, now)
	end, function(o)
		party(o)
		for _, s in place.spots do -- every statue joins in
			if s.act == "dance" then
				s.tapped = o.tapped + 2
			end
		end
		for _, q in place.pals do
			q.hop = 7
		end
	end }
	ACT.quack = { 1.2, function(_, t)
		return V(0, abs(sin(t * 8)) * 1.6 * exp(-2 * t), 0) * wobble(t)
	end, function(o)
		play("quack")
		c.burst(o.x, 1, o.z, SKY, 10, 16, 0.7)
	end }
	local function bounce(o) -- you, up in the air
		local r = c.rootOf(me)
		if r and (o.next or 0) < os.clock() then
			o.next = os.clock() + 1.1
			pcall(function()
				r.AssemblyLinearVelocity = Vector3.new(0, 78, 0)
			end)
			return true
		end
		return false
	end
	ACT.bounce = { 0.8, function(o, _, now)
		o.a = o.tapped
		return Animate.thing(J, o, now)
	end, function(o)
		play("boing")
		c.ring(o.x, o.z, 5, SUN, 0.35)
		local r = c.rootOf(me)
		if r and (r.Position * Vector3.new(1, 0, 1) - Vector3.new(o.x, 0, o.z)).Magnitude < Corner.REACH + 1 then
			bounce(o)
		end
	end }
	ACT.snow = { 1.4, ACT.wobble[2], function(o)
		c.burst(o.x, 5, o.z, WHITE, 14, 16, 0.8)
		play("ice")
	end }
	ACT.splash = { 2, function(o, t, now)
		J.fish = V(0, max(0, sin(t * 5)) * (t < 1.9 and 1.6 or 0), 0) * A(0, now * (t < 2 and 4 or 0.9), 0)
		return CFrame.identity
	end, function(o)
		c.burst(o.x, 3, o.z, Color3.fromHex("8fdcf7"), 14, 18, 0.7)
		play("pop")
	end, always = true }
	ACT.spin = { 2.5, function(o, t, now)
		o.turn = (o.turn or 0) + (t < 2.5 and 9 or 0.8) * o.dt
		return V(0, sin(now * 2) * 0.15, 0) * A(0, o.turn, 0)
	end, function(o)
		party(o, 3)
		play("coin")
	end, always = true }
	ACT.confetti = { 1.4, ACT.wobble[2], function(o)
		party(o, 6)
		play("take")
	end }
	ACT.dance = { 5, function(o, t, now)
		local e = o.foe or { kind = o.kind, m = o.m, id = o.id, phase = o.phase, v = 0, gone = 0, bank = 0, born = -99 }
		o.foe, e.dance = e, t < 5
		return Animate.foe(J, e, e.dance and now or 3, 0, 99)
	end, function()
		play("tune")
	end }
	ACT.swing = { 5, function(_, t)
		J.cloth = A(sin(t * 3) * 0.5 * max(0, 1 - t / 5), 0, 0)
		return CFrame.identity
	end, function()
		play("slip")
	end }
	ACT.whirl = { 4, function(o, t)
		o.turn = (o.turn or 0) + (0.9 + (t < 4 and (1 - t / 4) * 16 or 0)) * o.dt
		J.wheel = A(0, 0, -o.turn)
		return CFrame.identity
	end, function()
		play("launch")
	end, always = true }
	ACT.fire = { 2, function(o, _, now)
		J.flame = A(sin(now * 9) * 0.07, now * 1.2, sin(now * 11) * 0.07) * V(0, abs(sin(now * 13)) * 0.12, 0)
		return CFrame.identity
	end, function(o)
		c.burst(o.x, 2, o.z, Color3.fromHex("ffb347"), 12, 16, 0.5)
		play("crack")
	end, always = true, new = function(o)
		o.light = glow(o, Color3.fromHex("ffab5e"), 18)
	end }
	ACT.bubbles = { 5, function(o, t, now)
		J.wand = A(now * 5, 0, 0)
		if t < 5 and (o.beat or 0) < now then
			o.beat = now + 0.16
			float(o.x + math.random() * 2 - 1, o.y + 5.5, o.z, Color3.fromHex("d8f4ff"), 0.5 + math.random(), 3 + math.random() * 3, 3)
		end
		return CFrame.identity
	end, function()
		play("pop")
	end }
	ACT.tune = { 5, function(_, t)
		J.top, J.lid = A(0, t * 2.6, 0), A(sin(t * 6) * 0.06, 0, 0)
		return V(0, abs(sin(t * 6)) * 0.12, 0)
	end, function(o)
		play("tune")
		task.delay(2.4, function()
			if place and self.id then
				play("tune")
			end
		end)
	end }
	ACT.stars = { 9, function(o, t, now)
		J.tube = A(0, sin(t * 0.8) * 0.4, 0) * A(sin(t * 1.1) * 0.12, 0, 0)
		if (o.beat or 0) < now and t < 8.5 then
			o.beat = now + 0.3
			float(AT.X + math.random() * 56 - 28, 16, AT.Z + math.random() * 28 - 14, Color3.fromHex("fff3a0"), 0.6, -5, 2.6)
		end
		return CFrame.identity
	end, function() -- it is night for a moment
		play("tune")
		c.look(NIGHT)
		place.day = os.clock() + 9
	end }
	ACT.ride = { 5, function(o, t)
		o.turn = (o.turn or 0) + (0.25 + (t < 5 and sin(t / 5 * math.pi) * 2.2 or 0)) * o.dt
		return A(0, o.turn, 0)
	end, function()
		play("tune")
	end, always = true }
	ACT.water = { 1.4, ACT.wobble[2], function(o)
		c.burst(o.x, 5, o.z, SKY, 12, 12, 0.6)
		play("pop")
	end }

	local function react(o)
		o.tapped, o.still = c.now(), nil
		ACT[o.act][3](o)
	end
	local function thing(k, i) -- builds the thing on spot i
		local T, S = Corner.THING[k], Corner.SPOTS[i]
		local o = { k = k, act = T.act, x = AT.X + S[1], y = T.base and 2.44 or 0, z = AT.Z + S[2], turn = nil, tapped = -99, kind = T.model, v = 0, gone = 0, bank = 0, a = 0, phase = i * 0.7, born = -99, id = i, dt = 0 }
		local at = V(o.x, 0, o.z) * A(0, S[3], 0)
		if T.base then
			o.plinth = set("plinth", 1, at)
		end
		o.at = at * V(0, o.y + (T.up or 0), 0)
		o.m = set(T.model, T.s, o.at, T.tint)
		if ACT[T.act].new then
			ACT[T.act].new(o)
		end
		return o
	end
	local function clear(o)
		if o then
			drop(o.m)
			drop(o.plinth)
		end
	end
	local function furnish(msg, id) -- only what is different from before
		local names = { Corner.STAGE[msg.grown] or "growa" }
		for i, k in msg.spots do
			if Corner.THING[k] and not (place.spots[i] and place.spots[i].k == k) then
				for _, name in Corner.models(Corner.THING[k]) do
					table.insert(names, name)
				end
			end
		end
		for _, k in msg.pals do
			table.insert(names, k)
		end
		fetch(names)
		if id ~= build then
			return
		end
		for i in Corner.SPOTS do
			local k, old = msg.spots[i] or "", place.spots[i]
			if (old and old.k or "") ~= k then
				clear(old)
				place.spots[i] = Corner.THING[k] and thing(k, i) or nil
				if place.ready and place.spots[i] then -- it lands with a hop
					local o = place.spots[i]
					c.ring(o.x, o.z, 6, SUN, 0.4)
					play("roll")
				end
			end
		end
		local stage = names[1]
		if not place.plant or place.plant.k ~= stage then
			clear(place.plant)
			local x, z = AT.X + Corner.PLANT[1], AT.Z + Corner.PLANT[2]
			place.plant = { k = stage, act = "water", x = x, y = 0, z = z, at = V(x, 0, z), tapped = -99, dt = 0 }
			place.plant.m = set(stage, 1, place.plant.at)
		end
		for n, k in msg.pals do
			if not place.pals[n] and Data.BUDDIES[k] then
				place.pals[n] = { kind = k, x = AT.X + n * 5 - 13, z = AT.Z + 7.2, rot = 0, v = 0, gone = 0, bank = 0, a = 0, phase = n * 1.7, born = -99, off = n * 0.5 - 1.5, wait = n * 0.8, path = {}, hop = 0, m = set(k, 1.25, V(AT.X, -100, AT.Z)) }
			end
		end
	end
	local function empty()
		if place then
			place.folder:Destroy()
			place = nil
		end
	end
	local function construct(id) -- the island itself
		fetch({ "cornerisle", "cornergreen", "cornerhouse", "postbox", "puff" })
		if id ~= build then
			return
		end
		place = { folder = Instance.new("Folder"), spots = {}, pals = {}, clouds = {}, bits = {}, marks = {} }
		place.folder.Name, place.folder.Parent = "CornerDrawn", workspace
		for _, name in { "cornerisle", "cornergreen" } do
			set(name, 1, V(AT))
		end
		set("cornerhouse", 1, V(AT + Vector3.new(0, 0, -21)))
		local post = set("postbox", 1, V(AT + Vector3.new(Corner.POST[1], 0, Corner.POST[2])))
		place.post = { m = post, act = "wobble", x = AT.X + Corner.POST[1], y = 0, z = AT.Z + Corner.POST[2], at = V(AT + Vector3.new(Corner.POST[1], 0, Corner.POST[2])), tapped = -99, dt = 0 }
		local sky = Models.part({ "box", "a9dcf2", 0, 0, 0, 600, 1, 600 }, 1)
		sky.CastShadow, sky.Material, sky.CFrame = false, Enum.Material.Neon, V(AT + Vector3.new(0, -46, 0))
		sky.Parent = place.folder
		place.sky = sky
		for n = 1, 11 do -- clouds below and around
			local a = n / 11 * TAU
			table.insert(place.clouds, { x = sin(a) * (44 + n % 3 * 9), z = cos(a) * (36 + n % 4 * 7) - 4, y = -13 - n % 3 * 5, s = n, m = set("puff", 1.3 + n % 3 * 0.5, V(AT.X, -100, AT.Z)) })
		end
		for i, S in Corner.SPOTS do -- where something can stand: only you see these
			local disc = Models.part({ "cyl", "fff8ec", 0, 0, 0, 6, 0.1, 6 }, 1)
			disc.CFrame, disc.Transparency, disc.CastShadow = V(AT + Vector3.new(S[1], 0.3, S[2])) * A(0, 0, math.pi / 2), 1, false
			local list_ = { disc }
			for n = 0, 1 do
				local p = Models.part({ "box", "e0a35c", 0, 0, 0, 2.4, 0.1, 0.6 }, 1)
				p.CFrame, p.Transparency, p.CastShadow = V(AT + Vector3.new(S[1], 0.38 + n * 0.01, S[2])) * A(0, n * math.pi / 2, 0), 1, false
				table.insert(list_, p)
			end
			for _, p in list_ do
				p.Parent = place.folder
			end
			place.marks[i] = list_
		end
	end
	local function marks()
		for i, list_ in place.marks do
			local on = seen.mine and not place.spots[i]
			for n, p in list_ do
				p.Transparency = on and (n == 1 and 0.55 or 0.1) or 1
			end
		end
	end

	-- ---------- What you stand in front of ----------
	local near -- a spot number, "plant" or "post"
	local function words()
		local m = seen
		if not m or not near or panel.Visible then
			bar.Visible = false
			return
		end
		local a, b = nil, nil
		if near == "plant" then
			if not m.mine then
				barText.Text = "This plant blooms after 5 days of water"
			elseif m.plant == "pick" then
				barText.Text, a = "Your flower is open!", "Pick it"
			elseif m.plant == "water" then
				barText.Text, a = `Day {m.grown + 1} of {Corner.GROWN}`, "Water"
			else
				barText.Text = "Watered! Come back tomorrow"
			end
		elseif near == "post" then
			barText.Text = m.mine and `Visitors said "Nice!" {m.nices} times` or "A postbox full of kind words"
			b = m.mine and "Visit others" or nil
		else
			local o = place and place.spots[near]
			barText.Text = o and Corner.THING[o.k].name or "An empty place"
			a, b = o and "Play" or nil, m.mine and (o and "Change" or "Put something here") or nil
		end
		local wide = (a == nil) ~= (b == nil)
		use.Visible, change.Visible = a ~= nil, b ~= nil
		use.Text, change.Text = a or "", b or ""
		use.Size, change.Size = UDim2.fromOffset(wide and 306 or 150, 40), UDim2.fromOffset(wide and 306 or 150, 40)
		change.Position = UDim2.fromOffset(wide and 12 or 168, 36)
		bar.Size = UDim2.fromOffset(330, (a or b) and 86 or 36)
		bar.Visible = true
	end
	local function touch(where) -- plays with a thing, waters the plant
		if not place or not place.ready then
			return
		elseif where == "plant" then
			if seen.mine and seen.plant ~= "wait" then
				send("cornerwater")
			else
				react(place.plant)
			end
		elseif where == "post" then
			react(place.post)
		elseif where and place.spots[where] and c.now() - place.spots[where].tapped > 0.4 then
			react(place.spots[where])
			send("cornertap", where)
		end
	end
	function self.use()
		if near and not panel.Visible then
			touch(near)
		end
	end
	function self.change()
		if not near or not seen or not seen.mine or panel.Visible then
			return
		elseif near == "post" then
			openVisits()
		elseif near ~= "plant" then
			openPicker(near)
		end
	end
	local function tapAt(x, y) -- a finger or the mouse on the world
		if not self.id or not place or not place.ready or panel.Visible then
			return
		end
		local ray = workspace.CurrentCamera:ViewportPointToRay(x, y)
		local best, gap = nil, 1e9
		for _, high in { 0.5, 3 } do -- most things are tall: look at the ground and a little above it
			local t = (high - ray.Origin.Y) / min(-0.01, ray.Direction.Y)
			local p = ray.Origin + ray.Direction * t
			local function try(what, px, pz, r)
				local d = math.sqrt((p.X - px) ^ 2 + (p.Z - pz) ^ 2)
				if d < r and d < gap then
					best, gap = what, d
				end
			end
			for i, S in Corner.SPOTS do
				try(i, AT.X + S[1], AT.Z + S[2], 4.4)
			end
			try("plant", place.plant.x, place.plant.z, 2.8)
			try("post", place.post.x, place.post.z, 2.4)
			for _, q in place.pals do
				try(q, q.x, q.z, 2.6)
			end
		end
		if type(best) == "table" then
			best.hop = 0.7
			float(best.x, 4, best.z, PINK, 0.9, 5, 1.2)
			play("bark")
		elseif type(best) == "number" and not place.spots[best] then
			if seen.mine then
				openPicker(best)
			end
		elseif best then
			touch(best)
		end
	end
	self.tapAt = tapAt

	-- ---------- Lists ----------
	local listed, target = 0, nil -- target: the spot the picker is open for, or "visits"
	local function wipe()
		listed += 1
		list:ClearAllChildren()
		list.CanvasPosition = Vector2.zero
	end
	function self.close()
		if panel.Visible then
			hud.ui("close")
		end
		wipe()
		panel.Visible, target = false, nil
		words()
	end
	local function pick(first) -- with a controller something in the list has to be picked
		if Input:GetLastInputType().Name:sub(1, 7) == "Gamepad" then
			GuiService.SelectedObject = first or close
		end
	end
	function openPicker(i, keep)
		local P = hud.profile
		if not P or not seen or not seen.mine then
			return
		end
		local at = keep and list.CanvasPosition
		if not keep then
			hud.ui("open")
		end
		wipe()
		target, panel.Visible = i, true
		words()
		head.Text, sub.Text = "What goes here?", `{P.coins} coins   {Corner.count(P)} of {#Corner.THINGS} things`
		local order, id, y = {}, listed, 0
		for n, T in Corner.THINGS do
			local has = Corner.has(P, T.k)
			local spot = Corner.spotOf(P, T.k)
			table.insert(order, { T = T, n = n, has = has, spot = spot, w = has and (spot and 2 or 1) or T.cost and 3 or 4 })
		end
		table.sort(order, function(a, b)
			return a.w < b.w or a.w == b.w and a.n < b.n
		end)
		if P.corner.spots[i] ~= "" then
			button(list, { Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(384, 34), Text = "Take it away", TextSize = 16, BackgroundColor3 = SAND }, function()
				send("cornerput", `{i} `)
				self.close()
			end)
			y = 44
		end
		local first, icons = nil, {}
		for n, q in order do
			local T = q.T
			local x, y0 = 4 + (n - 1) % 3 * 130, y + 4 + (n - 1) // 3 * 132
			local open = q.has or T.cost ~= nil
			local sure = 0
			local b
			b = button(list, { Position = UDim2.fromOffset(x, y0), Size = UDim2.fromOffset(124, 124), Text = "", BackgroundColor3 = q.has and (q.spot and SAND or WHITE) or T.cost and Color3.fromHex("fff0bf") or Color3.fromHex("d8c7b0") }, function()
				if q.has then
					if q.spot ~= i then
						send("cornerput", `{i} {T.k}`)
					end
					self.close()
				elseif T.cost then
					if P.coins < T.cost then
						hud.toast(`{T.cost - P.coins} more coins needed`)
						hud.ui("bad")
					elseif os.clock() - sure > 3 then -- asks once
						sure = os.clock()
						b.Under.Text = "Sure?"
						task.delay(3, function()
							if id == listed then
								b.Under.Text = `{T.cost} coins`
							end
						end)
					else
						send("cornerbuy", T.k)
					end
				else
					local _, _, text = Corner.need(P, T.need)
					hud.toast(text)
					hud.ui("bad")
				end
			end)
			local v = make("ViewportFrame", { Position = UDim2.fromOffset(32, 5), Size = UDim2.fromOffset(60, 56), BackgroundTransparency = 1, Ambient = Color3.fromRGB(170, 160, 175), LightColor = WHITE, LightDirection = Vector3.new(-1, -1.6, -1), ImageTransparency = open and 0 or 0.35 }, b)
			table.insert(icons, { v = v, T = T })
			label(b, 4, 61, 116, 30, T.name, 13, INK, { TextWrapped = true })
			local under = q.has and (q.spot == i and "Stands here" or q.spot and "Move it here" or "Put it here") or T.cost and `{T.cost} coins` or select(3, Corner.need(P, T.need))
			label(b, 4, 92, 116, 28, under, T.cost and not q.has and 14 or 11, q.has and Color3.fromHex("3f8f2f") or PLUM, { Name = "Under", Font = BODY, TextWrapped = true })
			first = first or b
		end
		list.CanvasSize = UDim2.fromOffset(0, y + 8 + math.ceil(#order / 3) * 132)
		if at then
			list.CanvasPosition = at
		end
		pick(first)
		task.spawn(function() -- the pictures come one by one
			for _, q in icons do
				fetch({ Corner.models(q.T)[1] })
				if id ~= listed then
					return
				end
				c.fill(q.v, q.T.model, q.T.tint)
			end
		end)
	end
	function openVisits()
		hud.ui("open")
		wipe()
		target, panel.Visible = "visits", true
		words()
		head.Text, sub.Text = "Visit others", "One moment"
		pick()
		send("cornerlist")
	end
	function self.list(people)
		if target ~= "visits" then
			return
		end
		wipe()
		sub.Text = #people == 0 and "Nobody to visit right now" or "Say \"Nice!\" and you both get coins"
		local y, first = 4, nil
		if seen and not seen.mine then
			first = button(list, { Position = UDim2.fromOffset(4, y), Size = UDim2.fromOffset(384, 40), Text = "Go to your own corner", TextSize = 18, BackgroundColor3 = GREEN }, function()
				self.close()
				send("corner")
			end)
			y += 48
		end
		for _, q in people do
			local row = box(list, 4, y, 384, 52, q.friend and Color3.fromHex("e2f6d4") or SAND, 12)
			local name = label(row, 12, 5, 240, 24, "", 18, INK, { TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd })
			name:SetAttribute("Raw", true)
			name.Text = q.name
			label(row, 12, 29, 240, 18, q.friend and "Your friend" or not q.nice and "You said \"Nice!\" today" or q.home and "Is there right now" or `{q.n} things to see`, 13, PLUM, { Font = BODY, TextXAlignment = LEFT })
			local here = seen and seen.id == q.id
			local b = button(row, { Position = UDim2.fromOffset(268, 8), Size = UDim2.fromOffset(106, 36), Text = here and "You are here" or "Visit", TextSize = here and 13 or 18, BackgroundColor3 = here and PAPER or SUN }, function()
				if not here then
					self.close()
					send("corner", q.id)
				end
			end)
			first = first or b
			y += 58
		end
		list.CanvasSize = UDim2.fromOffset(0, y)
		pick(first)
	end

	-- ---------- Messages ----------
	function self.show(msg) -- nil: we left
		if not msg then
			if self.id then
				build += 1
				self.id, seen, near = nil, nil, nil
				self.close()
				hud.ui("close")
				page.Visible, curtain.Visible, nice.Visible = false, false, false
				empty()
				letGo()
				c.look(nil)
				hud.setAway(false)
			end
			return
		end
		local new = self.id ~= msg.id
		self.id, seen = msg.id, msg
		if new then
			build += 1
			near = nil
			self.close()
			empty()
			hud.ui("open")
			c.look(Corner.LOOK)
			hud.setAway(true)
			page.Visible = true
			curtain.Text, curtain.Visible = msg.mine and "Your corner" or "On the way", true
		end
		plateTop:SetAttribute("Raw", not msg.mine or nil)
		plateTop.Text = msg.mine and "Your corner" or msg.name
		plateSub.Text = msg.mine and (msg.plant == "pick" and "Your flower is open" or msg.plant == "water" and "Your plant is thirsty" or `Visitors said "Nice!" {msg.nices} times`) or "You are visiting"
		nice.Visible = not msg.mine
		nice.Active, nice.Text, nice.TextSize = msg.can == true, msg.can and "Nice!" or "Thanks!", msg.can and 24 or 19
		nice.BackgroundColor3 = msg.can and PINK or SAND
		local id = build
		task.spawn(function()
			if new then
				construct(id)
			end
			while id == build and not place do -- a second message came while the island was still being built
				task.wait()
			end
			if id ~= build then
				return
			end
			furnish(seen, id)
			if id == build then
				place.ready = true
				curtain.Visible = false
				marks()
				words()
			end
		end)
	end
	function self.fx(kind, a)
		if not place or not place.ready then
			return
		elseif kind == "tap" and place.spots[a] then
			react(place.spots[a])
		elseif kind == "water" then
			react(place.plant)
		elseif kind == "bloom" then
			party(place.plant, 7)
			play("win")
			if a then
				local coins, bolts, key = 0, 0, false
				for _, g in a do
					coins += g.k == "coins" and g.n or 0
					bolts += g.k == "bolts" and g.n or 0
					key = key or g.k == "wood"
				end
				hud.toast(key and `+{coins} coins, +{bolts} bolts and a wooden key` or `+{coins} coins, +{bolts} bolts`)
			end
		elseif kind == "nice" then
			play("up")
			for n = 1, 9 do
				float(AT.X + sin(n * 0.7) * 6, 3 + n % 3, AT.Z + 4 + cos(n * 0.7) * 5, n % 2 == 0 and PINK or RED, 1.1, 5 + n % 3, 1.8)
			end
			if a then
				hud.toast(`+{a} coins for you both`)
			end
		elseif kind == "bought" and type(target) == "number" then
			hud.ui("good")
			send("cornerput", `{target} {a}`)
			self.close()
		end
	end
	function self.profile() -- something of yours changed
		if type(target) == "number" then
			openPicker(target, true)
		end
	end

	-- ---------- Every frame ----------
	local LANES, GAPS = { -5, 7 }, { -20.5, 0, 20.5 } -- where nothing can stand
	local function stroll(q) -- a new walk for a buddy: along a lane, through a gap, to somewhere else
		local lane = LANES[math.random(2)] + q.off
		local gap = GAPS[math.random(3)] + q.off
		q.path = { { AT.X + gap, q.z }, { AT.X + gap, AT.Z + lane }, { AT.X + math.random() * 46 - 23, AT.Z + lane } }
	end
	function self.step(now, dt)
		if not self.id or not place or not place.ready then
			return
		end
		local r = c.rootOf(me)
		local spot, gap = nil, Corner.REACH
		if r then
			local p = r.Position - AT
			for i, S in Corner.SPOTS do
				local d = math.sqrt((p.X - S[1]) ^ 2 + (p.Z - S[2]) ^ 2)
				if d < gap then
					spot, gap = i, d
				end
				local o = place.spots[i]
				if o and o.act == "bounce" and d < 2 and p.Y < 4.5 and bounce(o) then -- just walk onto it
					o.tapped = now
					play("boing")
				end
			end
			for what, S in { plant = Corner.PLANT, post = Corner.POST } do
				local d = math.sqrt((p.X - S[1]) ^ 2 + (p.Z - S[2]) ^ 2)
				if d < gap then
					spot, gap = what, d
				end
			end
		end
		if spot ~= near then
			near = spot
			words()
		end
		if place.day and os.clock() > place.day then
			place.day = nil
			c.look(Corner.LOOK)
		end
		local function animate(o)
			local act = ACT[o.act]
			local t = now - o.tapped
			if t < act[1] or act.always or not o.still then
				o.still = t >= act[1] -- once more in its place, then it rests
				o.dt = dt
				table.clear(J)
				local move = act[2](o, (t < act[1] or act.always) and t or 99, now)
				draw(o.m, o.at * (move or CFrame.identity))
			end
		end
		for _, o in place.spots do
			animate(o)
		end
		animate(place.plant)
		animate(place.post)
		for _, q in place.pals do
			local to = q.path[1]
			q.hop = max(0, q.hop - dt)
			q.a = q.hop > 0 and now * 3 % 1 < 0.6 and 1 or 0
			if q.wait > 0 then
				q.wait -= dt
				q.v = max(0, q.v - dt * 30)
				if q.wait <= 0 and #q.path == 0 then
					stroll(q)
				end
			elseif to and q.hop <= 0 then
				local dx, dz = to[1] - q.x, to[2] - q.z
				local d = math.sqrt(dx * dx + dz * dz)
				if d < 0.4 then
					table.remove(q.path, 1)
					if #q.path == 0 then
						q.wait, q.nap = (q.nap or 1) + math.random() * 4, nil
						if q.wait < 6 and math.random() < 0.3 then
							q.hop = 0.6
						end
					end
				else
					q.v = min(6, q.v + dt * 14)
					local go = min(d, q.v * dt)
					q.x, q.z, q.gone = q.x + dx / d * go, q.z + dz / d * go, q.gone + go
					local want = math.atan2(dx, dz)
					q.rot += ((want - q.rot + math.pi) % TAU - math.pi) * min(1, dt * 7)
				end
			elseif not to then
				q.wait = 1
			end
			table.clear(J)
			draw(q.m, V(q.x, 0.1, q.z) * A(0, q.rot, 0) * Animate.thing(J, q, now))
		end
		for _, q in place.clouds do
			table.clear(J)
			draw(q.m, V(AT.X + q.x + sin(now * 0.12 + q.s) * 4, q.y + sin(now * 0.4 + q.s) * 0.6, AT.Z + q.z))
		end
		for i = #place.bits, 1, -1 do
			local b = place.bits[i]
			b.t += dt
			if b.t > b.life then
				b.p:Destroy()
				table.remove(place.bits, i)
			else
				b.p.CFrame = V(b.x + sin(b.t * 3 + b.s) * 0.6, b.y + b.up * b.t, b.z)
			end
		end
	end
	function self.fit(size) -- the same sizes as the rest of the menus
		local up = size.X < size.Y
		local k = math.clamp(min(size.X / 900, size.Y / 470), 0.45, 1.7)
		if up then
			k = math.clamp(size.X / 460, 0.6, 1.6)
		end
		k = min(k, size.X / 444, size.Y / 444)
		scale.Scale = k
		page.Size = UDim2.fromScale(1 / k, 1 / k)
		local top = 0 -- Roblox's own buttons
		pcall(function()
			top = GuiService:GetGuiInset().Y
		end)
		plate.Position = UDim2.new(0.5, up and 20 or 0, 0, 12)
		side.Position = UDim2.fromOffset(0, max(up and 76 or 0, (top + 8) / k))
		nice.Position = UDim2.new(1, up and -14 or -24, 1, up and -120 or -30)
	end
	function self.keep(at) -- the camera stays over the island
		return Vector3.new(math.clamp(at.X, AT.X - 15, AT.X + 15), 0, math.clamp(at.Z - 2, AT.Z - 8, AT.Z + 7))
	end
	function self.far(size) -- where the camera stands
		return size.X < size.Y and Vector3.new(0, 50, 47) or Vector3.new(0, 31, 32)
	end

	-- ---------- Keys, controller, fingers ----------
	pcall(function() -- Pass: other things may listen to the same keys
		Actions:BindAction("Corner", function(_, state, input)
			local key = input and input.KeyCode
			if state ~= Enum.UserInputState.Begin or not self.id then
				return Enum.ContextActionResult.Pass
			elseif panel.Visible then
				if key == Enum.KeyCode.ButtonB then
					self.close()
				end
				return Enum.ContextActionResult.Pass
			elseif key == Enum.KeyCode.E or key == Enum.KeyCode.ButtonX then
				self.use()
			elseif key == Enum.KeyCode.F or key == Enum.KeyCode.ButtonY then
				self.change()
			elseif key == Enum.KeyCode.ButtonB then
				send("cornerleave")
			elseif key == Enum.KeyCode.DPadUp then
				openVisits()
			elseif key == Enum.KeyCode.DPadDown and nice.Visible and nice.Active then
				send("cornernice")
			end
			return Enum.ContextActionResult.Pass
		end, false, Enum.KeyCode.E, Enum.KeyCode.F, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonB, Enum.KeyCode.DPadUp, Enum.KeyCode.DPadDown)
	end)
	Input.TouchTapInWorld:Connect(function(at, taken)
		if not taken then
			tapAt(at.X, at.Y)
		end
	end)
	Input.InputBegan:Connect(function(input, taken)
		if not taken and input.UserInputType == Enum.UserInputType.MouseButton1 and self.id then
			local at = Input:GetMouseLocation()
			tapAt(at.X, at.Y)
		end
	end)
	return self
end

return View
