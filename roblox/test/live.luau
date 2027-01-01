-- What goes wrong on real servers: saves, payments, prices, passes, and devices that lie or are slow. lune run test/live
-- Each part needs a Roblox of its own, so without a number it starts itself once for every part. lune run test/live 3: only that one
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
	local seen = { toasts = {}, tones = {} }
	F.clientOn = true
	F.place:GetService("ReplicatedStorage").Msg.OnClientEvent:Connect(function(what, a)
		seen[what] = a
		if what == "toast" then seen.toasts[a] = true elseif what == "ui" then table.insert(seen.tones, a) end
		if what == "me" then seen.last = a end
	end)
	return F, seen
end
local function run(F, secs) for _ = 1, math.floor(secs * 30) do F.step(1 / 30, true) end end
local function come(F, name, id) local p = F.addPlayer(name, id) if id == 1 then F.me = p end F.ask(p, "hello") return p end
local function gone(F, p) table.remove(F.players, table.find(F.players, p)) p.Parent = nil F.fire(F.place:GetService("Players").PlayerRemoving, p) end
local function rich(n, lock) return { ver = 2, level = 5, coins = n, lock = lock } end
local process = require("@lune/process")
local parts, only = 0, tonumber(process.args[1])
local function test(fn)
	parts += 1
	if only == parts then fn() end
end

