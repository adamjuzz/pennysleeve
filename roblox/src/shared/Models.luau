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

-- One zombie. c: skin, shirt, pants, and
--   shoe, eye, sleeve (colours), bare: no shoe on one foot, ribs: a hole in the shirt, hem = false: no torn edge
--   arms: how the left and the right one are held ("reach", "hang", "low", "up"), arm: how thick they are
--   head, hx, hy, hz: how big the head is and where. hat: pieces measured from the middle of the head
--   crowd: there are dozens of these at a time, so a tooth less
--   face = false: no mouth, eyes = false: no eyes. big: a boss, with more teeth, claws and cloth
-- fat: how wide the body is. extra: more pieces
local POSES = {
	reach = { { 0.12, 2.95, 0.75 }, { 0.0, 3.0, 1.95 }, { -0.15, 2.7, 2.65 } },
	hang = { { 0.22, 2.75, 0.3 }, { 0.3, 1.65, 0.75 }, { 0.12, 0.9, 1.0 } },
	low = { { 0.25, 2.7, 0.35 }, { 0.1, 1.95, 1.35 }, { -0.1, 1.5, 1.95 } },
	up = { { 0.35, 3.5, 0.55 }, { 0.4, 4.7, 0.85 }, { 0.2, 5.4, 1.15 } },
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
	-- a bent back: the chest hangs over the belly, one shoulder lower than the other
	local deep = 0.75 + f * 0.3
	add({ "box", dim(shirt, 0.82), 0, 2.4, -0.12, 1.3 * f, 1.25, 0.95 * deep, { rx = 0.1 } })
	add({ "box", shirt, 0.04, 3.35, 0.02, 1.72 * f, 1.35, 1.15 * deep, { rx = 0.38, rz = 0.07 } })
	if c.hem ~= false then
		local low = dim(shirt, 0.66)
		add(rag(low, 0.34 * f, 1.95, 0, 0.68 * f, 0.85, 1.0 * deep, 1))
		if not c.ribs or big then
			add(rag(low, -0.34 * f, 1.95, 0, 0.7 * f, 0.55, 1.02 * deep, -1))
		end
	end
	if c.ribs then -- the shirt is torn open
		local x, z = -0.36 * f, 0.62 * deep
		add({ "box", dim(skin, 0.34), x, 3.02, z - 0.12, 0.72 * f, 0.95, 0.3, { rx = 0.3, rz = 0.2 } })
		for i = 0, 1 do
			add({ "box", "e6dcb8", x, 3.24 - i * 0.36, z + 0.02 - i * 0.1, 0.62 * f, 0.14, 0.3, { rx = 0.3, rz = 0.28 } })
		end
	end
	-- the head: square bones, a heavy brow and a jaw that hangs open
	local k, hx, hy, hz = c.head or 1, c.hx or 0.06, (c.hy or 4.6) - 0.16, c.hz or 0.72
	local function face(q)
		q[3], q[4], q[5] = hx + q[3] * k, hy + q[4] * k, hz + q[5] * k
		q[6], q[7], q[8] = q[6] * k, q[7] * k, q[8] * k
		return add(q)
	end
	local both = {}
	face({ "box", skin, 0, 0.08, -0.05, 1.3, 1.0, 1.2, { rx = 0.08, rz = -0.05 } })
	if c.eyes ~= false then
		flip(both, { "box", dim(skin, 0.5), 0.34, 0.24, 0.56, 0.68, 0.24, 0.34, { rz = 0.38, g = "body" } })
		flip(both, { "box", c.eye or "ffdf3a", 0.33, 0.02, 0.57, 0.32, 0.22, 0.12, { rz = 0.3, neon = true, g = "body" } })
	end
	if c.face ~= false then
		face({ "box", dim(skin, 0.3), 0.02, -0.48, 0.0, 1.02, 0.34, 1.02 })
		face({ "box", dim(skin, 0.8), 0.06, -0.78, 0.1, 1.08, 0.36, 1.14, { rx = 0.16, rz = 0.08 } })
		face(rag("f4ecd0", big and 0.16 or 0.3, -0.36, 0.5, 0.26, 0.34, 0.16, 1))
		if not c.crowd then
			face(rag("f4ecd0", big and -0.42 or -0.26, -0.62, 0.62, 0.26, big and 0.4 or 0.3, 0.16, -1, true))
		end
		if big then
			face(rag("f4ecd0", -0.14, -0.36, 0.5, 0.24, 0.26, 0.16, -1))
			face(rag("f4ecd0", 0.46, -0.62, 0.62, 0.3, 0.52, 0.16, 1, true))
		end
	end
	for _, q in both do
		q[9].g = "body"
		face(q)
	end
	for _, q in c.hat or {} do
		face(q)
	end
	-- long arms, each held in its own way
	local thick = c.arm or 1
	for i, how in c.arms or { "reach", "hang" } do
		local s, g, p = i == 1 and 1 or -1, i == 1 and "arm" or "arm2", POSES[how]
		local x0 = 0.98 * f + (thick - 1) * 0.2
		local function at(q)
			return { s * (x0 + q[1]), q[2], q[3] }
		end
		local elbow, wrist, tip = at(p[1]), at(p[2]), at(p[3])
		local up = c.sleeve or dim(shirt, 0.9)
		add(limb("box", up, { s * (x0 - 0.1), i == 1 and 3.95 or 3.8, 0.15 }, elbow, 0.62 * thick, 0.66 * thick, g))
		add(limb("box", c.glove or skin, elbow, wrist, 0.42 * thick, 0.44 * thick, g))
		local claw = dim(c.glove or skin, 0.62)
		if big then
			add(spike(claw, { wrist[1] + 0.2 * thick, wrist[2], wrist[3] }, { tip[1] + 0.3 * thick, tip[2], tip[3] }, 0.24 * thick, 0.44 * thick, g))
			add(spike(claw, { wrist[1] - 0.2 * thick, wrist[2], wrist[3] }, { tip[1] - 0.2 * thick, tip[2], tip[3] }, 0.24 * thick, 0.44 * thick, g))
		else
			add(spike(claw, wrist, tip, 0.52 * thick, 0.42 * thick, g))
		end
	end
	-- legs: one bent, one dragging
	local wide = 0.62 * (0.6 + f * 0.4)
	add(limb("box", c.pants, { 0.4 * f, 2.05, -0.1 }, { 0.5 * f, 0.3, 0.12 }, wide, wide * 1.05, "leg"))
	add(limb("box", dim(c.pants, 0.82), { -0.4 * f, 2.05, -0.1 }, { -0.52 * f, 0.3, -0.18 }, wide, wide, "leg2"))
	local shoe = c.shoe or "3a3040"
	add({ "box", shoe, 0.5 * f, 0.24, 0.3, wide * 1.2, 0.48, 1.15, { ry = 0.15, g = "leg" } })
	add({ "box", c.bare and dim(skin, 0.85) or shoe, -0.53 * f, c.bare and 0.17 or 0.24, 0.05, wide * (c.bare and 1 or 1.2), c.bare and 0.34 or 0.48, 1.15, { ry = -0.4, g = "leg2" } })
	for _, q in extra or {} do
		add(q)
	end
	return m
end

local S = {}
-- The neighbour: office shirt, a tie gone sideways, spiky hair
S.walker = zombie({ crowd = true, skin = "7fae56", shirt = "4a6f9e", pants = "3b3a52", bare = true, ribs = true, hat = {
	{ "wedge", "2c2638", 0, 0.68, -0.15, 1.36, 0.36, 1.2, { ry = math.pi } }, { "wedge", "2c2638", -0.3, 0.8, 0.1, 0.4, 0.6, 0.6, { rx = -0.3 } },
} }, 1, { { "box", "a83a30", 0.22, 2.95, 0.72, 0.28, 1.15, 0.1, { rx = 0.25, rz = 0.22 } } })
-- The tourist: straw hat, camera
S.walker2 = zombie({ crowd = true, skin = "93a552", shirt = "b8593a", pants = "a3926c", shoe = "5e3f2c", arms = { "low", "reach" }, hat = {
	{ "cyl", "c9a860", 0, 0.56, -0.05, 2.2, 0.14, 2.1, { rx = -0.05, rz = 0.06 } }, { "box", "d3b46c", 0.02, 0.8, -0.05, 1.36, 0.5, 1.28, { rx = -0.05, rz = 0.06 } },
} }, 1.1, { { "box", "25202e", 0.1, 2.75, 0.75, 0.75, 0.5, 0.4, { rz = -0.12 } }, { "box", "7fc4d8", 0.12, 2.75, 0.98, 0.28, 0.28, 0.12, { rz = -0.12 } } })
-- The gardener: dungarees, a grey beard, a trowel
S.walker3 = zombie({ crowd = true, skin = "6f9a5c", shirt = "a59c86", pants = "3f606a", shoe = "8c3b2c", arms = { "hang", "reach" }, hem = false, hat = {
	{ "cyl", "b89a58", 0, 0.56, -0.05, 2.05, 0.14, 2.0, { rx = 0.1 } }, { "box", "c2a562", 0, 0.78, -0.05, 1.34, 0.44, 1.26, { rx = 0.1 } },
	rag("aeb0b4", 0.2, -0.85, 0.58, 0.5, 0.85, 0.3, 1), rag("9a9ca2", -0.22, -0.85, 0.58, 0.5, 0.6, 0.3, -1),
} }, 1, { { "box", "3f606a", 0, 2.7, 0.35, 1.25, 1.5, 0.6, { rx = 0.25 } }, limb("wedge", "8f9aa4", { -1.05, 2.7, 2.2 }, { -1.05, 2.9, 3.4 }, 0.42, 0.2, "arm2") })
-- The one who froze: wool hat, scarf, mittens
S.walker4 = zombie({ crowd = true, skin = "7fae9e", shirt = "8a2a44", pants = "3e4866", shoe = "5a4032", glove = "3f6a9a", eye = "bff4ff", arms = { "reach", "low" }, hat = {
	{ "box", "3f6a9a", 0, 0.62, -0.08, 1.42, 0.6, 1.35, { rx = -0.1, rz = -0.08 } }, { "box", "d9d4c8", 0, 0.38, -0.02, 1.5, 0.24, 1.45, { rx = -0.05 } }, { "box", "d9d4c8", 0.1, 1.05, -0.15, 0.42, 0.4, 0.42, { ry = 0.6, rz = 0.5 } },
} }, 1.1, { { "box", "c08f2a", 0.05, 3.72, 0.5, 1.5, 0.36, 1.35, { rx = 0.3, rz = 0.1 } }, { "box", "a87a20", 0.5, 2.95, 0.85, 0.42, 1.2, 0.16, { rx = 0.2, rz = 0.18 } } })
-- The jogger: thin, bent far forward, a whip of red hair
S.runner = zombie({ crowd = true, skin = "9ab350", shirt = "b8465a", pants = "2e3f6a", shoe = "d8d2c4", arm = 0.8, sleeve = "8ba449", ribs = true, hz = 0.95, hy = 4.45, arms = { "low", "reach" }, hat = {
	{ "box", "3f8c9a", 0, 0.42, -0.04, 1.4, 0.22, 1.32, { rx = -0.05 } }, { "wedge", "a83e22", 0, 0.72, -0.15, 1.2, 0.42, 1.1, { ry = math.pi } }, limb("wedge", "a83e22", { 0.1, 0.55, -0.6 }, { 0.35, -0.35, -1.7 }, 0.45, 0.5),
} }, 0.8)
-- The skater: helmet with a crest, knee pads
S.runner2 = zombie({ crowd = true, skin = "a8ac48", shirt = "2c7a6a", pants = "463c70", shoe = "a8465a", arm = 0.8, eye = "ff9a3a", hz = 0.95, hy = 4.45, arms = { "reach", "low" }, hat = {
	{ "box", "c99a24", 0, 0.58, -0.08, 1.5, 0.62, 1.5, { rx = -0.08 } }, { "wedge", "a83a2c", 0, 1.02, -0.2, 0.26, 0.34, 1.4, { ry = math.pi } },
} }, 0.82, { { "box", "25202e", 0.44, 1.3, 0.32, 0.6, 0.5, 0.3, { rx = -0.1, g = "leg" } }, { "box", "25202e", -0.44, 1.3, 0.2, 0.6, 0.5, 0.3, { rx = 0.1, g = "leg2" } } })
-- The delivery boy: cap, a square bag on his back
S.runner3 = zombie({ crowd = true, skin = "7da354", shirt = "c2742a", pants = "2b2536", shoe = "cfc8ba", arm = 0.8, bare = true, hz = 0.95, hy = 4.45, arms = { "low", "low" }, hat = {
	{ "box", "3a9ab0", 0, 0.6, -0.1, 1.42, 0.4, 1.3, { rx = -0.06 } }, { "box", "2a7488", 0.12, 0.46, 0.75, 1.1, 0.12, 0.7, { rx = 0.12, ry = 0.2 } },
} }, 0.82, { { "box", "2c8a80", -0.05, 3.3, -1.15, 1.7, 1.7, 1.3, { rx = 0.25, rz = 0.1 } }, { "box", "d9d4c8", -0.12, 4.15, -0.95, 1.76, 0.2, 1.36, { rx = 0.25, rz = 0.1 } } })
-- The mover: a wall with a small sunken head, tusks and spiked cuffs
S.brute = zombie({ skin = "4f8a58", shirt = "b87a2c", pants = "463a68", shoe = "2b2434", hem = false, arm = 1.75, head = 0.9, hy = 4.35, hz = 1.0, arms = { "low", "hang" }, sleeve = "b87a2c", hat = {
	{ "wedge", "221b2c", 0, 0.8, -0.1, 0.3, 0.5, 0.8, { ry = math.pi } },
} }, 1.75, {
	{ "box", "463a68", 0, 2.55, 0.3, 1.9, 1.3, 1.25, { rx = 0.12 } }, { "box", "463a68", 0.62, 3.6, 0.35, 0.34, 1.2, 1.3, { rx = 0.38 } }, { "box", "463a68", -0.62, 3.55, 0.35, 0.34, 1.2, 1.3, { rx = 0.38 } },
	{ "box", "3f7048", -0.2, 4.1, -0.45, 2.1, 0.8, 0.9, { rx = 0.5, rz = 0.12 } },
	{ "box", "221b2c", 2.0, 2.3, 0.95, 0.92, 0.36, 0.92, { rx = 0.95, g = "arm" } }, { "box", "221b2c", -2.1, 2.1, 0.6, 0.92, 0.36, 0.92, { rx = 0.4, g = "arm2" } },
})
-- The spitter: a raincoat, a swollen glowing throat, crusted lumps
S.spitter = zombie({ skin = "8d6aa4", shirt = "2f7568", pants = "41305a", shoe = "a8842a", face = false, eye = "e6ff5a", arms = { "low", "hang" }, hat = {
	{ "box", "b4e04a", 0, -0.62, 0.22, 1.35, 0.85, 1.2, { rx = 0.2, neon = true } }, { "box", "4a3560", 0, -0.22, 0.62, 0.5, 0.3, 0.4 },
	{ "box", "9ac23e", 0.35, 0.68, -0.1, 0.55, 0.5, 0.55, { ry = 0.5, rz = 0.4 } }, { "box", "9ac23e", -0.3, 0.72, 0.1, 0.42, 0.42, 0.42, { ry = 0.9, rx = 0.5 } }, { "box", "86ab34", -0.15, 0.55, -0.55, 0.6, 0.6, 0.5, { ry = 0.3, rz = 0.7 } },
	{ "wedge", "9ad032", 0.2, -1.3, 0.72, 0.24, 0.7, 0.16, { rx = math.pi } },
} }, 1.1, { rag("24594f", 0.8, 2.3, -0.1, 0.5, 1.3, 1.1, 1), rag("24594f", -0.8, 2.3, -0.1, 0.5, 1.0, 1.1, -1) })
-- The bomber: strapped in fireworks, arms up, a pot with a fuse on his head
S.bomber = zombie({ skin = "b89a48", shirt = "8f2f28", pants = "37304a", hem = false, arms = { "up", "up" }, eye = "ffb02a", hat = {
	{ "box", "343c4c", 0, 0.68, -0.06, 1.4, 0.62, 1.32, { rz = 0.08 } }, { "box", "ffd23e", 0.12, 1.3, -0.05, 0.36, 0.36, 0.36, { neon = true, rz = 0.6, ry = 0.5 } },
} }, 1.05, {
	{ "box", "c98f22", 0.55, 2.7, 0.62, 0.42, 1.4, 0.42, { rx = 0.15, rz = -0.1 } }, { "box", "b83a2e", 0, 2.65, 0.68, 0.42, 1.5, 0.42, { rx = 0.15 } },
	{ "box", "b83a2e", 0.4, 3.0, -0.85, 0.5, 1.7, 0.5, { rx = 0.3, rz = -0.15 } }, { "box", "25202e", 0, 2.45, 0.05, 1.6, 0.2, 1.75, { rz = 0.06 } },
})
-- The bin man: a bucket over his eyes, the lid as a shield
S.lid = zombie({ skin = "82a350", shirt = "4d5a7a", pants = "5e442e", arms = { "low", "reach" }, hat = {
	{ "box", "bf8a28", 0, 0.72, -0.05, 1.4, 0.75, 1.32, { rz = -0.1, rx = -0.06 } }, { "box", "9a6c1c", 0, 0.4, 0, 1.55, 0.18, 1.48, { rz = -0.1, rx = -0.06 } },
} }, 1.1, {
	{ "cyl", "8892a2", -0.35, 2.5, 2.1, 3.3, 0.22, 3.3, { rx = R - 0.12, g = "arm2" } }, { "box", "3b4252", -0.35, 2.55, 2.42, 0.9, 0.26, 0.26, { rz = 0.3, g = "arm2" } },
	{ "box", "c8d85a", 0, 2.75, 0.62, 1.4, 0.24, 0.3, { rx = 0.2, rz = 0.14 } },
})
-- The mole: a miner's helmet and lamp, a long snout, digging claws, earth all around
S.mole = zombie({ skin = "7c6250", shirt = "6a4430", pants = "4a3224", face = false, arm = 1.25, eye = "fff0a0", arms = { "low", "reach" }, hat = {
	{ "box", "2c7468", 0, 0.62, -0.08, 1.42, 0.5, 1.4, { rx = -0.08 } }, { "box", "fff2b0", 0, 0.68, 0.7, 0.4, 0.36, 0.2, { neon = true } },
	limb("wedge", "8f7260", { 0, -0.35, 0.3 }, { 0, -0.42, 1.55 }, 0.8, 0.75), { "box", "c2607a", 0, -0.12, 1.35, 0.36, 0.3, 0.32 }, rag("f4ecd0", 0.02, -0.62, 0.85, 0.36, 0.45, 0.14, 1),
} }, 1.2, {
	{ "box", "4e3a2a", 0.9, 0.35, -0.7, 1.3, 0.9, 1.1, { ry = 0.6, rx = 0.4 } }, { "box", "5c4432", -0.95, 0.3, -0.5, 1.1, 0.8, 1.2, { ry = 1.1, rx = 0.3 } }, { "box", "46331f", 0, 0.3, -1.1, 1.3, 0.8, 0.9, { ry = 0.2, rx = 0.5 } },
})
-- The coach: red track suit, cap, whistle, a megaphone
S.coach = zombie({ skin = "74a06c", shirt = "a33428", pants = "a33428", shoe = "cfc8ba", arms = { "reach", "low" }, hat = {
	{ "box", "2c4070", 0, 0.6, -0.1, 1.42, 0.42, 1.3, { rx = -0.06 } }, { "box", "c2922c", 0.05, 0.46, 0.75, 1.1, 0.12, 0.65, { rx = 0.14 } },
} }, 1.05, {
	{ "box", "d9d4c8", 0, 3.3, 0.55, 0.6, 1.3, 0.2, { rx = 0.38 } },
	{ "cyl", "c2922c", 0.95, 3.25, 2.5, 1.2, 1.2, 1.2, { rx = R, g = "arm" } }, { "cyl", "25202e", 0.95, 3.25, 3.12, 0.95, 0.1, 0.95, { rx = R, g = "arm" } },
})
-- Two in one coat: a brim that hides the eyes, a collar, and eyes that look out between the buttons
S.trench = zombie({ hem = false, skin = "7da558", shirt = "8e6d44", pants = "33283c", arms = { "hang", "hang" }, hy = 4.95, hat = {
	{ "cyl", "4e3826", 0, 0.54, 0, 2.3, 0.14, 2.3, { rz = 0.06 } }, { "box", "4e3826", 0, 0.86, -0.05, 1.34, 0.6, 1.26, { rz = 0.06 } }, { "box", "8f2f28", 0, 0.68, -0.05, 1.38, 0.16, 1.3, { rz = 0.06 } },
} }, 1.1, {
	{ "box", "7c5e3a", 0, 1.75, -0.02, 1.7, 1.7, 1.35, {} }, { "box", "2a1d16", 0.05, 2.35, 0.62, 0.9, 0.36, 0.16, { rz = -0.06 } }, { "box", "ffdf3a", 0.28, 2.36, 0.71, 0.2, 0.16, 0.08, { neon = true } }, { "box", "ffdf3a", -0.18, 2.33, 0.71, 0.2, 0.16, 0.08, { neon = true } },
})
-- The nurse: a folded cap, purple bob, a first aid box
S.nurse = zombie({ hem = false, skin = "82a996", shirt = "b4cabf", pants = "3b7e72", shoe = "cfc8ba", arms = { "reach", "low" }, hat = {
	{ "wedge", "513060", 0, 0.62, -0.2, 1.45, 0.5, 1.3, { ry = math.pi } }, { "box", "513060", 0.68, -0.15, -0.2, 0.24, 1.3, 0.85, { rz = 0.12 } }, { "box", "513060", -0.68, -0.05, -0.2, 0.24, 1.1, 0.85, { rz = -0.12 } },
	{ "box", "dfe6df", 0, 0.78, 0.25, 1.1, 0.5, 0.3, { rx = -0.2, rz = 0.08 } }, { "box", "b83a4a", 0, 0.82, 0.42, 0.26, 0.26, 0.1, { rz = 0.85 } },
} }, 0.95, { { "box", "b06a88", 0, 2.4, 0.42, 0.95, 1.4, 0.25, { rx = 0.12, rz = 0.05 } }, { "box", "a83238", -1.05, 1.3, 1.65, 0.5, 0.8, 1.1, { g = "arm2" } } })
-- Gran: bent double, a bun, glasses, a rolling pin
S.gran = zombie({ skin = "98a470", shirt = "705484", pants = "4e3448", hem = false, arm = 0.85, hy = 4.2, hz = 1.05, arms = { "reach", "low" }, hat = {
	{ "wedge", "b4b2ba", 0, 0.62, -0.2, 1.45, 0.45, 1.3, { ry = math.pi } }, { "box", "a4a2ac", 0.05, 0.95, -0.55, 0.65, 0.6, 0.65, { ry = 0.6, rz = 0.4 } },
	{ "box", "b8902c", 0, -0.12, 0.66, 1.2, 0.1, 0.1, { rz = -0.06 } },
} }, 0.95, { { "box", "4e3448", 0, 1.55, 0, 1.55, 1.1, 1.3 }, { "box", "c4bba8", 0, 2.05, 0.55, 1.0, 1.4, 0.2, { rx = 0.1 } }, { "box", "8a5c38", 0.98, 3.1, 2.2, 1.9, 0.36, 0.36, { ry = 0.2, g = "arm" } } })
-- The cook: a crooked tall hat, a moustache of two blades, a pie
S.cook = zombie({ hem = false, skin = "a0905a", shirt = "c9c4b4", pants = "3e4860", arm = 1.15, arms = { "up", "hang" }, hat = {
	{ "box", "d6d1c2", 0, 0.72, -0.05, 1.3, 0.6, 1.2, { rz = 0.1 } }, { "box", "e4dfd0", 0.16, 1.25, -0.08, 1.65, 0.65, 1.5, { rz = 0.22, ry = 0.2 } }, spike("33241c", { 0, -0.2, 0.68 }, { 0.75, -0.42, 0.55 }, 0.26, 0.3), spike("33241c", { 0, -0.2, 0.68 }, { -0.75, -0.36, 0.55 }, 0.26, 0.3),
} }, 1.35, { { "box", "9c3228", 0, 3.75, 0.6, 1.2, 0.35, 0.7, { rx = 0.38, rz = 0.1 } }, { "box", "aea894", 0, 2.1, 0.55, 1.5, 1.5, 0.2, { rx = 0.08 } }, { "cyl", "b8843c", 1.72, 5.5, 1.15, 1.3, 0.35, 1.3, { rz = 0.1, g = "arm" } } })
-- The frog suit: a torn hood with eyes on top, big orange flippers
S.frog = zombie({ hem = false, skin = "a4aa50", shirt = "35783e", pants = "35783e", shoe = "b8651e", glove = "35783e", arms = { "low", "low" }, hy = 4.3, hat = {
	{ "wedge", "3f8a48", 0, 0.68, -0.1, 1.5, 0.45, 1.4, { ry = math.pi } }, { "box", "3f8a48", 0, 0.2, -0.5, 1.5, 1.1, 0.7 },
	{ "box", "3f8a48", 0.5, 1.0, 0.05, 0.6, 0.6, 0.5, { rz = -0.2 } }, { "box", "3f8a48", -0.5, 0.95, 0.05, 0.6, 0.55, 0.5, { rz = 0.3 } },
	{ "box", "f2ecd2", 0.52, 1.04, 0.32, 0.4, 0.36, 0.1, { rz = -0.2 } }, { "box", "1c1622", 0.5, 1.02, 0.38, 0.14, 0.3, 0.08, { rz = -0.2 } },
} }, 1.1, { { "box", "a8a266", 0, 2.6, 0.5, 0.95, 1.7, 0.35, { rx = 0.25 } } })
-- The bedsheet: hangs in torn strips, holes for eyes that glow
S.sheet = zombie({ skin = "c9c6d6", shirt = "bdb9cc", pants = "4a4458", face = false, eye = "fff0a0", glove = "bdb9cc", arms = { "reach", "reach" }, hat = {
	{ "wedge", "d3d0de", 0.1, 0.85, -0.1, 1.2, 0.6, 1.1, { ry = math.pi, rz = 0.12 } }, { "box", "2a2234", 0.04, -0.5, 0.54, 0.6, 0.42, 0.14, { rz = 0.15 } },
} }, 1.15, {
	{ "box", "c4c0d2", 0, 1.95, 0, 1.95, 1.1, 1.6 },
	rag("aca8be", 0.65, 1.5, 0.2, 0.8, 1.2, 1.3, 1), rag("aca8be", 0, 1.5, 0.45, 0.7, 0.9, 0.9, -1), rag("aca8be", -0.65, 1.5, 0.2, 0.8, 1.35, 1.3, -1),
	rag("aca8be", 1.15, 2.8, 1.35, 0.3, 1.2, 0.9, 1, false, "arm"), rag("aca8be", -1.15, 2.8, 1.35, 0.3, 0.9, 0.9, -1, false, "arm2"), { "box", "98507a", -0.5, 2.6, 0.62, 0.5, 0.5, 0.2, { rz = 0.3 } },
})
-- The courier: orange helmet, a bag across the chest, a ticking parcel
S.courier = zombie({ skin = "82a35e", shirt = "2f558e", pants = "28324e", shoe = "b8902c", arm = 0.85, arms = { "reach", "low" }, hz = 0.9, hat = {
	{ "box", "b85a28", 0, 0.62, -0.08, 1.5, 0.6, 1.5, { rx = -0.1 } },
} }, 0.9, {
	{ "box", "c2962c", 0, 3.2, 0.1, 0.32, 2.2, 1.6, { rx = 0.3, rz = 0.7 } }, { "box", "a87c22", 0, 3.35, -1.0, 1.4, 1.5, 0.95, { rx = 0.3 } },
	{ "box", "a83238", 0.9, 3.0, 2.3, 0.9, 0.85, 0.85, { ry = 0.2, g = "arm" } }, { "box", "ffe27a", 0.9, 3.05, 2.75, 0.36, 0.36, 0.1, { neon = true, g = "arm" } },
})
-- The trolley racer: goggles, and a cart full of things he ran off with
S.trolley = zombie({ hem = false, skin = "6f9c80", shirt = "553a8e", pants = "38344a", arms = { "reach", "reach" }, hat = {
	{ "box", "8c94a2", 0, 0.62, -0.08, 1.46, 0.55, 1.42, { rx = -0.08, rz = 0.06 } },
} }, 1, {
	{ "box", "8c96a4", 0, 1.35, 3.6, 1.9, 0.16, 2.4 }, { "box", "8c96a4", 0.92, 1.95, 3.6, 0.12, 1.2, 2.4, { rz = -0.12 } }, { "box", "8c96a4", -0.92, 1.95, 3.6, 0.12, 1.2, 2.4, { rz = 0.12 } }, { "box", "a83a30", 0, 2.75, 2.35, 2.1, 0.22, 0.22 },
	{ "box", "3a8fa4", 0.3, 2.05, 3.9, 0.9, 1.3, 0.8, { ry = 0.3, rz = 0.2 } }, { "box", "25202e", 0, 0.65, 3.6, 1.6, 1.3, 0.3, { rx = 0.5 } },
})
-- The poster man: a folded paper hat, a paste bucket, rolls on his back
S.paster = zombie({ hem = false, skin = "9c9450", shirt = "a8a494", pants = "8f8c7e", shoe = "5a4032", sleeve = "44688a", arms = { "hang", "reach" }, hat = {
	{ "wedge", "d6d1c0", 0, 0.76, 0.32, 1.3, 0.6, 0.7 }, { "wedge", "c4bfae", 0, 0.76, -0.36, 1.3, 0.6, 0.7, { ry = math.pi } },
} }, 1.05, {
	{ "box", "a8587a", 0.35, 3.7, -0.85, 0.42, 2.6, 0.42, { rz = -0.35, rx = 0.2 } }, { "box", "d6d1c0", 0.05, 2.7, 0.62, 0.8, 1.0, 0.14, { rx = 0.2, rz = -0.2 } }, { "cyl", "6a7484", 1.4, 0.95, 0.95, 0.95, 0.9, 0.95, { g = "arm" } },
	{ "box", "7a5434", -1.05, 2.9, 2.6, 0.2, 0.2, 1.3, { g = "arm2" } }, { "box", "d9c894", -1.05, 2.95, 3.3, 0.9, 0.5, 0.36, { g = "arm2" } },
})
-- From the washing line: a dressing gown, a towel around the head, pegs
S.washer = zombie({ skin = "8ea668", shirt = "a8607a", pants = "5e7e96", shoe = "cfc8ba", ribs = true, arms = { "reach", "reach" }, hat = {
	{ "box", "5a9cae", 0, 0.6, -0.08, 1.5, 0.5, 1.45, { rz = 0.08 } }, { "wedge", "6cb0c2", 0.1, 1.25, -0.2, 1.0, 1.0, 1.0, { ry = math.pi, rz = 0.2 } },
} }, 1.02, { { "box", "7e4058", 0, 2.25, 0, 1.45, 0.22, 1.2, { rz = 0.08 } } })
-- The window cleaner: a flat cap, braces, a ladder on his back
S.ladder = zombie({ hem = false, skin = "709a60", shirt = "aca89a", pants = "33546e", arms = { "low", "hang" }, hat = { { "box", "554a40", 0, 0.62, 0.08, 1.45, 0.3, 1.65, { rx = 0.12, rz = 0.08 } } } }, 1, {
	{ "box", "a87a34", 0.62, 4, -1.05, 0.24, 7.6, 0.28 }, { "box", "a87a34", -0.62, 4, -1.05, 0.24, 7.6, 0.28 }, { "box", "8c6228", 0, 1.9, -1.05, 1.3, 0.2, 0.2 }, { "box", "8c6228", 0, 4.9, -1.05, 1.3, 0.2, 0.2 }, { "box", "8c6228", 0, 6.6, -1.05, 1.3, 0.2, 0.2 },
	{ "box", "9c3228", 0.38, 3.3, 0.18, 0.18, 1.45, 1.22, { rx = 0.38 } },
})
-- The librarian: tall, thin and stiff, a long skirt, books on her head and under her arm
S.hush = zombie({ skin = "98a47e", shirt = "5e3054", pants = "2c2844", hem = false, arm = 0.8, hy = 4.8, arms = { "reach", "low" }, hat = {
	{ "box", "221a30", 0, 0.3, -0.35, 1.5, 1.2, 0.95 }, { "wedge", "221a30", 0, 0.7, 0.35, 1.45, 0.4, 0.5, { ry = math.pi } }, { "box", "9c3228", 0.05, 1.05, 0, 1.5, 0.26, 1.15, { ry = 0.2 } }, { "box", "b8842c", -0.05, 1.3, 0, 1.25, 0.24, 1.0, { ry = -0.25 } },
	{ "box", "a84a78", 0, -0.12, 0.66, 1.25, 0.1, 0.1 },
} }, 0.85, { { "box", "2c2844", 0, 1.5, 0, 1.3, 1.8, 1.15 }, rag("221e36", 0.35, 0.75, 0, 0.6, 0.5, 1.1, 1), { "box", "2c7468", -0.8, 1.9, 1.4, 0.8, 0.75, 1.0, { rx = 0.15, g = "arm2" } } })

-- The mutt: on four legs, thorns along its back, a tail of bone
S.mutt = {
	{ "box", "6f56b0", 0, 2.0, 0.75, 1.35, 1.35, 1.6, { rx = -0.12, g = "body" } }, { "box", "8a6fd0", 0, 1.95, -0.6, 1.0, 1.0, 1.6, { g = "body" } }, { "box", "4a2548", 0.02, 1.8, 0.0, 1.12, 0.6, 0.9, { g = "body" } }, { "box", "e6dcb8", 0, 1.9, 0.15, 1.18, 0.62, 0.14, { g = "body" } }, { "box", "e6dcb8", 0, 1.9, -0.2, 1.14, 0.56, 0.14, { g = "body" } },
	{ "box", "ff4f6d", 0, 2.45, 1.5, 0.95, 0.75, 0.3, { rx = -0.6, g = "body" } }, spike("4a3a78", { 0, 2.5, 0.8 }, { 0, 3.35, 0.4 }, 0.5, 0.2, "body"), spike("4a3a78", { 0, 2.3, 0.0 }, { 0, 3.05, -0.4 }, 0.5, 0.2, "body"), limb("wedge", "e6dcb8", { 0, 2.2, -1.3 }, { 0.2, 3.2, -2.2 }, 0.24, 0.24, "body"),
	{ "box", "a9d86a", 0, 2.95, 2.2, 1.25, 0.95, 1.1, { g = "body" } }, { "box", "8a6fd0", 0, 3.45, 2.0, 1.2, 0.3, 0.95, { rx = 0.1, g = "body" } }, { "box", "a9d86a", 0, 2.85, 3.05, 0.8, 0.45, 0.9, { rx = -0.08, g = "body" } }, { "box", "5a3a30", 0, 2.4, 2.85, 0.7, 0.24, 0.9, { rx = 0.25, g = "body" } }, { "box", "2f2433", 0, 3.1, 3.5, 0.36, 0.26, 0.24, { g = "body" } },
	{ "box", "ffdf3a", 0.36, 3.12, 2.76, 0.3, 0.24, 0.12, { rz = 0.3, neon = true, g = "body" } }, { "box", "ffdf3a", -0.36, 3.12, 2.76, 0.3, 0.24, 0.12, { rz = -0.3, neon = true, g = "body" } }, rag("f4ecd0", 0.22, 2.7, 3.35, 0.22, 0.34, 0.14, 1), rag("f4ecd0", -0.22, 2.7, 3.35, 0.22, 0.34, 0.14, -1), spike("6f56b0", { 0.45, 3.4, 1.9 }, { 0.8, 4.2, 1.7 }, 0.5, 0.2, "body"),
	limb("box", "8a6fd0", { 0.62, 2.1, 1.2 }, { 0.64, 0.2, 1.25 }, 0.4, 0.45, "arm"), limb("box", "8a6fd0", { -0.62, 2.1, 1.2 }, { -0.64, 0.2, 1.25 }, 0.4, 0.45, "arm2"), { "box", "4a3a78", 0.64, 0.16, 1.45, 0.5, 0.32, 0.75, { g = "arm" } }, { "box", "4a3a78", -0.64, 0.16, 1.45, 0.5, 0.32, 0.75, { g = "arm2" } },
	limb("box", "7a60c0", { 0.48, 1.8, -1.2 }, { 0.5, 0.2, -1.25 }, 0.45, 0.6, "leg"), limb("box", "7a60c0", { -0.48, 1.8, -1.2 }, { -0.5, 0.2, -1.25 }, 0.45, 0.6, "leg2"), { "box", "4a3a78", 0.5, 0.16, -1.05, 0.5, 0.32, 0.8, { g = "leg" } }, { "box", "4a3a78", -0.5, 0.16, -1.05, 0.5, 0.32, 0.8, { g = "leg2" } },
}
-- The bin gobbler: a dented bin with a lid that is not quite shut
S.gobbler = {
	{ "box", "3f8f7a", 0, 2.3, 0, 2.3, 2.7, 2.1, { g = "body" } }, { "box", "347a68", 0, 1.1, 0, 2.05, 0.5, 1.85, { g = "body" } }, { "box", "2a6354", 0, 3.6, 0, 2.55, 0.3, 2.35, { g = "body" } }, { "box", "2a6354", 0.62, 2.2, 1.06, 0.22, 2.1, 0.14, { g = "body" } }, { "box", "2a6354", -0.62, 2.2, 1.06, 0.22, 2.1, 0.14, { g = "body" } },
	{ "box", "3a1f3a", 0, 3.82, 0.1, 2.2, 0.3, 2.1, { g = "body" } }, { "box", "57b89c", 0, 4.15, -0.02, 2.6, 0.4, 2.5, { rx = -0.12, g = "body" } }, { "box", "347a68", 0, 4.45, -0.05, 1.7, 0.3, 1.6, { rx = -0.12, g = "body" } }, { "box", "ffd23e", 0, 4.7, 0.1, 0.8, 0.24, 0.3, { g = "body" } },
	{ "box", "ff9a3a", 0.5, 3.86, 1.18, 0.5, 0.22, 0.12, { neon = true, g = "body" } }, { "box", "ff9a3a", -0.5, 3.86, 1.18, 0.5, 0.22, 0.12, { neon = true, g = "body" } },
	rag("f4ecd0", 0.85, 4.0, 1.18, 0.36, 0.55, 0.2, 1), rag("f4ecd0", 0.0, 4.0, 1.2, 0.36, 0.4, 0.2, -1), rag("f4ecd0", -0.85, 4.0, 1.18, 0.36, 0.55, 0.2, -1), { "box", "ff5d7e", 0.3, 3.4, 1.2, 0.6, 0.9, 0.14, { rz = 0.1, g = "body" } },
	limb("box", "8fc85a", { 1.2, 3.0, 0.1 }, { 1.45, 2.0, 0.3 }, 0.4, 0.4, "arm"), limb("box", "8fc85a", { 1.45, 2.0, 0.3 }, { 1.4, 1.2, 0.7 }, 0.36, 0.36, "arm"), spike("5a8038", { 1.4, 1.2, 0.7 }, { 1.35, 0.7, 1.0 }, 0.5, 0.36, "arm"),
	limb("box", "8fc85a", { -1.2, 3.0, 0.1 }, { -1.45, 2.0, 0.3 }, 0.4, 0.4, "arm2"), limb("box", "8fc85a", { -1.45, 2.0, 0.3 }, { -1.4, 1.2, 0.7 }, 0.36, 0.36, "arm2"), spike("5a8038", { -1.4, 1.2, 0.7 }, { -1.35, 0.7, 1.0 }, 0.5, 0.36, "arm2"),
	{ "box", "8fc85a", 0.55, 0.6, 0, 0.5, 0.9, 0.5, { g = "leg" } }, { "box", "8fc85a", -0.55, 0.6, 0, 0.5, 0.9, 0.5, { g = "leg2" } }, { "box", "5a8038", 0.57, 0.18, 0.25, 0.7, 0.36, 1.1, { g = "leg" } }, { "box", "5a8038", -0.57, 0.18, 0.25, 0.7, 0.36, 1.1, { g = "leg2" } },
}
-- The compost heap: brown and wide, peel and cabbage on top, a fish bone
S.heap = zombie({ hem = false, skin = "7a5a34", shirt = "6a4a2a", pants = "4e3a22", shoe = "3a2a1c", eye = "c8ff5a", arm = 1.4, head = 1.05, hy = 4.2, hz = 0.85, arms = { "low", "hang" }, hat = {
	{ "box", "7fbf4a", 0.1, 0.65, 0, 1.3, 0.5, 1.2, { rx = -0.1, rz = 0.15 } }, { "wedge", "ffd23e", -0.35, 0.95, 0.1, 0.3, 0.7, 0.7, { rx = -0.4 } },
} }, 1.6, {
	{ "box", "5a4024", 0, 1.7, 0, 2.7, 1.1, 1.9, { ry = 0.1 } }, { "box", "9be05a", 0.8, 3.7, 0.5, 0.9, 0.24, 0.8, { rx = 0.4, rz = -0.3 } }, { "box", "f59f1a", -0.9, 2.9, 0.85, 0.6, 0.5, 0.3, { rz = 0.4 } }, { "box", "f4ecd0", 0.2, 2.5, 1.0, 1.0, 0.16, 0.16, { rz = 0.5 } }, { "box", "e8432f", 0.7, 2.1, 0.95, 0.5, 0.5, 0.4, { ry = 0.4 } },
})
-- The angler: a hat full of hooks, waders, and a long rod in his right hand
S.angler = zombie({ skin = "7fb0a0", shirt = "c9a23a", pants = "5a6a3a", shoe = "3a4a2c", eye = "ffe95a", hem = false, arms = { "low", "reach" }, hat = {
	{ "cyl", "5a7a4a", 0, 0.55, -0.05, 1.95, 0.16, 1.9, { rx = 0.08 } }, { "box", "6b8f58", 0, 0.82, -0.08, 1.25, 0.5, 1.15 }, { "box", "ff5d7e", 0.5, 0.75, 0.52, 0.3, 0.3, 0.12, { rz = 0.6 } },
} }, 1.05, {
	{ "box", "5a6a3a", 0, 2.5, 0.12, 1.5, 1.4, 1.2, { rx = 0.12 } }, limb("box", "a8713a", { -1.0, 2.9, 2.0 }, { -1.0, 7.2, 4.6 }, 0.16, 0.16, "arm2"), { "cyl", "33283c", -1.0, 3.2, 2.5, 0.5, 0.4, 0.5, { rz = R, g = "arm2" } }, { "box", "e8432f", -1.0, 6.4, 4.75, 0.3, 0.4, 0.3, { g = "arm2" } },
})
-- Floaty: striped shirt, thin legs, three balloons above
S.floaty = zombie({ crowd = true, skin = "a8c86a", shirt = "ff8fc0", pants = "4a5a9a", bare = true, hem = false, arm = 0.8, arms = { "up", "low" } }, 0.85, {
	{ "box", "fff6e6", 0, 3.3, 0.05, 1.5, 0.3, 1.2, { rx = 0.38 } }, { "ball", "e8432f", 0.9, 8.6, -0.2, 1.9, 2.3, 1.9 }, { "ball", "ffd23e", -0.7, 9.0, 0.2, 1.9, 2.3, 1.9 }, { "ball", "4bd5f0", 0.2, 8.0, 0.9, 1.7, 2.1, 1.7 },
	limb("box", "fff6e6", { 0.5, 4.6, 0.3 }, { 0.3, 7.4, 0.2 }, 0.08, 0.08), { "ball", "4bd5f0", -0.8, 1.6, 2.2, 0.8, 0.8, 0.8, { g = "arm2" } },
})
-- The lamp post: thin and very tall, a cracked lantern for a head
S.lamppost = zombie({ skin = "5a6478", shirt = "3f4a6a", pants = "323a56", shoe = "23283c", hem = false, eyes = false, face = false, head = 0.9, hy = 7.2, hz = 0.5, arm = 0.85, arms = { "low", "reach" }, hat = {
	{ "box", "fff2a0", 0, 0.05, 0, 1.36, 0.9, 1.26, { neon = true } }, { "box", "2a3048", 0, 0.68, 0, 1.8, 0.3, 1.7 }, { "wedge", "2a3048", 0, 1.0, 0.1, 0.5, 0.5, 0.5 }, { "box", "2a3048", 0, -0.5, 0, 1.5, 0.24, 1.4 },
	{ "box", "7a2a20", 0.34, 0.12, 0.68, 0.36, 0.26, 0.1, { rz = 0.35 } }, { "box", "7a2a20", -0.34, 0.12, 0.68, 0.36, 0.26, 0.1, { rz = -0.35 } }, { "box", "7a2a20", 0, -0.26, 0.68, 0.8, 0.16, 0.1 },
} }, 0.8, { { "cyl", "4a5678", 0, 5.2, 0.2, 0.6, 3.0, 0.6, { rx = 0.1 } }, { "box", "2a3048", 0, 4.0, 0.1, 1.3, 0.3, 1.2 }, { "box", "ffd23e", 0.1, 3.0, 0.65, 0.7, 0.5, 0.12, { rz = 0.1 } } })

-- The bosses
local function plates(c, x, y, k) -- a jagged plate on each shoulder
	return { "box", c, x, y, 0, 1.0 * k, 0.42 * k, 1.35 * k, { rz = -0.32, g = "arm" } }, { "box", c, -x, y - 0.12, 0, 1.0 * k, 0.42 * k, 1.35 * k, { rz = 0.4, g = "arm2" } }
end
-- The Foreman: a cracked hard hat, a road vest, a hammer the size of a zombie
local A, B = plates("44648c", 1.75, 4.05, 1.1)
S.foreman = zombie({ big = true, skin = "5c8c50", shirt = "b8622a", pants = "38425c", shoe = "5e4028", arm = 1.5, head = 1.15, hy = 4.7, hz = 0.95, sleeve = "44648c", arms = { "reach", "hang" }, ribs = true, hat = {
	{ "box", "c99a24", 0, 0.62, -0.1, 1.55, 0.62, 1.55, { rx = -0.08, rz = 0.05 } }, { "box", "b38518", 0, 0.38, 0.12, 1.75, 0.14, 1.95, { rx = 0.04, rz = 0.05 } }, { "wedge", "dcae34", 0, 1.02, -0.15, 0.36, 0.3, 1.5, { ry = math.pi } }, { "box", "fff2b0", 0, 0.66, 0.75, 0.42, 0.36, 0.16, { neon = true } },
	spike("4a2f1e", { 0, -0.24, 0.66 }, { 0.8, -0.5, 0.56 }, 0.3, 0.36), spike("4a2f1e", { 0, -0.24, 0.66 }, { -0.8, -0.44, 0.56 }, 0.3, 0.36),
} }, 1.5, {
	{ "box", "cfd86a", 0.75, 3.2, 0.5, 0.3, 1.7, 0.75, { rx = 0.38 } }, { "box", "cfd86a", 0, 2.35, 0.05, 2.05, 0.26, 1.35, { rz = 0.06 } }, { "box", "4a3222", 0, 1.85, 0, 2.1, 0.34, 1.35 }, A, B,
	{ "box", "6a4528", 1.55, 3.3, 2.3, 0.34, 4.6, 0.34, { rx = 0.25, g = "arm" } }, { "box", "6e7886", 1.55, 5.5, 2.85, 1.1, 1.0, 2.2, { rx = 0.25, g = "arm" } }, { "wedge", "8a94a2", 1.55, 5.95, 1.45, 1.0, 0.95, 0.9, { rx = 0.25, ry = 0, g = "arm" } },
})
-- Tyre King: tread plates, a crown of spark plugs, a torn cape
A, B = plates("2a2434", 1.95, 4.05, 1.25)
S.tyreking = zombie({ big = true, skin = "6c8f3c", shirt = "37303f", pants = "241e2c", shoe = "1c1722", arm = 1.55, head = 1.15, hy = 4.75, hz = 0.9, hem = false, arms = { "hang", "low" }, eye = "ff7a2a", hat = {
	{ "box", "a8842a", 0, 0.62, -0.05, 1.5, 0.3, 1.4 }, rag("c49a34", 0.55, 0.72, 0.5, 0.4, 0.8, 0.3, 1, true), rag("c49a34", -0.55, 0.72, 0.5, 0.4, 0.6, 0.3, -1, true), rag("c49a34", 0, 0.72, 0.6, 0.46, 1.05, 0.3, 1, true), { "wedge", "c49a34", 0, 1.05, -0.65, 0.9, 0.7, 0.3 },
	rag("5a2a4a", 0.25, -0.88, 0.62, 0.5, 0.8, 0.3, 1), rag("5a2a4a", -0.25, -0.88, 0.62, 0.5, 0.6, 0.3, -1),
} }, 1.6, {
	{ "cyl", "1f1a26", 0, 2.05, 0, 3.3, 0.62, 2.7, { rz = 0.05 } }, { "cyl", "2c2634", 0.05, 2.75, 0.05, 3.5, 0.6, 2.9, { rz = -0.06 } }, { "cyl", "1f1a26", 0, 3.4, 0.15, 3.2, 0.55, 2.7, { rz = 0.05, rx = 0.15 } },
	{ "box", "a8a4b0", 0.35, 2.4, 1.45, 0.85, 0.85, 0.2, { rz = 0.785 } }, { "box", "8f2f28", 0.35, 2.4, 1.52, 0.4, 0.4, 0.2 }, A, B,
	rag("55244a", 0.75, 3.9, -1.3, 1.4, 3.2, 0.2, 1), rag("55244a", -0.75, 3.9, -1.3, 1.4, 2.6, 0.2, -1),
})
-- Mister Frost: slabs of snow, icicle shoulders, a battered top hat and a carrot like a blade
S.frost = zombie({ big = true, skin = "bccfdc", shirt = "a9bfd0", pants = "8fa8bc", shoe = "2c405c", glove = "93302c", arm = 1.5, head = 1.2, hy = 4.75, hz = 0.8, eye = "6ae4ff", arms = { "reach", "low" }, hat = {
	{ "box", "2a3c5c", 0, 0.62, 0, 2.1, 0.16, 2.0, { rz = 0.1 } }, { "box", "2a3c5c", 0.08, 1.25, -0.05, 1.35, 1.2, 1.3, { rz = 0.16 } }, { "box", "5a92b8", 0.02, 0.84, -0.03, 1.42, 0.24, 1.36, { rz = 0.12 } },
	limb("wedge", "c2621e", { 0, -0.12, 0.5 }, { 0.12, -0.32, 1.9 }, 0.34, 0.36), rag("9adcf2", 0.1, -0.95, 0.6, 0.3, 0.75, 0.24, 1), rag("9adcf2", -0.3, -0.95, 0.58, 0.26, 0.5, 0.24, -1),
} }, 1.75, {
	{ "box", "93302c", 0, 3.85, 0.45, 2.1, 0.42, 1.6, { rx = 0.3, rz = 0.08 } }, { "box", "a83a32", 0.75, 2.95, 1.0, 0.5, 1.6, 0.2, { rx = 0.2, rz = 0.12 } }, { "box", "ded8c8", 0.72, 2.85, 1.04, 0.54, 0.3, 0.2, { rx = 0.2, rz = 0.12 } },
	{ "box", "221e2c", -0.25, 3.15, 0.92, 0.3, 0.3, 0.2, { rz = 0.5 } }, { "box", "221e2c", -0.25, 2.45, 0.72, 0.3, 0.3, 0.2, { rz = 0.2 } },
	spike("8ed6ee", { 1.75, 3.8, 0 }, { 2.5, 5.4, -0.3 }, 0.5, 0.5, "arm"), spike("9adcf2", { 1.95, 3.6, 0.2 }, { 3.1, 4.4, 0.2 }, 0.4, 0.4, "arm"), spike("8ed6ee", { -1.75, 3.8, 0 }, { -2.4, 5.0, -0.3 }, 0.5, 0.5, "arm2"), spike("9adcf2", { -1.95, 3.6, 0.2 }, { -2.9, 4.3, 0.2 }, 0.4, 0.4, "arm2"),
})
-- The Ringmaster: a striped hat bent in the middle, tails, a cane with a star
A, B = plates("b08a2c", 1.3, 4.0, 0.95)
S.ringmaster = zombie({ big = true, skin = "689a74", shirt = "8c2440", pants = "b4ae9e", shoe = "241c2c", glove = "cfc8ba", arm = 1.15, hy = 4.8, hz = 0.75, hem = false, eye = "d88aff", arms = { "hang", "up" }, hat = {
	{ "box", "2a2034", 0, 0.56, 0.02, 2.2, 0.14, 1.9, { rz = -0.08 } }, { "box", "5c2c90", 0, 0.92, -0.05, 1.2, 0.6, 1.2, { rz = -0.06 } }, { "box", "cfc8ba", 0.08, 1.4, -0.05, 1.26, 0.42, 1.26, { rz = 0.05 } }, { "box", "5c2c90", 0.22, 1.85, -0.08, 1.35, 0.6, 1.35, { rz = 0.2 } }, { "box", "b08a2c", 0, 0.68, -0.03, 1.3, 0.18, 1.3, { rz = -0.06 } },
	spike("1e1726", { 0, -0.22, 0.66 }, { 0.95, 0.0, 0.5 }, 0.2, 0.24), spike("1e1726", { 0, -0.22, 0.66 }, { -0.95, -0.05, 0.5 }, 0.2, 0.24),
} }, 1.2, {
	{ "box", "cfc4a4", 0, 3.0, 0.52, 0.7, 1.9, 0.4, { rx = 0.3 } }, { "wedge", "1e1726", 0.42, 3.4, 0.75, 0.5, 1.2, 0.3, { ry = math.pi, rx = -0.3 } }, { "wedge", "1e1726", -0.42, 3.4, 0.75, 0.5, 1.2, 0.3, { ry = math.pi, rx = -0.3 } }, A, B,
	rag("701a34", 0.45, 2.2, -0.65, 0.8, 2.0, 0.3, 1), rag("701a34", -0.45, 2.2, -0.65, 0.8, 1.6, 0.3, -1),
	{ "box", "2a2034", -1.55, 4.7, 1.0, 0.16, 3.6, 0.16, { rx = 0.25, g = "arm2" } }, { "box", "ffd23e", -1.55, 6.55, 1.45, 0.75, 0.75, 0.24, { neon = true, rz = 0.4, g = "arm2" } },
})
-- DJ Moan: speakers grown into the shoulders, a mohawk of blades, a mixing desk
S.dj = zombie({ big = true, skin = "5c9a7c", shirt = "2a2444", pants = "2e2856", shoe = "b8b4c4", arm = 1.25, head = 1.1, hy = 4.75, hz = 0.85, hem = false, eye = "ff5fb0", arms = { "reach", "reach" }, hat = {
	{ "wedge", "b84484", 0, 0.95, 0.35, 0.3, 0.8, 0.7 }, { "wedge", "a03874", 0, 1.1, -0.15, 0.3, 1.1, 0.7 }, { "wedge", "b84484", 0, 0.9, -0.6, 0.3, 0.8, 0.6 },
	{ "box", "c2a23c", 0, 0.66, -0.02, 1.6, 0.14, 0.3 }, { "box", "2fb8b0", 0.76, 0, 0, 0.3, 0.75, 0.7 }, { "box", "2fb8b0", -0.76, 0, 0, 0.3, 0.75, 0.7 },
} }, 1.35, {
	{ "box", "1c1630", 2.1, 4.7, -0.3, 1.5, 2.0, 1.3, { rz = -0.18 } }, { "box", "1c1630", -2.1, 4.55, -0.3, 1.5, 2.0, 1.3, { rz = 0.24 } }, { "cyl", "2fb8b0", 2.08, 4.4, 0.4, 1.05, 0.12, 1.05, { rx = R } }, { "cyl", "b84484", -2.1, 4.25, 0.4, 1.05, 0.12, 1.05, { rx = R } }, { "box", "4bf0e0", 2.18, 5.3, 0.38, 0.5, 0.28, 0.1, { neon = true, rz = -0.18 } }, { "box", "ff5fb0", -2.25, 5.15, 0.38, 0.5, 0.28, 0.1, { neon = true, rz = 0.24 } },
	{ "box", "b0acbc", 0, 2.45, 1.75, 2.3, 0.3, 1.1, { rx = 0.1 } }, { "cyl", "221b36", 0.6, 2.64, 1.75, 0.85, 0.1, 0.85 }, { "cyl", "221b36", -0.6, 2.64, 1.75, 0.85, 0.1, 0.85 }, { "box", "4bf0e0", 0, 2.64, 1.95, 0.2, 0.1, 0.5, { neon = true } }, rag("221c3a", 0.5, 1.95, 0, 0.9, 0.9, 1.1, 1), rag("221c3a", -0.5, 1.95, 0, 0.9, 0.6, 1.1, -1),
})
-- Captain Soggy: a seaweed beard, barnacles, an anchor dragged along
A, B = plates("a8842a", 1.7, 4.02, 1.05)
S.captain = zombie({ big = true, skin = "548a80", shirt = "2a3f68", pants = "a8a08e", shoe = "221c28", arm = 1.4, head = 1.15, hy = 4.75, hz = 0.85, ribs = true, eye = "a8f0ff", arms = { "low", "hang" }, hat = {
	{ "box", "c9c4b4", 0, 0.82, -0.05, 1.8, 0.42, 1.6, { rz = 0.12, rx = -0.1 } }, { "box", "2a3f68", 0, 0.56, 0, 1.4, 0.28, 1.35, { rz = 0.08 } }, { "box", "1c1722", 0, 0.42, 0.7, 1.3, 0.12, 0.55, { rx = 0.25 } }, { "box", "b8902c", 0, 0.62, 0.72, 0.3, 0.3, 0.1, { rz = 0.785 } },
	rag("3f7a40", 0.42, -0.72, 0.62, 0.42, 1.2, 0.3, 1), rag("4c8c4a", 0, -0.72, 0.72, 0.44, 1.6, 0.3, -1), rag("3f7a40", -0.42, -0.72, 0.62, 0.42, 1.0, 0.3, -1),
} }, 1.5, {
	{ "box", "4a3222", 0, 2.0, 0, 2.1, 0.32, 1.35 }, { "box", "b8902c", 0.2, 2.0, 0.68, 0.5, 0.42, 0.16, { rz = 0.15 } }, A, B,
	{ "box", "6a7484", -2.0, 1.6, 1.3, 0.3, 2.6, 0.3, { rx = 0.2, g = "arm2" } }, { "box", "6a7484", -2.0, 2.6, 1.5, 1.0, 0.24, 0.24, { g = "arm2" } }, limb("wedge", "7c8696", { -2.0, 0.4, 1.0 }, { -1.1, 1.1, 1.0 }, 0.4, 0.4, "arm2"), limb("wedge", "7c8696", { -2.0, 0.4, 1.0 }, { -2.9, 1.1, 1.0 }, 0.4, 0.4, "arm2"),
})
-- Madame Honeywax: stacked combs of hair, sharp wings, a striped tail with a sting
S.queen = zombie({ big = true, skin = "8f9c50", shirt = "b0862a", pants = "2e222c", shoe = "8a5220", glove = "2e222c", arm = 1.05, hy = 4.75, hz = 0.75, hem = false, eye = "ff5f9a", arms = { "up", "reach" }, hat = {
	{ "box", "9c6420", 0, 0.7, -0.15, 1.7, 0.55, 1.5, { ry = 0.1 } }, { "box", "b27628", 0, 1.2, -0.15, 1.4, 0.5, 1.25, { ry = -0.25 } }, { "box", "9c6420", 0, 1.65, -0.15, 1.05, 0.45, 0.95, { ry = 0.3 } }, rag("d8a93a", 0.34, 1.85, -0.1, 0.34, 0.6, 0.3, 1, true), rag("d8a93a", -0.34, 1.85, -0.1, 0.34, 0.6, 0.3, -1, true), rag("d8a93a", 0, 1.85, 0.1, 0.36, 0.8, 0.3, 1, true),
} }, 1.15, {
	{ "box", "2e222c", 0, 2.75, 0, 1.75, 0.34, 1.3, { rx = 0.1 } }, { "box", "2e222c", 0, 2.05, 0, 1.75, 0.34, 1.3 }, { "box", "c49a34", 0, 4.0, 0.2, 1.9, 0.4, 1.3, { rx = 0.35 } },
	spike("a8c8cc", { 0.5, 3.5, -0.7 }, { 3.1, 5.4, -1.3 }, 1.3, 0.12), spike("a8c8cc", { -0.5, 3.5, -0.7 }, { -3.0, 5.1, -1.3 }, 1.3, 0.12), spike("92b4ba", { 0.5, 3.1, -0.7 }, { 2.5, 2.3, -1.4 }, 0.9, 0.12), spike("92b4ba", { -0.5, 3.1, -0.7 }, { -2.4, 2.1, -1.4 }, 0.9, 0.12),
	{ "box", "b0862a", 0, 1.95, -1.25, 1.6, 1.4, 1.3, { rx = -0.3 } }, { "box", "2e222c", 0, 1.7, -2.0, 1.3, 1.15, 0.6, { rx = -0.3 } }, limb("wedge", "e6dcb8", { 0, 1.5, -2.2 }, { 0, 0.9, -3.4 }, 0.4, 0.5),
})
-- Professor Sparks: hair like lightning, a lens for an eye, a coil on the back
S.professor = zombie({ big = true, skin = "78a294", shirt = "b4b8c2", pants = "38445e", shoe = "a8842a", glove = "9c3a28", arm = 1.05, head = 1.05, hy = 4.65, hz = 0.95, ribs = true, eye = "7ff0ff", arms = { "up", "low" }, hat = {
	spike("d9dce2", { 0.4, 0.4, -0.2 }, { 1.5, 1.2, -0.4 }, 0.5, 0.6), spike("d9dce2", { -0.4, 0.4, -0.2 }, { -1.5, 1.0, -0.4 }, 0.5, 0.6), spike("c9ccd4", { 0.25, 0.5, -0.2 }, { 0.75, 1.75, -0.4 }, 0.5, 0.6), spike("c9ccd4", { -0.25, 0.5, -0.2 }, { -0.7, 1.6, -0.4 }, 0.5, 0.6), spike("d9dce2", { 0, 0.4, -0.3 }, { 0.05, 1.5, -1.0 }, 0.7, 0.5),
	{ "cyl", "a87a34", -0.34, 0.02, 0.62, 0.72, 0.3, 0.72, { rx = R } }, { "cyl", "7ff0ff", -0.34, 0.02, 0.72, 0.46, 0.2, 0.46, { rx = R, neon = true } }, { "box", "5e4028", 0, 0.18, 0, 1.38, 0.18, 1.24 },
} }, 1.1, {
	{ "box", "9a9eaa", 0, 1.75, -0.1, 1.6, 0.9, 1.2 }, rag("8c909c", 0.5, 1.4, -0.1, 0.6, 0.8, 1.15, 1), rag("8c909c", -0.5, 1.4, -0.1, 0.6, 0.55, 1.15, -1),
	{ "box", "8a5428", 0, 3.6, -1.15, 1.1, 1.7, 0.8, { rx = 0.15 } }, { "box", "a86a30", 0, 4.75, -1.25, 0.4, 0.9, 0.4 }, { "box", "8fe9ff", 0, 5.4, -1.25, 0.75, 0.6, 0.75, { neon = true, ry = 0.785 } }, spike("8fe9ff", { 0.3, 5.4, -1.25 }, { 1.4, 5.9, -1.3 }, 0.16, 0.24),
})
-- Mayor Mould: a golden hat, a sash, medals, and a stamp as heavy as a rock
A, B = plates("a8842a", 2.1, 4.05, 1.15)
S.mayor = zombie({ big = true, skin = "6c8f50", shirt = "4a2648", pants = "2a2232", shoe = "5e4028", glove = "c4bdac", arm = 1.5, head = 1.2, hy = 4.75, hz = 0.95, arms = { "low", "hang" }, eye = "ffb02a", hat = {
	{ "box", "9a7626", 0, 0.58, 0, 2.2, 0.16, 2.0, { rz = 0.07 } }, { "box", "bf962e", 0.05, 1.2, -0.05, 1.4, 1.2, 1.3, { rz = 0.12 } }, { "box", "4a2648", 0.02, 0.8, -0.03, 1.46, 0.28, 1.36, { rz = 0.09 } }, { "wedge", "d3aa3e", 0.13, 1.95, -0.1, 1.38, 0.35, 1.28, { ry = math.pi, rz = -0.12 } },
	spike("c9c4bc", { 0, -0.24, 0.66 }, { 1.0, -0.42, 0.5 }, 0.32, 0.34), spike("c9c4bc", { 0, -0.24, 0.66 }, { -1.0, -0.34, 0.5 }, 0.32, 0.34), rag("b4b0aa", 0.7, 0.1, 0, 0.26, 0.9, 0.7, 1), rag("b4b0aa", -0.7, 0.1, 0, 0.26, 0.9, 0.7, -1),
} }, 1.85, {
	{ "box", "aaa390", 0, 2.75, 0.62, 1.2, 1.9, 0.5, { rx = 0.2 } }, { "box", "8f2f28", 0.05, 2.95, 0.7, 0.5, 2.9, 0.6, { rx = 0.25, rz = 0.75 } }, { "box", "d8a93a", 0.75, 2.3, 0.98, 0.6, 0.6, 0.2, { rz = 0.4 } }, A, B,
	{ "box", "7a4e2c", -2.25, 1.75, 1.0, 0.45, 1.8, 0.45, { g = "arm2" } }, { "box", "8f2f28", -2.25, 0.75, 1.0, 1.7, 0.7, 1.7, { ry = 0.2, g = "arm2" } }, { "box", "d8d2c4", -2.25, 0.35, 1.0, 1.5, 0.14, 1.5, { ry = 0.2, g = "arm2" } },
	rag("381c38", 1.2, 2.2, -0.3, 0.8, 1.2, 1.3, 1), rag("381c38", -1.2, 2.2, -0.3, 0.8, 0.9, 1.3, -1),
})
-- Grandpa Gong: a grandfather clock for a chest, a nightcap, a mallet
A, B = plates("b08a2c", 1.55, 4.05, 1.0)
S.gong = zombie({ big = true, skin = "789c68", shirt = "4c6a92", pants = "403660", shoe = "8f2f28", arm = 1.35, head = 1.05, hy = 4.75, hz = 0.9, hem = false, arms = { "reach", "low" }, hat = {
	{ "box", "cfcabe", 0, 0.46, -0.03, 1.5, 0.3, 1.4, { rz = 0.05 } }, { "box", "44688e", 0.05, 0.85, -0.1, 1.2, 0.6, 1.15, { rz = -0.12 } }, spike("4d74a0", { 0.12, 1.05, -0.15 }, { 1.35, 1.75, -0.4 }, 0.8, 0.8), { "box", "d8a93a", 1.3, 1.45, -0.4, 0.35, 0.35, 0.35, { rz = 0.5 } },
	spike("cfcabe", { 0, -0.24, 0.66 }, { 0.85, -0.45, 0.5 }, 0.3, 0.32), spike("cfcabe", { 0, -0.24, 0.66 }, { -0.85, -0.38, 0.5 }, 0.3, 0.32),
} }, 1.35, {
	{ "box", "5a3620", 0, 2.55, 0.5, 1.75, 2.7, 0.9, { rx = 0.08 } }, { "wedge", "6e4428", 0, 4.05, 0.62, 1.95, 0.35, 0.95, { ry = math.pi } }, { "cyl", "d9d2bc", 0, 3.25, 1.02, 1.25, 0.12, 1.25, { rx = R } }, { "box", "1c1722", 0.12, 3.4, 1.12, 0.12, 0.6, 0.08, { rz = -0.6 } }, { "box", "1c1722", -0.15, 3.2, 1.12, 0.1, 0.45, 0.08, { rz = 1.2 } }, { "box", "1f1720", 0, 1.95, 0.95, 0.9, 1.1, 0.12 }, { "box", "d8a93a", 0.12, 1.85, 1.04, 0.42, 0.42, 0.12, { rz = 0.6 } }, A, B,
	{ "box", "6a4528", 1.3, 3.2, 2.3, 0.26, 2.9, 0.26, { rx = 0.15, g = "arm" } }, { "box", "8f2f28", 1.3, 4.6, 2.5, 0.95, 0.95, 1.7, { rx = 0.15, g = "arm" } }, { "box", "bf962e", 1.3, 4.6, 2.5, 1.0, 1.0, 0.3, { rx = 0.15, g = "arm" } },
})
-- Auntie Purl: a jumper in ragged stripes, a ball of wool run through with needles
S.purl = zombie({ big = true, skin = "7f9c64", shirt = "8c3464", pants = "38446e", shoe = "8a5a24", sleeve = "a8562e", arm = 1.35, head = 1.1, hy = 4.7, hz = 0.9, arms = { "low", "reach" }, hat = {
	{ "wedge", "a04e2a", 0, 0.7, -0.15, 1.6, 0.5, 1.5, { ry = math.pi } }, { "box", "a04e2a", 0.7, 0.05, -0.2, 0.36, 0.9, 0.9, { rz = 0.2 } }, { "box", "a04e2a", -0.7, 0.1, -0.2, 0.36, 0.8, 0.9, { rz = -0.25 } },
	{ "box", "553c96", 0, 1.45, -0.15, 1.2, 1.2, 1.2, { ry = 0.5, rz = 0.3 } }, { "box", "6a50b0", 0, 1.45, -0.15, 1.2, 1.2, 1.2, { ry = 0.2, rx = 0.8 } }, limb("box", "a8762e", { -1.1, 0.85, 0.1 }, { 1.2, 2.3, -0.3 }, 0.12, 0.12), limb("box", "3a8fa4", { 1.1, 0.9, 0.1 }, { -1.1, 2.2, -0.3 }, 0.12, 0.12), { "box", "b8902c", 0, -0.12, 0.67, 1.2, 0.1, 0.1, { rz = 0.05 } },
} }, 1.7, {
	{ "box", "553c96", 0, 3.7, 0.2, 2.95, 0.42, 1.65, { rx = 0.38, rz = 0.07 } }, { "box", "2f8a90", 0, 2.75, 0.02, 2.65, 0.4, 1.5, { rz = -0.04 } }, { "box", "b8902c", 0, 2.25, 0, 2.6, 0.36, 1.45, { rz = 0.05 } }, rag("a8562e", 0.95, 1.95, 0, 0.7, 1.1, 1.2, 1), rag("553c96", -0.95, 1.95, 0, 0.7, 0.9, 1.2, -1),
	spike("3a8fa4", { 1.6, 1.3, 1.4 }, { 1.4, 2.6, 4.2 }, 0.26, 0.26, "arm"), spike("b8902c", { -1.7, 2.4, 1.6 }, { -1.5, 3.6, 4.2 }, 0.26, 0.26, "arm2"),
})
-- Duchess Suds: a washing machine for a belly, foam piled up like a wig
S.suds = zombie({ big = true, skin = "74a08e", shirt = "aab4be", pants = "443a78", shoe = "33546e", glove = "a85678", arm = 1.3, head = 1.05, hy = 4.75, hz = 0.9, hem = false, eye = "c08aff", arms = { "reach", "hang" }, hat = {
	{ "box", "c4d2dc", 0, 0.75, -0.15, 1.75, 0.65, 1.6, { ry = 0.2 } }, { "box", "d6e2ea", 0.08, 1.35, -0.15, 1.35, 0.75, 1.3, { ry = 0.8, rz = 0.1 } }, { "box", "c4d2dc", -0.05, 1.95, -0.15, 0.95, 0.65, 0.95, { ry = 0.4, rz = -0.15 } }, { "wedge", "d6e2ea", 0.05, 2.6, -0.15, 0.55, 0.8, 0.6, { rz = 0.15 } }, { "box", "c4d2dc", 0.75, 0.0, -0.3, 0.45, 1.0, 0.8, { rz = 0.25 } }, { "box", "c4d2dc", -0.75, 0.1, -0.3, 0.45, 0.9, 0.8, { rz = -0.3 } },
} }, 1.45, {
	{ "box", "b9c1ca", 0, 2.5, 0.35, 2.5, 2.4, 1.6 }, { "box", "4f86a8", 0, 3.5, 0.95, 2.5, 0.4, 0.5, { rx = 0.3 } }, { "box", "ff5a4a", 0.8, 3.52, 1.2, 0.26, 0.2, 0.14, { neon = true } }, { "cyl", "6a7686", 0, 2.35, 1.18, 1.75, 0.16, 1.75, { rx = R } }, { "cyl", "1e2c4a", 0, 2.35, 1.26, 1.35, 0.16, 1.35, { rx = R } }, { "box", "a83a48", 0.2, 2.2, 1.34, 0.6, 0.3, 0.1, { rz = 0.6 } }, { "box", "4fb0a0", -0.25, 2.5, 1.34, 0.5, 0.26, 0.1, { rz = -0.5 } },
	rag("8c4a68", 0.8, 1.4, 0.1, 0.8, 0.9, 1.4, 1), rag("9a5474", 0, 1.4, 0.2, 0.8, 0.7, 1.3, -1), rag("8c4a68", -0.8, 1.4, 0.1, 0.8, 1.0, 1.4, -1),
	{ "box", "c4ccd4", 1.5, 3.9, 0.05, 1.0, 0.75, 1.1, { rz = -0.3, g = "arm" } }, { "box", "c4ccd4", -1.5, 3.8, 0.05, 1.0, 0.75, 1.1, { rz = 0.35, g = "arm2" } },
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
S.hatmayor = { { "cyl", "c9a23e", 0, 0, 0, 2.2, 0.12, 2.2 }, { "cyl", "ffc62e", 0, 0.6, 0, 1.5, 1.1, 1.5 }, { "cyl", "5a2a5a", 0, 0.18, 0, 1.54, 0.22, 1.54 } }
S.hose = { { "cyl", "3fae5a", 0, 0.4, 0, 2.8, 0.6, 2.8 }, { "cyl", "57c46a", 0, 1, 0, 2.6, 0.6, 2.6 }, { "cyl", "ffc31f", 0.8, 2, 1.6, 0.7, 1.2, 0.7, { rx = 1.1 } } }
S.tramp = { { "cyl", "ff5d7e", 0, 1.3, 0, 5.4, 0.4, 5.4 }, { "cyl", "4a3f78", 0, 1.5, 0, 4.4, 0.15, 4.4 }, { "cyl", "8390a5", 0, 0.6, 0, 3.6, 1.1, 3.6 } }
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
S.steps = { { "box", "e0a24a", 1.5, 9, 0, 0.45, 18, 0.5 }, { "box", "e0a24a", -1.5, 9, 0, 0.45, 18, 0.5 }, { "box", "c98a3a", 0, 3, 0, 2.8, 0.35, 0.35 }, { "box", "c98a3a", 0, 7, 0, 2.8, 0.35, 0.35 }, { "box", "c98a3a", 0, 11, 0, 2.8, 0.35, 0.35 }, { "box", "c98a3a", 0, 15, 0, 2.8, 0.35, 0.35 } }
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
function Models.build(name, scale, parent, tint)
	scale = scale or 1
	local smooth = Meshes.clone(name, scale, tint)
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
