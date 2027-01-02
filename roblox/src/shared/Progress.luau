-- Everything you keep between runs: neighbour rank, gear, talents, crates, stars, patrol and daily things.
-- Only the server changes a profile. Clients use the same file to show names, prices and numbers.
-- What Robux can buy is in Store.luau.
local Data = require(script.Parent.Data)
local Store = require(script.Parent.Store)
local Extra = require(script.Parent.Extra) -- encores, the weekly event, mastery and titles
local Talents = require(script.Parent.Talents)
local Giant = require(script.Parent.Giant) -- the giant boss
local Corner = require(script.Parent.Corner) -- the place of your own between runs
local Looks = require(script.Parent.Looks) -- trails, paints and pops
local Season = require(script.Parent.Season)
local Progress = {}
local floor, min, max = math.floor, math.min, math.max

Progress.QUALITY = {
	{ name = "Basic", color = "b9ad9c", mult = 1 },
	{ name = "Good", color = "7fc46a", mult = 1.7 },
	{ name = "Great", color = "58b4d9", mult = 2.7 },
	{ name = "Super", color = "b98af0", mult = 4 },
	{ name = "Golden", color = "ffc62e", mult = 6 },
}
Progress.SLOTS = { "tool", "hat", "gloves", "jacket", "belt", "shoes" }
Progress.SLOT_NAMES = { tool = "First weapon", hat = "Hat", gloves = "Gloves", jacket = "Jacket", belt = "Belt", shoes = "Shoes" }
-- `stat` grows with quality and level. The perk wakes up at Great and doubles at Golden
Progress.GEAR = {
	nail = { slot = "tool", stat = "atk", v = 0.05 }, saw = { slot = "tool", stat = "atk", v = 0.05 }, boom = { slot = "tool", stat = "atk", v = 0.05 },
	mine = { slot = "tool", stat = "atk", v = 0.05 }, bowl = { slot = "tool", stat = "atk", v = 0.05 }, bird = { slot = "tool", stat = "atk", v = 0.05 },
	rocket = { slot = "tool", stat = "atk", v = 0.05 }, dog = { slot = "tool", stat = "atk", v = 0.05 },
	hose = { slot = "tool", stat = "atk", v = 0.05 }, tramp = { slot = "tool", stat = "atk", v = 0.05 }, kite = { slot = "tool", stat = "atk", v = 0.05 }, vacuum = { slot = "tool", stat = "atk", v = 0.05 },
	hardhat = { name = "Hard hat", slot = "hat", stat = "hp", v = 0.05, perk = "armor", pv = 0.04 },
	woolhat = { name = "Woolly hat", slot = "hat", stat = "hp", v = 0.05, perk = "regen", pv = 0.002 },
	workgloves = { name = "Work gloves", slot = "gloves", stat = "atk", v = 0.03, perk = "haste", pv = 0.05 },
	boxgloves = { name = "Boxing gloves", slot = "gloves", stat = "atk", v = 0.03, perk = "crit", pv = 0.05 },
	vest = { name = "Padded vest", slot = "jacket", stat = "hp", v = 0.07, perk = "armor", pv = 0.04 },
	raincoat = { name = "Raincoat", slot = "jacket", stat = "hp", v = 0.07, perk = "dur", pv = 0.1 },
	toolbelt = { name = "Tool belt", slot = "belt", stat = "hp", v = 0.03, perk = "area", pv = 0.06 },
	lunchbox = { name = "Lunch box", slot = "belt", stat = "hp", v = 0.03, perk = "coin", pv = 0.15 },
	shoes = { name = "Running shoes", slot = "shoes", stat = "hp", v = 0.03, perk = "speed", pv = 0.04 },
	wellies = { name = "Wellies", slot = "shoes", stat = "hp", v = 0.03, perk = "armor", pv = 0.03 },
}
local ALL = {}
for k, G in Progress.GEAR do
	if G.slot == "tool" then
		G.name = Data.WEAPONS[k].name
	end
	table.insert(ALL, k)
end
table.sort(ALL)
Progress.MAX_GEAR = 60

local STAT = { atk = "damage", hp = "health", armor = "less damage taken", regen = "health back each second", haste = "faster reload", crit = "double hits", dur = "longer effects", area = "bigger areas", coin = "coins", speed = "running speed" }
local function pct(v)
	return tostring(floor(v * 1000 + 0.5) / 10) .. "%"
end
function Progress.stat(g)
	local G = Progress.GEAR[g.k]
	return G.v * Progress.QUALITY[g.q].mult * (1 + 0.07 * (g.l - 1))
end
function Progress.statText(g)
	return `+{pct(Progress.stat(g))} {STAT[Progress.GEAR[g.k].stat]}`
