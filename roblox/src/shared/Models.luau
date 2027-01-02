-- Every model in the game. The smooth versions come from Meshes.luau; the ones below are built from plain Roblox parts
-- and are used while those load, or if Roblox does not allow meshes made by scripts. Models face +Z and stand on y = 0.
-- A piece is { shape, colour, x, y, z, sx, sy, sz, options }.
--   shape: "box", "ball" (stretches), "cyl" (stands up), "wedge"
--   options: rx, ry, rz (radians), g (moving group), neon, clear
local Meshes = require(script.Parent.Meshes)
local Models = {}

local function flip(list, piece) -- the same piece on both sides
	table.insert(list, piece)
	local q = table.clone(piece)
	q[3] = -q[3]
	local o = table.clone(q[9] or {})
	o.rz, o.ry = -(o.rz or 0), -(o.ry or 0)
	if o.g then
		o.g = o.g .. "2"
	end
	q[9] = o
	table.insert(list, q)
end

-- The zombies: crooked, ragged and made of slabs, wedges and spikes. About 26 pieces each, bosses at most 45
local R = math.pi / 2
local function dim(c, k) -- the same colour, darker or lighter
	return (string.gsub(c, "%x%x", function(v)
		return string.format("%02x", math.clamp(math.floor(tonumber(v, 16) * k), 0, 255))
	end))
end
-- A piece that runs from one point to another, `w` wide and `d` deep. A wedge ends in a point
local function limb(shape, c, a, b, w, d, g)
	local x, y, z = b[1] - a[1], b[2] - a[2], b[3] - a[3]
	local long = math.sqrt(x * x + y * y + z * z)
	return { shape, c, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, (a[3] + b[3]) / 2, w, long, d, { rx = math.atan2(z, y), rz = -math.asin(x / long), g = g } }
end
-- The same, turned so that the point is seen from the front and from above: claws, wings, icicles
local function spike(c, a, b, wide, thin, g)
	local x, y, z = a[3] - b[3], b[2] - a[2], b[1] - a[1]
	local long = math.sqrt(x * x + y * y + z * z)
	return { "wedge", c, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, (a[3] + b[3]) / 2, thin, long, wide, { ry = R, rx = math.atan2(z, y), rz = -math.asin(x / long), g = g } }
end
-- A point of torn cloth, or a tooth, that hangs down from `top`. side: 1 or -1, where its straight edge is. up: it stands instead
local function rag(c, x, top, z, w, h, d, side, up, g)
	return { "wedge", c, x, up and top + h / 2 or top - h / 2, z, d, h, w, { ry = R * side, rx = up and 0 or math.pi, g = g } }
end

-- One zombie, the simple version of tools/figs/NAME.py. c: skin, shirt, pants, and
--   hip, top: how high the legs and the shoulders end. lean: how far the chest hangs forward. round = true: one fat ball for a body
--   shoe, shoe2 (the right one), bare: no shoe on the right foot, shorts: bare legs under them, leg: how thick the legs are
--   sleeve, fore, glove (colours of the upper arm, the lower arm and the hand). right: another sleeve, fore, glove or arm for the right side
--   arms: how the left and the right one are held ("reach", "hang", "low", "up"), arm: how thick they are, hold: pieces in the left and the right hand
--   head, hx, hy, hz: how big the head is and where. hat: pieces measured from the middle of the head
--   crowd: there are dozens of these at a time, so a tooth less
--   face = false: no mouth, eyes = false: no eyes, look = false: no pupils. big: a boss, with more teeth and claws
-- fat: how wide the body is. extra: more pieces
local POSES = { -- elbow, wrist and finger tips, from the shoulder
	reach = { { 0.12, -0.95, 0.6 }, { 0.0, -0.9, 1.8 }, { -0.12, -1.2, 2.5 } },
	hang = { { 0.2, -1.2, 0.1 }, { 0.28, -2.2, 0.5 }, { 0.14, -2.95, 0.75 } },
	low = { { 0.22, -1.15, 0.2 }, { 0.12, -1.9, 1.15 }, { -0.05, -2.4, 1.75 } },
	up = { { 0.75, 0.55, 0.3 }, { 0.95, 1.95, 0.5 }, { 0.8, 2.85, 0.8 } },
}
local function zombie(c, fat, extra)
	local f, skin, shirt, big = fat or 1, c.skin, c.shirt, c.big
	local m = {}
	local function add(q, g)
		q[9] = q[9] or {}
		q[9].g = q[9].g or g or "body"
		table.insert(m, q)
		return q
	end
	-- a bent back: the chest hangs over the belly
	local deep, hip, top, lean = 0.75 + f * 0.3, c.hip or 2.2, c.top or 4, c.lean or 0.15
	local span = top - hip
	if c.round then
		add({ "ball", shirt, 0, hip + span * 0.42, lean * 0.6, 2.05 * f, span * 1.5, 1.7 * f, { rx = 0.12 } })
	else
		add({ "box", c.belly or dim(shirt, 0.84), 0, hip + span * 0.22, 0, 1.4 * f, span * 0.65, 0.95 * deep, { rx = lean * 0.4 } })
		add({ "box", shirt, 0, hip + span * 0.72, lean, 1.75 * f, span * 0.64, 1.12 * deep, { rx = 0.1 + lean * 0.5, rz = 0.05 } })
	end
	-- the head: square bones, bulging eyes and a wide mouth full of teeth
	local k, hx, hy, hz = c.head or 1.15, c.hx or 0, c.hy or 4.7, c.hz or 0.9
	local function face(q)
		q[3], q[4], q[5] = hx + q[3] * k, hy + q[4] * k, hz + q[5] * k
		q[6], q[7], q[8] = q[6] * k, q[7] * k, q[8] * k
		return add(q)
	end
	face({ "box", skin, 0, 0.08, -0.05, 1.3, 1.0, 1.2, { rx = 0.08 } })
	if c.eyes ~= false then
		for i, x in { 0.32, -0.32 } do -- one eye is bigger than the other
			local r = i == 1 and 0.42 or 0.52
			face({ "ball", c.eye or "ffe14a", x, 0.12, 0.56, r, r, 0.36 })
			if c.look ~= false then
				face({ "ball", c.look or "2a1a3a", x * 0.86, 0.1, 0.72, 0.17, 0.2, 0.1 })
			end
		end
	end
	if c.face ~= false then
		face({ "box", "3a1430", 0, -0.46, 0.02, 1.08, 0.36, 1.1 })
		face({ "box", "fff6dc", 0, -0.35, 0.56, 0.8, 0.14, 0.1 })
		face({ "box", dim(skin, 0.86), 0, -0.74, 0.06, 1.12, 0.26, 1.16, { rx = 0.12 } })
		if not c.crowd then
			face(rag("fff6dc", -0.3, -0.62, 0.62, 0.24, 0.32, 0.14, -1, true))
		end
		if big then
			face(rag("fff6dc", 0.34, -0.62, 0.62, 0.26, 0.42, 0.14, 1, true))
		end
	end
	for _, q in c.hat or {} do
		face(q)
	end
	-- long arms, each held in its own way
	for i, how in c.arms or { "reach", "hang" } do
		local own = i == 2 and c.right or {}
		local thick = own.arm or c.arm or 1
		local s, g, p, long = i == 1 and 1 or -1, i == 1 and "arm" or "arm2", POSES[how], top / 4
		local x0, y0, z0 = 0.95 * f + (thick - 1) * 0.3, top - 0.15, lean
		local function at(q)
			return { s * (x0 + q[1]), y0 + q[2] * long, z0 + q[3] * long }
		end
		local elbow, wrist, tip = at(p[1]), at(p[2]), at(p[3])
		local fore = own.fore or c.fore or skin
		local hand = own.glove or c.glove or dim(fore, 0.84)
		add(limb(c.puff and "ball" or "box", own.sleeve or c.sleeve or dim(shirt, 0.92), { s * (x0 - 0.1), y0 + (c.puff and 0.35 or 0.1), z0 - 0.05 }, elbow, (c.puff and 0.95 or 0.64) * thick, (c.puff and 0.95 or 0.68) * thick, g))
		add(limb("box", fore, elbow, wrist, 0.44 * thick, 0.46 * thick, g))
		if big then
			add(spike(hand, { wrist[1] + 0.2 * thick, wrist[2], wrist[3] }, { tip[1] + 0.3 * thick, tip[2], tip[3] }, 0.3 * thick, 0.5 * thick, g))
			add(spike(hand, { wrist[1] - 0.2 * thick, wrist[2], wrist[3] }, { tip[1] - 0.2 * thick, tip[2], tip[3] }, 0.3 * thick, 0.5 * thick, g))
		else
			add(spike(hand, wrist, tip, 0.58 * thick, 0.46 * thick, g))
		end
		for _, q in c.hold and c.hold[i] or {} do -- measured from the wrist
			q[3], q[4], q[5] = wrist[1] + q[3], wrist[2] + q[4], wrist[3] + q[5]
			add(q, g)
		end
	end
	-- legs
	local wide = 0.62 * (0.6 + f * 0.4) * (c.leg or 1)
	local shoe, x = c.shoe or "6b4a35", 0.42 * f
	add(limb("box", c.shorts and skin or c.pants, { x, hip + 0.1, 0 }, { x * 1.12, 0.3, 0.1 }, wide, wide * 1.05, "leg"))
	add(limb("box", dim(c.shorts and skin or c.pants, 0.88), { -x, hip + 0.1, 0 }, { -x * 1.12, 0.3, -0.12 }, wide, wide, "leg2"))
	if c.shorts then
		add({ "box", c.shorts, 0, hip - 0.12, 0, 1.45 * f, 0.85, 1.02 * deep })
	end
	add({ "box", shoe, x * 1.15, 0.26, 0.32, math.max(wide * 1.25, 0.62), 0.52, 1.25, { ry = 0.12, g = "leg" } })
	add({ "box", c.bare and dim(skin, 0.9) or c.shoe2 or shoe, -x * 1.18, c.bare and 0.17 or 0.26, 0.1, math.max(wide * 1.25, 0.62), c.bare and 0.34 or 0.52, 1.25, { ry = -0.25, g = "leg2" } })
	for _, q in extra or {} do
		add(q)
	end
	return m
end

