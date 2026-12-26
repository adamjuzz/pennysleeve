-- Draws the game: zombies, weapons, bags, effects, camera and sound. It decides nothing, the server does.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local StarterGui = game:GetService("StarterGui")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Data = require(Shared.Data)
local Net = require(Shared.Net)
local Models = require(Shared.Models)
local Street = require(Shared.Street)
local Msg: RemoteEvent = ReplicatedStorage:WaitForChild("Msg") :: any
local Snap: UnreliableRemoteEvent = ReplicatedStorage:WaitForChild("Snap") :: any
local me = Players.LocalPlayer
local camera = workspace.CurrentCamera
local street = workspace:WaitForChild("Street")
local TAU = math.pi * 2
local sin, cos, min, max, abs = math.sin, math.cos, math.min, math.max, math.abs

local world = Instance.new("Folder")
world.Name = "Drawn"
world.Parent = workspace
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end)

-- Smooth models first. This takes a second or two; the message says so
local Meshes = require(Shared.Meshes)
do
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.DisplayOrder = "Loading", true, 50
	local note = Instance.new("TextLabel")
	note.Size, note.BackgroundColor3, note.TextColor3 = UDim2.fromScale(1, 1), Color3.fromHex("2c1a33"), Color3.fromHex("ffd23e")
	note.Font, note.TextSize, note.Text, note.BorderSizePixel = Enum.Font.FredokaOne, 40, "Horde Street", 0
	note.Parent = gui
	gui.Parent = me:WaitForChild("PlayerGui")
	local names = { "bag", "nail", "walker", "runner", "brute", "spitter", "bomber", "foreman", "tyreking", "mower", "robot", "ball", "boombox", "pigeon", "gull", "banana", "glob", "tyre", "coin", "meal", "toolbox", "crate", "coffee", "battery", "fuel", "powder", "shoes", "vest", "kit", "clover", "hardhat", "woolhat", "workgloves", "boxgloves", "raincoat", "toolbelt", "lunchbox", "wellies", "bolt", "woodkey", "goldkey", "chute/4bd5f0", "chute/ff8fc0", "chute/9be05a", "chute/ffc62e" }
	if Meshes.load(names, function(u)
		note.Text = `Horde Street\n{math.floor(u * 100)}%`
	end) then
		print("Horde Street: smooth models are on")
	else
		warn("Horde Street: smooth models are off, using simple ones. Reason: " .. tostring(Meshes.why))
	end
	gui:Destroy()
end

local Hud = require(script.Parent:WaitForChild("Hud"))
local hud = Hud.new(function(...)
	Msg:FireServer(...)
end)

-- ---------- Sound ----------
-- These files come with Roblox itself, so nothing has to be uploaded. Swap in your own ids any time.
local SOUNDS = {
	shot = { "snap.mp3", 0.12, 2.2 }, pop = { "splat.wav", 0.22, 1.5 }, boom = { "impact_explosion_03.mp3", 0.4, 1 }, coin = { "electronicpingshort.wav", 0.35, 1.5 }, take = { "electronicpingshort.wav", 0.5, 1 },
	bags = { "electronicpingshort.wav", 0.4, 0.7 }, hurt = { "hit.wav", 0.5, 1 }, slip = { "swoosh.wav", 0.35, 1.4 }, roll = { "swoosh.wav", 0.35, 0.7 }, beat = { "bass.wav", 0.35, 1 }, crack = { "snap.mp3", 0.5, 0.7 }, win = { "victory.wav", 0.5, 1 }, kick = { "swoosh.wav", 0.6, 0.55 }, lose = { "bass.wav", 0.6, 0.5 },
}
local sounds, lastPlayed = {}, {}
for k, s in SOUNDS do
	local o = Instance.new("Sound")
	o.Name, o.SoundId, o.Volume, o.PlaybackSpeed = k, "rbxasset://sounds/" .. s[1], s[2], s[3]
	o.Parent = SoundService
	sounds[k] = o
end
local function play(k)
	local s, now = sounds[k], os.clock()
	if s and now - (lastPlayed[k] or 0) > 0.07 then
		lastPlayed[k] = now
		s.PlaybackSpeed = SOUNDS[k][3] * (0.93 + math.random() * 0.14)
		s:Play()
	end
end

