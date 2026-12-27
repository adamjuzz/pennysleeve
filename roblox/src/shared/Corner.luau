-- "Your corner": a small island of street that belongs to a player. This file holds the rules and the list of things.
-- The server decides (src/server/Corners.luau), the client draws (src/client/CornerView.luau).
-- In the save: `corner` (what you bought, what stands where, the plant, who you said "Nice!" to), `nices` and `blooms`.
local Data = require(script.Parent.Data)
local Extra = require(script.Parent.Extra)
local Corner = {}
local floor, clamp = math.floor, math.clamp

Corner.FROM = 2 -- the level that opens it
Corner.AT = Vector3.new(700, 0, 0) -- far from the street. Everybody's corner is on this same spot; each client draws only the one it is in
Corner.ROOM = { x0 = -31, x1 = 31, z0 = -14.5, z1 = 20.5 } -- how far you can walk, seen from AT
Corner.START = Vector3.new(0, 0, 5)
-- Twelve places for things: x, z from the middle, and which way they face
Corner.SPOTS = {
	{ -26, -11, 0.5 }, { -14.5, -11, 0.2 }, { 14.5, -11, -0.2 }, { 26, -11, -0.5 },
	{ -27, 1, 0.9 }, { -14, 1, 0.4 }, { 14, 1, -0.4 }, { 27, 1, -0.9 },
	{ -25, 13, 0.9 }, { -11, 13.5, 0.3 }, { 11, 13.5, -0.3 }, { 25, 13, -0.9 },
}
Corner.PLANT = { -7, -12.5 }
Corner.POST = { 7, -12.5 }
Corner.REACH = 5.5 -- this near counts as "in front of it"
-- Light and air, the same fields as Data.LOOKS
Corner.LOOK = { clock = 16.4, bright = 2.6, ambient = "94827c", outdoor = "cdb4a4", haze = "ffdcbc", tint = "fff6ea" }

-- ---------- Things ----------
-- model, s (size), tint: what it looks like. base: it stands on a plinth; up: how high above it. act: what it does (CornerView)
-- cost: coins. need: like Data.HATS; it is yours as soon as you get there
Corner.THINGS = {
	{ k = "bench", name = "Street bench", model = "bench", s = 1, need = { "level", 2 }, act = "wobble" },
	{ k = "pot", name = "Flower pot", model = "pot", s = 1.5, need = { "level", 2 }, act = "petals" },
	{ k = "lamp", name = "Street lamp", model = "lamp", s = 0.95, need = { "level", 3 }, act = "light" },
	{ k = "petbed", name = "Buddy bed", model = "petbed", s = 1.15, need = { "level", 5 }, act = "nap" },
	{ k = "gnome", name = "Singing gnome", model = "gnome", s = 0.75, need = { "favs", 5 }, act = "sing" },
	{ k = "boom", name = "Boombox", model = "boombox", s = 1.15, need = { "level", 9 }, act = "party" },
	{ k = "duck", name = "Giant bath duck", model = "bigduck", s = 1, need = { "stamps", 6 }, act = "quack" },
	{ k = "tramp", name = "Trampoline", model = "tramp", s = 1.35, need = { "level", 14 }, act = "bounce" },
	{ k = "hedgie", name = "Hedge zombie", model = "hedgie", s = 1, need = { "kills", 2500 }, act = "wobble" },
	{ k = "balloons", name = "Balloons", model = "balloons", s = 0.7, need = { "dailies", 3 }, act = "wobble" },
	{ k = "snowman", name = "Snowman", model = "snowman", s = 0.95, need = { "level", 20 }, act = "snow" },
	{ k = "stand", name = "Lemonade stand", model = "stand", s = 0.85, need = { "favs", 30 }, act = "splash" },
	{ k = "thanks", name = "Thank-you star", model = "star", s = 1.5, base = true, up = 0.9, need = { "nices", 5 }, act = "spin" },
	{ k = "goldgnome", name = "Golden gnome", model = "gnome", tint = "ffd25a", s = 0.6, base = true, need = { "blooms", 3 }, act = "sing" },
	{ k = "cake", name = "Party cake", model = "hatcake", s = 1.7, base = true, need = { "weeks", 1 }, act = "confetti" },
	{ k = "ball", name = "Mirror ball", model = "hatdisco", s = 1.5, base = true, up = 0.9, need = { "encores", 1 }, act = "spin" },
	{ k = "cup", name = "Champion's cup", model = "hattrophy", s = 1.8, base = true, need = { "masters", 6 }, act = "confetti" },

	{ k = "pinwheel", name = "Garden windmill", model = "pinwheel", s = 1.15, cost = 150, act = "whirl" },
	{ k = "teatable", name = "Tea table", model = "teatable", s = 1.05, cost = 300, act = "wobble" },
	{ k = "sofa", name = "Street sofa", model = "sofa", s = 1.05, cost = 500, act = "wobble" },
	{ k = "hammock", name = "Hammock", model = "hammock", s = 1.05, cost = 700, act = "swing" },
	{ k = "campfire", name = "Campfire", model = "campfire", s = 1.1, cost = 1000, act = "fire" },
	{ k = "pond", name = "Fish pond", model = "pond", s = 1.05, cost = 1500, act = "splash" },
	{ k = "bubbler", name = "Bubble machine", model = "bubbler", s = 1.1, cost = 2000, act = "bubbles" },
	{ k = "musicbox", name = "Music box", model = "musicbox", s = 1.15, cost = 2500, act = "tune" },
	{ k = "telescope", name = "Telescope", model = "telescope", s = 1.2, cost = 3500, act = "stars" },
	{ k = "fountain", name = "Fountain", model = "fountain", s = 0.6, cost = 5000, act = "splash" },
	{ k = "carousel", name = "Little carousel", model = "carousel", s = 0.46, cost = 9000, act = "ride" },
}
for _, e in Data.ALBUM do -- a statue of every boss you beat. New bosses get one by themselves
	if Data.FOES[e[1]].boss then
		table.insert(Corner.THINGS, { k = "st_" .. e[1], name = `Statue: {e[2]}`, model = e[1], s = 0.72, base = true, need = { e[1], 1 }, act = "dance" })
	end
