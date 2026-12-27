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

-- One zombie. `c`: skin, hair, shirt, trousers
local function zombie(c, fat, extra)
	local f = fat or 1
	local m = {
		{ "ball", c.shirt, 0, 2.5, 0, 2.05 * f, 2.6, 1.6 * f, { g = "body" } },
		{ "ball", c.skin, 0, 4.35, 0.15, 2.35, 2.2, 2.15, { g = "body" } },
		{ "ball", c.hair, 0, 4.85, -0.5, 2.3, 1.55, 1.6, { g = "body", rx = -0.35 } },
		{ "cyl", c.shirtDark, 0, 1.75, 0, 1.75 * f, 0.4, 1.4 * f, { g = "body" } },
	}
	flip(m, { "ball", "fff6d8", 0.48, 4.72, 0.92, 0.78, 0.84, 0.6, { g = "body" } })
	flip(m, { "ball", "2c1a33", 0.46, 4.78, 1.16, 0.32, 0.36, 0.22, { g = "body" } })
	table.insert(m, { "ball", "5a2338", 0, 3.95, 1.08, 0.85, 0.4, 0.3, { g = "body" } })
	flip(m, { "ball", c.skin, 1.05 * f, 3.0, 0.8, 0.68, 0.68, 2.1, { g = "arm" } })
	flip(m, { "cyl", c.pants, 0.45 * f, 0.8, 0, 0.8, 1.6, 0.8, { g = "leg" } })
	for _, q in extra or {} do
		q[9] = q[9] or {}
		q[9].g = q[9].g or "body"
		table.insert(m, q)
	end
	return m
end