local S = {}
-- The neighbour: blue shirt, a red tie, spiky purple hair, one shoe
S.walker = zombie({ crowd = true, skin = "8fd04a", shirt = "3f7fd6", pants = "4a4668", bare = true, head = 1.25, hy = 4.75, hz = 0.95, hat = {
	{ "box", "4a3a78", 0, 0.62, -0.12, 1.38, 0.34, 1.25, { rx = -0.06 } }, { "box", "4a3a78", 0, 0.2, -0.52, 1.4, 0.8, 0.45 },
	{ "wedge", "5b4791", -0.35, 0.92, 0.05, 0.36, 0.4, 0.7, { ry = math.pi, rz = 0.2 } }, { "wedge", "5b4791", 0.3, 0.95, -0.15, 0.36, 0.45, 0.7, { ry = math.pi, rz = -0.2 } },
} }, 1.1, { { "box", "2b1f3a", 0.05, 3.45, 0.72, 0.6, 1.1, 0.12, { rx = 0.17 } }, { "box", "e23b3b", 0.08, 3.25, 0.78, 0.26, 1.2, 0.12, { rx = 0.17, rz = 0.12 } } })
-- The tourist: fat, yellow, a pink flower shirt, straw hat, camera
S.walker2 = zombie({ crowd = true, round = true, skin = "f4e53e", shirt = "f2486e", pants = "f4e53e", shorts = "25a7b8", shoe = "d8c62e", bare = true, hip = 1.8, top = 3.75, hy = 4.45, hz = 0.75, arms = { "low", "reach" }, hat = {
	{ "cyl", "fff2c4", 0, 0.62, -0.05, 2.0, 0.14, 1.95, { rx = -0.06 } }, { "cyl", "fff2c4", 0, 0.88, -0.08, 1.25, 0.5, 1.2, { rx = -0.06 } }, { "cyl", "25a7b8", 0, 0.72, -0.07, 1.3, 0.16, 1.25, { rx = -0.06 } },
} }, 1.35, { { "box", "3a3550", 0, 2.75, 1.3, 0.72, 0.5, 0.4, { rx = -0.15 } }, { "ball", "46d9ff", 0, 2.75, 1.52, 0.34, 0.34, 0.2 }, { "box", "fff2c4", 0.62, 3.15, 1.05, 0.42, 0.42, 0.16, { rx = -0.3, ry = 0.5, rz = 0.4 } }, { "box", "ffc22e", -0.72, 2.5, 1.0, 0.42, 0.42, 0.16, { ry = -0.6, rz = 0.9 } } })
-- The gardener: thin, orange, blue dungarees, a green hat, a white beard, a fork
S.walker3 = zombie({ crowd = true, skin = "ffa347", shirt = "fff0cf", belly = "2f6fae", pants = "2f6fae", shoe = "e0483a", bare = true, hip = 2.4, top = 4.15, lean = 0.4, arm = 0.8, hy = 4.8, hz = 1.35, head = 1.1, arms = { "hang", "low" }, hat = {
	{ "cyl", "8fbf3a", 0, 0.6, -0.05, 1.75, 0.14, 1.7, { rx = 0.05 } }, limb("wedge", "9ccc42", { 0, 0.6, -0.05 }, { 0.1, 1.45, -0.25 }, 1.1, 1.1),
	rag("f4f2ff", 0.17, -0.8, 0.55, 0.4, 0.95, 0.3, 1), rag("f4f2ff", -0.17, -0.8, 0.55, 0.4, 0.7, 0.3, -1),
}, hold = { nil, { { "cyl", "9a5a30", 0, -0.2, 0.7, 0.16, 2.9, 0.16, { rx = R } }, { "box", "c3cfe2", 0, -0.2, 2.45, 0.85, 0.12, 0.8 } } } }, 0.85, { { "box", "2f6fae", 0, 3.45, 0.62, 0.95, 1.0, 0.45, { rx = 0.3 } } })
-- The one who froze: light blue, a big striped wool hat, a yellow scarf, a red jumper
S.walker4 = zombie({ crowd = true, skin = "7ed8f7", shirt = "c92a4e", pants = "4b3f8f", shoe = "f4efe6", hip = 1.7, top = 3.7, head = 1.3, hy = 4.3, hz = 0.85, look = "2a48c9", arms = { "low", "reach" }, puff = true, right = { glove = "7ed8f7" }, glove = "ffc22e", hat = {
	{ "ball", "2f66d8", 0, 0.68, -0.08, 1.75, 1.35, 1.65 }, { "cyl", "f4f6ff", 0, 0.5, -0.05, 1.8, 0.28, 1.7, { rx = -0.06 } }, { "cyl", "f4f6ff", 0, 0.98, -0.08, 1.5, 0.16, 1.42 }, { "ball", "ffd24a", 0, 1.42, -0.1, 0.46, 0.46, 0.46 },
} }, 1.45, { { "cyl", "ffb82b", 0, 3.6, 0.35, 2.1, 0.45, 1.75, { rx = 0.25 } }, { "box", "ffb82b", 0.45, 2.75, 0.98, 0.5, 1.5, 0.18, { rx = 0.1, rz = 0.06 } }, { "box", "fff3dc", 0, 2.6, 0.2, 2.62, 0.22, 1.4, { rx = 0.1 } } })
-- The jogger: thin, mint green, red vest, yellow shorts, a flame of orange hair
S.runner = zombie({ crowd = true, skin = "40e8b6", shirt = "ff3d5e", pants = "40e8b6", shorts = "ffd02e", shoe = "ffffff", sleeve = "36d2a4", hip = 2.4, top = 4, arm = 0.7, leg = 0.85, look = "7a1dc3", hy = 4.8, hz = 1.0, head = 1.1, arms = { "low", "reach" }, hat = {
	{ "box", "ffffff", 0, 0.46, -0.04, 1.38, 0.22, 1.28 }, { "wedge", "ff7a1f", 0, 0.85, 0.15, 0.34, 0.6, 0.8, { ry = math.pi } }, { "wedge", "ff5a1f", 0, 0.9, -0.42, 0.34, 0.75, 0.8, { ry = math.pi } }, limb("wedge", "ffffff", { 0.35, 0.42, -0.6 }, { 0.7, 0.3, -1.4 }, 0.26, 0.12),
} }, 0.78, { { "box", "ffffff", 0, 3.35, 0.78, 0.7, 0.55, 0.1, { rx = 0.17 } }, { "box", "2f6df0", 0.03, 3.35, 0.83, 0.16, 0.36, 0.08, { rx = 0.17, rz = -0.4 } } })
-- The skater: pink, a yellow helmet with a red crest, a board on his back
S.runner2 = zombie({ crowd = true, skin = "ff7fae", shirt = "27c0c9", pants = "5b3fb0", shoe = "ffd52e", hip = 2.1, top = 3.75, lean = 0.4, look = "3a2ac9", hy = 4.0, hz = 1.35, arms = { "reach", "low" }, hat = {
	{ "ball", "ffd52e", 0, 0.55, -0.08, 1.55, 1.15, 1.6 }, { "cyl", "fff6e6", 0, 0.42, -0.05, 1.6, 0.16, 1.62 }, { "wedge", "f0353f", 0, 1.1, -0.1, 0.24, 0.5, 1.3, { ry = math.pi } },
} }, 0.95, { { "box", "ff7a1f", -0.1, 3.15, -0.85, 0.62, 2.3, 0.14, { rx = 0.2, rz = -0.5 } }, { "cyl", "ffffff", 0.35, 3.95, -1.05, 0.3, 0.8, 0.3, { rz = R - 0.5 } }, { "cyl", "ffffff", -0.5, 2.35, -0.85, 0.3, 0.8, 0.3, { rz = R - 0.5 } } })
-- The delivery boy: lilac, a red cap, an open teal box as big as himself
S.runner3 = zombie({ crowd = true, skin = "8b93ff", shirt = "ff8a24", pants = "38305e", shoe = "ffffff", hip = 2.4, top = 3.9, lean = 0.35, arm = 0.75, hy = 4.55, hz = 1.5, head = 1.1, arms = { "low", "low" }, hat = {
	{ "ball", "ee3b3b", 0, 0.52, -0.12, 1.45, 0.95, 1.45 }, { "box", "ffffff", 0, 0.5, 0.75, 1.1, 0.12, 0.6, { rx = -0.25 } },
} }, 0.85, { { "box", "13bfae", 0, 3.95, -0.95, 1.95, 1.8, 1.3, { rx = 0.2 } }, { "box", "ffffff", 0, 4.88, -0.76, 2.02, 0.2, 1.38, { rx = 0.2 } }, { "box", "ffffff", 0, 5.65, -1.5, 2.0, 1.5, 0.14, { rx = -0.3 } }, { "box", "ffc93c", 0, 3.75, -0.98, 2.0, 0.24, 1.35, { rx = 0.2 } }, { "box", "ffd68a", 0.15, 5.05, -0.7, 1.1, 0.25, 0.9, { rx = 0.2, ry = 0.3 } } })
-- The mover: a green wall with a small sunken head, a dented yellow hat, an orange vest, bones out of his back
S.brute = zombie({ skin = "5cbf8a", shirt = "e8842c", belly = "5cbf8a", pants = "54607e", shoe = "8a5a34", sleeve = "5cbf8a", puff = true, hip = 2.1, top = 4.4, lean = 0.3, arm = 1.5, hy = 4.25, hz = 1.55, arms = { "low", "hang" }, hat = {
	{ "ball", "ffd23c", 0, 0.62, -0.1, 1.5, 0.8, 1.6, { rx = -0.1 } },
} }, 1.75, {
	{ "box", "fff27a", 0, 3.55, 0.25, 3.15, 0.2, 1.52, { rx = 0.25 } }, { "ball", "5cbf8a", 0, 4.6, -0.1, 2.3, 1.3, 1.6 },
	spike("fff1d8", { 0.7, 4.7, -0.5 }, { 1.0, 5.6, -0.8 }, 0.35, 0.35), spike("fff1d8", { -0.1, 4.9, -0.6 }, { -0.1, 5.8, -0.9 }, 0.35, 0.35), spike("fff1d8", { -0.9, 4.6, -0.5 }, { -1.2, 5.4, -0.8 }, 0.35, 0.35),
	{ "box", "5cbf8a", 0, 3.6, 0.95, 0.95, 1.5, 0.3, { rx = 0.25 } },
})
-- The spitter: purple, a long teal coat, a swollen throat and belly full of green slime
S.spitter = zombie({ skin = "b667ea", shirt = "167f9c", pants = "4b2f78", shoe = "ffc22e", hip = 1.9, top = 3.75, eye = "f4ff5a", look = "e0403a", fore = "b667ea", hy = 4.6, hz = 1.0, arms = { "low", "hang" }, hat = {
	{ "cyl", "c6ff2e", 0.3, 0.78, -0.05, 0.3, 0.5, 0.3, { rz = -0.2 } }, { "cyl", "c6ff2e", -0.25, 0.75, 0.05, 0.36, 0.45, 0.36, { rz = 0.2 } }, limb("wedge", "c6ff2e", { 0.15, -0.6, 0.7 }, { 0.2, -1.6, 0.75 }, 0.28, 0.16),
} }, 1.15, { { "ball", "c6ff2e", 0, 2.95, 0.62, 1.7, 2.2, 1.35, { neon = true } }, { "box", "167f9c", 0, 2.0, -0.4, 1.9, 1.7, 0.4, { rx = 0.12 } }, { "ball", "c6ff2e", 0.4, 3.3, -0.6, 0.6, 0.6, 0.35, { neon = true } }, { "ball", "c6ff2e", -0.4, 2.5, -0.6, 0.5, 0.5, 0.35, { neon = true } } })
-- The bomber: yellow, a pot with a burning fuse on his head, a huge rocket on his back
S.bomber = zombie({ skin = "ffc42b", shirt = "2f3f8f", pants = "7a3fa0", shoe = "e8433a", shoe2 = "25b4e8", eye = "fffbe6", look = "2a8fd0", hip = 2, top = 3.7, arm = 0.85, head = 1.3, hy = 4.5, hz = 0.75, arms = { "up", "up" }, hat = {
	{ "cyl", "4a6286", 0, 0.75, -0.05, 1.5, 0.75, 1.5 }, { "ball", "ffd21f", 0, 1.5, -0.1, 0.5, 0.5, 0.5, { neon = true } },
} }, 0.98, {
	limb("cyl", "f0353f", { 0.55, 2.3, -1.0 }, { 1.5, 5.0, -1.3 }, 1.15, 1.15), limb("cyl", "fff3dc", { 0.98, 3.55, -1.14 }, { 1.18, 4.1, -1.2 }, 1.21, 1.21), limb("ball", "ffc21f", { 1.32, 4.4, -1.25 }, { 1.85, 6.1, -1.42 }, 1.4, 1.4), { "box", "25b4e8", 0.58, 2.4, -1.0, 2.0, 0.85, 0.16, { rz = -0.33 } },
	{ "box", "f0353f", 0.38, 2.7, 0.62, 0.32, 1.0, 0.32, { rz = -0.2 } },
})
-- The bin man: lime green, stuck in a blue bin, a yellow bucket on his head, the lid as a shield
S.lid = zombie({ skin = "c4e23c", shirt = "ff7a2a", belly = "ff7a2a", pants = "ff7a2a", shoe = "5b4a78", hip = 1.9, top = 3.9, look = "e0403a", hy = 4.6, hz = 1.1, arms = { "reach", "low" }, hat = {
	{ "cyl", "ffd92e", 0, 0.88, -0.12, 1.4, 0.8, 1.4, { rx = -0.12, rz = 0.1 } },
}, hold = { { { "cyl", "ff5a2e", -0.35, 0, 0.4, 3.0, 0.16, 3.0, { rx = R - 0.12 } }, { "cyl", "93a4c0", -0.35, 0, 0.46, 2.6, 0.2, 2.6, { rx = R - 0.12 } } }, { limb("box", "9a5a30", { 0, -0.2, -0.8 }, { 0, 0.3, 2.0 }, 0.16, 0.16) } } }, 1.2, {
	{ "cyl", "2a78cf", 0, 2.85, 0.08, 2.3, 2.0, 2.1 }, { "cyl", "e9f53c", 0, 2.85, 0.08, 2.35, 0.34, 2.15 },
})
-- The mole: blue fur, a pink star of a nose, a miner's helmet, pink digging hands, a heap of earth all around
S.mole = zombie({ skin = "5565d8", shirt = "5565d8", pants = "5565d8", shoe = "6b4530", look = "ff3d6e", eye = "fff48a", glove = "ff7fa6", hip = 1.7, top = 3.6, lean = 0.3, arm = 1.3, hy = 4.0, hz = 1.35, arms = { "low", "reach" }, hat = {
	{ "ball", "12b79c", 0, 0.62, -0.1, 1.6, 1.0, 1.6 }, { "ball", "fff6c0", 0, 0.78, 0.7, 0.45, 0.45, 0.25, { neon = true } }, { "ball", "ff5f92", 0, -0.18, 0.82, 0.5, 0.5, 0.4 },
} }, 1.3, { { "box", "e07a2c", 0, 2.6, 0.72, 1.3, 1.2, 0.2, { rx = 0.2 } }, { "cyl", "7a4a30", 0, 0.45, -0.1, 3.4, 0.9, 2.6 }, { "cyl", "8a5638", 0, 1.1, -0.15, 2.7, 0.6, 2.1 } })
-- The coach: teal, bright red kit, a blue cap, an orange moustache, a megaphone
S.coach = zombie({ skin = "2fd0b4", shirt = "ee2f3f", pants = "2fd0b4", shorts = "d8283a", shoe = "fff6e4", hip = 2.5, top = 4.35, arm = 1.15, puff = true, hy = 4.95, hz = 1.0, arms = { "low", "reach" }, hat = {
	{ "ball", "2f5fe0", 0, 0.52, -0.1, 1.45, 0.95, 1.4 }, { "box", "ffd92e", 0, 0.5, 0.75, 1.1, 0.12, 0.6, { rx = 0.1 } }, { "box", "ff9a1f", 0, -0.24, 0.62, 1.4, 0.2, 0.2 },
}, hold = { nil, { limb("cyl", "fff6e4", { 0, -0.05, 0.3 }, { 0, 0.1, 1.5 }, 0.85, 0.85), limb("cyl", "ee2f3f", { 0, 0.1, 1.45 }, { 0, 0.13, 1.7 }, 1.35, 1.35) } } }, 1.25, { { "box", "fff6e4", 0, 3.95, 0.17, 2.24, 0.2, 1.32, { rx = 0.17, rz = 0.05 } } })
-- Two in one coat: a purple one with a hat on top, a green one looks out of the middle
S.trench = zombie({ skin = "a56be8", shirt = "e2a54a", belly = "e2a54a", pants = "4b55a8", shoe = "d8433a", shoe2 = "93e23c", hip = 2.3, top = 4.7, head = 1.05, hy = 5.7, hz = 0.75, arms = { "hang", "hang" }, hat = {
	{ "cyl", "7a3b2e", 0, 0.62, -0.05, 2.1, 0.14, 2.0, { rx = -0.06 } }, { "cyl", "7a3b2e", 0, 0.92, -0.08, 1.25, 0.6, 1.2, { rx = -0.06 } },
} }, 1.15, {
	{ "box", "c98f3c", 0, 1.75, 0, 1.95, 1.4, 1.35 }, { "ball", "93e23c", 0, 3.05, 0.65, 1.35, 1.25, 0.9 }, { "ball", "fff36a", 0.26, 3.2, 1.05, 0.36, 0.36, 0.22 }, { "ball", "fff36a", -0.26, 3.2, 1.05, 0.42, 0.42, 0.22 }, { "box", "3a1430", 0, 2.8, 1.02, 0.7, 0.2, 0.2 },
})
-- The nurse: light blue, a tower of purple hair, a white cap, a pink apron, a plaster as long as an arm
S.nurse = zombie({ skin = "79cdf7", shirt = "fbfdff", belly = "ff4f8f", pants = "79cdf7", shoe = "ff4f8f", hip = 2.3, top = 3.95, arm = 0.7, leg = 0.75, head = 1.1, hy = 4.75, hz = 0.8, arms = { "low", "reach" }, hat = {
	{ "ball", "8a3fd6", 0, 0.75, -0.3, 1.5, 1.5, 1.3 }, { "box", "8a3fd6", 0, 0.0, -0.45, 1.5, 1.2, 0.6 }, { "box", "ffffff", 0, 0.65, 0.42, 1.2, 0.45, 0.3, { rx = -0.15 } }, { "box", "ff4f8f", 0, 0.68, 0.6, 0.22, 0.22, 0.08, { rz = 0.785 } },
}, hold = { { { "box", "ffb27a", 0, -0.35, 0.3, 0.6, 0.18, 2.6 } } } }, 0.85, { { "box", "eef5ff", 0, 2.2, 0, 1.7, 0.7, 1.25 }, { "cyl", "fff4dc", 0, 3.3, -1.1, 1.4, 1.1, 1.4, { rz = R } } })
-- Gran: bent double, yellow green, a pink shawl, white hair with needles, a rolling pin and a red bag
S.gran = zombie({ skin = "c6dc48", shirt = "ff5f9e", belly = "7a3fc4", pants = "6a34b8", shoe = "ff86b8", sleeve = "a35bf0", eye = "ffd23c", hip = 1.6, top = 3.5, lean = 0.45, arm = 0.75, head = 1.1, hy = 3.6, hz = 1.6, arms = { "low", "low" }, hat = {
	{ "ball", "f3ecff", 0, 0.55, -0.2, 1.45, 1.0, 1.4 }, { "ball", "f3ecff", 0, 1.05, -0.3, 0.7, 0.6, 0.7 }, limb("box", "ff8a1f", { -0.7, 1.25, -0.3 }, { 0.7, 0.95, -0.3 }, 0.1, 0.1),
}, hold = { { { "box", "f0353f", 0, -0.9, 0.2, 0.4, 0.75, 0.9 } }, { { "cyl", "e0a064", -0.2, -0.3, 0.6, 0.5, 1.7, 0.5, { rx = R - 0.3, ry = -0.4 } } } } }, 0.95, { { "box", "7a3fc4", 0, 1.35, -0.05, 1.65, 1.5, 1.35 } })
-- The cook: fat, teal, a white coat, a tall hat, a black moustache, a pie and a ladle
S.cook = zombie({ round = true, skin = "2fc4ae", shirt = "fbf6ec", pants = "3b3f63", shoe = "ffb52e", hip = 1.8, top = 3.95, hy = 4.35, hz = 1.0, puff = true, arms = { "low", "reach" }, hat = {
	{ "cyl", "f0344a", 0, 0.65, -0.05, 1.25, 0.25, 1.2 }, { "cyl", "fbf6ec", 0, 1.0, -0.05, 1.2, 0.6, 1.15 }, { "ball", "fbf6ec", 0.05, 1.5, -0.08, 1.7, 0.95, 1.5, { rz = 0.1 } }, spike("2c1f45", { 0, -0.2, 0.66 }, { 0.85, -0.02, 0.55 }, 0.26, 0.28), spike("2c1f45", { 0, -0.2, 0.66 }, { -0.85, -0.02, 0.55 }, 0.26, 0.28),
}, hold = { nil, { { "cyl", "ffb84a", -0.1, 0.15, 0.7, 1.35, 0.4, 1.35 } } } }, 1.5, { { "cyl", "f0344a", 0, 2.1, 0.05, 2.75, 0.18, 2.3 } })
-- The frog suit: a wide green hood with eyes on top, a yellow belly, orange flippers
S.frog = zombie({ skin = "ee74b4", shirt = "38c94a", belly = "38c94a", pants = "38c94a", shoe = "ff9a2a", fore = "38c94a", eye = "ffe14a", look = false, hip = 1.5, top = 3.3, puff = true, head = 1.05, hy = 3.55, hz = 0.85, arms = { "low", "low" }, hat = {
	{ "ball", "38c94a", 0, 0.55, -0.25, 2.3, 1.15, 1.9 }, { "box", "38c94a", 0, 0.0, -0.5, 1.75, 1.3, 0.8 }, { "ball", "ffffff", -0.62, 1.05, 0.25, 0.65, 0.65, 0.6 }, { "ball", "ffffff", 0.75, 0.95, 0.3, 0.6, 0.6, 0.55 }, { "ball", "1c1622", -0.64, 1.08, 0.5, 0.26, 0.28, 0.18 }, { "ball", "1c1622", 0.8, 0.95, 0.54, 0.26, 0.28, 0.18 },
} }, 1.35, { { "ball", "f8ef8e", 0, 2.15, 0.45, 1.5, 1.95, 1.0 }, { "box", "ff9a2a", 0.62, 0.1, 0.75, 1.15, 0.2, 1.2, { ry = 0.2, g = "leg" } }, { "box", "ff9a2a", -0.64, 0.1, 0.6, 1.15, 0.2, 1.2, { ry = -0.25, g = "leg2" } } })
-- The bedsheet: white with blue edges, dark round eyes, a pointed top, green hands, red shoes
S.sheet = zombie({ crowd = true, skin = "fcfbff", shirt = "fcfbff", belly = "fcfbff", pants = "a5ea3c", shoe = "ff3f56", fore = "eef0ff", glove = "a5ea3c", face = false, eye = "fff04a", look = "ff5a2a", hip = 1.8, top = 3.75, leg = 0.8, head = 1.25, hy = 4.25, hz = 0.5, arms = { "reach", "reach" }, hat = {
	{ "ball", "fcfbff", 0, 0.5, -0.1, 1.42, 0.95, 1.35 }, limb("wedge", "fcfbff", { 0, 0.75, -0.15 }, { 0.15, 1.35, -0.5 }, 0.6, 0.6), { "box", "1d1238", 0, 0.14, 0.5, 1.12, 0.62, 0.16 }, { "box", "1d1238", 0, -0.38, 0.55, 0.55, 0.55, 0.14 }, { "box", "fcfbff", 0, -0.4, -0.05, 1.34, 0.5, 1.15 },
} }, 1.05, {
	{ "box", "fcfbff", 0, 1.75, -0.05, 1.8, 1.5, 1.5 }, { "box", "59b4ff", 0, 0.98, -0.05, 1.9, 0.24, 1.6 }, rag("9db4f6", 0.55, 0.9, -0.1, 0.7, 0.45, 1.3, 1), rag("9db4f6", -0.55, 0.9, -0.1, 0.7, 0.45, 1.3, -1),
	{ "box", "9db4f6", 1.0, 3.2, 1.35, 0.6, 0.3, 1.0, { g = "arm" } }, { "box", "9db4f6", -1.0, 3.2, 1.35, 0.6, 0.3, 1.0, { g = "arm2" } },
})
-- The courier: purple, an orange helmet, an open yellow box of shopping, a ticking red parcel
S.courier = zombie({ crowd = true, skin = "a77bf2", shirt = "1fb4e8", pants = "a77bf2", shorts = "2f3a78", shoe = "ffc928", hip = 2.5, top = 4.15, arm = 0.8, leg = 0.85, head = 1.1, hy = 4.65, hz = 1.0, arms = { "low", "reach" }, hat = {
	{ "ball", "ff6a2b", 0, 0.55, -0.1, 1.45, 0.95, 1.65, { rx = -0.05 } }, { "cyl", "fff6e6", 0, 0.42, -0.08, 1.42, 0.14, 1.55 },
}, hold = { nil, { { "box", "f0353f", 0, 0, 0.5, 0.85, 0.85, 0.6 }, { "cyl", "fff6e6", 0, 0.05, 0.82, 0.6, 0.12, 0.6, { rx = R } } } } }, 0.9, {
	{ "box", "ffc928", 0, 4.1, -1.25, 1.9, 2.1, 1.3, { rx = 0.12 } }, { "box", "ffc928", 0, 5.4, -2.0, 1.9, 0.9, 0.12, { rx = -0.6 } }, { "box", "3fcf7a", 0.35, 5.25, -1.1, 0.6, 0.7, 0.6, { ry = 0.4 } },
})
-- The trolley racer: light blue, a colander on his head, orange goggles, a cart full of things he ran off with
S.trolley = zombie({ crowd = true, skin = "7ad3f7", shirt = "8b3fe0", pants = "e8459a", shoe = "ffd23c", bare = true, eye = "f6ff5a", look = false, hip = 2.3, top = 4, hy = 4.6, hz = 0.8, arms = { "reach", "reach" }, hat = {
	{ "ball", "cdd7ee", 0, 0.62, -0.1, 1.65, 1.15, 1.6 }, { "cyl", "ff8a26", 0.33, 0.12, 0.58, 0.62, 0.2, 0.62, { rx = R } }, { "cyl", "ff8a26", -0.33, 0.12, 0.58, 0.62, 0.2, 0.62, { rx = R } },
} }, 1.05, {
	{ "box", "aebbd8", 0.8, 1.75, 3.7, 0.1, 1.5, 2.1, { rz = -0.12 } }, { "box", "aebbd8", -0.8, 1.75, 3.7, 0.1, 1.5, 2.1, { rz = 0.12 } }, { "box", "ffd23c", 0, 1.75, 4.72, 1.7, 1.5, 0.14 }, { "box", "8f9ccc", 0, 0.85, 3.7, 1.4, 0.5, 2.0 }, { "cyl", "4a5068", 0, 0.32, 4.4, 0.64, 1.6, 0.64, { rz = R } }, { "cyl", "4a5068", 0, 0.32, 3.0, 0.64, 1.6, 0.64, { rz = R } },
	{ "wedge", "ff8a26", 0.3, 2.7, 3.9, 0.5, 1.3, 0.5 },
})
-- The poster man: orange, a purple moustache, a paper hat, a cream apron, three bright rolls on his back
S.paster = zombie({ crowd = true, skin = "f58f35", shirt = "2f6fe0", pants = "30467f", shoe = "a8552c", hip = 2.1, top = 4, lean = 0.25, arm = 1.05, hy = 4.7, hz = 1.1, arms = { "hang", "low" }, hat = {
	{ "wedge", "fffaf0", 0, 0.8, 0.28, 1.3, 0.6, 0.65, { ry = 0 } }, { "wedge", "fffaf0", 0, 0.8, -0.36, 1.3, 0.6, 0.65, { ry = math.pi } }, { "box", "7a3a72", 0, -0.24, 0.62, 1.2, 0.26, 0.2 },
}, hold = { { { "cyl", "e8304f", 0, -0.75, 0.3, 0.95, 0.85, 0.95 } }, { { "box", "ff4b52", 0, -0.35, 0.9, 1.0, 0.3, 0.4 } } } }, 1.25, {
	{ "box", "f4e6bd", 0, 2.75, 0.68, 1.5, 2.0, 0.2, { rx = 0.1 } }, limb("cyl", "ffc62e", { 0, 2.9, -1.1 }, { 0, 5.9, -1.5 }, 0.72, 0.72), limb("cyl", "19c2b4", { 0.5, 2.8, -1.1 }, { 1.4, 5.0, -1.4 }, 0.66, 0.66), limb("cyl", "ff4f8a", { -0.5, 2.8, -1.1 }, { -1.3, 5.3, -1.4 }, 0.66, 0.66),
})
-- From the washing line: yellow green, a blue towel on the head, a pink robe, stuck in a basket of washing
S.washer = zombie({ skin = "cfe23c", shirt = "ff5f9e", pants = "cfe23c", shorts = "e24f8a", shoe = "fffaf0", hip = 2.2, top = 3.85, leg = 0.85, hy = 4.45, hz = 0.95, arms = { "reach", "reach" }, hat = {
	{ "ball", "5cc4f5", 0, 0.65, -0.1, 1.65, 1.15, 1.6 }, { "ball", "3fb9f2", 0.1, 1.1, -0.3, 1.0, 0.75, 1.0 }, { "box", "ff5a3c", 0, -0.02, 0.72, 0.16, 0.42, 0.2 },
} }, 1, { { "cyl", "ff9a2e", 0, 2.55, 0.05, 2.6, 0.75, 2.6 }, { "ball", "fffaf0", 0.65, 2.95, 0.65, 1.1, 0.6, 1.0 }, { "ball", "8a5fe0", -0.7, 2.95, 0.5, 1.0, 0.6, 1.1 } })
-- The window cleaner: teal, a red beret, a striped shirt, a tall orange ladder with red ends on his back
S.ladder = zombie({ crowd = true, skin = "1fc9ae", shirt = "fdf8ea", belly = "2f57d8", pants = "5b52b8", shoe = "ff4438", hip = 2.6, top = 4.4, lean = 0.4, fore = "1fc9ae", hy = 4.75, hz = 1.4, arms = { "low", "hang" }, hat = { { "ball", "ff4438", 0, 0.6, -0.1, 1.8, 0.6, 1.7, { rx = -0.05 } } } }, 0.95, {
	{ "box", "f0a03c", 0.75, 4.4, -1.1, 0.28, 7.6, 0.4 }, { "box", "f0a03c", -0.75, 4.4, -1.1, 0.28, 7.6, 0.4 }, { "box", "ffc168", 0, 2.2, -1.1, 1.4, 0.24, 0.24 }, { "box", "ffc168", 0, 5.4, -1.1, 1.4, 0.24, 0.24 }, { "box", "ffc168", 0, 7.0, -1.1, 1.4, 0.24, 0.24 },
	{ "box", "ff4438", 0.75, 8.3, -1.1, 0.42, 0.36, 0.52 }, { "box", "ff4438", -0.75, 8.3, -1.1, 0.42, 0.36, 0.52 },
})
-- The librarian: tall, thin and stiff, light blue, a purple coat, a high red bun, pink glasses, a pile of books
S.hush = zombie({ skin = "9fdcff", shirt = "7a3fd0", pants = "46309c", shoe = "3a2a78", face = false, look = false, hip = 2.7, top = 4.95, arm = 0.75, leg = 1, head = 1.05, hy = 5.9, hz = 0.5, arms = { "low", "hang" }, hat = {
	{ "ball", "ff5a3c", 0, 0.75, -0.3, 1.3, 1.5, 1.2 }, { "box", "ff5a3c", 0, 0.05, -0.5, 1.4, 1.0, 0.45 }, { "box", "ff2f92", 0, 0.38, 0.6, 1.5, 0.16, 0.14 }, { "box", "ff2f92", 0, -0.12, 0.6, 1.2, 0.1, 0.14 }, { "box", "5a2a5a", 0, -0.32, 0.56, 0.5, 0.1, 0.1 }, { "box", "9fdcff", 0, -0.45, 0, 0.9, 0.3, 1.0 },
}, hold = { { { "box", "2f8ff5", 0, -0.3, 1.0, 1.1, 1.3, 0.35, { rx = 0.15 } }, { "box", "ff4438", 0, -0.3, 0.6, 1.0, 1.2, 0.35, { rx = 0.15 } }, { "box", "19c2b4", 0, -0.3, 0.2, 1.1, 1.3, 0.35, { rx = 0.15 } } } } }, 0.75, { { "box", "46309c", 0, 1.85, 0, 1.25, 2.5, 1.1 }, { "box", "fffaf0", 0, 4.5, 0.67, 0.36, 0.95, 0.12, { rx = 0.17 } }, { "box", "fffaf0", 0, 5.1, -0.15, 1.3, 0.45, 0.9 } })

