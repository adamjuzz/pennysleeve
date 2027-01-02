-- Looks you can wear: trails behind you, paints for your weapons, and pops (what a cleared zombie bursts into).
-- Only for the eyes: nothing here makes anybody stronger. Data and rules only; src/client/LooksView.luau draws them.
-- A look is earned (`need`, like the hats), bought with coins (`cost`), or part of a season (see Season.luau).
local Looks = {}

Looks.KINDS = { "trail", "paint", "pop" }
Looks.ATTRIBUTE = { trail = "Trail", paint = "Paint" } -- player attributes, so that everybody sees them. A pop is only on your own screen

-- bits: little shapes. shape: ball, box or cyl. size in studs. up: how fast they rise, fall: gravity, life in seconds, spin: turns in the air
-- trail: ribbon = two colours, every: studs between two bits
-- paint: body and slide of the nail gun, tint for what you carry, nail: the colour of your nails, hues: these colours one after the other
-- pop: n bits that fly apart with this speed
local function bits(shape, colors, x, y, z, more)
	local b = { shape = shape, colors = colors, size = { x, y, z }, up = 6, fall = 30, life = 0.8, spin = 0, clear = 0, n = 7, speed = 12, every = 3 }
	for k, v in more or {} do
		b[k] = v
	end
	return b
end
Looks.LIST = {
	-- ---------- Trails ----------
	{ k = "mist", kind = "trail", name = "Night mist", need = { "night", 600 }, ribbon = { "b9a7ff", "6d5fd0" }, bits = bits("ball", { "cfc4ff", "a99bf0" }, 0.9, 0.5, 0.9, { up = 1, fall = 0, life = 0.9, clear = 0.45, every = 4 }) },
	{ k = "chalk", kind = "trail", name = "Chalk line", cost = 1500, ribbon = { "fff8ec", "ffd0e4" }, bits = bits("box", { "ff8fc0", "4bd5f0", "ffe27a", "ffffff" }, 0.5, 0.1, 0.5, { up = 0, fall = 20, life = 1.2, every = 4 }) },
	{ k = "ribbon", kind = "trail", name = "Rainbow ribbon", cost = 12000, ribbon = { "ff5a5a", "ffb52e", "ffe94a", "6fd44a", "4bb5f0", "b07af0" }, bits = bits("ball", { "ff6fae", "ffd23e", "6fd44a", "4bd5f0", "b98af0" }, 0.4, 0.4, 0.4, { up = 5, fall = 16, life = 0.8, every = 3 }) },
	{ k = "snowtrail", kind = "trail", name = "Snow track", ribbon = { "ffffff", "bfe3f5" }, bits = bits("ball", { "ffffff", "e6f6ff" }, 0.45, 0.45, 0.45, { up = 5, fall = 14, life = 0.9, every = 2.5 }) },
	{ k = "petals", kind = "trail", name = "Petal path", ribbon = { "ffc2dc", "ff8fc0" }, bits = bits("box", { "ff9fc8", "ffd0e2", "ffffff" }, 0.55, 0.08, 0.4, { up = 5, fall = 7, life = 1.1, spin = 1, every = 2.5 }) },
	{ k = "foam", kind = "trail", name = "Sea foam", ribbon = { "e9fbff", "4fc3e8" }, bits = bits("ball", { "ffffff", "bdeffc" }, 0.6, 0.4, 0.6, { up = 3, fall = 8, life = 0.9, clear = 0.2, every = 2.5 }) },
	{ k = "autumn", kind = "trail", name = "Autumn wind", ribbon = { "f2b04a", "c8553a" }, bits = bits("box", { "e0782e", "f2b04a", "c8453a", "a8b84a" }, 0.6, 0.08, 0.45, { up = 7, fall = 9, life = 1.1, spin = 1, every = 2.5 }) },
	{ k = "comet", kind = "trail", name = "Comet", ribbon = { "fff3a0", "ff8a2c", "b04bd0" }, glow = true, bits = bits("ball", { "ffe27a", "ffffff" }, 0.28, 0.28, 0.28, { up = 4, fall = 6, life = 0.7, neon = true, every = 2.5 }) },
	{ k = "sprinkles", kind = "trail", name = "Sprinkles", ribbon = { "ffd0e4", "fff6e6" }, bits = bits("box", { "4bd5f0", "ffd23e", "9be05a", "ff6fae", "b98af0" }, 0.16, 0.16, 0.55, { up = 6, fall = 22, life = 1, spin = 1, every = 2 }) },
	-- ---------- Paints ----------
	{ k = "gold", kind = "paint", name = "Solid gold", need = { "level", 45 }, body = "ffc62e", slide = "e8960f", tint = "ffe07a", nail = "ffd23e", shiny = true },
	{ k = "mint", kind = "paint", name = "Fresh mint", cost = 1500, body = "8ff0c8", slide = "2f9a7a", tint = "c4f7e2", nail = "9bffd6" },
	{ k = "starry", kind = "paint", name = "Starry night", cost = 8000, body = "4a3fb0", slide = "8f7bff", tint = "b3a6ff", nail = "c9bcff", shiny = true },
	{ k = "iceblue", kind = "paint", name = "Ice blue", body = "9fe4ff", slide = "3f9fd0", tint = "c9f0ff", nail = "bff2ff", shiny = true },
	{ k = "ladybird", kind = "paint", name = "Ladybird", body = "e8392c", slide = "3a2f42", tint = "ff9a8a", nail = "ff6a5a" },
	{ k = "beachball", kind = "paint", name = "Beach ball", body = "ffd23e", slide = "35a8e0", tint = "ffe9a0", nail = "4bd5f0" },
	{ k = "harvest", kind = "paint", name = "Pumpkin", body = "f08a24", slide = "4f9440", tint = "ffc48a", nail = "ffab4a" },
	{ k = "neon", kind = "paint", name = "Neon sign", body = "ff5fd0", slide = "4bf0e0", tint = "ffb0ec", nail = "ff7ae0", glow = true, hues = { "ff5fd0", "8f6bff", "4bd5f0", "6ff07a" } },
	{ k = "candycane", kind = "paint", name = "Candy cane", body = "fff6f2", slide = "e8324a", tint = "ffd0d6", nail = "ff8f9f" },
	-- ---------- Pops ----------
	{ k = "confetti", kind = "pop", name = "Confetti", need = { "stamps", 25 }, bits = bits("box", { "ff6fae", "ffd23e", "4bd5f0", "9be05a" }, 0.5, 0.08, 0.35, { up = 20, fall = 34, life = 1, spin = 2, n = 8 }) },
	{ k = "feathers", kind = "pop", name = "Feathers", cost = 3000, bits = bits("box", { "ffffff", "fff1d6", "ffe3ec" }, 0.22, 0.08, 0.95, { up = 13, fall = 11, life = 1.3, spin = 1, n = 6, speed = 8 }) },
	{ k = "stardust", kind = "pop", name = "Stardust", cost = 6000, bits = bits("ball", { "fff3a0", "ffd23e", "ffffff" }, 0.34, 0.34, 0.34, { up = 16, fall = 22, life = 0.9, neon = true, n = 8, speed = 15 }) },
	{ k = "snowballs", kind = "pop", name = "Snowballs", bits = bits("ball", { "ffffff", "dff3ff" }, 0.75, 0.75, 0.75, { up = 17, fall = 46, life = 0.8, n = 6 }) },
	{ k = "blossom", kind = "pop", name = "Flower burst", bits = bits("box", { "ff8fc0", "ffd23e", "ffffff", "b98af0" }, 0.6, 0.08, 0.6, { up = 16, fall = 18, life = 1.1, spin = 1, n = 7, speed = 10 }) },
	{ k = "bubbles", kind = "pop", name = "Soap bubbles", bits = bits("ball", { "bdeffc", "ffd0f0", "e6ffd6" }, 0.85, 0.85, 0.85, { up = 4, fall = -5, life = 1.2, clear = 0.45, n = 6, speed = 6 }) },
	{ k = "leafpile", kind = "pop", name = "Pile of leaves", bits = bits("box", { "e0782e", "f2b04a", "c8453a", "a8b84a" }, 0.75, 0.08, 0.55, { up = 15, fall = 14, life = 1.2, spin = 1, n = 7, speed = 9 }) },
	{ k = "fireworks", kind = "pop", name = "Little fireworks", bits = bits("box", { "ff5fb0", "4bf0e0", "ffe94a", "8f7bff" }, 0.18, 0.18, 0.7, { up = 15, fall = 24, life = 0.8, neon = true, spin = 1, n = 9, speed = 18 }) },
	{ k = "jellybeans", kind = "pop", name = "Jelly beans", bits = bits("ball", { "ff5a7a", "9be05a", "ffb52e", "b07af0", "4bd5f0" }, 0.45, 0.45, 0.7, { up = 18, fall = 44, life = 0.9, spin = 1, n = 7 }) },
}
Looks.GET = {} -- by name
for _, L in Looks.LIST do
	Looks.GET[L.k] = L