end
Corner.THING = {}
for _, T in Corner.THINGS do
	Corner.THING[T.k] = T
end
function Corner.models(T) -- the names Meshes.load wants
	local m = T.tint and T.model .. "/" .. T.tint or T.model
	return T.base and { m, "plinth" } or { m }
end

-- ---------- What is yours ----------
Corner.need = nil :: any -- Progress.need; Progress puts it here
function Corner.has(P, k)
	local T = Corner.THING[k]
	if not T then
		return false
	elseif T.cost then
		return P.corner.own[k] == true
	end
	local have, need = Corner.need(P, T.need)
	return have >= need
end
function Corner.count(P)
	local n = 0
	for _, T in Corner.THINGS do
		n += Corner.has(P, T.k) and 1 or 0
	end
	return n
end
function Corner.spotOf(P, k) -- where it stands, or nil
	return table.find(P.corner.spots, k)
end

-- ---------- The plant ----------
Corner.GROWN = 5 -- days of water until it blooms
Corner.STAGE = { [0] = "growa", "growa", "growb", "growb", "growc", "growd" }
Corner.BLOOM = { coins = 150, bolts = 10 }
function Corner.plant(P, now) -- "pick", "water" or "wait"
	local G = P.corner.plant
	return G.n >= Corner.GROWN and "pick" or G.day < floor(now / 86400) and "water" or "wait"
end
function Corner.todo(P, now) -- is there a reason to go and look? In words, or nil
	if P.level < Corner.FROM then
		return nil
	end
	local plant = Corner.plant(P, now)
	return plant == "pick" and "Your flower is open" or Corner.count(P) > P.corner.knew and "New for your corner" or plant == "water" and "Water your plant" or nil
end

-- ---------- "Nice!" ----------
Corner.NICE = 15 -- coins for both
Corner.NICE_DAY = 20 -- so many a day you can give, and so many bring you coins
function Corner.mayNice(P, id, now) -- did this player not say it to them today?
	local C = P.corner
	return C.niceDay ~= floor(now / 86400) or #C.niceTo < Corner.NICE_DAY and not table.find(C.niceTo, id)
end
local function niceDay(P, now) -- false: another server's clock was ahead, wait for it
	local C, day = P.corner, floor(now / 86400)
	if C.niceDay < day then
		C.niceDay, C.niceTo, C.niceGot = day, {}, 0
	end
	return C.niceDay == day