-- The mutt: on four legs, thorns along its back, a tail of bone
S.mutt = {
	{ "box", "7a4fd6", 0, 2.0, 0.75, 1.35, 1.35, 1.6, { rx = -0.12, g = "body" } }, { "box", "8b5fe6", 0, 1.95, -0.6, 1.0, 1.0, 1.6, { g = "body" } }, { "box", "4a2548", 0.02, 1.8, 0.0, 1.12, 0.6, 0.9, { g = "body" } }, { "box", "e6dcb8", 0, 1.9, 0.15, 1.18, 0.62, 0.14, { g = "body" } }, { "box", "e6dcb8", 0, 1.9, -0.2, 1.14, 0.56, 0.14, { g = "body" } },
	{ "box", "ff3355", 0, 2.45, 1.5, 0.95, 0.75, 0.3, { rx = -0.6, g = "body" } }, spike("5230a0", { 0, 2.5, 0.8 }, { 0, 3.35, 0.4 }, 0.5, 0.2, "body"), spike("5230a0", { 0, 2.3, 0.0 }, { 0, 3.05, -0.4 }, 0.5, 0.2, "body"), limb("wedge", "e6dcb8", { 0, 2.2, -1.3 }, { 0.2, 3.2, -2.2 }, 0.24, 0.24, "body"),
	{ "box", "b6ec4a", 0, 2.95, 2.2, 1.25, 0.95, 1.1, { g = "body" } }, { "box", "8b5fe6", 0, 3.45, 2.0, 1.2, 0.3, 0.95, { rx = 0.1, g = "body" } }, { "box", "b6ec4a", 0, 2.85, 3.05, 0.8, 0.45, 0.9, { rx = -0.08, g = "body" } }, { "box", "5a3a30", 0, 2.4, 2.85, 0.7, 0.24, 0.9, { rx = 0.25, g = "body" } }, { "box", "2f2433", 0, 3.1, 3.5, 0.36, 0.26, 0.24, { g = "body" } },
	{ "box", "ffdf3a", 0.36, 3.12, 2.76, 0.3, 0.24, 0.12, { rz = 0.3, neon = true, g = "body" } }, { "box", "ffdf3a", -0.36, 3.12, 2.76, 0.3, 0.24, 0.12, { rz = -0.3, neon = true, g = "body" } }, rag("f4ecd0", 0.22, 2.7, 3.35, 0.22, 0.34, 0.14, 1), rag("f4ecd0", -0.22, 2.7, 3.35, 0.22, 0.34, 0.14, -1), spike("7a4fd6", { 0.45, 3.4, 1.9 }, { 0.8, 4.2, 1.7 }, 0.5, 0.2, "body"),
	limb("box", "8b5fe6", { 0.62, 2.1, 1.2 }, { 0.64, 0.2, 1.25 }, 0.4, 0.45, "arm"), limb("box", "8b5fe6", { -0.62, 2.1, 1.2 }, { -0.64, 0.2, 1.25 }, 0.4, 0.45, "arm2"), { "box", "5230a0", 0.64, 0.16, 1.45, 0.5, 0.32, 0.75, { g = "arm" } }, { "box", "5230a0", -0.64, 0.16, 1.45, 0.5, 0.32, 0.75, { g = "arm2" } },
	limb("box", "7a4fd6", { 0.48, 1.8, -1.2 }, { 0.5, 0.2, -1.25 }, 0.45, 0.6, "leg"), limb("box", "7a4fd6", { -0.48, 1.8, -1.2 }, { -0.5, 0.2, -1.25 }, 0.45, 0.6, "leg2"), { "box", "5230a0", 0.5, 0.16, -1.05, 0.5, 0.32, 0.8, { g = "leg" } }, { "box", "5230a0", -0.5, 0.16, -1.05, 0.5, 0.32, 0.8, { g = "leg2" } },
}
-- The bin gobbler: a dented bin with a lid that is not quite shut
S.gobbler = {
	{ "box", "3cc453", 0, 2.3, 0, 2.3, 2.7, 2.1, { g = "body" } }, { "box", "2fae47", 0, 1.1, 0, 2.05, 0.5, 1.85, { g = "body" } }, { "box", "249a4c", 0, 3.6, 0, 2.55, 0.3, 2.35, { g = "body" } }, { "box", "249a4c", 0.62, 2.2, 1.06, 0.22, 2.1, 0.14, { g = "body" } }, { "box", "249a4c", -0.62, 2.2, 1.06, 0.22, 2.1, 0.14, { g = "body" } },
	{ "box", "3a1f3a", 0, 3.82, 0.1, 2.2, 0.3, 2.1, { g = "body" } }, { "box", "2fb85a", 0, 4.15, -0.02, 2.6, 0.4, 2.5, { rx = -0.12, g = "body" } }, { "box", "2fae47", 0, 4.45, -0.05, 1.7, 0.3, 1.6, { rx = -0.12, g = "body" } }, { "box", "1c7f3c", 0, 4.7, 0.1, 0.8, 0.24, 0.3, { g = "body" } },
	{ "ball", "ffd23e", 0.55, 4.45, 1.0, 0.9, 0.9, 0.8, { g = "body" } }, { "ball", "e8432f", 0.55, 4.42, 1.36, 0.36, 0.4, 0.16, { g = "body" } }, { "ball", "ffd23e", -0.55, 4.45, 1.0, 0.9, 0.9, 0.8, { g = "body" } }, { "ball", "e8432f", -0.55, 4.42, 1.36, 0.36, 0.4, 0.16, { g = "body" } },
	rag("f4ecd0", 0.85, 4.0, 1.18, 0.36, 0.55, 0.2, 1), rag("f4ecd0", 0.0, 4.0, 1.2, 0.36, 0.4, 0.2, -1), rag("f4ecd0", -0.85, 4.0, 1.18, 0.36, 0.55, 0.2, -1), { "box", "ff5d7e", 0.3, 3.4, 1.2, 0.6, 0.9, 0.14, { rz = 0.1, g = "body" } },
	limb("box", "a86bf0", { 1.2, 3.0, 0.1 }, { 1.45, 2.0, 0.3 }, 0.4, 0.4, "arm"), limb("box", "a86bf0", { 1.45, 2.0, 0.3 }, { 1.4, 1.2, 0.7 }, 0.36, 0.36, "arm"), spike("7a45c0", { 1.4, 1.2, 0.7 }, { 1.35, 0.7, 1.0 }, 0.5, 0.36, "arm"),
	limb("box", "a86bf0", { -1.2, 3.0, 0.1 }, { -1.45, 2.0, 0.3 }, 0.4, 0.4, "arm2"), limb("box", "a86bf0", { -1.45, 2.0, 0.3 }, { -1.4, 1.2, 0.7 }, 0.36, 0.36, "arm2"), spike("7a45c0", { -1.4, 1.2, 0.7 }, { -1.35, 0.7, 1.0 }, 0.5, 0.36, "arm2"),
	{ "box", "a86bf0", 0.55, 0.6, 0, 0.5, 0.9, 0.5, { g = "leg" } }, { "box", "a86bf0", -0.55, 0.6, 0, 0.5, 0.9, 0.5, { g = "leg2" } }, { "box", "7a45c0", 0.57, 0.18, 0.25, 0.7, 0.36, 1.1, { g = "leg" } }, { "box", "7a45c0", -0.57, 0.18, 0.25, 0.7, 0.36, 1.1, { g = "leg2" } },
}
-- The compost heap: a mound of purple mud with a green top, root arms, leaves all over, a huge mouth
S.heap = zombie({ round = true, eyes = false, face = false, skin = "a2558a", shirt = "a2558a", pants = "6e3560", shoe = "5a2a4e", fore = "e0954a", glove = "c07a38", sleeve = "e0954a", arm = 1.3, hip = 1.0, top = 3.9, lean = 0.1, head = 1.2, hy = 3.9, hz = 0.5, arms = { "low", "hang" }, hat = {
	{ "ball", "7ed03a", 0, 0.05, -0.25, 2.1, 1.7, 2.1 }, { "ball", "f4ff4a", 0.36, 0.05, 0.72, 0.5, 0.5, 0.3, { neon = true } }, { "ball", "f4ff4a", -0.34, 0.15, 0.7, 0.4, 0.4, 0.3, { neon = true } }, { "ball", "2a1a3a", 0.34, 0.03, 0.87, 0.18, 0.2, 0.1 }, { "ball", "f0355a", 0.6, 0.85, 0, 0.6, 0.4, 0.6 }, { "ball", "f0355a", -0.7, 0.6, -0.2, 0.7, 0.45, 0.7 },
} }, 1.75, {
	{ "ball", "3a1430", 0, 2.75, 1.0, 2.3, 1.15, 1.5 }, rag("fff6dc", 0.6, 3.2, 1.65, 0.36, 0.6, 0.2, 1), rag("fff6dc", 0, 3.25, 1.75, 0.36, 0.55, 0.2, -1), rag("fff6dc", -0.6, 3.2, 1.65, 0.36, 0.6, 0.2, -1), rag("fff6dc", 0.35, 2.15, 1.75, 0.4, 0.6, 0.2, 1, true), rag("fff6dc", -0.4, 2.15, 1.75, 0.4, 0.6, 0.2, -1, true),
	{ "box", "ff8a1f", 1.1, 1.5, 1.05, 0.7, 0.8, 0.12, { rx = 0.5, rz = 0.8 } }, { "box", "8fdc3c", -1.1, 1.4, 1.05, 0.7, 0.8, 0.12, { rx = 0.5, rz = 0.6 } }, { "box", "ffc42a", 0.8, 2.8, -1.3, 0.8, 0.9, 0.12, { rx = -0.4, rz = 0.8 } }, { "box", "ff8a1f", -0.8, 2.3, -1.45, 0.8, 0.9, 0.12, { rx = -0.3, rz = 0.7 } },
})
-- The angler: a blue deep-sea fish in a yellow raincoat and red boots, a light on its forehead, a rod in its right hand
S.angler = zombie({ eyes = false, face = false, skin = "22b4da", shirt = "ffd630", belly = "b9f0e0", pants = "ffd630", shoe = "e8432f", hip = 1.6, top = 3.6, head = 1.3, hy = 4.4, hz = 0.8, arms = { "low", "low" }, hat = {
	{ "ball", "22b4da", 0, 0.05, 0, 1.9, 1.5, 1.7 }, { "ball", "b9f0e0", 0, -0.55, 0.25, 1.9, 0.7, 1.7 }, { "box", "3a1430", 0, -0.25, 0.4, 1.55, 0.3, 1.1 }, { "ball", "ffd23e", 0.42, 0.42, 0.62, 0.52, 0.52, 0.4 }, { "ball", "ffd23e", -0.42, 0.42, 0.62, 0.58, 0.58, 0.4 }, { "ball", "2a1a3a", 0.4, 0.4, 0.8, 0.2, 0.24, 0.12 }, { "ball", "2a1a3a", -0.4, 0.4, 0.8, 0.2, 0.24, 0.12 },
	rag("fff6dc", 0.5, -0.5, 0.95, 0.24, 0.6, 0.14, 1, true), rag("fff6dc", 0, -0.5, 1.05, 0.24, 0.55, 0.14, -1, true), rag("fff6dc", -0.5, -0.5, 0.95, 0.24, 0.6, 0.14, -1, true),
	limb("box", "1a8fb8", { 0, 0.7, 0 }, { 0, 1.25, 0.5 }, 0.12, 0.12), { "ball", "c8fbff", 0, 1.2, 0.7, 0.42, 0.42, 0.42, { neon = true } }, spike("ff5fa2", { 0.8, 0.1, -0.2 }, { 1.6, 0.9, -0.5 }, 0.9, 0.14), spike("ff5fa2", { -0.8, 0.1, -0.2 }, { -1.6, 0.9, -0.5 }, 0.9, 0.14),
}, hold = { nil, { limb("cyl", "e8712a", { 0, -0.2, 0 }, { 0, 1.2, 3.6 }, 0.16, 0.16), { "ball", "e8432f", 0, 0.4, 3.6, 0.3, 0.3, 0.3 } } } }, 1.1)
-- Floaty: mint green and thin, a torn pink shirt, orange hair, a party hat, four balloons and one with water
S.floaty = zombie({ crowd = true, skin = "7deecb", shirt = "ff4f9a", belly = "6adcb8", pants = "7deecb", shorts = "5b45c9", shoe = "7deecb", bare = true, arm = 0.7, leg = 0.75, hip = 2.2, top = 4, hy = 4.7, hz = 0.7, arms = { "hang", "low" }, hat = {
	limb("wedge", "ffd23e", { -0.15, 0.55, 0 }, { -0.3, 1.35, 0 }, 0.6, 0.6), { "wedge", "ff7a1f", 0.35, 0.8, -0.1, 0.4, 0.55, 0.6, { ry = math.pi } },
}, hold = { nil, { { "ball", "3a86f5", 0, -0.75, 0.6, 1.1, 1.2, 1.1 } } } }, 0.75, {
	{ "ball", "f0355a", 0.1, 8.3, 0.1, 1.9, 2.2, 1.9 }, { "ball", "ffd23e", -1.5, 7.6, 0, 1.6, 1.9, 1.6 }, { "ball", "2f9ff0", 1.6, 7.0, 0.2, 1.6, 1.9, 1.6 }, { "ball", "a05cf0", -0.7, 9.0, -0.9, 1.5, 1.8, 1.5 }, limb("box", "fff6e6", { 0, 3.8, -0.5 }, { 0.1, 7.2, 0 }, 0.08, 0.08),
})
-- The lamp post: thin iron bones, a burning lantern for a head that hangs from a hook, rust on the joints
S.lamppost = zombie({ eyes = false, face = false, skin = "2fa39a", shirt = "2fa39a", belly = "1f5f70", pants = "2fa39a", shoe = "2a8f88", shoe2 = "8f8aa8", arm = 0.65, leg = 0.6, hip = 2.6, top = 4.9, head = 1.25, hy = 6.0, hz = 1.1, arms = { "low", "hang" }, hat = {
	{ "box", "ffd21f", 0, 0, 0, 1.5, 1.35, 1.4, { neon = true } }, { "box", "1f5f70", 0, 0.75, 0, 1.75, 0.2, 1.65 }, { "box", "ffd21f", 0, 0.95, 0, 1.1, 0.3, 1.0 }, { "box", "1f5f70", 0, -0.75, 0, 1.4, 0.2, 1.3 }, { "box", "8f1f2a", 0.34, 0.16, 0.71, 0.4, 0.2, 0.08, { rz = 0.4 } }, { "box", "8f1f2a", -0.34, 0.16, 0.71, 0.4, 0.2, 0.08, { rz = -0.4 } }, { "box", "8f1f2a", 0, -0.32, 0.71, 0.9, 0.24, 0.08 }, { "box", "e8712a", 0, 1.2, -0.1, 0.4, 0.3, 0.4 },
} }, 0.72, { limb("box", "2fa39a", { 0, 4.8, -0.1 }, { 0, 7.6, -0.1 }, 0.4, 0.4), limb("box", "2fa39a", { 0, 7.6, -0.2 }, { 0, 7.6, 1.2 }, 0.36, 0.36), { "box", "e8712a", 0, 4.75, 0.1, 1.9, 0.35, 0.6 }, { "box", "ffd21f", 0, 3.1, 0.62, 0.5, 0.5, 0.1, { rz = 0.6 } }, limb("wedge", "ff6a4a", { 0, 2.6, -0.4 }, { 0.6, 1.6, -2.4 }, 0.3, 0.3) })

