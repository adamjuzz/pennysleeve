-- The season, its pass and the looks. lune run test/season 1 (rules), 2 to 6 (server: payments and cheating), 7 to 9 (pages: Studio, published, without a number), 10 (drawing)
local roblox = require("@lune/roblox")
local Instance = roblox.Instance
local Fake = require("./fake")
local part = require("@lune/process").args[1] or "1" -- one pretend Roblox for each start of lune, so many small parts
local bad = 0
local function check(name, ok, got)
	if not ok then bad += 1 end
	print((ok and "ok    " or "WRONG ") .. name .. (got ~= nil and " -> " .. tostring(got) or ""))
end
local DAY = 86400

if part == "1" then
	local F = Fake.new({})
	local Sh = F.place:GetService("ReplicatedStorage").Shared
	local P0, Season, Looks, Data, Extra = F.use(Sh.Progress), F.use(Sh.Season), F.use(Sh.Looks), F.use(Sh.Data), F.use(Sh.Extra)
	local A, rng = P0.ACT, F.env.Random.new(3)
	local n0, T0, e0 = Season.at(1798761600) -- 1 January 2027
	local now = e0 + 5 -- the first seconds of the next season
	local function new(d, t) d = d or {} d.ver = 2 return P0.clean(d, t or now) end
	local function win(P, t, lost) return P0.finish(P, { level = math.min(20, P.level), won = not lost, done = lost and 0.5 or 1, coins = 9, coinMult = 1, kills = 60, hp = 1, secs = 100 }, t, rng) end

	-- the clock
	check("a season starts on a Monday at midnight", e0 == 1799020800 and os.date("!%w %H:%M:%S", e0) == "1 00:00:00", os.date("!%Y-%m-%d", e0))
	local seen, same, ok_, last = {}, 0, true, nil
	for i = 0, 13 do local n, T, ends = Season.at(e0 + i * 28 * DAY) ok_ = ok_ and ends == e0 + (i + 1) * 28 * DAY and n == n0 + 1 + i and select(1, Season.at(ends - 1)) == n and select(1, Season.at(ends)) == n + 1 and T ~= last last = T if not seen[T.k] then seen[T.k] = true same += 1 end end
	check("28 days each, one after the other, for more than a year", ok_) check("six themes, all within a year", same == 6 and #Season.THEMES == 6)
	check("each season is four whole event weeks", (function() for i = 0, 27 do if Season.at(e0 + i * DAY) ~= n0 + 1 then return false end end return select(3, Extra.week(e0 + 27 * DAY)) == DAY end)())

	-- what is in it
	local looksSeen, hats, fine, random = {}, {}, true, false
	for _, T in Season.THEMES do
		local sum = { free = { coins = 0, bolts = 0 }, pass = { coins = 0, bolts = 0 } }
		for _, row in { "free", "pass" } do for i = 1, 30 do local Q = Season.prize(T, row, i)
			if Q.k == "look" then fine = fine and Looks.GET[Q.id] ~= nil and not looksSeen[Q.id] and not Looks.GET[Q.id].need and not Looks.GET[Q.id].cost looksSeen[Q.id] = true
			elseif Q.k == "hat" then fine = fine and row == "free" and Sh.Mesh:FindFirstChild("hat" .. Q.id) ~= nil hats[Q.id] = true
			elseif Q.k == "coins" or Q.k == "bolts" then sum[row][Q.k] += Q.n else random = true end end end
		fine = fine and sum.free.coins == 3000 and sum.free.bolts == 160 and sum.pass.coins == 5400 and sum.pass.bolts == 400
		local kinds = {} for _, k in { T.free, T.pass[1], T.pass[2] } do kinds[Looks.GET[k].kind] = true end fine = fine and kinds.trail and kinds.paint and kinds.pop
		local found = false for _, H in Data.HATS do found = found or H.k == T.hat and H.need[4] == T.name end fine = fine and found
	end
	check("every season: a trail, a paint, a pop, a hat in the free row, coins and bolts", fine) check("no keys, spins or anything random in it", not random)
	local count, way = { trail = 0, paint = 0, pop = 0 }, 0
	for _, L in Looks.LIST do count[L.kind] += 1 way += ((L.need and 1 or 0) + (L.cost and 1 or 0) + (Season.FROM[L.k] and 1 or 0)) == 1 and 1 or 0 end
	check("27 looks, nine of each, each with exactly one way to get it", #Looks.LIST == 27 and way == 27 and count.trail == 9 and count.paint == 9 and count.pop == 9)
	do local a, b = new(), new() for _, L in Looks.LIST do b.looks[L.k] = true end b.look = { trail = "ribbon", paint = "gold", pop = "confetti" } local x, y = P0.power(a), P0.power(b) local eq = P0.score(a) == P0.score(b) for k, v in x do eq = eq and (y[k] == v or type(v) == "table" and next(v) == nil and next(y[k]) == nil) end check("looks change no number in a run", eq) end

	-- points
	local P = new() check("step 1 is open from the start, step 2 is not", Season.step(0) == 1 and Season.step(99) == 1 and Season.step(100) == 2 and Season.step(Season.FULL) == 30 and Season.step(1e6) == 30)
	local r = win(P, now) check("a win: 10 points and the event stamps", r.season.add >= 13 and r.season.pts == r.season.add and not r.season.double, r.season.add)
	local was = P.season.pts P0.finish(P, { level = 1, won = false, done = 0.1, coins = 0, coinMult = 1, kills = 0, hp = 0 }, now, rng) check("falling over at once gives nothing", P.season.pts == was)
	P0.finish(P, { level = 1, won = false, done = 0.9, gaveUp = true, coins = 0, coinMult = 1, kills = 0, hp = 0 }, now, rng) check("giving up gives no more than the event stamp", P.season.pts - was <= 1, P.season.pts - was)
	was = P.season.pts P0.finish(P, { level = 0, secs = 600, done = 1, coins = 0, coinMult = 1, kills = 0, hp = 0 }, now, rng) check("ten minutes of All night", P.season.pts - was >= 40 and P.season.pts - was <= 48, P.season.pts - was)
	P.quests, P.claimed = { 3, 0, 0 }, { false, false, false } was = P.season.pts A.quest(P, 1, now) A.quest(P, 1, now) check("a daily job counts once", P.season.pts - was == Season.POINTS.quest)
	P.level = 10 was = P.season.pts for _ = 1, 2 do P0.finish(P, { level = -1, base = 10, won = true, done = 1, coins = 0, coinMult = 1, kills = 0, hp = 1, secs = 100 }, now, rng) end check("the daily challenge: 25 more, once a day", P.season.pts - was == 51, P.season.pts - was)

	-- how long it takes: days in the season on which somebody plays, and for how long. A run with its menus: two and a half minutes, three of five won
	local function play(mins, on, from)
		local Q, left, done = new({ level = 15 }, now), 0, nil
		for d = from or 0, 27 do
			local t = now + d * DAY + 3600 * 15
			if on(d) then
				P0.newDay(Q, t)
				for i = 1, math.floor(mins / 2.5) do
					local first = i == 2 and mins >= 12
					P0.finish(Q, { level = first and -1 or 12, base = 12, won = i % 5 < 3, done = i % 5 < 3 and 1 or 0.5, coins = 9, coinMult = 1, kills = 90, hp = 1, secs = 110 }, t, rng)
				end
				for i in P0.QUESTS do A.quest(Q, i, t) end
				if not done and Q.season.pts >= Season.FULL then done = d + 1 end
			end
			left = Season.step(Q.season.pts)
		end
		return left, done
	end
	local function most(d) return d % 7 < 5 end
	for _, m in { 20, 25, 30 } do local s, d = play(m, most) check(`{m} minutes on five days a week finish it`, s == 30 and d and d >= 14, `step {s}, day {d}`) end
	do local s, d = play(60, function(x) return x % 7 >= 5 end) check("only at weekends, an hour each day: nearly all of it", s >= 24, `step {s}, day {d}`) end
	do local s, d = play(30, function() return true end, 10) check("starting ten days late: still done in time", s == 30, `step {s}, day {d}`) end
	do local s = play(10, most) check("ten minutes on most days: more than half of it", s >= 15 and s < 30, `step {s}`) end
	do local s, d = play(240, function() return true end) check("four hours a day do not finish it in two days", d and d > 2, `day {d}`) end
	check("double only for who is behind", not Season.behind(0, now) and Season.behind(0, now + DAY) and not Season.behind(200, now + DAY) and not Season.behind(Season.FULL, e0 + 28 * DAY - 1))

	-- taking prizes
	P = new() P.season.pts = 450 local got = A.season(P, nil, now) check("five free steps at once", #got == 2 and got[1].n == 600 and got[2].n == 20 and P.coins == 600 and P.season.free == 5 and P.season.pass == 0, got and got[1].n) check("and not twice", A.season(P, nil, now) == nil and P.coins == 600)
	P.season.pts = 1e6 got = A.season(P, nil, now) local T1 = select(2, Season.at(now)) check("to the end: coins, bolts, a look and the hat", P.coins == 3000 and P.bolts == 160 and P.looks[T1.free] and P.hats[T1.hat], P.coins) check("the hat can be worn", A.hat(P, T1.hat) ~= nil and P.hat == T1.hat) check("a hat of another season cannot", A.hat(P, "flowerpot") == nil)

	-- the pass: early, late, after the end
	P = new() check("may be bought", Season.mayBuy(P, now)) got = P0.bought(P, "season", "r1", now) check("early: the first look at once", P.season.paid and #got == 1 and got[1].id == T1.pass[1] and P.looks[T1.pass[1]]) check("not twice", not Season.mayBuy(P, now))
	check("the same receipt again gives nothing", P0.bought(P, "season", "r1", now) == nil and P.season.spare == 0)
	local early = P P.season.pts = 2000 A.season(P, nil, now)
	P = new() P.season.pts = 2000 A.season(P, nil, now) P0.bought(P, "season", "r2", now + 20 * DAY) check("late: the same as somebody who bought it early", P.coins == early.coins and P.bolts == early.bolts and P.looks[T1.pass[2]] and P.season.pass == 21, P.coins)
	check("not sold in the last hour", Season.mayBuy(new(), e0 + 28 * DAY - 3700) and not Season.mayBuy(new(nil, e0 + 28 * DAY - 3500), e0 + 28 * DAY - 3500))
	local next_ = e0 + 28 * DAY + 60 local _, T2 = Season.at(next_)
	P = new() P.season.pts = 2000 Season.asked(P) got = P0.bought(P, "season", "r3", next_) check("paid as the season ended: what was reached there, and the new season", P.looks[T1.pass[1]] and P.looks[T1.pass[2]] and P.looks[T2.pass[1]] and not P.looks[T2.pass[2]] and P.season.paid and P.season.pass == 1 and P.season.n == n0 + 2, #got)
	P = new() P.season.pts = 2000 P0.bought(P, "season", "r4", next_) check("bought outside the game, without a season: this one", not P.looks[T1.pass[1]] and P.looks[T2.pass[1]] and P.season.paid)
	P = new() Season.asked(P) P0.bought(P, "season", "a", now) P0.bought(P, "season", "b", now) check("paid twice: kept for the next season", P.season.spare == 1) P0.newDay(P, next_) check("and used there", P.season.spare == 0 and P.season.paid and P.season.n == n0 + 2) P0.newDay(P, next_ + 28 * DAY) check("but only once", not P.season.paid)
	P = new() Season.asked(P) P = P0.clean(P, next_ + 200 * DAY) P0.bought(P, "season", "r5", next_ + 200 * DAY) check("a payment half a year later still counts", P.season.paid and P.season.pass == 1)

	-- the change of a season
	P = new() P0.bought(P, "season", "x", now) P.season.pts = 1500 local c = P.coins P0.newDay(P, next_) check("forgotten prizes are handed over", P.coins > c and P.looks[T1.free] and P.season.pts == 0 and P.season.free == 0 and not P.season.paid) check("paid looks stay", P.looks[T1.pass[1]] and A.wearlook(P, T1.pass[1]) ~= nil)
	local S = P.season P0.newDay(P, now) check("a clock that is behind changes nothing", P.season == S)
	local round = e0 + 6 * 28 * DAY + 60 P = new({ looks = { [T1.pass[1]] = true, [T1.free] = true }, hats = { [T1.hat] = true } }, round) check("the theme comes back", select(2, Season.at(round)) == T1)
	local l, co = Season.inside(P, T1, 1) check("what you have already becomes coins, and the page says so first", #l == 1 and co == 6400, co) P0.bought(P, "season", "z", round) P.season.pts = 1e6 A.season(P, nil, round) check("exactly that is paid", P.coins == 6400 + 3000 + 2000 and P.looks[T1.pass[2]], P.coins)

	-- looks: earned, bought
	P = new({ coins = 2000 }) check("no coins, no look", A.buylook(P, "ribbon") == nil) check("bought and worn", A.buylook(P, "mint") ~= nil and P.coins == 500 and P.look.paint == "mint") check("once", A.buylook(P, "mint") == nil and P.coins == 500)
	check("earned ones are not for sale, nor those of a season", A.buylook(P, "gold") == nil and A.buylook(P, "snowballs") == nil) check("nor free before you earned them", A.wearlook(P, "gold") == nil and A.wearlook(P, "neon") == nil) P.level = 45 check("earned", A.wearlook(P, "gold") ~= nil and P.look.paint == "gold") A.wearlook(P, "gold") check("and off again", P.look.paint == "")
	for _, x in { 5, {}, "zzz", 0 / 0, true } do check("nonsense: " .. type(x), A.wearlook(P, x) == nil and A.buylook(P, x) == nil) end check("nothing at all", A.wearlook(P) == nil and A.buylook(P) == nil)

	-- saves
	P = new({ coins = 2000 }) A.buylook(P, "mint") P0.bought(P, "season", "s", now) P.season.pts, P.season.spare = 777, 2 local Q = P0.clean(P, now) check("a save keeps it all", Q.season.pts == 777 and Q.season.paid and Q.season.pass == 1 and Q.season.spare == 2 and Q.looks.mint and Q.look.paint == "mint" and P0.bought(Q, "season", "s", now) == nil)
	check("an old save starts at the beginning", new({ level = 30, coins = 5 }).season.n == n0 + 1 and new({ level = 30 }).season.pts == 0)
	local whole = true for _, j in { { season = 5, looks = 3, look = "x" }, { season = { n = 1e9, pts = -4, free = 99, paid = "yes", old = 3 }, looks = { zzz = true, mint = 1 }, look = { trail = "mint", paint = {} } }, { season = { n = 0 / 0, pts = 0 / 0, spare = -1, ask = "a", old = { n = {}, paid = 1 } } } } do local R = new(j) whole = whole and R.season.pts >= 0 and not R.season.paid and R.season.free <= 30 and R.look.trail == "" and R.look.paint == "" and not R.looks.mint and pcall(A.season, R, nil, now) end check("broken saves load, and give no pass", whole)

elseif tonumber(part) <= 6 then
	local live = { live = true, ids = true }
	local function world(saved, at)
		local F = Fake.new({ live = true, ids = true, saved = saved })
		local shift = at - os.time()
		F.env.os.time = function(...) if ... then return os.time(...) end return os.time() + shift + math.floor(F.t) end
		F.shift = function(s) shift += s end
		F.runServer() F.clientOn = true
		local seen = { bad = 0 }
		F.place:GetService("ReplicatedStorage").Msg.OnClientEvent:Connect(function(what, a, b) seen[what] = a if what == "profile" then seen.note = b end if what == "ui" and a == "bad" then seen.bad += 1 end end)
		return F, seen
	end
	local function run(F, secs) for _ = 1, math.floor(secs * 30) do F.step(1 / 30, true) end end
	local e0 = 1799020800 -- 4 January 2027, where a season starts: part 1 checks it
	local function gone(F, p) table.remove(F.players, table.find(F.players, p)) p.Parent = nil F.fire(F.place:GetService("Players").PlayerRemoving, p) run(F, 1) end
	local PASS, F, seen = 111, nil, nil -- the eleventh item in Store.luau
	local function receipt(name, secs) local out F.env.task.spawn(function() out = F.receipt({ PlayerId = 1, ProductId = PASS, PurchaseId = name }) end) run(F, secs or 0.3) return out end
	if part == "2" then
	F, seen = world({ p1 = { ver = 2, level = 20, coins = 100 } }, e0 + 10 * DAY)
	local D = F.env.Enum.ProductPurchaseDecision
	F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 0.3)
	-- a client that cheats
	local c = seen.profile.coins
	F.ask(F.me, "season") run(F, 0.2) check("the first step", seen.profile.coins == c + 150 and seen.note.did == "season") local b = seen.bad F.ask(F.me, "season") run(F, 0.2) check("once", seen.profile.coins == c + 150 and seen.bad == b + 1)
	for _, q in { { "season", 30 }, { "season", { pts = 1e6 } }, { "buylook", "neon" }, { "wearlook", "neon" }, { "wearlook", "gold" }, { "buylook", "ribbon" }, { "wearlook", {} }, { "hat", "toadstool" }, { "bought", "season" }, { "roll", 1 }, { "paid", true }, { "ask", "season" } } do F.ask(F.me, q[1], q[2]) run(F, 0.2) end
	check("asking for things you do not have changes nothing", seen.profile.coins == c + 150 and next(seen.profile.looks) == nil and not seen.profile.season.paid and seen.profile.season.pts == 0 and seen.profile.hat == "")
	-- buying
	F.ask(F.me, "buy", "season") run(F, 0.2) check("Roblox's window opens, nothing is given yet", F.prompts[#F.prompts] == PASS and not seen.profile.season.paid)
	check("the payment gives the pass and the first look", receipt("a") == D.PurchaseGranted and seen.profile.season.paid and seen.note.did == "buy" and #seen.note.got == 1 and F.saved.p1.season.paid == true)
	local look = seen.note.got[1].id c = seen.profile.coins check("the same payment twice counts once", receipt("a") == D.PurchaseGranted and seen.profile.season.spare == 0 and seen.profile.coins == c)
	local n = #F.prompts F.ask(F.me, "buy", "season") run(F, 0.2) check("it is not sold a second time", #F.prompts == n)
	F.ask(F.me, "wearlook", look) run(F, 0.3) local Looks = F.server(F.place:GetService("ReplicatedStorage").Shared.Looks) local L = Looks.GET[look]
	check("everybody hears what you wear", F.me:GetAttribute(Looks.ATTRIBUTE[L.kind]) == look, look)
	F.savefail = true local out F.env.task.spawn(function() out = F.receipt({ PlayerId = 1, ProductId = PASS, PurchaseId = "b" }) end) run(F, 12) check("not confirmed until it is saved", out == nil and F.saved.p1.season.spare == 0) F.savefail = false run(F, 30) local other = 0 for _, e in F.errors do other += e == "warn" and 0 or 1 end check("failed saves are the only trouble", other == 0, #F.errors) table.clear(F.errors) check("then confirmed, and counted once", out == D.PurchaseGranted and F.saved.p1.season.spare == 1, F.saved.p1.season.spare)
	gone(F, F.me) check("somebody who is not here is served later", receipt("c") == D.NotProcessedYet)
	F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 1) check("back again: still there", seen.profile.season.paid and seen.profile.looks[look] == true and F.me:GetAttribute(Looks.ATTRIBUTE[L.kind]) == look)
	elseif part == "3" then
	-- leaves with the window open, pays, and is back in the next season
	F, seen = world({ p1 = { ver = 2, level = 20, coins = 0, season = { n = 745, pts = 2000, free = 21 } } }, e0 - 0)
	local Season = F.server(F.place:GetService("ReplicatedStorage").Shared.Season)
	F.saved.p1.season.n = Season.at(e0) F.shift(27 * DAY)
	F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 0.3) check("27 days later, 20 steps done", seen.profile.season.pts == 2000 and seen.profile.season.free == 21)
	F.ask(F.me, "buy", "season") run(F, 0.2) check("the window is open", #F.prompts == 1) gone(F, F.me) check("and remembered", F.saved.p1.season.ask == F.saved.p1.season.n)
	F.shift(5 * DAY) F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 1) c = seen.profile.coins check("a new season", seen.profile.season.pts == 0 and seen.profile.season.old.pts == 2000)
	local T1, T2 = select(2, Season.at(e0)), Season.theme(seen.profile.season.n)
	local D = F.env.Enum.ProductPurchaseDecision check("the payment arrives now", receipt("late") == D.PurchaseGranted) local P = seen.profile check("21 steps of the old pass, and the pass of this season", P.looks[T1.pass[1]] and P.looks[T1.pass[2]] and P.looks[T2.pass[1]] and P.season.paid and P.coins == c + 12 * 300, P.coins - c)
	check("once", receipt("late") == D.PurchaseGranted and seen.profile.coins == P.coins and seen.profile.season.spare == 0)
	elseif part == "4" then
	-- changes their mind
	F, seen = world({ p1 = { ver = 2, level = 20 } }, e0 + DAY) F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 0.3) F.ask(F.me, "buy", "season") run(F, 0.1) F.fire(F.place:GetService("MarketplaceService").PromptProductPurchaseFinished, 1, PASS, false) run(F, 0.2) gone(F, F.me) check("closing the window leaves nothing behind", F.saved.p1.season.ask == 0 and not F.saved.p1.season.paid)
	elseif part == "5" then
	-- the last hour
	F, seen = world({ p1 = { ver = 2, level = 20 } }, e0 + 28 * DAY - 1800) F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 0.3) F.ask(F.me, "buy", "season") run(F, 0.2) check("not sold in the last hour", #F.prompts == 0)
	local Season = F.server(F.place:GetService("ReplicatedStorage").Shared.Season)
	F.shift(3600) F.ask(F.me, "season") run(F, 0.3) check("the season changes while somebody is playing", seen.profile.season.n == Season.at(e0) + 1 and seen.profile.season.free == 1)
	elseif part == "6" then
	-- without a number in the published game
	local G = Fake.new({ live = true }) G.runServer() G.clientOn = true local p G.place:GetService("ReplicatedStorage").Msg.OnClientEvent:Connect(function(w, a) if w == "profile" then p = a end end) G.me = G.addPlayer("One", 1) G.ask(G.me, "hello") run(G, 0.3) G.ask(G.me, "buy", "season") run(G, 0.3) check("no number: not sold, and not free", #G.prompts == 0 and not p.season.paid)
	F = G end
	check("no script errors", #F.errors == 0, F.errors[1])

elseif tonumber(part) <= 9 then
	local function text(F, want, root) for _, b in (root or F.me.PlayerGui):GetDescendants() do if (b.ClassName == "TextButton" or b.ClassName == "TextLabel") and b.Text:find(want, 1, true) then local o, on = b, true while o and o ~= F.me.PlayerGui do if o:IsA("GuiObject") and not o.Visible then on = false break end o = o.Parent end if on then return b end end end return nil end
	local function press(F, want) local b = assert(text(F, want), "no button " .. want) F.fire(b.Activated) for _ = 1, 3 do F.step(1 / 30) end end
	for i, q in { { touch = true, size = roblox.Vector2.new(844, 390) }, { touch = true, size = roblox.Vector2.new(390, 844), live = true, ids = true }, { live = true } } do
		if i ~= tonumber(part) - 6 then continue end
		local name = q.ids and "published" or q.live and "without a number" or "Studio"
		q.saved = { p1 = { ver = 2, level = 30, beaten = 29, coins = 20000, night = 700, giftDay = 1e6 } }
		local F = Fake.new(q) F.runServer() F.me = F.addPlayer("One", 1) F.runClient() F.step(1 / 30)
		local Sh = F.place:GetService("ReplicatedStorage").Shared
		local prof F.event(F.place:GetService("ReplicatedStorage").Msg, "OnClientEvent"):Connect(function(w, a) if w == "profile" then prof = a end end)
		local function go(n) for _ = 1, n do F.step(1 / 30) end end go(10)
		press(F, "Daily") press(F, "Season") local T = select(2, F.client(Sh.Season).at(os.time()))
		check(name .. ": the page of the season", text(F, T.name) ~= nil and text(F, "Ends on ") ~= nil and text(F, "Step 1 of 30") ~= nil)
		check(name .. ": sixty prizes, or thirty without the pass", (function() local n = 0 for _, o in F.me.PlayerGui.HordeStreet:GetDescendants() do if o.Name == "Road" then for _, t in o:GetChildren() do if (t.Name == "free" or t.Name == "pass") and t.Visible then n += 1 end end end end return n == (q.live and not q.ids and 30 or 60) end)())
		if q.live and not q.ids then check(name .. ": no word about a pass", text(F, "pass") == nil)
		else
			press(F, "See the season pass") check(name .. ": everything in it is shown before buying", text(F, "5,400 coins") ~= nil and text(F, "400 bolts") ~= nil and text(F, F.client(Sh.Looks).GET[T.pass[1]].name) ~= nil and text(F, F.client(Sh.Looks).GET[T.pass[2]].name) ~= nil and text(F, "Nothing is random") ~= nil and text(F, "It ends on ") ~= nil)
			check(name .. ": the real price", text(F, q.ids and "222 Robux" or "Free test") ~= nil) -- the pretend Roblox asks twice the number of the item
			press(F, "Buy for this season") if q.ids then go(5) check("Roblox is asked", F.prompts[1] == 111) else go(5) check("in Studio it is handed over", prof.season.paid and text(F, "Thank you") ~= nil) press(F, "Continue") check("and the page says so", text(F, "You have the pass") ~= nil) end
			press(F, "Back")
		end
		press(F, "Take ") go(5) check(name .. ": taken", prof.season.free == 1 and text(F, "Collected") ~= nil) go(40) press(F, "Continue")
		press(F, "Daily") press(F, "Looks") check(name .. ": nothing that nobody can get", (text(F, "Sea foam") ~= nil) == not (q.live and not q.ids))
		local function tap(words) for _, b in F.me.PlayerGui.HordeStreet:GetDescendants() do if b.ClassName == "TextLabel" and b.Text == words then F.fire(b.Parent.Activated) for _ = 1, 5 do F.step(1 / 30) end return end end error("no look " .. words) end
		local had = prof.coins tap("Chalk line") check(name .. ": asks once before coins are spent", prof.coins == had and text(F, "Sure? Tap again") ~= nil) tap("Chalk line") check(name .. ": then bought and worn", prof.coins == had - 1500 and prof.look.trail == "chalk" and text(F, "Wearing it") ~= nil)
		press(F, "Paints") tap("Fresh mint") tap("Fresh mint") press(F, "Pops") tap("Feathers") tap("Feathers") check(name .. ": one of each", prof.look.paint == "mint" and prof.look.pop == "feathers")
		-- in a run: the ribbon is there, the bits stay under their limit
		local root = F.root(F.me) local LV = F.client(F.place:GetService("StarterPlayer").StarterPlayerScripts.LooksView)
		check(name .. ": a ribbon behind you", root:FindFirstChildOfClass("Trail") ~= nil) check(name .. ": the pop is known", LV.worn and LV.worn.k == "feathers")
		F.ask(F.me, "play", 6) local CF, painted = roblox.CFrame, false
		for i = 1, 30 * 25 do local p = root.CFrame.Position root.CFrame = CF.new(p + roblox.Vector3.new(math.cos(i / 40), 0, math.sin(i / 40)) * 0.7) F.step(1 / 30) if i % 30 == 0 and not painted then for _, o in F.place:GetService("Workspace"):GetDescendants() do painted = painted or o:IsA("BasePart") and o.Color:ToHex() == "2f9a7a" end end end
		check(name .. ": the nail gun has the paint", painted)
		check(name .. ": one ribbon, not more", (function() local n = 0 for _, o in root:GetChildren() do if o.ClassName == "Trail" then n += 1 end end return n end)() == 1)
		F.me:SetAttribute("Trail", "") go(20) check(name .. ": taken off", root:FindFirstChildOfClass("Trail") == nil)
		check(name .. ": no errors", #F.errors == 0, F.errors[1])
	end
else
	-- the drawing by itself: limits, sharing, clean up
	local F = Fake.new({ touch = true }) F.me = F.addPlayer("One", 1) local Sh = F.place:GetService("ReplicatedStorage").Shared
	local LV, Looks = F.client(F.place:GetService("StarterPlayer").StarterPlayerScripts.LooksView), F.client(Sh.Looks)
	for _, lite in { true, false } do
		local folder, parts, to, made = Instance.new("Folder"), {}, {}, 0
		local V = LV.new({ plain = function() made += 1 return Instance.new("Part") end, lite = lite, world = folder, parts = parts, to = to, away = roblox.CFrame.new(0, -500, 0) })
		LV.worn = nil check("without a pop the normal one is drawn", V.pop(0, 3, 0, 1) == false)
		for _, L in Looks.LIST do if L.kind == "pop" then LV.worn = L for _ = 1, 40 do V.pop(0, 3, 0, 2) V.step(0, 1 / 30, {}, {}) end end end
		check("never more than the limit, in all shapes together", #folder:GetChildren() <= V.MAX and #V.live <= V.MAX and V.MAX <= 120, `{#folder:GetChildren()} of {V.MAX}`)
		for _ = 1, 90 do V.step(0, 1 / 30, {}, {}) end table.clear(parts) table.clear(to) V.step(0, 1 / 30, {}, {}) check("all gone after three seconds, nothing moves", #V.live == 0 and #parts == 0)
		LV.worn = nil
	end
end
print(bad == 0 and "ALL GOOD" or bad .. " WRONG")
