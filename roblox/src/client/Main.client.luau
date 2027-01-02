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
local sin, cos, min, max, abs, sqrt = math.sin, math.cos, math.min, math.max, math.abs, math.sqrt

local world = Instance.new("Folder")
world.Name = "Drawn"
world.Parent = workspace
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end)
local function foldChat() -- the chat window would cover your health and weapons. The chat button opens it again
	task.spawn(function()
		for _ = 1, 8 do -- Roblox may need a moment before it listens
			if pcall(StarterGui.SetCore, StarterGui, "ChatActive", false) then
				return
			end
			task.wait(1)
		end
	end)
end
foldChat()

-- Smooth models first: what the first minute needs while the message shows, and everything else while the menu is open
-- The loading screen (ReplicatedFirst) shows how far it is
local Meshes = require(Shared.Meshes)
local lite = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled -- phones and tablets: fewer crumbs, light bodies
Meshes.light = lite
local Loading = require(game:GetService("ReplicatedFirst"):WaitForChild("Loading"))
Loading.show() -- it is there already, unless its own script did not run
Loading.step(0.2)
local Hud -- below
local later -- makes the rest
do
	-- what the menu and the first level show comes first
	local names = { "bag", "nail", "coin", "bolt", "woodkey", "goldkey", "crate", "walker", "runner", "toolbox", "parcel", "hardhat", "medal", "hatcone", "lid", "mole", "coach", "frost", "ringmaster", "snowball", "star", "rocket", "dog", "van", "gnome", "duck", "cat", "hedgehog", "raccoon", "tortoise", "parcel", "hatcone", "hatpan", "hatparty", "hatlamp", "hatbananas", "hatpropeller", "hatfish", "hatnightcap", "hatcrown", "hatphones", "hatdetective", "trench", "nurse", "dj", "record", "gran", "cook", "frog", "sheet", "captain", "queen", "professor", "mayor", "bee", "spark", "medal", "hatmayor", "hose", "tramp", "kite", "vacuum", "walker2", "walker3", "walker4", "runner2", "runner3", "courier", "trolley", "paster", "washer", "ladder", "hush", "gong", "purl", "suds", "oak", "slobber", "acorn", "sapling", "slime", "ticker", "puddle", "yarn", "bubble", "brolly", "cheese", "steps", "mutt", "gobbler", "lamppost", "angler", "heap", "floaty", "lantern", "stand", "board", "soda", "pot", "walker", "runner", "brute", "spitter", "bomber", "foreman", "tyreking", "mower", "robot", "ball", "boombox", "pigeon", "gull", "banana", "glob", "tyre", "coin", "meal", "toolbox", "crate", "coffee", "battery", "fuel", "powder", "shoes", "vest", "kit", "clover", "hardhat", "woolhat", "workgloves", "boxgloves", "raincoat", "toolbelt", "lunchbox", "wellies", "bolt", "woodkey", "goldkey", "chute/4bd5f0", "chute/ff8fc0", "chute/9be05a", "chute/ffc62e" }
	for _, H in Data.HATS do
		if not table.find(names, "hat" .. H.k) then
			table.insert(names, "hat" .. H.k)
		end
	end
	local now = { "bag", "coin", "bolt", "woodkey", "goldkey", "nail", "hatcone", "hardhat", "boxgloves", "crate", "parcel", "walker", "walker2", "runner", "hazard", "hazardbox" }
	for _, C in Data.CLOTHES do -- what they wear on the first street
		for _, k in C[1] do
			table.insert(now, k)
		end
	end
	for _, k in now do
		if not table.find(names, k) then
			table.insert(names, k)
		end
	end
	for _, k in names do -- never thrown away with an old street
		Meshes.keep[k] = true
	end
	if Meshes.load(now, function(u)
		Loading.step(0.2 + u * 0.7)
	end, 12) then
		print("Horde Street: smooth models are on")
	else
		warn("Horde Street: smooth models are off, using simple ones. Reason: " .. tostring(Meshes.why))
	end
	function later()
		for try = 1, Meshes.on and 2 or 1 do -- what went wrong is tried once more
			if Meshes.on then
				Meshes.load(names, nil, nil, true)
			end
			if Meshes.all(names) then
				break
			elseif Meshes.on and try == 1 then
				warn("Horde Street: some smooth models are missing: " .. tostring(Meshes.why))
			end
		end
		Hud.redraw() -- the pictures in the menu that had to do with the simple ones
		if Meshes.on and not lite then -- light bodies for very big crowds and slow computers
			local more = {}
			for _, k in names do
				if Shared.MeshLite:FindFirstChild(k) then
					table.insert(more, k .. "+")
				end
			end
			Meshes.load(more, nil, nil, true)
		end
	end
end

local Quality = require(script.Parent:WaitForChild("Quality"))
local Animate = require(script.Parent:WaitForChild("Animate"))
Hud = require(script.Parent:WaitForChild("Hud"))
local CornerView = require(script.Parent:WaitForChild("CornerView")) -- before Hud.new, it adds texts
local hud = Hud.new(function(...)
	Msg:FireServer(...)
end)
Loading.step(0.95)
task.delay(8, Loading.done) -- the server is slow: the menu says so
task.spawn(later)

-- ---------- Inviting friends ----------
task.spawn(function()
	local Social = game:GetService("SocialService")
	local ok, can = pcall(function()
		return Social:CanSendGameInviteAsync(me)
	end)
	if ok and can then
		hud.invite.Visible = true
		hud.onInvite = require(script.Parent:WaitForChild("Together")).invite
	end
end)

local check = RunService:IsStudio() and require(script.Parent:WaitForChild("Check")).new(Hud, Meshes, hud.gui) or nil -- only for the owner, never for players

local comfort = require(script.Parent:WaitForChild("Comfort")).new({ -- the Settings panel
	Q = Quality, make = Hud.make, button = Hud.button,
	send = function(...)
		Msg:FireServer(...)
	end,
	ui = function(kind)
		hud.ui(kind)
	end,
})

-- ---------- Sound ----------
-- These files come with every Roblox install, so nothing has to be uploaded. Most other "rbxasset://sounds" files
-- have been removed from Roblox and stay silent. Swap in your own ids any time.
-- { file, volume, speed, then more speeds: played one after the other as a little tune }
local TICK, JUMP, LAND, SPLASH, BANG, RISE, OUCH = "volume_slider.ogg", "action_jump.mp3", "action_jump_land.mp3", "impact_water.mp3", "impact_explosion_03.mp3", "action_get_up.mp3", "ouch.ogg"
local SOUNDS = {
	shot = { LAND, 0.16, 2.6 }, pop = { SPLASH, 0.16, 2.3 }, boom = { BANG, 0.4, 1 }, star = { BANG, 0.26, 1.6 }, coin = { TICK, 0.5, 1.7, 2.2 }, take = { TICK, 0.6, 1.2, 1.5, 1.9 },
	bags = { TICK, 0.6, 1.5, 1.2, 1.5 }, hurt = { OUCH, 0.4, 1.1 }, slip = { JUMP, 0.4, 1.5 }, clang = { LAND, 0.4, 1.7 }, bark = { LAND, 0.35, 2.1 }, launch = { JUMP, 0.4, 1.9 }, horn = { TICK, 0.8, 0.6, 0.6 }, shout = { JUMP, 0.3, 0.7 },
	spray = { SPLASH, 0.07, 2.6 }, boing = { JUMP, 0.3, 1.25 }, zap = { BANG, 0.13, 2.7 }, suck = { JUMP, 0.35, 0.45 },
	tune = { TICK, 0.6, 1.5, 1.26, 1.5, 2, 1.68, 1.5, 1.26, 1.5 }, quack = { JUMP, 0.4, 0.9, 1.15 },
	ice = { SPLASH, 0.35, 1.6 }, roll = { LAND, 0.4, 0.6 }, beat = { LAND, 0.4, 0.75 }, crack = { LAND, 0.5, 1.1 }, kick = { JUMP, 0.6, 0.65 }, win = { TICK, 0.8, 1, 1.26, 1.5, 2 }, lose = { TICK, 0.8, 1, 0.8, 0.6 }, up = { RISE, 0.5, 1 },
}
local sounds, lastPlayed = {}, {}
local group = Instance.new("SoundGroup") -- one switch for everything
group.Name = "HordeStreet"
group.Parent = SoundService
local Music = require(script.Parent:WaitForChild("Music"))
Music.start(group)
local Taps = require(script.Parent:WaitForChild("Taps")) -- buttons and menus
Taps.start(group)
Taps.watch(hud.gui)
hud.ui, hud.watch = Taps.play, Taps.watch
Taps.watch(comfort.gui)
function hud.onSettings()
	comfort.show(true)
end
hud.front = comfort.first
Music.mode("menu")
hud.onSound = function(on)
	group.Volume = on and 1 or 0
	Music.on(on)
	Taps.on(on)
end
for k, s in SOUNDS do
	sounds[k] = {}
	for i = 3, Music.effect(k) and 0 or #s do -- your uploaded sound (Shared/Audio) replaces these. Otherwise one for each note, so a tune does not cut itself off
		local o = Instance.new("Sound")
		o.Name, o.SoundId, o.Volume, o.PlaybackSpeed = k, "rbxasset://sounds/" .. s[1], s[2], s[i]
		o.SoundGroup = group
		o.Parent = SoundService
		table.insert(sounds[k], o)
	end
end
local function play(k)
	local list, now = sounds[k], os.clock()
	if list and now - (lastPlayed[k] or 0) > 0.07 then
		lastPlayed[k] = now
		Music.play(k)
		if #list == 1 then
			list[1].PlaybackSpeed = SOUNDS[k][3] * (0.93 + math.random() * 0.14)
		end
		for i, s in list do
			if i == 1 then
				s:Play()
			else
				task.delay((i - 1) * 0.13, s.Play, s)
			end
		end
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
Quality.start(lite, bloom)
local painted
local alive = {} -- trees, balloons and the big wheel
local dressed, wantLook, tall = {}, nil, {} -- tall: shops and trees that turn see-through when you walk behind them
local function dress(n) -- builds the smooth street for a look the first time it is needed
	if wantLook == n and (dressed[n] or not Meshes.on) then
		return
	end
	wantLook = n
	if not Meshes.on then
		Street.arrange(street, Data, Models, n)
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
			tall, alive = {}, {}
			Street.strip(street, false)
			Street.arrange(street, Data, Models, n)
			Street.paint(street, Data.LOOKS[n], Models)
			for _ = 1, 3 do -- a street with holes in it is worse than a simple one, so try again
				Meshes.load(need)
				if Meshes.all(need) then
					break
				end
				task.wait(1)
			end
			if not Meshes.all(need) then
				warn("Horde Street: simple street, because " .. tostring(Meshes.why))
				return
			end
			if wantLook ~= n or dressed[n] then -- the look changed again while this one was loading
				Meshes.free(need, Street.needs(Data, wantLook))
				return
			end
			dressed[n], tall, alive = Street.dress(Data, Models, n)
			Quality.street(dressed[n])
			dressed[n].Parent = workspace
			Street.strip(street, true)
		end
	end)
