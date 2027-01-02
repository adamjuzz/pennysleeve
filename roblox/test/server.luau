-- Players joining, leaving, falling over, buying, cheating and saving. lune run test/server 1 to 28, and 30, 40 and 41
local roblox = require("@lune/roblox")
local Fake = require("./fake")
local bad = 0
local function check(name, ok, got)
	if not ok then bad += 1 end
	print((ok and "ok    " or "WRONG ") .. name .. (got ~= nil and " -> " .. tostring(got) or ""))
end
local function world(opt)
	local F = Fake.new(opt or {})
	F.runServer()
	local seen = {}
	F.clientOn = true
	local rs = F.place:GetService("ReplicatedStorage")
	rs.Msg.OnClientEvent:Connect(function(what, a, b) seen[what] = a seen.n = (seen.n or 0) + 1 if what == "me" then seen.last = a end end)
	return F, seen
end
local function run(F, secs) for _ = 1, math.floor(secs * 30) do F.step(1 / 30, true) end end

local part = require("@lune/process").args[1] or "1"
if part == "1" then
-- Buying, and asking for things you may not have
local F, seen = world({ saved = { p1 = { level = 3, coins = 100, shop = { atk = 1 } } } })
F.me = F.addPlayer("One", 1) F.ask(F.me, "hello")
check("old save: upgrades paid back, starter gear given", seen.profile.level == 3 and seen.profile.coins == 145 and #seen.profile.gear == 2 and seen.profile.talents == 0, seen.profile.coins)
run(F, 0.2) F.ask(F.me, "talent") run(F, 0.2)
check("learning a talent takes coins", seen.profile.coins == 106 and seen.profile.talents == 1, seen.profile.coins)
F.ask(F.me, "open", "gold") run(F, 0.2) check("cannot open a crate without a key", #seen.profile.gear == 2)
F.ask(F.me, "open", "wood") run(F, 0.2) check("a key opens a crate once", #seen.profile.gear == 3 and seen.profile.wood == 0)
F.ask(F.me, "gift") run(F, 0.2) local c1 = seen.profile.coins F.ask(F.me, "gift") run(F, 0.2) check("one gift a day", c1 == 206 and seen.profile.coins == 206, c1)
F.ask(F.me, "patrol") F.ask(F.me, "quest", 1) run(F, 0.2) check("nothing for free", seen.profile.coins == 206)
F.ask(F.me, "up", seen.profile.worn.tool) run(F, 0.2) check("upgrading needs bolts, and uses them", seen.profile.bolts == 2 and seen.profile.coins == 187, seen.profile.bolts)
for _, junk in { { "play", 9 }, { "play", 0 / 0 }, { "play", 1.5 }, { "play", "x" }, { "play", -2 }, { "buy", "nope" }, { "wear", 999 }, { "wear", {} }, { "up", 0 / 0 }, { "merge", "x" }, { "merge", 1 }, { "mergeall" }, { "open", "nope" }, { "open", {} }, { "quest", 9 }, { "quest", 1.5 }, { "quest", {} }, { "talent", {} }, { "clean", 1 }, { {}, {} }, { nil }, { "kick" }, { "leave" } } do F.ask(F.me, junk[1], junk[2]) run(F, 0.1) end
check("junk messages do nothing", seen.start == nil and #F.errors == 0)

-- Two players, one joins late, one falls and is helped up
local Rules, cur = F.server(F.place:GetService("ServerScriptService").Sim) local make = Rules.new Rules.new = function(...) cur = make(...) return cur end
F.ask(F.me, "play", 1) run(F, 6)
check("run starts", seen.start and seen.start.level == 1)
local two = F.addPlayer("Two", 2) F.ask(two, "hello") run(F, 0.5) check("a stranger stays out", cur.players[2] == nil) F.ask(two, "yes", 1) check("not without an invite", cur.players[2] == nil) F.ask(F.me, "ask", 2) F.ask(two, "yes", 1)
run(F, 2)
check("late player is in", cur.players[2] ~= nil) check("late player has a body", two.Character ~= nil and #F.errors == 0)
F.root(F.me).CFrame = roblox.CFrame.new(60, 3, 60)
run(F, 0.2) cur.players[1].safe, cur.players[1].hurt, cur.players[1].life = 0, 0, 0 cur:hurtPlayer(cur.players[1], 0, 1e6) run(F, 0.5)
check("player falls over", seen.last.down == true and F.root(F.me).Anchored == true)
F.root(two).CFrame = roblox.CFrame.new(62, 3, 60) run(F, 3.2)
check("friend helps them up", seen.last.down == false and F.root(F.me).Anchored == false, seen.last.up)
-- a new body in the middle of the run
F.char(two, 0, 0) run(F, 1) check("respawn keeps the place", F.root(two).CFrame.Position.X > 40, F.root(two).CFrame.Position.X)
-- the other one leaves
table.remove(F.players, table.find(F.players, two)) F.fire(F.place:GetService("Players").PlayerRemoving, two) run(F, 1)
check("leaving saves", F.saved.p2 ~= nil and F.saved.p2.level == 1)
run(F, 75)
check("level ends and pays", seen.over ~= nil and seen.over.got[1].n > 0, seen.over and (seen.over.won and "won " or "lost ") .. seen.over.got[1].n)
check("gear is saved without private marks", #F.saved.p1.gear == #seen.profile.gear and F.saved.p1.canSave == nil and F.saved.p1.ver == 2)
check("progress saved", F.saved.p1.coins == seen.profile.coins, F.saved.p1.coins)
run(F, 7) seen.start = nil F.ask(F.me, "play", 2) run(F, 1) check("can play again", seen.start and seen.start.level == 2)
F.close() check("no script errors", #F.errors == 0, #F.errors)

elseif part == "2" then
-- Alone and everyone leaves
local G = world() G.me = G.addPlayer("A", 5) G.ask(G.me, "hello") run(G, 0.2) G.ask(G.me, "play", 1) run(G, 5)
table.remove(G.players, 1) G.fire(G.place:GetService("Players").PlayerRemoving, G.me) run(G, 5)
check("empty server is quiet", #G.errors == 0)

elseif part == "3" then
-- If loading fails, the old save must not be overwritten
local H, hs = world({ badload = true, saved = { p1 = { level = 9, coins = 5000 } } })
H.me = H.addPlayer("One", 1) H.ask(H.me, "hello") run(H, 8)
check("plays without a save", hs.profile and hs.profile.level == 1 and hs.profile.saving == false)
H.ask(H.me, "play", 1) run(H, 4) H.ask(H.me, "leave") run(H, 2)
check("old save is safe", H.saved.p1.level == 9 and H.saved.p1.coins == 5000)
elseif part == "4" then
-- Not published yet: no saving at all, still playable
local I, is = world({ nostore = true }) I.me = I.addPlayer("One", 1) I.ask(I.me, "hello") run(I, 0.3) I.ask(I.me, "play", 1) run(I, 3)
check("works in Studio without saving", is.start ~= nil, #I.errors)
end
if part == "5" then
-- The keep-between-runs rules on their own
local F = Fake.new({})
local P0 = F.start(F.place:GetService("ReplicatedStorage").Shared.Progress, "t")
local rng, now = F.env.Random.new(3), 1.8e9
local P = P0.clean(nil, now)
local function add(k, q, l) P.nextId += 1 table.insert(P.gear, { id = P.nextId, k = k, q = q, l = l }) return P.nextId end
local A = P0.ACT
P.coins, P.bolts = 0, 0
add("nail", 1, 3) add("nail", 1, 1)
check("three join into one better", A.mergeall(P) ~= nil and #P.gear == 2 and P0.power(P).start == "nail")
check("upgrades are paid back when merged", P.coins == 19 + 26 and P.bolts == 3, P.coins)
check("two do not merge", add("vest", 1, 1) and A.mergeall(P) == nil)
local id = add("bird", 3, 1) A.wear(P, id) check("first weapon follows your gear", P0.power(P).start == "bird" and P0.power(P).startLevel == 2)
P.coins, P.bolts = 1e6, 1e6 while A.up(P, id) do end check("upgrades stop at the limit", P.gear[#P.gear].l == 30)
P.rank = 999 while A.talent(P) do end check("all talents can be learned", P.talents == #P0.TALENTS)
P.gold = 400 local best, since, gap = 0, 0, 0
while true do local g = A.open(P, "gold", now, rng) if not g then break end local q = 0 for _, e in g do if e.q then q = e.q end end since = q >= 4 and 0 or since + 1 gap = math.max(gap, since) best = math.max(best, q) if #P.gear > 40 then for i = #P.gear, 20, -1 do table.remove(P.gear, i) end end end
check("a Super at least every 10 golden crates", gap <= 9 and best >= 4, gap)
P.gold, P.gear = 90, {} P.worn = {} for _ = 1, 90 do A.open(P, "gold", now, rng) end check("bag never overflows", #P.gear == P0.MAX_GEAR, #P.gear)
local copy = P0.clean(P, now) check("a save survives loading", #copy.gear == #P.gear and copy.talents == P.talents and copy.coins == P.coins)
P.giftDay = 0 for d = 1, 9 do A.gift(P, nil, now + d * 86400) end check("gift week goes round", P.streak == 2, P.streak)
P.patrolAt = now local c = P0.patrol(P, now + 1e6) check("patrol stops at 8 hours", c == P0.patrol(P, now + 8 * 3600), c)
for _, junk in { 5, "x", { gear = "x", stars = 3, worn = 1, quests = "" }, { ver = 2, gear = { 1, { k = "zzz" }, { k = "nail", q = 99, l = 1e9, id = "a" } }, worn = { tool = {} }, coins = 0 / 0, rank = -5 } } do P0.clean(junk, now) P0.score(P0.clean(junk, now)) end
check("broken saves load", true)
local r = P0.finish(P0.clean({ ver = 2, level = 60 }, now), { level = 60, won = true, done = 1, coins = 5, coinMult = 1, kills = 9, hp = 1 }, now, rng) check("last level pays", r.stars == 3 and not r.opened)
end
if part == "6" then
-- Robux: ids come out as 101 revive, 102 starter, 103 revives, 104 coins1 ... 108 double, 109 vip
local F, seen = world({ live = true, ids = true, pass = 109, saved = { p1 = { ver = 2, coins = 0, level = 20 } } })
F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 0.3)
local D = F.env.Enum.ProductPurchaseDecision
local function receipt(id, name, who, secs) local out F.env.task.spawn(function() out = F.receipt({ PlayerId = who or 1, ProductId = id, PurchaseId = name }) end) run(F, secs or 0.3) return out end
check("VIP pass is noticed", seen.profile.passes.vip == true and F.me.Character.Head:FindFirstChild("VIP") ~= nil)
F.ask(F.me, "buy", "coins1") run(F, 0.2) check("asking to buy gives nothing yet", F.prompts[1] == 104 and seen.profile.coins == 0)
check("payment gives coins", receipt(104, "a") == D.PurchaseGranted and seen.profile.coins == 1000 and F.saved.p1.coins == 1000)
check("same payment twice pays once", receipt(104, "a") == D.PurchaseGranted and seen.profile.coins == 1000)
F.savefail = true check("not confirmed until saved: it keeps trying", receipt(104, "b", nil, 2) == nil) F.savefail = false
check("then confirmed, still paid once", receipt(104, "b") == D.PurchaseGranted and F.saved.p1.coins == 2000, F.saved.p1.coins)
check("someone who left is paid later", receipt(104, "c", 77) == D.NotProcessedYet)
receipt(102, "d") check("starter pack", seen.profile.starter and seen.profile.revives == 2 and seen.profile.coins == 3000)
local n = #F.prompts F.ask(F.me, "buy", "starter") run(F, 0.2) check("starter pack only once", #F.prompts == n)
check("passes and marks are not saved", F.saved.p1.passes == nil and F.saved.p1.canSave == nil and #F.saved.p1.receipts == 3)
-- going down
local function fall() local s = 0 while not (seen.last and seen.last.down) and s < 150 do run(F, 0.5) s += 0.5 end end
F.ask(F.me, "revive") run(F, 0.2) F.ask(F.me, "play", 20) run(F, 0.5)
seen.last = nil fall() run(F, 1)
check("offer when down, run waits", seen.offer ~= nil and seen.offer.have == 2 and seen.over == nil)
F.ask(F.me, "revive") run(F, 0.5) check("back up with full health", seen.last.down == false and seen.last.hp > seen.last.max * 0.8, seen.last.hp)
fall() run(F, 1) F.ask(F.me, "revive") run(F, 0.5) check("second one used", seen.last.down == false)
fall() run(F, 1) F.ask(F.me, "buy", "revive") run(F, 14) check("waits while Roblox asks", seen.over == nil and F.prompts[#F.prompts] == 101)
receipt(101, "e") run(F, 0.5) check("bought revive works at once", seen.last.down == false and F.saved.p1.revives == 0)
fall() run(F, 1) check("no fourth time", seen.over ~= nil and not seen.over.won)
run(F, 8) receipt(101, "f") check("a late payment is kept as a revive", seen.profile.revives == 1)
seen.over, seen.last = nil, nil F.ask(F.me, "play", 1) run(F, 0.5) F.ask(F.me, "leave") run(F, 1) check("giving up ends at once", seen.over ~= nil)
check("no script errors besides the save that was made to fail", #F.errors == 1, #F.errors)
elseif part == "7" then
local F, seen = world({ live = true }) F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 0.3)
F.ask(F.me, "buy", "coins2") F.ask(F.me, "buy", "vip") F.ask(F.me, "buy", {}) F.ask(F.me, "buy", "zzz") run(F, 0.3)
check("nothing is free in the real game", seen.profile.coins == 0 and not seen.profile.passes.vip and #F.prompts == 0)
end
if part == "8" then
-- The daily spin, and what VIP may double: never keys or spins, whatever Roblox says about random items
local day = os.time() // 86400
-- also: 8 no (Roblox restricts this player), 8 fail (Roblox does not answer)
for _, q in { ({ no = { "no", 1, 1 }, fail = { "fail", 1, 1 } })[require("@lune/process").args[2]] or { "ok", 1, 1 } } do
	local F, seen = world({ live = true, ids = true, pass = 109, policy = q[1], saved = { p1 = { ver = 2, streak = 2, giftDay = day - 1 } } })
	F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 1)
	local n = 0
	F.place:GetService("ReplicatedStorage").Msg.OnClientEvent:Connect(function(what, _, note) if what == "profile" and note and note.did == "spin" then n += 1 end end)
	for _ = 1, 5 do F.ask(F.me, "spin") run(F, 0.2) end
	check("VIP spins, random items " .. q[1], n == q[2], n)
	local w = seen.profile.wood F.ask(F.me, "gift") run(F, 0.2) check("VIP key gift, random items " .. q[1], seen.profile.wood - w == q[3], seen.profile.wood - w)
	check("the check itself is not saved", F.close() == nil and (F.saved.p1 == nil or F.saved.p1.passes == nil))
end
end
if part == "9" then
local F = Fake.new({}) local P0 = F.start(F.place:GetService("ReplicatedStorage").Shared.Progress, "t")
local rng, now, sum, hits = F.env.Random.new(11), 1.8e9, 0, {}
for i, e in P0.SPIN do sum += e.odds hits[i] = 0 end check("odds add up to 100", sum == 100, sum)
local P = P0.clean(nil, now) check("one spin without VIP", P0.ACT.spin(P, nil, now, rng) ~= nil and P0.ACT.spin(P, nil, now, rng) == nil)
check("used spin survives rejoining", P0.ACT.spin(P0.clean(P, now), nil, now, rng) == nil) check("new one the next day", P0.ACT.spin(P, nil, now + 86400, rng) ~= nil)
for _ = 1, 40000 do P.spun, P.gear = 0, {} local _, i = P0.ACT.spin(P, nil, now + 86400, rng) hits[i] += 1 end
local off = 0 for i, e in P0.SPIN do off = math.max(off, math.abs(hits[i] / 400 - e.odds)) end check("real chances match the ones shown", off < 1, off)
end
if part == "10" then
-- The newer zombies and weapons, straight on the rules
local F = Fake.new({}) local RS = F.place:GetService("ReplicatedStorage")
local D = F.start(RS.Shared.Data, "t") local Sim = F.start(F.place:GetService("ServerScriptService").Sim, "t").init(D)
local function fresh(lv, start) local s = Sim.new(lv, 5) s:addPlayer(1, { start = start, startLevel = 3 }, 0, 0) s.t = 1 s.spawnT, s.eliteT, s.hordeT, s.crateT, s.vanT = 1e9, 1e9, 1e9, 1e9, 1e9 return s, s.players[1] end
local function put(s, k, x, z) local e = s:spawn(k, x, z) e.rise, e.hp, e.max = 0, 1e6, 1e6 return e end
local function count(s, what) local n = 0 for _, f in s.fx do if f[1] == what or f[2] == what then n += 1 end end return n end
local function go(s, t) for _ = 1, t * 20 do for _, p in s.players do p.hp = p.max end s:step(0.05) end end
do local s, p = fresh(7, "nail") local e = put(s, "lid", 0, 20) e.sp = 0 go(s, 2) check("bin lid stops nails in front", count(s, "clang") > 1 and e.hp > 1e6 - 60, 1e6 - e.hp)
	local hp = e.hp e.open = 9 go(s, 2) check("and not when it is knocked aside", hp - e.hp > 60, hp - e.hp) end
do local s, p = fresh(9, "nail") local e = put(s, "mole", 30, 0) e.act = 0 e.under = nil s:step(0.05) s:step(0.05) check("mole digs when far away", e.under == true) local hp = e.hp s:gridUp() s:blast(e.x, e.z, 9, 500, p) check("nothing reaches it down there", e.hp == hp)
	go(s, 4) check("it comes up near you", not e.under and math.abs(e.x) < 14, e.x) end
do local s = fresh(12, "nail") put(s, "coach", 22, 0) local w = put(s, "walker", 25, 6) go(s, 2.5) check("coach speeds up the others", w.hype ~= nil and count(s, "hype") > 0) end
do local s, p = fresh(3, "dog") p.inv.dog = 3 s:drop("toolbox", 30, 5) local gold = 0 for _ = 1, 160 do p.hp = p.max s:step(0.05) gold = math.max(gold, p.gold, p.bags and 1 or 0) end check("dog fetches a toolbox", gold == 1) end
do local s, p = fresh(3, "rocket") local e = put(s, "walker", 20, 0) e.sp = 0 go(s, 5) check("rockets burst on zombies", e.hp < 1e6 and count(s, "star") > 0, 1e6 - e.hp) end
do local s = fresh(3, "nail") for i = -6, 6 do put(s, "walker", i * 12, 0).hp = 1 put(s, "walker", 0, i * 12).hp = 1 end s:callVan() go(s, 6) check("van drives through and leaves", s.kills > 5 and #s:owned({ id = nil }, "van") == 0, s.kills) end
for _, q in { { 15, "frost" }, { 20, "ringmaster" } } do local s, p = fresh(q[1], "nail") s.met = true s.boss = put(s, q[2], 25, 0) local seen, hid = {}, false for _ = 1, 600 do p.hp = p.max s:step(0.05) if s.boss.under then hid = true end for _, f in s.fx do if f[1] == "act" and f[2] == s.boss.id then seen[f[3]] = true end end s.fx = {} end
	local n = 0 for _ in seen do n += 1 end check(q[2] .. " uses all three moves", n == 3 and (q[2] == "frost" or hid), n) end
end
if part == "11" then
local which = tonumber(require("@lune/process").args[2]) or 1 -- 1 to 6: each needs a Roblox of its own
-- Things that go wrong: slow saves, two servers, a script error, slow devices
local function gone(F, p) table.remove(F.players, table.find(F.players, p)) p.Parent = nil F.fire(F.place:GetService("Players").PlayerRemoving, p) end
local function rich(n, lock) return { ver = 2, level = 5, coins = n, lock = lock } end
if which == 1 then -- leaves and is back at once, while the last save is still being written
	local F, seen = world({ slow = 1.5, saved = { p1 = rich(100) } })
	F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 3) check("hello before the save is loaded still works", seen.profile and seen.profile.coins == 100)
	check("the save is marked as taken", F.saved.p1.lock and F.saved.p1.lock.job == "here")
	F.ask(F.me, "gift") run(F, 0.1) gone(F, F.me)
	F.me = F.addPlayer("One", 1) seen.profile = nil F.ask(F.me, "hello") run(F, 6) check("quick rejoin keeps the newest progress", seen.profile and seen.profile.coins == 200, seen.profile and seen.profile.coins)
	gone(F, F.me) run(F, 3) check("leaving lets go of the save", F.saved.p1.lock == nil and F.saved.p1.coins == 200) check("no errors", #F.errors == 0, #F.errors)
end
if which == 2 then -- the other server is still writing
	local F, seen = world({ saved = { p1 = rich(100, { job = "other", t = os.time() }) } })
	F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 4) check("waits for the other server", seen.profile == nil)
	F.saved.p1 = rich(777) run(F, 3) check("then loads what it wrote", seen.profile and seen.profile.coins == 777, seen.profile and seen.profile.coins)
	F.saved.p1 = rich(900, { job = "third", t = os.time() }) F.ask(F.me, "gift") gone(F, F.me) run(F, 2) check("never writes over a newer server", F.saved.p1.coins == 900 and F.saved.p1.lock.job == "third")
end
if which == 3 then -- that server crashed
	local F, seen = world({ saved = { p1 = rich(100, { job = "dead", t = os.time() }) } })
	F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 20) check("a crashed server does not lock you out", seen.profile and seen.profile.coins == 100)
end
if which == 4 then -- Roblox refuses the last save once
	local F, seen = world({ saved = { p1 = rich(100) } })
	F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 0.5) F.ask(F.me, "gift") F.savefail = true gone(F, F.me) run(F, 0.5) F.savefail = false run(F, 5) check("the last save is tried again", F.saved.p1.coins == 200, F.saved.p1.coins)
end
if which == 5 then -- someone still loading, and someone who left while saving
	local F, seen = world({ saved = { p1 = rich(0), p2 = rich(0) } })
	F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") local two = F.addPlayer("Two", 2) run(F, 0.5) F.ask(F.me, "play", 1) run(F, 4)
	F.ask(F.me, "leave") run(F, 1) check("a player who is still loading is not in the run", seen.over ~= nil)
	F.ask(two, "hello") run(F, 6) F.savefail = true gone(F, two) seen.over = nil F.ask(F.me, "play", 1) run(F, 1) F.ask(F.me, "leave") run(F, 1) check("a player who left does not hold up the next run", seen.over ~= nil)
end
if which == 6 then -- a script error in the middle of a run
	local F, seen = world({ saved = { p1 = rich(0) } })
	local Sim = F.server(F.place:GetService("ServerScriptService").Sim)
	F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 0.5) F.ask(F.me, "play", 1) run(F, 4) local old, n = Sim.step, 0
	Sim.step = function(...) n += 1 if n == 3 then error("test") end return old(...) end run(F, 2) check("one bad moment does not end the run", seen.lobby == nil and seen.n > 0) seen.lobby = nil
	local back = false F.place:GetService("ReplicatedStorage").Msg.OnClientEvent:Connect(function(w) if w == "lobby" then back = true end end)
	Sim.step = function() error("test") end run(F, 3) check("a broken run goes back to the menu", back) Sim.step = old seen.start = nil F.ask(F.me, "play", 1) run(F, 1) check("and you can play again", seen.start ~= nil)
end
end
if part == "12" then
-- All night, the world list, friends and the sound switch
local F, seen = world({ friends = true, board = { ["50"] = 300, ["51"] = 20 }, saved = { p1 = { ver = 2, level = 4, coins = 0 }, p2 = { ver = 2, level = 9, coins = 0 } } })
F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 0.5)
check("the list comes in order", #seen.top == 2 and seen.top[1].secs == 300 and seen.top[1].name == "Player50")
F.ask(F.me, "play", 0) run(F, 0.5) check("closed before level 5", seen.start == nil)
local two = F.addPlayer("Two", 2) F.ask(two, "hello") run(F, 0.5) check("friend counted", seen.profile.friends == 1, seen.profile.friends)
F.ask(F.me, "sound") run(F, 0.3) check("sound switched off", seen.profile.mute == true)
F.ask(two, "ask", 1) F.ask(F.me, "yes", 2) do local R = F.server(F.place:GetService("ServerScriptService").Sim) local old = R.new R.new = function(...) local q = old(...) q.hurtPlayer = function() end return q end end F.ask(two, "play", 0) run(F, 1) check("a friend's night takes you along", seen.start and seen.start.level == 0)
run(F, 31.5) F.ask(F.me, "leave") run(F, 5) check("the other one plays on", seen.over == nil) F.ask(two, "leave") run(F, 1)
check("paid for your own time", seen.over and seen.over.secs >= 29 and seen.over.secs <= 32 and seen.over.record, seen.over and seen.over.secs)
run(F, 1) check("on the world list", F.board["1"] == seen.over.secs and #seen.top >= 3, #seen.top) check("best is saved, friends are not", F.saved.p1.night == seen.over.secs and F.saved.p1.friends == nil and F.saved.p1.pals == nil and F.saved.p1.mute == true)
table.remove(F.players, table.find(F.players, two)) F.fire(F.place:GetService("Players").PlayerRemoving, two) run(F, 0.5) check("friend gone", seen.profile.friends == 0)
check("no errors", #F.errors == 0, #F.errors)
local RS = F.place:GetService("ReplicatedStorage") local D, Pr = F.server(RS.Shared.Data), F.server(RS.Shared.Progress) local Sim = F.server(F.place:GetService("ServerScriptService").Sim)
local s = Sim.new(0, 3) s:addPlayer(1, { start = "nail", hp = 1000 }, 0, 0) local tw, bosses, last, same = {}, 0, nil, false
for _ = 1, 20 * 60 * 9 do s.players[1].hp = s.players[1].max s:step(0.05) for _, f in s.fx do if f[1] == "twist" then same = same or f[2] == last last = f[2] tw[f[2]] = true end if f[1] == "boss" then bosses += 1 end end s.fx = {} s.players[1].out = {} for _, e in s.foes do if e == s.boss and s.t % 60 > 30 then s:hit(e, 1e9) end end end
local n = 0 for _ in tw do n += 1 end check("twists change every minute", n >= 4 and not same, n) check("a boss every second minute, and it goes on", bosses == 4 and not s.over, bosses) check("the shared level is untouched", D.LEVELS[0].alive == 34 and D.LEVELS[0].bossHp == nil)
local P = Pr.clean({ ver = 2, level = 6, rank = 901 }, 1e9) local r = Pr.finish(P, { level = 0, secs = 310, coins = 0, coinMult = 1, kills = 5 }, 1e9, F.env.Random.new(1)) check("goals pay a golden key once", P.gold == 2 and r.record) Pr.finish(P, { level = 0, secs = 310, coins = 0, coinMult = 1, kills = 5 }, 1e9, F.env.Random.new(1)) check("only once", P.gold == 2, P.gold)
end
if part == "13" then
-- Special moves and the album
local F, seen = world({ saved = { p1 = { ver = 2, level = 9, coins = 0, album = { walker = 49, foreman = 1 }, move = "pots" } } })
F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 0.5) local P = function() return seen.profile end
F.ask(F.me, "move", "pots") run(F, 0.2) check("a closed move cannot be chosen", P().move == "pots") F.ask(F.me, "play", 1) run(F, 0.5) check("and is not used", seen.me.move == "kick") F.ask(F.me, "leave") run(F, 7)
F.ask(F.me, "move", "soda") run(F, 0.2) check("choosing one", P().move == "soda")
F.ask(F.me, "stamp", "walker") run(F, 0.2) check("not full yet", P().stamps.walker == 0) F.ask(F.me, "stamp", "foreman") run(F, 0.2) check("boss stamp pays", P().stamps.foreman == 1 and P().bolts == 10, P().bolts) F.ask(F.me, "stamp", "foreman") F.ask(F.me, "stamp", "nobody") F.ask(F.me, "stamp", {}) F.ask(F.me, "move", {}) run(F, 0.2) check("once", P().bolts == 10)
F.ask(F.me, "play", 1) run(F, 20) F.ask(F.me, "kick") run(F, 0.3) check("soda in the run", seen.me.move == "soda" and seen.me.kick > 12, seen.me.kick) F.ask(F.me, "leave") run(F, 1)
check("the album fills up and is saved", P().album.walker > 49 and F.saved.p1.album.walker == P().album.walker, P().album.walker) F.ask(F.me, "stamp", "walker") run(F, 0.2) check("walker stamp pays", P().stamps.walker == 1) check("no errors", #F.errors == 0)
local RS = F.place:GetService("ReplicatedStorage") local D = F.server(RS.Shared.Data) local Sim = F.server(F.place:GetService("ServerScriptService").Sim)
local function fresh(m) local s = Sim.new(5, 5) s:addPlayer(1, { start = "nail", move = m }, 0, 0) s.t = 1 s.spawnT, s.eliteT, s.hordeT, s.crateT, s.vanT = 1e9, 1e9, 1e9, 1e9, 1e9 return s, s.players[1] end
local function put(s, k, x, z) local e = s:spawn(k, x, z) e.rise, e.hp, e.max = 0, 1e6, 1e6 return e end
local function go(s, t, each) for _ = 1, t * 20 do for _, p in s.players do p.hp = p.max p.cds.nail = 9 end if each then each() end s:step(0.05) end end
do local s, p = fresh("gnome") local e = put(s, "walker", 20, 0) go(s, 0.1) s:kick(1) go(s, 2, function() p.x, p.z = 0, 34 end) check("zombies walk to the gnome", math.sqrt(e.x ^ 2 + e.z ^ 2) < 8, e.x) local hp = e.hp go(s, 3.5) check("it goes off and is gone", e.hp < hp and #s.lures == 0) end
do local s, p = fresh("soda") local e, b = put(s, "walker", 12, 0), put(s, "foreman", 0, 15) go(s, 0.1) s:kick(1) local x = e.x go(s, 1) check("frozen stands still, bosses do not", e.x == x and e.ice and not b.ice) s:snapshot() check("the picture says frozen", e.a > 100 and e.a < 127, e.a) go(s, 4) check("it thaws", e.ice == nil and e.x ~= x) end
do local s, p = fresh("dash") local e = put(s, "walker", 14, 0) e.sp = 0 go(s, 0.5, function() p.x += 0.6 end) local x0 = p.x s:kick(1) local hp = p.hp go(s, 0.4, function() p.x += 3 end) check("the skateboard goes the way you walk and hits", math.abs(p.way - math.pi / 2) < 0.01 and e.hp < 1e6, p.way) end
do local s, p = fresh("pots") local l = {} for i = 1, 6 do l[i] = put(s, "walker", 10 + i, i) l[i].sp = 0 end go(s, 0.1) s:kick(1) go(s, 1.5) local n = 0 for _, e in l do if e.hp < 1e6 then n += 1 end end check("pots hit the crowd", n >= 5, n) s:removePlayer(1) end
do local s, p = fresh("pots") put(s, "walker", 10, 0) go(s, 0.1) s:kick(1) s:addPlayer(2, { start = "nail" }, 0, 0) s:removePlayer(1) go(s, 2) check("leaving under falling pots is fine", true) end
end
if part == "14" then
-- Buddies and street favours
local F, seen = world({ saved = { p1 = { ver = 2, level = 2, coins = 1000, favs = 14, buddy = "cat" } } })
F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 0.5) local P = function() return seen.profile end
check("a buddy you do not have is not with you", P().buddy == "") F.ask(F.me, "buddy", "cat") F.ask(F.me, "buddy", "raccoon") F.ask(F.me, "feed", "duck") F.ask(F.me, "buddy", {}) F.ask(F.me, "feed", {}) F.ask(F.me, "feed", "x") run(F, 0.3) check("closed ones stay closed", P().buddy == "" and P().coins == 1000)
F.ask(F.me, "buddy", "duck") run(F, 0.2) check("adopted", P().buddy == "duck" and P().buddies.duck == 1) F.ask(F.me, "feed", "duck") run(F, 0.2) check("fed", P().buddies.duck == 2 and P().coins == 850, P().coins)
local Rules, cur = F.server(F.place:GetService("ServerScriptService").Sim) local make = Rules.new Rules.new = function(...) cur = make(...) return cur end
F.ask(F.me, "play", 2) run(F, 4) cur.favT = 0 run(F, 0.3) check("a favour shows on screen", seen.me.fav and #seen.me.fav.text > 5) cur.fav.done = 1e9 run(F, 0.3) check("done", seen.me.fav == nil and cur.players[1].favs == 1) F.ask(F.me, "leave") run(F, 1) check("counted and saved", P().favs == 15 and F.saved.p1.favs == 15 and F.saved.p1.buddies.duck == 2) F.ask(F.me, "buddy", "raccoon") run(F, 0.2) check("raccoon moves in", P().buddy == "raccoon") check("no errors", #F.errors == 0)
local D = F.server(F.place:GetService("ReplicatedStorage").Shared.Data)
local function fresh(b, lv) local s = make(5, 5) s:addPlayer(1, { start = "nail", buddy = b, buddyLv = lv or 1 }, 0, 0) s.campStep = function() end s.t = 1 s.spawnT, s.eliteT, s.hordeT, s.crateT, s.vanT, s.favT = 1e9, 1e9, 1e9, 1e9, 1e9, 1e9 return s, s.players[1] end
local function put(s, k, x, z) local e = s:spawn(k, x, z) e.rise, e.hp, e.max, e.sp = 0, 1e6, 1e6, 0 return e end
local function go(s, t, each) for _ = 1, t * 20 do for _, p in s.players do p.cds.nail = 9 end if each then each() end s:step(0.05) end end
do local s, p = fresh("duck") go(s, 25) check("duck finds coins", p.coins >= 5 or #s.props > 1, p.coins) end
do local s, p = fresh("cat") local e = put(s, "walker", 14, 0) go(s, 5) check("cat scratches", e.hp < 1e6) end
do local s, p = fresh("hedgehog") local e = put(s, "walker", 6, 0) go(s, 6) check("hedgehog bumps", e.hp < 1e6) end
do local s, p = fresh("raccoon") p.hp = p.max * 0.5 go(s, 8) check("raccoon brings lunch", p.hp > p.max * 0.6 or #s.props > 1) end
do local s, p = fresh("tortoise") go(s, 5) p.safe = 0 local hp = p.hp s:hurtPlayer(p, 10) check("tortoise blocks one", p.hp == hp and not p.shell) p.hurt = 0 s:hurtPlayer(p, 10) check("not the next", p.hp < hp) end
for _, k in D.FAVOUR_ORDER do for _, win in { true, false } do
	local s, p = fresh() while true do for i = #s.props, 1, -1 do s.props[i] = nil end for _, e in s.foes do e.dead = true end s.fav, s.favT, s.lastFav = nil, 0, nil s:step(0.05) if s.fav.k == k then break end end
	local f = s.fav local n = 0 for _, o in s.props do if o.k == "parcel" then n += 1 end end if k == "parcels" then check("five parcels", n == 5, n) end
	go(s, 26, function() p.hp = p.max if win and s.fav == f then if k == "lamp" then p.x, p.z = f.x, f.z elseif k == "thief" then p.x, p.z = f.e.x, f.e.z f.e.hp = 1 s:hit(f.e, 5, p) elseif k == "clear" then local e = put(s, "walker", 40, 0) s:hit(e, 2e6, p) else for _, o in s.props do if o.k == "parcel" then p.x, p.z = o.x, o.z end end end else p.x, p.z = 0, 0 end end)
	local left = 0 for _, o in s.props do if o.k == "parcel" then left += 1 end end for _, e in s.foes do if e.thief and not e.dead then left += 1 end end
	if k ~= "parcels" or win then check(k .. (win and " done" or " missed"), s.fav == nil and p.favs == (win and 1 or 0) and left == 0, p.favs) else check("parcels are gone after", left == 0) end
end end
end
if part == "15" then
-- Weapon team-ups
local F, seen = world({ saved = {} })
local D = F.server(F.place:GetService("ReplicatedStorage").Shared.Data) local Sim = F.server(F.place:GetService("ServerScriptService").Sim)
local count = {} for _, T in D.TEAMS do count[T.a] = (count[T.a] or 0) + 1 count[T.b] = (count[T.b] or 0) + 1 end local fine = true for k in D.WEAPONS do fine = fine and count[k] == 2 end check("every weapon has two partners", fine)
check("no team below level 3", next(D.teams({ nail = 2, rocket = 5 })) == nil) check("hint before", D.teamHint({ nail = 1 }, { type = "weapon", k = "rocket", to = 1 }) ~= nil and not select(2, D.teamHint({ nail = 1 }, { type = "weapon", k = "rocket", to = 1 }))) check("hint when it happens", select(2, D.teamHint({ nail = 3, rocket = 2 }, { type = "weapon", k = "rocket", to = 3 })) == true) check("no hint once teamed", D.teamHint({ nail = 3, rocket = 3 }, { type = "weapon", k = "rocket", to = 4 }) == nil)
local function fresh(a, b, lv) local s = Sim.new(5, 5) s:addPlayer(1, { start = a }, 0, 0) s.t = 1 s.spawnT, s.eliteT, s.hordeT, s.crateT, s.vanT, s.favT = 1e9, 1e9, 1e9, 1e9, 1e9, 1e9 local p = s.players[1] p.inv[a] = lv or 3 s:give(p, { type = "weapon", k = b, n = lv or 3 }) return s, p end
local function field(s) for i = 1, 14 do local e = s:spawn("walker", math.sin(i) * (9 + i), math.cos(i) * (9 + i)) e.rise, e.hp, e.max, e.sp = 0, 1e7, 1e7, 0 end end
for _, T in D.TEAMS do
	local s, p = fresh(T.a, T.b) local told = 0 for _, m in p.out do if m[1] == "team" and m[2] == T.name then told += 1 end end s:give(p, { type = "weapon", k = T.a, n = 1 }) for _, m in p.out do if m[1] == "team" then told += 1 end end check(T.name .. " told once", told == 2 and p.team[T.k] ~= nil, told)
	local dealt, most, dancers = {}, 0, 0 for round = 1, 2 do dealt[round] = 0 for seed = 1, 6 do local s2, p2 = fresh(T.a, T.b) s2.rng = F.env.Random.new(seed) field(s2) if T.k == "lane" then for _, e in s2.foes do e.sp = 9 end end for _ = 1, 20 * 12 do p2.hp = p2.max if round == 2 then p2.team = {} end p2.xp, p2.pending = 0, 0 s2:step(0.05) most = math.max(most, #s2.props) end local sum = 0 for _, e in s2.foes do sum += 1e7 - e.hp end dealt[round] += sum for _, e in s2.foes do if round == 1 and e.dance > 0 then dancers += 1 end end end end
	check(T.name .. " helps", T.k == "disco" and dancers > 5 or dealt[1] > dealt[2] * 1.03, math.floor(dealt[1] / dealt[2] * 100)) check(T.name .. " stays light", most < 130, most)
end
-- the first run
F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 0.5) F.ask(F.me, "play", 1) run(F, 30) check("no favours on level 1", seen.me.fav == nil) check("no errors", #F.errors == 0)
end
if part == "16" then
-- The daily challenge and hats
local F, seen = world({ saved = { p1 = { ver = 2, level = 2, coins = 0 }, p2 = { ver = 2, level = 9, coins = 0, hat = "crown", kills = 5000, dailies = 6 } } })
F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 0.5) F.ask(F.me, "play", -1) run(F, 0.5) check("closed before level 3", seen.start == nil)
local two = F.addPlayer("Two", 2) F.me = two F.ask(two, "hello") run(F, 0.5) local P = function() return seen.profile end check("a hat you did not earn stays off", P().hat == "")
for _, bad_ in { "crown", "", "x", {}, 5 } do F.ask(two, "hat", bad_) end run(F, 0.5) check("and cannot be taken", P().hat == "" and next(P().hats) == nil)
F.ask(two, "hat", "pan") run(F, 0.3) check("on", P().hat == "pan" and two:GetAttribute("Hat") == "pan") F.ask(two, "hat", "pan") run(F, 0.3) check("off again, still yours", P().hat == "" and P().hats.pan == true and two:GetAttribute("Hat") == "")
local Rules, cur = F.server(F.place:GetService("ServerScriptService").Sim) local make = Rules.new Rules.new = function(...) cur = make(...) return cur end
local one = F.players[1] F.ask(two, "ask", 1) F.ask(one, "yes", 2) F.ask(two, "play", -1) run(F, 4) check("the challenge starts", seen.start and seen.start.level == -1 and seen.start.look >= 1 and cur.base == 9 and cur.twist ~= nil, cur and cur.twist) local one_ = cur.twist check("a friend plays along", cur.players[1] ~= nil)
cur.t = 51 run(F, 0.3) check("second twist", cur.twist ~= one_, cur.twist) local gold = P().gold cur.t = 99.9 for _, p in cur.players do p.hp = p.max end run(F, 1) check("won", seen.over and seen.over.won and seen.over.first == true) check("a golden key, once", P().dailies == 7 and P().gold == gold + 1, P().gold) check("no level is opened", P().level == 9)
run(F, 6) F.ask(two, "play", -1) run(F, 4) cur.t = 99.9 run(F, 1) check("the second win pays less", P().dailies == 7 and P().gold == gold + 1 and seen.over.first ~= true) run(F, 1) check("saved", F.saved.p2.dailies == 7 and F.saved.p2.hats.pan == true and F.saved.p1.dailies == 1) F.ask(two, "hat", "fish") run(F, 0.3) check("seven wins: the goldfish bowl", P().hat == "fish")
check("no errors", #F.errors == 0, #F.errors)
local D = F.server(F.place:GetService("ReplicatedStorage").Shared.Data) local fine, used = true, {} for day = 20000, 20200 do local a, b, look = D.daily(day) fine = fine and a ~= nil and b ~= nil and a ~= b and D.look(look) ~= nil used[a.k .. b.k] = true end local n = 0 for _ in used do n += 1 end check("every day has two different twists", fine) check("and there is variety", n > 25, n) check("the shared levels are untouched", D.LEVELS[9].mix.bomber ~= 5)
for day = 0, 6 do local s = Rules.new(-1, 1, 5, day) s:addPlayer(1, { start = "nail", hp = 1000 }, 0, 0) for _ = 1, 20 * 110 do s.players[1].hp = s.players[1].max s:step(0.05) end if not (s.over and s.won) then check("day " .. day .. " can be finished", false) end end check("all seven days end", true)
end
if part == "17" then
-- The night shift: trench coat, nurse, the last boss, the last street
local F = world() local Rules = F.server(F.place:GetService("ServerScriptService").Sim) local D = F.server(F.place:GetService("ReplicatedStorage").Shared.Data) local Pr = F.server(F.place:GetService("ReplicatedStorage").Shared.Progress)
local function fresh(lv) local s = Rules.new(lv, 7) s:addPlayer(1, { start = "nail", hp = 5000 }, 0, 0) s.director, s.campStep = function() end, function() end s.t = 5 return s, s.players[1] end
do local s, p = fresh(21) local e = s:spawn("trench", 20, 0) s:gridUp() s:kill(e, p) check("two small ones run out", #s.foes == 3 and s.foes[2].k == "runner" and s.foes[2].s < 0.8 and s.foes[3].x ~= s.foes[2].x) check("they count for the album", p.album.trench == 1) end
do local s, p = fresh(24) p.weapons_ = nil s.weapons = function() end local n = s:spawn("nurse", 30, 0) local w = s:spawn("walker", 34, 4) local ok_ = s:spawn("walker", 33, -4) w.hp = w.max * 0.3 n.act = 0 n.rise, w.rise, ok_.rise = 0, 0, 0 for _ = 1, 6 do s:step(0.05) end check("the nurse helps the hurt one", w.hp > w.max * 0.6, w.hp / w.max) check("nobody gets more than full", ok_.hp == ok_.max and w.hp <= w.max) local seen = 0 for _, f in s.fx do if f[1] == "heal" then seen += 1 end end check("you can see it", seen == 1, seen) end
do local s, p = fresh(40) s.weapons = function() end check("DJ Moan waits at level 40", s.L.boss == "dj" and D.LEVELS[20].boss == "ringmaster") s.met = true s.boss = s:spawn("dj", 25, 0) local seen, rec, floors = {}, 0, 0 for _ = 1, 20 * 40 do p.hp = p.max s:step(0.05) for _, o in s.props do if o.k == "record" then rec += 1 end end for _, f in s.fx do if f[1] == "act" and f[2] == s.boss.id then seen[f[3]] = true elseif f[1] == "floor" then floors += 1 end end s.fx = {} end check("all three moves", seen.scratch and seen.floor and seen.crowd) check("records fly", rec > 0) check("the floor lights up", floors >= 4, floors) check("not endless fans", #s.foes < 130, #s.foes) end
do -- the dance floor: standing still on one tile hurts on two of the four beats, changing tiles with the beat never does
	for _, dancer in { false, true } do local s, p = fresh(40) s.weapons = function() end local boss = s:spawn("dj", 60, 60) boss.sp = 0 boss.act = 1e9 s.boss = boss p.x, p.z = 6, 6 local hurt = 0 s.hurtPlayer = function() hurt += 1 end s:step(0.05) local acts = boss.T.moves boss.turn = 1 boss.act = 0 local last = nil
		for _ = 1, 20 * 5.5 do s:step(0.05) for _, f in s.fx do if f[1] == "floor" then last = f end end s.fx = {} if dancer and last then local bad_ = (0 + 0 + last[4]) % 2 == 0 p.x = bad_ and 18 or 6 p.z = 6 end end
		check(dancer and "dancing keeps you safe" or "standing still does not", dancer and hurt == 0 or not dancer and hurt == 2, hurt) end end
check("the last street", D.look(36).name == "Neon Row" and D.look(40).name == "Neon Row" and D.look(35).name ~= "Neon Row" and D.look(20).name == "Midnight Fair" and D.look(21).name == "Soggy Harbour" and D.look(60).name == "City Hall" and D.look(99) ~= nil and D.look(0) ~= nil)
check("nobody new before level 21", D.LEVELS[20].mix.trench == nil and D.LEVELS[21].mix.trench > 0 and D.LEVELS[21].mix.nurse == nil and D.LEVELS[24].mix.nurse > 0)
local P = Pr.clean({ ver = 2, level = 40, album = { dj = 1, trench = 12 } }, 0) check("headphones for beating the boss", Pr.ACT.hat(P, "phones") ~= nil and P.hat == "phones") check("detective hat not yet", Pr.ACT.hat(P, "detective") == nil) check("words", select(3, Pr.need(P, { "trench", 60 })) == "Trench coats cleared: 12 of 60")
end
if part == "18" then
-- Four more zombies, four more bosses, levels 41 to 60
local F = world() local Rules = F.server(F.place:GetService("ServerScriptService").Sim) local D = F.server(F.place:GetService("ReplicatedStorage").Shared.Data) local Pr = F.server(F.place:GetService("ReplicatedStorage").Shared.Progress)
local function fresh(lv) local s = Rules.new(lv, 7) s:addPlayer(1, { start = "nail", hp = 5000 }, 0, 0) s.director = function() end s.weapons = function() end s.t = 5 s.players[1].safe = 0 return s, s.players[1] end
local function count(s, what) local n = 0 for _, f in s.fx do if f[1] == what then n += 1 end end return n end
do local s, p = fresh(8) local e = s:spawn("gran", 30, 0) e.rise = 0 for _ = 1, 20 do s:step(0.05) end local slow = 30 - e.x e.hp = e.max * 0.5 local x = e.x for _ = 1, 20 do s:step(0.05) end check("a hurt gran runs", x - e.x > slow * 2 and count(s, "mad") == 1, `{slow} then {x - e.x}`) end
do local s, p = fresh(13) local e = s:spawn("cook", 20, 0) e.rise, e.act = 0, 0 local hp = p.hp s:step(0.05) check("the cook aims where you stand", count(s, "warn") == 1) for _ = 1, 30 do s:step(0.05) end check("a pie in the face", p.hp < hp) hp = p.hp e.act = 0 s:step(0.05) p.x = -12 for _ = 1, 30 do s:step(0.05) end check("walk away and it misses", p.hp == hp) end
do local s, p = fresh(16) local e = s:spawn("frog", 18, 0) e.rise, e.act = 0, 0 s:step(0.05) check("the frog jumps", e.air ~= nil) for _ = 1, 22 do s:step(0.05) end check("and lands on you", e.air == nil and count(s, "hop") == 1 and p.hp < p.max and math.abs(e.x) < 3, e.x) end
do local s, p = fresh(18) local e = s:spawn("sheet", 40, 0) e.rise, e.act = 0, 0 s:step(0.05) local hp = e.hp s:gridUp() s:hit(e, 5, p) check("nothing hits a see-through sheet", e.under and e.hp == hp) for _ = 1, 36 do s:step(0.05) end s:hit(e, 5, p) check("until it is back", not e.under and e.hp < hp) end
for _, k in { "captain", "queen", "professor", "mayor" } do local s, p = fresh(30) s.boss = s:spawn(k, 25, 0) local seen, props = {}, 0 for _ = 1, 20 * 30 do p.hp = p.max s:step(0.05) props = math.max(props, #s.props) for _, f in s.fx do if f[1] == "act" and f[2] == s.boss.id then seen[f[3]] = true end end s.fx = {} end local all = true for _, m in s.boss.T.moves do all = all and seen[m] end check(k .. ": every move", all and props < 70 and #s.foes < 130, props) end
do -- the green circle, and the dry lane
	for _, clever in { false, true } do local s, p = fresh(60) local b = s:spawn("mayor", 60, 60) b.sp, b.act, b.rise, s.boss = 0, 0, 0, b local hurt = 0 s.hurtPlayer = function() hurt += 1 end s:step(0.05) for _, f in s.fx do if f[1] == "decree" and clever then p.x, p.z = f[2], f[3] end end for _ = 1, 42 do s:step(0.05) end check(clever and "the circle is safe" or "outside it is not", hurt == (clever and 0 or 1), hurt) end end
do local s, p = fresh(45) s.L = table.clone(s.L) s.L.boss, s.L.duo = "foreman", "tyreking" s.director = nil s.t = 100 s.spawnT, s.eliteT, s.hordeT, s.crateT, s.vanT, s.favT = 1e9, 1e9, 1e9, 1e9, 1e9, 1e9 s:step(0.05) check("two bosses at once", s.boss and s.pal and s.boss.k == "foreman" and s.pal.k == "tyreking") local _, text = s:progress() check("both names", text == "The Foreman and Tyre King", text) local one_, other = s.boss, s.pal s:kill(one_, p) check("one down is not a win", not s.over and s.boss == other and s.pal == nil) check("the bar shows half", s:progress() <= 0.5) s:kill(other, p) check("both down is", s.over and s.won) end
do local s, p = fresh(45) s.L = table.clone(s.L) s.L.boss, s.L.duo = "foreman", "tyreking" s.director = nil s.t = 100 s:step(0.05) local other = s.pal s:kill(other, p) check("the other order works too", not s.over and s.boss and s.pal == nil) s:kill(s.boss, p) check("and wins", s.won) end
check("sixty levels", #D.LEVELS == 60 and D.LEVELS[60].boss == "mayor" and D.LEVELS[60].duo == nil and D.LEVELS[25].boss == "captain" and D.goalText(50) == "Beat Auntie Purl", D.goalText(50))
local ok_ = true for i, L in D.LEVELS do for k in L.mix or {} do ok_ = ok_ and D.FOES[k] ~= nil and D.KIND_ID[k] ~= nil end if i > 0 then ok_ = ok_ and D.look(i) ~= nil and #D.goalText(i) > 5 end end for _, T in D.FOES do for _, m in T.moves or {} do ok_ = ok_ and type(m) == "string" end end check("every level is complete", ok_)
check("who finished level 40 goes on", Pr.clean({ ver = 2, level = 40, beaten = 40 }, 0).level == 41) check("who did not, does not", Pr.clean({ ver = 2, level = 40, beaten = 39 }, 0).level == 40) check("and 60 is the end", Pr.clean({ ver = 2, level = 60, beaten = 60 }, 0).level == 60)
local P = Pr.clean({ ver = 2, level = 60, album = { mayor = 1 } }, 0) check("the golden hat", Pr.ACT.hat(P, "mayor") ~= nil)
end
if part == "19" then
-- The weapons you earn: hose, trampoline, kite, vacuum cleaner
local F = world() local Rules = F.server(F.place:GetService("ServerScriptService").Sim) local D = F.server(F.place:GetService("ReplicatedStorage").Shared.Data) local Pr = F.server(F.place:GetService("ReplicatedStorage").Shared.Progress)
local function fresh(k, lv, path) local s = Rules.new(5, 7) s:addPlayer(1, { start = k, startLevel = lv or 1, hp = 5000 }, 0, 0) s.director = function() end s.t = 5 local p = s.players[1] p.safe = 0 p.evo[k] = path p.bagWait = 1e9 return s, p end
local function count(s, what) local n = 0 for _, f in s.fx do if f[1] == what then n += 1 end end return n end
local function put(s, x, z, k) local e = s:spawn(k or "walker", x, z) e.rise, e.hp, e.max, e.sp = 0, 1e6, 1e6, 0 return e end
local function go(s, secs) for _ = 1, secs * 20 do s:step(0.05) end end
do local s = fresh("hose") local a, b, c = put(s, 8, 0), put(s, 11, 0.5), put(s, 0, 13.4) go(s, 0.7) check("the hose hits a line, not the side", a.hp < 1e6 and b.hp < 1e6 and c.hp == 1e6 and count(s, "water") > 0, `{a.hp} {b.hp} {c.hp} {count(s, "water")}`) check("and pushes and wets it", a.x > 8.4 and a.wet ~= nil and c.wet == nil, a.x) end
do local s, p = fresh("tramp") local a = put(s, 10, 0) a.sp = 9 local mate = put(s, 21, 0) local flew = false for _ = 1, 60 do s:step(0.05) flew = flew or a.air ~= nil end check("the trampoline throws", flew and count(s, "hop") >= 1) check("a thrown zombie never hurts you", count(s, "warn") == 0) check("landing hurts", a.hp < 1e6) local boss = s:spawn("foreman", 5, 0) s:fling(boss, 0, 0, s:bounce(p, s:weapon(p, "tramp"))) check("bosses stay on the ground", boss.air == nil) end
do local s, p = fresh("tramp", 5, 2) local a = put(s, 10, 0) s:gridUp() s:fling(a, 14, 0, s:bounce(p, s:weapon(p, "tramp"))) s.weapons = function() end go(s, 3) check("popcorn bounces three times", count(s, "hop") == 3, count(s, "hop")) end
do local s = fresh("kite") local list = {} for i = 1, 8 do list[i] = put(s, 4 + i * 5, 0) end s:step(0.05) for _ = 1, 40 do if count(s, "chain") == 0 then s:step(0.05) end end local n = 0 for _, e in list do if e.hp < 1e6 then n += 1 end end check("lightning jumps four times", n == 4 and count(s, "chain") == 1, n) end
do local s, p = fresh("vacuum") local list = {} for i = 1, 10 do list[i] = put(s, 14 + math.sin(i) * 4, math.cos(i) * 4) end go(s, 3.2) local wide = 0 for _, e in list do for _, q in list do wide = math.max(wide, math.abs(e.x - q.x)) end end check("the vacuum makes a heap", wide < 8, wide) go(s, 1.2) check("the bag bursts", count(s, "puff") == 1) end
do local s, p = fresh("hose") local ok_ = true for lv = 1, 20 do p.own.level = lv for _ = 1, 3 do for _, o in s:options(p, p.inv, p.items) do ok_ = ok_ and (o.type ~= "weapon" or o.k == "hose" or not D.WEAPONS[o.k].at or lv >= D.WEAPONS[o.k].at) end end end check("locked weapons are never in a bag", ok_) p.own.level = 17 local seen_ = {} for _, o in s:options(p, p.inv, p.items) do seen_[o.k] = true end check("open ones are", seen_.kite and seen_.tramp and seen_.vacuum) end
do local P = Pr.clean({ ver = 2, level = 1, wood = 0 }, 0) local ok_ = true local r = F.env.Random.new(3) for _ = 1, 300 do P.gear, P.wood = {}, 1 Pr.ACT.open(P, "wood", 0, r) for _, g in P.gear do ok_ = ok_ and not (D.WEAPONS[g.k] and D.WEAPONS[g.k].at) end end check("crates hold nothing locked", ok_) check("your level goes along", Pr.power(P).level == 1) end
local n = 0 for _, k in D.WEAPON_ORDER do n += 1 check(k .. " is complete", D.WEAPONS[k] and #D.WEAPONS[k].text == 5 and #D.WEAPONS[k].evo == 2 and Pr.GEAR[k] ~= nil) end local m = 0 for _ in D.WEAPONS do m += 1 end check("all weapons are on the page", n == m)
end
if part == "20" then
-- Jobs, rules, elites with a trick, angry bosses
local F = world() local Rules = F.server(F.place:GetService("ServerScriptService").Sim) local D = F.server(F.place:GetService("ReplicatedStorage").Shared.Data) local M = F.server(F.place:GetService("ReplicatedStorage").Shared.Models)
local function fresh(lv, quiet) local s = Rules.new(lv, 7) s:addPlayer(1, { start = "nail", hp = 5000 }, 0, 0) s.weapons = function() end s.t = 5 s.favT, s.vanT, s.eliteT, s.hordeT, s.crateT = 1e9, 1e9, 1e9, 1e9, 1e9 if quiet then s.spawnT = 1e9 end local p = s.players[1] p.safe = 0 p.bagWait = 1e9 return s, p end
local function count(s, what) local n = 0 for _, f in s.fx do if f[1] == what then n += 1 end end return n end
local function go(s, secs, each) for _ = 1, secs * 20 do if each then each() end s:step(0.05) end end
local names, jobs, ok_ = {}, {}, true for lv, L in ipairs(D.LEVELS) do ok_ = ok_ and type(L.name) == "string" and #L.name < 20 and not names[L.name] and L.goal ~= nil and (L.goal == "boss") == (lv % 5 == 0) and (L.goal == "boss") == (L.boss ~= nil) and (L.goal == "boss" or L.need > 0) and (L.twist == nil or D.twist(L.twist) ~= nil) names[L.name] = true jobs[L.goal] = (jobs[L.goal] or 0) + 1 end check("every level has its own name and a job", ok_) check("seven kinds of job", jobs.survive >= 6 and jobs.kills >= 6 and jobs.hunt >= 6 and jobs.light >= 6 and jobs.push >= 6 and jobs.guard >= 6 and jobs.boss == 12, `{jobs.survive} {jobs.kills} {jobs.hunt} {jobs.light} {jobs.push} {jobs.guard}`)
local same = true for lv = 6, 60 do same = same and D.LEVELS[lv].goal ~= D.LEVELS[lv - 1].goal end check("never the same job twice in a row", same)
do local s, p = fresh(3, true) go(s, 1) check("a lantern to light", s.job and s.job.k == "lantern" and s:aim() ~= nil) go(s, 3) check("not from far away", s.done == 0 and s.job.on == 0) go(s, 60, function() if s.job then p.x, p.z = s.job.x, s.job.z end end) check("three lanterns win the level", s.over and s.won and s.done == 3 and count(s, "lit") == 3, s.done) end
do local s, p = fresh(9, true) go(s, 0.2) local z = s.job.z p.x, p.z = 60, 60 go(s, 2) check("the van waits for you", s.job.z == z and s.job.a == 0) go(s, 70, function() p.x, p.z = 8, s.job.z end) check("and gets there with you", s.over and s.won and math.abs(s.job.z + z) < 1, s.done) end
do local s, p = fresh(7, true) p.x, p.z = 70, 70 go(s, 0.2) for i = 1, 24 do s:spawn("walker", math.sin(i) * 9, math.cos(i) * 9).rise = 0 end go(s, 10) local hp = s.job.hp check("they bite the stand", hp < s.job.max * 0.85 and hp > s.job.max * 0.5, hp / s.job.max) go(s, 55) check("nobody there: it breaks", s.over and not s.won) end
do local s = fresh(7, true) s.campStep = function() end go(s, 75) check("kept safe: won", s.over and s.won) end
do local s = fresh(6) go(s, 3) local e = s.foes[1] check("small fry", s.twist == "tiny" and e.s < 0.8 and e.punch < 1) check("the shared level stays as it was", D.LEVELS[19].mix.bomber < 1 and Rules.new(19, 1).L.mix ~= D.LEVELS[19].mix) end
for _, k in D.TRAIT_ORDER do local s, p = fresh(12, true) local e repeat s.lastTrait = nil if e then e.dead = true end e = s:elite(9, 0) until e.trait == k e.rise = 0 e.trick = 0.1 e.max, e.hp = 1e6, 1e6 if e.bub then e.bub = 40 end s.fx = {} local n = #s.foes s:gridUp()
	if k == "bubble" then s:hit(e, 30, p) local kept = e.hp == 1e6 s:hit(e, 30, p) s:hit(e, 30, p) check("the bubble takes the first hits", kept and e.bub == nil and e.hp < 1e6 and count(s, "bubble") == 1)
	elseif k == "split" then s:kill(e, p) check("a splitter falls into four", #s.foes == n + 4)
	else local hp = p.hp local dash = false go(s, 2.5, function() p.x, p.z = e.x + 7.5, e.z if (e.charge or 0) > 0 then dash = true end end) if k == "stomp" then check("a stomper hurts", count(s, "slam") >= 1 and p.hp < hp) elseif k == "caller" then check("the loudmouth calls five", #s.foes >= n + 5) else check("the bull charges", dash and count(s, "warn") >= 1) end end end
do local s = fresh(5, true) s.met = true local e = s:spawn("foreman", 15, 0) s.boss = e e.rise = 0 e.act = 1e9 go(s, 0.5) check("calm at first", not e.angry) e.hp = e.max * 0.49 go(s, 1.6) check("angry half way", e.angry and count(s, "rage") == 1 and #s.foes >= 9, #s.foes) go(s, 2) check("only once", count(s, "rage") == 1) end
do local s, p = fresh(20, true) local seen_ = {} for _ = 1, 40 do s:horde() seen_[s.lastShape] = true for _, e in s.foes do if not (math.abs(e.x) <= D.HALF + 1 and math.abs(e.z) <= D.HALF + 1) then ok_ = false end end s.foes = {} end local n = 0 for _ in seen_ do n += 1 end check("crowds come in five shapes, all inside", n == 5 and ok_, n) end
ok_ = true for _, C in D.CLOTHES do ok_ = ok_ and #C == #D.LOOKS for _, l in C do for _, k in l do ok_ = ok_ and M.list[k] ~= nil end end end check("clothes for every street", ok_)
end
if part == "21" then
-- Nine street plans and what happens on them
local F = world() local Rules = F.server(F.place:GetService("ServerScriptService").Sim) local Sh = F.place:GetService("ReplicatedStorage").Shared local D, M, St = F.server(Sh.Data), F.server(Sh.Models), F.server(Sh.Street)
local function d(ax, az, bx, bz) return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2) end
check("a plan for every look", #D.MAPS == #D.LOOKS)
local wrong = {}
for n, Q in D.MAPS do
	local all_ = {} local function add(what, list) table.insert(all_, { n = n .. " " .. what, b = list }) end
	local function long(x, z, a, r) local o = {} for q = -1, 1 do table.insert(o, { x + math.sin(a) * q * 3.8, z + math.cos(a) * q * 3.8, r }) end return o end
	for i, c in Q.cars do add("car" .. i, long(c.x, c.z, c.a, 3.4)) if c.x > 20 and math.abs(c.z) < 20 and Q.shut.e or c.x < -20 and math.abs(c.z) < 20 and Q.shut.w then table.insert(wrong, n .. " car on a walking street") end end
	for i, t in Q.trees do add("tree" .. i, { { t[1], t[2], 1.6 } }) end for i, q in Q.pots do add("pot" .. i, { { q[1], q[2], 2.6 } }) end for i, q in Q.benches do add("bench" .. i, { { q[1], q[2], 2 } }) end for i, q in D.LAMPS do add("lamp" .. i, { { q[1], q[2], 0.5 } }) end
	for i, q in Q.shops do add("shop" .. i, { { q[1] - 7, q[2] - 1, 11 }, { q[1], q[2] - 1, 11 }, { q[1] + 7, q[2] - 1, 11 } }) end
	for i, q in Q.things do local r = D.SIZE[q[1]] add(q[1] .. i, (q[1] == "boat" or q[1] == "container") and long(q[2], q[3], q[4], r) or { { q[2], q[3], r } }) if not M.list[q[1]] then table.insert(wrong, "no simple " .. q[1]) end end
	for i, a in all_ do
		for _, b in a.b do if math.abs(b[1]) - b[3] < 8 and math.abs(b[2]) < 90 then table.insert(wrong, a.n .. " blocks the road") end if d(b[1], b[2], 0, 0) < b[3] + 20 then table.insert(wrong, a.n .. " in the middle") end if math.max(math.abs(b[1]), math.abs(b[2])) + b[3] > D.HALF + 2 then table.insert(wrong, a.n .. " outside") end end
		for j = i + 1, #all_ do for _, b in a.b do for _, c in all_[j].b do if d(b[1], b[2], c[1], c[2]) < b[3] + c[3] + 0.4 then table.insert(wrong, a.n .. " touches " .. all_[j].n) end end end end
	end
	if #Q.cars > #D.CARS or #Q.trees > #D.TREES or #Q.shops > #D.SHOPS or #Q.pots > #D.POTS or #Q.benches > #D.BENCHES or #Q.shops < 2 then table.insert(wrong, n .. " has too much") end
end
check("nothing overlaps, roads and the middle are free", #wrong == 0, table.concat(wrong, ", "):sub(1, 300))
local function fresh(lv) local s = Rules.new(lv, 5) s:addPlayer(1, { start = "nail", hp = 5000 }, 0, 0) s.weapons = function() end s.t = 5 s.spawnT, s.favT, s.vanT, s.eliteT, s.hordeT, s.crateT, s.surpriseT = 1e9, 1e9, 1e9, 1e9, 1e9, 1e9, 1e9 local p = s.players[1] p.safe = 0 p.bagWait = 1e9 return s, p end
local ONE = { pipes = 3, wave = 8, snow = 13, fireworks = 18, crane = 23, blossom = 28, lightning = 33, surge = 38, money = 58 }
for k, lv in ONE do
	local s, p = fresh(lv) local f = {} for i = 1, 60 do local e = s:spawn("walker", math.sin(i * 2.4) * (4 + i * 0.35), math.cos(i * 2.4) * (4 + i * 0.35)) e.rise = 0 e.hp, e.max = 1e5, 1e5 table.insert(f, e) end
	p.hp = p.max * 0.5 local hp, coins = p.hp, 0 s.surpriseT = 0.1
	local iced, danced, healed = false, false, false for _ = 1, 170 do s:step(0.05) for _, e in f do iced = iced or e.ice ~= nil danced = danced or e.dance > 1 end if k == "blossom" then for _, q in s.fx do if q[1] == "petals" then p.x, p.z = q[2], q[3] end end end p.hurt = k == "blossom" and 9 or p.hurt healed = healed or p.hp > hp end
	for _, o in s.props do if o.k == "coin" then coins += 1 end end
	local hit = 0 for _, e in f do if e.hp < 1e5 then hit += 1 end end
	check("surprise: " .. k, s.map.surprise == k and (k == "snow" and iced or k == "blossom" and healed or k == "money" and coins + p.gold > 5 or hit >= 3) and (k ~= "surge" or danced), hit)
end
do local s = fresh(1) check("the first two levels stay simple", Rules.new(1, 1).surpriseT > 1e8 and Rules.new(2, 1).surpriseT > 1e8 and Rules.new(3, 1).surpriseT < 60 and Rules.new(0, 1).surpriseT < 60) end
do local s, p = fresh(8) p.x, p.z = 50, 3 local ok_ = true for _ = 1, 20 do s.fx = {} s:callVan() ok_ = ok_ and math.abs(s.fx[1][2]) < 6 end check("the van keeps off walking streets", ok_) end
do -- the part version moves along, and back
	local root = F.place:GetService("Workspace"):FindFirstChild("Street") local car for _, g in root:GetChildren() do if g.Name == "Car" and g:GetAttribute("i") == 1 then car = g:GetChildren()[1] end end
	local was = car.CFrame.Position St.arrange(root, D, M, 9) local there = car.CFrame.Position local n = #root.Things:GetChildren() St.arrange(root, D, M, 1) local back = car.CFrame.Position
	check("cars move to the plan and back", math.abs(there.Z - was.Z - 36) < 1.5 and (back - was).Magnitude < 0.01 and n >= 4 and #root.Things:GetChildren() == 0, there.Z - was.Z)
end
F.close() check("no script errors", #F.errors == 0, #F.errors)
elseif part == "23" then
-- Teams: strangers never share a game, teams do, and many games run side by side
local many = {} for i = 1, 6 do many["p" .. i] = { ver = 2, level = i == 2 and 30 or 1, coins = 0 } end
local F = world({ saved = many })
local got = {}
F.heard = function(p, what, a) if type(what) == "string" then got[p.UserId] = got[p.UserId] or {} got[p.UserId][what] = a end end
local sims, Rules = {}, F.server(F.place:GetService("ServerScriptService").Sim) local make = Rules.new Rules.new = function(...) local s = make(...) table.insert(sims, s) return s end
local p = {} for i = 1, 6 do p[i] = F.addPlayer("P" .. i, i) F.ask(p[i], "hello") end F.me = p[1] run(F, 1)
check("everyone starts alone", #got[1].crew.crew == 1 and #got[1].crew.others == 5, #got[1].crew.others)
F.ask(p[1], "play", 1) run(F, 1) F.ask(p[2], "play", 12) run(F, 1)
check("two games at once", #sims == 2 and sims[1].players[1] and not sims[1].players[2] and sims[2].players[2] and not sims[2].players[1])
check("each on its own street", sims[1].map ~= sims[2].map)
check("others stay in the menu", got[3].start == nil and got[3].fx == nil and got[3].me == nil)
check("news stays inside the game", got[1].start.level == 1 and got[2].start.level == 12)
F.root(p[2]).CFrame = roblox.CFrame.new(50, 3, 50) run(F, 0.2) check("moving counts in your own game", math.abs(sims[2].players[2].x - 50) < 1)
-- a team of three starts together
F.ask(p[3], "ask", 4) F.ask(p[3], "ask", 5) check("invite arrives", got[4].invited and got[4].invited.id == 3)
F.ask(p[4], "yes", 3) F.ask(p[5], "yes", 3) F.ask(p[6], "yes", 3) run(F, 1)
check("team of three", #got[3].crew.crew == 3 and #got[6].crew.crew == 1 and got[4].crew.lead == 3)
F.ask(p[4], "play", 1) run(F, 0.5) check("only the leader starts", #sims == 2 and got[3].toast ~= nil)
F.ask(p[3], "play", 1) run(F, 1) local T = sims[3] check("the team plays together", T and T.players[3] and T.players[4] and T.players[5] and not T.players[6])
-- one leaves the team in the middle of it
F.ask(p[5], "part") run(F, 1) check("leaving a team in a run", T.players[5] == nil and T.players[3] ~= nil and #got[3].crew.crew == 2 and got[5].lobby == nil)
-- the leader quits the game: the next one leads, and the run goes on
table.remove(F.players, 3) F.fire(F.place:GetService("Players").PlayerRemoving, p[3]) run(F, 1)
check("a new leader", got[4].crew.lead == 4 and T.players[4] ~= nil and not T.over)
-- one broken game does not touch the others
local at = sims[2].t T.step = function() error("test") end run(F, 1.5) check("a broken game ends alone", sims[2].t > at + 1 and #F.errors > 5) F.ask(p[4], "play", 1) run(F, 1) check("and they can play again", #sims == 4) for i = #F.errors, 1, -1 do F.errors[i] = nil end
-- a guest far above their level
F.ask(p[2], "leave") run(F, 1) F.ask(p[2], "stay") run(F, 8) F.ask(p[2], "ask", 6) F.ask(p[6], "yes", 2) run(F, 1) F.ask(p[2], "play", 30) run(F, 1)
local B = sims[#sims] check("beginner with a strong friend", B.level == 30 and B.players[6] ~= nil) B.won, B.over = true, true run(F, 1)
check("a guest is paid but not pushed ahead", got[6].over.guest and got[6].profile.level == 1 and got[6].profile.beaten == 0 and got[6].over.got[1].n < got[2].over.got[1].n, got[6].over.got[1].n)
check("first team win of the day", got[6].over.team == true and got[2].over.team == true)
check("the leader moved on", got[2].profile.level == 31)
-- looking for a team
F.ask(p[1], "leave") F.ask(p[1], "stay") run(F, 8) F.ask(p[1], "look") F.ask(p[5], "look") run(F, 1) check("two who look find each other", #got[1].crew.crew == 2 and got[1].crew.looking == nil)
-- lost a few times in a row
for i = 1, 3 do F.ask(p[got[1].crew.lead], "play", 1) run(F, 1) local s = sims[#sims] s.over, s.won = true, false run(F, 8) end F.ask(p[got[1].crew.lead], "play", 1) run(F, 1)
check("neighbours lend a hand", got[1].start.help == 2 and got[1].start.level == 1, got[1].start.help)
for _, j in { { "ask", 0 / 0 }, { "ask", {} }, { "ask", 99 }, { "yes", {} }, { "yes", 1 }, { "no", "x" }, { "part" }, { "look", {} }, { "ask", 1 } } do F.ask(p[1], j[1], j[2]) run(F, 0.1) end
F.close() check("no script errors", #F.errors == 0, #F.errors)
end
if part == "22" then
-- Reasons to come back: encores, the weekly event, mastery and titles
local WEEK, NOW = 7 * 86400, 2900 * 7 * 86400 - 3 * 86400 + 3600 -- an hour into a week
local all = {} for i = 1, 60 do all[i] = 2 end
local F, seen = world({ saved = { p1 = { ver = 2, level = 60, beaten = 60, coins = 50, stars = all }, p2 = { level = 3, coins = 100, shop = { atk = 1 } } } })
local Sh = F.place:GetService("ReplicatedStorage").Shared local D, Pr, Ex = F.server(Sh.Data), F.server(Sh.Progress), F.server(Sh.Extra) local Rules = F.server(F.place:GetService("ServerScriptService").Sim)
local rng = F.env.Random.new(3) local ACT = Pr.ACT
local function amount(got, k) for _, e in got do if e.k == k then return e.n end end return 0 end
local function run_(o) local r = { level = 1, won = true, done = 1, coins = 0, coinMult = 1, kills = 0, hp = 1, secs = 60 } for k, v in o do r[k] = v end return r end
local function near(a, b) local function same(x, y) if type(x) ~= "table" or type(y) ~= "table" then return x == y end for k, v in x do if not same(v, y[k]) then return false end end for k in y do if x[k] == nil then return false end end return true end return same(a, b) end
-- saves
do
	local P = Pr.clean({ ver = 2, level = 12, beaten = 11, coins = 7, kills = 900 }, NOW) check("an old save loads", P.coins == 7 and P.level == 12 and #P.enc == Ex.ENCORES and P.enc[1] == 0 and P.event == 0 and P.masters == 0 and P.title == "")
	local first = Pr.clean(nil, NOW) check("a new player too", first.level == 1 and first.event == 0 and #first.eventGot == #Ex.TRACK)
	local Q = Pr.clean({ ver = 2, level = 60, beaten = 60, enc = { 60, 60, 60, 60, 60 }, title = "enc5", event = 30, week = 2900, eventGot = { true }, weeks = 4, evoWins = { nail = 3 }, elites = { stomp = 9 }, mastery = { kills = true }, titles = { gran = true } }, NOW) check("new things are remembered", Q.encores == 5 and Q.title == "enc5" and Q.event == 30 and Q.eventGot[1] and not Q.eventGot[2] and Q.weeks == 4 and Q.evoWins.nail == 3 and Q.elites.stomp == 9 and Q.masters == 1 and Q.titles.gran) check("loading twice changes nothing", near(Pr.clean(Q, NOW), Q))
	local B = Pr.clean({ ver = 2, level = 20, beaten = 19, enc = { 60, 60, 99 }, title = "enc5", titles = { enc5 = true, legend = true, nope = true }, event = 0 / 0, week = 1e9, eventGot = "x", evoWins = { nail = {} }, elites = 5, mastery = { nope = true }, weeks = -4 }, NOW) check("a broken save is put right", B.enc[1] == 0 and B.enc[3] == 0 and B.encores == 0 and B.title == "" and next(B.titles) == nil and B.event == 0 and B.week <= 2901 and B.evoWins.nail == 0 and B.masters == 0 and B.weeks == 0)
	local C = Pr.clean({ ver = 2, level = 60, beaten = 60, enc = { 30, 60, 60 } }, NOW) check("no encore without the one before", C.enc[1] == 30 and C.enc[2] == 0 and C.enc[3] == 0)
end
-- encores
do
	local P = Pr.clean({ ver = 2, level = 60, beaten = 59 }, NOW) check("closed until the end", not Ex.encoreOpen(P, 1) and not Ex.mayPlay(P, 1001))
	Pr.finish(P, run_({ level = 60 }), NOW, rng) check("open when level 60 is beaten", Ex.mayPlay(P, 1001) and not Ex.mayPlay(P, 1002) and not Ex.mayPlay(P, 2001))
	local yes = false for _, c in { 0, -1, 1, 60, 1000, 1061, 1000.5, 6001, 7001, 1e7, 1 / 0, -1001, 0 / 0, "1001", {}, true } do yes = yes or Ex.mayPlay(P, c) end check("only real encore levels", not yes and not Ex.mayPlay(P, nil))
	local lv, n = Ex.split(Ex.join(7, 3)) check("one number for both", lv == 7 and n == 3 and Ex.join(7, 0) == 7 and select(2, Ex.split(-1)) == 0 and Ex.split(0) == 0)
	local stars, level = table.clone(P.stars), P.level
	local a = Pr.finish(P, run_({ level = 1, encore = 1 }), NOW, rng) local ac = amount(a.got, "coins") local b = Pr.finish(P, run_({ level = 1, encore = 1 }), NOW, rng) check("the first win pays more, and a key", P.enc[1] == 1 and a.opened and not b.opened and amount(a.got, "wood") == 1 and ac > amount(b.got, "coins"), `{ac}, then {amount(b.got, "coins")}`)
	check("the story is left alone", near(P.stars, stars) and P.level == level and P.beaten == 60)
	local more = true for q = 1, 60 do for e = 1, 5 do local c = Ex.encorePay(q, e) more = more and c > D.pay(q) and c <= D.pay(q) * 2 end end check("every win pays more than the plain level, at most double", more)
	Pr.finish(P, run_({ level = 9, encore = 1 }), NOW, rng) check("no jumping ahead", P.enc[1] == 1) Pr.finish(P, run_({ level = 2, encore = 1, won = false, done = 0.5 }), NOW, rng) check("losing opens nothing", P.enc[1] == 1)
	P.enc[1] = 59 local gold = P.gold local l = Pr.finish(P, run_({ level = 60, encore = 1 }), NOW, rng) check("the end of an encore: keys, a title, the next one", P.encores == 1 and P.titles.enc1 and Ex.mayPlay(P, 2001) and l.opened and P.gold >= gold + 4) check("and a hat only for that", ACT.hat(P, "stars") ~= nil and ACT.hat(P, "disco") == nil)
	Pr.finish(P, run_({ level = 60, encore = 1 }), NOW, rng) check("once", P.encores == 1 and P.enc[1] == 60)
	local G = Pr.clean({ ver = 2, level = 5, beaten = 4 }, NOW) local g = Pr.finish(G, run_({ level = 10, encore = 1 }), NOW, rng) check("a friend who comes along gets the plain level's pay", amount(g.got, "coins") <= D.pay(10) + 400 and G.enc[1] == 0 and G.level == 5 and G.beaten == 4, amount(g.got, "coins"))
	local ok_, twist, solid = true, true, true
	for e = 1, 5 do for q, L in ipairs(D.LEVELS) do
		local E, was = Ex.encore(q, e), e > 1 and Ex.encore(q, e - 1) or { L = L } ok_ = ok_ and E.L.hp > was.L.hp and E.L.dmg > was.L.dmg and E.L.alive >= was.L.alive and E.L.alive <= 100 and E.L.goal == L.goal and E.L.need == L.need and (not L.bossHp or E.L.bossHp > was.L.bossHp)
		twist = twist and (L.twist == nil) == (E.L.extra == nil) and E.L.twist ~= nil and E.L.twist ~= E.L.extra and D.twist(E.L.extra or E.L.twist) == Ex.rule(q, e) solid = solid and E.L.mix ~= L.mix
	end end
	check("tougher every time, the same job", ok_) check("one more twist on each level", twist) check("the plain levels do not change", solid and D.LEVELS[1].hp == 1 and D.LEVELS[1].twist == nil and Ex.encore(5, 0) == nil)
	local s = Rules.new(6, 5, nil, nil, Ex.encore(6, 1)) s:addPlayer(1, { start = "nail", hp = 5000, armor = 0 }, 0, 0) s.weapons = function() end s:step(0.05) for _ = 1, 70 do s:step(0.05) end local one_ = s.twist s.done = s.L.need * 0.55 s:step(0.05) check("the second twist comes half way", one_ == "tiny" and s.twist == s.L.extra and s.twists.tiny and s.twists[s.twist], s.twist)
	check("a plain run knows no encore", Rules.new(6, 5).encore == 0 and Rules.new(6, 5).L.extra == nil)
end
-- the week
do
	check("nine themes, all real", #Ex.WEEKS >= 6) local fine = true for _, T in Ex.WEEKS do fine = fine and D.twist(T.twist) ~= nil and D.FOES[T.foe] ~= nil and D.LOOKS[T.street] ~= nil and Ex.TITLE[T.k] ~= nil end local last = 0 for _, Q in Ex.TRACK do fine = fine and Q.at > last and Pr.NAMES[Q.k] ~= nil last = Q.at end check("and a track that goes up", fine and #Ex.TRACK == 10)
	local w, T, left = Ex.week(NOW) check("a week is seven days and starts on Monday", w == 2900 and left == WEEK - 3600 and Ex.week(NOW + left - 1) == w and Ex.week(NOW + left) == w + 1 and os.date("!%A", NOW) == "Monday", os.date("!%A", NOW)) check("the next one is different", select(2, Ex.week(NOW + WEEK)) ~= T)
	local P = Pr.clean({ ver = 2, level = 20 }, NOW) local r = Pr.finish(P, run_({ level = 36 }), NOW, rng) local base = P.event check("a win gives stamps, and they are on the results", base >= 3 and amount(r.got, "event") == base, base)
	Pr.finish(P, run_({ level = 1, won = false, done = 0.1 }), NOW, rng) check("walking off gives none", P.event == base)
	for _, m in { { level = 0, won = false, done = 0, secs = 300 }, { level = -1, base = 9 }, { level = 3, encore = 1 }, { level = 3, won = false, done = 0.6 } } do local e = P.event Pr.finish(P, run_(m), NOW, rng) check("stamps for mode " .. m.level .. (m.encore and " encore" or ""), P.event > e, P.event - e) end
	local plain = Ex.stamps(run_({ level = 36 }), NOW) check("the zombie and the twist of the week", Ex.stamps(run_({ level = 36, album = { [T.foe] = T.per * 50 }, twists = { [T.twist] = true } }), NOW) == plain + 4)
	P.event = 11 local coins, bolts = P.coins, P.bolts check("a prize", amount(ACT.week(P, 1, NOW), "coins") == 100 and P.coins == coins + 100) check("not twice", ACT.week(P, 1, NOW) == nil and P.coins == coins + 100) check("not too early", ACT.week(P, 3, NOW) == nil)
	local no = true for _, j in { 0, 11, 1.5, 0 / 0, "1", {}, true, -1, 1 / 0 } do no = no and ACT.week(P, j, NOW) == nil end check("nothing for junk", no and ACT.week(P, nil, NOW) == nil)
	local wood = P.wood Pr.newDay(P, NOW + WEEK) check("a new week starts at nothing, forgotten prizes are paid", P.event == 0 and P.week == w + 1 and P.bolts == bolts + 10 and P.coins == coins + 100 and P.wood == wood and P.eventGot[1] == false)
	Pr.newDay(P, NOW + WEEK) check("but only once", P.bolts == bolts + 10) P.event = 5 Pr.newDay(P, NOW) check("a clock that runs behind changes nothing", P.event == 5 and P.week == w + 1 and P.bolts == bolts + 10) check("an old prize cannot be taken now", ACT.week(P, 2, NOW + WEEK) == nil)
	P.event = 140 local saved = Pr.clean(P, NOW + WEEK) check("saved half way", saved.event == 140) local _, title = ACT.week(saved, 10, NOW + WEEK) check("the last prize gives the title", title == select(2, Ex.week(NOW + WEEK)).k and saved.titles[title] and saved.weeks == 1) local again = Pr.clean(saved, NOW + WEEK) check("still taken after a reload", ACT.week(again, 10, NOW + WEEK) == nil and again.weeks == 1)
	local away = Pr.clean(P, NOW + 9 * WEEK) check("months away: paid once, the week is new", away.event == 0 and away.weeks == 1 and away.gold == P.gold + 2 and Pr.clean(away, NOW + 9 * WEEK).gold == away.gold) saved.weeks = 3 check("the cake", ACT.hat(saved, "cake") ~= nil)
	local sum, got = 0, { coins = 0, gold = 0 } for _, Q in Ex.TRACK do sum += 1 got[Q.k] = (got[Q.k] or 0) + Q.n end check("modest prizes", got.coins <= 1000 and got.gold <= 2, got.coins)
end
-- mastery
do
	local P = Pr.clean({ ver = 2, level = 20, kills = 49999 }, NOW) check("about twenty goals", #Ex.MASTERY >= 20 and #Ex.MASTERY <= 26, #Ex.MASTERY)
	for _ = 1, 9 do Pr.finish(P, run_({ level = 2, evo = { nail = 1, saw = 2, nope = 1 } }), NOW, rng) end Pr.finish(P, run_({ level = 2, won = false, evo = { nail = 1 } }), NOW, rng) check("only wins count", P.evoWins.nail == 9 and P.evoWins.nope == nil and ACT.mastery(P, "evo_nail") == nil) Pr.finish(P, run_({ level = 2, evo = { nail = 1 }, kills = 1 }), NOW, rng)
	local coins = P.coins check("ten wins with a final form", amount(ACT.mastery(P, "evo_nail"), "coins") == 500 and P.coins == coins + 500) check("paid once", ACT.mastery(P, "evo_nail") == nil and ACT.mastery(Pr.clean(P, NOW), "evo_nail") == nil and P.masters == 1) check("50,000 zombies", ACT.mastery(P, "kills") ~= nil)
	local no = true for _, j in { "nope", "", 1, {}, true, 0 / 0, "legend" } do no = no and ACT.mastery(P, j) == nil and ACT.title(P, j) == nil end check("junk gives nothing", no and ACT.mastery(P) == nil and ACT.title(P) == nil)
	Pr.finish(P, run_({ level = 2, album = { elite_stomp = 20, elite_nope = 5, walker = 3 } }), NOW, rng) check("elites are counted by their trick", P.elites.stomp == 20 and P.elites.nope == nil and P.album.elite_stomp == nil and P.album.walker == 3 and ACT.mastery(P, "elite_stomp") ~= nil)
	local s = Rules.new(8, 5) s:addPlayer(1, { start = "nail" }, 0, 0) s.t = 5 local e = s:elite(30, 0) s:gridUp() s:kill(e, s.players[1]) check("the rules report them", s.players[1].album["elite_" .. e.trait] == 1)
	for _, G in Ex.MASTERY do P.mastery[G.k] = G.k ~= "favs" or nil end P.favs = 150 local _, title = ACT.mastery(P, "favs") check("every goal: a legend", title == "legend" and P.masters == #Ex.MASTERY and ACT.title(P, "legend") ~= nil and P.title == "legend" and ACT.hat(P, "trophy") ~= nil) ACT.title(P, "legend") check("and off again", P.title == "")
	local M = F.server(Sh.Models) local there = true for _, G in Ex.MASTERY do there = there and M.list[G.icon] ~= nil and G.have(P) ~= nil end for _, H in D.HATS do there = there and M.list["hat" .. H.k] ~= nil and Sh.Mesh:FindFirstChild("hat" .. H.k) ~= nil and select(3, Pr.need(P, H.need)) ~= nil end check("a picture for everything", there)
end
-- the server
F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 0.5)
local two = F.addPlayer("Two", 2) F.ask(two, "hello") run(F, 0.5)
local one = F.me check("an old save on the server", seen.profile ~= nil and #F.errors == 0)
for _, junk in { { "play", 1002 }, { "play", 2001 }, { "play", 1000 }, { "play", 1e9 }, { "play", 1001.5 }, { "play", "1001" }, { "week", 1 }, { "week", {} }, { "week" }, { "week", 0 / 0 }, { "mastery", "kills" }, { "mastery", {} }, { "mastery" }, { "title", "enc1" }, { "title", {} }, { "title" }, { "count", 1 }, { "newWeek" }, { "hat", "stars" }, { "hat", "trophy" } } do F.ask(one, junk[1], junk[2]) run(F, 0.1) end run(F, 1)
F.ask(two, "play", 1001) run(F, 0.5) check("junk does nothing, and a beginner cannot start an encore", seen.start == nil and #F.errors == 0, F.errors[1])
local cur local make = Rules.new Rules.new = function(...) cur = make(...) return cur end
F.ask(one, "ask", 2) F.ask(two, "yes", 1) F.ask(one, "play", 1001) run(F, 4) check("the encore starts", cur ~= nil and cur.encore == 1 and cur.level == 1 and cur.L.hp > 5 and seen.start.level == 1)
for _, p in cur.players do p.hp, p.max, p.safe = 1e6, 1e6, 1e6 end cur.t = cur.L.need - 0.3 run(F, 1) check("won, and told so", seen.over ~= nil and seen.over.won and seen.over.encore == 1)
check("both are saved", F.saved.p1.enc[1] == 1 and F.saved.p1.event >= 3 and F.saved.p2.enc[1] == 0 and F.saved.p2.event >= 3 and F.saved.p1.level == 60, F.saved.p1.event)
run(F, 6) seen.over = nil F.ask(one, "play", 1002) run(F, 1) check("the next one is open now", cur.level == 2 and cur.encore == 1)
F.close() check("no script errors", #F.errors == 0, F.errors[1])
elseif part == "26" then
-- Your corner: going there, putting things down, the plant, visitors, "Nice!", and broken saves
local V3 = roblox.Vector3
local F, seen = world({ friends = false, saved = { p1 = { ver = 2, level = 12, coins = 1000, buddies = { duck = 1 } }, p2 = { ver = 2, level = 9, coins = 0 } } })
local Sh = F.place:GetService("ReplicatedStorage").Shared
local D, C, Pr = F.server(Sh.Data), F.server(Sh.Corner), F.server(Sh.Progress)
local got = {} F.heard = function(p, what, a, b) local g = got[p] or {} got[p] = g g[what] = a if what == "cornerfx" then g[a] = b == nil and true or b end end
F.me = F.addPlayer("One", 1) local one, two, three = F.me, F.addPlayer("Two", 2), F.addPlayer("New", 3)
for _, p in { one, two, three } do F.ask(p, "hello") end run(F, 1)
local function at(p) return F.root(p).CFrame.Position - C.AT end
local function inn(p) local q = at(p) return math.abs(q.X) < 32 and math.abs(q.Z) < 22 end
local function ask(p, ...) F.ask(p, ...) run(F, 0.2) end
ask(three, "corner") check("opens at level 2", three:GetAttribute("Corner") == nil and not inn(three))
ask(one, "cornerput", "1 lamp") check("only while you are there", got[one].corner == nil)
ask(one, "corner") local m = got[one].corner
check("in your own corner", inn(one) and one:GetAttribute("Corner") == 1 and m.mine and m.id == 1) check("not empty the first time", m.spots[6] == "bench" and m.spots[7] == "pot" and m.pals[1] == "duck")
ask(one, "cornerput", "1 lamp") check("a lamp", got[one].corner.spots[1] == "lamp") ask(one, "cornerput", "2 lamp") check("there is one of each: it moves", got[one].corner.spots[1] == "" and got[one].corner.spots[2] == "lamp")
ask(one, "cornerput", "3 sofa") check("not bought", got[one].corner.spots[3] == "") ask(one, "cornerput", "3 st_mayor") check("not beaten", got[one].corner.spots[3] == "")
local coins = got[one].profile.coins ask(one, "cornerbuy", "sofa") check("a sofa costs coins", got[one].profile.coins == coins - 500 and got[one].bought == "sofa", got[one].profile.coins)
ask(one, "cornerbuy", "sofa") ask(one, "cornerbuy", "carousel") ask(one, "cornerbuy", "lamp") check("once, and only with enough coins", got[one].profile.coins == coins - 500)
ask(one, "cornerput", "3 sofa") check("and there it stands", got[one].corner.spots[3] == "sofa") ask(one, "cornerput", "6 ") check("taken away", got[one].corner.spots[6] == "")
for _, junk in { { "cornerput", {} }, { "cornerput", 3 }, { "cornerput", "99 sofa" }, { "cornerput", "0 sofa" }, { "cornerput", ("x"):rep(900) }, { "cornerput" }, { "cornerbuy", {} }, { "cornerbuy", 0 / 0 }, { "cornerbuy" }, { "corner", 0 / 0 }, { "corner", "x" }, { "corner", {} }, { "corner", 99 }, { "corner", -1 }, { "cornertap", 0 / 0 }, { "cornertap", 1e9 }, { "cornertap", {} }, { "cornernice", 5 }, { "cornerwater", "x" }, { "cornerlist", {} } } do F.ask(one, table.unpack(junk)) run(F, 0.12) end
check("junk does nothing", #F.errors == 0 and got[one].corner.spots[3] == "sofa" and inn(one), F.errors[1])
-- the plant (the junk above watered it)
local P = F.saved check("watered once a day", got[one].corner.grown == 1 and got[one].corner.plant == "wait") ask(one, "cornerwater") check("not twice", got[one].corner.grown == 1)
-- nobody falls out
F.root(one).CFrame = roblox.CFrame.new(C.AT + V3.new(0, -40, 0)) run(F, 1) check("put back after a fall", inn(one) and at(one).Y > 0) F.root(one).CFrame = roblox.CFrame.new(0, 3, 0) run(F, 1) check("a new body comes back too", inn(one))
local walls = 0 for _, q in F.place:GetService("Workspace").CornerRoom:GetChildren() do walls += q.CanCollide and q.Transparency == 1 and 1 or 0 end check("a floor, four walls and a lid", walls == 6)
for i, S in C.SPOTS do local B = C.ROOM check("spot " .. i .. " can be reached", S[1] > B.x0 and S[1] < B.x1 and S[2] > B.z0 and S[2] < B.z1) for j = 1, i - 1 do if (V3.new(S[1], 0, S[2]) - V3.new(C.SPOTS[j][1], 0, C.SPOTS[j][2])).Magnitude < 9 then check("spots too close", false) end end end
-- visitors
ask(two, "cornerlist") check("who can be visited", #got[two].corners == 1 and got[two].corners[1].id == 1 and got[two].corners[1].home == true and got[two].corners[1].nice)
ask(two, "corner", 3) check("a beginner has no corner yet", got[two].corner == nil) ask(two, "corner", 1) check("on a visit", inn(two) and not got[two].corner.mine and got[two].corner.name == "One" and got[two].corner.can and two:GetAttribute("Corner") == 1)
ask(two, "cornerput", "3 ") ask(two, "cornerbuy", "pinwheel") ask(two, "cornerwater") check("visitors change nothing", got[one].corner.spots[3] == "sofa")
got[one].tap = nil ask(two, "cornertap", 3) check("the owner sees them play", got[one].tap == 3)
local a, b = got[one].profile.coins, got[two].profile.coins ask(two, "cornernice") check("nice! pays both", got[one].profile.coins == a + 15 and got[two].profile.coins == b + 15 and got[one].profile.nices == 1 and got[one].toast:find("Two") ~= nil)
ask(two, "cornernice") check("once a day", got[two].profile.coins == b + 15 and not got[two].corner.can) ask(one, "cornernice") check("not to yourself", got[one].profile.coins == a + 15)
-- a run
got[one].corner = 1 ask(one, "play", 1) check("a run takes you out", got[one].corner == nil and one:GetAttribute("Corner") == nil and one:GetAttribute("Playing") == true and not inn(one)) check("the visitor stays", inn(two))
ask(one, "corner") check("no corner during a run", one:GetAttribute("Corner") == nil and not inn(one))
ask(two, "cornerleave") check("back to the street", got[two].corner == nil and not inn(two) and two:GetAttribute("Corner") == nil) ask(two, "corner", 1) check("the corner of somebody who plays can be seen", inn(two))
got[one].toast = nil ask(two, "corner") ask(two, "corner", 1) check("moving between corners", got[two].corner.id == 1)
-- a team: when it starts, everybody leaves
ask(one, "leave") ask(one, "stay") run(F, 8) ask(one, "ask", 2) ask(two, "yes", 1) ask(one, "corner") check("a team, in a corner", inn(one) and inn(two)) ask(one, "play", 1) check("the team starts", not inn(one) and not inn(two) and two:GetAttribute("Playing") == true)
ask(two, "leave") ask(two, "stay") ask(one, "leave") ask(one, "stay") run(F, 9)
ask(two, "bye") ask(two, "corner", 1) if not inn(two) then run(F, 8) ask(two, "corner", 1) end check("visiting again", inn(two))
table.remove(F.players, table.find(F.players, one)) F.fire(F.place:GetService("Players").PlayerRemoving, one) run(F, 1)
check("the owner left: you go home", two:GetAttribute("Corner") == nil and not inn(two) and got[two].toast == "One went home", got[two].toast) check("it is saved", F.saved.p1.corner.spots[3] == "sofa" and F.saved.p1.corner.own.sofa == true and F.saved.p1.nices == 1)
-- the rules
local day = 86400 local T = 20000 * day local function new(d) d.ver = 2 return Pr.clean(d, T) end
local q = new({ level = 5, coins = 0, wood = 0 }) local n = 0 for d = 0, 40 do local ok = C.ACT.water(q, nil, T + d * day) n += ok and 1 or 0 if C.plant(q, T + d * day) == "pick" then C.ACT.water(q, nil, T + d * day) end end
check("five days a flower", n == 41 and q.blooms == 8 and q.coins == 8 * 150 and q.wood == 2, q.blooms) q = new({ level = 5 }) C.ACT.water(q, nil, T) C.ACT.water(q, nil, T + 90 * day) check("it never wilts", q.corner.plant.n == 2)
q = new({ level = 5, coins = 0 }) local z = new({ level = 5, coins = 0 }) for id = 1, 60 do C.nice(q, id, z, T) end check("a limit each day", q.coins == 20 * 15 and z.coins == 20 * 15 and z.nices == 20, q.coins)
for id = 1, 30 do local w = new({ level = 5 }) C.nice(w, 9, z, T) end check("and for who gets it", z.coins == 20 * 15 and z.nices == 50, z.coins) check("a new day", C.nice(q, 1, z, T + day) == 15 and #q.corner.niceTo == 1 and z.coins == 21 * 15)
-- saves: old, broken, made up
for _, bad_ in { 5, "x", {}, { own = 3, spots = "x", plant = 1, niceTo = 7, seen = 1, knew = "x" }, { own = { sofa = 1, lamp = true, nope = true }, spots = { "sofa", 7, {}, "st_mayor", "bench", "bench", "nope" }, plant = { n = 1e9, day = 1e12 }, niceDay = 0 / 0, niceTo = { "x", -1, 0 / 0, 5, 5, {} }, niceGot = -5, knew = 1e9 } } do
	local w = new({ level = 5, nices = 0 / 0, blooms = -3, corner = bad_ }) local k = w.corner check("a broken corner is mended", #k.spots == 12 and k.plant.n <= C.GROWN and k.plant.day <= 20001 and next(k.own) == nil and w.nices == 0 and w.blooms == 0 and k.niceGot >= 0 and k.knew <= C.count(w))
	if type(bad_) == "table" and type(bad_.spots) == "table" then check("only what is yours, once", k.spots[1] == "" and k.spots[4] == "" and k.spots[5] == "bench" and k.spots[6] == "" and #k.niceTo == 1) end
end
local full = new({ level = 60, coins = 1e6, kills = 1e6, dailies = 99, night = 999, favs = 99, weeks = 9, masters = 20, nices = 99, blooms = 9, album = (function() local l = {} for _, e in D.ALBUM do l[e[1]] = 9999 end return l end)(), stamps = (function() local l = {} for _, e in D.ALBUM do l[e[1]] = 5 end return l end)() }) for _, X in C.THINGS do if X.cost then C.ACT.buy(full, X.k) end end
local bought, bosses = 0, 0 for _, X in C.THINGS do bought += X.cost and 1 or 0 if X.k:sub(1, 3) == "st_" then bosses += 1 check(X.name, C.has(full, X.k)) end end check("things to collect", #C.THINGS >= 30 and bought >= 8 and bosses >= 5, `{#C.THINGS}, {bought} bought, {bosses} statues`) check("nearly all can be yours", C.count(full) >= #C.THINGS - 2, C.count(full))
local Mo, An = F.server(Sh.Models), 0 for _, X in C.THINGS do if not Mo.list[X.model] then check("no simple model for " .. X.k, false) end for _, w in C.models(X) do if not Sh.Mesh:FindFirstChild((w:gsub("/.*", ""))) then check("no smooth model for " .. X.k, false) end end end for n_ = 0, 5 do check("plant " .. n_, Mo.list[C.STAGE[n_]] ~= nil) end
check("no errors", #F.errors == 0, F.errors[1])
elseif part == "26s" then
-- Your corner on the screen, with fingers
local G = world({ touch = true, size = roblox.Vector2.new(844, 390), saved = { p7 = { ver = 2, level = 20, coins = 5000, album = { foreman = 2 } }, p8 = { ver = 2, level = 9 } } }) G.me = G.addPlayer("Me", 7) local pal = G.addPlayer("Pal", 8) G.apply = true G.runClient() for _ = 1, 20 do G.step(1 / 30) end G.ask(pal, "hello")
local V3, C = roblox.Vector3, G.server(G.place:GetService("ReplicatedStorage").Shared.Corner)
local pg = G.me:FindFirstChild("PlayerGui") local scr = pg.HordeStreetCorner.Corner local function go(k) for _ = 1, k do G.step(1 / 30) end end
local function press(s, root) for _, x in (root or scr):GetDescendants() do if x.ClassName == "TextButton" and x.Text == s then local up, on = x, true while up and up.ClassName ~= "ScreenGui" do on = on and up.Visible up = up.Parent end if on then G.fire(x.Activated) go(12) return true end end end return false end
go(20) check("the button on the Street page", press("Your corner", pg.HordeStreet)) go(20) local menu = pg.HordeStreet.Menu check("there you are", scr.Visible and not menu.Visible and G.place:GetService("Workspace"):FindFirstChild("CornerDrawn") ~= nil)
G.root(G.me).CFrame = roblox.CFrame.new(C.AT + V3.new(-14.5, 3, -8)) go(5) check("put something", press("Put something here")) check("the list", press("Take it away") == false) local lamp for _, x in scr:GetDescendants() do if x.ClassName == "TextLabel" and x.Text == "Street lamp" then lamp = x.Parent end end G.fire(lamp.Activated) go(12)
local function saved() local l for _, x in scr:GetDescendants() do if x.ClassName == "TextLabel" and x.Text == "Street lamp" and x.Parent.Visible then l = x end end return l end check("the bar says so", saved() ~= nil) check("play with it", press("Play")) check("change it", press("Change") and press("Close"))
G.fire(G.place:GetService("UserInputService").TouchTapInWorld, G.cam:WorldToViewportPoint(C.AT + V3.new(14.5, 0.5, -11)), false) go(6) check("a finger on an empty place opens the list", press("Close")) check("visit", press("Visit others") and press("Visit")) go(20)
check("their name", (function() for _, x in scr:GetDescendants() do if x.ClassName == "TextLabel" and x.Text == "Pal" and x:GetAttribute("Raw") then return true end end end)() == true) check("nice", press("Nice!") and not press("Nice!")) for i = 1, 12 do G.tell("cornerfx", "tap", i) go(3) end
G.ask(G.me, "play", 1) go(30) check("a run: everything is cleared away", not scr.Visible and pg.HordeStreet.Run.Visible and not menu.Visible and G.place:GetService("Workspace"):FindFirstChild("CornerDrawn") == nil)
G.ask(G.me, "leave") G.ask(G.me, "stay") go(280) check("no errors on the screen", #G.errors == 0, G.errors[1])
elseif part == "27" then
-- The opening, going on from half way, wild bags, the never-give-up bar and the awards
local F, seen = world({ saved = { p2 = { ver = 2, level = 12, beaten = 11, kills = 900 } } })
local Sh, SS = F.place:GetService("ReplicatedStorage").Shared, F.place:GetService("ServerScriptService")
local D, Rules, Pr = F.server(Sh.Data), F.server(SS.Sim), F.server(Sh.Progress)
local cur local make = Rules.new Rules.new = function(...) cur = make(...) return cur end
F.me = F.addPlayer("New", 1) F.ask(F.me, "hello") run(F, 0.5) F.ask(F.me, "play", 1) run(F, 1)
check("the first game starts small", F.me and #cur.players <= 1 and cur.players[1].inv.nail == 1 and next(cur.players[1].evo) == nil and cur.players[1].inv.saw == nil) F.ask(F.me, "leave") F.ask(F.me, "stay") run(F, 8)
run(F, 6) F.ask(F.me, "play", 1) run(F, 1) check("only the first time", cur.intro == nil and seen.start.first == nil) F.ask(F.me, "leave") F.ask(F.me, "stay") run(F, 8)
-- half way
local two = F.addPlayer("Two", 2) F.me = two F.ask(two, "hello") run(F, 0.5) F.ask(two, "again") run(F, 0.5) check("nothing to go on from", seen.start.level == 1)
F.ask(two, "play", 6) run(F, 3) p = cur.players[2] p.inv.bowl, p.items.coffee, p.lvl = 4, 3, 9 cur.done = math.floor(cur.L.need * 0.87) run(F, 0.2) check("half way is kept", cur.halfway ~= nil) p.inv.bowl = 5
cur:finish(false) run(F, 0.5) check("told how far", seen.over.half == true and seen.over.done > 0.8 and seen.over.grit >= 85, seen.over.grit) run(F, 6)
F.ask(two, "again") run(F, 1) p = cur.players[2] check("on from there, with your things", seen.start.half and seen.start.level == 6 and p.inv.bowl == 4 and p.items.coffee == 3 and p.lvl >= 9 and cur:progress() > 0.8)
p.safe = 99 cur:finish(true) run(F, 0.5) check("two stars at most", seen.over.won and seen.over.stars == 2, seen.over.stars) run(F, 6) F.ask(two, "again") run(F, 0.5) check("not after a win", cur.over)
F.ask(two, "play", 6) run(F, 3) cur.done = math.floor(cur.L.need * 0.9) run(F, 0.2) cur:finish(false) run(F, 0.5) check("the bar pays", seen.over.prize == true and seen.over.grit < 85, seen.over.grit) run(F, 6)
F.ask(two, "again") run(F, 1) cur:finish(false) run(F, 0.5) check("once more only", seen.over.half == nil) run(F, 6)
for lv = 2, 60 do local s = make(lv, 5) s:addPlayer(9, {}, 0, 0) for _ = 1, 60 do s:step(0.05) end if D.LEVELS[lv].goal == "boss" then s.met = true else s.done = D.LEVELS[lv].need * 0.6 s.t = math.max(s.t, D.LEVELS[lv].need * 0.6) end s:keepHalf() local H = s.halfway local q = make(lv, 6) q:goOn(H) q:addPlayer(9, {}, 0, 0) for _ = 1, 100 do q.players[9].safe = 9 q:step(0.05) end if q.over and not q.won then check("level " .. lv .. " goes on", false) end end check("every level can go on", true)
-- wild bags
do local s = make(20, 3) local q = s:addPlayer(9, {}, 0, 0) local n = 0 for k in D.WEAPONS do n += 1 if n <= D.SLOTS then q.inv[k], q.evo[k] = 5, 1 end end n = 0 for k in D.ITEMS do n += 1 if n <= D.SLOTS then q.items[k] = 5 end end while true do local m = 0 for _ in q.inv do m += 1 end if m <= D.SLOTS then break end q.inv.nail = nil end s:stats(q) for _ = 1, 80 do s:step(0.05) end
s:sendBags(q, 3, false) local w = 0 for _, b in q.bags.list do w += b.items[1].type == "wild" and #b.items == 1 and 1 or 0 end check("three wild bags", w == 3, w)
for _, k in D.WILD_ORDER do q.safe = 99 s:give(q, { type = "wild", k = k, n = 1, to = 1 }) for _ = 1, 400 do q.safe = 9 q.xp, q.pending = 0, 0 s:step(0.05) end check(k, #D.describe({ type = "wild", k = k, n = 1, to = 1 }) > 0 and q.giant == nil and q.risk == nil) end
check("it is fun", q.coins > 25 and s.kills > 20, s.kills) s:count(q, "slip", 900) check("an award", s:awards()[9][1] == "slip") end
check("a broken bar", Pr.clean({ ver = 2, grit = 0 / 0 }, 1e9).grit == 0) check("no errors", #F.errors == 0, F.errors[1])
end
if part == "24" then
-- Late arrivals: six zombies, three bosses, two special moves, and the line that says what comes next
local F = world() local Rules = F.server(F.place:GetService("ServerScriptService").Sim) local D = F.server(F.place:GetService("ReplicatedStorage").Shared.Data) local Models = F.server(F.place:GetService("ReplicatedStorage").Shared.Models) local Mesh = F.place:GetService("ReplicatedStorage").Shared.Mesh
local function fresh(lv) local s = Rules.new(lv, 7) s:addPlayer(1, { start = "nail", hp = 5000 }, 0, 0) s.director = function() end s.weapons = function() end s.t = 5 s.players[1].safe = 0 return s, s.players[1] end
local function steps(s, n, each) for _ = 1, n do if each then each() end s:step(0.05) end end
local function count(s, what, x) local n = 0 for _, f in s.fx do if f[1] == what and (x == nil or f[2] == x) then n += 1 end end return n end
local function props(s, k) local n = 0 for _, o in s.props do if o.k == k then n += 1 end end return n end
local function put(s, k, x, z, opt) local e = s:spawn(k, x, z, opt) e.rise, e.act = 0, 0 return e end
-- the courier
do local s, p = fresh(30) local e = put(s, "courier", 20, 0) steps(s, 1) check("the courier puts down a box", props(s, "ticker") == 1 and count(s, "ticker") == 1) local o for _, q in s.props do if q.k == "ticker" then o = q end end e.dead = true table.clear(s.foes) p.x, p.z = o.x, o.z steps(s, 2) check("stamp on it and it is gone", props(s, "ticker") == 0 and count(s, "stamped") == 1 and #s.foes == 0) end
do local s, p = fresh(30) put(s, "courier", 20, 0) steps(s, 1) table.clear(s.foes) p.x = -40 steps(s, 100) check("not yet", #s.foes == 0) steps(s, 25) check("too late: four runners", #s.foes == 4 and props(s, "ticker") == 0, #s.foes) end
-- the trolley racer
do local s, p = fresh(35) local b = s.map.blocks[1] local e = put(s, "trolley", b[1] + b[3] + 16, b[2]) p.x, p.z, p.safe = b[1] + b[3] + 4, b[2], 99 steps(s, 1) check("a line on the ground first", count(s, "warn") == 1 and e.wind ~= nil) steps(s, 40) check("against the car: stars", (e.dizzy or 0) > 0 and count(s, "crash") == 1 and count(s, "stars") == 1, e.dizzy) local hp = e.hp s:gridUp() s:hit(e, 5, p) check("three times as much", math.abs(hp - e.hp - 15) < 6, hp - e.hp) end
-- the poster man
do local s, p = fresh(44) local e = put(s, "paster", 20, 0) local hp = p.hp steps(s, 1) check("glue is announced", count(s, "warn") == 1 and p.hp == hp) steps(s, 25) check("it stays, and makes you slow", props(s, "puddle") == 1 and p.slow > 0 and p.hp < hp) e.dead = true table.clear(s.foes) p.x = -30 steps(s, 8) check("not outside", p.slow == 0) steps(s, 180) check("and dries up", props(s, "puddle") == 0) end
-- the washing line
do local s, p = fresh(48) local e = put(s, "washer", 20, 0) local o = e.mate check("they come in twos", o ~= nil and o.mate == e and #s.foes == 2 and count(s, "rope") == 1) o.rise = 0 e.x, e.z, o.x, o.z, e.sp, o.sp = 0, 7, 0, -7, 0, 0 local hp = p.hp steps(s, 2) check("the line trips you", p.hp < hp and count(s, "snag") == 1) s:kill(e, p) steps(s, 1) check("beat one and it falls", o.mate == nil and (o.dizzy or 0) > 0) p.safe = 0 hp = p.hp steps(s, 20) check("no line any more", p.hp == hp) end
-- the window cleaner
do for _, away in { false, true } do local s, p = fresh(53) p.safe = 0 local e, w = put(s, "ladder", 10, 0), put(s, "brute", 5, 0) w.sp = 0 s:gridUp() s:kill(e, p) check("the ladder is announced", count(s, "ladder") == 1 and count(s, "warn") == 1) if away then p.z = 12 end local hp, wh = p.hp, w.hp steps(s, 25, function() w.bite = 9 end) check(away and "step aside" or "stay and it hurts", (p.hp == hp) == away) check("it hits zombies as well", w.hp < wh) end end
-- the librarian
do for _, still in { true, false } do local s, p = fresh(58) local e, w = put(s, "hush", 12, 0), put(s, "walker", -15, 0) steps(s, 1) check("shh!", count(s, "hush") == 1) local hp = p.hp local side = 1 local function calm() e.bite, w.bite = 9, 9 end steps(s, 23, function() calm() side = p.z > 6 and -1 or p.z < -6 and 1 or side p.z += side * 0.8 end) check("nothing yet", p.hp == hp) steps(s, 4, calm) local wx = w.x check("stand still now", s:mustStand(p)) steps(s, 18, function() calm() if not still then p.z += 0.8 end end) check(still and "quiet: nothing happens" or "a fine", (p.hp == hp) == still and count(s, "fine") == (still and 0 or 1)) check("zombies are quiet too", math.abs(w.x - wx) < 0.2, w.x - wx) steps(s, 12) check("over", not s:mustStand(p)) end end
do local s, p = fresh(58) local e = put(s, "hush", 12, 0) steps(s, 28) s:gridUp() s:kill(e, p) check("beaten: everybody may move", not s:mustStand(p) and count(s, "hushEnd") == 1) end
-- the bosses
for _, k in { "gong", "purl", "suds" } do local s, p = fresh(50) s.boss = put(s, k, 25, 0) local seen_, most, warned, hurtFirst, long = {}, 0, false, false, 0 local hp = p.max for _ = 1, 20 * 40 do p.hp = p.max s:step(0.05) most = math.max(most, #s.props) for _, f in s.fx do long = math.max(long, #f - 1) if f[1] == "act" and f[2] == s.boss.id then seen_[f[3]] = true end if f[1] == "warn" then warned = true end end if not warned and p.hp < hp and math.abs(s.boss.x) > 6 then hurtFirst = true end s.fx = {} end local all, n = true, 0 for _, m in s.boss.T.moves do all = all and seen_[m] n += 1 end check(k .. ": every move, always announced", all and n >= 3 and warned and not hurtFirst and most < 90 and #s.foes < 130 and long <= 7, most) end
for lv, k in { [45] = "gong", [50] = "purl", [55] = "suds" } do local s, p = fresh(lv) s.director = nil s.t = 100 s:step(0.05) check(`level {lv}: {D.FOES[k].boss}`, s.boss and s.boss.k == k and s.pal == nil and D.goalText(lv) == "Beat " .. D.FOES[k].boss) s:gridUp() s:kill(s.boss, p) check("and that is the end", s.over and s.won) end
-- the special moves
do local s, p = fresh(30) s.move = nil p.st.move = "brolly" p.brolly = nil s:toss("glob", 12, 0, -math.pi / 2, 20, 20, 3) local e = put(s, "brute", 16, 0) e.sp = 0 p.kickT = 0 p.brolly = 3 local hp, eh = p.hp, e.hp steps(s, 40, function() e.bite = 9 end) check("the umbrella sends it back", p.hp == hp and e.hp < eh, eh - e.hp) steps(s, 40) check("and closes", p.brolly <= 0) s:hurtPlayer(p, 10) check("then it hurts again", p.hp < hp) end
do local s, p = fresh(40) local all = {} for i = 1, 4 do local e = put(s, "brute", 0, 14 + i * 5) e.sp = 0 table.insert(all, e) end s:gridUp() s:own(p, "cheese", "cheese", 0, 0, { way = 0, rot = 0, far = 0, ran = {} }) steps(s, 90) local hit = true for _, e in all do hit = hit and (e.dead or e.hp < e.max) end check("the cheese rolls over them and comes back", hit and props(s, "cheese") == 0) end
for _, k in { "brolly", "cheese" } do local s, p = fresh(40) local M = D.MOVES[k] for _, q in { p, p.st } do q.move = k end s:gridUp() local ok_ = pcall(function() s:kick(1) end) check(k .. ": the button works", ok_ and M.at > 21 and (count(s, "brolly") == 1 or props(s, "cheese") == 1), M.at) end
-- where they turn up
do local first = {} for lv, L in ipairs(D.LEVELS) do for k in L.goal ~= "boss" and L.mix or {} do first[k] = first[k] or lv end end check("a new one every few levels", first.courier == 27 and first.trolley == 32 and first.paster == 42 and first.washer == 47 and first.ladder == 52 and first.hush == 57) end
do local line = {} local lv, n = 1, 0 repeat local q = D.nextNew(lv) if q then n += 1 table.insert(line, `{q.level} {q.name}`) check(`news at {q.level}`, q.level >= lv and type(q.name) == "string" and (q.kind == "zombie" or q.kind == "boss" or q.kind == "move" or q.kind == "buddy")) lv = math.max(lv, q.level) + 1 end until not q or n > 60 check("never ten levels without news", n > 25 and D.nextNew(60) == nil or D.nextNew(60).level == 60, table.concat(line, ", ")) local gap, at = 0, 1 for lv_ = 1, 57 do local q = D.nextNew(lv_) if q then gap = math.max(gap, q.level - lv_) end end check("something new within five levels", gap <= 5, gap) check("first the zombie", D.nextNew(27).name == "Courier" and D.nextNew(28).level > 28 and D.nextNew(45).kind == "boss") end
-- a picture, a tip, an album page
do local there = true for _, k in { "courier", "trolley", "paster", "washer", "ladder", "hush", "gong", "purl", "suds", "ticker", "puddle", "yarn", "bubble", "brolly", "cheese", "steps" } do if not (Models.list[k] and Mesh:FindFirstChild(k)) then there = false print("missing", k) end end check("a model and a plain one for everything", there) local inAlbum = {} for _, e in D.ALBUM do inAlbum[e[1]] = true end check("in the album", inAlbum.courier and inAlbum.hush and inAlbum.gong and inAlbum.purl and inAlbum.suds) end
-- all of them at the same time, two players, long enough
do local s = Rules.new(58, 3) for i = 1, 2 do s:addPlayer(i, { start = "nail", hp = 1e7 }, i * 4, 0) end local rng, most, ok_ = F.env.Random.new(4), 0, true for i = 1, 20 * 60 do for _, p in s.players do p.hp, p.x, p.z = p.max, math.clamp(p.x + rng:NextNumber() * 2 - 1, -60, 60), math.clamp(p.z + rng:NextNumber() * 2 - 1, -60, 60) if i % 200 == 0 then p.brolly = 3 end end s:step(0.05) most = math.max(most, #s:snapshot()) for _, f in s.fx do ok_ = ok_ and #f <= 8 for _, v in f do if v ~= v then ok_ = false end end end s.fx = {} end check("a full street of them", ok_ and most < 5000 and not s.over, most) end
F.close() check("no script errors", #F.errors == 0, F.errors[1])
end
if part == "25" then
-- The talent path: steps, choices, old saves, and what every choice does in a run
local F, seen = world({ saved = { p1 = { ver = 2, level = 20, coins = 1e6, rank = 40, talents = 45 } } })
local Sh = F.place:GetService("ReplicatedStorage").Shared
local D, Pr, T, Rules, M = F.server(Sh.Data), F.server(Sh.Progress), F.server(Sh.Talents), F.server(F.place:GetService("ServerScriptService").Sim), F.server(Sh.Models)
Rules.init(D)
local A, NOW, rng = Pr.ACT, 1.8e9, F.env.Random.new(4)
-- the path itself
do
	local cost, last, gap, real = 0, 0, 0, true
	for i, e in T.LIST do
		cost += e.cost gap = e.pick and 0 or gap + 1 real = real and gap <= 2 and e.rank >= last and e.cost > 0 last = e.rank
		for _, q in e.pick or { e } do real = real and M.list[q.icon] ~= nil and q.name ~= nil and q.text ~= nil end
	end
	local _, old = T.old(90) check("30 steps, a choice at least every third", #T.LIST == 30 and real and #T.PICKS == 10) check("they cost what the 90 cost", math.abs(cost - old) < 100, `{cost} and {old}`) check("the same ranks", T.LIST[1].rank == 1 and T.LIST[30].rank >= 40 and T.LIST[30].rank <= 45, T.LIST[30].rank)
	local s = { atk = 0, hp = 0, armor = 0, coin = 0, roll = 0, haste = 0, life = 0, crit = 0, speed = 0, area = 0 } T.power({ talents = 30, picks = {} }, s) local w = T.old(90) check("and give what the 90 gave", math.abs(s.atk - w.atk) < 0.01 and math.abs(s.hp - w.hp) < 0.01 and math.abs(s.armor - w.armor) < 0.03 and s.life == w.life, `{s.atk} {s.hp} {s.armor}`)
end
-- old saves
do
	local fair, up, lastN, bonus = true, true, 0, 0
	for n = 0, 90 do
		local P = Pr.clean({ ver = 2, level = 9, coins = 5, rank = 45, talents = n }, NOW)
		local now, was, paid = Pr.power(P), T.old(n)
		for _, k in { "atk", "hp", "armor", "coin", "haste", "speed", "area", "life" } do fair = fair and now[k] >= was[k] - 1e-6 end
		if not (now.crit >= was.crit or now.perk.tenth) or now.roll < math.min(2, was.roll) and not now.perk.door then fair = false end
		local worth = P.coins - 5 for i = 1, P.talents do worth += T.LIST[i].cost end
		fair = fair and worth >= select(2, T.old(n)) up = up and P.talents >= lastN lastN = P.talents bonus = math.max(bonus, P.talents - math.ceil(n / 3))
		local again = Pr.clean(P, NOW) fair = fair and again.talents == P.talents and again.coins == P.coins
	end
	check("nobody loses strength or coins, and it happens once", fair) check("more is never less", up and lastN == 30) check("and it is no big gift", bonus <= 3, bonus)
	local ok = true for _, j in { "x", -4, 1e9, 0 / 0, 1 / 0, {}, 2.7, true } do for _, path in { 2, 1, "2", {} } do for _, picks in { 5, "x", {}, { 9, -1, 0 / 0, "1", {} } } do local P = Pr.clean({ ver = 2, talents = j, path = path, picks = picks }, NOW) ok = ok and P.talents % 1 == 0 and P.talents >= 0 and P.talents <= 30 and #P.picks == 10 Pr.power(P) for n, v in P.picks do ok = ok and (v == 0 or v == 1 or v == 2) and (v == 0 or T.PICKS[n] <= P.talents) end end end end check("broken saves load", ok)
end
-- learning and switching
do
	local P = Pr.clean({ ver = 2, level = 9, coins = 1e6, rank = 1, path = 2, talents = 0 }, NOW)
	check("the first step", A.talent(P, 1) ~= nil and P.talents == 1 and P.coins == 1e6 - 39) check("a double tap is one step", A.talent(P, 1) == nil) check("the rank counts", A.talent(P) == nil) P.rank = 99
	check("not the choice of another step", A.talent(P, "head") == nil and A.talent(P, {}) == nil and A.talent(P, "zzz") == nil and A.pick(P, "quick") == nil) check("the second of two", A.talent(P, "quick") ~= nil and P.picks[1] == 2 and Pr.power(P).perk.quick and not Pr.power(P).perk.confetti)
	local c = P.coins check("switching is free", A.pick(P, "confetti") ~= nil and P.coins == c and Pr.power(P).perk.confetti and A.pick(P, "confetti") == nil) for _, j in { "gnome", "", 1, {}, true, 0 / 0 } do check("no junk", A.pick(P, j) == nil) end
	A.talent(P) A.talent(P) check("not chosen yet: the first counts, and you are reminded", T.waiting(P) == 4 and Pr.power(P).perk.head) A.pick(P, "backpack") check("until you do", T.waiting(P) == nil) P.coins = 0 check("not without coins", A.talent(P) == nil)
	local s = Pr.clean(P, NOW) check("choices are remembered", s.talents == P.talents and s.picks[1] == 1 and s.picks[2] == 2)
end
-- in a run. Each gets a street of its own
local function street(perk, more)
	local own = { start = "nail", level = 30, perk = {} } for _, k in type(perk) == "table" and perk or { perk } do own.perk[k] = true end for k, v in more or {} do own[k] = v end
	local s = Rules.new(6, 3) s:addPlayer(1, own, 0, 0) s.t = 1 s.director, s.campStep = function() end, function() end s:step(0.05) s.weapons = function() end local p = s.players[1] p.safe, p.bagWait, p.xp = 0, 1e9, -1e9 s.fx = {}
	return s, p
end
local function crowd(s, n, r, hp) local l = {} for i = 1, n do local e = s:spawn("walker", math.sin(i) * r, math.cos(i) * r) e.rise, e.hp, e.max, e.sp = 0, hp or 1e6, hp or 1e6, 0 table.insert(l, e) end s:gridUp() return l end
local function saw(s, k) for _, f in s.fx do if f[1] == k then return f end end return nil end
local function go(s, secs) for _ = 1, secs * 20 do s:step(0.05) end end
do
	local s, p = street("confetti") crowd(s, 1, 13, 1) local e = crowd(s, 1, 19)[1] s:kick(1) local after = e.hp go(s, 0.4) check("confetti hurts the others", saw(s, "confetti") and e.hp < after) go(s, 3) s.fx = {} s:kill(crowd(s, 1, 5)[1], p) go(s, 0.3) check("only after the move", not saw(s, "confetti"))
	s, p = street("quick") s:kick(1) check("ready sooner", p.kickT < D.MOVES.kick.cd * 0.7)
	s, p = street("head", { startLevel = 2 }) check("head start", p.inv.nail == 3) s, p = street("backpack") local n = 0 for _ in p.inv do n += 1 end check("an extra weapon", n == 2) s, p = street("backpack", { level = 1 }) for k in p.inv do check("one that is open", D.weaponOpen(k, 1)) end
	s, p = street("tenth") p.st.crit = 0 e = crowd(s, 1, 5)[1] for _ = 1, 10 do s:hit(e, 10, p) end check("every tenth is a big one", math.abs(1e6 - e.hp - 115 * p.st.atk) < 0.01 and saw(s, "bam"), 1e6 - e.hp)
	s, p = street("firework") e = crowd(s, 1, 9)[1] for _, q in crowd(s, 20, 5, 1) do s:kill(q, p) end check("a firework every 20", saw(s, "star") and e.hp < 1e6)
	s, p = street("door") local sizes = {} for i = 1, 3 do s:sendBags(p, 2, false) local k = 0 for _, o in p.bags.list[2].items do k += o.n end sizes[i] = k end local b = p.bags.list[1] check("close, and the third has more", sizes[3] == 3 and p.bags.list[1].big and math.sqrt((b.x - p.x) ^ 2 + (b.z - p.z) ^ 2) < 14, table.concat(sizes, " "))
	s, p = street("four") s:sendBags(p, 2, false) check("four bags", #p.bags.list == 4) p.bags.list[4].land = 0 p.x, p.z = p.bags.list[4].x, p.bags.list[4].z p.bagWait = 0 for _ = 1, 60 do s:bagStep(p, 0.05) end check("and the fourth can be taken", p.bags == nil)
	s, p = street("magnet") s:drop("coin", 20, 0) go(s, 1.2) check("coins fly to you", p.coins > 0) s, p = street({}) s:drop("coin", 20, 0) go(s, 1.2) check("only with the magnet", p.coins == 0)
	s, p = street("snack") p.hp = 50 s:drop("coin", 0, 0) s:step(0.05) check("coins heal", p.hp > 52 and saw(s, "heal"), p.hp)
	s, p = street({}, { life = 1 }) s:hurtPlayer(p, 0, 1e6) check("up again by yourself", not p.down and p.hp > 0 and p.life == 0)
	s, p = street("bubble") go(s, 3.5) check("a bubble", p.bubble and saw(s, "guard")[3] == true) p.hp = p.max s:hurtPlayer(p, 50) check("takes one hit", p.hp == p.max and not p.bubble) p.hurt = 0 s:hurtPlayer(p, 10) check("not two", p.hp < p.max) go(s, 21) check("and comes back", p.bubble == true)
	s, p = street("roll") for _ = 1, 72 do p.x += 1 if p.x > 60 then p.x = -60 p.px = -61 end s:step(0.05) end check("a running start", p.rolling ~= nil and saw(s, "zoom")) e = crowd(s, 1, 1)[1] e.x, e.z = p.x + 3, p.z s:gridUp() p.x += 1 s:step(0.05) check("knocks them over", e.hp < 1e6 and math.abs(e.vx) > 20) go(s, 3) check("standing still ends it", p.rolling == nil and p.moved < 0.1)
	s, p = street("sugar") local was = p.st.speed s:sendBags(p, 1, false) b = p.bags.list[1] b.land = 0 p.x, p.z = b.x, b.z for _ = 1, 40 do s:bagStep(p, 0.05) end check("a sugar rush", p.st.speed > was and p.st.haste >= 1 and saw(s, "sugar")) go(s, 5.2) check("that ends", p.st.speed == was)
	s, p = street("bouncy") e = crowd(s, 1, 4)[1] s:hurtPlayer(p, 5) s:step(0.05) check("whoever hurts you flies", saw(s, "bounce") and math.abs(e.vx) + math.abs(e.vz) > 30)
	s, p = street("lunch") p.hp = p.max * 0.3 s:step(0.05) local meals = 0 for _, o in s.props do meals += o.k == "meal" and 1 or 0 end check("lunch is served", meals == 1)
	s, p = street("echo") e = crowd(s, 1, 5)[1] s:kick(1) local h1 = e.hp e.x, e.z, e.vx, e.vz = 5, 0, 0, 0 go(s, 1.5) check("the move comes twice", e.hp < h1 and saw(s, "again"))
	s, p = street("dance") e = crowd(s, 1, 18)[1] s:kick(1) check("they dance", e.dance > 2 and saw(s, "disco"))
	for _, k in { "pots", "gnome" } do s, p = street(k) crowd(s, 12, 10) go(s, 19) check("help comes: " .. k, k == "pots" and saw(s, "pot") or k == "gnome" and #s.lures > 0) end
	local all = {} for k in T.SIDE do table.insert(all, k) end local thin = true for _, lv in { 6, 10, 0 } do s = Rules.new(lv, 9) s:addPlayer(1, { start = "nail", level = 60, hp = 50, perk = (function() local t = {} for _, k in all do t[k] = true end return t end)() }, 0, 0) for i = 1, 2400 do s.players[1].x = math.sin(i / 40) * 30 s.players[1].z = math.cos(i / 40) * 30 if i % 40 == 0 then s:kick(1) end s:step(0.05) for _, f in s.fx do thin = thin and #f <= 8 end s.fx = {} s.players[1].out = {} end end check("all of them at once, two minutes on three levels", thin)
	s = Rules.new(6, 3) s:addPlayer(1, { start = "nail" }, 0, 0) s:addPlayer(2, { start = "nail", perk = { four = true } }, 5, 0) go(s, 5) check("a friend's choices are their own", s.players[1].perk.four == nil and s.players[2].perk.four)
end
-- on the server
F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 0.5) check("45 old ones on the server", seen.profile.talents == T.convert(45) and #seen.profile.picks == 10, seen.profile.talents)
local coins, at = seen.profile.coins, seen.profile.talents F.ask(F.me, "pick", "quick") run(F, 0.2) check("switched, for free", seen.profile.picks[1] == 2 and seen.profile.coins == coins)
for _, j in { "x", 0 / 0, {}, 3, true } do F.ask(F.me, "pick", j) F.ask(F.me, "talent", j) end F.ask(F.me, "pick") run(F, 0.3) check("junk does nothing", seen.profile.talents == at and seen.profile.coins == coins and #F.errors == 0, F.errors[1])
local cur local make = Rules.new Rules.new = function(...) cur = make(...) return cur end F.ask(F.me, "play", 6) run(F, 1) check("the run knows your choices", cur and cur.players[1].perk.quick and cur.players[1].perk.tenth) F.ask(F.me, "kick") run(F, 6)
F.close() check("saved", F.saved.p1.path == 2 and F.saved.p1.talents == at and F.saved.p1.picks[1] == 2) check("no script errors", #F.errors == 0, F.errors[1])
end
if part == "28" then
-- Standing still: it never wins, there is a warning first, and where the game asks you to stay it is allowed
local F, seen = world({ saved = { p1 = { ver = 2, level = 6, beaten = 5 } } }) local Sh = F.place:GetService("ReplicatedStorage").Shared local D, Pr = F.server(Sh.Data), F.server(Sh.Progress) local Rules = F.server(F.place:GetService("ServerScriptService").Sim)
local H, NOW = D.HARD, 1.8e9
local function game(lv, seed, help) local s = Rules.new(lv, seed, lv) local own = Pr.power(Pr.clean({ ver = 2, level = math.max(1, lv), beaten = math.max(0, lv - 1) }, NOW)) Pr.lend(own, help or 0) return s, s:addPlayer(1, own, 0, 12) end
local function go(s, secs, each) for _ = 1, math.floor(secs * 20 + 0.5) do if s.over then break end s:step(0.05) if each then each(s.fx) end s.fx = {} for _, p in s.players do p.out = {} end end end
local function camps(fx) local n = 0 for _, f in fx do if f[1] == "camp" then n += 1 end end return n end
-- a still player loses, also with all the help there is, in every kind of level
for _, lv in { 1, 2, 3, 5, 7, 9, 14, 20, 34, 45, 60 } do
	local won, long = 0, 0
	for seed = 1, 3 do local s = game(lv, seed, seed == 3 and 5 or 0) go(s, 200) won += (s.won or not s.over) and 1 or 0 long = math.max(long, s.t) end
	check(`standing still loses level {lv}`, won == 0 and long < (lv == 1 and 45 or 75), math.floor(long))
end
do local s = game(1, 5) go(s, 100) check("on the first level you have time to notice", s.t > 18 and s.t < 40, math.floor(s.t)) end
do local s = game(0, 4) go(s, 200) check("All night does not go on by itself either", s.over and s.t < 90, math.floor(s.t)) local q = Rules.new(-1, 3, 10, 20000) q:addPlayer(1, Pr.power(Pr.clean(nil, NOW)), 0, 12) go(q, 120) check("nor the daily challenge", q.over and not q.won, math.floor(q.t)) end
-- a camper gets the warning first: nobody else is on the street here
local function alone(lv, seed) local s, p = game(lv, seed) s.director = function() end return s, p end
do
	local s, p = alone(10, 1) local told, hit, r, id
	go(s, 12, function(fx) for _, f in fx do if f[1] == "camp" and not told then told, r, id = s.t, f[5], f[6] check("seven values at most", #f <= 8) end end if not hit and p.hp < p.max then hit = s.t end end)
	check("three seconds, then a warning", told and told >= H.wait and told < H.wait + 0.3 and id == 1, told) check("then the tyre, not before", hit and hit - told >= H.fall - 0.06 and hit - told < H.fall + 0.2, hit)
	local most = p.max * 0.35 local was, took = nil, {}
	s, p = alone(10, 1) was = p.hp go(s, 12, function() if p.hp < was then table.insert(took, was - p.hp) end was = p.hp end)
	check("every next one is harder", #took >= 3 and took[2] > took[1] and took[3] > took[2], #took) check("but never half of your health", took[1] < most / 2 and math.max(table.unpack(took)) <= most)
	local a, b = alone(1, 1) local first go(a, 8, function() if not first and b.hp < b.max then first = (b.max - b.hp) / b.max end end) check("softer on the first level", first and first < took[1] / p.max * 0.5, first)
end
do
	local s, p = alone(10, 1) go(s, 20, function(fx) if camps(fx) > 0 then p.x += 15 end end) check("a few steps away and it misses", p.hp == p.max and (p.campN or 0) > 0)
	s, p = alone(10, 1) local n, way = 0, 1 go(s, 20, function(fx) p.x += way if math.abs(p.x) > 40 then way = -way end n += camps(fx) end) check("who walks is left alone", n == 0, n)
	s, p = alone(10, 1) n = 0 go(s, 12, function(fx) p.x = math.floor(s.t * 4) % 2 * 3 n += camps(fx) end) check("wiggling is standing still", n >= 3, n)
end
-- moving a little is no way out either: one part of the street gets a whole load
do
	local function part(how, secs) local s, p = alone(10, 1) local one, all, most = 0, 0, 0 go(s, secs, function(fx) p.hp = p.max how(s, p) local c = 0 for _, f in fx do if f[1] == "camp" then if f[7] then c += 1 else one += 1 end end end if c > 0 then all += 1 most = math.max(most, c) end end) return one, all, most, s, p end
	local one, all, most, s = part(function(s, p) p.x = math.sin(s.t * 1.5) * 11 end, 30) check("to and fro: loads of tyres", one == 0 and all >= 6 and most == H.loads + 1, all) check("and a tougher crowd", s:bored() > 5, s:bored())
	one, all = part(function(s, p) p.x, p.z = math.sin(s.t * 1.5) * 12, math.cos(s.t * 1.5) * 12 end, 30) check("round and round: the same", one == 0 and all >= 6, all)
	one, all, most, s = part(function(s, p) p.x, p.z = math.sin(s.t * 0.4) * 45, math.cos(s.t * 0.4) * 45 end, 30) check("through the whole street: nothing", one == 0 and all == 0 and s:bored() == 1, all)
	local s, p = alone(10, 1) local was, least, hits = nil, 1e9, 0 go(s, 18, function() p.x = math.sin(s.t * 1.5) * 11 if was and p.hp < was then hits += 1 least = math.min(least, p.hp / p.max) end was = p.hp end) check("a load hits you once, not eight times", hits >= 1 and hits <= 4 and least > 0.2, `{hits} {least}`)
	-- zombies cut you off
	s, p = alone(10, 1) go(s, 2, function() p.x += 1 end) local e = s:spawn("walker", p.x, 40) e.id = 3 local x = s:ahead(e, p, 28) check("some go to where you will be", x and x > p.x + 15 and x < p.x + 25, x) e.id = 4 check("the others come straight", s:ahead(e, p, 28) == nil)
	local front = 0 for _ = 1, 200 do local x = s:spot(34, 56, true) front += x > p.x and 1 or 0 end check("and new ones can come from the front", front > 150, front)
end
-- where the game asks you to stay
do
	local s, p = game(3, 2) local n, lit = 0, 0 go(s, 60, function(fx) p.hp = p.max if s.job then p.x, p.z = s.job.x + math.sin(s.t * 1.5) * 8, s.job.z + math.cos(s.t * 1.5) * 8 end n += camps(fx) end) check("who walks around a lantern is left alone", n == 0 and s.done >= 2, n)
	s, p = game(3, 2) n = 0 go(s, 30, function(fx) p.hp = p.max if s.job then p.x, p.z = s.job.x + 4, s.job.z end n += camps(fx) end) check("who stands at it is not", n >= 3, n)
	s, p = game(7, 2) n = 0 go(s, 25, function(fx) p.hp = p.max p.x, p.z = 6, 0 n += camps(fx) end) check("nor is anybody safe at the lemonade stand", n >= 8 and s.job.k == "stand", n) check("but the crowd gets tougher there", s:bored() > 2, s:bored()) p.x = -14 go(s, 0.1) check("until you walk to the other side", s:bored() == 1, s:bored())
	s, p = alone(20, 2) n = 0 s.hushed = { e = { T = { dmg = 1 } }, x = 0, z = 12, from = -9, to = 1e9, fined = {} } go(s, 10, function(fx) n += camps(fx) end) check("nor when the librarian said shh", n == 0)
	s, p = alone(10, 2) n = 0 s.fav = { k = "lamp", x = 0, z = 12 } go(s, 10, function(fx) n += camps(fx) end) check("nor under the broken lamp", n == 0)
	s, p = game(7, 3) s:addPlayer(2, p.own, 90, 90) s.director = function() end local q = s.players[2] go(s, 15, function() p.hp, q.hp = p.max, q.max q.x = 90 - s.t * 5 % 60 end) check("a friend who walks keeps the crowd as it is", s:bored() == 1)
end
do local won = 0 for seed = 1, 3 do local s, p = game(7, seed) for i = 2, 3 do s:addPlayer(i, p.own, i * 4 - 8, 12) end go(s, 120) won += (s.won or not s.over) and 1 or 0 end check("three friends who never move lose too", won == 0, won) end
-- a job does not do itself
for _, lv in { 3, 9 } do local s, p = game(lv, 2) go(s, 160, function() p.hp = p.max end) check(`nobody does the job of level {lv} for you`, not s.won and s:progress() < 0.1, s:progress()) end
-- nothing knocks you over in one go
do local s, p = alone(20, 1) p.safe = 0 s:hurtPlayer(p, 1e6) check("one hit is never the end", p.hp > p.max * 0.5 and not p.down, p.hp / p.max) end
-- bags and old zombies
do
	local s, p = game(5, 1) local near = 1e9 for _, at in { { 101, 101 }, { -101, 101 }, { 101, 0 }, { 0, -101 }, { 101, -101 } } do p.x, p.z = at[1], at[2] for _ = 1, 30 do s:sendBags(p, 1, false) for _, b in p.bags.list do near = math.min(near, math.sqrt((b.x - p.x) ^ 2 + (b.z - p.z) ^ 2)) end end end check("no bag lands on your head, not even in a corner", near > 6, near) p.bags = nil
	local was = p.st.atk s:give(p, { type = "item", k = "shoes", n = 2 }) check("every thing from a bag makes you stronger", math.abs(p.st.atk / was - 1 - 2 * (H.bag + H.soon)) < 1e-6)
	local e = s:spawn("walker", 50, 50) check("a new zombie walks as always", s:hurry(e, 8) == 8) s.t += H.calm + 10 check("one that waited is faster", s:hurry(e, 8) > 12) s.t += 100 check("up to a point", s:hurry(e, 8) == H.top) local b = s:spawn("foreman", 40, 40) b.born = -99 check("bosses keep their pace", s:hurry(b, 10) == 10)
	check("a nail gun is always there", Rules.new(5, 1):addPlayer(1, { start = "mine", startLevel = 2, level = 5 }, 0, 0).inv.nail == 1)
end
-- and in the real game: the message arrives
do
	local got = 0 F.place:GetService("ReplicatedStorage").Msg.OnClientEvent:Connect(function(what, a) if what == "fx" then got += camps(a) end end)
	F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 0.5) F.ask(F.me, "play", 5) run(F, 9) check("the player hears about it", got >= 1, got) run(F, 60) check("and the run is lost", seen.over and seen.over.won == false) check("no script errors", #F.errors == 0, F.errors[1])
end
end
if part == "30" then
-- Six more: the mutt, the bin gobbler, the compost heap, the angler, Floaty and the lamp post
local F = world() local Rules = F.server(F.place:GetService("ServerScriptService").Sim) local Sh = F.place:GetService("ReplicatedStorage").Shared local D, Models = F.server(Sh.Data), F.server(Sh.Models)
local SIX = { "mutt", "gobbler", "heap", "angler", "floaty", "lamppost" }
local function fresh(lv) local s = Rules.new(lv, 7) s:addPlayer(1, { start = "nail", hp = 5000 }, 0, 0) s.director = function() end s.weapons = function() end s.t = 5 s.map = { blocks = {} } s.players[1].safe = 0 return s, s.players[1] end
local function steps(s, n, each) for _ = 1, n do if each then each() end s:step(0.05) end end
local function count(s, what, x) local n = 0 for _, f in s.fx do if f[1] == what and (x == nil or f[2] == x) then n += 1 end end return n end
local function put(s, k, x, z, opt) local e = s:spawn(k, x, z, opt) e.rise, e.act = 0, 0 return e end
local function away(ax, az, bx, bz) return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2) end
-- mutt
do local s, p = fresh(30) put(s, "mutt", 25, 0) check("they come in threes", #s.foes == 3) local near, turned, was, winds = 99, 0, nil, 0
	steps(s, 60, function() p.hp = p.max for _, e in s.foes do e.rise = 0 e.act = 9 near = math.min(near, away(e.x, e.z, 0, 0)) end local a = math.atan2(s.foes[1].x, s.foes[1].z) turned += was and math.abs((a - was + math.pi) % (2 * math.pi) - math.pi) or 0 was = a end) check("they run circles around you", near > 5 and turned > 1.5, turned)
	for _, e in s.foes do e.act = 0 end s.foes[1].pack.t = 0 steps(s, 1) for _, e in s.foes do winds += e.wind and 1 or 0 end check("one at a time crouches, with a line", winds == 1 and count(s, "warn", "line") == 1, winds) end
for _, aside in { false, true } do local s, p = fresh(30) local e = put(s, "mutt", 10, 0, { mate = true }) e.pack, e.way = { t = 0 }, 1 steps(s, 1) local hp, x = p.hp, e.x steps(s, 13) check("nothing during the warning", p.hp == hp and math.abs(e.x - x) < 0.1) if aside then p.z = 9 end steps(s, 12) check(aside and "aside: it misses and sees stars" or "stay and it bites", (p.hp == hp) == aside and ((e.dizzy or 0) > 0) == aside) end
do local s, p = fresh(30) local e = put(s, "mutt", 10, 0, { mate = true }) e.pack, e.way = { t = 0 }, 1 steps(s, 2) s:gridUp() s:shove(e, 1, 0, 60, 0) steps(s, 6) check("kicked off its line: no jump", e.wind == nil and e.ride == nil and (e.dizzy or 0) > 0) end
-- gobbler
do local s, p = fresh(30) local e = put(s, "gobbler", 40, 0) steps(s, 20) check("far away it hops nearer", e.x < 36, e.x) e.x, e.z, e.wait = 12, 0, -1.4 steps(s, 3) local x, hp = e.x, e.hp steps(s, 20) check("near you it stands like a bin", math.abs(e.x - x) < 0.01 and count(s, "warn") == 0) s:gridUp() s:hit(e, 10, nil) check("shut: hardly a scratch", math.abs(hp - e.hp - 2) < 0.01, hp - e.hp)
	p.x = e.x - 5 steps(s, 1) check("too close: a line first", count(s, "warn") == 1 and e.wind ~= nil) local php = p.hp steps(s, 10) check("not yet", p.hp == php) steps(s, 4) check("then it bites", p.hp < php and count(s, "chomp") == 1) hp = e.hp s:gridUp() s:hit(e, 10, nil) check("open: more than usual", hp - e.hp > 14, hp - e.hp) steps(s, 30) check("it stays open for a while", e.soft > 1) steps(s, 25) check("and shuts again", e.soft < 1) end
do local s, p = fresh(30) local e = put(s, "gobbler", 6, 0) steps(s, 1) p.z = 12 local hp = p.hp steps(s, 14) check("step aside and it bites the air", p.hp == hp and e.soft > 1) end
-- heap
do local s, p = fresh(30) local e = put(s, "heap", 20, 0) local hp = e.max s:gridUp() s:kill(e, p) steps(s, 1) check("three small ones", #s.foes == 3 and s.foes[1].k == "heap" and s.foes[1].max < hp / 4 and s.foes[1].sp > e.sp * 1.8 and s.foes[1].T.xp < e.T.xp, #s.foes) check("counted once in the album", p.album.heap == 1) for _, q in table.clone(s.foes) do s:gridUp() s:kill(q, p) end steps(s, 1) check("and that is all", #s.foes == 0 and p.album.heap == 1) end
do local s, p = fresh(30) for i = 1, 126 do put(s, "walker", 60, i % 30) end local e = put(s, "heap", 20, 0) s:gridUp() s:kill(e, p) check("not when the street is full", #s.foes == 127, #s.foes) end
-- angler
do local s, p = fresh(30) local e = put(s, "angler", 22, 0) steps(s, 1) check("he marks a line", count(s, "warn", "line") == 1) local hp = p.hp steps(s, 16) check("nothing yet", p.hp == hp and p.x == 0) steps(s, 14) check("pulled in", p.hp < hp and p.x > 10 and p.x < 16 and count(s, "tug") == 1, p.x) check("where that ends is known", p.put ~= nil and math.abs(p.put.x - p.x) < 0.1) end
do local s, p = fresh(30) local e = put(s, "angler", 22, 0) steps(s, 1) p.z = 8 local hp = p.hp steps(s, 21) check("a miss: he winds it back", p.hp == hp and p.x == 0 and e.soft == 2 and count(s, "act") == 2) hp = e.hp s:gridUp() s:hit(e, 5, nil) check("twice as much meanwhile", math.abs(hp - e.hp - 10) < 0.01) local x = e.x steps(s, 20) check("he stands there", math.abs(e.x - x) < 0.01) steps(s, 30) check("until it is done", e.soft == nil) end
do local s, p = fresh(30) p.x = 20 s.map = { blocks = { { 10, 0, 3 } } } s:step(0.001) s:tug(p, { id = 1, x = 0, z = 0, r = 1.6 }) steps(s, 12) check("not through a car", p.x > 14 and p.x < 15.5, p.x) end
do local s, p = fresh(30) s.map = { blocks = { { 10, 0, 3 } } } local e = put(s, "angler", 22, 0) steps(s, 3) check("nor does he throw through one", count(s, "warn") == 0) end
do local s, p = fresh(30) local e = put(s, "angler", 22, 0) steps(s, 15) p.safe = 9 steps(s, 15) check("safe is safe", p.x == 0) p.safe, p.dash = 0, nil s:tug(p, e) p.dash, p.ran = 1, {} steps(s, 2) check("a dash gets you loose", p.tug == nil and p.x < 0.1, p.x) end
-- floaty
do local s, p = fresh(30) local e = put(s, "floaty", 14, 0) steps(s, 1) check("a circle first", count(s, "warn", "circle") == 1 and count(s, "wet") == 1) local hp = p.hp steps(s, 22) check("nothing yet", p.hp == hp) steps(s, 5) check("then you are wet, and slow", p.hp < hp and p.slow > 0) s.map = { blocks = { { 14, 0, 4 } } } e.x, e.z = 14, 0 steps(s, 1) check("floats over a car", away(e.x, e.z, 14, 0) < 1.5, away(e.x, e.z, 14, 0)) end
do local s, p = fresh(30) local e = put(s, "floaty", 9, 0) s:gridUp() s:hit(e, e.max * 0.55, nil) check("half hurt: down it comes", not e.fly and e.dizzy > 2 and count(s, "unfly") == 1) e.hp = e.max steps(s, 1) check("patched up it stays down", not e.fly) local x = e.x steps(s, 20) check("dazed", math.abs(e.x - x) < 0.01) steps(s, 60) check("then it crawls", e.x < 6, e.x) end
do local s, p = fresh(30) s.weapons = nil local ok_, bad_ = true, {} for k in D.WEAPONS do for _, path in { 0, 1, 2 } do local q, a = fresh(30) q.weapons = nil q.players[1].inv = { [k] = 5 } q.players[1].evo = { [k] = path > 0 and path or nil } q:stats(q.players[1]) local all = {} for i = 1, 6 do local e = put(q, "floaty", math.sin(i) * 9, math.cos(i) * 9) e.max *= 100 e.hp = e.max table.insert(all, e) end steps(q, 20 * 12, function() a.safe, a.hp = 9, a.max end) local hit = false for _, e in all do hit = hit or e.hp < e.max end if not hit then ok_ = false table.insert(bad_, k .. path) end end end check("every weapon reaches it", ok_, table.concat(bad_, " ")) end
-- lamp post
do local s, p = fresh(30) local L, a, b = put(s, "lamppost", 60, 0), put(s, "walker", 60, 8), put(s, "walker", 60, 50) for _, e in { a, b } do e.sp, e.side = 8, 0 end steps(s, 6) local ax, az, bx, bz = a.x, a.z, b.x, b.z steps(s, 5) local fast = away(a.x, a.z, ax, az) / away(b.x, b.z, bx, bz) check("quicker in the light", fast > 1.15 and fast < 1.35, fast) a.hp, a.max, b.hp, b.max = 100, 100, 100, 100 s:hit(a, 10, nil) s:hit(b, 10, nil) check("and tougher", math.abs(100 - a.hp - 6) < 0.01 and math.abs(100 - b.hp - 10) < 0.01, a.hp)
	local L2 = put(s, "lamppost", 60, 4) steps(s, 6) a.hp = 100 s:hit(a, 10, nil) check("two lamps are not brighter", math.abs(a.hp - 94) < 0.01, a.hp) L2.dead = true steps(s, 1) s:gridUp() s:kill(L, p) a.hp = 100 s:hit(a, 10, nil) check("beaten: the light is out", math.abs(a.hp - 90) < 0.01 and count(s, "dark") == 1, a.hp)
	local q = fresh(44) q.L.mix = { lamppost = 1 } put(q, "lamppost", 50, 0) put(q, "lamppost", 50, 20) check("never more than two", q:pickKind() == "walker") end
-- where they turn up, album, tips, models
do local first, boss = {}, false for lv, L in ipairs(D.LEVELS) do for k in L.mix or {} do first[k] = first[k] or lv if L.goal == "boss" and table.find(SIX, k) then boss = true end end end local at = { mutt = 11, gobbler = 14, heap = 24, angler = 33, floaty = 37, lamppost = 44 } local ok_ = not boss for k, lv in at do ok_ = ok_ and first[k] == lv end check("each on its own level, none with a boss", ok_) local seen_, once = {}, true for _, q in D.DEBUTS do once = once and not seen_[q[1]] and D.LEVELS[q[1]].goal ~= "boss" seen_[q[1]] = true end check("one at a time", once) check("the Street page says so", D.nextNew(11).name == "Mutt" and D.nextNew(14).name == "Bin Gobbler" and D.nextNew(44).name == "Lamp Post")
	local inAlbum, night = {}, {} for _, e in D.ALBUM do inAlbum[e[1]] = true end for _, q in D.NIGHT_MIX do night[q[2]] = true end local all, plain = true, true for _, k in SIX do all = all and inAlbum[k] and night[k] plain = plain and Models.list[k] and #Models.list[k] >= 20 and #Models.list[k] <= 29 if not (Models.list[k] and #Models.list[k] >= 20 and #Models.list[k] <= 29) then print("pieces", k, Models.list[k] and #Models.list[k]) end end check("in the album and in the night", all) check("a plain model of 20 to 29 parts", plain)
	local gone = {} for _, k in SIX do if not Sh.Mesh:FindFirstChild(k) then table.insert(gone, k) end end check("a smooth model for all six", #gone == 0, table.concat(gone, " ")) end
-- a street full of them, two players, on a real level
local function crowd(list) local s = Rules.new(44, 3) for i = 1, 2 do s:addPlayer(i, { start = "nail", hp = 1e7 }, i * 4, 0) end s.L.mix = {} for _, k in list do s.L.mix[k] = 1 end local rng, most, ok_, long = F.env.Random.new(4), 0, true, 0 for i = 1, 20 * 60 do for _, p in s.players do p.hp, p.x, p.z = p.max, math.clamp(p.x + rng:NextNumber() * 2 - 1, -60, 60), math.clamp(p.z + rng:NextNumber() * 2 - 1, -60, 60) end s:step(0.05) most = math.max(most, #s.foes) for _, f in s.fx do long = math.max(long, #f - 1) for _, v in f do if v ~= v then ok_ = false end end end for _, e in s.foes do ok_ = ok_ and math.abs(e.x) <= D.HALF and math.abs(e.z) <= D.HALF end s.fx = {} end return most, ok_ and long <= 8 and not s.over end
do local plain = crowd({ "courier", "trolley", "paster", "washer", "ladder", "hush" }) local most, ok_ = crowd(SIX) check("a full street of them, and no fuller than with the older ones", ok_ and most <= plain + 8, `{most} {plain}`) end
-- the real game: the device did not do it, so the server puts you there
do local make, cur = Rules.new, nil Rules.new = function(...) cur = make(...) return cur end F.me = F.addPlayer("One", 1) F.ask(F.me, "hello") run(F, 0.5) F.ask(F.me, "play", 1) run(F, 4) local p = cur.players[1] cur.director, cur.weapons = function() end, function() end table.clear(cur.foes) local r = F.me.Character.HumanoidRootPart
	r.CFrame = roblox.CFrame.new(0, 3.5, 30) run(F, 0.2) p.safe = 0 cur:tug(p, { id = 1, x = 0, z = 0, r = 1.6 }) run(F, 0.6) check("first the device gets a chance", math.abs(r.Position.Z - 30) < 0.1, r.Position.Z) run(F, 1.2) check("then the server does it", math.abs(r.Position.Z - 17) < 1, r.Position.Z)
	r.CFrame = roblox.CFrame.new(0, 3.5, 30) run(F, 0.2) p.safe = 0 cur:tug(p, { id = 1, x = 0, z = 0, r = 1.6 }) run(F, 0.5) r.CFrame = roblox.CFrame.new(0, 3.5, 17) run(F, 0.1) r.CFrame = roblox.CFrame.new(0, 3.5, 40) run(F, 1.2) check("who got there may walk on", math.abs(r.Position.Z - 40) < 0.1, r.Position.Z) end
F.close() check("no script errors", #F.errors == 0, F.errors[1])
end
if part == "40" or part == "41" then
-- 40: Old Crookwood and Old Slobber, every move. 41: where they turn up, and the real game with a player in it
local F, seen = world({ saved = { p1 = { ver = 2, level = 60, beaten = 60, enc = { 60, 29 } } } }) local Sh = F.place:GetService("ReplicatedStorage").Shared local Rules, D, X, Models = F.server(F.place:GetService("ServerScriptService").Sim), F.server(Sh.Data), F.server(Sh.Extra), F.server(Sh.Models)
local function fresh(k, x, z, n) -- one boss, players in the middle, nothing else on the street
	local s = Rules.new(30, 7)
	for i = 1, n or 1 do s:addPlayer(i, { start = "nail", hp = 5000 }, 0, (i - 1) * 30) s.players[i].safe = 0 end
	s.director, s.weapons, s.campStep, s.map = function() end, function() end, function() end, { blocks = {} } s.t = 5
	local e = s:spawn(k, x, z) e.rise, e.act, e.sp, e.r = 0, 0, 0, e.T.r s.boss = e
	return s, s.players[1], e
end
local function steps(s, secs, each) for _ = 1, math.floor(secs * 20 + 0.5) do for _, p in s.players do p.hurt, p.out = 0, {} end if each then each() end s:step(0.05) end end
local function count(s, what, x) local n = 0 for _, f in s.fx do if f[1] == what and (x == nil or f[2] == x) then n += 1 end end return n end
local function props(s, k) local l = {} for _, o in s.props do if o.k == k then table.insert(l, o) end end return l end
local function far(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) end
local function turn(e, k) e.turn, e.act, e.hold = table.find(e.T.moves, k) - 1, 0, 0 end
if part == "40" then
-- the roots
do
	local s, p, e = fresh("oak", 0, 30) turn(e, "roots") steps(s, 0.1) check("roots: ten marked lines", count(s, "warn", "line") == 10) local hp = p.hp steps(s, 0.7) check("nothing before the time is up", p.hp == hp) steps(s, 0.6) check("then they come up", count(s, "roots") == 10 and p.hp < hp)
	s, p, e = fresh("oak", 0, 30) turn(e, "roots") steps(s, 0.1) p.x, p.z = 0, 41 hp = p.hp steps(s, 1.5) check("behind the tree it is safe", p.hp == hp)
end
-- the acorns
do
	local s, p, e = fresh("oak", 40, 0) turn(e, "acorns") steps(s, 0.1) check("acorns: nine marked circles", count(s, "warn", "circle") == 9 and count(s, "nut") == 9) local hp = p.hp p.x, p.z = -60, 60 steps(s, 2.2) check("walk away and they miss", p.hp == hp and count(s, "slam") == 9)
	local l = props(s, "acorn") check("three stay", #l == 3 and count(s, "nutstay") == 3, #l) p.x, p.z = l[1].x, l[1].z local eh = e.hp e.act = 99 steps(s, 0.6) check("run into one and it flies", count(s, "nutgo") >= 1) p.x, p.z = -60, 60 steps(s, 2.4) check("back at the tree", count(s, "nuthit") >= 1 and math.abs((eh - e.hp) / e.max / count(s, "nuthit") - 0.025) < 0.001, (eh - e.hp) / e.max)
	for _, k in { "kick", "dash", "gnome", "brolly" } do s, p, e = fresh("oak", 40, 0) turn(e, "acorns") steps(s, 0.1) p.x, p.z = -60, 60 steps(s, 2.2) e.act = 99 local o = props(s, "acorn")[1] p.x, p.z = o.x + 7, o.z p.move, p.kickT = k, 0 s:kick(1) check("the move sends it off too: " .. k, o.go == true) end
	s, p, e = fresh("oak", 40, 0) turn(e, "acorns") steps(s, 0.1) p.x, p.z = -60, 60 steps(s, 2.2) e.act = 99 steps(s, 8) check("nobody comes: they are gone", #props(s, "acorn") == 0)
	s, p, e = fresh("oak", 40, 0) s.L.goal = "night" turn(e, "acorns") steps(s, 0.1) p.x, p.z = -60, 60 steps(s, 2.2) e.act, e.hp = 99, 1 for _, o in props(s, "acorn") do s:kickNut(o) end steps(s, 2) check("the last blow may be an acorn", e.dead and s.boss == nil and #props(s, "acorn") == 0)
end
-- the saplings
do
	local s, p, e = fresh("oak", 40, 0) turn(e, "saplings") steps(s, 1) local l = props(s, "sapling") check("four saplings", #l == 4 and count(s, "sprout") == 4, #l) e.act = 99 check("not under your feet", far(l[1], p) > 4) p.x, p.z = l[1].x, l[1].z steps(s, 0.1) check("stamp on one", #props(s, "sapling") == 3 and count(s, "stamped") == 1 and #s.foes == 1) p.x, p.z = -80, 80 steps(s, 2) check("they grow", props(s, "sapling")[1].a > 40 and #s.foes == 1, props(s, "sapling")[1].a) steps(s, 2.8) check("too late: two zombies out of each", #s.foes == 7 and count(s, "sprung") == 3 and #props(s, "sapling") == 0, #s.foes)
	s, p, e = fresh("oak", 40, 0) s.L.goal = "night" turn(e, "saplings") steps(s, 1) s:gridUp() s:kill(e, p) steps(s, 0.2) check("without the tree they wither", #props(s, "sapling") == 0 and #s.foes == 0)
end
-- the tongue
do
	local s, p, e = fresh("slobber", 0, 34) turn(e, "tongue") steps(s, 0.1) check("the tongue: one marked line", count(s, "warn", "line") == 1) local hp = p.hp steps(s, 0.6) check("not before", p.hp == hp and count(s, "tongue") == 0) steps(s, 0.25) check("caught: a small bite", p.hp < hp and hp - p.hp < e.T.dmg * s.L.dmg * 0.46 and p.pull ~= nil, hp - p.hp) steps(s, 0.7) check("and pulled in", p.pull == nil and far(p, e) < 11 and far(p, e) > e.r + 2, far(p, e)) check("with a moment to get away", p.safe > 0 and (e.stuck or 0) < s.t)
	s, p, e = fresh("slobber", 0, 34) turn(e, "tongue") steps(s, 0.1) p.x = 12 hp = p.hp steps(s, 0.9) check("step aside and it is stuck", p.hp == hp and p.pull == nil and count(s, "tongue") == 1 and e.stuck > s.t) p.st.crit = 0 s:gridUp() local a = e.hp s:hit(e, 100) check("twice as much now", math.abs(a - e.hp - 200) < 0.01, a - e.hp) p.x = 40 local z = e.z e.sp = 9 steps(s, 1.7) check("it cannot walk", math.abs(e.z - z) < 0.01) steps(s, 0.5) a = e.hp s:hit(e, 100) check("two seconds, no longer", math.abs(a - e.hp - 100) < 0.01, a - e.hp)
	s, p, e = fresh("slobber", 0, 34) turn(e, "tongue") steps(s, 0.1) p.safe = 2 steps(s, 0.9) check("on the skateboard it misses", p.pull == nil and e.stuck ~= nil)
	s, p, e = fresh("slobber", 0, 34) turn(e, "tongue") steps(s, 0.1) p.shell = true hp = p.hp steps(s, 0.9) check("a shell holds", p.pull == nil and p.hp == hp and e.stuck == nil)
	s, p, e = fresh("slobber", 0, 34, 2) turn(e, "tongue") s.players[2].x, s.players[2].z = 0, 4 e.turn = 0 steps(s, 1) local one, two = s.players[1], s.players[2] check("only the nearest of two", (one.pull ~= nil) ~= (two.pull ~= nil)) s.L.goal = "night" s:kill(e, p) steps(s, 0.1) check("beaten: it lets go", one.pull == nil and two.pull == nil)
end
-- the belly flop
do
	local s, p, e = fresh("slobber", 0, 34) turn(e, "flop") steps(s, 0.1) check("the flop: a growing circle", count(s, "warn", "circle") == 1 and s.fx[#s.fx - 0][1] ~= "belly") local hp = p.hp steps(s, 1.4) check("it is in the air", e.air ~= nil and p.hp == hp and far(e, p) < 25) steps(s, 0.4) check("and lands where you stood", e.air == nil and far(e, { x = 0, z = 0 }) < 1 and p.hp < hp and count(s, "belly") == 1, far(e, p))
	s, p, e = fresh("slobber", 0, 34) turn(e, "flop") steps(s, 0.2) p.x = 15 hp = p.hp steps(s, 1.6) check("out of the circle", p.hp == hp and count(s, "belly") == 1) check("then the ring is marked", count(s, "warn", "circle") == 11) steps(s, 0.9) check("stay and it gets you", p.hp < hp and count(s, "wave") >= 1)
	for what, x in { ["walk in behind it"] = 9.8, ["or far enough out"] = 23 } do s, p, e = fresh("slobber", 0, 34) turn(e, "flop") steps(s, 0.2) p.x = 15 hp = p.hp steps(s, 1.7) p.x = x e.act = 99 steps(s, 1, function() e.bite = 9 end) check(what, p.hp == hp and count(s, "wave") >= 1) end
end
-- the slime
do
	local s, p, e = fresh("slobber", 0, 11) turn(e, "spew") steps(s, 0.1) local n = count(s, "warn", "circle") check("the slime: a fan of circles", n == 8, n) local hp = p.hp steps(s, 0.6) check("announced", p.hp == hp and #props(s, "slime") == 0) steps(s, 0.6) local l = props(s, "slime") check("it stays", #l == 8 and #l == count(s, "slime")) e.act = 99
	p.x, p.z = l[1].x, l[1].z local w = s:spawn("walker", l[2].x, l[2].z) w.rise, w.sp, w.bite = 0, 0, 9 steps(s, 0.1) check("slow players, slow zombies", p.slow > 0 and (w.glued or 0) > 0) p.x = 60 steps(s, 0.5) check("not outside", p.slow == 0) steps(s, 7) check("and it dries up", #props(s, "slime") == 0)
end
-- a whole fight with each of them: every move, always announced, also with friends and for a long time
for _, k in { "oak", "slobber" } do for n = 1, 3, 2 do
	local s, _, e = fresh(k, 25, 0, n) e.sp = e.T.sp local seen, most, long, ok_, warned, first, rng = {}, 0, 0, true, false, false, F.env.Random.new(n)
	for i = 1, 20 * 60 do for _, p in s.players do p.hp, p.x, p.z = p.max, math.clamp(p.x + rng:NextNumber() * 2.4 - 1.2, -60, 60), math.clamp(p.z + rng:NextNumber() * 2.4 - 1.2, -60, 60) p.out = {} end if i == 400 then e.hp = e.max * 0.45 end s:step(0.05) most = math.max(most, #s.props)
		for _, f in s.fx do long = math.max(long, #f - 1) for _, v in f do ok_ = ok_ and v == v end if f[1] == "act" and f[2] == e.id then seen[f[3]] = true end warned = warned or f[1] == "warn" end if not warned and far(s.players[1], e) > e.r + 3 and s.players[1].hp < s.players[1].max then first = true end s.fx = {} if s.over then ok_ = false break end end
	local all = true for _, m in e.T.moves do all = all and seen[m] end check(`{k}, {n} players: every move, always announced`, all and warned and not first and ok_ and e.angry and long <= 7 and most < 40 and #s.foes < 130, most)
end end
else
-- where they turn up
check("second and fourth in All night", D.NIGHT_BOSSES[2] == "oak" and D.NIGHT_BOSSES[4] == "slobber" and #D.NIGHT_BOSSES == 14)
do local got, ok_ = {}, true for m = 1, 40 do local s = Rules.new(0, m) s:addPlayer(1, {}, 0, 0) s.t, s.minute = m * 60 + 1, m - 1 s:night(0.05) if s.boss then ok_ = ok_ and s.boss.max > 0 and (s.pal ~= nil) == (m > 28) table.insert(got, s.boss.k) end end check("a boss every second minute, in pairs after everybody had a turn", ok_ and #got == 20 and got[2] == "oak" and got[4] == "slobber" and table.find(got, "oak", 15), table.concat(got, " ")) end
do local ok_ = true for lv, L in ipairs(D.LEVELS) do ok_ = ok_ and L.boss ~= "oak" and L.boss ~= "slobber" and (L.boss == nil or X.encore(lv, 1).L.boss == L.boss) for n = 2, 5 do local b = L.boss and X.encore(lv, n).L.boss if L.boss then ok_ = ok_ and b == (lv == 30 and "oak" or lv == 50 and "slobber" or L.boss) and D.goalText(lv, n) == "Beat " .. D.FOES[b].boss end end end check("the first round and encore 1 keep their bosses, later 30 and 50 have the new ones", ok_ and D.goalText(30) == "Beat Madame Honeywax" and D.goalText(50) == "Beat Auntie Purl") end
for lv, k in { [30] = "oak", [50] = "slobber" } do local s = Rules.new(lv, 3, nil, nil, X.encore(lv, 2)) local p = s:addPlayer(1, {}, 0, 0) s.director = nil s.t = 100 s:step(0.05) check(`encore 2, level {lv}: {D.FOES[k].boss}`, s.boss and s.boss.k == k and s.pal == nil and select(2, s:progress()) == D.FOES[k].boss) s:gridUp() s:kill(s.boss, p) check("and that is the end", s.over and s.won and p.album[k] == 1) end
-- models, album, statue
local C, Pr = F.server(Sh.Corner), F.server(Sh.Progress)
for _, k in { "oak", "slobber" } do check(`{k}: a plain model of at most 45 parts`, #Models.list[k] <= 45 and #Models.list[k] > 20, #Models.list[k]) local inA = false for _, e in D.ALBUM do inA = inA or e[1] == k end local P = Pr.clean({ ver = 2, level = 9, album = { [k] = 1 } }, 1.8e9) check(`{k}: album, stamp and statue`, inA and Pr.stamp(P, k) == 1 and C.has(P, "st_" .. k) and not C.has(Pr.clean({ ver = 2, level = 9 }, 1.8e9), "st_" .. k)) end
for _, k in { "acorn", "sapling", "slime" } do check(k .. " can be drawn and sent", #Models.list[k] > 0 and D.KIND_ID[k] < 256) end
-- the real game: a server and a player, All night with each of them
do
	local cur local make = Rules.new Rules.new = function(...) cur = make(...) return cur end
	local G = F G.me = G.addPlayer("One", 1) G.runClient() for _ = 1, 5 do G.step(1 / 30) end G.ask(G.me, "hello") run(G, 0.3)
	G.ask(G.me, "play", 2030) run(G, 1) check("encore 2 starts, and says who waits", seen.start and seen.start.level == 30 and seen.start.encore == 2 and cur.L.boss == "oak")
	for _, k in { "oak", "slobber" } do
		cur.director, cur.campStep = function() end, function() end local e = cur:spawn(k, 24, 0) cur.boss = e local seen_ = {}
		for _ = 1, 40 do local p = cur.players[1] p.hp, p.safe = p.max, 0 for _ = 1, 15 do G.step(1 / 30) end if e.act and e.act > 1 then e.act = 0.2 end for _, m in e.T.moves do seen_[m] = seen_[m] or e.turn and e.T.moves[e.turn] == m end end
		local all = true for _, m in e.T.moves do all = all and seen_[m] end check(`{k} on the screen of a player: every move, no errors`, all and #G.errors == 0, G.errors[1]) table.clear(cur.foes) cur.boss = nil run(G, 0.5)
	end
end
end
F.close() check("no script errors", #F.errors == 0, F.errors[1])
end
print(bad == 0 and "ALL GOOD" or bad .. " WRONG")