end
function Progress.perkText(g)
	local G = Progress.GEAR[g.k]
	local n = g.q >= 5 and 2 or 1
	local s = G.perk and `{pct(G.pv * n)} {STAT[G.perk]}` or `Starts each run at level {n + 1}`
	return g.q >= 3 and s or `At Great: {s}`
end
function Progress.cap(q)
	return q * 10
end
function Progress.upCost(g) -- coins, bolts
	return 12 + g.l * 7, 1 + g.l // 2
end

-- Talents: the path, the choices and old saves are in Talents.luau
Progress.TALENTS, Progress.talents = Talents.LIST, Talents

-- ---------- Rank ----------
function Progress.rankNeed(r)
	return 20 + r * 10
end

-- ---------- Crates ----------
Progress.CRATES = {
	wood = { name = "Wooden crate", key = "wood", odds = { 70, 26, 4, 0, 0 } },
	gold = { name = "Golden crate", key = "gold", odds = { 0, 45, 43, 11, 1 }, pity = 10 },
}
-- ---------- All night ----------
Progress.NIGHT_GOALS = { 3, 5, 8, 12 } -- minutes; each one pays a golden key the first time
Progress.GRIT = 150 -- the never-give-up bar: a try that gets 87% of the way adds 87
function Progress.helped(P, level) -- how much help this player gets here: from the second loss in a row on, up to five
	return level > 0 and P.slip.lv == level and math.clamp(P.slip.n - 1, 0, 5) or 0
end
function Progress.lend(own, n) -- own: from Progress.power, n: from Progress.helped
	own.atk, own.hp = (1 + own.atk) * (1 + n * 0.2) - 1, (1 + own.hp) * (1 + n * 0.2) - 1
end
function Progress.friendBonus(P) -- 10% more coins for each friend on the server, up to three
	return 1 + 0.1 * min(P.friends or 0, 3)
end
function Progress.together(P, team) -- what playing together does to your coins: friends on the server, and 10% for everyone in your team, up to three each
	return Progress.friendBonus(P) * (1 + 0.1 * math.clamp((team or 1) - 1, 0, 3))
end
-- ---------- Special moves and the album ----------
function Progress.move(P) -- the one you bring, if you may
	local M = Data.MOVES[P.move]
	return M and P.level >= M.at and P.move or "kick"
end
Progress.STAMPS = { { 50, 400, 2500 }, { 1, 5, 20 } } -- ordinary zombies, bosses
Progress.STAMP_PAY = { { { "coins", 60 }, { "coins", 200 }, { "coins", 600 } }, { { "bolts", 10 }, { "bolts", 25 }, { "gold", 1 } } }
function Progress.stamp(P, k) -- cleared, the next goal (nil when full), what it pays, stamps you have
	local kind, have = Data.FOES[k].boss and 2 or 1, P.stamps[k] or 0
	return P.album[k] or 0, Progress.STAMPS[kind][have + 1], Progress.STAMP_PAY[kind][have + 1], have
end
-- ---------- Buddies ----------
local WORDS = {
	level = function(n)
		return `Reach level {n}`
	end,
	stamps = function(n, have)
		return `Album stamps: {have} of {n}`
	end,
	favs = function(n, have)
		return `Favours in runs: {have} of {n}`
	end,
	night = function(n)
		return `Hold out {n // 60} minutes in All night`
	end,
	kills = function(n, have)
		return `Zombies cleared: {have} of {n}`
	end,
	trench = function(n, have)
		return `Trench coats cleared: {have} of {n}`
	end,
	mayor = function()
		return "Beat Mayor Mould"
	end,
	dj = function()
		return "Beat DJ Moan"
	end,
	dailies = function(n, have)
		return n == 1 and "Win a daily challenge" or `Daily challenges won: {have} of {n}`
	end,
	encores = function(n)
		return `Finish Encore {n}`
	end,
	weeks = function(n, have)
		return `Weekly events finished: {have} of {n}`
	end,
	masters = function(n, have)
		return `Mastery prizes: {have} of {n}`
	end,
	nices = function(n, have)
		return `"Nice!" from visitors: {have} of {n}`
	end,
	blooms = function(n, have)
		return `Flowers grown: {have} of {n}`
	end,
}
function Progress.need(P, N) -- how far you are, how far you must be, in words. N: what and how much, like { "level", 7 }
	local have = 0
	if N[1] == "season" then -- the hat at the end of a season: { "season", 1, hat, name of the season }
		return P.hats[N[3]] and 1 or 0, 1, `Last step of the season "{N[4]}"`
	end
	if N[1] == "stamps" then
		for _, q in P.stamps do
			have += q
		end
	else
		have = P[N[1]] or P.album[N[1]] or 0 -- a number you keep, or how many of one zombie you cleared
	end
	if not WORDS[N[1]] then -- a boss
		return have, N[2], `Beat {Data.FOES[N[1]].boss}`
	end
	return have, N[2], WORDS[N[1]](N[2], min(have, N[2]))