-- ---------- Looks ----------
local haze = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
haze.Density, haze.Offset, haze.Glare, haze.Haze = 0.18, 0, 0, 1
haze.Parent = Lighting
local tint = Instance.new("ColorCorrectionEffect")
tint.Saturation, tint.Contrast = 0.12, 0.08
tint.Parent = Lighting
local bloom = Instance.new("BloomEffect")
bloom.Intensity, bloom.Size, bloom.Threshold = 0.35, 18, 1.6
bloom.Parent = Lighting
local painted
local dressed, wantLook, tall = {}, nil, {} -- tall: shops and trees that turn see-through when you walk behind them
local function dress(n) -- builds the smooth street for a look the first time it is needed
	wantLook = n
	if not Meshes.on then
		return
	end
	task.spawn(function()
		if not dressed[n] then
			local need = Street.needs(Data, n)
			for i, f in dressed do -- one look at a time, so phones keep enough memory
				Meshes.free(Street.needs(Data, i), need)
				f:Destroy()
				dressed[i] = nil
			end
			tall = {}
			Street.strip(street, false)
			Street.paint(street, Data.LOOKS[n], Models)
			if not Meshes.load(need) then
				warn("Horde Street: simple street, because " .. tostring(Meshes.why))
				return
			end
			if wantLook ~= n or dressed[n] then -- the look changed again while this one was loading
				Meshes.free(need, Street.needs(Data, wantLook))
				return
			end
			dressed[n], tall = Street.dress(Data, Models, n)
			dressed[n].Parent = workspace
			Street.strip(street, true)
		end
	end)
end
local function paint(lv)
	local L = Data.look(lv)
	if painted == L then
		return
	end
	painted = L
	Lighting.ClockTime, Lighting.Brightness = L.clock, L.bright
	Lighting.Ambient, Lighting.OutdoorAmbient = Models.hex(L.ambient), Models.hex(L.outdoor)
	haze.Color, haze.Decay = Models.hex(L.haze), Models.hex(L.haze)
	tint.TintColor = Models.hex(L.tint)
	dress(table.find(Data.LOOKS, L))
	Street.paint(street, L, Models)
end
hud.onLevel = function(lv)
	if not hud.inRun then
		paint(lv)
	end
end

-- ---------- Things on the street ----------
local AWAY = CFrame.new(0, -200, 0) -- under the street (Roblox deletes parts below -500)
local pools, things = {}, {}
local moveParts, moveTo = {}, {} -- filled each frame, then moved in one call
local function get(name, scale, hue)
	local key = name .. math.floor(scale * 20 + 0.5) .. (hue or "")
	local pool = pools[key]
	if pool and #pool > 0 then
		return table.remove(pool)
	end
	local m = Models.build(name, scale, world, hue)
	m.key = key
	m.colors = {}
	for i, p in m.parts do
		m.colors[i] = p.Color
	end
	return m
end
local function blink(m, on) -- a white flash when something is hit
	m.white = on or nil
	for i, p in m.parts do
		if m.smooth then
			p.Material = on and Enum.Material.Neon or Enum.Material.SmoothPlastic
		else
			p.Color = on and Color3.new(1, 1, 1) or m.colors[i]
		end
	end
end
local function put(m)
	if m.white then
		blink(m, false)
	end
	for _, p in m.parts do
		table.insert(moveParts, p)
		table.insert(moveTo, AWAY)
	end
	pools[m.key] = pools[m.key] or {}
	table.insert(pools[m.key], m)
end
local function pose(m, base, joints, swing, up)
	for i, p in m.parts do
		local j = joints and joints[m.groups[i]]
		local q = m.swing and m.swing[i]
		if q and swing then
			local a = q.arm and up and up * (q.by > 0 and 1 or 0.8) or swing * q.by
			j = q.pivot * (q.side and CFrame.Angles(0, 0, a) or CFrame.Angles(a, 0, 0)) * q.back
		end
		table.insert(moveParts, p)
		table.insert(moveTo, (j and base * j or base) * m.offs[i])
	end
end

local ZOMBIE = { walker = 1, runner = 1.5, brute = 0.7, spitter = 1, bomber = 1.6, foreman = 0.7, tyreking = 0.65 }
local HEAVY = { walker = 1, runner = 1, spitter = 1, bomber = 1, brute = 1.3, foreman = 2.1, tyreking = 2.1 }
local now = 0

Snap.OnClientEvent:Connect(function(b)
	if not hud.inRun then
		return
	end
	Net.each(b, function(id, kind, x, z, rot, a, s)
		local e = things[id]
		local name = Data.KINDS[kind]
		if not name then
			return
		end
		if e and (e.kind ~= name or abs(e.s - s) > 0.01) then
			put(e.m)
			e.m, e.kind, e.s = get(name, s * (HEAVY[name] or 1)), name, s
		elseif not e then
			e = { id = id, kind = name, s = s, x = x, z = z, rot = rot, born = now, m = get(name, s * (HEAVY[name] or 1)), hp = 100, phase = id * 1.7 }
			things[id] = e
		end
		e.tx, e.tz, e.trot, e.seen = x, z, rot, now
		if ZOMBIE[name] then
			local hp = a % 128
			if hp < e.hp then
				e.flash = 0.09
			end
			e.hp, e.dance = hp, a >= 128
		else
			e.a = a
		end
	end)
end)

local function drop(id)
	local e = things[id]
	if e then
		things[id] = nil
		put(e.m)
	end
	return e
end