-- The bosses
-- The Foreman: orange, blue dungarees, a yellow hard hat, a digger's bucket for a hand, steel beams on his back
S.foreman = zombie({ big = true, skin = "ee6f3c", shirt = "ee6f3c", belly = "2f66d0", pants = "2f66d0", shoe = "c98a4a", puff = true, hip = 2.1, top = 4.8, lean = 0.35, arm = 1.6, head = 1.4, hy = 4.7, hz = 1.65, arms = { "hang", "low" }, right = { fore = "ffc81e", glove = "a9bdd2" }, hat = {
	{ "ball", "ffc81e", 0, 0.6, -0.1, 1.55, 1.15, 1.55 }, { "cyl", "ffc81e", 0, 0.5, 0.08, 1.65, 0.12, 1.8 }, { "ball", "fff6c0", 0, 0.85, 0.62, 0.36, 0.36, 0.25, { neon = true } },
	spike("5a2f3a", { 0, -0.22, 0.64 }, { 0.8, -0.45, 0.56 }, 0.34, 0.36), spike("5a2f3a", { 0, -0.22, 0.64 }, { -0.8, -0.45, 0.56 }, 0.34, 0.36),
}, hold = { { { "box", "7b4526", 0, 0.2, -0.1, 0.95, 0.4, 0.95 } }, { { "box", "ffc81e", 0, -0.35, 0.5, 1.9, 1.1, 0.5 }, { "box", "e8a91a", 0, -0.85, 0.95, 1.9, 0.3, 1.2 }, { "box", "eef3fa", 0, -0.95, 1.6, 1.8, 0.16, 0.4 } } } }, 1.75, {
	{ "box", "2f66d0", 0, 3.5, 1.0, 1.5, 1.6, 0.3, { rx = 0.27 } }, { "box", "2f66d0", 0.75, 4.2, 0.38, 0.32, 1.6, 1.58, { rx = 0.27 } }, { "box", "2f66d0", -0.75, 4.2, 0.38, 0.32, 1.6, 1.58, { rx = 0.27 } }, { "box", "7b4526", 0, 2.3, 0, 2.6, 0.34, 1.35 }, { "box", "ffc93c", 0, 2.3, 0.7, 0.55, 0.42, 0.14 },
	limb("box", "e2394a", { 0.45, 2.9, -1.2 }, { 1.8, 6.6, -1.6 }, 0.55, 0.45), limb("box", "c3d2e4", { -0.3, 2.6, -1.3 }, { -0.4, 7.4, -1.7 }, 0.6, 0.5), limb("box", "37b6a5", { -1.0, 2.9, -1.2 }, { -2.3, 6.2, -1.5 }, 0.55, 0.45), { "box", "ffc81e", 0, 3.7, -1.35, 2.7, 0.2, 0.75 },
	{ "box", "ffc81e", 1.95, 4.95, 0.25, 1.35, 0.4, 1.4, { rz = -0.35, g = "arm" } }, { "box", "34304f", 1.97, 5.0, 0.25, 1.4, 0.42, 0.4, { rz = -0.35, g = "arm" } }, { "ball", "ff4f4f", -2.0, 5.4, 0.25, 0.7, 0.7, 0.7, { g = "arm2" } },
})
-- Tyre King: pink, stacked tyres for a body, a gold crown, a chain with a star
S.tyreking = zombie({ big = true, skin = "ff5fa8", shirt = "ff5fa8", belly = "ff5fa8", pants = "7a3fe0", shoe = "ffb01f", sleeve = "ff5fa8", puff = true, eye = "e6ff5a", hip = 2, top = 4.7, arm = 1.45, head = 1.45, hy = 5.6, hz = 0.95, arms = { "hang", "low" }, hat = {
	{ "cyl", "ffc62b", 0, 0.66, -0.05, 1.35, 0.3, 1.3 }, { "ball", "7a3fe0", 0, 0.75, -0.05, 1.1, 0.7, 1.1 }, rag("ffc62b", 0.3, 0.8, 0.52, 0.5, 0.6, 0.14, 1, true), rag("ffc62b", -0.3, 0.8, 0.52, 0.5, 0.6, 0.14, -1, true), rag("ffc62b", 0.3, 0.8, -0.6, 0.5, 0.6, 0.14, 1, true), rag("ffc62b", -0.3, 0.8, -0.6, 0.5, 0.6, 0.14, -1, true),
}, hold = { nil, { { "cyl", "34304f", 0, 0.1, 0.1, 1.9, 0.6, 1.9 }, { "cyl", "ffc62b", 0, 0.1, 0.1, 1.98, 0.18, 1.98 } } } }, 1.65, {
	{ "cyl", "34304f", 0, 2.15, 0, 3.5, 0.75, 3.0, { rz = 0.05 } }, { "cyl", "fff1cf", 0, 2.15, 0, 3.58, 0.2, 3.08, { rz = 0.05 } }, { "cyl", "34304f", -0.1, 3.1, 0.1, 4.0, 0.8, 3.4, { rz = -0.06 } }, { "cyl", "ffc62b", -0.1, 3.1, 0.1, 4.08, 0.2, 3.48, { rz = -0.06 } }, { "cyl", "34304f", 0, 4.05, 0.15, 3.5, 0.72, 3.0, { rz = 0.06, rx = 0.08 } },
	{ "cyl", "dfe8f5", 0, 2.75, 1.85, 1.25, 0.2, 1.25, { rx = R } }, { "box", "ffc62b", 0, 2.75, 1.97, 0.55, 0.55, 0.12, { rz = 0.785 } }, { "box", "ffc62b", 0.6, 3.85, 1.65, 0.24, 1.7, 0.24, { rz = -0.45, rx = -0.1 } }, { "box", "ffc62b", -0.6, 3.85, 1.65, 0.24, 1.7, 0.24, { rz = 0.45, rx = -0.1 } },
	{ "ball", "ffc62b", -1.85, 5.0, 0.15, 1.6, 1.1, 1.6, { g = "arm2" } }, spike("e8eefa", { -1.95, 5.3, 0.15 }, { -2.3, 6.4, 0.15 }, 0.45, 0.45, "arm2"), { "cyl", "34304f", 1.95, 4.75, 0.15, 1.85, 0.55, 1.85, { rz = -0.7, g = "arm" } }, spike("e8eefa", { 2.2, 5.0, 0.15 }, { 3.0, 5.7, 0.15 }, 0.35, 0.35, "arm"),
})
-- Mister Frost: a snowman with a fire in his belly, one arm of ice and one of wood, ice on his back
S.frost = zombie({ big = true, round = true, skin = "f1f8ff", shirt = "f1f8ff", pants = "d4e6fb", shoe = "2b3f9e", sleeve = "8a5230", fore = "8a5230", glove = "8a5230", puff = false, look = "ff5a1f", eye = "ffb02a", hip = 1.7, top = 4.3, arm = 1.05, head = 1.4, hy = 5.6, hz = 0.95, arms = { "low", "hang" }, right = { sleeve = "38bdf8", fore = "5cc9fa", glove = "a5e4ff", arm = 2 }, hat = {
	{ "cyl", "2b3f9e", 0, 0.62, 0, 1.95, 0.14, 1.9, { rz = 0.05 } }, { "cyl", "2b3f9e", 0.04, 1.1, -0.05, 1.3, 1.0, 1.25, { rz = -0.06 } }, { "cyl", "2fc4c0", 0, 0.78, -0.02, 1.36, 0.2, 1.3, { rz = 0.03 } },
	limb("wedge", "ff8a1f", { 0, -0.08, 0.5 }, { -0.1, -0.2, 1.6 }, 0.34, 0.34), { "box", "5a3a2a", 0.36, 0.45, 0.6, 0.65, 0.12, 0.14, { rz = 0.35 } }, { "box", "5a3a2a", -0.36, 0.45, 0.6, 0.65, 0.12, 0.14, { rz = -0.35 } },
} }, 1.75, {
	{ "ball", "f1f8ff", 0, 4.1, 0.1, 2.9, 1.7, 2.3 }, { "cyl", "ff3b4a", 0, 4.75, 0.3, 2.3, 0.42, 2.1, { rx = 0.2 } }, { "cyl", "fff6f0", 0, 4.6, 0.33, 2.2, 0.2, 2.05, { rx = 0.2 } },
	{ "ball", "ff7a14", 0, 2.8, 1.25, 2.5, 1.5, 1.05, { neon = true } }, { "ball", "ffe04a", 0, 2.6, 1.5, 1.3, 0.9, 0.7, { neon = true } }, rag("8fdcff", 0.55, 3.45, 1.68, 0.42, 0.7, 0.16, 1), rag("8fdcff", 0, 3.5, 1.76, 0.42, 0.7, 0.16, -1), rag("8fdcff", -0.55, 3.45, 1.68, 0.42, 0.7, 0.16, -1),
	{ "ball", "f1f8ff", 1.75, 4.2, 0.1, 1.5, 1.5, 1.5, { g = "arm" } }, spike("8ed6ff", { 0.8, 4.3, -0.9 }, { 1.7, 6.7, -1.7 }, 0.75, 0.75), spike("6fcaff", { -0.4, 4.4, -1.0 }, { -0.7, 6.9, -2.0 }, 0.75, 0.75), spike("8ed6ff", { 0.3, 3.4, -1.3 }, { 0.6, 4.9, -2.7 }, 0.65, 0.65),
	spike("8ed6ff", { -2.0, 4.3, 0.1 }, { -2.4, 5.8, 0 }, 0.6, 0.6, "arm2"), spike("a5e4ff", { -2.3, 4.0, 0.1 }, { -3.3, 5.0, 0.1 }, 0.5, 0.5, "arm2"),
})
-- The Ringmaster: thin and teal, a very tall striped hat, a red coat with gold shoulders, a wand with a star
S.ringmaster = zombie({ big = true, skin = "3fd9b4", shirt = "e0264f", belly = "ffdc5e", pants = "7b2fd6", shoe = "4a2f6e", fore = "e0264f", glove = "fff3dc", eye = "fff04a", look = "7b2fd6", hip = 2.9, top = 5.3, leg = 0.85, arm = 1.05, head = 1.3, hy = 6.2, hz = 0.95, arms = { "hang", "low" }, hat = {
	{ "cyl", "5a24b0", 0, 0.6, 0, 1.9, 0.14, 1.85, { rx = -0.06 } }, { "cyl", "ffc930", 0, 0.75, -0.02, 1.25, 0.2, 1.22 }, { "cyl", "7b2fd6", 0, 1.05, -0.05, 1.22, 0.45, 1.2 }, { "cyl", "fff3dc", 0.02, 1.45, -0.08, 1.28, 0.4, 1.26, { rz = -0.04 } }, { "cyl", "7b2fd6", 0.05, 1.87, -0.12, 1.36, 0.45, 1.34, { rz = -0.07 } }, { "cyl", "fff3dc", 0.1, 2.28, -0.16, 1.44, 0.38, 1.42, { rz = -0.1 } }, { "cyl", "a04cff", 0.15, 2.6, -0.2, 1.52, 0.3, 1.5, { rz = -0.13 } },
	spike("3b1d63", { 0, -0.24, 0.66 }, { 1.05, -0.0, 0.6 }, 0.24, 0.24), spike("3b1d63", { 0, -0.24, 0.66 }, { -1.05, -0.0, 0.6 }, 0.24, 0.24),
}, hold = { nil, { { "cyl", "fff3dc", 0, -0.2, 0.9, 0.2, 3.0, 0.2, { rx = R } }, { "box", "ffc930", 0, -0.2, 2.5, 0.75, 0.75, 0.24, {} }, { "box", "ffc930", 0, -0.2, 2.5, 0.75, 0.75, 0.24, { rz = 0.785 } } } } }, 1.05, {
	{ "box", "fff3dc", 0, 4.6, 0.74, 0.7, 1.4, 0.16, { rx = 0.17 } }, { "box", "ffdc5e", 0, 4.3, 0.8, 0.42, 1.6, 0.16, { rx = 0.17 } }, { "ball", "ffc930", 1.1, 5.35, 0.15, 1.15, 0.65, 1.3, { g = "arm" } }, { "ball", "ffc930", -1.1, 5.35, 0.15, 1.15, 0.65, 1.3, { g = "arm2" } },
	rag("e0264f", 0.42, 3.7, -0.65, 0.8, 2.4, 0.25, 1), rag("e0264f", -0.42, 3.7, -0.65, 0.8, 2.4, 0.25, -1), { "box", "fff3dc", 0.47, 0.95, 0.05, 0.62, 0.4, 0.62, { g = "leg" } }, { "box", "fff3dc", -0.47, 0.95, -0.05, 0.62, 0.4, 0.62, { g = "leg2" } },
})
-- DJ Moan: lime green, a speaker on each shoulder, a pink mohawk, star glasses, a mixing desk
S.dj = zombie({ big = true, skin = "86e03c", shirt = "4334b4", belly = "86e03c", pants = "7a3fc4", shoe = "ff3f9e", shoe2 = "2fe3e6", sleeve = "86e03c", eyes = false, puff = true, hip = 2.2, top = 4.4, arm = 1.25, head = 1.35, hy = 5.25, hz = 0.95, arms = { "hang", "hang" }, hat = {
	{ "wedge", "ff3f9e", 0, 0.9, 0.3, 0.32, 0.7, 0.6, { ry = math.pi } }, { "wedge", "ff7a4a", 0, 1.0, -0.15, 0.32, 0.9, 0.6, { ry = math.pi } }, { "wedge", "ff3f9e", 0, 0.85, -0.6, 0.32, 0.7, 0.6, { ry = math.pi } },
	{ "box", "ffd42e", 0, 0.6, -0.1, 1.5, 0.14, 0.26 }, { "cyl", "ff3f9e", 0.7, 0, -0.1, 0.65, 0.3, 0.65, { rz = R } }, { "cyl", "ff3f9e", -0.7, 0, -0.1, 0.65, 0.3, 0.65, { rz = R } }, { "box", "2fe3e6", 0.33, 0.12, 0.6, 0.46, 0.46, 0.12, { rz = 0.785 } }, { "box", "ff3f9e", -0.33, 0.12, 0.6, 0.46, 0.46, 0.12, { rz = 0.785 } }, { "box", "1a1030", 0.33, 0.12, 0.65, 0.28, 0.28, 0.1, { rz = 0.785 } }, { "box", "1a1030", -0.33, 0.12, 0.65, 0.28, 0.28, 0.1, { rz = 0.785 } },
}, hold = { { { "cyl", "2fe3e6", 0, 0.25, -0.1, 0.85, 0.26, 0.85 } }, { { "cyl", "ff3f9e", 0, 0.25, -0.1, 0.85, 0.26, 0.85 } } } }, 1.6, {
	{ "box", "2a2050", 2.2, 5.6, -0.2, 1.6, 2.4, 1.5, { rz = -0.12 } }, { "box", "2a2050", -2.2, 5.6, -0.2, 1.6, 2.4, 1.5, { rz = 0.12 } }, { "box", "2fe3e6", 2.36, 6.95, -0.2, 1.75, 0.34, 1.65, { rz = -0.12 } }, { "box", "ff3f9e", -2.36, 6.95, -0.2, 1.75, 0.34, 1.65, { rz = 0.12 } }, { "cyl", "2fe3e6", 2.16, 5.35, 0.57, 1.2, 0.14, 1.2, { rx = R } }, { "cyl", "ffffff", -2.16, 5.6, 0.57, 1.3, 0.14, 1.3, { rx = R } }, { "ball", "ffd42e", 2.16, 5.35, 0.65, 0.5, 0.5, 0.3 }, { "ball", "ffd42e", -2.16, 5.6, 0.65, 0.5, 0.5, 0.3 },
	{ "box", "b9b4e6", 0, 3.05, 1.8, 3.0, 0.34, 1.4, { rx = 0.3 } }, { "cyl", "17112a", 0.75, 3.25, 1.84, 1.15, 0.12, 1.15, { rx = 0.3 } }, { "cyl", "17112a", -0.75, 3.25, 1.84, 1.15, 0.12, 1.15, { rx = 0.3 } }, { "cyl", "ff3f9e", 0.75, 3.28, 1.85, 0.5, 0.14, 0.5, { rx = 0.3 } }, { "cyl", "2fe3e6", -0.75, 3.28, 1.85, 0.5, 0.14, 0.5, { rx = 0.3 } },
})
-- Captain Soggy: teal, a green seaweed beard, a gull on his cap, coral on one shoulder, an anchor hand, a wooden leg
S.captain = zombie({ big = true, skin = "35c9bd", shirt = "2f56c8", pants = "fff1dc", shoe = "4a2f5e", shoe2 = "8a4a2a", hip = 2.2, top = 4.5, arm = 1.25, head = 1.4, hy = 5.5, hz = 0.95, arms = { "hang", "low" }, hat = {
	{ "cyl", "ffffff", 0, 0.88, -0.05, 1.75, 0.4, 1.65, { rx = -0.08 } }, { "cyl", "2b3f9e", 0, 0.62, 0, 1.36, 0.26, 1.32 }, { "box", "ffc93c", 0, 0.66, 0.64, 0.3, 0.3, 0.12, { rz = 0.785 } }, { "ball", "ffffff", 0.05, 1.25, -0.1, 0.5, 0.45, 0.75 }, { "ball", "ffffff", 0.05, 1.5, 0.15, 0.32, 0.32, 0.32 }, limb("wedge", "ff8a1f", { 0.05, 1.5, 0.28 }, { 0.05, 1.45, 0.6 }, 0.14, 0.14),
	rag("6fbf3a", 0.36, -0.75, 0.6, 0.42, 1.1, 0.3, 1), rag("7fd04a", 0, -0.75, 0.66, 0.42, 1.4, 0.3, -1), rag("6fbf3a", -0.36, -0.75, 0.6, 0.42, 1.0, 0.3, -1),
}, hold = { nil, { { "cyl", "a5bbdc", 0, -0.4, 0.2, 0.3, 2.4, 0.3 }, limb("wedge", "a5bbdc", { 0, -1.5, 0.2 }, { 1.0, -0.8, 0.2 }, 0.42, 0.4), limb("wedge", "a5bbdc", { 0, -1.5, 0.2 }, { -1.0, -0.8, 0.2 }, 0.42, 0.4) } } }, 1.6, {
	{ "box", "2f56c8", 0, 2.0, -0.1, 2.5, 1.1, 1.4 }, { "cyl", "ffc93c", 0.1, 3.15, 1.0, 1.35, 0.2, 1.35, { rx = R } }, { "cyl", "2fb4f0", 0.1, 3.15, 1.06, 1.0, 0.2, 1.0, { rx = R } }, { "ball", "ff8a1f", 0.1, 3.15, 1.18, 0.55, 0.35, 0.2 }, { "ball", "ffc93c", -1.65, 4.6, 0.15, 1.5, 0.75, 1.6, { g = "arm2" } },
	{ "ball", "c76ad0", 1.6, 4.75, 0.05, 1.7, 1.8, 1.7, { g = "arm" } }, { "ball", "ffffff", 1.45, 5.15, 0.8, 0.45, 0.45, 0.3, { g = "arm" } }, limb("wedge", "ff6b4a", { 1.7, 5.3, 0 }, { 1.6, 7.2, -0.1 }, 0.42, 0.42, "arm"), limb("wedge", "ff6b4a", { 1.8, 5.3, 0 }, { 2.7, 6.6, -0.1 }, 0.4, 0.4, "arm"),
})
-- Madame Honeywax: lilac and dark, a hive of hair with a gold crown, pink eyes, wide wings, a huge striped tail with a sting
S.queen = zombie({ big = true, skin = "c493ff", shirt = "35234f", belly = "35234f", pants = "35234f", shoe = "35234f", sleeve = "ffc21f", eye = "ff3d94", look = "5a0f3a", hip = 2.5, top = 4.75, leg = 0.85, arm = 0.95, head = 1.25, hy = 5.75, hz = 0.9, arms = { "low", "hang" }, hat = {
	{ "ball", "ff9a1a", 0, 0.85, -0.25, 1.55, 1.3, 1.5 }, { "cyl", "e07f10", 0, 0.8, -0.25, 1.6, 0.16, 1.55 }, { "cyl", "e07f10", 0, 1.15, -0.25, 1.36, 0.16, 1.32 }, { "cyl", "ffc21f", 0, 1.5, -0.28, 0.8, 0.25, 0.8 }, rag("ffc21f", 0.22, 1.6, -0.1, 0.36, 0.55, 0.3, 1, true), rag("ffc21f", -0.22, 1.6, -0.1, 0.36, 0.55, 0.3, -1, true),
	limb("box", "35234f", { 0.3, 0.45, 0.5 }, { 0.85, 1.15, 1.0 }, 0.1, 0.1), limb("box", "35234f", { -0.3, 0.45, 0.5 }, { -0.85, 1.15, 1.0 }, 0.1, 0.1), { "ball", "ffc21f", 0.88, 1.18, 1.02, 0.26, 0.26, 0.26 }, { "ball", "ffc21f", -0.88, 1.18, 1.02, 0.26, 0.26, 0.26 },
} }, 1, {
	{ "cyl", "ffc21f", 0, 4.8, 0.15, 1.9, 0.5, 1.7, { rx = 0.15 } }, { "box", "ffc21f", 0, 3.0, 0, 1.45, 0.3, 1.06 },
	limb("ball", "8fdcff", { 0.2, 4.2, -0.6 }, { 2.7, 7.3, -1.3 }, 1.7, 0.14), limb("ball", "8fdcff", { -0.2, 4.2, -0.6 }, { -2.7, 7.3, -1.3 }, 1.7, 0.14), limb("ball", "79d3ff", { 0.2, 4.0, -0.6 }, { 2.9, 4.5, -1.3 }, 1.1, 0.14), limb("ball", "79d3ff", { -0.2, 4.0, -0.6 }, { -2.9, 4.5, -1.3 }, 1.1, 0.14),
	{ "ball", "ffd23a", 0, 3.0, -2.2, 2.7, 2.6, 3.6, { rx = 0.35 } }, { "cyl", "35234f", 0, 2.75, -1.45, 2.55, 0.42, 2.45, { rx = R + 0.35 } }, { "cyl", "35234f", 0, 3.1, -2.4, 2.75, 0.42, 2.65, { rx = R + 0.35 } }, { "cyl", "35234f", 0, 3.45, -3.25, 2.2, 0.4, 2.1, { rx = R + 0.35 } }, limb("wedge", "ff4fa0", { 0, 3.7, -3.6 }, { 0, 5.0, -4.2 }, 0.55, 0.55),
})
-- Professor Sparks: pink, a huge bare brain, one giant green eye, a white coat, orange gloves, a sparking coil on his back
S.professor = zombie({ big = true, skin = "f58ac0", shirt = "f4f6ff", belly = "f4f6ff", pants = "5a4ab0", shoe = "2fae8e", fore = "ff5a2a", glove = "ff5a2a", eyes = false, hip = 2.3, top = 4.2, arm = 0.95, head = 1.4, hy = 5.0, hz = 1.15, arms = { "low", "low" }, hat = {
	{ "ball", "ff7fbe", 0.32, 0.65, -0.1, 1.0, 1.2, 1.75 }, { "ball", "ff7fbe", -0.32, 0.65, -0.1, 1.0, 1.2, 1.75 }, { "box", "ff5fa8", 0, 0.95, -0.1, 0.14, 0.5, 1.4 },
	{ "cyl", "ffb52e", 0, 0.12, 0.6, 1.15, 0.35, 1.15, { rx = R } }, { "ball", "fffdf0", 0, 0.12, 0.7, 0.92, 0.92, 0.5 }, { "ball", "3fdc4a", 0, 0.12, 0.88, 0.5, 0.5, 0.24 }, { "ball", "1c1622", 0, 0.12, 0.98, 0.22, 0.26, 0.12 },
	spike("eef0ff", { 0.55, 0.05, -0.1 }, { 1.45, 0.5, -0.3 }, 0.5, 0.5), spike("eef0ff", { -0.55, 0.05, -0.1 }, { -1.45, 0.5, -0.3 }, 0.5, 0.5),
} }, 1.1, {
	{ "box", "e4e8fb", 0, 2.0, -0.05, 1.8, 1.2, 1.3 }, { "box", "2fd6b8", 0, 3.1, 0.66, 0.55, 1.9, 0.18, { rx = 0.1 } },
	{ "cyl", "4a3f9e", 0, 3.2, -1.3, 1.3, 0.8, 1.3 }, { "cyl", "4a3f9e", 0, 4.8, -1.3, 0.65, 2.8, 0.65 }, { "cyl", "ff8a1f", 0, 4.2, -1.3, 1.0, 0.18, 1.0, { rx = 0.15 } }, { "cyl", "ff8a1f", 0, 4.8, -1.3, 1.0, 0.18, 1.0, { rx = 0.15 } }, { "cyl", "ff8a1f", 0, 5.4, -1.3, 1.0, 0.18, 1.0, { rx = 0.15 } }, { "ball", "8feaff", 0, 6.65, -1.3, 1.2, 1.2, 1.2, { neon = true } }, spike("fff04a", { 0.4, 6.8, -1.3 }, { 1.7, 7.5, -1.3 }, 0.2, 0.3), spike("fff04a", { -0.4, 6.8, -1.3 }, { -1.6, 7.6, -1.3 }, 0.2, 0.3),
	limb("box", "4a3f9e", { -0.5, 3.4, -1.3 }, { -2.0, 5.0, -1.0 }, 0.2, 0.2), { "ball", "5fe04a", -2.1, 5.4, -0.9, 0.95, 0.95, 0.95 }, limb("box", "4a3f9e", { 0.5, 3.4, -1.3 }, { 2.1, 5.2, -1.0 }, 0.2, 0.2), { "box", "ff5a2a", 2.15, 5.45, -0.9, 0.7, 0.6, 0.2, { rz = 0.785 } },
})
-- Mayor Mould: huge, lime green, a purple coat, a torn top hat with a red mushroom growing out, a stamp, one giant arm
S.mayor = zombie({ big = true, round = true, skin = "b6f03c", shirt = "8a3bd0", pants = "5a2f9e", shoe = "ffb52e", hip = 1.8, top = 5.1, puff = true, arm = 2.1, eye = "ffd23c", look = "e0402a", fore = "b6f03c", head = 1.4, hy = 5.75, hz = 1.25, arms = { "hang", "hang" }, right = { arm = 1.2 }, hat = {
	{ "cyl", "ffc62e", 0, 0.6, 0, 1.95, 0.14, 1.9 }, { "cyl", "8a3bd0", 0, 1.05, -0.05, 1.3, 0.9, 1.3 }, rag("8a3bd0", 0.32, 1.45, 0.5, 0.55, 0.45, 0.14, 1, true), rag("8a3bd0", -0.32, 1.45, 0.5, 0.55, 0.45, 0.14, -1, true), { "cyl", "fff1d6", 0, 1.6, -0.1, 0.6, 0.7, 0.6 }, { "ball", "ff5a36", 0, 2.1, -0.1, 1.7, 1.0, 1.7 }, { "ball", "fff6e6", 0.3, 2.35, 0.55, 0.36, 0.3, 0.24 }, { "ball", "fff6e6", -0.45, 2.3, 0.45, 0.32, 0.28, 0.24 }, { "ball", "4fc9e8", -0.75, 1.55, 0, 0.6, 0.45, 0.6 }, { "ball", "ffb52e", 0.75, 1.55, 0.05, 0.6, 0.45, 0.6 },
	spike("eefaff", { 0, -0.22, 0.66 }, { 0.9, -0.05, 0.5 }, 0.3, 0.34), spike("eefaff", { 0, -0.22, 0.66 }, { -0.9, -0.05, 0.5 }, 0.3, 0.34),
}, hold = { nil, { { "cyl", "c9702c", 0, -0.75, 0.2, 0.55, 1.2, 0.55 }, { "cyl", "d98a3c", 0, -1.55, 0.2, 1.9, 0.6, 1.9 }, { "cyl", "e0304a", 0, -1.85, 0.2, 1.7, 0.24, 1.7 } } } }, 1.75, {
	{ "ball", "fff1d6", 0, 2.9, 0.62, 2.5, 3.5, 2.2, { rx = 0.12 } }, { "cyl", "ffc62e", 0, 3.35, 1.7, 0.85, 0.16, 0.85, { rx = R } }, { "box", "e0304a", 0, 3.35, 1.8, 0.35, 0.35, 0.1, { rz = 0.785 } }, { "cyl", "fff1d6", 2.05, 5.75, 0.15, 0.32, 0.6, 0.32, { g = "arm" } }, { "ball", "ff5a36", 2.05, 6.1, 0.15, 1.1, 0.7, 1.1, { g = "arm" } }, { "ball", "ff5a36", 2.75, 3.4, 0.2, 0.75, 0.6, 0.75, { g = "arm" } },
})
-- Grandpa Gong: lilac, a grandfather clock for a body, a blue nightcap with a bell, a red mallet
S.gong = zombie({ big = true, skin = "cbaaff", shirt = "f57a35", belly = "e86c2c", pants = "2f66c8", shoe = "e23b4a", sleeve = "f57a35", hip = 1.9, top = 5.4, lean = 0, arm = 1.05, eye = "ffd23c", look = "8a2f1a", head = 1.3, hy = 6.2, hz = 1.15, arms = { "hang", "low" }, hat = {
	{ "cyl", "f4f6ff", 0, 0.55, -0.05, 1.55, 0.26, 1.5 }, { "ball", "2f8df0", 0, 0.85, -0.1, 1.35, 1.15, 1.3 }, limb("wedge", "2f8df0", { -0.15, 1.15, -0.1 }, { -1.1, 1.25, 0 }, 0.5, 0.5), { "ball", "ffc93c", -1.05, 1.15, 0, 0.36, 0.42, 0.36 },
	spike("f4f6ff", { 0, -0.22, 0.66 }, { 0.85, -0.4, 0.5 }, 0.32, 0.34), spike("f4f6ff", { 0, -0.22, 0.66 }, { -0.85, -0.4, 0.5 }, 0.32, 0.34), spike("f4f6ff", { 0.55, 0.1, -0.1 }, { 1.4, 0.25, -0.2 }, 0.4, 0.3), spike("f4f6ff", { -0.55, 0.1, -0.1 }, { -1.4, 0.25, -0.2 }, 0.4, 0.3),
}, hold = { nil, { { "cyl", "8a4a2a", 0, -0.2, 0.7, 0.24, 2.4, 0.24, { rx = R } }, { "cyl", "c92a3e", 0, -0.2, 1.9, 1.3, 1.5, 1.3, { rx = R } }, { "cyl", "ffc93c", 0, -0.2, 2.5, 1.4, 0.25, 1.4, { rx = R } } } } }, 1.3, {
	{ "box", "c94a30", 0, 5.4, 0, 2.7, 0.3, 1.7 }, { "box", "c94a30", 0, 1.9, 0, 2.7, 0.45, 1.8 }, { "cyl", "ffc93c", 0, 4.55, 0.72, 1.6, 0.2, 1.6, { rx = R } }, { "cyl", "fff4d8", 0, 4.55, 0.78, 1.36, 0.2, 1.36, { rx = R } }, { "box", "4a2350", 0, 4.8, 0.92, 0.12, 0.55, 0.08 }, { "box", "e23b5a", -0.18, 4.6, 0.92, 0.4, 0.12, 0.08, { rz = -0.4 } },
	{ "box", "2a1030", 0, 2.85, 0.66, 1.15, 1.35, 0.2 }, { "ball", "ffc93c", 0, 2.75, 0.78, 0.5, 0.5, 0.24 }, { "ball", "ffc93c", 1.4, 5.35, 0, 1.25, 1.0, 1.3, { g = "arm" } }, { "ball", "ffc93c", -1.4, 5.35, 0, 1.25, 1.0, 1.3, { g = "arm2" } },
})
-- Auntie Purl: light blue, a pink ball of wool for a body, orange curls, four long needle legs on her back
S.purl = zombie({ big = true, round = true, skin = "9adcff", shirt = "f04fa6", pants = "22c7b8", shoe = "7a3fc8", sleeve = "ffa52e", fore = "ffd23c", glove = "7cc4ee", hip = 1.3, top = 4.6, lean = 0, arm = 1.15, eye = "ffd23c", look = "c9402a", head = 1.25, hy = 4.9, hz = 1.8, arms = { "hang", "hang" }, hat = {
	{ "ball", "ff8a2e", 0, 0.45, -0.3, 1.75, 1.2, 1.4 }, { "ball", "ff8a2e", 0, -0.1, -0.5, 1.7, 1.3, 0.9 }, { "box", "ff3d6e", 0, 0.38, 0.62, 1.2, 0.1, 0.12 }, { "ball", "ff58ae", 0, 1.35, -0.45, 1.3, 1.3, 1.3 }, { "cyl", "22c7b8", 0, 1.35, -0.45, 1.32, 0.14, 1.32, { rz = 0.6 } }, limb("cyl", "ffd23c", { 0.9, 0.7, -0.4 }, { -0.8, 2.2, -0.5 }, 0.13, 0.13), limb("cyl", "22c7b8", { -0.9, 0.7, -0.4 }, { 0.9, 2.1, -0.5 }, 0.13, 0.13), { "ball", "8a5fe0", -0.8, 2.2, -0.5, 0.28, 0.28, 0.28 }, { "ball", "ff4f5e", 0.9, 2.1, -0.5, 0.28, 0.28, 0.28 },
}, hold = { { limb("wedge", "22c7b8", { 0, 0.4, -0.1 }, { 0, -1.85, 0.8 }, 0.28, 0.28) }, { limb("wedge", "ff4f5e", { 0, 0.4, -0.1 }, { 0, -1.85, 0.8 }, 0.28, 0.28) } } }, 1.95, {
	{ "cyl", "22c7b8", 0, 2.75, 0, 4.05, 0.18, 3.36, { rz = 0.05 } }, { "cyl", "22c7b8", 0, 3.1, 0, 4.0, 0.18, 3.33, { rz = -0.05 } }, { "cyl", "ff9ccc", 0, 2.75, 0, 4.3, 0.18, 3.35, { rz = 0.9 } }, { "cyl", "b52a88", 0, 2.75, 0, 4.3, 0.18, 3.35, { rz = -0.8 } }, { "box", "ffc92e", 0, 3.3, -1.62, 0.8, 2.3, 0.2, { rx = -0.1 } },
	limb("box", "22c7b8", { 1.1, 4.2, -0.6 }, { 1.8, 6.4, -0.9 }, 0.24, 0.24), limb("wedge", "22c7b8", { 1.8, 6.4, -0.9 }, { 2.8, 3.6, -1.2 }, 0.26, 0.26), limb("box", "ffd23c", { -1.1, 4.2, -0.6 }, { -1.8, 6.4, -0.9 }, 0.24, 0.24), limb("wedge", "ffd23c", { -1.8, 6.4, -0.9 }, { -2.8, 3.6, -1.2 }, 0.26, 0.26), { "ball", "ff4f5e", 1.8, 6.45, -0.9, 0.55, 0.55, 0.55 }, { "ball", "ff4f5e", -1.8, 6.45, -0.9, 0.55, 0.55, 0.55 },
})
-- Duchess Suds: pink, a washing machine for a body with teeth in the door, a towel for a tongue, a tower of foam with a duck on top
S.suds = zombie({ big = true, skin = "ff9aae", shirt = "f4fbff", belly = "f4fbff", pants = "ff9aae", shoe = "19bfd8", sleeve = "7f8fe0", glove = "ffe14a", fore = "ffe14a", eye = "e6ff4a", look = "5a2470", hip = 1.7, top = 4.7, lean = 0, arm = 1.3, head = 1.25, hy = 5.45, hz = 1.2, arms = { "hang", "hang" }, hat = {
	{ "ball", "ffffff", 0, 0.75, -0.3, 1.9, 1.2, 1.6 }, { "ball", "ffffff", 0.1, 1.45, -0.35, 1.5, 1.2, 1.4 }, { "ball", "f4f0ff", 0, 2.1, -0.35, 1.05, 1.1, 1.05 }, { "ball", "ffffff", 0.75, 0.0, -0.4, 0.65, 1.3, 0.8 }, { "ball", "ffd92e", 0, 2.78, -0.3, 0.5, 0.42, 0.62 }, { "ball", "ffd92e", 0, 3.02, -0.08, 0.34, 0.34, 0.34 }, { "ball", "ff8ad0", -0.8, 0.95, 0.1, 0.3, 0.3, 0.3 }, { "ball", "19bfd8", 0.75, 1.35, 0.15, 0.3, 0.3, 0.3 },
} }, 1.6, {
	{ "box", "f4fbff", 0, 3.0, 0, 3.0, 3.0, 2.3 }, { "box", "19bfd8", 0, 4.5, 0, 3.06, 0.6, 2.36 }, { "cyl", "8fa6d8", 0, 3.0, 1.2, 2.3, 0.3, 2.3, { rx = R } }, { "cyl", "3a1548", 0, 3.0, 1.27, 1.8, 0.3, 1.8, { rx = R } }, rag("fffdf0", 0.4, 3.85, 1.45, 0.4, 0.5, 0.14, 1), rag("fffdf0", -0.4, 3.85, 1.45, 0.4, 0.5, 0.14, -1), rag("fffdf0", 0.7, 2.35, 1.45, 0.34, 0.45, 0.14, 1, true), rag("fffdf0", -0.7, 2.35, 1.45, 0.34, 0.45, 0.14, -1, true),
	{ "box", "ff4f9a", 0, 1.6, 1.75, 0.95, 1.9, 0.16, { rx = -0.12 } }, { "box", "ffd0e4", 0, 1.35, 1.8, 0.97, 0.3, 0.17, { rx = -0.12 } }, { "ball", "ffffff", 0, 1.55, 0, 3.4, 0.8, 2.7 },
	{ "ball", "ffffff", 1.75, 4.6, 0, 1.4, 1.1, 1.5, { g = "arm" } }, { "ball", "ffffff", -1.75, 4.6, 0, 1.4, 1.1, 1.5, { g = "arm2" } },
})