end
Corner.need, Looks.need = Progress.need, Progress.need
function Progress.buddyNeed(P, k)
	return Progress.need(P, Data.BUDDIES[k].need)
end
function Progress.hatReady(P) -- a hat you earned and did not take yet
	for _, H in Data.HATS do
		local have, need = Progress.need(P, H.need)
		if not P.hats[H.k] and have >= need then
			return H
		end
	end
	return nil
end
function Progress.buddyCost(lv)
	return 120 * lv + 30 * lv * lv
end
-- ---------- Daily ----------
Progress.QUESTS = {
	{ text = "Play 3 runs", need = 3, k = "coins", n = 120 },
	{ text = "Clear 400 zombies", need = 400, k = "bolts", n = 12 },
	{ text = "Win 2 levels", need = 2, k = "wood", n = 1 },
}
-- The daily wheel, in the order the prizes sit on it. Odds are percent and shown to the player
Progress.SPIN = {
	{ k = "coins", n = 150, odds = 28 }, { k = "bolts", n = 30, odds = 6 }, { k = "wood", n = 1, odds = 18 }, { k = "coins", n = 400, odds = 12 },
	{ k = "bolts", n = 10, odds = 22 }, { k = "gold", n = 1, odds = 5 }, { k = "revives", n = 1, odds = 8 }, { gear = 4, odds = 1 },
}
Progress.GIFTS = { { k = "coins", n = 100 }, { k = "bolts", n = 10 }, { k = "wood", n = 1 }, { k = "coins", n = 250 }, { k = "bolts", n = 20 }, { k = "wood", n = 2 }, { k = "gold", n = 1 } }
Progress.NAMES = { coins = "coins", bolts = "bolts", wood = "wooden key", gold = "golden key", revives = "revive", event = "event stamp", look = "new look", hat = "new hat" }
Progress.ICONS = { coins = "coin", bolts = "bolt", wood = "woodkey", gold = "goldkey", revives = "kit", event = "medal", look = "star", hat = "hatparty" }

local function vip(P)
	return P.passes and P.passes.vip and 2 or 1
end
-- Robux never buys chances: VIP brings more of the things everybody can count, not more keys or spins
function Progress.spinsLeft(P)
	return max(0, 1 - P.spun)
end
function Progress.giftSize(P, G)
	return G.n * ((G.k == "wood" or G.k == "gold") and 1 or vip(P))
end
function Progress.patrol(P, now) -- neighbours keep collecting while you are away, up to 8 hours
	local h = math.clamp((now - P.patrolAt) / 3600, 0, 8)
	return floor(h * (20 + P.level * 4)) * vip(P), floor(h * (1 + P.level / 6)) * vip(P), h
end

-- ---------- Saves ----------
local function num(v, lo, hi, def)
	return type(v) == "number" and v == v and math.clamp(floor(v), lo, hi) or def
end
local function addGear(P, k, q, l)
	P.nextId += 1
	local g = { id = P.nextId, k = k, q = q, l = l or 1 }
	table.insert(P.gear, g)
	return g