-- ---------- Effects ----------
local bits, freeBits, rings, freeRings, nails, freeNails = {}, {}, {}, {}, {}, {}
local lite = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled -- phones get fewer crumbs
local function plain(shape, neon)
	return Models.part({ shape, "ffffff", 0, 0, 0, 1, 1, 1, neon and { neon = true } or nil }, 1)
end
local function burst(x, y, z, c, n, sp, size)
	for _ = 1, lite and math.ceil(n / 2) or n do
		local p = table.remove(freeBits)
		if not p then
			if #bits > (lite and 70 or 160) then
				return
			end
			p = plain("ball")
			p.CastShadow = false
			p.Parent = world
		end
		p.Color, p.Size = c, Vector3.one * size * (0.6 + math.random() * 0.8)
		local a, v = math.random() * TAU, sp * (0.4 + math.random() * 0.8)
		table.insert(bits, { p = p, x = x, y = y, z = z, vx = sin(a) * v, vy = sp * (0.5 + math.random() * 0.8), vz = cos(a) * v, t = 0.55 + math.random() * 0.25 })
	end
end
local function ring(x, z, r, c, life, from, clear)
	local p = table.remove(freeRings)
	if not p then
		p = plain("cyl", true)
		p.CastShadow = false
		p.Parent = world
	end
	p.Color = c
	table.insert(rings, { p = p, x = x, z = z, r = r, t = 0, life = life, from = from or 0.2, clear = clear or 0.35 })
end
local function nail(x, z, a, id)
	local p = table.remove(freeNails)
	if not p then
		p = plain("box", true)
		p.CastShadow = false
		p.Color, p.Size = Color3.fromHex("fff27a"), Vector3.new(0.28, 0.28, 1.9)
		p.Parent = world
	end
	table.insert(nails, { p = p, x = x, z = z, a = a, t = id and 0.5 or 0.3 })
end

-- Numbers that float up from hits
local texts, freeTexts = {}, {}
local function number(x, z, n, big)
	local l = table.remove(freeTexts)
	if not l then
		if #texts > 26 then
			return
		end
		l = Hud.make("TextLabel", { BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(80, 30), TextStrokeColor3 = Color3.fromHex("2c1a33"), TextStrokeTransparency = 0 }, hud.labels)
	end
	l.Text, l.TextSize, l.TextColor3 = tostring(n), big and 30 or 20, big and Color3.fromHex("ffd23e") or Color3.fromHex("fff8ec")
	table.insert(texts, { l = l, x = x + math.random() * 2 - 1, y = 6, z = z, t = 0.6 })
end

-- ---------- Weapons on the avatar ----------
-- The nail gun is held in the right hand, the arm points where it shoots, and the body turns that way too.
-- Everything else you own is carried on your back, hips and shoulder.
local worn = {} -- [user id] = { char, gun, extras, aim, t, list }
local CARRY = {
	boom = { "boombox", 0.5, CFrame.new(0, 0.1, 0.95) * CFrame.Angles(-0.1, 0, 0) },
	bowl = { "ball", 0.36, CFrame.new(1.2, -1.55, 0.6) },
	mine = { "banana", 0.45, CFrame.new(-1.15, -0.9, 0.1) * CFrame.Angles(0, 0, 1.2) },
	bird = { "pigeon", 0.55, CFrame.new(-1.05, -1.15, 0) * CFrame.Angles(0, math.pi, 0) },
}
local function wornBy(id)
	worn[id] = worn[id] or { aim = 0, t = -9, list = { "nail" }, extras = {} }
	return worn[id]
end
local function stick(name, scale, to, at) -- weld a model to a body part, so it never lags behind
	local m = Models.build(name, scale, nil)
	for i, p in m.parts do
		p.CFrame = to.CFrame * at * m.offs[i]
		p.Anchored, p.Massless, p.CanCollide = false, true, false
		local w = Instance.new("Weld")
		w.Part0, w.Part1, w.C0 = to, p, at * m.offs[i]
		w.Parent = p
		p.Parent = world
	end
	return m
end
local function undress(w)
	for _, m in w.extras do
		for _, p in m.parts do
			p:Destroy()
		end
	end
	w.extras, w.char = {}, nil
end
local function dressUp(id, w, char)
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	local body = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not hand or not body then
		return
	end
	undress(w)
	w.char, w.r15 = char, hand.Name == "RightHand"
	-- in the hand: the gun's front points along the arm, its top faces away from the body
	w.gun = table.find(w.list, "nail") ~= nil
	if w.gun then
		table.insert(w.extras, stick("nail", 0.85, hand, CFrame.fromMatrix(Vector3.new(0, w.r15 and -0.15 or -0.95, -0.1), -Vector3.xAxis, -Vector3.zAxis, -Vector3.yAxis)))
	end
	for _, k in w.list do
		local q = CARRY[k]
		if q then
			table.insert(w.extras, stick(q[1], q[2], body, q[3]))
		end
	end
