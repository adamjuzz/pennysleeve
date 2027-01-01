-- The giant boss: one of the bosses of the street, as big as a house, for a team of up to Data.TEAM or for one player.
-- What it is today, what it pays, and what the save keeps. The fight itself is in src/server/Giants.luau.
local Data = require(script.Parent.Data)
local Extra = require(script.Parent.Extra)
local Giant = {}
local floor, max = math.floor, math.max

Giant.CODE = -2 -- played as "level -2"
Giant.FROM = 6 -- the level that opens it. A friend of any level may come along
Giant.PRIZE = { { k = "gold", n = 1 }, { k = "coins", n = 250 }, { k = "bolts", n = 15 } } -- for the first win of the day. Always exactly this
Giant.TITLE_AT = 5 -- prizes until you get the title
Data.LEVELS[Giant.CODE] = { goal = "boss", name = "Giant boss", text = "Beat the giant boss", alive = 30, hp = 1, dmg = 1, mix = { walker = 1 } } -- the real numbers come from Giants.luau

-- A different one every day, the same for everybody until midnight UTC. look: a level whose street it stands on. own: moves only this one has
Giant.LIST = {
	{ k = "foreman", look = 1, own = { "girders", "girders" } },
	{ k = "oak", look = 26, own = { "acorns", "roots" } },
	{ k = "tyreking", look = 31, own = { "tyres", "girders" } },
}
function Giant.today(now)
	return Giant.LIST[floor(now / 86400) % #Giant.LIST + 1]
end
function Giant.may(P, code) -- may this player start it?
	return code == Giant.CODE and P.level >= Giant.FROM
end
function Giant.ready(P, now) -- is today's prize still there?
	return P.level >= Giant.FROM and P.giantDay < floor(now / 86400)
end

table.insert(Extra.TITLES, { k = "giant", name = "Giant tamer", color = "ff9a3d", how = `Win {Giant.TITLE_AT} giant prizes` })
Extra.TITLE.giant = Extra.TITLES[#Extra.TITLES]

-- ---------- In the save ----------
function Giant.clean(P, d) -- called by Progress.clean, after Extra.clean
	local function num(v)
		return type(v) == "number" and v == v and math.clamp(floor(v), 0, 1e7) or 0
	end
	P.giantDay, P.giants = num(d.giantDay), num(d.giants)
	if P.giants >= Giant.TITLE_AT then
		P.titles.giant = true
		if d.title == "giant" then
			P.title = "giant"
		end
	end
end
-- What one fight pays. r: see Progress.finish. mult: everything that makes coins more. Returns the list, and true if it was today's prize
function Giant.pay(P, r, now, mult)
	local got, day = {}, floor(now / 86400)
	local done = r.won and 1 or math.clamp(r.done, 0, 1)
	Extra.give(P, got, "coins", floor((r.coins + Data.pay(P.level) * 0.35 * done) * mult + 0.5)) -- a loss is not for nothing, and neither is a second win
	local first = r.won and P.giantDay < day
	if first then
		P.giantDay = day
		P.giants += 1
		for _, Q in Giant.PRIZE do
			Extra.give(P, got, Q.k, Q.n)
		end
		if P.giants >= Giant.TITLE_AT then
			P.titles.giant = true
		end
	end
	return got, first, floor((20 + P.level * 6) * (first and 1 or 0.35 * done)) -- the last one: for your rank
end

return Giant