end
local OLD = { atk = { 45, 20 }, hp = { 40, 20 }, armor = { 70, 10 }, coin = { 80, 8 }, roll = { 100, 4 }, life = { 400, 1 } } -- prices of the first version's upgrades
function Progress.clean(d, now) -- never trust a save blindly
	d = type(d) == "table" and d or {}
	local top = #Data.LEVELS
	local P = {
		ver = 2, level = num(d.level, 1, top, 1), coins = num(d.coins, 0, 1e9, 0), kills = num(d.kills, 0, 1e12, 0), beaten = num(d.beaten, 0, top, 0),
		bolts = num(d.bolts, 0, 1e9, 0), wood = num(d.wood, 0, 1e6, 0), gold = num(d.gold, 0, 1e6, 0), pity = num(d.pity, 0, 10, 0),
		rank = num(d.rank, 1, 999, 1), rxp = num(d.rxp, 0, 1e7, 0), talents = 0,
		revives = num(d.revives, 0, 1e6, 0), starter = d.starter == true, night = num(d.night, 0, 1e6, 0), mute = d.mute == true, move = type(d.move) == "string" and Data.MOVES[d.move] and d.move or "kick", album = {}, stamps = {}, buddies = {}, buddy = "", hats = {}, hat = "", dailies = num(d.dailies, 0, 1e6, 0), dailyDay = num(d.dailyDay, -1, 1e9, -1), favs = num(d.favs, 0, 1e9, 0), receipts = {},
		gear = {}, worn = {}, nextId = 0, stars = {}, patrolAt = min(num(d.patrolAt, 0, 1e11, now), now),
		steps = num(d.steps, 0, 8, num(d.level, 1, top, 1) > 1 and 8 or 0), grit = num(d.grit, 0, 1000, 0), teamDay = num(d.teamDay, 0, 1e7, 0), slip = { lv = num(type(d.slip) == "table" and d.slip.lv, 0, top, 0), n = num(type(d.slip) == "table" and d.slip.n, 0, 99, 0) },
		day = num(d.day, 0, 1e7, 0), giftDay = num(d.giftDay, 0, 1e7, 0), streak = num(d.streak, 0, 7, 0), spun = num(d.spun, 0, 2, 0), quests = {}, claimed = {},
	}
	Talents.clean(P, d)
	local C = type(d.cfg) == "table" and d.cfg or {}
	P.cfg = { pick = num(C.pick, 0, 3, 0), shake = C.shake ~= false, buzz = C.buzz ~= false } -- Settings, see ACT.comfort
	if P.beaten >= P.level and P.level < top then -- finished the game before there were more levels
		P.level = min(top, P.beaten + 1)
	end
	for _, H in Data.HATS do
		if type(d.hats) == "table" and d.hats[H.k] == true then
			P.hats[H.k] = true
		end
	end
	if type(d.hat) == "string" and P.hats[d.hat] then
		P.hat = d.hat
	end
	for k in Data.BUDDIES do
		P.buddies[k] = num(type(d.buddies) == "table" and d.buddies[k], 0, Data.BUDDY_MAX, 0)
	end
	if type(d.buddy) == "string" and (P.buddies[d.buddy] or 0) > 0 then
		P.buddy = d.buddy
	end
	for _, e in Data.ALBUM do
		P.album[e[1]] = num(type(d.album) == "table" and d.album[e[1]], 0, 1e9, 0)
		P.stamps[e[1]] = num(type(d.stamps) == "table" and d.stamps[e[1]], 0, 3, 0)
	end
	for i, g in type(d.gear) == "table" and d.gear or {} do
		if type(i) == "number" and i <= Progress.MAX_GEAR + 20 and type(g) == "table" and type(g.k) == "string" and Progress.GEAR[g.k] then
			local q = num(g.q, 1, 5, 1)
			local id = num(g.id, 1, 1e9, 0)
			local new = addGear(P, g.k, q, num(g.l, 1, Progress.cap(q), 1))
			local slot = Progress.GEAR[g.k].slot
			if type(d.worn) == "table" and id > 0 and d.worn[slot] == id and not P.worn[slot] then
				P.worn[slot] = new.id
			end
		end
	end
	for _, r in type(d.receipts) == "table" and d.receipts or {} do
		if type(r) == "string" and #P.receipts < 60 then
			table.insert(P.receipts, r)
		end
	end
	for i = 1, top do
		P.stars[i] = num(type(d.stars) == "table" and d.stars[i], 0, 3, 0)
	end
	for i, Q in Progress.QUESTS do
		P.quests[i] = num(type(d.quests) == "table" and d.quests[i], 0, Q.need, 0)
		P.claimed[i] = type(d.claimed) == "table" and d.claimed[i] == true
	end
	if d.ver == nil then -- first time here, or a save from before gear existed: old upgrades are paid back in full
		for k, o in OLD do
			for n = 0, num(type(d.shop) == "table" and d.shop[k], 0, o[2], 0) - 1 do
				P.coins += floor(o[1] * (1 + n * 0.55) + 0.5)
			end
		end
		for i = 1, P.beaten do
			P.stars[i] = 2
			P.rxp += 20 + i * 6
		end
		while P.rxp >= Progress.rankNeed(P.rank) do
			P.rxp -= Progress.rankNeed(P.rank)
			P.rank += 1
		end
		P.worn.tool = addGear(P, "nail", 1).id
		P.worn.jacket = addGear(P, "vest", 1).id
		P.wood += 1
	end
	Extra.clean(P, d, now)
	Giant.clean(P, d)
	Looks.clean(P, d)
	Season.clean(P, d, now)
	Corner.clean(P, d, now)
	Progress.newDay(P, now)
	return P
end
function Progress.newDay(P, now)
	local day = floor(now / 86400)
	if P.day ~= day then
		P.day, P.quests, P.claimed, P.spun = day, { 0, 0, 0 }, { false, false, false }, 0
	end
	Extra.newWeek(P, now)
	Season.roll(P, now)
end