local S = {}
S.walker = zombie({ skin = "8fd45e", hair = "3b2f52", shirt = "6b4fa0", shirtDark = "57408a", pants = "3d4f78" }, 1, {
	{ "box", "ffe2a8", 0, 2.9, 0.64, 0.3, 0.9, 0.08 },
})
S.runner = zombie({ skin = "a6d957", hair = "e8432f", shirt = "e8432f", shirtDark = "fff0dc", pants = "fff0dc" }, 0.85, {
	{ "cyl", "fff0dc", 0, 5.25, -0.2, 2.0, 0.28, 1.9, { rx = -0.3 } },
})
S.brute = zombie({ skin = "5f9e6a", hair = "33283c", shirt = "e08a2e", shirtDark = "8f4f1c", pants = "4a3a52" }, 1.7, {
	{ "ball", "ffc31f", 0, 5.35, -0.3, 2.5, 1.5, 2.4 },
	{ "cyl", "ffc31f", 0, 5.3, -0.1, 2.75, 0.16, 2.9, { rx = -0.12 } },
})
S.spitter = zombie({ skin = "c27fd0", hair = "7a3f96", shirt = "4bb0a8", shirtDark = "2f7f7a", pants = "4a3a6a" }, 1, {
	{ "ball", "9be05a", 0, 3.85, 1.1, 1, 0.65, 0.7 },
	{ "ball", "c27fd0", 0.85, 3.95, 0.7, 1, 1, 0.8 },
	{ "ball", "c27fd0", -0.85, 3.95, 0.6, 0.9, 0.9, 0.8 },
})
S.bomber = zombie({ skin = "f2b04a", hair = "b8541f", shirt = "d9372c", shirtDark = "8f2320", pants = "5a3030" }, 0.95, {
	{ "cyl", "d9372c", 0.45, 2.7, -0.95, 0.75, 1.8, 0.75 },
	{ "cyl", "d9372c", -0.45, 2.7, -0.95, 0.75, 1.8, 0.75 },
	{ "ball", "ffd23e", 0, 3.95, -0.95, 0.5, 0.5, 0.5, { neon = true } },
})
S.foreman = zombie({ skin = "6fae62", hair = "33283c", shirt = "ff8a2c", shirtDark = "33283c", pants = "44506e" }, 1.35, {
	{ "ball", "ffd23e", 0, 5.35, -0.3, 2.5, 1.6, 2.4 },
	{ "cyl", "ffd23e", 0, 5.3, -0.1, 2.8, 0.18, 3, { rx = -0.12 } },
	{ "box", "fff27a", 0.62, 2.6, 0.86, 0.26, 1.8, 0.1 },
	{ "box", "fff27a", -0.62, 2.6, 0.86, 0.26, 1.8, 0.1 },
	{ "ball", "33283c", 0, 4.2, 1.15, 1.3, 0.3, 0.4 },
	{ "cyl", "8a5a3a", 1.46, 3.1, 2.3, 0.32, 4.4, 0.32, { g = "arm" } },
	{ "box", "8a96a3", 1.46, 5.2, 2.3, 1.1, 0.95, 2.0, { g = "arm" } },
})
S.tyreking = zombie({ skin = "8bbf4a", hair = "33283c", shirt = "3a3344", shirtDark = "e23b2e", pants = "2c2536" }, 1.6, {
	{ "cyl", "ffc31f", 0, 5.45, 0, 1.9, 0.55, 1.9 },
	{ "ball", "e23b2e", 0, 5.65, 0.95, 0.4, 0.4, 0.4 },
	{ "ball", "ffc31f", 0.9, 5.9, 0, 0.45, 0.6, 0.45 },
	{ "ball", "ffc31f", -0.9, 5.9, 0, 0.45, 0.6, 0.45 },
	{ "cyl", "241d2c", 0, 2.3, 0, 4.1, 0.85, 3.3 },
	{ "cyl", "3a3344", 0, 3.1, 0, 3.9, 0.7, 3.1 },
	{ "cyl", "b9b3c4", 0, 2.7, 0, 3.6, 0.2, 2.9 },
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
S.lid = zombie({ skin = "a5cf62", hair = "ffb52e", shirt = "6f7fa8", shirtDark = "eaff70", pants = "8a5a3a" }, 1.1, { { "cyl", "aeb8c8", 0, 2.7, 2.2, 3.4, 0.3, 3.4, { rx = 1.571 } } })
S.mole = zombie({ skin = "a98468", hair = "2fa58c", shirt = "b5653c", shirtDark = "8a4a2c", pants = "b5653c" }, 1.2, { { "ball", "ff7f9c", 0, 4.2, 1.5, 0.6, 0.6, 0.6 } })
S.coach = zombie({ skin = "8fcf8a", hair = "2f4a8c", shirt = "e8432f", shirtDark = "fff6e6", pants = "e8432f" }, 1.05, { { "cyl", "ffc31f", -1, 3.1, 2.2, 1.3, 1.6, 1.3, { rx = 1.571 } } })
S.frost = zombie({ skin = "dff1ff", hair = "2f4a78", shirt = "f4faff", shirtDark = "e8432f", pants = "e6f1fb" }, 1.8, { { "cyl", "2f4a78", 0, 6.1, 0, 2.2, 1.8, 2.2 }, { "cyl", "ff8a1f", 0, 4.3, 1.8, 0.4, 1.4, 0.4, { rx = 1.571 } } })
S.ringmaster = zombie({ skin = "8ccf9a", hair = "2c1a33", shirt = "c9264e", shirtDark = "ffc31f", pants = "fff6e6" }, 1.15, { { "cyl", "8a2fd0", 0, 6.4, 0, 2, 2.4, 2 }, { "cyl", "2c1a33", 0, 5.3, 0, 3.2, 0.2, 3.2 } })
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
S.trench = zombie({ skin = "9fd86a", hair = "7a5230", shirt = "c79a62", shirtDark = "a87c48", pants = "c79a62" }, 1.05, { { "cyl", "7a5230", 0, 5.3, 0, 3.2, 0.2, 3.2 }, { "cyl", "7a5230", 0, 5.8, 0, 2, 1, 2 } })
S.nurse = zombie({ skin = "a8dcc0", hair = "7a3f8f", shirt = "eafff6", shirtDark = "ff8fc0", pants = "58c9b0" }, 1, { { "cyl", "ffffff", 0, 5.7, 0, 1.9, 0.8, 1.9 }, { "ball", "e8432f", 0, 5.8, 0.95, 0.5, 0.5, 0.3 } })
S.dj = zombie({ skin = "7fd0a0", hair = "ff5fb0", shirt = "2b2350", shirtDark = "4bf0e0", pants = "3a2f78" }, 1.5, { { "box", "241a3c", 2.2, 5, 0, 1.5, 2, 1.3 }, { "box", "241a3c", -2.2, 5, 0, 1.5, 2, 1.3 }, { "ball", "ff5fb0", 0, 6.2, 0, 2.2, 1.8, 2.2 } })
S.record = { { "cyl", "1c1430", 0, 2.2, 0, 2.4, 0.2, 2.4 }, { "cyl", "4bf0e0", 0, 2.2, 0, 1, 0.24, 1 } }
S.hatphones = { { "box", "ffe27a", 0, 0.15, 0, 1.5, 0.15, 0.25 }, { "box", "ff5fb0", 0.75, -0.5, 0, 0.3, 0.8, 0.7 }, { "box", "ff5fb0", -0.75, -0.5, 0, 0.3, 0.8, 0.7 } }
S.hatdetective = { { "cyl", "7a5230", 0, 0, 0, 2.1, 0.1, 2.1 }, { "cyl", "7a5230", 0, 0.35, 0, 1.35, 0.65, 1.35 }, { "cyl", "e8432f", 0, 0.14, 0, 1.4, 0.18, 1.4 } }
S.gran = zombie({ skin = "c4d99a", hair = "e6e3ee", shirt = "b58ad0", shirtDark = "fff6e6", pants = "7a4a6a" }, 1, { { "ball", "e6e3ee", 0, 5.9, -0.3, 1.1, 1, 1.1 }, { "box", "e8432f", 1.3, 1.4, 0.3, 0.5, 0.9, 1 } })
S.cook = zombie({ skin = "f0b48a", hair = "ffffff", shirt = "fffaf0", shirtDark = "e8432f", pants = "5a6a8a" }, 1.3, { { "cyl", "ffffff", 0, 6.1, 0, 2, 1.5, 2 }, { "ball", "ffffff", 0, 6.9, 0, 2.6, 1.3, 2.6 } })
S.frog = zombie({ skin = "d7e07a", hair = "3fae5a", shirt = "3fae5a", shirtDark = "f4ee9a", pants = "3fae5a" }, 1.1, { { "ball", "fffdf4", 0.7, 5.8, 0.2, 0.9, 0.9, 0.9 }, { "ball", "fffdf4", -0.7, 5.8, 0.2, 0.9, 0.9, 0.9 } })
S.sheet = zombie({ skin = "f4f2ff", hair = "f4f2ff", shirt = "f4f2ff", shirtDark = "dcd8f4", pants = "dcd8f4" }, 1.15, { { "cyl", "f4f2ff", 0, 1.6, 0, 2.7, 2.2, 2.5 } })
S.captain = zombie({ skin = "7fc7b8", hair = "2f4f8a", shirt = "2f4f8a", shirtDark = "ffc31f", pants = "e8e2d0" }, 1.6, { { "cyl", "fffaf0", 0, 6.2, 0, 3.2, 0.7, 3.2 }, { "ball", "57a85a", 0, 3.6, 1.4, 1.8, 2, 0.9 }, { "box", "8390a5", -2, 2.2, 1.6, 0.4, 0.4, 3.4 } })
S.queen = zombie({ skin = "b7d977", hair = "f0ab3c", shirt = "ffc62e", shirtDark = "3a2a3a", pants = "3a2a3a" }, 1.35, { { "ball", "f0ab3c", 0, 6.6, 0, 2, 2.6, 2 }, { "ball", "ffc62e", 0, 2, -1.8, 2.2, 2, 2.8 }, { "ball", "cfeffa", 2.2, 4.4, -1, 2.6, 1.6, 0.3 }, { "ball", "cfeffa", -2.2, 4.4, -1, 2.6, 1.6, 0.3 } })
S.professor = zombie({ skin = "a9d6c8", hair = "ffffff", shirt = "f4f6ff", shirtDark = "4bd5f0", pants = "4a5a8a" }, 1.2, { { "ball", "ffffff", 0, 6, 0, 3.4, 1.8, 2.8 }, { "cyl", "ff9a3d", 0, 4.6, -1.6, 1, 2.4, 1 }, { "ball", "8fe9ff", 0, 6.4, -1.6, 1.4, 1.4, 1.4 } })
S.mayor = zombie({ skin = "8fbf6a", hair = "f4f2ff", shirt = "5a2a5a", shirtDark = "fff6e6", pants = "33283c" }, 2, { { "cyl", "c9a23e", 0, 5.6, 0, 3.6, 0.2, 3.6 }, { "cyl", "ffc62e", 0, 6.7, 0, 2.5, 2.1, 2.5 }, { "cyl", "a8703c", -2.6, 2, 1.8, 1.8, 0.8, 1.8 } })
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
S.walker2, S.walker3, S.walker4, S.runner2, S.runner3 = S.walker, S.walker, S.walker, S.runner, S.runner
S.lantern = { { "cyl", "3f4a6a", 0, 0.3, 0, 2.4, 0.6, 2.4 }, { "cyl", "3f4a6a", 0, 3.6, 0, 0.5, 6, 0.5 }, { "ball", "ffe99a", 0, 7.4, 0, 2, 2, 2 }, { "cyl", "e8432f", 0, 8.6, 0, 2.2, 0.4, 2.2 } }
S.stand = { { "box", "ffd23e", 0, 1.7, 2, 8.6, 3.2, 0.4 }, { "box", "c98a4b", 0, 3.4, 1.5, 9.4, 0.4, 2.4 }, { "box", "ff5d7e", 0, 8, 0, 9.8, 0.3, 5.6 }, { "box", "fff6e6", 4.2, 4, 0, 0.4, 8, 0.4 }, { "box", "fff6e6", -4.2, 4, 0, 0.4, 8, 0.4 }, { "ball", "ffd23e", 0, 9.7, 0, 3.6, 2.8, 2.8 } }
S.fountain = { { "cyl", "e9dcc8", 0, 1, 0, 14, 2, 14 }, { "cyl", "4bc0ea", 0, 1.1, 0, 12.4, 2, 12.4 }, { "cyl", "e9dcc8", 0, 3.4, 0, 2, 5, 2 }, { "cyl", "e9dcc8", 0, 5.8, 0, 6.5, 0.7, 6.5 }, { "ball", "8fe3ff", 0, 7.8, 0, 2, 4, 2 } }
S.boat = { { "ball", "e8432f", 0, 2.4, 0, 7.4, 5, 16 }, { "ball", "c98a4b", 0, 3.6, 0, 6.8, 1.4, 15 }, { "box", "fff6e6", 0, 5.8, -1.2, 4, 3.4, 4.4 }, { "box", "2f8fd6", 0, 7.7, -1.2, 4.8, 0.5, 5.2 }, { "cyl", "ffc31f", 0, 9, -1.8, 1.7, 2.5, 1.7 } }
S.carousel = { { "cyl", "8a4fd0", 0, 0.6, 0, 18, 1.2, 18 }, { "cyl", "ffd23e", 0, 5.6, 0, 4, 9, 4 }, { "cyl", "ff5d7e", 0, 11, 0, 18.6, 1.4, 18.6 }, { "cyl", "fff6e6", 0, 12.6, 0, 12, 2, 12 }, { "cyl", "ff5d7e", 0, 14.4, 0, 6, 1.8, 6 } }
S.container = { { "box", "ffffff", 0, 2.85, 0, 5.2, 5.6, 12.4 } }
S.gazebo = { { "cyl", "e9dcc8", 0, 0.5, 0, 16, 1, 16 }, { "box", "fff6e6", 5, 5, 5, 0.6, 8, 0.6 }, { "box", "fff6e6", -5, 5, 5, 0.6, 8, 0.6 }, { "box", "fff6e6", 5, 5, -5, 0.6, 8, 0.6 }, { "box", "fff6e6", -5, 5, -5, 0.6, 8, 0.6 }, { "cyl", "ff9fc8", 0, 9.6, 0, 17, 1.4, 17 }, { "cyl", "ff9fc8", 0, 11.2, 0, 9, 2, 9 } }
-- Late arrivals, levels 27 to 57
S.courier = zombie({ skin = "a4d67a", hair = "ff7a3c", shirt = "2f6fd0", shirtDark = "ffd23e", pants = "33406a" }, 0.95, { { "ball", "ff7a3c", 0, 5.4, -0.1, 2.5, 1.4, 2.6 }, { "box", "ffd23e", 0, 3, -1.3, 1.7, 2, 1.1 }, { "box", "e8432f", 1.2, 2.2, 1.6, 1.1, 1, 1 } })
S.trolley = zombie({ skin = "8fd0a8", hair = "c3cbd8", shirt = "7a4ad0", shirtDark = "ffb52e", pants = "4a4460" }, 1, { { "ball", "c3cbd8", 0, 5.4, -0.1, 2.6, 1.3, 2.6 }, { "box", "aeb8c8", 0, 2.2, 3, 2.1, 1.5, 2.6 }, { "box", "e8432f", 0, 3, 1.6, 2, 0.25, 0.25 }, { "box", "4bd5f0", 0, 3, 3, 1, 1, 1 } })
S.paster = zombie({ skin = "d9c27a", hair = "fff6e6", shirt = "f6f1e4", shirtDark = "5a9ad0", pants = "f6f1e4" }, 1.05, { { "box", "fff6e6", 0, 5.7, 0, 2, 0.9, 1.2 }, { "cyl", "8390a5", 1.3, 1, 0.3, 1, 1, 1 }, { "cyl", "ff8fc0", 0, 3.2, -1.1, 0.5, 2.6, 0.5, { rz = 0.3 } } })
S.washer = zombie({ skin = "b4dc88", hair = "7fdcf5", shirt = "ff9ac0", shirtDark = "e8689c", pants = "8fc4ea" }, 1.05, { { "ball", "7fdcf5", 0, 5.6, -0.2, 2.5, 1.6, 2.4 }, { "box", "e0a35c", 0, 4.4, 1.6, 0.3, 0.7, 0.3 } })
S.ladder = zombie({ skin = "8fc87a", hair = "7a6a5a", shirt = "f2efe2", shirtDark = "8a5a3a", pants = "3f6f9a" }, 1, { { "box", "e0a24a", 0.7, 4, -1.2, 0.25, 7.6, 0.3 }, { "box", "e0a24a", -0.7, 4, -1.2, 0.25, 7.6, 0.3 }, { "box", "c98a3a", 0, 2, -1.2, 1.4, 0.2, 0.2 }, { "box", "c98a3a", 0, 4.2, -1.2, 1.4, 0.2, 0.2 }, { "box", "c98a3a", 0, 6.4, -1.2, 1.4, 0.2, 0.2 } })
S.hush = zombie({ skin = "c2d8a0", hair = "2f2440", shirt = "8a3f7a", shirtDark = "ffb52e", pants = "3a3560" }, 0.85, { { "box", "e8432f", 0, 5.8, 0, 1.7, 0.35, 1.3 }, { "box", "ffb52e", 0, 6.1, 0, 1.5, 0.3, 1.1 }, { "box", "2fa58c", 1.1, 2.9, 0.8, 1, 0.9, 1.2 } })
S.gong = zombie({ skin = "9ccf8a", hair = "f4f2ff", shirt = "8a4f2c", shirtDark = "6b3a20", pants = "5a4a8a" }, 1.4, { { "box", "8a4f2c", 0, 2.6, 0, 3, 3, 2 }, { "cyl", "fffaf0", 0, 3.4, 1.1, 1.8, 0.2, 1.8, { rx = 1.571 } }, { "ball", "ffc62e", 0, 1.9, 1.1, 0.7, 0.7, 0.3 }, { "cyl", "4f8fc4", 0, 6, 0, 2, 1.6, 2 } })
S.purl = zombie({ skin = "a8d488", hair = "e87a4a", shirt = "c93f8a", shirtDark = "ffd23e", pants = "4a5a9a" }, 1.8, { { "ball", "7a5ad0", 0, 6.7, 0, 2.3, 2.3, 2.3 }, { "cyl", "4bc0c8", 0, 3.5, 0, 2.6, 0.7, 2.4 }, { "cyl", "4bd5f0", 2, 2.6, 1.4, 0.25, 3.6, 0.25, { rx = 1.571 } }, { "cyl", "ffd23e", -2, 2.6, 1.4, 0.25, 3.6, 0.25, { rx = 1.571 } } })
S.suds = zombie({ skin = "9fd8c0", hair = "e4f4ff", shirt = "f4f7ff", shirtDark = "7fc4f0", pants = "7a5ad0" }, 1.5, { { "box", "f4f7ff", 0, 2.6, 0, 3.3, 3, 2.3 }, { "cyl", "2f4a7a", 0, 2.5, 1.2, 1.9, 0.2, 1.9, { rx = 1.571 } }, { "ball", "ffffff", 0, 6.3, 0, 2.8, 2, 2.4 }, { "ball", "eaf6ff", 0, 7.4, 0, 1.6, 1.6, 1.6 } })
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