end
-- Turns one joint so that the part it moves gets this world rotation
local function bend(joint, turn)
	local a, b, c0, c1
	if joint:IsA("Motor6D") then
		a, b, c0, c1 = joint.Part0, joint.Part1, joint.C0, joint.C1
	else -- newer avatars use attachments
		a, b, c0, c1 = joint.Attachment0.Parent, joint.Attachment1.Parent, joint.Attachment0.CFrame, joint.Attachment1.CFrame
	end
	if a and b then
		joint.Transform = ((a.CFrame * c0).Rotation:Inverse() * turn * c1.Rotation).Rotation
	end
end
local function find(char, limb, name)
	local p = char:FindFirstChild(limb)
	return p and p:FindFirstChild(name)
end
RunService.Stepped:Connect(function(_, dt) -- after the walk animation, before anything is drawn
	if not hud.inRun then
		return
	end
	for id, w in worn do
		local player = Players:GetPlayerByUserId(id)
		local char = player and player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local h = char and char:FindFirstChildOfClass("Humanoid")
		if not root or not h or h.PlatformStand then
			continue
		end
		if w.char ~= char then
			dressUp(id, w, char)
		end
		local aiming = now - w.t < 1.2
		if player == me then
			h.AutoRotate = not aiming
			if aiming then -- face what you are shooting at
				local look = root.CFrame.LookVector
				local yaw = math.atan2(-look.X, -look.Z)
				local turn = (w.aim + math.pi - yaw + math.pi) % TAU - math.pi
				root.CFrame = CFrame.new(root.CFrame.Position) * CFrame.Angles(0, yaw + turn * min(1, dt * 16), 0)
			end
		end
		local shoulder = w.gun and (find(char, "RightUpperArm", "RightShoulder") or find(char, "Torso", "Right Shoulder"))
		if shoulder then
			local a = root.CFrame.LookVector
			local kick = max(0, 0.1 - (now - w.t)) * 2.5
			local dir = Vector3.new(a.X, (aiming and 0.02 or -0.55) + kick, a.Z).Unit
			local side = dir:Cross(Vector3.yAxis).Unit
			bend(shoulder, CFrame.fromMatrix(Vector3.zero, side, -dir, side:Cross(-dir)))
			for _, q in { find(char, "RightLowerArm", "RightElbow") or false, find(char, "RightHand", "RightWrist") or false } do
				if q then
					q.Transform = CFrame.identity
				end
			end
		end
	end
end)

local WHITE, SUN, RED = Color3.new(1, 1, 1), Color3.fromHex("ffc62e"), Color3.fromHex("ff5a4a")
local shake = 0
local warns, freeWarns = {}, {}
local function near(x, z)
	local f = camera.Focus.Position
	return abs(x - f.X) < 80 and abs(z - f.Z) < 80
end

local function rootOf(player)
	local c = player and player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end
local BLOOD = { walker = Color3.fromHex("8fd45e"), runner = Color3.fromHex("a6d957"), brute = Color3.fromHex("5f9e6a"), spitter = Color3.fromHex("c27fd0"), bomber = Color3.fromHex("f2b04a") }
local FX = {}
function FX.pop(id)
	local e = drop(id)
	if e and near(e.x, e.z) then
		burst(e.x, 3 * e.s, e.z, BLOOD[e.kind] or SUN, e.s > 1.4 and 14 or 6, 15, 0.9 * e.s)
		play("pop")
	end
end
function FX.n(x, z, n, big)
	number(x, z, n, big)
end
function FX.nail(x, z, a, id)
	local r = id and rootOf(Players:GetPlayerByUserId(id))
	if r then -- out of the barrel, not out of your chest
		local at = r.CFrame.Position
		x, z = at.X + sin(a) * 3.6 - cos(a) * 1.1, at.Z + cos(a) * 3.6 + sin(a) * 1.1
	end
	nail(x, z, a, id)
	if id then
		local w = wornBy(id)
		w.aim, w.t = a, now
		if id == me.UserId then
			play("shot")
		end
	end
end
function FX.boom(x, z, r)
	ring(x, z, r, Color3.fromHex("ff8a2c"), 0.35)
	ring(x, z, r * 0.65, SUN, 0.25)
	burst(x, 2, z, SUN, 14, 26, 1.1)
	if near(x, z) then
		play("boom")
		shake = max(shake, min(1, r / 14))
	end
end
function FX.splat(x, z, r)
	ring(x, z, r, Color3.fromHex("ffe04a"), 0.3)
	burst(x, 1, z, Color3.fromHex("ffe04a"), 10, 18, 0.9)
end
function FX.slam(x, z, r)
	ring(x, z, r, Color3.fromHex("c9c4d4"), 0.3)
	burst(x, 1, z, Color3.fromHex("8a96a3"), 10, 20, 1.2)
	play("boom")
	shake = max(shake, 0.6)
end
function FX.beat(x, z, r)
	ring(x, z, r, Color3.fromHex("ff8fc0"), 0.4, 0.1, 0.6)
	if near(x, z) then
		play("beat")
	end