-- ---------- What it all adds up to in a run ----------
function Progress.power(P)
	local s = { level = P.level, atk = 0, hp = 0, armor = 0, regen = 0, haste = 0, crit = 0, dur = 0, area = 0, speed = 0, coin = 0, roll = 0, life = 0, move = Progress.move(P), buddy = P.buddy ~= "" and P.buddy or nil, buddyLv = P.buddies[P.buddy], start = "nail", startLevel = 1 }
	Talents.power(P, s)
	for _, g in P.gear do
		local G = Progress.GEAR[g.k]
		if P.worn[G.slot] == g.id then
			s[G.stat] += Progress.stat(g)
			local n = g.q >= 5 and 2 or g.q >= 3 and 1 or 0
			if G.slot == "tool" then
				s.start, s.startLevel = g.k, 1 + n
			else
				s[G.perk] += G.pv * n
			end
		end
	end
	return s
end
function Progress.score(P) -- one number to compare with friends
	local s = Progress.power(P)
	return floor(100 * (1 + s.atk) * (1 + s.hp) ^ 0.7 / (1 - min(s.armor, 0.6)) ^ 0.7 + 0.5)
end

-- ---------- Rewards ----------
local function pick(odds, rng)
	local r = rng:NextNumber() * 100
	for q, o in odds do
		r -= o
		if r < 0 then
			return q
		end
	end
	return 1