end

-- Progress.need is put here by Progress.luau, which needs this file first
Looks.need = nil :: any
function Looks.has(P, k)
	local L = type(k) == "string" and Looks.GET[k]
	if not L then
		return false
	end
	if P.looks[k] then
		return true
	elseif L.need then
		local have, need = Looks.need(P, L.need)
		return have >= need
	end
	return false
end
function Looks.clean(P, d) -- called by Progress.clean. d: the save, which may be old or broken
	P.looks, P.look = {}, {}
	local had = type(d.looks) == "table" and d.looks or {}
	for _, L in Looks.LIST do
		if had[L.k] == true then
			P.looks[L.k] = true
		end
	end
	for _, kind in Looks.KINDS do
		local k = type(d.look) == "table" and d.look[kind]
		P.look[kind] = type(k) == "string" and P.looks[k] and Looks.GET[k].kind == kind and k or ""
	end
end
function Looks.show(player, P) -- on the server: tells every device what this player wears
	for kind, name in Looks.ATTRIBUTE do
		if player:GetAttribute(name) ~= P.look[kind] then
			player:SetAttribute(name, P.look[kind])
		end
	end
end

-- ---------- What a player may ask for ----------
Looks.ACT = {}
function Looks.ACT.wearlook(P, k) -- put it on, or take it off
	if not Looks.has(P, k) then
		return nil
	end
	local kind = Looks.GET[k].kind
	P.looks[k] = true
	P.look[kind] = P.look[kind] == k and "" or k
	return {}
end
function Looks.ACT.buylook(P, k) -- with coins. You wear it right away
	local L = type(k) == "string" and Looks.GET[k]
	if not L or not L.cost or P.looks[k] or P.coins < L.cost then
		return nil
	end
	P.coins -= L.cost
	P.looks[k] = true
	P.look[L.kind] = k
	return {}
end

return Looks
