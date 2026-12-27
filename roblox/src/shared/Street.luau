-- Builds the street. The place file already holds the result, so you can move things around in Studio by hand.
-- Parts named road, line, walk, lawn and leaf change colour with the level.
local Street = {}

-- Shops around the outside: x, z, turn
function Street.edges(Data)
	local out, H = {}, Data.HALF
	for _, x in { -108, -78, -48, 48, 78, 108 } do
		table.insert(out, { x, -H - 12, 0 })
	end
	for _, z in { -78, -48, 48, 78 } do
		table.insert(out, { -H - 12, z, math.pi / 2 })
		table.insert(out, { H + 12, z, -math.pi / 2 })
	end
	return out
end

function Street.build(Data, Models)
	local root = Instance.new("Model")
	root.Name = "Street"
	local rng = Random.new(7)
	local H = Data.HALF
	local hex = Models.hex

	local function part(parent, name, c, x, y, z, sx, sy, sz, o)
		o = o or {}
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.Color = name, true, hex(c)
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Material = o.mat or Enum.Material.SmoothPlastic
		p.CanCollide = o.solid or false
		p.CastShadow = o.shadow ~= false
		p.Transparency = o.clear or 0
		p.Size = Vector3.new(sx, sy, sz)
		local cf = CFrame.new(x, y, z) * CFrame.Angles(0, o.ry or 0, 0) * CFrame.Angles(o.rx or 0, 0, o.rz or 0)
		if o.shape == "cyl" then
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(sy, sx, sz)
			cf *= CFrame.Angles(0, 0, math.pi / 2)
		elseif o.shape == "wedge" then
			p.Shape = Enum.PartType.Wedge
		elseif o.shape == "ball" then
			local m = Instance.new("SpecialMesh")
			m.MeshType = Enum.MeshType.Sphere
			m.Parent = p
		end
		p.CFrame = cf
		p.Parent = parent
		return p
	end
	local function group(name)
		local m = Instance.new("Model")
		m.Name = name
		m.Parent = root
		return m
	end

	-- Ground: pavement everywhere, two roads crossing, grass in the corners
	local ground = group("Ground")
	part(ground, "walk", "e0a584", 0, -2, 0, 420, 4, 420, { solid = true, shadow = false })
	local W = 20
	part(ground, "road", "6d5a72", 0, 0, 0, W * 2, 0.06, 420, { shadow = false, mat = Enum.Material.Asphalt })
	part(ground, "road", "6d5a72", 0, 0, 0, 420, 0.05, W * 2, { shadow = false, mat = Enum.Material.Asphalt })
	for i = -10, 10 do
		if math.abs(i) > 3 then
			part(ground, "line", "ffe2a8", 0, 0.03, i * 10, 0.8, 0.06, 5, { shadow = false })
			part(ground, "line", "ffe2a8", i * 10, 0.03, 0, 5, 0.06, 0.8, { shadow = false })
		end
	end
	for _, s in { -1, 1 } do
		for i = -4, 4 do -- crossings
			part(ground, "line", "ffe2a8", i * 4.4, 0.035, s * 25.5, 2.5, 0.06, 7.4, { shadow = false })
			part(ground, "line", "ffe2a8", s * 25.5, 0.035, i * 4.4, 7.4, 0.06, 2.5, { shadow = false })
		end
		for _, q in { -1, 1 } do
			part(ground, "lawn", "c9864f", s * 120.5, 0, q * 120.5, 179, 0.08, 179, { shadow = false })
		end
	end
	for _, d in { { 13, -9 }, { -17, 6 }, { 60, -8 }, { -52, 12 }, { 9, 74 }, { -12, -84 } } do
		part(ground, "cover", "3f3548", d[1], 0.04, d[2], 5, 0.06, 5, { shape = "cyl", shadow = false })
	end

	-- Cars. Data.CARS also tells zombies where they are
	for i, c in Data.CARS do
		local car = group("Car")
		car:SetAttribute("i", i)
		local base = CFrame.new(c.x, 0, c.z) * CFrame.Angles(0, c.a, 0)
		local function bit(col, x, y, z, sx, sy, sz, o)
			local p = part(car, "car", col, 0, 0, 0, sx, sy, sz, o)
			p.CFrame = base * CFrame.new(x, y, z) * p.CFrame.Rotation
		end
		bit(c.c, 0, 1.75, 0, 6.2, 1.7, 13, { solid = true })
		bit(c.c, 0, 1.75, 6.5, 6.2, 1.7, 1.8, { shape = "ball" })
		bit(c.c, 0, 1.75, -6.5, 6.2, 1.7, 1.8, { shape = "ball" })
		bit("2c3a4a", 0, 3.3, -0.6, 5.2, 1.6, 6.4, { solid = true })
		bit(c.c, 0, 4.2, -0.6, 5.3, 0.4, 5.6)
		bit("2c3a4a", 0, 3.3, 3.4, 5.2, 1.6, 1.8, { shape = "wedge", ry = math.pi })
		bit("fff3c4", 2, 1.95, 7.1, 1.1, 0.8, 0.7, { shape = "ball", mat = Enum.Material.Neon })
		bit("fff3c4", -2, 1.95, 7.1, 1.1, 0.8, 0.7, { shape = "ball", mat = Enum.Material.Neon })
		bit("ff5a4a", 2.1, 1.95, -7.2, 1.2, 0.6, 0.5)
		bit("ff5a4a", -2.1, 1.95, -7.2, 1.2, 0.6, 0.5)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				bit("241d2c", sx * 2.9, 1.15, sz * 4.1, 2.3, 0.9, 2.3, { shape = "cyl", rz = math.pi / 2 })
				bit("c9c4d4", sx * 3.1, 1.15, sz * 4.1, 1.2, 0.9, 1.2, { shape = "cyl", rz = math.pi / 2 })
			end
		end
	end

	-- Trees
	for i, t in Data.TREES do
		local tree, k = group("Tree"), 1
		tree:SetAttribute("i", i)
		part(tree, "trunk", "8a5a3a", t[1], 4 * k, t[2], 1.7, 8 * k, 1.7, { shape = "cyl", solid = true })
		part(tree, "leaf", "ff9a3d", t[1], 10.5 * k, t[2], 10 * k, 7.5 * k, 10 * k, { shape = "ball" })
		part(tree, "leaf", "ff9a3d", t[1] + 2.6 * k, 9 * k, t[2] + 1.8 * k, 6.5 * k, 5 * k, 6.5 * k, { shape = "ball" })
		part(tree, "leaf", "ff9a3d", t[1] - 2.8 * k, 9.4 * k, t[2] + 0.8 * k, 6.2 * k, 5 * k, 6.2 * k, { shape = "ball" })
		part(tree, "leaf", "ff9a3d", t[1] + 0.4 * k, 13 * k, t[2] - 0.6 * k, 6 * k, 5 * k, 6 * k, { shape = "ball" })
	end

	-- Buildings on three sides. The side nearest the camera stays low, so you can always see yourself
	local walls = { "e8795a", "f0b45c", "6fb6a8", "c98ac0", "7f93d6", "e6c9a0", "d96a7a", "8fbf7a" }
	local signs = { "PIZZA", "BOOKS", "TOYS", "DINER", "MARKET", "MUSIC", "BAKERY", "ARCADE", "FLOWERS", "LAUNDRY" }
	local count = 0
	local function building(x, z, w, d, turn, tall)
		count += 1
		local b, h = group("Building"), tall or rng:NextInteger(2, 3) * 9
		local base = CFrame.new(x, 0, z) * CFrame.Angles(0, turn, 0)
		local col = walls[count % #walls + 1]
		local function bit(c, bx, y, bz, sx, sy, sz, o)
			local p = part(b, "wall", c, 0, 0, 0, sx, sy, sz, o)
			p.CFrame = base * CFrame.new(bx, y, bz) * p.CFrame.Rotation
			return p
		end
		bit(col, 0, h / 2, 0, w, h, d, { solid = true })
		bit("fff0dc", 0, h + 0.6, 0, w + 1.4, 1.2, d + 1.4)
		bit("fff0dc", 0, 10.2, d / 2 + 0.2, w, 0.7, 0.8)
		bit("33283c", 0, 4, d / 2 + 0.1, w - 5, 6.4, 0.5) -- shop window
		bit("ffd98a", 0, 4, d / 2 + 0.2, w - 6, 5.4, 0.5, { mat = Enum.Material.Neon, clear = 0.25 })
		bit("6b3f2a", w / 2 - 5.5, 3.4, d / 2 + 0.4, 3.6, 6.8, 0.5)
		local n = math.floor((w - 2) / 3)
		for i = 1, n do -- striped awning
			bit(i % 2 == 0 and "fff8ec" or "e8432f", (i - (n + 1) / 2) * 3, 8.2, d / 2 + 2, 3, 1.8, 3.8, { shape = "wedge", ry = math.pi })
		end
		local sign = bit("2c1a33", 0, 11.8, d / 2 + 0.5, math.min(w - 4, 16), 2.8, 0.7)
		local g = Instance.new("SurfaceGui")
		g.Face, g.SizingMode, g.PixelsPerStud = Enum.NormalId.Back, Enum.SurfaceGuiSizingMode.PixelsPerStud, 20
		local tx = Instance.new("TextLabel")
		tx.Size, tx.BackgroundTransparency, tx.Text = UDim2.fromScale(1, 1), 1, signs[count % #signs + 1]
		tx.TextColor3, tx.TextScaled, tx.FontFace = hex("ffd23e"), true, Font.fromEnum(Enum.Font.FredokaOne)
		tx.Parent = g
		g.Parent = sign
		for y = 16.5, h - 4, 9 do
			local m = math.floor(w / 7)
			for i = 1, m do
				local lit = rng:NextNumber() < 0.45
				local wx = (i - (m + 1) / 2) * 6.6
				bit("fff0dc", wx, y, d / 2 + 0.1, 4, 5.2, 0.4)
				bit(lit and "ffe08a" or "4a5f7a", wx, y, d / 2 + 0.25, 3.2, 4.4, 0.4, lit and { mat = Enum.Material.Neon } or nil)
			end
		end
		if count % 2 == 0 then -- water tank
			bit("8a5a3a", w / 5, h + 5, 0, 6, 6, 6, { shape = "cyl" })
			bit("6b3f2a", w / 5, h + 8.6, 0, 6.6, 1.2, 6.6, { shape = "cyl" })
		else
			bit("b9b3c4", -w / 5, h + 2.4, 0, 6, 3, 5)
		end
		return b
	end
	for _, q in Street.edges(Data) do
		building(q[1], q[2], 27, 20, q[3])
	end
	for i, q in Data.SHOPS do
		local b = building(q[1], q[2] - 1, 27, 19, 0, 14)
		b.Name = "Shop"
		b:SetAttribute("i", i)
	end
	for i, q in Data.POTS do
		local pot = group("Pot")
		pot:SetAttribute("i", i)
		part(pot, "pot", "b5563c", q[1], 1, q[2], 7, 2, 3.4, { solid = true })
		part(pot, "leaf", "ff9a3d", q[1], 2.6, q[2], 6.6, 2.6, 3.4, { shape = "ball" })
	end
	for i, q in Data.BENCHES do
		local bench = group("Bench")
		bench:SetAttribute("i", i)
		part(bench, "bench", "b86a42", q[1], 1.4, q[2], 5.6, 0.4, 1.6, { ry = q[3] })
	end

	-- Road ends: a bus and barriers
	local function block(x, z, turn, c)
		local b = group("Roadblock")
		local base = CFrame.new(x, 0, z) * CFrame.Angles(0, turn, 0)
		local function bit(col, bx, y, bz, sx, sy, sz, o)
			local p = part(b, "bus", col, 0, 0, 0, sx, sy, sz, o)
			p.CFrame = base * CFrame.new(bx, y, bz) * p.CFrame.Rotation
		end
		bit(c, 0, 5.4, -8, 36, 8, 8.5, { solid = true })
		bit("fff0dc", 0, 9.8, -8, 35, 0.8, 7.5)
		bit("2c3a4a", 0, 6.8, -3.7, 33, 3, 0.4)
		for i = -4, 4 do
			bit(c, i * 4, 6.8, -3.6, 0.5, 3, 0.5)
		end
		for _, q in { -12, 12 } do
			bit("241d2c", q, 1.8, -4, 3.6, 1.2, 3.6, { shape = "cyl", rx = math.pi / 2 })
			bit("c9c4d4", q, 1.8, -3.8, 1.8, 1.2, 1.8, { shape = "cyl", rx = math.pi / 2 })
		end
		for i = -2, 2 do
			bit("fff8ec", i * 10, 2.6, 0, 8.5, 1.5, 0.6)
			for j = -1, 1 do
				bit("e8432f", i * 10 + j * 2.8, 2.6, 0.1, 1.3, 1.5, 0.6)
			end
			bit("6b3f2a", i * 10 - 3.6, 1.3, 0, 0.5, 2.6, 1.6)
			bit("6b3f2a", i * 10 + 3.6, 1.3, 0, 0.5, 2.6, 1.6)
		end
	end
	block(0, -H - 1, 0, "ffb32e")
	block(-H - 1, 0, math.pi / 2, "4f8fd6")
	block(H + 1, 0, -math.pi / 2, "5fae6a")
	-- Near side: hedge and lamps
	local near = group("Hedge")
	for i = -10, 10 do
		part(near, "leaf", "ff9a3d", i * 10, 1.6, H + 4, 11, 4, 4.5, { shape = "ball" })
	end
	for _, q in Data.LAMPS do
		local l, x, z = group("Lamp"), q[1], q[2]
		part(l, "pole", "4b3b57", x, 5, z, 0.6, 10, 0.6, { shape = "cyl" })
		local bulb = part(l, "bulb", "ffe9a3", x + math.cos(q[3]) * 2.6, 9.3, z, 1.4, 1.4, 1.4, { shape = "ball", mat = Enum.Material.Neon })
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = hex("ffdf9a"), 30, 0.7
		light.Parent = bulb
	end

	-- Invisible walls keep players on the street
	for _, w in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
		local p = part(root, "Edge", "ffffff", w[1] * (H + 1), 15, w[2] * (H + 1), w[1] ~= 0 and 2 or H * 2 + 4, 30, w[2] ~= 0 and 2 or H * 2 + 4, { solid = true, clear = 1, shadow = false })
		p.CanQuery = false
	end
	local spawn = Instance.new("SpawnLocation")
	spawn.Name, spawn.Anchored, spawn.Size, spawn.CFrame = "Spawn", true, Vector3.new(12, 0.2, 12), CFrame.new(0, -0.05, 0)
	spawn.Transparency, spawn.CanCollide, spawn.Neutral, spawn.Duration = 1, false, true, 0
	spawn.Parent = root
	return root
end

-- Moves the part version of the street to the plan of a look. Call it only while the street is not stripped
local first = {} -- [part] = where it was in the place file
local AWAY = CFrame.new(0, -150, 0)
function Street.arrange(root, Data, Models, n)
	local M, A = Data.MAPS[n], Data.MAPS[1]
	local function move(p, delta)
		first[p] = first[p] or p.CFrame
		p.CFrame = delta and delta * first[p] or AWAY
	end
	local function flat(q, turn)
		return q and CFrame.new(q.x or q[1], 0, q.z or q[2]) * CFrame.Angles(0, turn and (q.a or q[3]) or 0, 0)
	end
	local LIST = { Car = "cars", Tree = "trees", Shop = "shops", Pot = "pots", Bench = "benches" }
	for _, g in root:GetChildren() do
		local list, i = LIST[g.Name], g:GetAttribute("i")
		if list and i then
			local turn = g.Name == "Car" or g.Name == "Bench"
			local from, to = flat(A[list][i], turn), flat(M[list][i], turn)
			for _, p in g:GetDescendants() do
				if p:IsA("BasePart") then
					move(p, from and to and to * from:Inverse())
				end
			end
		end
	end
	local ground = root:FindFirstChild("Ground")
	for _, p in ground and ground:GetChildren() or {} do -- walking streets have no lines, and the road stops there
		if p.Name == "line" then
			local x = (first[p] or p.CFrame).Position.X
			local z = (first[p] or p.CFrame).Position.Z
			local shut = math.abs(z) < 20 and (x > 20 and M.shut.e or x < -20 and M.shut.w)
			move(p, not shut and CFrame.identity or nil)
		elseif p.Name == "road" and p.Size.X > 100 then
			local side = M.shut.e and M.shut.w and 0 or M.shut.e and -190 or M.shut.w and 190 or 0
			move(p, (not (M.shut.e and M.shut.w)) and CFrame.new(side, 0, 0) or nil)
		end
	end
	local old = root:FindFirstChild("Things")
	if old then
		old:Destroy()
	end
	local things = Instance.new("Model")
	things.Name = "Things"
	for _, q in M.things do
		local base = CFrame.new(q[2], 0, q[3]) * CFrame.Angles(0, q[4], 0)
		local r, long = Data.SIZE[q[1]], q[1] == "boat" or q[1] == "container"
		local wall = Instance.new("Part") -- what players bump into
		wall.Name, wall.Anchored, wall.CanCollide, wall.Transparency, wall.CastShadow = "wall", true, true, 1, false
		if long then
			wall.Size = Vector3.new(r * 1.7, 9, 13)
			wall.CFrame = base * CFrame.new(0, 4.5, 0)
		else
			wall.Shape = Enum.PartType.Cylinder
			wall.Size = Vector3.new(9, r * 1.9, r * 1.9)
			wall.CFrame = base * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, 0, math.pi / 2)
		end
		wall.Parent = things
		local m = Models.build(q[1], 1, nil, q[5])
		for i, p in m.parts do
			p.CFrame = base * m.offs[i]
			p.CanCollide = false
			p.Name = "thing"
			p.Parent = things
		end
	end
	things.Parent = root
end

-- Recolours the street for a level
function Street.paint(root, look, Models)
	for _, p in root:GetDescendants() do
		local c = p:IsA("BasePart") and (p.Name == "road" or p.Name == "line" or p.Name == "walk" or p.Name == "lawn" or p.Name == "leaf") and look[p.Name]
		if c then
			p.Color = Models.hex(c)
		end
	end
end

-- ---------- The smooth street ----------
-- Which models one look needs
function Street.needs(Data, n)
	local L, set, out = Data.LOOKS[n], {}, {}
	local function add(k)
		if not set[k] then
			set[k] = true
			table.insert(out, k)
		end
	end
	add("road" .. n) add("pave" .. n) add("yard" .. n)
	for _, k in L.shops do add(k) end
	add(L.mark) add(L.bench) add("lamp") add("hydrant") add("bus") add("van") add("barrier") add("tower")
	add(L.tree == "tree" and "tree/" .. L.leaf or L.tree)
	add(L.pot == "planter" and "planter/" .. L.leaf or L.pot)
	add("planter/" .. L.leaf)
	for _, c in Data.MAPS[n].cars do add("car/" .. c.c) end
	for _, q in Data.MAPS[n].things do add(q[5] and q[1] .. "/" .. q[5] or q[1]) end
	if L.bulbs then add("bulbs") end
	if L.wheel then add("wheel") for _, c in { "e35d4a", "f3c14b", "4e9bb8" } do add("cabin/" .. c) end end
	return out
end

-- Dresses the street in one look. Returns a folder, the tall things in it, and the things that move; the models must be loaded
function Street.dress(Data, Models, n)
	local L, M, H, f = Data.LOOKS[n], Data.MAPS[n], Data.HALF, Instance.new("Folder")
	f.Name = L.name
	local tall, alive = {}, {}
	local function put(name, x, z, ry, s, tint, y, shadow)
		local m = Models.build(name, s or 1, nil, tint)
		local base = CFrame.new(x, y or 0, z) * CFrame.Angles(0, ry or 0, 0)
		for i, p in m.parts do
			p.CFrame = base * m.offs[i]
			p.CastShadow = shadow ~= false
			p.Parent = f
		end
		return m, base
	end
	put("road" .. n, 0, 0, 0, 1, nil, 0, false)
	for i = 0, 3 do
		put("pave" .. n, 0, 0, i * math.pi / 2, 1, nil, 0, false)
		put("yard" .. n, 0, 0, i * math.pi / 2, 1, nil, 0, false)
	end
	for i, q in M.shops do
		local m = put(i == 2 and L.mark or L.shops[i % 3 + 1], q[1], q[2], 0, 1)
		table.insert(tall, { x = q[1], z = q[2], w = 15, d = 24, parts = m.parts })
	end
	for i, q in Street.edges(Data) do
		put(L.shops[i % 3 + 1], q[1], q[2], q[3], 1)
	end
	for _, c in M.cars do
		put("car", c.x, c.z, c.a, 1, c.c)
	end
	for _, q in M.things do
		local m, base = put(q[1], q[2], q[3], q[4], 1, q[5])
		if q[1] == "carousel" or q[1] == "boat" and n == 6 then
			table.insert(alive, { kind = q[1], m = m, base = base, phase = q[2] })
		end
		table.insert(tall, { x = q[2], z = q[3], w = Data.SIZE[q[1]] + 3, d = Data.SIZE[q[1]] + 9, parts = m.parts })
	end
	for i, t in M.trees do
		local m, base = put(L.tree, t[1], t[2], i * 1.7, 0.9 + (i * 37 % 10) / 28, L.tree == "tree" and L.leaf or nil)
		table.insert(alive, { kind = "tree", m = m, base = base, phase = i * 1.3 })
		table.insert(tall, { x = t[1], z = t[2], w = 6, d = 11, parts = m.parts })
	end
	for _, q in M.benches do
		local m, base = put(L.bench, q[1], q[2], L.bench == "bench" and q[3] or q[1])
		if L.bench == "balloons" then
			table.insert(alive, { kind = "balloons", m = m, base = base, phase = q[1] })
		end
	end
	for _, q in M.pots do
		local m, base = put(L.pot, q[1], q[2], 0, 1, L.pot == "planter" and L.leaf or nil)
		if L.pot == "balloons" then
			table.insert(alive, { kind = "balloons", m = m, base = base, phase = q[1] })
		end
	end
	for _, q in Data.HYDRANTS do
		put("hydrant", q[1], q[2])
	end
	for _, q in Data.LAMPS do
		put("lamp", q[1], q[2], q[3])
		local glow = Instance.new("Part")
		glow.Anchored, glow.CanCollide, glow.CanQuery, glow.Transparency, glow.Size = true, false, false, 1, Vector3.one
		glow.CFrame = CFrame.new(q[1] + math.cos(q[3]) * 2.6, 8.8, q[2])
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = Models.hex(n == 4 and "ff9adf" or n == 5 and "4bf0e0" or "ffcf8a"), 30, (n == 4 or n == 5) and 1.6 or 0.6
		light.Parent = glow
		glow.Parent = f
	end
	-- Road ends, and a low hedge on the side nearest the camera
	put("bus", 0, -H - 8, 0) put("van", -H - 7, 4, math.pi / 2) put("van", H + 7, -4, -math.pi / 2)
	for i = -2, 2 do
		put("barrier", i * 8, -H, 0) put("barrier", -H, i * 8, math.pi / 2) put("barrier", H, i * 8, math.pi / 2)
	end
	for i = -11, 11 do
		put("planter", i * 9.4, H + 4, 0, 1.15, L.leaf)
	end
	put("tower", -92, -H - 34) put("tower", 60, -H - 36)
	if L.bulbs then
		for _, q in { -1, 1 } do
			put("bulbs", 0, q * 31, 0, 1.06, nil, 0, false) put("bulbs", q * 31, 0, math.pi / 2, 1.06, nil, 0, false)
		end
	end
	if L.wheel then
		local x, z = M.shops[2][1], M.shops[2][2]
		table.insert(alive, { kind = "wheel", m = put("wheel", x, z, math.pi / 2, 1, nil, 15.2), base = CFrame.new(x, 15.2, z) })
		for i = 0, 7 do
			local a = i * math.pi / 4
			local m = put("cabin", x + math.cos(a) * 10.8, z, 0, 0.95, ({ "e35d4a", "f3c14b", "4e9bb8" })[i % 3 + 1], 15.2 + math.sin(a) * 10.8)
			table.insert(alive, { kind = "cabin", m = m, base = CFrame.new(x, 15.2, z), phase = a })
		end
	end
	return f, tall, alive
end
-- With the smooth street up, the part version only keeps its walls and the flat ground
local hidden = {}
function Street.strip(root, on)
	local kept = hidden[root]
	if on and not kept then
		kept = { root = root, walls = {}, rest = {} }
		for _, p in root:GetDescendants() do
			if p:IsA("BasePart") and p.Name ~= "road" and p.Name ~= "walk" and p.Name ~= "lawn" and not p:IsA("SpawnLocation") then
				if p.CanCollide then
					kept.walls[p] = p.Transparency
					p.Transparency = 1
				else
					kept.rest[p] = p.Parent
				end
			end
		end
		for p in kept.rest do
			p.Parent = nil
		end
		hidden[root] = kept
	elseif kept and not on then
		for p, t in kept.walls do
			p.Transparency = t
		end
		for p, parent in kept.rest do
			p.Parent = parent
		end
		hidden[root] = nil
	end
end

return Street
