-- Draws the looks: trails behind players, painted weapons, and what a cleared zombie bursts into. What they are: Shared/Looks.luau.
-- Everything comes from pools with a fixed size. Phones get fewer bits, and with "Reduce motion" on in Roblox's settings there are very few.
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Looks = require(Shared.Looks)
local Meshes = require(Shared.Meshes)
local Models = require(Shared.Models)
local LooksView = {}
local sin, cos, TAU = math.sin, math.cos, math.pi * 2
local NAIL = Color3.fromHex("fff27a") -- nails without a paint

Models.list.nailpale = Models.list.nail -- the nail gun without its colours. LooksView.tint does the same for the simple one
local asked = false
local function pale() -- true: it can be built now. Only made when somebody needs it, and never while a frame waits for it
	if not Meshes.on or Meshes.has("nailpale") or Meshes.failed.nailpale then
		return true
	end
	if not asked then
		asked = true
		task.spawn(pcall, Meshes.load, { "nailpale" })
	end
	return Meshes.has("nailpale")
end
local hex = setmetatable({}, { __index = function(t, k)
	t[k] = Color3.fromHex(k)
	return t[k]
end })

-- Colours a nail gun made from "nailpale". m: what Models.build returns
function LooksView.tint(m, L)
	for i, p in m.parts do
		local slide = m.rig and m.rig.joint[i] == "slide"
		local dark = not m.smooth and math.max(p.Color.R, p.Color.G, p.Color.B) < 0.5
		if not dark then
			p.Color = hex[slide and L.slide or not m.rig and i % 3 == 0 and L.slide or L.body]
		end
		if L.shiny then
			p.Reflectance = 0.12
		elseif L.glow and not dark then
			p.Material = Enum.Material.Neon
		end
	end
end

