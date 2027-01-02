-- The season: 28 days, 30 steps, two rows of prizes. Which season it is follows from the clock alone.
-- The free row is for everybody. The second row comes with the season pass (Store.PRODUCTS.season).
-- Both rows are fixed and shown in full. The pass has no hats, nothing random (no keys: a crate is random) and no strength.
-- Progress.luau keeps the numbers in the save: P.season. src/client/SeasonView.luau shows them.
local Extra = require(script.Parent.Extra)
local Looks = require(script.Parent.Looks)
local Season = {}
local floor, min, max = math.floor, math.min, math.max
local DAY = 86400

Season.DAYS, Season.STEPS, Season.STEP = 28, 30, 100 -- STEP: points from one step to the next. The first step is open at once
Season.FULL = (Season.STEPS - 1) * Season.STEP
Season.LAST_SALE = 3600 -- the pass is not sold in the last hour: a payment could arrive after the end
-- Themes follow each other and come round again about every five and a half months, so a look you missed is not gone for good.
-- free: the look of the free row, pass: the two looks of the pass, hat: the last step of the free row
Season.THEMES = {
	{ k = "snow", name = "Snow day", color = "bfe3f5", free = "snowballs", pass = { "iceblue", "snowtrail" }, hat = "snowman" },
	{ k = "sweet", name = "Sweet shop", color = "ffc2dc", free = "candycane", pass = { "sprinkles", "jellybeans" }, hat = "icecream" },
	{ k = "garden", name = "Garden party", color = "c9eba6", free = "petals", pass = { "ladybird", "blossom" }, hat = "flowerpot" },
	{ k = "lights", name = "Night lights", color = "cfc4ff", free = "comet", pass = { "neon", "fireworks" }, hat = "lights" },
	{ k = "beach", name = "Beach street", color = "ffe3a0", free = "beachball", pass = { "foam", "bubbles" }, hat = "sandcastle" },
	{ k = "leaves", name = "Golden leaves", color = "f5c48a", free = "leafpile", pass = { "harvest", "autumn" }, hat = "toadstool" },
}
Season.FROM = {} -- [look] = its theme
for _, T in Season.THEMES do
	Season.FROM[T.free], Season.FROM[T.pass[1]], Season.FROM[T.pass[2]] = T, T, T
end
-- What you get instead of something you already have from an earlier round
Season.INSTEAD = { look = 1000, hat = 1000 }

function Season.at(now) -- number, theme, when it ends. Seasons change on a Monday, midnight UTC, together with the weekly event
	local w = floor((now / DAY + 3) / 7)
	local n = (w + 1) // 4
	return n, Season.theme(n), ((n * 4 + 3) * 7 - 3) * DAY