S.mower = {
	{ "box", "e23b2e", 0, 0.95, 0.2, 2.7, 0.9, 3.4 }, { "cyl", "33283c", 0, 1.55, 0.6, 1.4, 0.5, 1.4 }, { "ball", "ffd23e", 0, 1.85, 0.6, 0.6, 0.5, 0.6 },
	{ "cyl", "33283c", 1.35, 0.6, 1.4, 1.1, 0.4, 1.1, { rz = 1.571 } }, { "cyl", "33283c", -1.35, 0.6, 1.4, 1.1, 0.4, 1.1, { rz = 1.571 } },
	{ "cyl", "33283c", 1.35, 0.6, -1.1, 1.1, 0.4, 1.1, { rz = 1.571 } }, { "cyl", "33283c", -1.35, 0.6, -1.1, 1.1, 0.4, 1.1, { rz = 1.571 } },
	{ "cyl", "d5d3dd", 1, 2.1, -2.1, 0.22, 2.8, 0.22, { rx = -0.75 } }, { "cyl", "d5d3dd", -1, 2.1, -2.1, 0.22, 2.8, 0.22, { rx = -0.75 } }, { "cyl", "33283c", 0, 3.1, -3.05, 0.34, 2.3, 0.34, { rz = 1.571 } },
}
S.robot = {
	{ "ball", "4bd5f0", 0, 0.9, 0, 2.7, 1.5, 3.1 }, { "cyl", "33283c", 0, 0.45, 0, 3, 0.4, 3 }, { "ball", "fff6d8", 0.5, 1.2, 1.15, 0.6, 0.6, 0.4 }, { "ball", "fff6d8", -0.5, 1.2, 1.15, 0.6, 0.6, 0.4 },
	{ "ball", "2c1a33", 0.5, 1.2, 1.35, 0.28, 0.3, 0.2 }, { "ball", "2c1a33", -0.5, 1.2, 1.35, 0.28, 0.3, 0.2 }, { "cyl", "33283c", 0, 1.9, -0.4, 0.12, 0.9, 0.12 }, { "ball", "ff5a4a", 0, 2.4, -0.4, 0.4, 0.4, 0.4, { neon = true } },
}
S.ball = {
	{ "ball", "5a3fb8", 0, 1.7, 0, 3.4, 3.4, 3.4, { g = "roll" } }, { "ball", "1f1530", 0.35, 2.9, 0.95, 0.55, 0.5, 0.55, { g = "roll" } }, { "ball", "1f1530", -0.35, 2.9, 0.95, 0.55, 0.5, 0.55, { g = "roll" } }, { "ball", "1f1530", 0, 2.45, 1.45, 0.55, 0.55, 0.5, { g = "roll" } },
}
S.boombox = {
	{ "box", "e23b2e", 0, 1.4, 0, 4.2, 2.3, 1.5 }, { "cyl", "2c1a33", 1.2, 1.35, 0.75, 1.6, 0.2, 1.6, { rx = 1.571 } }, { "cyl", "2c1a33", -1.2, 1.35, 0.75, 1.6, 0.2, 1.6, { rx = 1.571 } },
	{ "cyl", "ffd23e", 1.2, 1.35, 0.85, 0.8, 0.2, 0.8, { rx = 1.571 } }, { "cyl", "ffd23e", -1.2, 1.35, 0.85, 0.8, 0.2, 0.8, { rx = 1.571 } }, { "box", "4bd5f0", 0, 2.05, 0.78, 1.0, 0.4, 0.1, { neon = true } },
	{ "box", "33283c", 0, 3.1, 0, 3.4, 0.25, 0.4 }, { "box", "33283c", 1.6, 2.8, 0, 0.25, 0.8, 0.4 }, { "box", "33283c", -1.6, 2.8, 0, 0.25, 0.8, 0.4 },
}
local function bird(body, wing, beak, k)
	return {
		{ "ball", body, 0, 4.3, 0, 1.15 * k, 1.05 * k, 1.8 * k }, { "ball", body, 0, 4.3 + 0.62 * k, 0.8 * k, 0.8 * k, 0.8 * k, 0.8 * k }, { "wedge", beak, 0, 4.3 + 0.55 * k, 1.35 * k, 0.25 * k, 0.25 * k, 0.5 * k, { ry = math.pi } },
		{ "ball", "2c1a33", 0.32 * k, 4.3 + 0.75 * k, 0.98 * k, 0.16 * k, 0.18 * k, 0.16 * k }, { "ball", "2c1a33", -0.32 * k, 4.3 + 0.75 * k, 0.98 * k, 0.16 * k, 0.18 * k, 0.16 * k },
		{ "ball", wing, 1.0 * k, 4.3 + 0.3 * k, -0.1, 1.6 * k, 0.22 * k, 1.1 * k, { g = "wing" } }, { "ball", wing, -1.0 * k, 4.3 + 0.3 * k, -0.1, 1.6 * k, 0.22 * k, 1.1 * k, { g = "wing2" } }, { "ball", wing, 0, 4.3, -1.1 * k, 0.8 * k, 0.2 * k, 1.1 * k },
	}