end
local corner -- the place of your own between runs (CornerView)
local function shine(L) -- light and air
	Lighting.ClockTime, Lighting.Brightness = L.clock, L.bright
	Lighting.Ambient, Lighting.OutdoorAmbient = Models.hex(L.ambient), Models.hex(L.outdoor)
	haze.Color, haze.Decay = Models.hex(L.haze), Models.hex(L.haze)
	tint.TintColor = Models.hex(L.tint)
end
local function paint(lv)
	local L = Data.look(lv)
	if painted == L then
		return
	end
	painted = L
	if not (corner and corner.id) then
		shine(L)
	end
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
local function toss(m) -- for good
	for _, p in m.parts do
		p:Destroy()
	end
end
local function get(name, scale, hue, light)
	local key = name .. math.floor(scale * 20 + 0.5) .. (hue or "") .. (light and "+" or "")
	local pool = pools[key]
	while pool and #pool > 0 do
		local m = table.remove(pool)
		if m.smooth or not Meshes.has(name) then
			return m
		end
		toss(m) -- a simple one, from before the smooth one was ready
	end
	local m = Models.build(name, scale, world, hue, light)
	m.key = key
	m.colors = {}
	for i, p in m.parts do
		m.colors[i] = p.Color
	end
	return m
end
local KEEP, ALL = 4, 60 -- of each kind and size, and together. An evening with every zombie in every size would fill the memory of a phone
local function trim() -- after a run
	task.spawn(function()
		local n, all = 0, 0
		for key, pool in pools do
			local keep = min(KEEP, max(0, ALL - all))
			all += min(#pool, keep)
			while #pool > keep do
				toss(table.remove(pool))
				n += 1
				if n % 12 == 0 then
					task.wait()
				end
			end
			if #pool == 0 then
				pools[key] = nil
			end
		end
	end)
end
local function blink(m, on) -- a white flash when something is hit
	m.white = on or nil
	for i, p in m.parts do
		if m.rig and i > 2 then -- body and head are enough
			break
		end
		if m.smooth then
			p.Material = on and Enum.Material.Neon or Enum.Material.SmoothPlastic
		else
			p.Color = on and Color3.new(1, 1, 1) or m.colors[i]
		end
	end
end
local COLD = Color3.fromHex("7fd8ff")
local cubes = {}
local function chill(m, on) -- frozen zombies turn blue, inside a block of ice
	m.cold = on or nil
	if on then
		local c = table.remove(cubes)
		if not c then
			c = Instance.new("Part")
			c.Anchored, c.CanCollide, c.CanQuery, c.CanTouch, c.CastShadow = true, false, false, false, false
			c.Material, c.Color, c.Transparency = Enum.Material.SmoothPlastic, Color3.fromHex("a9e8ff"), 0.45
			c.Parent = world
		end
		c.Size = Vector3.new(3.6, 5.6, 3.2) * m.scale
		m.cube = c
	elseif m.cube then
		table.insert(moveParts, m.cube)
		table.insert(moveTo, AWAY)
		table.insert(cubes, m.cube)
		m.cube = nil
	end
	for i, p in m.parts do
		p.Color = on and COLD or m.colors[i]
	end
end
local function fade(m, on) -- a bedsheet you can see through
	m.ghost = on or nil
	for _, p in m.parts do
		p.Transparency = on and 0.72 or 0
	end
end
local function put(m)
	if m.ghost then
		fade(m, false)
	end
	if m.cold then
		chill(m, false)
	end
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
local function pose(m, base, joints)
	for i, p in m.parts do
		local j = joints and joints[m.groups[i]]
		table.insert(moveParts, p)
		table.insert(moveTo, (j and base * j or base) * m.offs[i])
	end
end
local J, chain = {}, {} -- J: joint angles for the model being drawn, filled by Animate
local function poseRig(m, base)
	local g, n = m.rig, #moveParts
	local ups, joints, rel, off = g.up, g.joint, g.rel, g.off
	for i, p in m.parts do
		local up, turn = ups[i], J[joints[i]]
		local at = (up == 0 and base or chain[up]) * rel[i]
		if turn then
			at *= turn
		end
		chain[i] = at
		moveParts[n + i], moveTo[n + i] = p, at * off[i]
	end
end

local ZOMBIE = { walker = 1, runner = 1.5, brute = 0.7, spitter = 1, bomber = 1.6, foreman = 0.7, tyreking = 0.65, lid = 0.9, mole = 1.2, coach = 1.1, frost = 0.6, ringmaster = 0.9, trench = 0.8, nurse = 1.3, dj = 0.8, gran = 1.2, cook = 0.8, frog = 1.5, sheet = 1.2, captain = 0.6, queen = 1.1, professor = 1, mayor = 0.5 }
local BOSS = { foreman = true, tyreking = true, frost = true, ringmaster = true, dj = true, captain = true, queen = true, professor = true, mayor = true }
local TIPS = {
	lid = "The bin lid stops nails from the front. Use your special move, or get behind it",
	mole = "Moles dig towards you. Keep moving, and watch for the soil",
	coach = "The coach makes the others run faster. Get that one first",
	trench = "That is not a tall man. When the coat falls, two small ones run out",
	nurse = "The nurse patches the others up. Get that one first",
	gran = "Grumpy gran is slow until she gets hurt. Then she runs, so finish her off",
	cook = "The cook throws pies at the spot where you stand. Keep moving",
	frog = "Frog suits jump at you. Step out of the circle before they land",
	sheet = "You cannot hit a bedsheet while you can see through it. Wait a moment",
	spitter = "Spitters keep their distance. Step out of the way of the slime",
	brute = "The big mover lowers his head before he charges. Step out of the line",
	bomber = "When a red circle appears, a bomber is about to blow. Get out of it",
}
local HEAVY = { walker = 1, runner = 1, spitter = 1, bomber = 1, brute = 1.3, foreman = 2.1, tyreking = 2.1, frost = 2, ringmaster = 2, trench = 1, nurse = 1, dj = 2, gran = 1, cook = 1, frog = 1, sheet = 1, captain = 2, queen = 2, professor = 2, mayor = 2.1 }
local now = 0
local focus = Vector3.zero -- where the camera looks
local count = 0 -- things on the street

local function dressed_(name, id) -- the plain zombies dress for the street they are on
	local C = Data.CLOTHES[name]
	local list = C and C[table.find(Data.LOOKS, painted) or 1]
	return list and list[id % #list + 1] or name
end
local function body(name, id, s)
	local m = get(dressed_(name, id), s * (HEAVY[name] or 1), nil, ZOMBIE[name] and not BOSS[name] and Quality.light(count) or nil)
	Quality.shade(m, BOSS[name])
	return m
end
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
		if e and (e.kind ~= name or abs(e.s - s) > 0.01 or not e.m.smooth and Meshes.has(e.m.name)) then -- also when its smooth model has just been made
			put(e.m)
			e.m, e.kind, e.s = body(name, id, s), name, s
		elseif not e then
			e = { id = id, kind = name, s = s, x = x, z = z, rot = rot, born = now, v = 0, gone = 0, bank = 0, m = body(name, id, s), hp = 100, phase = id * 1.7 }
			things[id] = e
		end
		e.tx, e.tz, e.trot, e.seen = x, z, rot, now
		if ZOMBIE[name] then
			local hp, was = a % 128, e.under
			e.ice = hp > 100 and hp < 127 -- frozen: 101 to 126 also say how much health is left
			if e.ice then
				hp = min(e.hp, (hp - 101) * 4 + 4)
			end
			e.under = hp == 127
			if e.under then
				hp = e.hp
			elseif was then -- comes up again
				e.dug = false
				if name == "mole" then
					e.born = now
				end
			end
			if name == "sheet" and e.under ~= (e.m.ghost or false) then
				fade(e.m, e.under)
			end
			if TIPS[name] and not BOSS[name] and abs(x - focus.X) < 32 and abs(z - focus.Z) < 26 then
				hud.tip(name, TIPS[name])
			end
			if hp < e.hp then
				e.flash, e.hitAt = 0.09, now
			end
			e.hp, e.dance = hp, a >= 128
		else
			if e.a ~= a then
				e.a, e.aAt = a, now
			end
		end
	end)
end)

function Quality.changed()
	for _, e in things do
		Quality.shade(e.m, BOSS[e.kind])
	end
	for _, f in dressed do
		Quality.street(f)
	end
end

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
local function plain(shape, neon)
	return Models.part({ shape, "ffffff", 0, 0, 0, 1, 1, 1, neon and { neon = true } or nil }, 1)
end
local looks = require(script.Parent:WaitForChild("LooksView")).new({ plain = plain, lite = lite, world = world, parts = moveParts, to = moveTo, away = AWAY }) -- trails, paints and pops
local function burst(x, y, z, c, n, sp, size)
	for _ = 1, (lite or Quality.level == 1) and math.ceil(n / 2) or n do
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
		p.Size = Vector3.new(0.28, 0.28, 1.9)
		p.Parent = world
	end
	p.Color = looks.nail(id)
	table.insert(nails, { p = p, x = x, z = z, a = a, t = id and 0.5 or 0.3 })
end

local beams, freeBeams = {}, {} -- straight lines that fade: water and lightning
local function streak(x1, y1, z1, x2, y2, z2, c, wide, life)
	local p = table.remove(freeBeams)
	if not p then
		if #beams > (lite and 40 or 90) then
			return
		end
		p = plain("box", true)
		p.CastShadow = false
		p.Parent = world
	end
	local from, to = Vector3.new(x1, y1, z1), Vector3.new(x2, y2, z2)
	local len = (to - from).Magnitude
	if len < 0.1 then
		table.insert(freeBeams, p)
		return
	end
	p.Color, p.Size, p.Transparency = c, Vector3.new(wide, wide, len), 0.1
	p.CFrame = CFrame.lookAt((from + to) / 2, to)
	table.insert(beams, { p = p, t = 0, life = life })