end
function Season.theme(n)
	return Season.THEMES[n % #Season.THEMES + 1]
end
function Season.step(pts) -- how many steps are open
	return min(Season.STEPS, 1 + pts // Season.STEP)
end
-- One step of a row: { k = "coins" | "bolts", n } or { k = "look" | "hat", id }
function Season.prize(T, row, i)
	if row == "free" then
		if i == 15 then
			return { k = "look", id = T.free, n = 1 }
		elseif i == Season.STEPS then
			return { k = "hat", id = T.hat, n = 1 }
		end
		return i % 3 == 0 and { k = "bolts", n = 20 } or { k = "coins", n = 150 }
	end
	if i == 1 or i == 20 then
		return { k = "look", id = T.pass[i == 1 and 1 or 2], n = 1 }
	end
	return i % 3 == 0 and { k = "bolts", n = 40 } or { k = "coins", n = 300 }
end
local function owned(P, Q)
	return Q.k == "look" and P.looks[Q.id] or Q.k == "hat" and P.hats[Q.id]
end
function Season.forYou(P, T, row, i) -- the same, for somebody who may have some of it already
	local Q = Season.prize(T, row, i)
	return owned(P, Q) and { k = "coins", n = Season.INSTEAD[Q.k], instead = true } or Q
end
function Season.inside(P, T, from) -- everything in the pass from step `from` on: looks, coins, bolts
	local looks, sum, steps = {}, { coins = 0, bolts = 0 }, { coins = 0, bolts = 0 }
	for i = from or 1, Season.STEPS do
		local Q = Season.forYou(P, T, "pass", i)
		if Q.k == "look" then
			table.insert(looks, { id = Q.id, step = i })
		else
			sum[Q.k] += Q.n
			steps[Q.k] += 1
		end
	end
	return looks, sum.coins, sum.bolts, steps
end

-- ---------- Points ----------
-- For playing, in every mode. Event stamps of the week count too. See test/server 50 for how long the whole road takes
Season.POINTS = { win = 10, try = 5, night = 4, quest = 12, daily = 25, stamp = 1 } -- night: for each minute
function Season.run(r, stamps, first) -- what a run is worth: the part that may count double, and the daily prize
	local S, n = Season.POINTS, 0
	if r.level == 0 then
		n = r.secs >= 60 and min(floor(r.secs / 60 * S.night), 240) or 0
	else
		n = r.won and S.win or (r.done or 0) >= 0.25 and not r.gaveUp and S.try or 0
	end
	return n + stamps * S.stamp, first and S.daily or 0
end
function Season.behind(pts, now) -- nobody has to come every day: who is behind gets double points for runs until they have caught up
	local _, _, ends = Season.at(now)
	local u = math.clamp(1 - (ends - now) / (Season.DAYS * DAY), 0, 1)
	return pts < floor(Season.FULL * u)
end

-- ---------- In the save ----------
local function num(v, lo, hi, def)
	return type(v) == "number" and v == v and math.clamp(floor(v), lo, hi) or def
end
-- n: which season. pts. free, pass: how many steps were handed over in each row. paid: has the pass
-- spare: passes paid for one season too many, used for the next ones. ask: the season in which the Roblox window was opened
-- old: the season before, only to settle a payment that arrives late
local function fresh(n)
	return { n = n, pts = 0, free = 0, pass = 0, paid = false, spare = 0, ask = 0, old = { n = 0, pts = 0, pass = 0, paid = false } }
end
function Season.clean(P, d, now) -- called by Progress.clean, after the looks and the hats
	local s = type(d.season) == "table" and d.season or {}
	local o = type(s.old) == "table" and s.old or {}
	local top = Season.at(now) + 1 -- one ahead at most: another server's clock
	local S = fresh(num(s.n, 0, top, 0))
	S.pts, S.free, S.pass = num(s.pts, 0, 1e6, 0), num(s.free, 0, Season.STEPS, 0), num(s.pass, 0, Season.STEPS, 0)
	S.paid, S.spare, S.ask = s.paid == true, num(s.spare, 0, 99, 0), num(s.ask, 0, top, 0)
	S.old = { n = num(o.n, 0, top, 0), pts = num(o.pts, 0, 1e6, 0), pass = num(o.pass, 0, Season.STEPS, 0), paid = o.paid == true }
	P.season = S
end
local function hand(P, got, T, row, i)
	local Q = Season.forYou(P, T, row, i)
	if Q.k == "look" or Q.k == "hat" then
		P[Q.k == "look" and "looks" or "hats"][Q.id] = true
		table.insert(got, { k = Q.k, id = Q.id, icon = Q.k == "hat" and "hat" .. Q.id or Season.ICON[Looks.GET[Q.id].kind], n = 1 })
	else
		Extra.give(P, got, Q.k, Q.n)
	end
end
Season.ICON = { trail = "shoes", paint = "nail", pop = "star" }
local function take(P, got, S, rows) -- S: the season now, or the one before
	local T, open = Season.theme(S.n), Season.step(S.pts)
	for _, row in rows do
		while S[row] < open and (row == "free" or S.paid) do
			S[row] += 1
			hand(P, got, T, row, S[row])
		end
	end
	return got
end
function Season.roll(P, now) -- a new season: what was earned but not taken is handed over, nothing is lost
	local n, S = Season.at(now), P.season
	if n <= S.n then -- a server whose clock is a little behind changes nothing
		return
	end
	if S.n > 0 then
		take(P, {}, S, { "free", "pass" })
	end
	local new = fresh(n)
	new.spare, new.ask = S.spare, S.ask
	new.old = { n = S.n, pts = S.pts, pass = S.pass, paid = S.paid }
	if new.spare > 0 then
		new.spare, new.paid = new.spare - 1, true
	end
	P.season = new
end
function Season.waiting(P) -- how many prizes can be taken now
	local S = P.season
	local open = Season.step(S.pts)
	return max(0, open - S.free) + (S.paid and max(0, open - S.pass) or 0)
end
function Season.add(P, n)
	P.season.pts = min(1e6, P.season.pts + n)
end
function Season.after(P, r, now, out) -- at the end of every run. Returns what the results say about it
	local stamps = 0
	for _, e in out.got do
		stamps += e.k == "event" and e.n or 0
	end
	local S = P.season
	local twice, once = Season.run(r, stamps, r.level == -1 and out.first) -- the giant boss has a first win of the day too, with a prize of its own
	local double = twice > 0 and Season.behind(S.pts, now)
	local n = twice * (double and 2 or 1) + once
	Season.add(P, n)
	return { add = n, double = double or nil, pts = S.pts }
end

-- ---------- The pass ----------
function Season.mayBuy(P, now) -- may the Roblox window open?
	Season.roll(P, now)
	local n, _, ends = Season.at(now)
	return P.season.n == n and not P.season.paid and ends - now > Season.LAST_SALE
end
function Season.asked(P) -- it opens now: remember for which season
	P.season.ask = P.season.n
end
-- The payment arrived (Progress.bought has already made sure that a receipt counts once). Everything reached is handed over at once.
-- It may come late: somebody left, and is back when another season has begun. Then they get what they had reached in that season,
-- and the pass counts for the new one, because there was no time left to use it. A pass too many is kept for the next season.
function Season.bought(P, now, got)
	Season.roll(P, now)
	local S = P.season
	local O = S.old
	if S.ask > 0 and S.ask < S.n and O.n == S.ask and not O.paid then
		O.paid = true
		take(P, got, O, { "pass" })
	end
	S.ask = 0
	if S.paid then
		S.spare += 1
	else
		S.paid = true
		take(P, got, S, { "pass" })
	end
end

Season.ACT = {}
function Season.ACT.season(P, _, now) -- takes everything that is ready
	Season.roll(P, now)
	local got = take(P, {}, P.season, { "free", "pass" })
	return #got > 0 and got or nil
end

return Season