end
function FX.ring(x, z, r, c)
	ring(x, z, r, Models.hex(c), 0.45)
end
function FX.kick(x, z, r)
	ring(x, z, r, WHITE, 0.35)
	ring(x, z, r * 0.7, SUN, 0.3)
	burst(x, 1, z, Color3.fromHex("e8d7b4"), 14, 24, 1)
	play("kick")
	shake = max(shake, 0.4)
end
function FX.s(k, x, z)
	if near(x, z) then
		play(k)
		if k == "coin" then
			burst(x, 2, z, SUN, 4, 12, 0.6)
		elseif k == "crack" then
			burst(x, 2, z, Color3.fromHex("c98a4b"), 10, 18, 1)
		end
	end
end
function FX.warn(kind, x, z, a, b, t)
	local p = table.remove(freeWarns) or nil
	if not p then
		p = { Instance.new("Part"), Instance.new("Part") }
		for i, q in p do
			q.Anchored, q.CanCollide, q.CanQuery, q.CanTouch, q.CastShadow = true, false, false, false, false
			q.Material, q.Color = Enum.Material.Neon, RED
			q.Transparency = i == 1 and 0.72 or 0.35
			q.Parent = world
		end
	end
	table.insert(warns, { p = p, kind = kind, x = x, z = z, a = a, b = b, t = 0, life = t })
end
function FX.gear(id, list)
	local w = wornBy(id)
	w.list, w.char = list, nil -- dressed again on the next step
end
function FX.say(s)
	hud.banner(s)
end
function FX.boss(name)
	hud.banner(name)
	play("lose")
end
function FX.down(id)
	play("lose")
	if id ~= me.UserId then
		hud.tip("friend", "A friend is down. Stand next to them to help them up")
	end
end
function FX.up()
	play("take")
end

-- ---------- Grocery bags ----------
local bags, golden = nil, false
local BAGC = { Color3.fromHex("4bd5f0"), Color3.fromHex("ff8fc0"), Color3.fromHex("9be05a") }
local function clearBags()
	for _, b in bags or {} do
		put(b.m)
		if b.c then
			put(b.c)
		end
		b.disc:Destroy()
		b.label:Destroy()
		b.arrow:Destroy()
	end
	bags = nil
	hud.setOffer(nil)
end
local function setBags(list, gold, form)
	clearBags()
	if #list == 0 then
		return
	end
	bags, golden = {}, gold
	for i, q in list do
		local c = gold and SUN or BAGC[i]
		local disc = plain("cyl", true)
		disc.Color, disc.Transparency, disc.Size, disc.CastShadow = c, 0.5, Vector3.new(0.1, 8, 8), false
		disc.CFrame = CFrame.new(q.x, 0.1, q.z) * CFrame.Angles(0, 0, math.pi / 2)
		disc.Parent = world
		-- The label: a picture of everything inside
		local n = #q.items
		local label = Hud.make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(n * 48 + 10, 58), BackgroundColor3 = (gold or q.big) and Color3.fromHex("ffe07a") or Color3.fromHex("fff8ec"), BorderSizePixel = 0 }, hud.labels)
		Hud.make("UICorner", { CornerRadius = UDim.new(0, 12) }, label)
		Hud.make("UIStroke", { Thickness = 3, Color = c }, label)
		local size = Hud.make("UIScale", { Scale = 1 }, label)
		for j, o in q.items do
			local _, _, tag = Data.describe(o)
			Hud.icon(o.k, label, { Position = UDim2.fromOffset(6 + (j - 1) * 48, 5), Size = UDim2.fromOffset(46, 46) })
			if tag ~= "" then
				local t = Hud.make("TextLabel", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromOffset(5 + j * 48, 56), Size = UDim2.fromOffset(tag == "New" and 34 or tag == "Max" and 34 or 18, 17), BackgroundColor3 = tag == "Max" and Color3.fromHex("c9372c") or Color3.fromHex("2c1a33"), TextColor3 = Color3.fromHex("fff8ec"), Font = Enum.Font.GothamBold, TextSize = 13, Text = tag, ZIndex = 3, BorderSizePixel = 0 }, label)
				Hud.make("UICorner", { CornerRadius = UDim.new(0, 5) }, t)
			end
		end
		local arrow = Hud.icon(q.items[1].k, hud.labels, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(44, 44), Visible = false }, c)
		arrow:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
		bags[i] = { x = q.x, z = q.z, land = now + q.land, items = q.items, m = get("bag", 1), c = get("chute", 1, gold and "ffc62e" or ({ "4bd5f0", "ff8fc0", "9be05a" })[i]), disc = disc, label = label, arrow = arrow, scale = size, got = 0 }
	end
	hud.banner(gold and "Golden groceries" or form and `{form}: choose its final form` or "Groceries coming down")
	hud.tip("bags", "The neighbours sent food and tools. Stand on the bag you want")
	play("bags")