end
S.pigeon = bird("9aa3b8", "6f7891", "ffb03a", 1)
S.gull = bird("ffffff", "c9d3e0", "ffa51f", 1.6)
S.banana = {
	{ "ball", "ffe04a", 0, 0.5, 0, 0.8, 0.9, 0.8 }, { "ball", "ffd23e", 0.8, 0.22, 0, 1.6, 0.3, 0.7, { rz = -0.2 } }, { "ball", "ffd23e", -0.5, 0.22, 0.7, 1.6, 0.3, 0.7, { ry = 2.1, rz = -0.2 } }, { "ball", "ffd23e", -0.5, 0.22, -0.7, 1.6, 0.3, 0.7, { ry = -2.1, rz = -0.2 } }, { "ball", "7a5a1c", 0, 0.95, 0, 0.25, 0.4, 0.25 },
}
S.glob = { { "ball", "b6f04a", 0, 2.2, 0, 1.8, 1.8, 1.8, { neon = true } }, { "ball", "7fbf2a", 0, 2.2, -0.9, 1, 1, 1 } }
S.tyre = { { "cyl", "2c2536", 0, 2.2, 0, 4.4, 1.7, 4.4, { rz = 1.571, g = "roll" } }, { "cyl", "b9b3c4", 0, 2.2, 0, 2.1, 1.8, 2.1, { rz = 1.571, g = "roll" } }, { "box", "ffd23e", 0, 2.2, 0, 1.9, 0.4, 1.7, { g = "roll" } } }
S.coin = { { "cyl", "ffc31f", 0, 1.6, 0, 2, 0.4, 2, { rx = 1.571 } }, { "cyl", "e59a12", 0, 1.6, 0, 1.4, 0.48, 1.4, { rx = 1.571 } }, { "box", "ffe27a", 0, 1.6, 0, 0.6, 0.6, 0.56, { rz = 0.785 } } }
S.meal = { { "cyl", "fff8ec", 0, 0.4, 0, 3, 0.4, 3 }, { "ball", "c8702c", 0, 1.2, 0, 2.1, 1.5, 1.7 }, { "ball", "c8702c", 0.95, 1.0, 0.5, 1.0, 0.8, 0.7, { ry = -0.5 } }, { "cyl", "fff8ec", 1.6, 1.15, 0.85, 0.3, 0.9, 0.3, { rz = -1.2, ry = -0.5 } }, { "ball", "5fbf4a", -0.8, 0.8, 0.7, 0.8, 0.5, 0.8 }, { "ball", "e8432f", -0.4, 0.8, 1, 0.5, 0.5, 0.5 } }
S.toolbox = { { "box", "e23b2e", 0, 1, 0, 3.6, 1.7, 1.9 }, { "box", "8f2320", 0, 1.8, 0, 3.7, 0.3, 2 }, { "wedge", "f0553d", 0, 2.25, 0.5, 3.5, 0.6, 1, { ry = 0 } }, { "wedge", "f0553d", 0, 2.25, -0.5, 3.5, 0.6, 1, { ry = math.pi } }, { "box", "33283c", 0, 3.2, 0, 2.2, 0.3, 0.4 }, { "box", "d5d3dd", 1, 2.8, 0, 0.22, 0.9, 0.3 }, { "box", "d5d3dd", -1, 2.8, 0, 0.22, 0.9, 0.3 }, { "box", "ffc31f", 0.9, 1.5, 0.98, 0.5, 0.7, 0.2 }, { "box", "ffc31f", -0.9, 1.5, 0.98, 0.5, 0.7, 0.2 } }
S.crate = { { "box", "c98a4b", 0, 1.5, 0, 2.8, 2.8, 2.8 }, { "box", "9c6432", 0, 0.25, 0, 3, 0.45, 3 }, { "box", "9c6432", 0, 2.8, 0, 3, 0.45, 3 }, { "box", "9c6432", 0, 1.5, 1.43, 0.45, 3, 0.2, { rz = 0.75 } }, { "box", "9c6432", 0, 1.5, -1.43, 0.45, 3, 0.2, { rz = 0.75 } } }
S.bag = {
	{ "box", "d9a066", 0, 1.35, 0, 2.6, 2.7, 1.9 }, { "box", "e8b67e", 0, 2.55, 0, 2.7, 0.4, 2 }, { "ball", "e8432f", 0, 1.35, 0.92, 0.9, 0.9, 0.25 },
	{ "box", "e5a758", -0.7, 3.4, -0.2, 0.55, 2.3, 0.55, { rz = 0.28 } }, { "box", "f4f9ff", 0.75, 3.2, -0.2, 0.7, 1.4, 0.7 }, { "box", "4bd5f0", 0.75, 3.2, -0.2, 0.74, 0.4, 0.74 }, { "wedge", "f4f9ff", 0.75, 4.1, -0.2, 0.7, 0.4, 0.7 },
	{ "ball", "e8432f", 0.1, 3.05, 0.4, 0.95, 0.95, 0.95 }, { "ball", "5fbf4a", -0.05, 3.5, -0.5, 0.45, 1.6, 0.45 }, { "ball", "5fbf4a", 0.25, 3.4, -0.55, 0.45, 1.5, 0.45, { rz = -0.4 } },
}
S.chute = { { "ball", "ffffff", 0, 8.4, 0, 6.4, 3, 6.4 }, { "ball", "tint", 0, 8.5, 0, 3.2, 3.05, 6.45 }, { "cyl", "fff8ec", 1.4, 5.7, 0, 0.1, 5, 0.1, { rz = -0.5 } }, { "cyl", "fff8ec", -1.4, 5.7, 0, 0.1, 5, 0.1, { rz = 0.5 } }, { "cyl", "fff8ec", 0, 5.7, 1.4, 0.1, 5, 0.1, { rx = 0.5 } }, { "cyl", "fff8ec", 0, 5.7, -1.4, 0.1, 5, 0.1, { rx = -0.5 } } }
S.nail = {
	{ "box", "e23b2e", 0, 0.8, 0.5, 0.8, 0.9, 2.2 }, { "box", "33283c", 0, 0.8, 1.85, 0.4, 0.45, 0.7 }, { "box", "33283c", 0, 0, 0, 0.55, 1.2, 0.6, { rx = 0.2 } }, { "box", "ffd23e", 0, 0.15, 0.95, 0.45, 1.1, 0.7 },
}
S.coffee = { { "cyl", "fff8ec", 0, 1.3, 0, 1.7, 2.4, 1.7 }, { "cyl", "8a5a3a", 0, 1.3, 0, 1.8, 0.9, 1.8 }, { "cyl", "33283c", 0, 2.6, 0, 1.9, 0.3, 1.9 } }
S.battery = { { "cyl", "33283c", 0, 1.2, 0, 1.6, 2.4, 1.6 }, { "cyl", "9be05a", 0, 1.7, 0, 1.66, 1, 1.66 }, { "cyl", "ffc31f", 0, 2.55, 0, 0.7, 0.3, 0.7 } }
S.fuel = { { "box", "e23b2e", 0, 1.3, 0, 2.2, 2.4, 1.2 }, { "box", "8f2320", 0, 1.3, 0.62, 1.2, 0.3, 0.1, { rz = 0.78 } }, { "box", "8f2320", 0, 1.3, 0.62, 1.2, 0.3, 0.1, { rz = -0.78 } }, { "cyl", "ffd23e", 0.9, 2.8, 0, 0.4, 1.2, 0.4, { rz = -0.6 } }, { "box", "8f2320", -0.2, 2.75, 0, 1.2, 0.3, 0.4 } }
S.powder = { { "cyl", "9c6432", 0, 1.2, 0, 2, 2.4, 2 }, { "cyl", "33283c", 0, 0.6, 0, 2.1, 0.25, 2.1 }, { "cyl", "33283c", 0, 1.8, 0, 2.1, 0.25, 2.1 }, { "ball", "ffd23e", 0.3, 2.9, 0, 0.5, 0.6, 0.5, { neon = true } } }
S.shoes = { { "box", "4f8fd6", 0, 0.8, 0.3, 1.2, 1, 2.8 }, { "box", "fff8ec", 0, 0.25, 0.3, 1.3, 0.35, 2.9 }, { "box", "4f8fd6", 0, 1.5, -0.6, 1.2, 1.3, 1.1 }, { "box", "fff8ec", 0, 1.25, 0.6, 0.9, 0.15, 0.9 } }
S.vest = { { "box", "4a6fd0", 0, 1.4, 0, 2.4, 2.6, 1.2 }, { "box", "ffd23e", 0, 1.3, 0.62, 2.2, 0.3, 0.1 }, { "box", "2c1a33", 0, 1.4, 0.62, 0.15, 2.4, 0.12 }, { "ball", "fff8ec", 0, 2.7, 0.25, 0.9, 0.7, 0.9 } }
S.kit = { { "box", "fff8ec", 0, 1.1, 0, 2.8, 2, 1.2 }, { "box", "e23b2e", 0, 1.1, 0.62, 1.2, 0.4, 0.12 }, { "box", "e23b2e", 0, 1.1, 0.62, 0.4, 1.2, 0.12 }, { "box", "d5d3dd", 0, 2.3, 0, 1.2, 0.25, 0.4 } }
S.clover = { { "ball", "4fb84a", 0.55, 2, 0, 1.2, 1.2, 0.5 }, { "ball", "5fcf55", -0.55, 2, 0, 1.2, 1.2, 0.5 }, { "ball", "5fcf55", 0.55, 1, 0, 1.2, 1.2, 0.5 }, { "ball", "4fb84a", -0.55, 1, 0, 1.2, 1.2, 0.5 }, { "cyl", "3a8a3a", 0.15, 0.1, 0, 0.2, 1.4, 0.2, { rz = 0.2 } } }
S.hardhat = { { "ball", "ffc31f", 0, 0.9, 0, 2.6, 2.4, 2.8 }, { "cyl", "ffc31f", 0, 0.7, 0.2, 3.1, 0.2, 3.4 }, { "box", "f59f1a", 0, 1.9, 0, 0.4, 0.4, 2 } }
S.woolhat = { { "ball", "e8432f", 0, 1, 0, 2.6, 2.6, 2.6 }, { "cyl", "fff6e6", 0, 0.5, 0, 2.8, 0.7, 2.8 }, { "ball", "fff6e6", 0, 2.5, 0, 1, 1, 1 } }
S.workgloves = {} S.boxgloves = {} S.wellies = {}
flip(S.workgloves, { "box", "d9a066", 0.9, 1.6, 0, 1.2, 1.9, 0.6 }) flip(S.workgloves, { "box", "2f8f8a", 0.9, 0.4, 0, 1.3, 0.6, 0.7 })
flip(S.boxgloves, { "ball", "e8432f", 0.95, 1.8, 0, 1.7, 2, 1.7 }) flip(S.boxgloves, { "cyl", "fff6e6", 0.95, 0.5, 0, 1.1, 0.9, 1.1 })
flip(S.wellies, { "cyl", "3fa66a", 0.75, 1.5, -0.3, 1.1, 2, 1.1 }) flip(S.wellies, { "ball", "3fa66a", 0.75, 0.5, 0.4, 1.2, 1, 1.8 }) flip(S.wellies, { "box", "2c1a33", 0.75, 0.1, 0.2, 1.2, 0.2, 2.1 })
S.raincoat = { { "ball", "ffc62e", 0, 1.4, 0, 2.6, 3, 1.7 }, { "ball", "f0ae17", 0, 3, -0.2, 1.5, 1.5, 1.5 }, { "ball", "2c1a33", 0, 3, 0.25, 1, 1, 0.9 } }
S.toolbelt = { { "cyl", "8a5a3a", 0, 1.5, 0, 3.2, 0.6, 2.8 }, { "box", "ffc31f", 0, 1.5, 1.4, 0.8, 0.7, 0.3 }, { "box", "b8703f", 1.1, 1, 1.2, 0.9, 1.2, 0.5 }, { "box", "b8703f", -1.1, 1, 1.2, 0.9, 1.2, 0.5 } }
S.lunchbox = { { "box", "4bb0c9", 0, 1.1, 0, 2.8, 2, 1.4 }, { "box", "33283c", 0, 2.4, 0, 1.2, 0.3, 0.3 }, { "ball", "e8432f", 0, 1, 0.7, 0.8, 0.8, 0.2 } }
S.bolt = { { "cyl", "b9b3c4", 0, 2.4, 0, 2.2, 0.7, 2.2 }, { "cyl", "8a96a3", 0, 1.1, 0, 1.1, 2.2, 1.1 } }
local function key(c)
	return { { "cyl", c, 0, 2.7, 0, 1.6, 0.5, 1.6, { rx = 1.571 } }, { "cyl", "2c1a33", 0, 2.7, 0, 0.7, 0.55, 0.7, { rx = 1.571 } }, { "cyl", c, 0, 1.1, 0, 0.4, 2, 0.4 }, { "box", c, 0.4, 0.4, 0, 0.7, 0.35, 0.3 } }