end

-- Numbers that float up from hits
local texts, freeTexts = {}, {}
local function number(x, z, n, big)
	local l = table.remove(freeTexts)
	if not l then
		if #texts > (lite and 9 or 18) then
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
	rocket = { "rocket", 0.6, CFrame.new(-0.55, -0.9, 0.85) * CFrame.Angles(0, 0, 0.35) },
	hose = { "hose", 0.5, CFrame.new(-0.62, 0.35, 0.85) * CFrame.Angles(-math.pi / 2, 0, 0) },
	tramp = { "tramp", 0.36, CFrame.new(0, -0.35, 1.1) * CFrame.Angles(math.pi / 2, 0, 0) },
	vacuum = { "vacuum", 0.34, CFrame.new(0.6, -0.4, 1.05) * CFrame.Angles(0, math.pi, 0) },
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
	w.paint = looks.paint(id)
	if w.gun then
		local at = CFrame.fromMatrix(Vector3.new(0, w.r15 and -0.15 or -0.95, -0.1), -Vector3.xAxis, -Vector3.zAxis, -Vector3.yAxis)
		local gun = stick(w.paint and "nailpale" or "nail", 0.85, hand, at)
		w.slide = nil
		for i, p in gun.parts do
			if gun.rig and gun.rig.joint[i] == "slide" then
				w.slide = { weld = p:FindFirstChildOfClass("Weld"), at = at * gun.offs[i] }
			end
		end
		table.insert(w.extras, gun)
	end
	for _, k in w.list do
		local q = CARRY[k]
		if q then
			table.insert(w.extras, stick(q[1], q[2], body, q[3]))
		end
	end
	looks.colour(w)
end
-- Other teams play on the same spot in their own game, so you do not see them, and between runs you do not see who is playing
local function withMe(player)
	return player == me or player:GetAttribute("Room") == me:GetAttribute("Room")
end
local hidden = {} -- [player] = the character that is invisible now
local function hideOthers()
	for _, player in Players:GetPlayers() do
		local c = player.Character
		local hide = c ~= nil and not withMe(player) and (hud.inRun or player:GetAttribute("Playing") == true)
		if corner.id then -- every corner is on the same spot: only the people who are in this one
			hide = c ~= nil and player:GetAttribute("Corner") ~= corner.id
		end
		if c and (hide or hidden[player] == c) then
			for _, p in c:GetDescendants() do
				if p:IsA("BasePart") or p:IsA("Decal") then
					p.LocalTransparencyModifier = hide and 1 or 0
				elseif p:IsA("BillboardGui") then
					p.Enabled = not hide
				end
			end
			local h = c:FindFirstChildOfClass("Humanoid")
			if h then
				h.DisplayDistanceType = hide and Enum.HumanoidDisplayDistanceType.None or Enum.HumanoidDisplayDistanceType.Viewer
			end
		end
		hidden[player] = hide and c or nil
	end
	for player in hidden do
		if player.Parent ~= Players then
			hidden[player] = nil
		end
	end
end
-- Hats: on everyone, also between runs. The server says who wears what
local hats = {}
local function drawHats()
	for player, w in hats do
		if player.Parent ~= Players or player.Character ~= w.char or player:GetAttribute("Hat") ~= w.k or not w.head.Parent or hidden[player] then
			for _, p in w.m.parts do
				p:Destroy()
			end
			hats[player] = nil
		end
	end
	for _, player in Players:GetPlayers() do
		local k = player:GetAttribute("Hat")
		local head = player.Character and player.Character:FindFirstChild("Head")
		if not hats[player] and not hidden[player] and head and k and k ~= "" and Models.list["hat" .. k] then
			local size = math.clamp(head.Size.X / 1.2, 0.7, 1.6)
			hats[player] = { k = k, char = player.Character, head = head, m = stick("hat" .. k, size, head, CFrame.new(0, head.Size.Y / 2, 0) * CFrame.Angles(0, math.pi, 0)) }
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
		if player and not withMe(player) then -- went to another team
			undress(w)
			worn[id] = nil
			continue
		end
		local char = player and player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local h = char and char:FindFirstChildOfClass("Humanoid")
		if not root or not h or h.PlatformStand then
			continue
		end
		if w.char ~= char or w.paint ~= looks.paint(id) then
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
		local swing = w.kickAt and (now - w.kickAt) / 0.38 or 1
		local hip = swing < 1 and (find(char, "RightUpperLeg", "RightHip") or find(char, "Torso", "Right Hip"))
		if hip then -- a big front kick
			local a = sin(min(1, swing * 1.6) * math.pi / 2) * (1 - max(0, swing - 0.55) / 0.45) * 1.7
			local look, side = root.CFrame.LookVector, root.CFrame.RightVector
			local down = (-Vector3.yAxis * cos(a) + look * sin(a)).Unit
			bend(hip, CFrame.fromMatrix(Vector3.zero, side, -down, side:Cross(-down)))
			local knee = find(char, "RightLowerLeg", "RightKnee")
			if knee then
				knee.Transform = CFrame.identity
			end
		end
		local shoulder = w.gun and (find(char, "RightUpperArm", "RightShoulder") or find(char, "Torso", "Right Shoulder"))
		if shoulder then
			local a = root.CFrame.LookVector
			local kick = max(0, 1 - (now - w.t) / 0.18) ^ 2 * 0.3 -- up at once, and softly down again
			if w.slide then -- the top of the gun jumps back with every shot
				w.slide.weld.C0 = w.slide.at * CFrame.new(0, 0, -max(0, 0.12 - (now - w.t)) * 4)
			end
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
local SOIL = Color3.fromHex("6b4a3a")
local fallen = {} -- zombies on their way down
local warns, freeWarns = {}, {}
local function near(x, z)
	local f = camera.Focus.Position
	return abs(x - f.X) < 80 and abs(z - f.Z) < 80
end

local function rootOf(player)
	local c = player and player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end