end

-- ---------- Messages from the server ----------
local ON = {}
function ON.profile(P, note)
	hud.setProfile(P, note)
	if note then
		play("take")
	end
end
function ON.offer(o)
	if hud.inRun then
		hud.setOfferUp(o)
	end
end
function ON.start(r)
	for id in things do
		drop(id)
	end
	clearBags()
	painted = painted or nil
	paint(r.level)
	hud.setRun(true)
	for _, player in Players:GetPlayers() do
		wornBy(player.UserId)
	end
	hud.banner(Data.goalText(r.level))
	hud.tip("move", UserInputService.TouchEnabled and "Drag on the left to move. Your weapons fire by themselves" or "Move with WASD or the arrow keys. Your weapons fire by themselves")
end
function ON.me(m)
	if hud.inRun then
		hud.setMe(m)
		if m.kills > 30 then
			hud.tip("kick", UserInputService.TouchEnabled and "Surrounded? Tap Kick to clear some room" or "Surrounded? Press Space or Q to kick them back")
		end
	end
end
function ON.fx(list)
	if hud.inRun then
		for _, f in list do
			if FX[f[1]] then
				FX[f[1]](table.unpack(f, 2, 8))
			end
		end
	end
end
ON.bags = setBags
function ON.took(i, items)
	local b = bags and bags[i]
	if b then
		ring(b.x, b.z, 9, SUN, 0.4)
		burst(b.x, 3, b.z, SUN, 12, 20, 0.9)
		local names = {}
		for _, o in items do
			table.insert(names, (Data.describe(o)))
		end
		hud.banner(table.concat(names, " + ", 1, min(2, #names)) .. (#names > 2 and ` + {#names - 2} more` or ""))
	end
	clearBags()
	play("take")
end
function ON.hurt()
	hud.hurt()
	play("hurt")
	shake = max(shake, 0.25)
end
function ON.say(s)
	hud.banner(s)
end
local function sweep()
	clearBags()
	for id in things do
		drop(id)
	end
	for id, w in worn do
		undress(w)
		worn[id] = nil
	end
	local h = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
	if h then
		h.AutoRotate = true
	end
end
function ON.over(r)
	sweep()
	hud.setOver(r)
	play(r.won and "win" or "lose")
end
function ON.lobby()
	sweep()
	hud.lobby()
end
Msg.OnClientEvent:Connect(function(what, ...)
	if ON[what] then
		ON[what](...)
	end
end)

Msg:FireServer("hello")

ContextActionService:BindAction("Kick", function(_, state)
	if state == Enum.UserInputState.Begin and hud.inRun then
		Msg:FireServer("kick")
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.Q, Enum.KeyCode.Space, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonA)

-- ---------- Every frame ----------
local focus = Vector3.zero

local function drawThings(dt)
	local k = 1 - math.exp(-14 * dt)
	for id, e in things do
		if now - e.seen > 0.6 then -- gone, and we missed why
			drop(id)
			continue
		end
		local dx, dz = e.tx - e.x, e.tz - e.z
		if dx * dx + dz * dz > 900 then
			e.x, e.z = e.tx, e.tz
		else
			e.x += dx * k
			e.z += dz * k
		end
		e.rot += ((e.trot - e.rot + math.pi) % TAU - math.pi) * k
		local m, age = e.m, now - e.born
		local walk = ZOMBIE[e.kind]
		if walk then
			local up = min(0, (age / 0.6 - 1) * 6 * m.scale) -- they climb out of the ground
			local w = now * 9 * walk + e.phase
			local swing = sin(w)
			local base = CFrame.new(e.x, up + abs(cos(w)) * 0.25 * m.scale, e.z) * CFrame.Angles(0, e.rot, 0)
			local joints
			local s = m.scale
			if e.dance then
				local b = sin(now * 12 + e.phase)
				base *= CFrame.new(0, abs(b) * 1.1, 0)
				joints = { arm = CFrame.new(1.05 * s, 3 * s, 0) * CFrame.Angles(-2 + b * 0.5, 0, 0) * CFrame.new(-1.05 * s, -3 * s, 0), arm2 = CFrame.new(-1.05 * s, 3 * s, 0) * CFrame.Angles(-2 - b * 0.5, 0, 0) * CFrame.new(1.05 * s, -3 * s, 0), body = CFrame.Angles(0, 0, b * 0.22), leg = CFrame.Angles(b * 0.3, 0, 0), leg2 = CFrame.Angles(-b * 0.3, 0, 0) }
			else
				local hip = CFrame.new(0, 1.6 * s, 0)
				local back = CFrame.new(0, -1.6 * s, 0)
				local lean = CFrame.Angles(0.1, 0, swing * 0.08)
				joints = { leg = hip * CFrame.Angles(swing * 0.75, 0, 0) * back, leg2 = hip * CFrame.Angles(-swing * 0.75, 0, 0) * back, body = lean, arm = lean * CFrame.Angles(sin(w + 1) * 0.07, 0, 0), arm2 = lean * CFrame.Angles(-sin(w + 1) * 0.07, 0, 0) }
			end
			if m.smooth then
				pose(m, e.dance and base or base * CFrame.Angles(0.06, 0, swing * 0.07), nil, swing, e.dance and -1.5 + sin(now * 12 + e.phase) * 0.5 or nil)
			else
				pose(m, base, joints)
			end
			if e.flash then -- a white blink when hit
				e.flash -= dt
				if e.flash <= 0 then
					e.flash = nil
					if m.white then
						blink(m, false)
					end
				elseif not m.white and not lite then
					blink(m, true)
				end
			end
		else
			local y, joints, turn = 0, nil, e.rot
			local kind = e.kind
			if kind == "ball" or kind == "tyre" then
				local r = (kind == "ball" and 1.7 or 2.2) * m.scale
				joints = { roll = CFrame.new(0, r, 0) * CFrame.Angles((now * 46 / r) % TAU, 0, 0) * CFrame.new(0, -r, 0) }
			elseif kind == "pigeon" or kind == "gull" then
				local f = e.a == 1 and 0.25 or sin(now * 26 + e.phase) * 0.7
				y = e.a == 1 and 1.6 + abs(sin(now * 16 + e.phase)) * 0.5 or 2.5
				joints = { wing = CFrame.new(0, 4.4, 0) * CFrame.Angles(0, 0, f) * CFrame.new(0, -4.4, 0), wing2 = CFrame.new(0, 4.4, 0) * CFrame.Angles(0, 0, -f) * CFrame.new(0, -4.4, 0) }
			elseif kind == "coin" or kind == "meal" or kind == "toolbox" then
				turn = now * 2 + e.phase
				y = 0.4 + sin(now * 3 + e.phase) * 0.3
			elseif kind == "boombox" then
				y = abs(sin(now * TAU)) * 0.7
			elseif kind == "mower" or kind == "robot" then
				y = abs(sin(now * 40)) * 0.08
			end
			pose(m, CFrame.new(e.x, y, e.z) * CFrame.Angles(0, turn, 0), joints, (kind == "pigeon" or kind == "gull") and (e.a == 1 and 0.3 or sin(now * 26 + e.phase)) or nil)
		end
	end
end

local function drawFx(dt)
	for i = #bits, 1, -1 do
		local b = bits[i]
		b.t -= dt
		b.vy -= 60 * dt
		b.x += b.vx * dt
		b.z += b.vz * dt
		b.y = max(0.3, b.y + b.vy * dt)
		local dead = b.t <= 0
		table.insert(moveParts, b.p)
		table.insert(moveTo, dead and AWAY or CFrame.new(b.x, b.y, b.z))
		if dead then
			table.insert(freeBits, b.p)
			bits[i] = bits[#bits]
			bits[#bits] = nil
		end
	end
	for i = #rings, 1, -1 do
		local r = rings[i]
		r.t += dt
		local u = r.t / r.life
		if u >= 1 then
			table.insert(freeRings, r.p)
			r.p.CFrame = AWAY
			table.remove(rings, i)
		else
			local d = r.r * 2 * (r.from + (1 - r.from) * (1 - (1 - u) ^ 3))
			r.p.Size, r.p.Transparency = Vector3.new(0.12, d, d), r.clear + (1 - r.clear) * u
			r.p.CFrame = CFrame.new(r.x, 0.14 + i * 0.004, r.z) * CFrame.Angles(0, 0, math.pi / 2)
		end
	end
	for i = #nails, 1, -1 do
		local n = nails[i]
		n.t -= dt
		n.x += sin(n.a) * 88 * dt
		n.z += cos(n.a) * 88 * dt
		local dead = n.t <= 0
		table.insert(moveParts, n.p)
		table.insert(moveTo, dead and AWAY or CFrame.new(n.x, 2.8, n.z) * CFrame.Angles(0, n.a, 0))
		if dead then
			table.insert(freeNails, n.p)
			table.remove(nails, i)
		end
	end
	for i = #warns, 1, -1 do -- red shapes: get out of there
		local w = warns[i]
		w.t += dt
		local u = min(1, w.t / w.life)
		local full, fill = w.p[1], w.p[2]
		if w.t >= w.life then
			full.CFrame, fill.CFrame = AWAY, AWAY
			table.insert(freeWarns, w.p)
			table.remove(warns, i)
		elseif w.kind == "circle" then
			for q, p in w.p do
				local d = w.a * 2 * (q == 1 and 1 or max(0.05, u))
				p.Shape, p.Size = Enum.PartType.Cylinder, Vector3.new(0.12, d, d)
				p.CFrame = CFrame.new(w.x, 0.1 + q * 0.03, w.z) * CFrame.Angles(0, 0, math.pi / 2)
			end
		else
			for q, p in w.p do
				local len = w.b * (q == 1 and 1 or max(0.05, u))
				p.Shape, p.Size = Enum.PartType.Block, Vector3.new(8, 0.12, len)
				p.CFrame = CFrame.new(w.x, 0.1 + q * 0.03, w.z) * CFrame.Angles(0, w.a, 0) * CFrame.new(0, 0, len / 2)
			end
		end
	end
	for i = #texts, 1, -1 do
		local q = texts[i]
		q.t -= dt
		q.y += 7 * dt
		if q.t <= 0 then
			q.l.Visible = false
			table.insert(freeTexts, q.l)
			table.remove(texts, i)
		else
			local v, on = camera:WorldToViewportPoint(Vector3.new(q.x, q.y, q.z))
			q.l.Visible = on
			q.l.Position = UDim2.fromOffset(v.X, v.Y)
			q.l.TextTransparency = max(0, 1 - q.t * 4)
			q.l.TextStrokeTransparency = q.l.TextTransparency
		end
	end
end

local function drawBags(dt)
	if not bags then
		return
	end
	local size, r = camera.ViewportSize, rootOf(me)
	local best, bd = nil, 1e9
	for _, b in bags do
		local d = r and (Vector3.new(b.x, 0, b.z) - r.Position * Vector3.new(1, 0, 1)).Magnitude or 99
		if d < bd then
			best, bd = b, d
		end
		b.got = math.clamp(b.got + ((d < 4 and now > b.land) and dt or -dt * 2), 0, Data.HOLD)
	end
	local k = math.clamp(min(size.X, size.Y) / 480, 0.7, 1.5)
	for i, b in bags do
		local y = max(0, b.land - now) * 26
		if y <= 0 and b.c then
			put(b.c)
			b.c = nil
			ring(b.x, b.z, 5, WHITE, 0.3)
		end
		local base = CFrame.new(b.x, y, b.z) * CFrame.Angles(0, sin(now * 2 + i) * 0.25, 0)
		pose(b.m, base)
		if b.c then
			pose(b.c, base)
		end
		b.disc.Transparency = 0.6 - b.got / Data.HOLD * 0.5
		local v, on = camera:WorldToViewportPoint(Vector3.new(b.x, y + 5.4, b.z))
		local inside = on and v.X > 20 and v.X < size.X - 20 and v.Y > 40 and v.Y < size.Y + 20
		b.label.Visible, b.arrow.Visible = inside, not inside
		if inside then
			b.scale.Scale = k * (b == best and 1.12 or 0.95)
			b.label.ZIndex = b == best and 3 or 1
			b.label.Position = UDim2.fromOffset(v.X, max(v.Y, size.Y * 0.3)) -- never under the top bar
		else -- off the screen: a round picture on the edge, pointing the way
			local f = camera.Focus.Position
			local dx, dz = b.x - f.X, b.z - f.Z
			local q = min((size.X / 2 - 46) / max(1, abs(dx)), (size.Y / 2 - 60) / max(1, abs(dz)))
			b.arrow.Position = UDim2.fromOffset(size.X / 2 + dx * q, size.Y / 2 + dz * q)
		end
	end
	hud.setOffer(best and best.items or nil)
end

local function seeThrough(x, z)
	for _, q in tall do
		local back = q.z - z
		local on = abs(q.x - x) < q.w and back > 0 and back < q.d
		if on ~= q.on then
			q.on = on
			for _, p in q.parts do
				p.LocalTransparencyModifier = on and 0.65 or 0
			end
		end
	end
end

local function flush()
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveTo, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moveParts)
		table.clear(moveTo)
	end
end

local lastSize
RunService:BindToRenderStep("HordeStreet", Enum.RenderPriority.Camera.Value + 1, function(dt)
	dt = min(dt, 0.1)
	now += dt
	camera = workspace.CurrentCamera
	if camera.ViewportSize ~= lastSize then
		lastSize = camera.ViewportSize
		hud.fit(lastSize)
	end
	-- Camera: high above and a little behind, further away on an upright phone
	local r = rootOf(me)
	if r then
		local at = r.Position * Vector3.new(1, 0, 1)
		focus = (at - focus).Magnitude > 60 and at or focus:Lerp(at, 1 - math.exp(-10 * dt))
	end
	shake = max(0, shake - dt * 3)
	local jolt = Vector3.new(math.noise(now * 25, 1) * shake * 2.4, 0, math.noise(now * 25, 7) * shake * 2.4)
	local tall = camera.ViewportSize.X < camera.ViewportSize.Y
	local far = hud.inRun and (tall and 1.35 or 1) or 1.5
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 50
	local spot = focus + jolt
	camera.CFrame = CFrame.lookAt(spot + Vector3.new(0, 52, 34) * far, spot + Vector3.new(0, 0, 1))
	camera.Focus = CFrame.new(spot)
	drawThings(dt)
	seeThrough(spot.X, spot.Z)
	drawBags(dt)
	drawFx(dt)
	flush()
end)