end
S.woodkey, S.goldkey = key("c98a4b"), key("ffc31f")
S.snowball = { { "ball", "eef7ff", 0, 2.7, 0, 5.2, 5.2, 5.2, { g = "roll" } }, { "ball", "c3dcf5", 0, 4.6, 1, 1.4, 1.4, 1.4, { g = "roll" } } }
S.star = { { "box", "ffd23e", 0, 2.2, 0, 1.5, 1.5, 0.6 }, { "box", "ffd23e", 0, 2.2, 0, 1.5, 1.5, 0.6, { rz = 0.785 } } }
S.rocket = { { "cyl", "e8432f", 0, 2.2, 0, 1, 1.9, 1 }, { "cyl", "fff6e6", 0, 2.3, 0, 1.05, 0.4, 1.05 }, { "ball", "4bd5f0", 0, 3.3, 0, 1, 1.4, 1 } }
S.dog = { { "ball", "e0a35c", 0, 1.5, 0, 1.4, 1.4, 2.8 }, { "ball", "e0a35c", 0, 2.6, 1.3, 1.5, 1.4, 1.5 }, { "ball", "fff6e6", 0, 2.3, 2, 0.8, 0.7, 0.9 }, { "ball", "2c1a33", 0, 2.5, 2.45, 0.35, 0.3, 0.3 }, { "cyl", "e0a35c", 0.45, 0.5, 0.8, 0.4, 1, 0.4 }, { "cyl", "e0a35c", -0.45, 0.5, 0.8, 0.4, 1, 0.4 }, { "cyl", "e0a35c", 0.45, 0.5, -0.8, 0.4, 1, 0.4 }, { "cyl", "e0a35c", -0.45, 0.5, -0.8, 0.4, 1, 0.4 }, { "ball", "a8683a", 0.75, 2.6, 1.2, 0.4, 1.1, 0.6 }, { "ball", "a8683a", -0.75, 2.6, 1.2, 0.4, 1.1, 0.6 } }
S.van = { { "box", "fff6e6", -1, 5, 0, 13, 6.5, 7 }, { "box", "ff9ac0", 6.5, 4, 0, 4, 4.5, 6.8 }, { "ball", "ff6fae", 0, 9.6, 0, 3, 3, 3 }, { "cyl", "2c2433", 5, 1.3, 0, 2.6, 7.4, 2.6, { rx = 1.571 } }, { "cyl", "2c2433", -5, 1.3, 0, 2.6, 7.4, 2.6, { rx = 1.571 } } }
S.board = { { "box", "4bd5f0", 0, 0.7, 0, 1.4, 0.2, 4 }, { "cyl", "ff6fae", 0, 0.3, 1.1, 0.6, 1.3, 0.6, { rz = 1.571 } }, { "cyl", "ff6fae", 0, 0.3, -1.1, 0.6, 1.3, 0.6, { rz = 1.571 } } }
S.gnome = { { "cyl", "4d8fd6", 0, 1.2, 0, 2.2, 2, 2.2 }, { "ball", "ffd0a8", 0, 2.8, 0, 1.6, 1.6, 1.6 }, { "ball", "ffffff", 0, 2.1, 0.7, 1.4, 1.7, 1 }, { "cyl", "e8432f", 0, 3.7, 0, 1.8, 0.8, 1.8 }, { "cyl", "e8432f", 0, 4.5, 0, 1.1, 1, 1.1 }, { "ball", "ff9a86", 0, 2.8, 0.85, 0.5, 0.5, 0.5 } }
S.soda = { { "cyl", "4bd5f0", 0, 1.5, 0, 2, 2.6, 2 }, { "cyl", "fff6e6", 0, 1.5, 0, 2.05, 0.9, 2.05 }, { "ball", "e9fbff", 0, 3.2, 0, 1, 1, 1 } }
S.pot = { { "cyl", "d9693f", 0, 0.8, 0, 2.2, 1.6, 2.2 }, { "cyl", "3f9a4a", 0, 2.3, 0, 0.3, 1.6, 0.3 }, { "ball", "ff6fae", 0, 3.4, 0, 1.6, 1, 1.6 }, { "ball", "ffd23e", 0, 3.6, 0, 0.8, 0.7, 0.8 } }
local function pet(body, head, extra) -- the simple buddies: a round body, a round head, eyes
	local out = { { "ball", body, 0, 1.2, 0, 1.6, 1.5, 2.4 }, { "ball", head, 0, 2.1, 1.1, 1.4, 1.3, 1.3 }, { "ball", "2c1a33", 0.35, 2.3, 1.7, 0.25, 0.3, 0.2 }, { "ball", "2c1a33", -0.35, 2.3, 1.7, 0.25, 0.3, 0.2 } }
	for _, q in extra do
		table.insert(out, q)
	end
	return out