local BLOOD = { lid = Color3.fromHex("a5cf62"), mole = Color3.fromHex("a98468"), coach = Color3.fromHex("8fcf8a"), frost = Color3.fromHex("eef7ff"), ringmaster = Color3.fromHex("ffd23e"), trench = Color3.fromHex("c79a62"), nurse = Color3.fromHex("a8dcc0"), dj = Color3.fromHex("ff5fb0"), gran = Color3.fromHex("b58ad0"), cook = Color3.fromHex("fff6e6"), frog = Color3.fromHex("3fae5a"), sheet = Color3.fromHex("f4f2ff"), captain = Color3.fromHex("7fc7b8"), queen = Color3.fromHex("ffc62e"), professor = Color3.fromHex("8fe9ff"), mayor = Color3.fromHex("ffc62e"), walker = Color3.fromHex("8fd45e"), runner = Color3.fromHex("a6d957"), brute = Color3.fromHex("5f9e6a"), spitter = Color3.fromHex("c27fd0"), bomber = Color3.fromHex("f2b04a") }
local FX = {}
local safe
function FX.pop(id)
	local e = things[id]
	if e and e.m.rig and not e.away and e.kind ~= "bomber" and hud.inRun and (e.s > 1.4 or #fallen < (lite and 10 or 32)) then
		things[id] = nil
		if e.m.white then
			blink(e.m, false)
		end
		if e.m.cold then -- the ice breaks
			chill(e.m, false)
			burst(e.x, 3, e.z, COLD, 8, 22, 1.1)
		end
		table.insert(fallen, { m = e.m, x = e.x, z = e.z, rot = e.rot, t = now, style = id % Animate.FALLS, big = BOSS[e.kind], push = e.m.scale > 1.2 and 0.3 or 1, f = e.f })
	else
		e = drop(id)
	end
	if e and near(e.x, e.z) then
		if not looks.pop(e.x, 3 * e.s, e.z, e.s) then
			burst(e.x, 3 * e.s, e.z, BLOOD[e.kind] or SUN, e.s > 1.4 and 14 or 6, 15, 0.9 * e.s)
		end
		play("pop")
	end
end
function FX.act(id, what, len)
	local e = things[id]
	if e then
		e.act, e.actAt, e.actLen = what, now, len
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
		if now - wornBy(id).t > 0.03 then
			ring(x, z, 1.3, SUN, 0.07, 0.6, 0.1)
		end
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
local PARTY = { Color3.fromHex("ff5d7e"), Color3.fromHex("4bd5f0"), Color3.fromHex("ffd23e"), Color3.fromHex("9be05a"), Color3.fromHex("c98aff") }
function FX.star(x, z, r) -- a firework going off
	local c = PARTY[math.random(#PARTY)]
	ring(x, z, r, c, 0.4)
	if near(x, z) then
		burst(x, 3, z, c, r > 12 and 26 or 9, r * 3.4, r > 12 and 1.5 or 0.9)
		burst(x, 4, z, WHITE, r > 12 and 10 or 3, r * 2.4, 0.6)
		play("star")
		shake = max(shake, r > 12 and 0.8 or 0.15)
	end
end
function FX.ice(x, z, r)
	ring(x, z, r, Color3.fromHex("9fe4ff"), 0.35)
	burst(x, 1, z, Color3.fromHex("c9f1ff"), 7, 22, 1)
	if near(x, z) then
		play("ice")
	end
end
function FX.smoke(x, z)
	ring(x, z, 9, PARTY[5], 0.5, 0.1)
	burst(x, 3, z, Color3.fromHex("e9dcff"), 16, 16, 2)
	burst(x, 4, z, PARTY[1], 6, 24, 0.8)
	play("slip")
end
function FX.hype(x, z, r)
	ring(x, z, r, Color3.fromHex("ff7a3c"), 0.55, 0.1, 0.55)
	if near(x, z) then
		play("shout")
	end
end
function FX.split(x, z)
	ring(x, z, 4, Color3.fromHex("c79a62"), 0.35)
	burst(x, 3, z, Color3.fromHex("c79a62"), 12, 18, 1.3)
	if near(x, z) then
		play("slip")
	end
end
function FX.mad(x, z)
	ring(x, z, 5, RED, 0.35)
	burst(x, 5, z, RED, 9, 16, 1)
	if near(x, z) then
		play("shout")
	end
end
function FX.hop(x, z, r)
	ring(x, z, r, Color3.fromHex("9be05a"), 0.3)
	burst(x, 0.6, z, SOIL, 5, 14, 0.9)
	if near(x, z) then
		play("kick")
	end
end
local function along(x, z, a, len, c, n) -- something splashes up along a strip
	for i = 0, lite and n // 2 or n do
		local d = len * i / (lite and n // 2 or n)
		burst(x + sin(a) * d, 1, z + cos(a) * d, c, 3, 20, 1.3)
	end
end
function FX.splash(x, z, a, len)
	along(x, z, a, len, Color3.fromHex("9fe4ff"), 8)
	shake = max(shake, 0.4)
	play("ice")
end
function FX.bolt(x, z, a, len)
	along(x, z, a, len, Color3.fromHex("fff6a0"), 9)
	shake = max(shake, 0.4)
	play("star")
end
local WET, FOAM = Color3.fromHex("5cc8f5"), Color3.fromHex("e4f9ff")
function FX.water(x, z, a, len, wide)
	if not near(x, z) then
		return
	end
	local dx, dz = sin(a), cos(a)
	for i = 0, 2 do -- an arc: up a little, then down
		local d, e = len * i / 3 + 1.2 * (1 - i / 2), len * (i + 1) / 3
		local h, g = ({ 2.6, 3.1, 2.2 })[i + 1], ({ 3.1, 2.2, 0.4 })[i + 1]
		streak(x + dx * d, h, z + dz * d, x + dx * e, g, z + dz * e, WET, wide * (0.34 + i * 0.12), 0.34)
		if not lite then
			streak(x + dx * d, h + 0.3, z + dz * d, x + dx * e, g + 0.3, z + dz * e, FOAM, wide * 0.16, 0.26)
		end
	end
	burst(x + dx * len, 0.8, z + dz * len, FOAM, 3, 9, 0.8)
	burst(x + dx * len * 0.55, 2, z + dz * len * 0.55, WET, 1, 8, 0.6)
end
local BOLT = Color3.fromHex("fff27a")
function FX.chain(pts)
	local x, y, z = pts[1], 10, pts[2]
	if not near(x, z) then
		return
	end
	for i = 3, #pts - 1, 2 do
		local tx, tz = pts[i], pts[i + 1]
		local mx, mz, my = (x + tx) / 2 + math.random() * 3 - 1.5, (z + tz) / 2 + math.random() * 3 - 1.5, (y + 3) / 2 + math.random() * 1.6
		streak(x, y, z, mx, my, mz, BOLT, 0.42, 0.24)
		streak(mx, my, mz, tx, 3, tz, WHITE, 0.32, 0.2)
		if i < 12 then
			burst(tx, 3, tz, BOLT, 2, 14, 0.6)
		end
		x, y, z = tx, 3, tz
	end
	play("zap")
end
local DUST = Color3.fromHex("d9c9b0")
function FX.suck(x, z, r) -- a ring that closes
	ring(x, z, 1, DUST, 0.6, r, 0.62)
	if near(x, z) then
		for _ = 1, lite and 2 or 4 do
			local a = math.random() * TAU
			streak(x + sin(a) * r * 0.9, 1.6, z + cos(a) * r * 0.9, x + sin(a) * r * 0.4, 1.8, z + cos(a) * r * 0.4, DUST, 0.22, 0.3)
		end
	end
end
function FX.puff(x, z, r)
	ring(x, z, r, DUST, 0.45)
	burst(x, 3, z, DUST, 18, 24, 1.8)
	burst(x, 4, z, Color3.fromHex("ff8a4c"), 6, 26, 1)
	if near(x, z) then
		play("boom")
		shake = max(shake, 0.4)
	end
end
function FX.decree(x, z, r, t)
	hud.banner("Get into the green circle", 2)
	FX.warn("circle", x, z, r, 0, t, Color3.fromHex("39e06a"), true)
	play("horn")
end
local MINT = Color3.fromHex("6df0b8")
function FX.heal(x, z, fx, fz) -- a green trail from the nurse to the one who feels better
	ring(x, z, 3, MINT, 0.5, 0.2)
	burst(x, 4, z, MINT, 5, 9, 0.9)
	for i = 1, 3 do
		burst(fx + (x - fx) * i / 4, 3, fz + (z - fz) * i / 4, MINT, 1, 4, 0.7)
	end
end
local NEON = { Color3.fromHex("ff3f9f"), Color3.fromHex("ff8a1f") }
local floorAt = -9
function FX.floor(ix, iz, odd, t) -- the tiles that are about to hurt, around one player
	local T, H = Data.TILE, Data.HALF
	for i = -2, 2 do
		for k = -2, 2 do
			local x, z = (ix + i + 0.5) * T, (iz + k + 0.5) * T
			if (ix + i + iz + k + odd) % 2 == 0 and abs(x) < H and abs(z) < H then
				FX.warn("tile", x, z, T - 0.8, 0, t, NEON[odd + 1])
			end
		end
	end
	if now - floorAt > 4 then
		hud.banner("Stay off the lit tiles", 2)
	end
	floorAt = now
	play("beat")
	task.delay(t, function()
		shake = max(shake, 0.3)
		play("beat")
	end)
end
function FX.van(x, z, a, len, t)
	FX.warn("line", x, z, a, len, t, SUN)
	hud.banner("Ice cream van coming through")
	for i = 0, 2 do
		task.delay(i * 0.22, play, "horn")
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
	local who, best = nil, 8
	for _, player in Players:GetPlayers() do
		local q = withMe(player) and rootOf(player)
		local d = q and (q.Position * Vector3.new(1, 0, 1) - Vector3.new(x, 0, z)).Magnitude or 99
		if d < best then
			who, best = player, d
		end
	end
	if who then
		wornBy(who.UserId).kickAt = now
	end
	ring(x, z, r, WHITE, 0.35)
	ring(x, z, r * 0.7, SUN, 0.3)
	burst(x, 1, z, Color3.fromHex("e8d7b4"), 14, 24, 1)
	play("kick")
	shake = max(shake, 0.4)
end
function FX.dash(id, a, len) -- the skateboard. Your own device moves you, so it feels instant
	local player = Players:GetPlayerByUserId(id)
	local r = rootOf(player)
	if not r then
		return
	end
	local h = player.Character:FindFirstChildOfClass("Humanoid")
	local under = h and h.HipHeight + r.Size.Y / 2 or 3
	if under < 2.5 then -- older bodies
		under = 3
	end
	local board = stick("board", 1.5, r, CFrame.new(0, 0.1 - under, 0) * CFrame.Angles(0, math.pi, 0))
	play("roll")
	play("launch")
	local t0 = now
	task.spawn(function()
		while now - t0 < len and r.Parent and hud.inRun do
			if player == me then
				r.AssemblyLinearVelocity = Vector3.new(sin(a) * 78, 0, cos(a) * 78)
			end
			local at = r.Position
			burst(at.X, 0.5, at.Z, WHITE, 1, 8, 0.8)
			task.wait()
		end
		if player == me and r.Parent then
			r.AssemblyLinearVelocity = Vector3.zero
		end
		for _, p in board.parts do
			p:Destroy()
		end
	end)
end
function FX.fizz(x, z, r)
	ring(x, z, r, Color3.fromHex("4bd5f0"), 0.5, 0.1)
	ring(x, z, r * 0.7, WHITE, 0.4, 0.1)
	burst(x, 2, z, Color3.fromHex("c9f4ff"), 26, 34, 1.2)
	if near(x, z) then
		play("ice")
	end
end
local pots = {} -- on their way down
function FX.pot(x, z, t, r)
	FX.warn("circle", x, z, r, 0, t, SUN)
	table.insert(pots, { m = get("pot", 1), x = x, z = z, r = r, t = t, spin = math.random() * TAU })
end
local camped, roamed = false, false -- they have told you once
function FX.camp(x, z, t, r, id, all) -- somebody stood still for too long: a tyre is on its way
	FX.warn("circle", x, z, r, 0, t)
	table.insert(pots, { m = get("tyre", 1.3), x = x, z = z, r = r, t = t, spin = math.random() * TAU, tyre = true })
	if id == me.UserId then
		play("slip")
		if all then -- a whole load, for staying in one part of the street
			if not roamed then
				roamed = true
				hud.note("Go somewhere else! Stay in one place and tyres rain down on it")
			end
		elseif not camped then
			camped = true
			hud.note("Keep moving! If you stand still, they throw tyres at you")
		end
	end
end
local function drawPots(dt)
	for i = #pots, 1, -1 do
		local q = pots[i]
		q.t -= dt
		if q.t <= 0 then
			put(q.m)
			table.remove(pots, i)
			if q.tyre then
				ring(q.x, q.z, q.r, Color3.fromHex("c9c4d4"), 0.3)
				burst(q.x, 1, q.z, Color3.fromHex("8a96a3"), 8, 20, 1)
				if near(q.x, q.z) then
					play("clang")
				end
				continue
			end
			ring(q.x, q.z, q.r, Color3.fromHex("e8814f"), 0.3)
			burst(q.x, 1, q.z, Color3.fromHex("d9693f"), 5, 20, 0.9)
			burst(q.x, 1.5, q.z, Color3.fromHex("ff6fae"), 3, 16, 0.7)
			if near(q.x, q.z) then
				play("crack")
			end
		else
			pose(q.m, CFrame.new(q.x, q.t * 58, q.z) * CFrame.Angles(q.t * 5, q.spin, q.t * 3))
		end
	end
end
function FX.s(k, x, z)
	if near(x, z) then
		play(k)
		if k == "take" then
			Animate.glad = now -- the buddies hop
		end
		if k == "coin" then
			burst(x, 2, z, SUN, 4, 12, 0.6)
		elseif k == "crack" then
			burst(x, 2, z, Color3.fromHex("c98a4b"), 10, 18, 1)
		end
	end
end
local rims = { circle = {}, line = {} } -- the striped borders that are free
function FX.warn(kind, x, z, a, b, t, c, calm) -- calm: this one does not hurt
	local p = table.remove(freeWarns)
	if not p then
		p = { Instance.new("Part"), Instance.new("Part") }
		for i, q in p do
			q.Anchored, q.CanCollide, q.CanQuery, q.CanTouch, q.CastShadow = true, false, false, false, false
			q.Material, q.Color = Enum.Material.Neon, RED
			q.Transparency = i == 1 and 0.72 or 0.35
			q.Parent = world
		end
	end
	for _, q in p do
		q.Color = c or RED
	end
	local w = { p = p, kind = kind, x = x, z = z, a = a, b = b, t = 0, life = t }
	if not calm then -- black and white stripes around it: you need not see that it is red
		local shape = kind == "circle" and "circle" or "line"
		local m = table.remove(rims[shape]) or Meshes.clone(shape == "circle" and "hazard" or "hazardbox", 1)
		w.rim, w.rims = type(m) == "table" and m.parts[1] or m, rims[shape]
		if w.rim and not w.rim.Parent then
			w.rim.CastShadow, w.rim.Parent = false, world
		end
	end
	table.insert(warns, w)
end
function FX.gear(id, list)
	local w = wornBy(id)
	w.list, w.char = list, nil -- dressed again on the next step
end
function FX.twist(name, text)
	hud.banner(name)
	hud.note(`{name}: {text}`)
	play("bags")
end
local mark -- the tall light over a favour
local beam
function FX.fav(name, text)
	hud.banner(name)
	hud.note(`{name}: {text}. It pays a toolbox`)
	play("bags")
end
function FX.spot(x, z, r, t)
	FX.warn("circle", x, z, r, 0, t, SUN, true)
	mark = { x = x, z = z, on = warns[#warns] }
end
function FX.thief(id)
	mark = { id = id }
end
function FX.favEnd(won)
	if mark and mark.on then
		mark.on.life = 0
	end
	mark = nil
	hud.banner(won and "Thank you! Here is a toolbox" or "Too late")
	if won then
		play("up")
	end
end
local function drawMark()
	local e = mark and mark.id and things[mark.id]
	if not hud.inRun then
		mark = nil
	end
	if not mark or mark.id and not e then
		if beam then
			beam.CFrame = AWAY
		end
		return
	end
	if not beam then
		beam = Instance.new("Part")
		beam.Anchored, beam.CanCollide, beam.CanQuery, beam.CanTouch, beam.CastShadow = true, false, false, false, false
		beam.Shape, beam.Size = Enum.PartType.Cylinder, Vector3.new(60, 1.6, 1.6)
		beam.Material, beam.Color, beam.Transparency = Enum.Material.Neon, SUN, 0.45
		beam.Parent = world
	end
	beam.CFrame = CFrame.new(e and e.x or mark.x, 36, e and e.z or mark.z) * CFrame.Angles(0, 0, math.pi / 2)
end
-- Where this level wants you: a circle on the ground, a light above it, and an arrow at your feet when it is far away
local aim, aimParts
local function aimStep()
	local on = hud.inRun and aim
	if not aimParts then
		if not on then
			return
		end
		aimParts = {}
		for i = 1, 5 do
			local q = plain(i <= 2 and "cyl" or i == 3 and "cyl" or "box", true)
			q.CastShadow = false
			q.Transparency = i == 1 and 0.72 or i == 3 and 0.55 or 0.3
			q.Parent = world
			aimParts[i] = q
		end
	end
	local c = on and (aim.bad and RED or SUN)
	for i, q in aimParts do
		if not on then
			q.CFrame = AWAY
		else
			q.Color = c
		end
	end
	if not on then
		return
	end
	local flat = CFrame.Angles(0, 0, math.pi / 2)
	aimParts[1].Size = Vector3.new(0.1, aim.r * 2, aim.r * 2)
	aimParts[1].CFrame = CFrame.new(aim.x, 0.16, aim.z) * flat
	local d = aim.r * 2 * (aim.u or 0)
	aimParts[2].Size = Vector3.new(0.1, max(0.1, d), max(0.1, d))
	aimParts[2].CFrame = d > 0.1 and CFrame.new(aim.x, 0.2, aim.z) * flat or AWAY
	aimParts[3].Size = Vector3.new(60, 1.2, 1.2)
	local r = rootOf(me)
	local far = r and (r.Position * Vector3.new(1, 0, 1) - Vector3.new(aim.x, 0, aim.z)).Magnitude or 0
	aimParts[3].CFrame = far > aim.r and CFrame.new(aim.x, 40, aim.z) * flat or AWAY
	if r and far > aim.r + 5 then
		local at = r.Position
		local a = math.atan2(aim.x - at.X, aim.z - at.Z)
		local tip = CFrame.new(at.X, 0.5, at.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, 8 + sin(now * 6) * 0.6)
		for g = -1, 1, 2 do
			local q = aimParts[g < 0 and 4 or 5]
			q.Size = Vector3.new(0.8, 0.15, 3.2)
			q.CFrame = tip * CFrame.Angles(0, g * -0.75, 0) * CFrame.new(0, 0, -1.5)
		end
	else
		aimParts[4].CFrame, aimParts[5].CFrame = AWAY, AWAY
	end
end
function FX.lit(x, z)
	ring(x, z, 34, SUN, 0.8)
	burst(x, 8, z, SUN, 26, 30, 1.2)
	play("up")
	shake = max(shake, 0.3)
end
-- Elites and angry bosses: a coloured ring under the feet, and a name with a health bar
local leaders = {}
local function leadOff(id)
	local q = leaders[id]
	if q then
		q.ring:Destroy()
		if q.bubble then
			q.bubble:Destroy()
		end
		if q.l then
			q.l:Destroy()
		end
		leaders[id] = nil
	end
end
function FX.bubble(id, on)
	local q = leaders[id]
	if not q then
		return
	end
	if q.bubble then
		q.bubble:Destroy()
		q.bubble = nil
		local e = things[id]
		if e then
			burst(e.x, 4, e.z, Color3.fromHex("8fe3ff"), 14, 20, 1)
			play("ice")
		end
	end
	if on then
		q.bubble = plain("ball", false)
		q.bubble.Color, q.bubble.Transparency, q.bubble.CastShadow = Color3.fromHex("8fe3ff"), 0.6, false
		q.bubble.Parent = world
	end
end
local function lead(id, name, color)
	leadOff(id)
	local c = Models.hex(color)
	local q = { t = now, ring = plain("cyl", true) }
	q.ring.Color, q.ring.Transparency, q.ring.CastShadow, q.ring.CFrame = c, 0.45, false, AWAY
	q.ring.Parent = world
	if name then
		q.l = Hud.make("TextLabel", { Text = name, BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextSize = 17, TextColor3 = c, TextStrokeColor3 = Color3.fromHex("2c1a33"), TextStrokeTransparency = 0, AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(110, 20), Visible = false }, hud.labels)
		local back = Hud.make("Frame", { Position = UDim2.fromOffset(20, 21), Size = UDim2.fromOffset(70, 7), BackgroundColor3 = Color3.fromHex("2c1a33"), BorderSizePixel = 0 }, q.l)
		q.fill = Hud.make("Frame", { Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), BackgroundColor3 = c, BorderSizePixel = 0 }, back)
	end
	leaders[id] = q
end
function FX.elite(id, name, color, bubble)
	lead(id, name, color)
	if bubble then
		FX.bubble(id, true)
	end
	for _, T in Data.TRAITS do
		if T.name == name then
			hud.tip("elite" .. name, T.text)
		end
	end
end
function FX.rage(id, name)
	lead(id, nil, "e8432f")
	leaders[id].hot = true
	hud.banner(`{name} is angry!`, 2)
	play("lose")
	shake = max(shake, 0.7)
end
local function leadStep()
	for id, q in leaders do
		local e = things[id]
		if not hud.inRun or not e and now - q.t > 1.5 then
			leadOff(id)
		elseif e then
			q.t = now
			local s = e.m.scale
			local d = (q.hot and 9 or 5.4 * s) * (1 + sin(now * 5) * 0.06)
			q.ring.Size = Vector3.new(0.12, d, d)
			q.ring.CFrame = e.away and AWAY or CFrame.new(e.x, 0.22, e.z) * CFrame.Angles(0, 0, math.pi / 2)
			if q.bubble then
				q.bubble.Size = Vector3.one * s * (6.6 + sin(now * 4) * 0.2)
				q.bubble.CFrame = e.away and AWAY or CFrame.new(e.x, 3 * s, e.z)
			end
			if q.l then
				local v, seen = camera:WorldToViewportPoint(Vector3.new(e.x, 7 * s, e.z))
				q.l.Visible = seen
				q.l.Position = UDim2.fromOffset(v.X, v.Y)
				q.fill.Size = UDim2.new(math.clamp(e.hp / 100, 0, 1), -2, 1, -2)
			end
			if q.hot and (q.puff or 0) < now and not e.away then -- steam
				q.puff = now + (lite and 0.25 or 0.12)
				burst(e.x, 6.5 * s, e.z, Color3.fromHex("ffd9cf"), 1, 10, 1)
			end
		end
	end
end
-- What only happens on one street
local SEA, SPARK = Color3.fromHex("4fb8e8"), { Color3.fromHex("ff5fb0"), Color3.fromHex("ffd23e"), Color3.fromHex("4bf0e0"), Color3.fromHex("9be05a") }
function FX.surprise(k)
	hud.tip("street" .. k, Data.SURPRISES[k])
	play("bags")
end
function FX.hint(x, z, r, t) -- a circle that does not hurt you
	FX.warn("circle", x, z, r, 0, t, SEA, true)
end
function FX.geyser(x, z, r)
	ring(x, z, r, SEA, 0.6)
	streak(x, 0, z, x, 16, z, WET, 2.6, 0.7)
	streak(x, 0, z, x, 13, z, FOAM, 1.3, 0.55)
	burst(x, 12, z, FOAM, 14, 20, 1.3)
	burst(x, 1, z, WET, 10, 26, 1.2)
	shake = max(shake, 0.35)
	play("ice")
end
function FX.surf(x, z, way) -- a wave runs along the lane
	for i = 0, lite and 6 or 11 do
		task.delay(i * 0.035, function()
			local at = x + way * i * (lite and 34 or 18)
			if near(at, z) then
				streak(at, 1.6, z - 4, at, 1.6, z + 4, WET, 3.2, 0.45)
				streak(at + way * 2, 3, z - 3.6, at + way * 2, 3, z + 3.6, FOAM, 1.1, 0.4)
				burst(at, 2, z, FOAM, 3, 18, 1.2)
			end
		end)
	end
	shake = max(shake, 0.35)
	play("ice")
end
function FX.firework(x, z, r, i)
	local c = SPARK[i % #SPARK + 1]
	ring(x, z, r, c, 0.5)
	for q = 0, 7 do
		local a = q / 8 * TAU
		streak(x, 2, z, x + cos(a) * r, 6, z + sin(a) * r, c, 0.5, 0.4)
	end
	burst(x, 4, z, c, 16, 30, 1.1)
	shake = max(shake, 0.3)
	play("star")
end
function FX.thunder(x, z, r)
	local px, pz = x + math.random(-6, 6), z - 6
	for y = 30, 6, -8 do
		local nx, nz = y > 8 and x + math.random(-4, 4) or x, y > 8 and z + math.random(-3, 3) or z
		streak(px, y, pz, nx, math.max(0, y - 8), nz, Color3.fromHex("fff6a0"), 0.9, 0.28)
		px, pz = nx, nz
	end
	ring(x, z, r, Color3.fromHex("fff6a0"), 0.4)
	burst(x, 1, z, Color3.fromHex("8fd0ff"), 12, 28, 1)
	shake = max(shake, 0.5)
	play("boom")
end
function FX.petals(x, z, r, t)
	FX.warn("circle", x, z, r, 0, t, Color3.fromHex("ff9fc8"), true)
	for i = 0, math.floor(t / 0.35) do
		task.delay(i * 0.35, function()
			if hud.inRun then
				burst(x + math.random(-r, r) * 0.7, 9, z + math.random(-r, r) * 0.7, i % 2 == 0 and Color3.fromHex("ffd0e2") or Color3.fromHex("ff9fc8"), 4, 8, 1)
			end
		end)
	end
end
function FX.tinkle(x, z)
	burst(x, 5, z, SUN, 4, 12, 0.8)
end
function FX.shell(x, z)
	ring(x, z, 5, Color3.fromHex("6fc7a4"), 0.35)
	burst(x, 3, z, Color3.fromHex("6fc7a4"), 8, 16, 0.8)
	play("take")
end
-- The choices on the talent path
function FX.confetti(x, z, r)
	ring(x, z, r, PARTY[math.random(#PARTY)], 0.3, 0.2, 0.5)
	if near(x, z) then
		for i = 1, #PARTY do
			burst(x, 3, z, PARTY[i], 3, 20, 0.7)
		end
		play("slip")
	end
end
function FX.bam(x, z) -- Lucky ten
	ring(x, z, 3.4, SUN, 0.2, 0.3)
	burst(x, 4, z, SUN, 5, 18, 0.9)
	play("clang")
end
function FX.bounce(x, z, r)
	ring(x, z, r, PARTY[1], 0.35)
	ring(x, z, r * 0.7, PARTY[2], 0.3)
	play("boing")
end
function FX.disco(x, z, r)
	for i = 1, 4 do
		task.delay((i - 1) * 0.14, function()
			ring(x, z, r * (0.4 + i * 0.15), PARTY[i], 0.45, 0.2, 0.4)
		end)
	end
	play("bags")
end
function FX.again(x, z) -- the special move is about to happen a second time
	ring(x, z, 8, PARTY[5], 0.3)
	play("take")
end
local trails, guards = {}, {} -- [user id]: who leaves a trail until when, and who has a soap bubble
function FX.zoom(id, secs)
	trails[id] = { t = now + secs, at = 0 }
	play("launch")
end
function FX.sugar(id, secs)
	trails[id] = { t = now + secs, at = 0, sweet = true }
	play("up")
end
function FX.guard(id, on)
	local q, r = guards[id], rootOf(Players:GetPlayerByUserId(id))
	if q then
		q:Destroy()
		guards[id] = nil
	end
	if on then
		q = plain("ball", false)
		q.Color, q.Transparency, q.CastShadow, q.CFrame = Color3.fromHex("bfe9ff"), 0.72, false, AWAY
		q.Parent = world
		guards[id] = q
	elseif r then
		local at = r.CFrame.Position
		ring(at.X, at.Z, 7, Color3.fromHex("8fe3ff"), 0.35)
		burst(at.X, 3, at.Z, Color3.fromHex("bfe9ff"), 14, 20, 0.8)
		play("ice")
	end
end
local function perkStep()
	for id, q in trails do
		local r = rootOf(Players:GetPlayerByUserId(id))
		if not hud.inRun or now > q.t or not r then
			trails[id] = nil
		elseif now > q.at then
			q.at = now + 0.06
			local at = r.CFrame.Position
			burst(at.X, q.sweet and 2.5 or 0.6, at.Z, q.sweet and PARTY[math.random(#PARTY)] or WHITE, 2, 9, q.sweet and 0.6 or 1.1)
			if not q.sweet then
				ring(at.X, at.Z, 4, SUN, 0.16, 0.6, 0.6)
			end
		end
	end
	for id, q in guards do
		local r = rootOf(Players:GetPlayerByUserId(id))
		if not hud.inRun or not r then
			q:Destroy()
			guards[id] = nil
		else
			q.Size = Vector3.one * (7.4 + sin(now * 3) * 0.2)
			q.CFrame = CFrame.new(r.CFrame.Position)
		end
	end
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
	play("up")
end

local drawZoo = require(script.Parent:WaitForChild("Zoo"))({ -- the zombies, bosses and moves of the later levels
	FX = FX, ZOMBIE = ZOMBIE, HEAVY = HEAVY, BOSS = BOSS, TIPS = TIPS, BLOOD = BLOOD, things = things, get = get, put = put, pose = pose, ring = ring, burst = burst, streak = streak, play = play, near = near, plain = plain, hud = hud, lite = lite, world = world, rootOf = rootOf, player = me, Players = Players,
	bump = function(much)
		shake = max(shake, much)
	end,
	lastWarn = function()
		return warns[#warns]
	end,
})

local feel = require(script.Parent:WaitForChild("Feel")).new({ -- rows, hits, bosses, the last seconds, results
	FX = FX, things = things, hud = hud, make = Hud.make, icon = Hud.icon, fill = Hud.fill, TIPS = TIPS, BOSS = BOSS, play = play, burst = burst, ring = ring, near = near, plain = plain, world = world, rootOf = rootOf, player = me, lite = lite, group = group, Music = Music,
	bump = function(much)
		shake = max(shake, much)
	end,
})

-- ---------- Grocery bags ----------
local bags = nil
local BAGC = { Color3.fromHex("4bd5f0"), Color3.fromHex("ff8fc0"), Color3.fromHex("9be05a"), Color3.fromHex("c98aff") }
local guide, guideAt, guideBag -- the very first run: one thing at a time, when it matters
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
	bags = {}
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
			Hud.icon(o.icon or o.k, label, { Position = UDim2.fromOffset(6 + (j - 1) * 48, 5), Size = UDim2.fromOffset(46, 46) })
			if tag ~= "" then
				local t = Hud.make("TextLabel", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromOffset(5 + j * 48, 56), Size = UDim2.fromOffset((tag == "New" or tag == "Max" or tag == "Wow") and 36 or 18, 17), BackgroundColor3 = tag == "Max" and Color3.fromHex("c9372c") or Color3.fromHex("2c1a33"), TextColor3 = Color3.fromHex("fff8ec"), Font = Enum.Font.GothamBold, TextSize = 13, Text = tag, ZIndex = 3, BorderSizePixel = 0 }, label)
				Hud.make("UICorner", { CornerRadius = UDim.new(0, 5) }, t)
			end
		end
		local arrow = Hud.icon(q.items[1].icon or q.items[1].k, hud.labels, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(44, 44), Visible = false }, c)
		arrow:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
		bags[i] = { x = q.x, z = q.z, land = now + q.land, items = q.items, m = get("bag", 1), c = get("chute", 1, gold and "ffc62e" or ({ "4bd5f0", "ff8fc0", "9be05a", "c98aff" })[i]), disc = disc, label = label, arrow = arrow, scale = size, got = 0 }
	end
	hud.banner(guide and guide < 4 and "Walk onto the bag you want" or gold and "Golden groceries" or form and `{form}: choose its final form` or "Groceries coming down")
	hud.tip("bags", "The neighbours sent food and tools. Stand on the bag you want")
	play("bags")
end

local told = {}
function safe(what, fn, ...) -- one thing going wrong must not stop the rest of the picture
	local ok, err = pcall(fn, ...)
	if not ok and not told[what] then
		told[what] = true
		warn(`Horde Street: trouble with {what}: {err}`)
	end
end

-- ---------- Your corner ----------
corner = CornerView.new({
	hud = hud, make = Hud.make, button = Hud.button, fill = Hud.fill, play = play, burst = burst, ring = ring, pose = pose, poseRig = poseRig, J = J, rootOf = rootOf,
	send = function(...)
		Msg:FireServer(...)
	end,
	now = function()
		return now
	end,
	look = function(L) -- nil: back to the street
		L = L or painted
		if L then
			shine(L)
		end
	end,
	street = function()
		return wantLook and Street.needs(Data, wantLook) or {}
	end,
})

-- ---------- Messages from the server ----------
local ON = {}
function ON.profile(P, note)
	comfort.set(P)
	feel.profile(P)
	hud.setProfile(P, note)
	Loading.done()
	corner.profile()
end
function ON.corner(msg)
	corner.show(msg)
	safe("others", hideOthers)
end
function ON.corners(list)
	corner.list(list)
end
function ON.cornerfx(kind, a)
	corner.fx(kind, a)
end
function ON.top(list)
	hud.setTop(list)
end
function ON.offer(o)
	if hud.inRun then
		hud.setOfferUp(o)
	end
end
local function teach(m)
	guideAt = guideAt or focus
	if not hud.quiet() then
		return
	end
	if guide == 1 then
		if (focus - guideAt).Magnitude > 14 then
			guide = 2
			hud.note("That is it. Keep moving, and do not let them surround you")
		end
	elseif guide == 4 and guideBag and now - guideBag > 6 then
		guide = 5
		hud.note("Every zombie you clear fills the bar at the top. When it is full, more groceries come down")
	elseif guide == 5 and m.kills > 70 then
		guide = nil
		hud.note("You are doing great. The timer at the top shows how long is left")
	end
end
local finale -- the last moment of a won run, in slow motion: { t, r }
local endRun
function ON.start(r)
	finale = nil
	for id in things do
		drop(id)
	end
	clearBags()
	painted = painted or nil
	paint(r.look or r.level)
	comfort.show(false)
	local who = {}
	for k in Data.LEVELS[r.level] and Data.LEVELS[r.level].mix or {} do
		table.insert(who, k)
		local C = Data.CLOTHES[k]
		for _, name in C and C[table.find(Data.LOOKS, painted) or 1] or {} do
			table.insert(who, name)
		end
	end
	Meshes.first(who)
	hud.setRun(true)
	Taps.play("set")
	Music.run(r.level)
	foldChat()
	for _, player in Players:GetPlayers() do
		if withMe(player) then
			wornBy(player.UserId)
		end
	end
	guide = hud.profile and hud.profile.level == 1 and r.level == 1 and 1 or nil
	guideAt = nil
	aim = nil
	feel.start(r)
	hud.banner(r.half and "On from half way!" or Data.goalText(r.level, r.encore))
	if r.help then
		hud.note(`The neighbours lend you a hand: {r.help * 20}% more damage, {r.help * 20}% more health`)
	end
	local job = Data.LEVELS[r.level].goal
	if job == "light" then
		hud.tip("light", "Follow the arrow and stay in the circle until the lantern burns")
	elseif job == "push" then
		hud.tip("push", "The van only rolls while you walk next to it. Follow the arrow")
	elseif job == "guard" then
		hud.tip("guard", "They want the lemonade. Stay close and keep them off the stand")
	end
	hud.tip("move", UserInputService.TouchEnabled and "Drag on the left to move. Your weapons fire by themselves" or "Move with WASD or the arrow keys. Your weapons fire by themselves")
end
function ON.me(m)
	if hud.inRun then
		hud.setMe(m)
		feel.me(m)
		Music.run(nil, m.boss)
		aim = m.aim
		if guide then
			teach(m)
		end
		if m.kills > 30 and m.move then
			local M = Data.MOVES[m.move]
			hud.tip("kick", `Surrounded? {UserInputService.TouchEnabled and "Tap " .. M.short or "Press Space or Q"}. {M.text}`)
		end
	end
end
function ON.fx(list)
	if hud.inRun then
		for _, f in list do
			if FX[f[1]] then
				safe(f[1], FX[f[1]], table.unpack(f, 2, 8))
			end
		end
	end
end
function ON.bags(list, ...)
	setBags(list, ...)
	feel.bags(list)
end
function ON.pals(q)
	hud.mates.set(q)
end
function ON.crew(C)
	hud.setCrew(C)
end
function ON.doctor(list)
	if check then
		check.set(list)
	end
end
function ON.toast(s)
	hud.toast(s)
end
function ON.ui(kind) -- the answer to something you pressed: Taps.luau
	Taps.play(kind)
end
function ON.invited(q)
	hud.invited(q)
	Taps.play("open")
end
function ON.took(i, items)
	local b = bags and bags[i]
	if b then
		ring(b.x, b.z, 9, SUN, 0.4)
		burst(b.x, 3, b.z, SUN, 12, 20, 0.9)
		local names = {}
		for _, o in items do
			table.insert(names, (Data.describe(o)))
		end
		hud.banner(table.concat(names, " + ", 1, min(2, #names)) .. (#names > 2 and ` + {#names - 2} more` or ""), 0)
	end
	clearBags()
	play("take")
	feel.took(items)
	if guide and guide <= 3 then
		guide, guideBag = 4, now
		hud.note("Every bag makes you stronger. Take the same thing again and it levels up")
	end
end
function ON.team(name, text)
	task.delay(0.9, function() -- after the names of what you took
		if hud.inRun then
			hud.banner(`Team-up: {name}`)
			hud.note(`{name}: {text}`)
			play("up")
		end
	end)
end
function ON.hurt()
	hud.hurt()
	comfort.buzz("GameplayCollision")
	play("hurt")
	feel.hurt()
end
function ON.say(s)
	hud.banner(s)
end
local function sweep()
	clearBags()
	for id in things do
		drop(id)
	end
	for _, d in fallen do
		put(d.m)
	end
	table.clear(fallen)
	trim()
	for id, w in worn do
		undress(w)
		worn[id] = nil
	end
	local h = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
	if h then
		h.AutoRotate = true
	end
end
function endRun(r)
	finale = nil
	sweep()
	Taps.hush(1.4) -- the tune of the result goes first
	hud.setOver(r)
	feel.over(r)
	Music.mode("menu")
	if not Music.jingle(r.won and "win" or "lose") then
		play(r.won and "win" or "lose")
	end
end
function ON.over(r)
	if not (r.won and hud.inRun) then
		endRun(r)
		return
	end
	-- Won: a slow, close look at the last zombies falling over, and a little dance
	finale = { t = feel.won(), r = r }
	clearBags()
	hud.setOffer(nil)
	shake = max(shake, 0.6)
	hud.banner("Street saved!", 2)
	play("up")
	local h = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
	if h then
		pcall(function()
			h:PlayEmoteAsync("dance2")
		end)
	end
end
function ON.lobby()
	if finale then
		endRun(finale.r)
	end
	sweep()
	hud.lobby()
	Music.mode("menu")
end
Players.PlayerRemoving:Connect(function(player)
	local w = worn[player.UserId]
	if w then
		undress(w)
		worn[player.UserId] = nil
	end
end)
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

local function plainPose(e, m) -- the simple part-built models, when Roblox does not allow meshes
	local kind, s, at = e.kind, m.scale, CFrame.new(e.x, 0, e.z) * CFrame.Angles(0, e.rot, 0)
	if ZOMBIE[kind] then
		local step = e.gone / (1.5 * s) + e.phase -- legs go as fast as the street does
		local f, b = sin(step) * min(1, e.v / 2), sin(now * 12 + e.phase)
		local function swing(y, a)
			return CFrame.new(0, y * s, 0) * CFrame.Angles(a, 0, 0) * CFrame.new(0, -y * s, 0)
		end
		local up = min(0, ((now - e.born) / 0.6 - 1) * 6 * s) + (kind == "floaty" and e.hp > 50 and 2 * s or 0)
		pose(m, at * CFrame.new(0, up + abs(e.dance and b or cos(step) * min(1, e.v / 2)) * 0.3 * s, 0), { leg = swing(1.6, f * 0.75), leg2 = swing(1.6, -f * 0.75), arm = swing(3, e.dance and b - 1.5 or f * 0.1), arm2 = swing(3, e.dance and -b - 1.5 or -f * 0.1), body = CFrame.Angles(0.1, 0, f * 0.08) })
	else
		local f = sin(now * 26 + e.phase) * 0.6
		local wing = CFrame.new(0, 4.4, 0) * CFrame.Angles(0, 0, f) * CFrame.new(0, -4.4, 0)
		pose(m, at * Animate.thing(J, e, now), { wing = wing, wing2 = CFrame.new(0, 4.4, 0) * CFrame.Angles(0, 0, -f) * CFrame.new(0, -4.4, 0) })
	end
end

local ROLLS = { ball = 1.7, tyre = 2.2, snowball = 2.7, yarn = 2.2, cheese = 4 } -- how high the middle is
local frame = 0
local function drawThings(dt)
	frame += 1
	local k = 1 - math.exp(-14 * dt)
	local people = {}
	count = 0
	for _, player in Players:GetPlayers() do
		local r = withMe(player) and rootOf(player)
		if r then
			table.insert(people, r.Position)
		end
	end
	for _ in things do
		count += 1
	end
	local seen = Quality.eye(camera)
	local busy = count > 24 and dt < 0.025 -- the ones at the back get a new pose every second frame, and still move in every frame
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
			local step = sqrt(dx * dx + dz * dz) * k
			e.gone += step
			e.v += (min(step / max(dt, 0.001), 60) - e.v) * min(1, dt * 8)
		end
		local turn = (e.trot - e.rot + math.pi) % TAU - math.pi
		e.rot += turn * k
		e.bank += (turn * 2.2 - e.bank) * min(1, dt * 6)
		local m = e.m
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
		if (e.ice or false) ~= (m.cold or false) then
			chill(m, e.ice)
			e.still = e.ice and now or nil
		end
		if m.cube then
			table.insert(moveParts, m.cube)
			table.insert(moveTo, CFrame.new(e.x, 2.7 * m.scale, e.z) * CFrame.Angles(0.06, e.rot + 0.2, 0.05))
		end
		-- Nobody can see it: leave it under the street
		if not seen(e.x, e.z, 9 * m.scale) then
			if not e.away then
				e.away = true
				pose(m, AWAY)
			end
			continue
		end
		if not e.away and ZOMBIE[e.kind] and not BOSS[e.kind] then -- a slow phone moves the ones at the back less often
			local every = Quality.every(max(abs(e.x - focus.X), abs(e.z - focus.Z)), count)
			if every > 1 and (id + frame) % every ~= 0 then
				e.owed = (e.owed or 0) + dt
				continue
			end
		end
		e.away = nil
		local base = CFrame.new(e.x, 0, e.z) * CFrame.Angles(0, e.rot, 0)
		if ROLLS[e.kind] then
			local r = ROLLS[e.kind] * m.scale
			local hop = max(0, 1 - (now - e.born) / 0.4)
			pose(m, base * CFrame.new(0, hop * abs(sin(hop * 9)) * 2.5, 0), { roll = CFrame.new(0, r, 0) * CFrame.Angles((e.gone / r) % TAU, 0, 0) * CFrame.new(0, -r, 0) })
		elseif e.under and e.kind ~= "sheet" and (not m.smooth or e.kind ~= "mole") then
			pose(m, AWAY)
		elseif not m.smooth then
			plainPose(e, m)
		elseif ZOMBIE[e.kind] then
			local near = 99
			for _, p in people do
				near = min(near, sqrt((p.X - e.x) ^ 2 + (p.Z - e.z) ^ 2))
			end
			if not e.dug then -- soil flies when a hand comes through
				e.dug = true
				if now - e.born < 0.2 and count < 70 then
					burst(e.x, 0.4, e.z, SOIL, 4, 11, 0.8 * m.scale)
				end
			end
			table.clear(J)
			poseRig(m, base * Animate.foe(J, e, e.still or now, e.still and 0 or dt + (e.owed or 0), near, busy))
			e.owed = nil
			if e.under and e.kind ~= "sheet" and (e.soil or 0) < now then
				e.soil = now + (lite and 0.24 or 0.12)
				burst(e.x, 0.5, e.z, SOIL, 1, 9, 0.9)
			end
		else
			table.clear(J)
			local at = base * Animate.thing(J, e, now)
			if m.rig then
				poseRig(m, at)
			else
				pose(m, at)
			end
			if e.kind == "rocket" and (e.soil or 0) < now then -- sparks behind it
				e.soil = now + 0.04
				local q = at.Position
				burst(q.X, max(1, q.Y), q.Z, SUN, 1, 4, 0.5)
			end
		end
	end
	for i = #fallen, 1, -1 do
		local d = fallen[i]
		local t = now - d.t
		table.clear(J)
		local move = Animate.fall(J, d, t)
		if move then
			local slide = 5 * (1 - math.exp(-5 * t)) * d.push
			poseRig(d.m, CFrame.new(d.x - sin(d.rot) * slide, 0, d.z - cos(d.rot) * slide) * CFrame.Angles(0, d.rot, 0) * move)
			if d.big and not d.thud and t > 0.9 then
				d.thud = true
				ring(d.x, d.z, 12, WHITE, 0.4)
				burst(d.x, 1, d.z, SOIL, 16, 22, 1.4)
				play("boom")
				shake = max(shake, 0.8)
			end
		else
			put(d.m)
			table.remove(fallen, i)
		end
	end
end

local function drawStreet()
	for _, q in alive do
		local at
		if q.kind == "wheel" then
			at = q.base * CFrame.Angles(0, 0, now * 0.14) * CFrame.Angles(0, math.pi / 2, 0)
		elseif q.kind == "cabin" then -- hangs from the wheel and swings a little
			local a = q.phase + now * 0.14
			at = q.base * CFrame.new(cos(a) * 10.8, sin(a) * 10.8, 0) * CFrame.Angles(0, 0, sin(now * 1.4 + q.phase * 3) * 0.09)
		elseif q.kind == "carousel" then
			at = q.base * CFrame.Angles(0, now * 0.5, 0)
		elseif lite then
			continue
		elseif q.kind == "boat" then
			at = q.base * CFrame.Angles(sin(now * 0.9 + q.phase) * 0.03, 0, sin(now * 1.2 + q.phase) * 0.05)
		elseif q.kind == "balloons" then
			at = q.base * CFrame.Angles(sin(now * 1.1 + q.phase) * 0.09, 0, cos(now * 0.9 + q.phase) * 0.09)
		else -- trees lean with the wind; gusts come by now and then
			local gust = 0.012 + 0.02 * max(0, sin(now * 0.35 + q.base.X * 0.02))
			at = q.base * CFrame.Angles(sin(now * 1.7 + q.phase) * gust, 0, cos(now * 1.3 + q.phase) * gust)
		end
		pose(q.m, at)
	end
end

-- Every street has its own air: leaves, snow, petals, rain. A small cloud of it travels with the camera
-- colours, how many, fall speed, sideways, size
local AIR = {
	{ { "ff9a3d", "e8663d", "ffc64a" }, 26, 5, 5, Vector3.new(0.9, 0.12, 0.6) },
	{ { "ffffff", "fff3cf" }, 10, 1.5, 7, Vector3.new(0.35, 0.35, 0.35) },
	{ { "ffffff", "f6f8ff" }, 60, 8, 3, Vector3.new(0.5, 0.5, 0.5) },
	{ { "ff8fc0", "7fdcf5", "ffd766", "c9a8ff" }, 34, 6, 2, Vector3.new(0.6, 0.1, 0.4) },
	{ { "9fd8ff", "ff9adf" }, 40, 42, 4, Vector3.new(0.09, 2.2, 0.09) },
	{ { "d8f2f4", "ffffff" }, 46, 48, 9, Vector3.new(0.1, 2.4, 0.1) },
	{ { "ff9fc8", "ffd0e2", "ffffff" }, 44, 4, 6, Vector3.new(0.7, 0.1, 0.5) },
	{ { "ffb347", "ffe23e" }, 24, -4, 3, Vector3.new(0.3, 0.3, 0.3) },
	{ { "e8432f", "ffd76a", "ffffff" }, 30, 6, 3, Vector3.new(0.6, 0.1, 0.4) },
}
local air, airOf = {}, nil
local function drawAir(x, z)
	local n = table.find(Data.LOOKS, painted) or 1
	local A = AIR[n]
	if airOf ~= n then
		airOf = n
		local want = lite and A[2] // 3 or A[2]
		for i = #air, want + 1, -1 do
			air[i].p:Destroy()
			air[i] = nil
		end
		for i = 1, want do
			local q = air[i] or { p = plain("box"), x = math.random() * 110, y = math.random() * 34, z = math.random() * 90, s = math.random() * TAU }
			air[i] = q
			q.p.CastShadow, q.p.Color, q.p.Size, q.p.Transparency = false, Models.hex(A[1][i % #A[1] + 1]), A[5] * (0.7 + (i * 7 % 10) / 14), (n == 5 or n == 6) and 0.45 or 0.1
			q.p.Parent = world
		end
	end
	local wide = A[5].Y < 0.2
	for _, q in air do -- where it is follows from the time, so nothing has to be kept
		local y = (q.y - now * A[3] * (0.8 + q.s * 0.06)) % 34
		local px = (q.x + now * A[4] + sin(now * 0.8 + q.s) * (wide and 3 or 0) - x) % 110 - 55 + x
		local pz = (q.z - z) % 90 - 50 + z
		table.insert(moveParts, q.p)
		table.insert(moveTo, CFrame.new(px, y, pz) * (wide and CFrame.Angles(now * 1.6 + q.s, q.s, now * 1.1) or CFrame.Angles(0, 0, A[3] > 20 and A[4] / A[3] or 0)))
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
	for i = #beams, 1, -1 do
		local b = beams[i]
		b.t += dt
		if b.t >= b.life then
			b.p.CFrame = AWAY
			table.insert(freeBeams, b.p)
			table.remove(beams, i)
		else
			b.p.Transparency = 0.1 + 0.9 * (b.t / b.life) ^ 2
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
		local full, fill, rim = w.p[1], w.p[2], w.rim
		if rim and not w.set and w.t < w.life then -- stands still: once is enough
			w.set = true
			if w.kind == "line" then
				rim.Size, rim.CFrame = Vector3.new(8.6, 0.8, w.b + 0.6), CFrame.new(w.x, 0.3, w.z) * CFrame.Angles(0, w.a, 0) * CFrame.new(0, 0, w.b / 2)
			else
				local d = w.a * (w.kind == "circle" and 2 or 1)
				rim.Size, rim.CFrame = Vector3.new(d, 0.8, d), CFrame.new(w.x, 0.3, w.z)
			end
		end
		if w.t >= w.life then
			full.CFrame, fill.CFrame = AWAY, AWAY
			if w.rim then
				w.rim.CFrame = AWAY
				table.insert(w.rims, w.rim)
			end
			table.insert(freeWarns, w.p)
			table.remove(warns, i)
		elseif w.kind == "circle" then
			for q, p in w.p do
				local d = w.a * 2 * (q == 1 and 1 or max(0.05, u))
				p.Shape, p.Size = Enum.PartType.Cylinder, Vector3.new(0.12, d, d)
				p.CFrame = CFrame.new(w.x, 0.1 + q * 0.03, w.z) * CFrame.Angles(0, 0, math.pi / 2)
			end
		elseif w.kind == "tile" then
			for q, p in w.p do
				local d = w.a * (q == 1 and 1 or max(0.05, u))
				p.Shape, p.Size = Enum.PartType.Block, Vector3.new(d, 0.12, d)
				p.CFrame = CFrame.new(w.x, 0.1 + q * 0.03, w.z)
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
		if y > 0 then -- swings under its parachute
			base *= CFrame.new(0, 7, 0) * CFrame.Angles(sin(now * 2.3 + i * 2) * 0.16, 0, cos(now * 1.9 + i) * 0.16) * CFrame.new(0, -7, 0)
		else -- a bounce, then it hops while you stand on it
			local t = now - b.land
			base *= CFrame.new(0, abs(sin(t * 9)) * math.exp(-t * 4) * 1.6 + (b.got > 0 and abs(sin(now * 16)) * 0.35 or 0), 0) * CFrame.Angles(0, 0, sin(t * 17) * math.exp(-t * 4) * 0.2 + (b.got > 0 and sin(now * 32) * 0.05 or 0))
		end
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
			b.label.Position = UDim2.fromOffset(v.X, max(v.Y, size.Y * 0.3, hud.under(66 * b.scale.Scale))) -- never under the top bar or a message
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
local zoom = 1
RunService:BindToRenderStep("HordeStreet", Enum.RenderPriority.Camera.Value + 1, function(dt)
	Quality.frame(dt, hud.inRun)
	dt = min(dt, 0.1)
	local real = dt
	if finale then
		finale.t -= dt
		if finale.t <= 0 then
			safe("results", endRun, finale.r)
			finale = nil
		else
			dt *= feel.slow()
		end
	end
	now += dt
	camera = workspace.CurrentCamera
	if camera.ViewportSize ~= lastSize then
		lastSize = camera.ViewportSize
		hud.fit(lastSize)
		comfort.fit(lastSize)
		corner.fit(lastSize)
	end
	-- Camera: high above and a little behind, further away on an upright phone
	local r = rootOf(me)
	if r then
		local at = r.Position * Vector3.new(1, 0, 1)
		at = corner.id and corner.keep(at) or at
		focus = (at - focus).Magnitude > 60 and at or focus:Lerp(at, 1 - math.exp(-10 * dt))
	end
	shake = feel.still and 0 or max(0, shake - real * 3)
	safe("feel", feel.step, now, real, camera.ViewportSize)
	local lean, wide = feel.view()
	local jolt = Vector3.new(math.noise(now * 25, 1) * shake * 2.4, 0, math.noise(now * 25, 7) * shake * 2.4)
	local tall = camera.ViewportSize.X < camera.ViewportSize.Y
	local far = hud.inRun and (tall and 1.35 or 1) or 1.5
	zoom += ((finale and 0.62 or 1) - zoom) * min(1, dt * 9)
	far *= hud.inRun and zoom * wide or 1
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 50
	local spot = focus + jolt + (hud.inRun and lean or Vector3.zero)
	camera.CFrame = CFrame.lookAt(spot + (corner.id and corner.far(camera.ViewportSize) or Vector3.new(0, 52, 34) * far), spot + Vector3.new(0, 0, 1))
	camera.Focus = CFrame.new(spot)
	safe("things", drawThings, dt)
	if corner.id then
		safe("corner", corner.step, now, dt)
	else
		safe("street", drawStreet)
		safe("air", drawAir, spot.X, spot.Z)
		safe("walls", seeThrough, spot.X, spot.Z)
	end
	safe("bags", drawBags, dt)
	safe("effects", drawFx, dt)
	safe("looks", looks.step, now, dt, hidden, worn)
	safe("pots", drawPots, dt)
	safe("zoo", drawZoo, now, dt)
	safe("mark", drawMark)
	safe("aim", aimStep)
	safe("leaders", leadStep)
	safe("perks", perkStep)
	safe("music", Music.step, now, dt)
	safe("taps", Taps.step)
	if frame % 20 == 0 then
		safe("others", hideOthers)
		if check then
			check.show(not hud.inRun and not corner.id)
		end
		safe("hats", drawHats)
	end
	flush()
end)