end
function Corner.nice(P, id, Q, now) -- P says it to Q, whose user id is `id`. Returns what each of them gets, or nil
	if not niceDay(P, now) or not Corner.mayNice(P, id, now) or not niceDay(Q, now) then
		return nil
	end
	table.insert(P.corner.niceTo, id)
	Q.nices += 1
	Q.corner.niceGot += 1
	local pay = Q.corner.niceGot <= Corner.NICE_DAY and Corner.NICE or 0
	P.coins += Corner.NICE
	Q.coins += pay
	return Corner.NICE, pay
end

-- ---------- What a player may ask for. Each returns true, or nil if it is not allowed ----------
Corner.ACT = {}
function Corner.ACT.open(P) -- comes in. The very first time two things are already there
	local C = P.corner
	if not C.seen then
		C.seen = true
		if C.spots[6] == "" and Corner.has(P, "bench") and not Corner.spotOf(P, "bench") then
			C.spots[6] = "bench"
		end
		if C.spots[7] == "" and Corner.has(P, "pot") and not Corner.spotOf(P, "pot") then
			C.spots[7] = "pot"
		end
	end
	C.knew = Corner.count(P)
	return true
end
function Corner.ACT.put(P, arg) -- "3 bench": put it on spot 3. "3 ": take away what is there
	local i, k = nil, nil
	if type(arg) == "string" and #arg < 40 then
		i, k = arg:match("^(%d%d?) ([%w_]*)$")
	end
	i = tonumber(i)
	local spots = P.corner.spots
	if not i or not spots[i] or spots[i] == k or k ~= "" and not Corner.has(P, k) then
		return nil
	end
	local was = k ~= "" and Corner.spotOf(P, k)
	if was then -- there is one of each, so it moves
		spots[was] = ""
	end
	spots[i] = k
	return true
end
function Corner.ACT.buy(P, k)
	local T = type(k) == "string" and Corner.THING[k]
	if not T or not T.cost or P.corner.own[k] or P.coins < T.cost then
		return nil
	end
	P.coins -= T.cost
	P.corner.own[k] = true
	P.corner.knew += 1
	return true
end
function Corner.ACT.water(P, _, now) -- also returns what the flower gave
	local G, can = P.corner.plant, Corner.plant(P, now)
	if can == "water" then
		G.n, G.day = G.n + 1, floor(now / 86400)
		return true, {}
	elseif can == "pick" then
		G.n = 0
		P.blooms += 1
		local got = {}
		Extra.give(P, got, "coins", Corner.BLOOM.coins)
		Extra.give(P, got, "bolts", Corner.BLOOM.bolts)
		if P.blooms % 3 == 0 then
			Extra.give(P, got, "wood", 1)
		end
		return true, got
	end
	return nil
end

-- ---------- In the save ----------
local function num(v, lo, hi, def)
	return type(v) == "number" and v == v and clamp(floor(v), lo, hi) or def
end
function Corner.clean(P, d, now) -- called by Progress.clean when the rest of P is ready. d: the save, which may be old or broken
	local C = type(d.corner) == "table" and d.corner or {}
	local function tab(k)
		return type(C[k]) == "table" and C[k] or {}
	end
	local day = floor(now / 86400)
	P.nices, P.blooms = num(d.nices, 0, 1e9, 0), num(d.blooms, 0, 1e6, 0)
	local N = { own = {}, spots = {}, seen = C.seen == true, knew = 0, plant = { n = num(tab("plant").n, 0, Corner.GROWN, 0), day = num(tab("plant").day, 0, day + 1, 0) }, niceDay = num(C.niceDay, 0, day + 1, 0), niceTo = {}, niceGot = num(C.niceGot, 0, 1e6, 0) }
	P.corner = N
	for _, T in Corner.THINGS do
		if T.cost and tab("own")[T.k] == true then
			N.own[T.k] = true
		end
	end
	for i in Corner.SPOTS do
		local k = tab("spots")[i]
		N.spots[i] = type(k) == "string" and not table.find(N.spots, k) and Corner.has(P, k) and k or ""
	end
	for i = 1, Corner.NICE_DAY do
		local id = num(tab("niceTo")[i], 0, 1e15, 0)
		if id > 0 and not table.find(N.niceTo, id) then
			table.insert(N.niceTo, id)
		end
	end
	N.knew = num(C.knew, 0, Corner.count(P), 0)
end

return Corner