end
S.cat = pet("8d93ad", "8d93ad", { { "box", "8d93ad", 0.4, 2.9, 1, 0.4, 0.6, 0.3 }, { "box", "8d93ad", -0.4, 2.9, 1, 0.4, 0.6, 0.3 }, { "cyl", "5c617d", 0, 2, -1.2, 0.3, 1.6, 0.3 } })
S.hedgehog = pet("6b4a3a", "ecc9a0", { { "cyl", "ff8a1f", 0, 3, 1, 0.7, 0.9, 0.7 }, { "ball", "2c1a33", 0, 2, 1.85, 0.3, 0.3, 0.3 } })
S.raccoon = pet("8b8794", "8b8794", { { "box", "3b3546", 0, 2.3, 1.55, 1.2, 0.4, 0.4 }, { "box", "e0a35c", 0, 2.3, -0.2, 1, 0.9, 0.9 }, { "ball", "3b3546", 0, 1.7, -1.5, 0.7, 0.7, 1.3 } })
S.tortoise = pet("3f8f7a", "8fbf5a", { { "cyl", "ffd23e", 0, 0.9, 0, 2.4, 0.4, 2.4 } })
S.duck = pet("ffd23e", "ffd23e", { { "box", "ff8a1f", 0, 2, 1.95, 0.7, 0.25, 0.5 } })
S.parcel = { { "box", "d9a56b", 0, 1.1, 0, 2.6, 2.1, 2.1 }, { "box", "ff6fae", 0, 1.1, 0, 0.5, 2.2, 2.2 }, { "box", "ff6fae", 0, 1.1, 0, 2.7, 2.2, 0.5 } }
S.hatcone = { { "box", "ff7a1f", 0, 0, 0, 1.7, 0.15, 1.7 }, { "cyl", "ff8a1f", 0, 0.4, 0, 1, 0.8, 1 }, { "cyl", "fff6e6", 0, 0.9, 0, 0.7, 0.3, 0.7 }, { "cyl", "ff8a1f", 0, 1.25, 0, 0.4, 0.5, 0.4 } }
S.hatpan = { { "cyl", "3b3546", 0, 0.1, 0, 1.9, 0.35, 1.9 }, { "box", "e8432f", 0, 0.1, -1.6, 0.2, 0.2, 1.4 }, { "ball", "ffc31f", 0, 0.3, 0, 0.5, 0.3, 0.5 } }
S.hatparty = { { "cyl", "ff6fae", 0, 0.3, 0, 1.1, 0.7, 1.1 }, { "cyl", "ffd23e", 0, 0.85, 0, 0.7, 0.4, 0.7 }, { "cyl", "ff6fae", 0, 1.2, 0, 0.35, 0.4, 0.35 }, { "ball", "ffd23e", 0, 1.5, 0, 0.5, 0.5, 0.5 } }
S.hatlamp = { { "cyl", "ffe07a", 0, 0, 0, 2, 0.6, 2 }, { "cyl", "ffe07a", 0, 0.5, 0, 1.4, 0.5, 1.4 }, { "cyl", "e8432f", 0, -0.3, 0, 2.1, 0.12, 2.1 } }
S.hatbananas = { { "cyl", "57b85a", 0, 0, 0, 1.5, 0.2, 1.5 }, { "box", "ffd23e", 0.6, 0.45, 0, 0.25, 0.8, 0.25 }, { "box", "ffd23e", -0.6, 0.45, 0, 0.25, 0.8, 0.25 }, { "box", "ffd23e", 0, 0.45, 0.6, 0.25, 0.8, 0.25 }, { "box", "ffd23e", 0, 0.45, -0.6, 0.25, 0.8, 0.25 } }
S.hatpropeller = { { "ball", "4d8fd6", 0, 0, 0, 1.5, 1.2, 1.5 }, { "cyl", "8390a5", 0, 0.7, 0, 0.1, 0.4, 0.1 }, { "box", "ffd23e", 0, 0.9, 0, 1.8, 0.08, 0.25 } }
S.hatfish = { { "ball", "aee6f7", 0, 0.5, 0, 1.7, 1.3, 1.7 }, { "ball", "ff8a1f", 0, 0.5, 0.75, 0.6, 0.4, 0.3 } }
S.hatnightcap = { { "cyl", "fff6e6", 0, 0, 0, 1.7, 0.3, 1.7 }, { "ball", "5a4a9a", 0, 0.4, 0, 1.3, 1.4, 1.3 }, { "ball", "ffd23e", 0.8, 0.5, 0, 0.4, 0.4, 0.4 } }
S.hatcrown = { { "cyl", "ffc31f", 0, 0.15, 0, 1.6, 0.45, 1.6 }, { "ball", "c9264e", 0, 0.35, 0, 1.3, 0.9, 1.3 }, { "box", "ffc31f", 0.7, 0.6, 0, 0.2, 0.6, 0.3 }, { "box", "ffc31f", -0.7, 0.6, 0, 0.2, 0.6, 0.3 }, { "box", "ffc31f", 0, 0.6, 0.7, 0.3, 0.6, 0.2 } }
S.record = { { "cyl", "1c1430", 0, 2.2, 0, 2.4, 0.2, 2.4 }, { "cyl", "4bf0e0", 0, 2.2, 0, 1, 0.24, 1 } }
S.hatphones = { { "box", "ffe27a", 0, 0.15, 0, 1.5, 0.15, 0.25 }, { "box", "ff5fb0", 0.75, -0.5, 0, 0.3, 0.8, 0.7 }, { "box", "ff5fb0", -0.75, -0.5, 0, 0.3, 0.8, 0.7 } }
S.hatdetective = { { "cyl", "7a5230", 0, 0, 0, 2.1, 0.1, 2.1 }, { "cyl", "7a5230", 0, 0.35, 0, 1.35, 0.65, 1.35 }, { "cyl", "e8432f", 0, 0.14, 0, 1.4, 0.18, 1.4 } }
S.bee = { { "ball", "ffc62e", 0, 2.2, 0, 1.4, 1.4, 2 }, { "ball", "33283c", 0, 2.2, 1, 1, 1, 1 }, { "box", "cfeffa", 0, 3, 0, 2.4, 0.1, 0.9 } }
S.spark = { { "ball", "8fe9ff", 0, 2.2, 0, 1.4, 1.4, 1.4 }, { "box", "fff6a0", 0, 2.2, 0, 2.4, 0.3, 0.3 }, { "box", "fff6a0", 0, 2.2, 0, 0.3, 0.3, 2.4 } }
S.medal = { { "cyl", "ffc31f", 0, 2.2, 0, 2.4, 0.3, 2.4 }, { "cyl", "e8432f", 0, 2.2, 0, 1.1, 0.36, 1.1 } }
S.hatstars = { { "cyl", "ff6fae", 0, 0, 0, 1.6, 0.25, 1.6 }, { "box", "d5d3dd", 0.4, 0.6, 0, 0.08, 1, 0.08, { rz = -0.3 } }, { "box", "d5d3dd", -0.4, 0.6, 0, 0.08, 1, 0.08, { rz = 0.3 } }, { "ball", "ffc62e", 0.6, 1.3, 0, 0.6, 0.6, 0.3 }, { "ball", "ffc62e", -0.6, 1.3, 0, 0.6, 0.6, 0.3 } }
S.hatdisco = { { "ball", "cfd6e6", 0, 0.55, 0, 1.8, 1.8, 1.8 }, { "ball", "ff8fc0", 0.4, 0.8, 0.5, 0.6, 0.6, 0.6 }, { "ball", "4bd5f0", -0.4, 0.4, 0.55, 0.6, 0.6, 0.6 }, { "cyl", "ffc62e", 0, 1.5, 0, 0.4, 0.2, 0.4 } }
S.hatcake = { { "cyl", "fff6e6", 0, 0, 0, 2, 0.15, 2 }, { "cyl", "ff8fc0", 0, 0.35, 0, 1.7, 0.6, 1.7 }, { "cyl", "fff6e6", 0, 0.9, 0, 1.2, 0.5, 1.2 }, { "cyl", "4bd5f0", 0, 1.35, 0, 0.15, 0.5, 0.15 }, { "ball", "ffc62e", 0, 1.7, 0, 0.22, 0.32, 0.22 } }
S.hattrophy = { { "cyl", "5a4366", 0, 0.05, 0, 1.2, 0.3, 1.2 }, { "cyl", "ffc62e", 0, 0.45, 0, 0.35, 0.6, 0.35 }, { "ball", "ffc62e", 0, 1.2, 0, 1.4, 1.3, 1.4 }, { "cyl", "ffe07a", 0, 1.6, 0, 1.45, 0.15, 1.45 }, { "box", "ffc62e", 0.85, 1.25, 0, 0.35, 0.6, 0.15 }, { "box", "ffc62e", -0.85, 1.25, 0, 0.35, 0.6, 0.15 } }
-- The hats of the seasons
S.hatsnowman = { { "ball", "f4f9ff", 0, 0.38, 0, 1.45, 1.05, 1.4 }, { "ball", "f4f9ff", 0, 1.08, 0, 0.95, 0.9, 0.9 }, { "cyl", "e8432f", 0, 0.78, 0, 0.95, 0.16, 0.95 }, { "box", "ff8a2e", 0, 1.06, 0.6, 0.12, 0.12, 0.35 }, { "cyl", "4a3f6a", 0, 1.46, 0, 0.9, 0.06, 0.9 }, { "cyl", "4a3f6a", 0, 1.68, 0, 0.55, 0.4, 0.55 } }
S.haticecream = { { "ball", "ffb0cf", 0, 0.25, 0, 1.9, 0.9, 1.9 }, { "cyl", "e8a95a", 0, 0.8, 0, 1.2, 0.5, 1.2 }, { "cyl", "e8a95a", 0, 1.25, 0, 0.8, 0.45, 0.8 }, { "cyl", "e8a95a", 0, 1.65, 0, 0.4, 0.4, 0.4 } }
S.hatflowerpot = { { "cyl", "d9693f", 0, 0.25, 0, 1.4, 0.65, 1.4 }, { "cyl", "d9693f", 0, 0.62, 0, 1.75, 0.2, 1.75 }, { "box", "4fa84e", 0, 1, 0, 0.1, 0.7, 0.1 }, { "ball", "ffc62e", 0, 1.45, 0.05, 0.75, 0.75, 0.25 }, { "ball", "8a5a3a", 0, 1.45, 0.16, 0.3, 0.3, 0.2 } }
S.hatlights = { { "cyl", "3a3560", 0, 0, 0, 1.7, 0.16, 1.7 }, { "ball", "ffd23e", 0.8, 0.3, 0, 0.24, 0.4, 0.24 }, { "ball", "ff6fae", 0, 0.3, 0.8, 0.24, 0.4, 0.24 }, { "ball", "4bd5f0", -0.8, 0.3, 0, 0.24, 0.4, 0.24 }, { "ball", "9be05a", 0, 0.3, -0.8, 0.24, 0.4, 0.24 }, { "ball", "ffc31f", 0, 1.1, 0, 0.7, 0.7, 0.25 } }
S.hatsandcastle = { { "box", "f2cf8a", 0, 0.2, 0, 1.45, 0.55, 1.25 }, { "cyl", "f2cf8a", 0, 0.6, 0, 0.85, 1.1, 0.85 }, { "cyl", "f2cf8a", 0.66, 0.35, 0.5, 0.5, 0.8, 0.5 }, { "cyl", "f2cf8a", -0.66, 0.35, 0.5, 0.5, 0.8, 0.5 }, { "cyl", "f2cf8a", 0.66, 0.35, -0.5, 0.5, 0.8, 0.5 }, { "cyl", "f2cf8a", -0.66, 0.35, -0.5, 0.5, 0.8, 0.5 }, { "box", "e8432f", 0.22, 1.62, 0, 0.42, 0.22, 0.05 } }
S.hattoadstool = { { "ball", "d98a2b", 0, 0.35, 0, 2.1, 1.5, 2.1 }, { "cyl", "fff8ec", 0, 0, 0, 1.3, 0.2, 1.3 }, { "ball", "fff1d6", 0.35, 0.85, 0.5, 0.35, 0.25, 0.35 }, { "ball", "fff1d6", -0.5, 0.8, 0.3, 0.3, 0.25, 0.3 }, { "ball", "fff1d6", 0, 0.55, 0.95, 0.3, 0.3, 0.2 } }
S.hatmayor = { { "cyl", "c9a23e", 0, 0, 0, 2.2, 0.12, 2.2 }, { "cyl", "ffc62e", 0, 0.6, 0, 1.5, 1.1, 1.5 }, { "cyl", "5a2a5a", 0, 0.18, 0, 1.54, 0.22, 1.54 } }
S.hose = { { "cyl", "3fae5a", 0, 0.4, 0, 2.8, 0.6, 2.8 }, { "cyl", "57c46a", 0, 1, 0, 2.6, 0.6, 2.6 }, { "cyl", "ffc31f", 0.8, 2, 1.6, 0.7, 1.2, 0.7, { rx = 1.1 } } }
S.tramp = { { "cyl", "ff5d7e", 0, 1.3, 0, 5.4, 0.4, 5.4 }, { "cyl", "4a3f78", 0, 1.5, 0, 4.4, 0.15, 4.4 }, { "cyl", "8390a5", 0, 0.6, 0, 3.6, 1.1, 3.6 } }
-- Old Crookwood: a hollow tree. A club of a fist on the right, branches with autumn leaves, moss, a bird's nest on top, a park bench stuck in the back
S.oak = zombie({ big = true, eye = "ffc42a", look = "4a2740", skin = "a8683f", shirt = "8a5236", belly = "6e4034", pants = "7a4a36", shoe = "6e4034", glove = "8a5236", hip = 1.5, top = 5, lean = 0.25, arm = 1.15, head = 1.6, hy = 5.4, hz = 0.95, arms = { "hang", "hang" }, right = { arm = 1.7, fore = "a8683f" }, hat = {
	{ "box", "9ed62e", 0.34, 0.5, 0.62, 0.72, 0.16, 0.16, { rz = 0.5 } }, { "box", "9ed62e", -0.34, 0.5, 0.62, 0.72, 0.16, 0.16, { rz = -0.5 } }, rag("9ed62e", 0.2, -0.8, 0.62, 0.4, 0.75, 0.2, 1), rag("9ed62e", -0.2, -0.8, 0.62, 0.4, 0.95, 0.2, -1), { "cyl", "d8a24a", 0, 0.68, 0, 1.0, 0.24, 1.0 }, { "ball", "2f7ff0", 0.05, 0.95, 0.1, 0.42, 0.42, 0.42 },
	limb("box", "8a5236", { 0.4, 0.5, -0.3 }, { 1.7, 1.2, -0.5 }, 0.24, 0.24), limb("box", "8a5236", { -0.4, 0.5, -0.3 }, { -1.7, 1.3, -0.5 }, 0.24, 0.24), limb("box", "8a5236", { 0.3, 0.6, -0.4 }, { 0.8, 1.8, -0.9 }, 0.22, 0.22), limb("box", "8a5236", { -0.3, 0.6, -0.4 }, { -0.7, 1.9, -0.9 }, 0.22, 0.22),
	{ "box", "ff8a1c", 1.75, 1.3, -0.5, 0.5, 0.5, 0.12, { rz = 0.8 } }, { "box", "ffc42a", -1.75, 1.4, -0.5, 0.5, 0.5, 0.12, { rz = 0.7 } }, { "box", "ffc42a", 0.85, 1.95, -0.9, 0.5, 0.5, 0.12, { rz = 0.6 } }, { "box", "ff8a1c", -0.75, 2.05, -0.9, 0.5, 0.5, 0.12, { rz = 0.9 } },
}, hold = { nil, { { "ball", "b8743f", 0, -0.7, 0.2, 2.1, 2.2, 1.9 }, spike("f3c98a", { -0.8, -0.6, 0.2 }, { -1.7, -0.1, 0.3 }, 0.6, 0.5) } } }, 1.55, {
	{ "box", "f3c98a", 0.1, 2.9, 1.05, 0.8, 0.8, 0.16, { rz = 0.785 } }, { "box", "9ed62e", 0, 5.0, -0.2, 3.6, 0.4, 1.5 }, { "ball", "f0459a", -1.5, 5.4, 0, 0.7, 0.5, 0.7 }, { "box", "22c3c0", 1.0, 5.6, -1.3, 2.6, 0.3, 0.16, { rz = 0.25 } }, { "box", "22c3c0", 1.0, 5.1, -1.3, 2.6, 0.3, 0.16, { rz = 0.25 } },
})
-- Old Slobber: a purple toad as wide as a manhole. A road cone for a hat, the drain and its pipes on his back, slime, the tongue out
S.slobber = zombie({ big = true, round = true, eyes = false, skin = "8f5cf0", shirt = "8f5cf0", pants = "7a48dc", shoe = "b4f522", glove = "b4f522", hip = 1.1, top = 3.9, lean = 0.2, arm = 1.4, puff = true, sleeve = "8f5cf0", head = 1.7, hy = 4.4, hz = 1.0, arms = { "low", "low" }, hat = {
	{ "ball", "8f5cf0", 0, 0.05, 0, 2.3, 1.1, 1.7 }, { "ball", "8f5cf0", 0.62, 0.5, 0.35, 0.9, 0.85, 0.8 }, { "ball", "8f5cf0", -0.62, 0.5, 0.35, 0.9, 0.85, 0.8 }, { "ball", "ffb52e", 0.62, 0.48, 0.6, 0.62, 0.55, 0.5 }, { "ball", "ffb52e", -0.62, 0.48, 0.6, 0.62, 0.55, 0.5 }, { "box", "2a1a3a", 0.6, 0.46, 0.84, 0.3, 0.14, 0.08 }, { "box", "2a1a3a", -0.6, 0.46, 0.84, 0.3, 0.14, 0.08 },
	{ "box", "3a1430", 0, -0.4, 0.35, 1.9, 0.26, 1.0 }, { "box", "ff5c9a", 0.1, -0.5, 0.95, 0.55, 0.14, 0.6, { rx = 0.4 } }, { "box", "ff5c9a", 0.1, -0.95, 1.15, 0.55, 0.8, 0.14 }, { "box", "ff7a1a", 0, 0.62, -0.15, 0.85, 0.1, 0.85 }, limb("wedge", "ff7a1a", { 0, 0.6, -0.15 }, { 0, 1.45, -0.15 }, 0.55, 0.55), { "box", "ffffff", 0, 0.92, -0.17, 0.46, 0.18, 0.46 }, rag("b4f522", 0.85, -0.3, 0.75, 0.22, 0.6, 0.14, 1), rag("b4f522", -0.8, -0.3, 0.75, 0.22, 0.75, 0.14, -1),
} }, 1.9, {
	{ "ball", "ffe39a", 0, 2.1, 0.75, 3.0, 2.5, 2.4 }, { "cyl", "56607e", 0, 3.6, -1.3, 2.9, 0.3, 2.9, { rx = -0.9 } }, { "cyl", "b4f522", 0, 3.7, -1.42, 2.1, 0.2, 2.1, { rx = -0.9 } }, limb("cyl", "22b0c0", { 0.9, 3.8, -1.4 }, { 1.0, 6.6, -1.9 }, 0.75, 0.75), { "ball", "b4f522", 1.0, 6.6, -1.9, 0.7, 0.5, 0.7 }, limb("cyl", "d9753a", { -1.0, 3.6, -1.5 }, { -1.5, 5.6, -2.0 }, 0.7, 0.7), { "ball", "b4f522", -1.5, 5.6, -2.0, 0.65, 0.5, 0.65 },
})
S.acorn = { { "ball", "c98a3a", 0, 1.5, 0, 2.7, 3, 2.7 }, { "cyl", "7a4a28", 0, 2.5, 0, 3.1, 0.9, 3.1 }, { "cyl", "5e3820", 0, 3.1, 0, 1.9, 0.5, 1.9 }, { "box", "5e3820", 0, 3.6, 0, 0.4, 0.8, 0.4, { rz = 0.3 } } }
S.sapling = { { "box", "7a4a28", 0, 1.1, 0, 0.5, 2.4, 0.5, { rz = 0.08 } }, { "box", "9be05a", 0.7, 2.3, 0, 1.4, 0.22, 0.8, { rz = 0.5 } }, { "box", "7cc63e", -0.7, 2.4, 0, 1.4, 0.22, 0.8, { rz = -0.5 } }, { "box", "ffdf3a", 0.18, 1.5, 0.28, 0.2, 0.2, 0.1, { neon = true } }, { "box", "ffdf3a", -0.18, 1.5, 0.28, 0.2, 0.2, 0.1, { neon = true } } }
S.slime = { { "cyl", "6fae2c", 0, 0.1, 0, 10, 0.15, 10 }, { "cyl", "9be04a", 0.6, 0.15, 0.3, 7, 0.15, 7 }, { "ball", "c8f27a", -1.6, 0.25, 1.2, 1.3, 0.5, 1.3 } }
S.kite = { { "box", "7a5af0", 0, 0, 0, 2.8, 0.15, 2.8, { ry = 0.785 } }, { "box", "ffe04a", 0, 0.12, 0, 0.5, 0.15, 2.2, { ry = 0.4 } }, { "box", "ff5d7e", 0, 0, -3, 0.9, 0.2, 0.5 }, { "box", "ffc31f", 0, 0, -4.4, 0.9, 0.2, 0.5 } }
S.vacuum = { { "ball", "2fa58c", 0, 1.5, 0, 3, 2.4, 3.6 }, { "ball", "ff8a4c", 0, 3, -1.8, 2.4, 2.7, 2.4 }, { "cyl", "ffc31f", 0, 1.1, 2.9, 2.4, 1.6, 2.4, { rx = 1.571 } } }
S.lantern = { { "cyl", "3f4a6a", 0, 0.3, 0, 2.4, 0.6, 2.4 }, { "cyl", "3f4a6a", 0, 3.6, 0, 0.5, 6, 0.5 }, { "ball", "ffe99a", 0, 7.4, 0, 2, 2, 2 }, { "cyl", "e8432f", 0, 8.6, 0, 2.2, 0.4, 2.2 } }
S.stand = { { "box", "ffd23e", 0, 1.7, 2, 8.6, 3.2, 0.4 }, { "box", "c98a4b", 0, 3.4, 1.5, 9.4, 0.4, 2.4 }, { "box", "ff5d7e", 0, 8, 0, 9.8, 0.3, 5.6 }, { "box", "fff6e6", 4.2, 4, 0, 0.4, 8, 0.4 }, { "box", "fff6e6", -4.2, 4, 0, 0.4, 8, 0.4 }, { "ball", "ffd23e", 0, 9.7, 0, 3.6, 2.8, 2.8 } }
S.fountain = { { "cyl", "e9dcc8", 0, 1, 0, 14, 2, 14 }, { "cyl", "4bc0ea", 0, 1.1, 0, 12.4, 2, 12.4 }, { "cyl", "e9dcc8", 0, 3.4, 0, 2, 5, 2 }, { "cyl", "e9dcc8", 0, 5.8, 0, 6.5, 0.7, 6.5 }, { "ball", "8fe3ff", 0, 7.8, 0, 2, 4, 2 } }
S.boat = { { "ball", "e8432f", 0, 2.4, 0, 7.4, 5, 16 }, { "ball", "c98a4b", 0, 3.6, 0, 6.8, 1.4, 15 }, { "box", "fff6e6", 0, 5.8, -1.2, 4, 3.4, 4.4 }, { "box", "2f8fd6", 0, 7.7, -1.2, 4.8, 0.5, 5.2 }, { "cyl", "ffc31f", 0, 9, -1.8, 1.7, 2.5, 1.7 } }
S.carousel = { { "cyl", "8a4fd0", 0, 0.6, 0, 18, 1.2, 18 }, { "cyl", "ffd23e", 0, 5.6, 0, 4, 9, 4 }, { "cyl", "ff5d7e", 0, 11, 0, 18.6, 1.4, 18.6 }, { "cyl", "fff6e6", 0, 12.6, 0, 12, 2, 12 }, { "cyl", "ff5d7e", 0, 14.4, 0, 6, 1.8, 6 } }
S.container = { { "box", "ffffff", 0, 2.85, 0, 5.2, 5.6, 12.4 } }
S.gazebo = { { "cyl", "e9dcc8", 0, 0.5, 0, 16, 1, 16 }, { "box", "fff6e6", 5, 5, 5, 0.6, 8, 0.6 }, { "box", "fff6e6", -5, 5, 5, 0.6, 8, 0.6 }, { "box", "fff6e6", 5, 5, -5, 0.6, 8, 0.6 }, { "box", "fff6e6", -5, 5, -5, 0.6, 8, 0.6 }, { "cyl", "ff9fc8", 0, 9.6, 0, 17, 1.4, 17 }, { "cyl", "ff9fc8", 0, 11.2, 0, 9, 2, 9 } }
S.ticker = { { "box", "e8432f", 0, 1.1, 0, 3, 2.2, 3 }, { "box", "ffe27a", 0, 1.1, 0, 0.6, 2.25, 3.05 }, { "cyl", "fffaf0", 0, 2.3, 0, 2, 0.2, 2 }, { "box", "e8432f", 0, 2.45, -0.3, 0.15, 0.1, 0.8 } }
S.puddle = { { "cyl", "f7e9a8", 0, 0.1, 0, 9, 0.15, 9 }, { "cyl", "fff6cf", 0.5, 0.15, 0, 6.4, 0.15, 6.4 }, { "box", "ff8fc0", 0.7, 0.24, -0.4, 1.9, 0.05, 2.5, { ry = 0.5 } } }
S.yarn = { { "ball", "7a5ad0", 0, 2.2, 0, 4.4, 4.4, 4.4, { g = "roll" } }, { "cyl", "ff8fc0", 0, 2.2, 0, 4.45, 0.5, 4.45, { g = "roll", rz = 1.571 } }, { "cyl", "9a7af0", 0, 2.2, 0, 4.45, 0.5, 4.45, { g = "roll", rx = 0.6 } } }
S.bubble = { { "ball", "bfeaff", 0, 2.2, 0, 2, 2, 2 }, { "ball", "ffffff", -0.35, 2.9, 0.5, 0.4, 0.4, 0.4 } }
S.cheese = { { "cyl", "e8432f", 0, 4, 0, 8, 2.4, 8, { g = "roll", rz = 1.571 } }, { "cyl", "ffd23e", 0, 4, 0, 7.4, 2.6, 7.4, { g = "roll", rz = 1.571 } }, { "cyl", "f0a81f", 0, 5.6, 1, 1.3, 2.7, 1.3, { g = "roll", rz = 1.571 } } }
S.brolly = { { "cyl", "8a5a3a", 0, 2.4, 0, 0.25, 4.8, 0.25 }, { "cyl", "ff5d7e", 0, 4.2, 0, 9, 0.4, 9 }, { "cyl", "fff6e6", 0, 4.7, 0, 6.4, 0.6, 6.4 }, { "cyl", "4bd5f0", 0, 5.2, 0, 3.2, 0.5, 3.2 } }
S.steps = { { "box", "f0a03c", 1.5, 9, 0, 0.45, 18, 0.5 }, { "box", "f0a03c", -1.5, 9, 0, 0.45, 18, 0.5 }, { "box", "ffc168", 0, 3, 0, 2.8, 0.35, 0.35 }, { "box", "ffc168", 0, 7, 0, 2.8, 0.35, 0.35 }, { "box", "ffc168", 0, 11, 0, 2.8, 0.35, 0.35 }, { "box", "ffc168", 0, 15, 0, 2.8, 0.35, 0.35 }, { "box", "ff4438", 1.5, 0.3, 0, 0.6, 0.6, 0.65 }, { "box", "ff4438", 1.5, 17.75, 0, 0.6, 0.6, 0.65 }, { "box", "ff4438", -1.5, 0.3, 0, 0.6, 0.6, 0.65 }, { "box", "ff4438", -1.5, 17.75, 0, 0.6, 0.6, 0.65 } }
-- Weapon pictures reuse the models
for k, v in require(script.Parent.CornerParts) do
	S[k] = v
end
S.saw, S.boom, S.mine, S.bowl, S.bird = S.mower, S.boombox, S.banana, S.ball, S.pigeon
Models.list = S

function Models.hex(c)
	return Color3.fromHex(c)
end

-- One part. The size and the mesh are set once; after that only its CFrame changes
function Models.part(q, scale, tint)
	local shape, o = q[1], q[9] or {}
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.CastShadow = q[6] * q[7] > 1.2
	p.Material = o.neon and Enum.Material.Neon or Enum.Material.SmoothPlastic
	p.Color = Models.hex(q[2] == "tint" and (tint or "ffffff") or q[2])
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Transparency = o.clear or 0
	local s = Vector3.new(q[6], q[7], q[8]) * scale
	p.Size = s
	if shape == "ball" then
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	elseif shape == "wedge" then
		p.Shape = Enum.PartType.Wedge
	elseif shape == "cyl" then -- Roblox cylinders lie along X; stand them up
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(s.Y, s.X, s.Z)
	end
	return p
end
function Models.offset(q, scale)
	local o = q[9] or {}
	local cf = CFrame.new(q[3] * scale, q[4] * scale, q[5] * scale) * CFrame.Angles(0, o.ry or 0, 0) * CFrame.Angles(o.rx or 0, 0, o.rz or 0)
	if q[1] == "cyl" then
		cf *= CFrame.Angles(0, 0, math.pi / 2)
	end
	return cf
end

-- Builds a model. Returns { parts, offs, groups }, ready to be moved in one go
function Models.build(name, scale, parent, tint, lite)
	scale = scale or 1
	local smooth = Meshes.clone(name, scale, tint, lite)
	if smooth then
		for i, p in smooth.parts do
			p.CFrame = smooth.offs[i]
			p.Parent = parent
		end
		return smooth
	end
	local out = { parts = {}, offs = {}, groups = {}, name = name, scale = scale }
	for i, q in S[name] or {} do
		local p = Models.part(q, scale, tint)
		p.Name = name
		out.parts[i], out.offs[i], out.groups[i] = p, Models.offset(q, scale), (q[9] or {}).g or ""
		p.CFrame = out.offs[i]
		p.Parent = parent
	end
	return out
end

return Models