-- Saving
test(function() -- loading fails for a while
	local F, seen = world({ live = true, ids = true, badload = true, saved = { p1 = rich(5000) } })
	F.me = come(F, "One", 1) run(F, 8) check("plays on without a save", seen.profile.saving == false and seen.profile.coins == 0)
	F.ask(F.me, "buy", "coins1") run(F, 0.2) check("cannot pay for what would be lost", #F.prompts == 0 and seen.toasts["Saving does not work right now, so you cannot buy anything"])
	F.ask(F.me, "play", 1) run(F, 2)
	F.broken = false -- works again
	run(F, 20) check("not swapped in the middle of a run", seen.profile.coins == 0)
	F.ask(F.me, "leave") run(F, 70) check("then the real progress comes back", seen.profile.saving == true and seen.profile.coins == 5000 and seen.toasts["Your progress is back"], seen.profile.coins)
	F.ask(F.me, "gift") gone(F, F.me) run(F, 1) check("and is saved from then on", F.saved.p1.coins > 5000 and F.saved.p1.level == 5 and F.saved.p1.lock == nil)
end)
test(function() -- a save that comes late may not undo what another server wrote
	local F, seen = world({ live = true, saved = { p1 = rich(100) } })
	F.me = come(F, "One", 1) run(F, 0.5) F.ask(F.me, "gift") F.savefail = true gone(F, F.me) run(F, 0.1)
	F.saved.p1 = rich(900) F.savefail = false -- that server loaded it, and has already let go again
	run(F, 8) check("a late last save changes nothing", F.saved.p1.coins == 900, F.saved.p1.coins)
end)
test(function() -- saved, but the answer got lost
	local F, seen = world({ live = true, saved = { p1 = rich(100) } })
	F.me = come(F, "One", 1) run(F, 0.5) F.ask(F.me, "gift") F.lostanswer = true gone(F, F.me) run(F, 4)
	check("a lost answer is not a problem", F.saved.p1.coins == 200 and F.saved.p1.lock == nil and #F.errors == 0, F.errors[1])
end)
test(function() -- the server closes in the middle of a run
	local F, seen = world({ live = true, slow = 1, saved = { p1 = rich(100) } })
	local Rules, cur = F.server(F.place:GetService("ServerScriptService").Sim) local make = Rules.new Rules.new = function(...) cur = make(...) return cur end
	F.me = come(F, "One", 1) run(F, 2) F.ask(F.me, "play", 1) run(F, 3) cur.players[1].coins = 50
	local done = false F.env.task.spawn(function() F.close() done = true end) gone(F, F.me) run(F, 4)
	check("coins of the run are kept when the server closes", done and F.saved.p1.coins == 150 and F.saved.p1.lock == nil, F.saved.p1.coins)
	check("no errors", #F.errors == 0, F.errors[1])
end)
test(function() -- strange things in a save
	local F = Fake.new({}) local P0 = F.server(F.place:GetService("ReplicatedStorage").Shared.Progress)
	local P = P0.clean({ ver = 2, level = 1 / 0, coins = -5, gear = { a = 1 }, worn = 5, receipts = { 1, {} }, stars = { -1, 99 }, corner = { spots = { 1, {}, "zzz" } }, titles = "x", enc = { 1e99 }, album = { walker = 0 / 0 }, patrolAt = 1e99, picks = { {} } }, 1.8e9)
	P.canSave, P.dirty, P.visit = nil, nil, nil
	check("a broken save becomes one that can be saved and sent", Fake.wrong(P, true) == nil, Fake.wrong(P, true))
	local rng, junk, why = F.env.Random.new(9), { 5, -1, 0.5, 1e99, "x", "", true, {}, { 1, 2 }, { a = 1 }, { { } }, 1 / 0, 0 / 0 }, nil
	for _ = 1, 3000 do -- a full save with a few things in it replaced by junk
		local d = P0.clean({ ver = 2, level = 60, beaten = 60, enc = { 60, 3 } }, 1.8e9)
		for _ = 1, 4 do
			local t, k = d, nil
			for _ = 1, rng:NextInteger(1, 3) do
				local keys = {} for q in t do table.insert(keys, q) end
				if #keys == 0 then break end
				k = keys[rng:NextInteger(1, #keys)]
				if type(t[k]) ~= "table" or rng:NextNumber() < 0.4 then break end
				t = t[k]
			end
			if k ~= nil then t[k] = junk[rng:NextInteger(1, #junk)] end
		end
		local ok, e = pcall(function() local q = P0.clean(d, 1.8e9) P0.score(q) P0.hatReady(q) return Fake.wrong(q, true) end)
		if not ok or e then why = e break end
	end
	check("3000 saves with junk in them", why == nil, why)
	local big = P0.clean({ ver = 2, level = 60 }, 1.8e9) for i = 1, 80 do big.gear[i] = { id = i, k = "nail", q = 5, l = 50 } end for i = 1, 60 do big.receipts[i] = string.rep("x", 36) end
	local n = #require("@lune/serde").encode("json", big) check("the biggest save is far below 4 MB", n < 40000, n)
end)

-- Paying
local function r(id, name) return { PlayerId = 1, ProductId = id, PurchaseId = name } end
test(function() -- paid on the last visit, or on the game's page: Roblox asks once, before the save is here
	local F, seen = world({ live = true, ids = true, slow = 3, pending = { r(104, "a") }, saved = { p1 = rich(0) } })
	F.me = come(F, "One", 1) run(F, 1) check("waits for the save", F.decided == nil) run(F, 8)
	check("then it is there", F.decided and F.decided.a == "PurchaseGranted" and seen.profile.coins == 1000 and F.saved.p1.coins == 1000, seen.profile.coins)
end)
test(function() -- saving fails after it was given, and the player leaves
	local F, seen = world({ live = true, ids = true, saved = { p1 = rich(0) } })
	F.me = come(F, "One", 1) run(F, 1) F.savefail = true
	local out F.env.task.spawn(function() out = F.receipt(r(104, "a")).Name end) run(F, 8) check("not confirmed while it is not saved", out == nil and seen.profile.coins == 1000)
	F.savefail = false gone(F, F.me) run(F, 30) check("left: asked again next time", out == "NotProcessedYet" and F.saved.p1.coins == 1000, out)
	F.me = come(F, "One", 1) run(F, 1) F.env.task.spawn(function() out = F.receipt(r(104, "a")).Name end) run(F, 1)
	check("next time confirmed, not paid out twice", out == "PurchaseGranted" and seen.profile.coins == 1000 and F.saved.p1.coins == 1000, seen.profile.coins)
end)
test(function() -- saving comes back while they are still here
	local F, seen = world({ live = true, ids = true, saved = { p1 = rich(0) } })
	F.me = come(F, "One", 1) run(F, 1) F.savefail = true
	local out F.env.task.spawn(function() out = F.receipt(r(110, "b")).Name end) run(F, 5) F.savefail = false run(F, 15)
	check("confirmed as soon as it is saved", out == "PurchaseGranted") check("the bundle: exactly what it says", seen.profile.coins == 2500 and seen.profile.bolts == 150 and seen.profile.revives == 3)
end)
test(function() -- a number nobody knows
	local F = world({ live = true, ids = true }) F.me = come(F, "One", 1) run(F, 1) local out F.env.task.spawn(function() out = F.receipt(r(999, "c")).Name end) check("an unknown product is never confirmed", out == "NotProcessedYet")
end)
test(function() -- passes
	local F, seen = world({ live = true, ids = true, saved = { p1 = rich(0) } }) F.me = come(F, "One", 1) run(F, 1)
	local Market = F.place:GetService("MarketplaceService")
	local function say(id, paid) F.fire(Market.PromptGamePassPurchaseFinished, F.me, id, paid) end
	say(109, true) run(F, 3) check("saying you bought it is not enough", not seen.profile.passes.vip)
	F.owns[109] = true run(F, 30) check("Roblox says so: there it is", seen.profile.passes.vip == true and F.me.Character.Head:FindFirstChild("VIP") ~= nil)
	F.passfail = true run(F, 100) check("no answer changes nothing", seen.profile.passes.vip == true) F.passfail = false
	F.owns[109] = nil run(F, 100) check("a trial that ended, or money given back", not seen.profile.passes.vip and F.me.Character.Head:FindFirstChild("VIP") == nil)
	check("no errors", #F.errors == 0, F.errors[1])
end)
test(function() -- a fallen team is not kept waiting for ever by somebody who keeps opening the window
	local F, seen = world({ live = true, ids = true, saved = { p1 = { ver = 2, level = 20 } } }) local Rules, cur = F.server(F.place:GetService("ServerScriptService").Sim) local make = Rules.new Rules.new = function(...) cur = make(...) return cur end
	F.me = come(F, "One", 1) run(F, 1) F.ask(F.me, "play", 20) run(F, 4) local p = cur.players[1] p.safe, p.hurt, p.life = 0, 0, 0 cur:hurtPlayer(p, 0, 1e6)
	for _ = 1, 20 do run(F, 5) F.ask(F.me, "buy", "revive") end check("time enough to pay", seen.over == nil) for _ = 1, 14 do run(F, 5) F.ask(F.me, "buy", "revive") end check("but not for ever", seen.over ~= nil)
end)

-- Prices on the screen
for _, q in { { "the real price", nil, "208 Robux", "Get back up: 202 Robux" }, { "no answer: no made-up price", "fail", "See the price", "Get back up" }, { "not for sale", { IsForSale = false }, "Not for sale now", "Get back up" } } do test(function()
	local F = Fake.new({ live = true, ids = true, saved = { p1 = rich(0) } })
	for id = 101, 110 do F.prices[id] = q[2] end
	F.runServer() F.me = F.addPlayer("One", 1) F.runClient() for _ = 1, 30 do F.step(1 / 30) end
	local found, up = false, false
	local function look() for _, l in F.me.PlayerGui:GetDescendants() do if l.ClassName == "TextButton" then found = found or l.Text == q[3] up = up or l.Text == q[4] if l.Text == "Shop" then F.fire(l.Activated) end end end end
	look() F.step(1 / 30) look()
	F.ask(F.me, "play", 1) for _ = 1, 30 do F.step(1 / 30) end F.tell("offer", { secs = 5, have = 0 }) F.step(1 / 30) look()
	check(q[1], found and up, `{found} {up}`) check("no errors", #F.errors == 0, F.errors[1])
end) end

-- Moving: devices move their own body
test(function() -- the rule on its own
	local F = Fake.new({}) local G = F.server(F.place:GetService("ServerScriptService").Guard)
	local function new() return { x = 0, z = 0 } end
	local function go(p, secs, at) local t, back = 0, false while t < secs do t += 0.05 local x, z = at(t) back = G.move(p, x, z, 0.05, 21, 104) or back end return back end
	local p = new() go(p, 20, function(t) return math.sin(t * 21 / 60) * 60, 60 - math.cos(t * 21 / 60) * 60 end) check("running is never slowed down", p.bank > 80, p.bank)
	p = new() local seen = 0 go(p, 9, function(t) local u = t % 3 < 2.6 and seen or t seen = u return u * 21 - 90, 0 end) check("a connection that stutters", math.abs(p.x - (seen * 21 - 90)) < 0.01)
	p = new() p.x = -90 go(p, 3, function() return -90, 0 end) go(p, 0.05, function() return -27, 0 end) check("three seconds of nothing, then there at once", p.x == -27, p.x)
	p = new() p.dash = 0.45 local x = 0 go(p, 0.45, function() x += 78 * 0.05 return x, 0 end) p.dash = 0 check("a dash", math.abs(p.x - x) < 0.01 and p.bank > 80, p.bank)
	p = new() p.x = -100 local way = 0 go(p, 10, function(t) way = t % 2 < 1 and -100 or 100 return way, 0 end) local a = p.x go(p, 0.05, function() return -a, 0 end) check("jumping from side to side does not work", math.abs(p.x - a) < 12, p.x - a)
	p = new() p.bank = 0 p.x = -100 go(p, 1, function() return 100, 0 end) check("the long run is no faster than running", p.x < -100 + 21 * 1.4 + 1, p.x)
	p = new() go(p, 0.2, function() return 700, 0 end) check("an old place from the corner is ignored", p.x == 0) check("but nobody stays out there", go(p, 2, function() return 700, 0 end))
	p = new() check("no place at all", go(p, 0.05, function() return 0 / 0, 0 end) and p.x == 0)
end)
test(function() -- in the game
	local F, seen = world({ live = true, saved = { p1 = rich(0) } }) local Rules, cur = F.server(F.place:GetService("ServerScriptService").Sim) local make = Rules.new Rules.new = function(...) cur = make(...) return cur end
	F.me = come(F, "One", 1) run(F, 1) F.ask(F.me, "play", 1) run(F, 3) local p = cur.players[1]
	F.root(F.me).CFrame = roblox.CFrame.new(0 / 0, 3, 0) run(F, 0.2) check("a broken place breaks nothing", p.x == p.x and F.root(F.me).CFrame.Position.X == p.x and #F.errors == 0, F.errors[1])
	F.root(F.me).CFrame = roblox.CFrame.new(700, 3, 0) run(F, 2) check("put back on the street", math.abs(F.root(F.me).CFrame.Position.X) < 110, F.root(F.me).CFrame.Position.X)
end)
test(function() -- invites: saying no to somebody is not an invite from them
	local F, seen = world({ live = true }) F.me = come(F, "One", 1) local two, three = come(F, "Two", 2), come(F, "Three", 3) run(F, 1)
	F.ask(two, "ask", 1) run(F, 0.2) F.ask(F.me, "no", 3) F.ask(F.me, "yes", 3) run(F, 1) check("cannot walk into a team that did not ask", F.me:GetAttribute("Room") ~= three:GetAttribute("Room"))
	F.ask(F.me, "yes", 2) run(F, 1) check("an invite still works", F.me:GetAttribute("Room") == two:GetAttribute("Room"))
	gone(F, three) F.ask(three, "hello") run(F, 1) check("somebody who left is not heard", #F.errors == 0, F.errors[1])
end)

-- What is told to Roblox Analytics: few different names, the level in a field of its own
test(function()
	local got = {} roblox.implementMethod("AnalyticsService", "LogCustomEvent", function(_, _, name, n, fields) table.insert(got, { name, n, fields }) end)
	local F = Fake.new({}) local T = F.server(F.place:GetService("ServerScriptService").Track)
	T.finish(nil, { won = false, level = 12, done = 0.5, secs = 9 }, "x", "clear")
	local q = got[2] check("a lost level", q and q[1] == "Lost a level" and q[2] == 50 and q[3].CustomField01 == "Level 12", q and q[1])
end)

if only then
	print(bad == 0 and "ALL GOOD" or bad .. " WRONG")
else
	for i = 1, parts do
		local out = process.exec("lune", { "run", "test/live", tostring(i) })
		for l in out.stdout:gmatch("[^\n]+") do
			if l:find("^ok ") or l:find("^WRONG") or l:find("^ERROR") or l:find("^      ") then print(l) end
		end
		if not out.ok or not out.stdout:find("ALL GOOD") then bad += 1 print("WRONG part " .. i .. " " .. out.stderr:sub(1, 400)) end
	end
	print(bad == 0 and "ALL GOOD" or bad .. " WRONG")
end