-- A flat picture of a look, for the menus. u: the building blocks of Hud.luau
function LooksView.picture(u, parent, k, x, y, size)
	local L = Looks.GET[k]
	local f = u.make("Frame", { Name = "Picture", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Active = false }, parent)
	local function dot(px, py, w, h, colour, turn, round)
		local d = u.make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(px, py), Size = UDim2.fromScale(w, h), BackgroundColor3 = hex[colour], BorderSizePixel = 0, Rotation = turn or 0 }, f)
		u.make("UICorner", { CornerRadius = UDim.new(round and 0.5 or 0.2, 0) }, d)
		return d
	end
	if L.kind == "paint" then
		task.spawn(function() -- at once, or a moment later the first time
			while not pale() do
				task.wait(0.1)
			end
			local v = u.make("ViewportFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Active = false }, f)
			v.Ambient, v.LightColor, v.LightDirection = Color3.fromRGB(170, 160, 175), Color3.new(1, 1, 1), Vector3.new(-1, -1.6, -1)
			local m = Models.build("nailpale", 1, v)
			LooksView.tint(m, L)
			local cam = u.make("Camera", { FieldOfView = 30 }, v)
			cam.CFrame = CFrame.lookAt(Vector3.new(0, 0.3, 0.7) + Vector3.new(1, 0.5, 0.55).Unit * 7.6, Vector3.new(0, 0.3, 0.7))
			v.CurrentCamera = cam
		end)
		return f
	end
	local B = L.bits
	local ball = B.shape == "ball"
	if L.kind == "trail" then
		for i = 1, 6 do -- a ribbon that gets thinner
			local c = L.ribbon[math.min(#L.ribbon, 1 + (i - 1) * #L.ribbon // 6)]
			dot(0.84 - i * 0.12, 0.3 + i * 0.08, 0.3 - i * 0.02, 0.34 - i * 0.045, c, -34, true)
		end
		for i = 1, 5 do
			dot(0.9 - i * 0.15, i % 2 == 0 and 0.16 + i * 0.1 or 0.52 + i * 0.08, 0.11, ball and 0.11 or 0.07, B.colors[i % #B.colors + 1], i * 40, ball)
		end
		return f
	end
	for i = 1, 9 do
		local a, r = i * 2.4, i == 9 and 0 or 0.2 + i % 3 * 0.085
		local long = math.max(B.size[1], B.size[3]) / math.max(0.3, math.min(B.size[1], B.size[3]))
		dot(0.5 + sin(a) * r, 0.5 + cos(a) * r, 0.17, 0.17 / math.min(long, 2.2), B.colors[i % #B.colors + 1], i * 50, ball)
	end
	return f
end

-- o: plain, lite, world, parts and to (what moves this frame), away
function LooksView.new(o)
	local self = {}
	local me = Players.LocalPlayer
	local still = false
	pcall(function()
		still = GuiService.ReducedMotionEnabled == true
	end)
	local MAX = still and 16 or o.lite and 48 or 120 -- bits on the street at once, of everybody together
	self.MAX = MAX
	local live, free, made = {}, { ball = {}, box = {}, cyl = {} }, 0
	self.live = live
	local function bit(B, x, y, z, vx, vy, vz)
		if #live >= MAX then
			return
		end
		local p = table.remove(free[B.shape])
		if not p then
			if made >= MAX then -- all are made, in another shape: one of those goes
				for _, pool in free do
					local old = table.remove(pool)
					if old then
						old:Destroy()
						made -= 1
						break
					end
				end
			end
			p = o.plain(B.shape)
			p.CastShadow = false
			p.Parent = o.world
			made += 1
		end
		p.Color, p.Size = hex[B.colors[math.random(#B.colors)]], Vector3.new(B.size[1], B.size[2], B.size[3]) * (0.75 + math.random() * 0.5)
		p.Transparency, p.Material = B.clear, B.neon and Enum.Material.Neon or Enum.Material.SmoothPlastic
		table.insert(live, { p = p, B = B, x = x, y = y, z = z, vx = vx, vy = vy, vz = vz, t = B.life * (0.8 + math.random() * 0.4), a = math.random() * TAU, w = (math.random() - 0.5) * 12 * B.spin })
	end
	local function look(player, kind)
		local L = player and Looks.GET[player:GetAttribute(Looks.ATTRIBUTE[kind]) or ""]
		return L and L.kind == kind and L or nil
	end

	-- ---------- Pops: your own, for everything that bursts on your screen ----------
	function self.pop(x, y, z, size) -- false: draw the normal one
		local L = LooksView.worn
		local B = L and L.bits
		if not B then
			return false
		end
		local n = math.ceil(B.n * (size > 1.4 and 2 or 1) * (o.lite and 0.5 or 1))
		for _ = 1, n do
			local a, v = math.random() * TAU, B.speed * (0.4 + math.random() * 0.8)
			bit(B, x, y, z, sin(a) * v, B.up * (0.6 + math.random() * 0.7), cos(a) * v)
		end
		return true
	end

	-- ---------- Paints ----------
	function self.paint(id) -- the paint of this player, or nil
		local L = look(Players:GetPlayerByUserId(id), "paint")
		return L and pale() and L.k or nil -- until the model is there: the normal one
	end
	function self.nail(id)
		local L = id and look(Players:GetPlayerByUserId(id), "paint")
		return L and hex[L.nail] or NAIL
	end
	function self.colour(w) -- after the weapons are on. w.gun: the first one in w.extras is the nail gun
		local L = w.paint and Looks.GET[w.paint]
		if not L then
			return
		end
		for i, m in w.extras do
			if w.gun and i == 1 then
				LooksView.tint(m, L)
			else
				for _, p in m.parts do
					p.Color = m.smooth and hex[L.tint] or p.Color:Lerp(hex[L.tint], 0.5)
				end
			end
		end
	end
	local hueAt = 0
	local function glow(now, worn) -- the neon sign changes colour, four times a second
		if now - hueAt < 0.25 then
			return
		end
		hueAt = now
		for _, w in worn do
			local L = w.gun and w.paint and Looks.GET[w.paint]
			if L and L.hues and w.extras[1] then
				local c = hex[L.hues[math.floor(now * 2) % #L.hues + 1]]
				for i, p in w.extras[1].parts do
					if not (w.extras[1].rig and w.extras[1].rig.joint[i] == "slide") then
						p.Color = c
					end
				end
			end
		end
	end

	-- ---------- Trails: one flat ribbon for each player, close to the ground, and a few bits ----------
	local ribbons = {} -- [player] = { k, char, root, trail, a, b, at }
	self.ribbons = ribbons
	local function cut(player)
		for _, q in { "trail", "a", "b" } do
			ribbons[player][q]:Destroy()
		end
		ribbons[player] = nil
	end
	local function tie(player, L, char, root)
		local e = { k = L.k, L = L, char = char, root = root, at = root.CFrame.Position }
		for q, side in { a = -0.75, b = 0.75 } do
			local at = Instance.new("Attachment")
			at.Name, at.CFrame = "Look", CFrame.new(side, -2.7, 0.4)
			at.Parent = root
			e[q] = at
		end
		local t = Instance.new("Trail")
		local keys = {}
		for i, c in L.ribbon do
			keys[i] = ColorSequenceKeypoint.new((i - 1) / (#L.ribbon - 1), hex[c])
		end
		t.Name, t.Color, t.Lifetime, t.MinLength = "Look", ColorSequence.new(keys), 0.55, 0.3
		t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
		t.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.2) })
		t.LightEmission, t.LightInfluence, t.FaceCamera = L.glow and 0.8 or 0.1, L.glow and 0 or 1, false
		t.Attachment0, t.Attachment1 = e.a, e.b
		t.Parent = root
		e.trail = t
		ribbons[player] = e
	end
	local function trails(hidden)
		for player, e in ribbons do
			local L = look(player, "trail")
			if player.Parent ~= Players or player.Character ~= e.char or not e.root.Parent or hidden[player] or not L or L.k ~= e.k then
				cut(player)
			end
		end
		for _, player in Players:GetPlayers() do
			if not ribbons[player] and not hidden[player] then
				local L, char = look(player, "trail"), player.Character
				local root = L and char and char:FindFirstChild("HumanoidRootPart")
				if root then
					tie(player, L, char, root)
				end
			end
		end
	end

	local wait_ = 0
	function self.step(now, dt, hidden, worn)
		wait_ -= dt
		if wait_ <= 0 then
			wait_ = 0.3
			trails(hidden)
		end
		glow(now, worn)
		for player, e in ribbons do
			if e.root.Parent and not still and (player == me or not o.lite) then
				local at = e.root.CFrame.Position
				local far = (at - e.at).Magnitude
				if far > 30 then -- put somewhere else: nothing in between
					e.at = at
				elseif far > e.L.bits.every then
					local B = e.L.bits
					e.at = at
					bit(B, at.X + math.random() - 0.5, 0.5, at.Z + math.random() - 0.5, (math.random() - 0.5) * 5, B.up * (0.6 + math.random() * 0.7), (math.random() - 0.5) * 5)
				end
			end
		end
		for i = #live, 1, -1 do
			local b = live[i]
			b.t -= dt
			b.vy -= b.B.fall * dt
			b.x += b.vx * dt
			b.z += b.vz * dt
			b.y += b.vy * dt
			if b.y < 0.25 then -- it lies on the street
				b.y, b.vx, b.vz, b.w = 0.25, 0, 0, 0
			end
			b.a += b.w * dt
			table.insert(o.parts, b.p)
			if b.t <= 0 then
				table.insert(o.to, o.away)
				table.insert(free[b.B.shape], b.p)
				live[i] = live[#live]
				live[#live] = nil
			else
				table.insert(o.to, CFrame.new(b.x, b.y, b.z) * (b.B.spin > 0 and CFrame.Angles(b.w ~= 0 and sin(b.a) * 0.9 or 0, b.a, 0) or CFrame.identity))
			end
		end
	end
	return self
end

return LooksView