end
local give = Extra.give
local function giveGear(P, got, q, rng, slotTool)
	local k
	repeat
		k = ALL[rng:NextInteger(1, #ALL)]
	until (slotTool == nil or (Progress.GEAR[k].slot == "tool") == slotTool) and (Progress.GEAR[k].slot ~= "tool" or Data.weaponOpen(k, P.level)) -- no weapon that is still locked
	if #P.gear >= Progress.MAX_GEAR then -- a full wardrobe turns new things into bolts
		give(P, got, "bolts", 4 * 2 ^ (q - 1))
	else
		addGear(P, k, q)
		table.insert(got, { k = "gear", gear = k, q = q, n = 1 })
	end
end
local function rankUp(P, got, xp)
	P.rxp += xp
	local ups = 0
	while P.rxp >= Progress.rankNeed(P.rank) do
		P.rxp -= Progress.rankNeed(P.rank)
		P.rank += 1
		ups += 1
		give(P, got, "coins", 30 + P.rank * 5)
		if P.rank % 5 == 0 then
			give(P, got, "gold", 1)
		elseif P.rank % 2 == 0 then
			give(P, got, "wood", 1)
		end
	end
	return ups
end

function Progress.count(P, album, favs) -- what a run adds to the album, and favours done
	P.favs += favs or 0
	for k, n in album or {} do
		if P.album[k] then
			P.album[k] += n
		else
			Extra.count(P, k, n)
		end
	end
end
-- What one run pays. Progress.finish, below, is the one to call
local function pay(P, r, now, rng)
	Progress.newDay(P, now)
	r.coinMult *= Progress.together(P, r.team)
	local guest = r.level > P.level -- helping on a level you have not reached: paid like your own level, and it does not open anything
	if r.level > 0 and not guest then
		if r.won then
			P.slip.n = 0
		elseif not r.gaveUp then
			P.slip.lv, P.slip.n = r.level, P.slip.lv == r.level and P.slip.n + 1 or 1
		end
	end
	Progress.count(P, r.album, r.favs)
	if r.level == Giant.CODE then
		local got, first, xp = Giant.pay(P, r, now, r.coinMult * (P.passes and P.passes.double and 2 or 1))
		P.kills += r.kills
		for i, n in { 1, r.kills, r.won and 1 or 0 } do
			P.quests[i] = min(Progress.QUESTS[i].need, P.quests[i] + n)
		end
		return { got = got, ups = rankUp(P, got, xp), rank = P.rank, first = first or nil }
	end
	if r.level == 0 then -- an endless night: paid by the minute. r.secs: how long you were there
		local got, secs, was = {}, floor(max(0, r.secs)), P.night
		give(P, got, "coins", floor((r.coins * 0.5 + secs * 1.2) * r.coinMult + 0.5) * (P.passes and P.passes.double and 2 or 1))
		give(P, got, "bolts", secs // 12)
		give(P, got, "wood", secs // 240)
		for _, m in Progress.NIGHT_GOALS do
			if secs >= m * 60 and was < m * 60 then
				give(P, got, "gold", 1)
			end
		end
		P.night, P.kills = max(was, secs), P.kills + r.kills
		local ups = rankUp(P, got, secs // 3)
		for i, n in { 1, r.kills } do
			P.quests[i] = min(Progress.QUESTS[i].need, P.quests[i] + n)
		end
		return { got = got, ups = ups, rank = P.rank, secs = secs, record = secs > was }
	end
	if r.level == -1 then -- the daily challenge: a golden key for the first win of the day
		local got, lv, day = {}, min(r.base or P.level, P.level), floor(now / 86400)
		local done = r.won and 1 or 0.35 * math.clamp(r.done, 0, 1)
		local first = r.won and P.dailyDay ~= day
		give(P, got, "coins", floor((r.coins + Data.pay(lv) * done * (first and 2 or 0.6)) * r.coinMult + 0.5) * (P.passes and P.passes.double and 2 or 1))
		give(P, got, "bolts", floor((3 + lv / 2) * done + 0.5))
		if first then
			P.dailyDay = day
			P.dailies += 1
			give(P, got, "gold", 1)
		end
		P.kills += r.kills
		local ups = rankUp(P, got, floor((20 + lv * 6) * done))
		for i, n in { 1, r.kills, r.won and 1 or 0 } do
			P.quests[i] = min(Progress.QUESTS[i].need, P.quests[i] + n)
		end
		return { got = got, ups = ups, rank = P.rank, first = first }
	end
	if (r.encore or 0) > 0 then -- an old level, tougher: the story's stars and levels stay as they are
		local mine = Extra.encoreOpen(P, r.encore) -- somebody who came along with a friend is paid for the plain level
		local got, lv, n, done = {}, mine and r.level or min(r.level, P.level), r.encore, r.won and 1 or 0.35 * math.clamp(r.done, 0, 1)
		local coins, more = Extra.encorePay(lv, n)
		local first = r.won and mine and P.enc[n] == lv - 1
		give(P, got, "coins", floor((r.coins + (mine and coins or Data.pay(lv)) * done + (first and more or 0)) * r.coinMult + 0.5) * (P.passes and P.passes.double and 2 or 1))
		give(P, got, "bolts", floor((3 + lv / 2 + (mine and n * 2 or 0)) * done + 0.5))
		P.kills += r.kills
		if first then
			P.enc[n] = lv
			give(P, got, Data.LEVELS[lv].goal == "boss" and "gold" or "wood", 1)
			if lv == Extra.LAST then
				P.encores += 1
				P.titles["enc" .. n] = true
				give(P, got, "gold", 3)
			end
		end
		if r.won then -- the first win brings something good, after that it is what the plain level gives
			giveGear(P, got, pick(first and { 0, 58 - 2 * n, 40, 2 + 2 * n, 0 } or { 0, 15 + lv, lv > 8 and 3 + lv / 2 or 0, 0, 0 }, rng), rng)
		end
		local ups = rankUp(P, got, floor((20 + lv * 6) * (1 + 0.1 * n) * done))
		for i, k in { 1, r.kills, r.won and 1 or 0 } do
			P.quests[i] = min(Progress.QUESTS[i].need, P.quests[i] + k)
		end
		return { got = got, ups = ups, rank = P.rank, opened = first and (lv < Extra.LAST or n < Extra.ENCORES) }
	end
	local got, lv, done = {}, min(r.level, P.level), r.won and 1 or math.clamp(r.done, 0, 1)
	give(P, got, "coins", floor(r.coins + Data.pay(lv) * (r.won and 1 or 0.35 * done) * r.coinMult + 0.5) * (P.passes and P.passes.double and 2 or 1))
	give(P, got, "bolts", floor((3 + lv / 2) * (r.won and 1 or done * 0.6) + 0.5))
	P.kills += r.kills
	local opened, had = false, P.stars[lv]
	local stars = guest and had or r.won and (r.hp >= 0.5 and not r.half and 3 or 2) or done >= 0.5 and 1 or 0
	if stars > had then
		P.stars[lv] = stars
		for s = had + 1, stars do
			if s == 1 then
				give(P, got, "coins", 20 + lv * 4)
			elseif s == 2 then
				give(P, got, Data.LEVELS[lv].goal == "boss" and "gold" or "wood", 1)
			else
				give(P, got, "bolts", 6 + lv // 2)
			end
		end
		local a, all = (lv - 1) // 5 * 5, 0
		for i = a + 1, a + 5 do
			all += P.stars[i]
		end
		if all == 15 then -- every star on this street
			give(P, got, "gold", 2)
		end
	end
	if r.won then
		if not guest then
			P.beaten = max(P.beaten, lv)
		end
		if not guest and P.level == lv and lv < #Data.LEVELS then
			P.level += 1
			opened = true
		end
		local great = lv > 8 and 3 + lv / 2 or 0
		giveGear(P, got, pick({ 0, 15 + lv, great, 0, 0 }, rng), rng)
	end
	local ups = rankUp(P, got, floor((20 + lv * 6) * (r.won and 1 or 0.5 * done)))
	for i, n in { 1, r.kills, r.won and 1 or 0 } do
		P.quests[i] = min(Progress.QUESTS[i].need, P.quests[i] + n)
	end
	return { got = got, stars = not guest and P.stars[lv] or nil, opened = opened, ups = ups, rank = P.rank, guest = guest or nil }
end
-- r: level, won, done (0-1), coins picked up, coinMult, kills, hp (0-1 at the end), secs, album, favs,
-- encore (0 or nil: the normal game), evo (the final forms you had), twists (the ones that came by)
function Progress.finish(P, r, now, rng)
	local out = pay(P, r, now, rng)
	local pair = r.won and (r.team or 1) > 1 and P.teamDay ~= floor(now / 86400)
	if pair then -- the first win of the day with somebody else
		P.teamDay = floor(now / 86400)
		give(P, out.got, "wood", 1)
		give(P, out.got, "coins", 60)
	end
	out.team = pair or nil
	if not r.won and r.level > 0 and not r.gaveUp then -- every try fills a bar, and a full bar is a prize
		P.grit += floor(math.clamp(r.done or 0, 0, 1) * 100)
		if P.grit >= Progress.GRIT then
			P.grit -= Progress.GRIT
			out.prize = true
			give(P, out.got, "wood", 1)
			give(P, out.got, "coins", 40 + r.level * 4)
		end
		out.grit = P.grit
	end
	Extra.after(P, r, now, out.got)
	out.season = Season.after(P, r, now, out)
	return out
end

-- ---------- What a player may ask for. Each returns a list of what they got, or nil if it is not allowed ----------
local function find(P, id)
	for i, g in P.gear do
		if g.id == id then
			return g, i
		end
	end
	return nil
end
function Progress.mates(P, g) -- the same thing in the same quality; worn ones are kept safe
	local out = {}
	for _, o in P.gear do
		if o ~= g and o.k == g.k and o.q == g.q and P.worn[Progress.GEAR[o.k].slot] ~= o.id then
			table.insert(out, o)
		end
	end
	table.sort(out, function(a, b)
		return a.l < b.l
	end)
	return out
end
local function merge(P, g)
	local same = Progress.mates(P, g)
	if g.q >= 5 or #same < 2 then
		return false
	end
	for i = 1, 2 do -- upgrades on the two that go in are paid back
		local o = same[i]
		while o.l > 1 do
			o.l -= 1
			local c, b = Progress.upCost(o)
			P.coins += c
			P.bolts += b
		end
		local _, at = find(P, o.id)
		table.remove(P.gear, at)
	end
	g.q += 1
	return true
end
-- Hands over something bought with Robux. `receipt` makes sure one payment is never paid out twice
function Progress.bought(P, key, receipt, now)
	if receipt and table.find(P.receipts, receipt) then
		return nil
	end
	local Q, got = Store.PRODUCTS[key], {}
	for _, k in { "coins", "bolts", "revives" } do
		if Q[k] then
			give(P, got, k, Q[k])
		end
	end
	if Q.gear then
		addGear(P, Q.gear[1], Q.gear[2])
		table.insert(got, { k = "gear", gear = Q.gear[1], q = Q.gear[2], n = 1 })
	end
	if Q.season then
		Season.bought(P, now, got)
	end
	if Q.once then
		P.starter = true
	end
	if receipt then
		table.insert(P.receipts, receipt)
		if #P.receipts > 60 then
			table.remove(P.receipts, 1)
		end
	end
	return got
end
local ACT = table.clone(Extra.ACT)
for _, more in { Looks.ACT, Season.ACT } do
	for k, fn in more do
		ACT[k] = fn
	end
end
Progress.ACT = ACT
function ACT.talent(P, k)
	return Talents.learn(P, k)
end
function ACT.pick(P, k) -- the other one of a choice you already learned
	return Talents.switch(P, k)
end
function ACT.move(P, k)
	local M = type(k) == "string" and Data.MOVES[k]
	if not M or P.level < M.at then
		return nil
	end
	P.move = k
	return {}
end
function ACT.buddy(P, k) -- the first time it moves in with you; after that it is just picked
	if type(k) ~= "string" or not Data.BUDDIES[k] then
		return nil
	end
	local have, need = Progress.buddyNeed(P, k)
	if P.buddies[k] == 0 and have < need then
		return nil
	end
	P.buddies[k], P.buddy = max(P.buddies[k], 1), k
	return {}
end
function ACT.hat(P, k) -- put it on, or take it off again
	if P.hat == k and k ~= "" then
		P.hat = ""
		return {}
	end
	for _, H in Data.HATS do
		local have, need = Progress.need(P, H.need)
		if H.k == k and (P.hats[k] or have >= need) then
			P.hats[k], P.hat = true, k
			return {}
		end
	end
	return nil
end
function ACT.feed(P, k)
	local lv = type(k) == "string" and P.buddies[k]
	if not lv or lv < 1 or lv >= Data.BUDDY_MAX or P.coins < Progress.buddyCost(lv) then
		return nil
	end
	P.coins -= Progress.buddyCost(lv)
	P.buddies[k] = lv + 1
	return {}
end
function ACT.stamp(P, k)
	if type(k) ~= "string" or not P.album[k] then
		return nil
	end
	local n, need, pay = Progress.stamp(P, k)
	if not need or n < need then
		return nil
	end
	P.stamps[k] += 1
	local got = {}
	give(P, got, pay[1], pay[2])
	return got
end
function ACT.sound(P) -- on or off, remembered
	P.mute = not P.mute
	return {}
end
function ACT.comfort(P, k) -- the Settings panel: how much is drawn (0 by itself, 1 to 3), and whether the picture shakes and the phone buzzes
	local pick = type(k) == "string" and tonumber(string.match(k, "^pick([0-3])$"))
	if pick then
		P.cfg.pick = pick
	elseif k == "shake" or k == "buzz" then
		P.cfg[k] = not P.cfg[k]
	else
		return nil
	end
	return {}
end
function ACT.wear(P, id)
	local g = find(P, id)
	if not g then
		return nil
	end
	P.worn[Progress.GEAR[g.k].slot] = g.id
	return {}
end
function ACT.up(P, id)
	local g = find(P, id)
	if not g or g.l >= Progress.cap(g.q) then
		return nil
	end
	local c, b = Progress.upCost(g)
	if P.coins < c or P.bolts < b then
		return nil
	end
	P.coins -= c
	P.bolts -= b
	g.l += 1
	return {}
end
function ACT.merge(P, id)
	local g = find(P, id)
	return g and merge(P, g) and { { k = "gear", gear = g.k, q = g.q, n = 1 } } or nil
end
function ACT.mergeall(P)
	local got, again = {}, true
	while again do
		again = false
		local order = table.clone(P.gear) -- worn things first, so they are the ones that grow
		table.sort(order, function(a, b)
			local wa, wb = P.worn[Progress.GEAR[a.k].slot] == a.id, P.worn[Progress.GEAR[b.k].slot] == b.id
			if wa ~= wb then
				return wa
			end
			return a.l > b.l or a.l == b.l and a.id < b.id
		end)
		for _, g in order do
			if merge(P, g) then
				table.insert(got, { k = "gear", gear = g.k, q = g.q, n = 1 })
				again = true
				break
			end
		end
	end
	return #got > 0 and got or nil
end
function ACT.open(P, which, _, rng)
	local C = type(which) == "string" and Progress.CRATES[which]
	if not C or P[C.key] < 1 then
		return nil
	end
	P[C.key] -= 1
	local got, q = {}, pick(C.odds, rng)
	if C.pity then
		P.pity += 1
		if P.pity >= C.pity then
			q = max(q, 4)
		end
		if q >= 4 then
			P.pity = 0
		end
	end
	giveGear(P, got, q, rng)
	give(P, got, "bolts", which == "gold" and 8 or 3)
	return got
end
function ACT.gift(P, _, now)
	local day = floor(now / 86400)
	if P.giftDay >= day then
		return nil
	end
	P.streak = P.giftDay == day - 1 and P.streak % 7 + 1 or 1
	P.giftDay = day
	local G, got = Progress.GIFTS[P.streak], {}
	give(P, got, G.k, Progress.giftSize(P, G))
	return got
end
function ACT.spin(P, _, now, rng) -- also returns where the wheel stops
	Progress.newDay(P, now)
	if Progress.spinsLeft(P) < 1 then
		return nil
	end
	P.spun += 1
	local odds, got = {}, {}
	for i, e in Progress.SPIN do
		odds[i] = e.odds
	end
	local i = pick(odds, rng)
	local e = Progress.SPIN[i]
	if e.gear then
		giveGear(P, got, e.gear, rng)
	else
		give(P, got, e.k, e.n)
	end
	return got, i
end
function ACT.quest(P, i, now)
	Progress.newDay(P, now)
	local Q = type(i) == "number" and Progress.QUESTS[i]
	if not Q or P.claimed[i] or P.quests[i] < Q.need then
		return nil
	end
	P.claimed[i] = true
	Season.add(P, Season.POINTS.quest)
	local got = {}
	give(P, got, Q.k, Q.n)
	if P.claimed[1] and P.claimed[2] and P.claimed[3] then
		give(P, got, "gold", 1)
	end
	return got
end
function ACT.patrol(P, _, now)
	local c, b, h = Progress.patrol(P, now)
	if h < 1 / 6 then
		return nil
	end
	P.patrolAt = now
	local got = {}
	give(P, got, "coins", c)
	if b > 0 then
		give(P, got, "bolts", b)
	end
	return got
end

return Progress
