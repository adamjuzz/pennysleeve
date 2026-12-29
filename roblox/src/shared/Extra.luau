-- Reasons to come back: encores after the last level, the weekly event, mastery goals and titles.
-- Data and rules only. Progress.luau keeps the numbers in the save; Pages.luau shows them.
local Data = require(script.Parent.Data)
local Extra = {}
local floor, min, max = math.floor, math.min, math.max

local function num(v, lo, hi, def)
	return type(v) == "number" and v == v and math.clamp(floor(v), lo, hi) or def
end
-- Adds something to the purse and to the list of what you got
function Extra.give(P, got, k, n)
	if n < 1 then
		return
	end
	P[k] += n
	for _, e in got do
		if e.k == k then
			e.n += n
			return
		end
	end
	table.insert(got, { k = k, n = n })
end
local give = Extra.give

-- ---------- Encores ----------
Extra.ENCORES = 5
Extra.LAST = #Data.LEVELS
-- "play" sends one number: a level, or encore times 1000 plus the level
function Extra.join(lv, n)
	return n > 0 and n * 1000 + lv or lv
end
function Extra.split(code) -- level, encore (0: the normal game)
	if code < 1000 then
		return code, 0
	end
	return code % 1000, code // 1000
end
function Extra.encoreOpen(P, n) -- the first one opens when the game is beaten, the next when the one before is
	if n == 1 then
		return P.beaten >= Extra.LAST
	end
	return n >= 1 and n <= Extra.ENCORES and Extra.encoreOpen(P, 1) and P.enc[n - 1] >= Extra.LAST
end
function Extra.mayPlay(P, code) -- may this player start this encore level?
	if type(code) ~= "number" or code ~= floor(code) or code < 1000 or code > 1e6 then
		return false
	end
	local lv, n = Extra.split(code)
	return lv >= 1 and lv <= Extra.LAST and Extra.encoreOpen(P, n) and lv <= P.enc[n] + 1
