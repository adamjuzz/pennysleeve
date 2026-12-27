-- The talent path: 30 steps. Ten of them are a choice of two; what each choice does is in Sim.luau (PICKS).
-- P.talents: how many steps you learned. P.picks[n]: 1 or 2 for the n-th choice, 0 while you have not chosen yet (then the
-- first one counts). Choices can be switched for free between runs.
local Talents = {}
local min, max = math.min, math.max

-- What a step adds is the sum of the 90 small steps this game had before. `old` below still knows those, for old saves
local function plus(name, text, icon, add)
	return { name = name, text = text, icon = icon, add = add }
end
local function choice(one, two)
	local function side(e)
		return { k = e[1], name = e[2], text = e[3], icon = e[4], add = e[5] }
	end
	return { side(one), side(two) }
end
local LIST = {
	plus("Stronger arm", "+12% damage\n+15% coins", "boxgloves", { atk = 0.12, coin = 0.15 }),
	{ pick = choice({ "confetti", "Confetti kick", "After your special move, zombies you clear pop into confetti that hurts the others", "hatparty" }, { "quick", "Quick feet", "Your special move is ready much sooner", "wellies" }) },
	plus("Thicker coat", "+21% health\n4% less damage taken", "vest", { hp = 0.21, armor = 0.04 }),
	{ pick = choice({ "head", "Head start", "Begin every run with your first weapon one level higher", "toolbox" }, { "backpack", "Full backpack", "Begin every run with an extra weapon. Which one is a surprise", "toolbelt" }) },
	plus("Good neighbour", "+12% damage\nFuller grocery bags", "parcel", { atk = 0.12, roll = 1 }),
	plus("Quick hands", "+12% damage\nWeapons reload 10% faster", "battery", { atk = 0.12, haste = 0.1 }),
	{ pick = choice({ "tenth", "Lucky ten", "Every tenth hit is a giant one", "clover" }, { "firework", "Party time", "Every 20th zombie you clear sets off a big firework", "rocket" }) },
	plus("Second wind", "+12% damage\nGet back up once per run", "kit", { atk = 0.12, life = 1 }),
	plus("Warm scarf", "+21% health\n4% less damage taken", "snowball", { hp = 0.21, armor = 0.04 }),
	{ pick = choice({ "door", "Doorstep delivery", "Bags land closer, and every third delivery has one more thing in each bag", "bag" }, { "four", "Big family", "Four bags to choose from instead of three", "crate" }) },
	plus("Morning jog", "+12% damage\nRun 5% faster", "shoes", { atk = 0.12, speed = 0.05 }),
	plus("Woolly jumper", "+21% health\n4% less damage taken", "woolhat", { hp = 0.21, armor = 0.04 }),
	{ pick = choice({ "magnet", "Coin magnet", "Coins, toolboxes and hot meals fly to you", "coin" }, { "snack", "Sweet coins", "Every coin you pick up gives some health back", "meal" }) },
	plus("Big gestures", "+12% damage\nAreas are 8% bigger", "workgloves", { atk = 0.12, area = 0.08 }),
	plus("Deep pockets", "+15% coins\nWeapons reload 5% faster", "lunchbox", { coin = 0.15, haste = 0.05 }),
	{ pick = choice({ "brave", "Brave heart", "Get back up one more time by yourself", "medal", { life = 1 } }, { "bubble", "Soap bubble", "A bubble around you stops one hit. It comes back after 20 seconds", "soda" }) },
	plus("Third wind", "+12% damage\nGet back up once more per run", "hatcrown", { atk = 0.12, life = 1 }),
	plus("Rain or shine", "+21% health\n4% less damage taken", "raincoat", { hp = 0.21, armor = 0.04 }),
	{ pick = choice({ "roll", "Running start", "Keep running and you knock over the zombies in your way", "board" }, { "sugar", "Sugar rush", "After every bag you are fast and reload twice as fast for 5 seconds", "coffee" }) },
	plus("Steady aim", "+12% damage", "nail", { atk = 0.12 }),
	plus("Tailwind", "+12% damage", "kite", { atk = 0.12 }),
	{ pick = choice({ "bouncy", "Bouncy castle", "Whoever hurts you flies away, and so do the others around you", "tramp" }, { "lunch", "Lunch is ready", "A hot meal drops next to you when you are low on health", "meal" }) },
	plus("Tough cookie", "+21% health\n4% less damage taken", "hardhat", { hp = 0.21, armor = 0.04 }),
	plus("Practice", "+12% damage", "boombox", { atk = 0.12 }),
	{ pick = choice({ "echo", "Once more!", "Your special move happens a second time by itself", "record" }, { "dance", "Dance teacher", "Your special move makes the zombies around you dance", "boombox" }) },
	plus("Early bird", "+12% damage", "pigeon", { atk = 0.12 }),
	plus("Sunday best", "+21% health", "hatcone", { hp = 0.21 }),
	{ pick = choice({ "pots", "Watchful neighbours", "Now and then the neighbours throw flower pots on the crowd by themselves", "pot" }, { "gnome", "Garden friend", "Now and then a singing gnome shows up and lures the zombies away", "gnome" }) },
	plus("Block favourite", "Fuller grocery bags\nWeapons reload 5% faster", "stand", { roll = 1, haste = 0.05 }),
	plus("Street legend", "+12% damage\n4% less damage taken", "hattrophy", { atk = 0.12, armor = 0.04 }),
}
local START = { 39, 120, 240 } -- the first ones come quickly
Talents.LIST, Talents.PICKS, Talents.SIDE = LIST, {}, {} -- PICKS[n]: the step of the n-th choice. SIDE[key]: which choice, which side
for i, T in LIST do
	T.cost = START[i] or 75 + 81 * i
	T.rank = max(1, (i * 3 - 1) // 2)
	if T.pick then
		table.insert(Talents.PICKS, i)
		T.n = #Talents.PICKS
		for s, e in T.pick do
			Talents.SIDE[e.k] = { n = T.n, side = s }
		end
	end
end

function Talents.side(P, n) -- 1 or 2, also when nothing was chosen yet
	return P.picks and P.picks[n] == 2 and 2 or 1
end
function Talents.waiting(P) -- the first learned choice that is still open
	for n, i in Talents.PICKS do
		if i <= P.talents and (not P.picks or (P.picks[n] or 0) == 0) then
			return i
		end
	end
	return nil
end
-- Adds everything learned to s, and lists the choices in s.perk
function Talents.power(P, s)
	s.perk = {}
	for i = 1, min(P.talents, #LIST) do
		local T = LIST[i]
		local e = T.pick and T.pick[Talents.side(P, T.n)] or T
		if T.pick then
			s.perk[e.k] = true
		end
		for k, v in e.add or {} do
			s[k] += v
		end
	end
end

-- ---------- Saves from when there were 90 small steps ----------
local OLD = { { "coin", 0.15 }, { "roll", 1 }, { "haste", 0.05 }, { "life", 1 }, { "crit", 0.05 }, { "roll", 1 }, { "speed", 0.05 }, { "area", 0.08 }, { "haste", 0.05 }, { "roll", 1 }, { "crit", 0.05 }, { "life", 1 } }
function Talents.old(n) -- what the first n of them added, and what they cost
	local s, paid = { atk = 0, hp = 0, armor = 0, coin = 0, roll = 0, haste = 0, life = 0, crit = 0, speed = 0, area = 0 }, 0
	for i = 1, n do
		local kind = (i - 1) % 5
		local e = kind == 4 and OLD[(i // 5 - 1) % 12 + 1] or (kind == 0 or kind == 2) and { "atk", 0.04 } or kind == 1 and { "hp", 0.07 } or { "armor", 0.012 }
		s[e[1]] += e[2]
		paid += 30 + i * 9
	end
	return s, paid
end
-- Two choices replace old bonuses: Lucky ten was 5% double hits (three times), Doorstep delivery was fuller bags
local LIKE = { tenth = { crit = 0.15 }, door = { roll = 3 } }
function Talents.convert(n) -- how many steps an old count is worth, and the coins that were paid on top of that
	local want, paid = Talents.old(n)
	local have, cost, at = { atk = 0, hp = 0, armor = 0, coin = 0, roll = 0, haste = 0, life = 0, crit = 0, speed = 0, area = 0 }, 0, 0
	local function short()
		for k, v in want do
			if have[k] < v - 1e-6 then
				return true
			end
		end
		return false
	end
	while at < #LIST and short() do
		at += 1
		local T = LIST[at]
		local e = T.pick and T.pick[1] or T
		for _, add in { e.add or {}, LIKE[e.k] or {} } do
			for k, v in add do
				have[k] += v
			end
		end
		cost += T.cost
	end
	return at, max(0, paid - cost)
end
-- Reads talents and choices from a save, old or new, whatever is in it
function Talents.clean(P, d)
	local function whole(v, hi)
		return type(v) == "number" and v == v and math.clamp(math.floor(v), 0, hi) or 0
	end
	P.picks, P.path = {}, 2 -- path: this save counts the 30 steps
	if d.path == 2 then
		P.talents = whole(d.talents, #LIST)
	else
		local back
		P.talents, back = Talents.convert(whole(d.talents, 90))
		P.coins += back
	end
	for n, i in Talents.PICKS do
		P.picks[n] = d.path == 2 and i <= P.talents and whole(type(d.picks) == "table" and d.picks[n], 2) or 0
	end
end

-- ---------- What a player may ask for ----------
-- arg: the key of a choice, or the number of the step (so that a double tap does not learn two), or nothing
function Talents.learn(P, arg)
	local i = P.talents + 1
	local T = LIST[i]
	local S = type(arg) == "string" and Talents.SIDE[arg]
	if not T or P.rank < T.rank or P.coins < T.cost or arg ~= nil and arg ~= i and not (S and S.n == T.n) then
		return nil
	end
	P.coins -= T.cost
	P.talents = i
	if T.pick then
		P.picks[T.n] = S and S.side or 0
	end
	return {}
end
function Talents.switch(P, k) -- free, as often as you like
	local S = type(k) == "string" and Talents.SIDE[k]
	if not S or Talents.PICKS[S.n] > P.talents or P.picks[S.n] == S.side then
		return nil
	end
	P.picks[S.n] = S.side
	return {}
end

return Talents