end
-- The extra rule of a level: always the same for the same level and encore
local BAN = { kills = { giant = true } } -- too slow together
function Extra.rule(lv, n)
	local L, pool = Data.LEVELS[lv], {}
	for _, T in Data.TWISTS do
		if T.k ~= L.twist and not (BAN[L.goal] and BAN[L.goal][T.k]) then
			table.insert(pool, T)
		end
	end
	return pool[(lv * 5 + n) % #pool + 1]
end
-- The same level again, about as hard as overtime, and harder with every encore. Goes to Sim.new
function Extra.encore(lv, n)
	if n < 1 then
		return nil
	end
	local B = Data.LEVELS[lv]
	local L = table.clone(B)
	local late = Data.LEVELS[lv > 40 and lv or 40 + (lv - 1) % 20 + 1]
	L.mix = table.clone(B.mix)
	for k, w in late.mix do -- everybody turns up, but the level's own crowd stays the biggest
		L.mix[k] = L.mix[k] or w * 0.5
	end
	local job = B.goal == "light" or B.goal == "push" or B.goal == "guard"
	L.hp = max(B.hp, (6 + lv * 0.08) * (job and 0.75 or 1)) * (1 + 0.22 * n)
	L.tough, L.grow, L.rest, L.calm = 1.1, max(B.grow, 2), nil, nil -- no beginner's luck here
	L.dmg = max(B.dmg, 3 + lv * 0.02) * (1 + 0.07 * n)
	L.alive = min(100, floor(max(B.alive, job and 56 or 68) * (1 + 0.04 * n)))
	if B.bossHp then
		L.boss = Data.bossOf(lv, n)
		L.bossHp = max(B.bossHp, 14000 + lv * 150) * (1 + 0.22 * n)
	end
	local T = Extra.rule(lv, n)
	if B.twist then
		L.extra = T.k -- takes over half way
	else
		L.twist = T.k
	end
	return { L = L, n = n, tier = max(lv, 40) + n * 2 }
end
function Extra.encorePay(lv, n) -- coins for every win, coins for the first win. A key comes with the first win too
	return floor(Data.pay(lv) * (1 + 0.2 * n) + 0.5), 200 + lv * 5 + n * 20
end

-- ---------- Weekly event ----------
-- foe: clear `per` of them for one more stamp. street: a number from Data.LOOKS
Extra.WEEKS = {
	{ k = "party", name = "Street party week", twist = "disco", foe = "runner", per = 100, street = 4, title = "Dance captain" },
	{ k = "gran", name = "Grumpy gran week", twist = "rush", foe = "gran", per = 15, street = 7, title = "Gran's favourite" },
	{ k = "small", name = "Small fry week", twist = "tiny", foe = "walker", per = 150, street = 1, title = "Crumb sweeper" },
	{ k = "slip", name = "Slippery week", twist = "ice", foe = "frog", per = 15, street = 3, title = "Ice dancer" },
	{ k = "giant", name = "Giant week", twist = "giant", foe = "brute", per = 10, street = 6, title = "Giant tickler" },
	{ k = "fuse", name = "Short fuse week", twist = "fuses", foe = "bomber", per = 20, street = 8, title = "Spark plug" },
	{ k = "van", name = "Van parade week", twist = "vans", foe = "lid", per = 12, street = 2, title = "Van spotter" },
	{ k = "mole", name = "Big ones week", twist = "big", foe = "mole", per = 12, street = 5, title = "Mole patrol" },
	{ k = "pay", name = "Pay week", twist = "pay", foe = "cook", per = 10, street = 9, title = "Pocket jingler" },
}
Extra.TRACK = { -- how many stamps, and what they give. The last one also gives the title of the week
	{ at = 4, k = "coins", n = 100 }, { at = 10, k = "bolts", n = 10 }, { at = 18, k = "wood", n = 1 }, { at = 28, k = "coins", n = 200 }, { at = 40, k = "bolts", n = 20 },
	{ at = 55, k = "wood", n = 2 }, { at = 72, k = "coins", n = 400 }, { at = 92, k = "bolts", n = 40 }, { at = 115, k = "gold", n = 1 }, { at = 140, k = "gold", n = 1, title = true },
}
Extra.STAMP_WIN, Extra.STAMP_FOE = 2, 3 -- for winning; the most you can get for clearing the zombie of the week
function Extra.week(now) -- which week (they start on Monday, midnight UTC), its theme, seconds left
	local w = floor((now / 86400 + 3) / 7)
	return w, Extra.WEEKS[w % #Extra.WEEKS + 1], (w * 7 + 4) * 86400 - now
end
function Extra.leftText(secs)
	local h = max(0, floor(secs / 3600))
	return h >= 24 and `{h // 24} d {h % 24} h left` or h >= 1 and `{h} h left` or "Less than 1 h left"
end
function Extra.stamps(r, now) -- what one run is worth. r: see Progress.finish
	local _, T = Extra.week(now)
	local n
	if r.level == 0 then
		n = r.secs >= 60 and 1 + min(4, r.secs // 120) or 0
	else
		n = r.won and 1 + Extra.STAMP_WIN or r.done >= 0.25 and 1 or 0
	end
	if n < 1 then
		return 0
	end
	n += min(Extra.STAMP_FOE, (r.album and r.album[T.foe] or 0) // T.per)
	n += r.twists and r.twists[T.twist] and 1 or 0
	local lv = r.level == -1 and select(3, Data.daily(floor(now / 86400))) or r.level
	n += lv > 0 and Data.look(lv) == Data.LOOKS[T.street] and 1 or 0
	return floor(n)
end
local function takeWeek(P, i, got) -- hands over one prize
	local Q = Extra.TRACK[i]
	P.eventGot[i] = true
	give(P, got, Q.k, Q.n)
	if Q.title then
		local T = Extra.WEEKS[P.week % #Extra.WEEKS + 1]
		P.weeks += 1
		P.titles[T.k] = true
		return T.k
	end
	return nil
end
local function emptyWeek(P, w)
	P.week, P.event, P.eventGot = w, 0, {}
	for i in Extra.TRACK do
		P.eventGot[i] = false
	end
end
function Extra.newWeek(P, now)
	local w = Extra.week(now)
	if w <= P.week then -- a server whose clock is a little behind changes nothing
		return
	end
	if P.week > 0 then
		for i, Q in Extra.TRACK do -- earned but forgotten: you still get it
			if P.event >= Q.at and not P.eventGot[i] then
				takeWeek(P, i, {})
			end
		end
	end
	emptyWeek(P, w)
end

-- ---------- Titles: worn over your head ----------
Extra.TITLES = {
	{ k = "enc1", name = "Back for more", color = "9be05a", how = "Finish Encore 1" }, { k = "enc2", name = "Twice as brave", color = "4bd5f0", how = "Finish Encore 2" },
	{ k = "enc3", name = "Crowd favourite", color = "ff8fc0", how = "Finish Encore 3" }, { k = "enc4", name = "Never tired", color = "ff9a3d", how = "Finish Encore 4" },
	{ k = "enc5", name = "Star of the show", color = "ffc62e", how = "Finish Encore 5" },
	{ k = "handy", name = "Handy neighbour", color = "9be05a", how = "Take 8 mastery prizes", masters = 8 }, { k = "legend", name = "Street legend", color = "ffc62e", how = "Take every mastery prize" },
}
for _, T in Extra.WEEKS do
	table.insert(Extra.TITLES, { k = T.k, name = T.title, color = "bfe3f0", how = T.name })
end
Extra.TITLE = {}
for _, T in Extra.TITLES do
	Extra.TITLE[T.k] = T
end

-- ---------- Mastery: long goals, no hurry ----------
-- have: how far this player is
Extra.MASTERY = {}
local function goal(k, icon, text, need, prize, n, have)
	table.insert(Extra.MASTERY, { k = k, icon = icon, text = text, need = need, prize = prize, n = n, have = have })
end
for _, k in Data.WEAPON_ORDER do
	goal("evo_" .. k, k, `{Data.WEAPONS[k].name}: win 10 times with a final form`, 10, "coins", 500, function(P)
		return P.evoWins[k]
	end)
end
for _, k in Data.TRAIT_ORDER do
	goal("elite_" .. k, "medal", `Beat 20 elites: {Data.TRAITS[k].name}`, 20, "bolts", 40, function(P)
		return P.elites[k]
	end)
end
goal("kills", "walker", "Clear 50,000 zombies", 50000, "gold", 3, function(P)
	return P.kills
end)
goal("bosses", "foreman", "Beat 100 bosses", 100, "gold", 2, function(P)
	local n = 0
	for _, e in Data.ALBUM do
		n += Data.FOES[e[1]].boss and P.album[e[1]] or 0
	end
	return n
end)
goal("stars", "star", "Get every star on every street", #Data.LEVELS * 3, "gold", 5, function(P)
	local n = 0
	for _, s in P.stars do
		n += s
	end
	return n
end)
goal("dailies", "goldkey", "Win 30 daily challenges", 30, "gold", 2, function(P)
	return P.dailies
end)
goal("favs", "parcel", "Do 150 street favours", 150, "gold", 2, function(P)
	return P.favs
end)
goal("night", "lantern", "Hold out 15 minutes in All night", 15, "gold", 2, function(P)
	return P.night // 60
end)
goal("weeks", "hatcake", "Finish 5 weekly events", 5, "gold", 3, function(P)
	return P.weeks
end)
local function countMasters(P)
	local n = 0
	for _ in P.mastery do
		n += 1
	end
	P.masters = n
	for k, need in { handy = Extra.TITLE.handy.masters, legend = #Extra.MASTERY } do
		if n >= need then
			P.titles[k] = true
		end
	end
end
function Extra.masterReady(P) -- how many prizes wait
	local n = 0
	for _, G in Extra.MASTERY do
		n += not P.mastery[G.k] and G.have(P) >= G.need and 1 or 0
	end
	return n
end
function Extra.weekReady(P)
	local n = 0
	for i, Q in Extra.TRACK do
		n += not P.eventGot[i] and P.event >= Q.at and 1 or 0
	end
	return n
end

-- ---------- In the save ----------
function Extra.clean(P, d, now) -- called by Progress.clean. d: the save, which may be old or broken
	local function tab(k)
		return type(d[k]) == "table" and d[k] or {}
	end
	P.enc, P.encores, P.titles, P.title, P.evoWins, P.elites, P.mastery = {}, 0, {}, "", {}, {}, {}
	for n = 1, Extra.ENCORES do
		P.enc[n] = Extra.encoreOpen(P, n) and num(tab("enc")[n], 0, Extra.LAST, 0) or 0
		if P.enc[n] >= Extra.LAST then
			P.encores += 1
			P.titles["enc" .. n] = true
		end
	end
	for _, k in Data.WEAPON_ORDER do
		P.evoWins[k] = num(tab("evoWins")[k], 0, 1e9, 0)
	end
	for _, k in Data.TRAIT_ORDER do
		P.elites[k] = num(tab("elites")[k], 0, 1e9, 0)
	end
	for _, T in Extra.WEEKS do
		if tab("titles")[T.k] == true then
			P.titles[T.k] = true
		end
	end
	for _, G in Extra.MASTERY do
		if tab("mastery")[G.k] == true then
			P.mastery[G.k] = true
		end
	end
	countMasters(P)
	P.weeks = num(d.weeks, 0, 1e6, 0)
	local w = Extra.week(now)
	emptyWeek(P, num(d.week, 0, w + 1, 0)) -- one ahead at most: another server's clock
	P.event = num(d.event, 0, 1e6, 0)
	for i in Extra.TRACK do
		P.eventGot[i] = tab("eventGot")[i] == true
	end
	if type(d.title) == "string" and P.titles[d.title] then
		P.title = d.title
	end
end
-- Elites are counted with the album, under names like "elite_stomp"
function Extra.count(P, k, n)
	local t = k:match("^elite_(%a+)$")
	if t and P.elites[t] then
		P.elites[t] += n
	end
end
function Extra.after(P, r, now, got) -- at the end of every run, in every mode
	if r.won then
		for k in r.evo or {} do
			if P.evoWins[k] then
				P.evoWins[k] += 1
			end
		end
	end
	give(P, got, "event", Extra.stamps(r, now))
end

-- ---------- What a player may ask for ----------
Extra.ACT = {}
function Extra.ACT.week(P, i, now) -- also returns the title that came with it
	Extra.newWeek(P, now)
	local Q = type(i) == "number" and Extra.TRACK[i]
	if not Q or P.eventGot[i] or P.event < Q.at then
		return nil
	end
	local got = {}
	return got, takeWeek(P, i, got)
end
function Extra.ACT.mastery(P, k)
	for _, G in Extra.MASTERY do
		if G.k == k and not P.mastery[k] and G.have(P) >= G.need then
			local got, had = {}, table.clone(P.titles)
			P.mastery[k] = true
			give(P, got, G.prize, G.n)
			countMasters(P)
			return got, P.titles.legend and not had.legend and "legend" or P.titles.handy and not had.handy and "handy" or nil
		end
	end
	return nil
end
function Extra.ACT.title(P, k) -- put it on, or take it off
	if type(k) ~= "string" or not P.titles[k] then
		return nil
	end
	P.title = P.title == k and "" or k
	return {}
end

return Extra
