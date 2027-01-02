-- Badges: who gets them, when, and how often Roblox is asked. Also: is there a picture for every badge and shop item? lune run test/badges (all of it), or with a part from 1 to 6
local roblox = require("@lune/roblox")
local Fake = require("./fake")
local bad = 0
local function check(name, ok, got)
	if not ok then bad += 1 end
	print((ok and "ok    " or "WRONG ") .. name .. (got ~= nil and " -> " .. tostring(got) or ""))
end
local process = require("@lune/process")
local part = process.args[1]
if not part then -- lune holds only one pretend Roblox at a time, so each part runs on its own
	for i = 1, 6 do
		local r = process.exec("lune", { "run", "test/badges", tostring(i) })
		print((r.stdout:gsub("ALL GOOD\n", "")) .. r.stderr)
		if not r.ok or not r.stdout:find("ALL GOOD") then bad += 1 print("WRONG part " .. i) end
	end
	print(bad == 0 and "ALL GOOD" or bad .. " WRONG")
	process.exit(bad == 0 and 0 or 1)
end
-- a pretend BadgeService: have[user id][badge id]; fail: answers with an error; no: refuses
local S = {}
roblox.implementMethod("BadgeService", "GetUserBadgesAsync", function(_, user, ids)
	S.looks += 1
	assert(#ids <= 100)
	if S.fail then error("500") end
	local out = {}
	for _, id in ids do if S.have[user] and S.have[user][id] then table.insert(out, { BadgeId = id }) end end
	return out
end)
roblox.implementMethod("BadgeService", "AwardBadgeAsync", function(_, user, id)
	S.gives += 1
	table.insert(S.log, id)
	if S.fail then error("500") end
	assert(id ~= 0, "a badge without a number")
	if S.no or S.have[user] and S.have[user][id] then return false end
	S.have[user] = S.have[user] or {}
	S.have[user][id] = true
	return true
end)
local function world(opt, bare)
	S.looks, S.gives, S.log, S.fail, S.no, S.have = 0, 0, {}, opt.fail, opt.no, opt.have or {}
	local F = Fake.new(opt)
	local B = F.server(F.place:GetService("ServerScriptService").Badges)
	if not bare then for i, b in B.LIST do b.id = i end end
	F.runServer()
	return F, B, F.server(F.place:GetService("ReplicatedStorage").Shared.Progress), F.server(F.place:GetService("ReplicatedStorage").Shared.Data)
end
local function run(F, secs) for _ = 1, math.floor(secs * 30) do F.step(1 / 30, true) end end
local function come(F, id) local p = F.addPlayer("P" .. id, id) F.ask(p, "hello") return p end
local function has(id) local out = {} for k in S.have[id] or {} do table.insert(out, k) end return #out end

-- the list itself
if part == "1" then
	local F, B, Pr, D = world({}, true)
	local keys, names, fine, pics = {}, {}, true, true
	local P = Pr.clean(nil, 1.8e9)
	local early = 0
	for _, b in B.LIST do
		fine = fine and b.id == 0 and not keys[b.key] and not names[b.name] and #b.name <= 50 and #b.text > 5
		keys[b.key], names[b.name] = true, true
		early += b.got(P) and 1 or 0
		pics = pics and require("@lune/fs").isFile("store/badges/" .. b.key .. ".png")
	end
	check("15 badges: three free days", #B.LIST == 15 and fine, #B.LIST)
	check("a new player has earned none", early == 0, early)
	check("each one has its picture", pics)
	local Store, shop = F.server(F.place:GetService("ReplicatedStorage").Shared.Store), true
	for _, list in { Store.PRODUCTS, Store.PASSES } do for k in list do shop = shop and require("@lune/fs").isFile("store/shop/" .. k .. ".png") end end
	check("each shop item has its picture", shop)
	for lv, k in { [10] = "tyreking", [20] = "ringmaster", [30] = "queen", [40] = "dj", [50] = "purl", [60] = "mayor" } do
		local b for _, q in B.LIST do if q.key == "level" .. lv then b = q end end
		P.level, P.beaten = lv, lv - 1 local no = b.got(P) P.beaten = lv
		check(`level {lv}: only when it is won, and the right boss is named`, not no and b.got(P) and D.LEVELS[lv].boss == k and b.name:find((D.FOES[k].boss:gsub("^The ", "")), 1, true) ~= nil)
	end
	local function one(key) for _, q in B.LIST do if q.key == key then return q.got end end end
	P.night = 299 local a = one("night")(P) P.night = 300 check("night: five minutes", not a and one("night")(P))
	P.encores = 4 check("encores", one("encore")(P) and not one("encore5")(P)) P.encores = 5 check("all encores", one("encore5")(P))
	for _, e in D.ALBUM do P.album[e[1]] = D.FOES[e[1]].boss and 0 or 9 end check("no boss yet", not one("boss")(P)) for _, e in D.ALBUM do P.album[e[1]] = 1 end check("the whole album", one("boss")(P) and one("album")(P)) P.album.oak = 0 check("one is missing", not one("album")(P))
	-- without numbers Roblox is never asked
	local p = come(F, 1) run(F, 2) check("no numbers: nobody asks Roblox", S.looks == 0 and S.gives == 0 and #F.errors == 0) F.close()
-- a new player earns one in a real run
elseif part == "2" then
	local F = world({ live = true })
	F.me = come(F, 1) run(F, 1) check("nothing earned: Roblox is not asked", S.looks == 0 and S.gives == 0)
	local Rules, cur = F.server(F.place:GetService("ServerScriptService").Sim) local make = Rules.new Rules.new = function(...) cur = make(...) return cur end
	F.ask(F.me, "play", 1) run(F, 2) cur.won, cur.over = true, true run(F, 3)
	check("winning level 1 gives the first badge", has(1) == 1 and S.have[1][1] and S.looks == 1 and S.gives == 1, S.gives)
	F.ask(F.me, "sound") F.ask(F.me, "sound") run(F, 8) check("never twice", S.gives == 1 and S.looks == 1)
	F.close() check("no script errors", #F.errors == 0, F.errors[1])
-- somebody who earned a lot before there were badges, and has one of them
elseif part == "3" then
	local F = world({ live = true, saved = { p1 = { ver = 2, level = 31, beaten = 30, dailies = 2, night = 400, weeks = 1, album = { foreman = 3 } } }, have = { [1] = { [1] = true } } })
	F.me = come(F, 1) run(F, 12)
	check("given later, all of them, each asked once", has(1) == 8 and S.looks == 1 and S.gives == 7, table.concat(S.log, " "))
	table.remove(F.players, 1) F.fire(F.place:GetService("Players").PlayerRemoving, F.me) run(F, 1)
	F.me = come(F, 1) run(F, 8) check("next visit: one look, nothing given", S.looks == 2 and S.gives == 7)
	F.close() check("no script errors", #F.errors == 0, F.errors[1])
-- Roblox is down, then back
elseif part == "4" then
	local F, B = world({ live = true, fail = true, saved = { p1 = { ver = 2, level = 2, beaten = 1 } } })
	F.me = come(F, 1) run(F, 60) check("down: a few tries, then a rest", S.looks == 4 and S.gives == 0, S.looks)
	for _ = 1, 10 do F.ask(F.me, "sound") run(F, 1) end check("no hammering", S.looks == 4, S.looks)
	S.fail = false run(F, B.REST) F.ask(F.me, "sound") run(F, 2) check("back: the badge comes after all", has(1) == 1, has(1))
	F.close()
-- a badge that is switched off: asked once, and no more on this visit
elseif part == "5" then
	local F = world({ live = true, no = true, saved = { p1 = { ver = 2, level = 2, beaten = 1 } } })
	F.me = come(F, 1) run(F, 2) for _ = 1, 5 do F.ask(F.me, "sound") run(F, 1) end check("refused: once per visit", S.gives == 1, S.gives) F.close()
-- leaving in the middle of it
elseif part == "6" then
	local F = world({ live = true, saved = { p1 = { ver = 2, level = 60, beaten = 60 } } })
	F.me = come(F, 1) run(F, 0.3) table.remove(F.players, 1) F.fire(F.place:GetService("Players").PlayerRemoving, F.me) local n = S.gives run(F, 10)
	check("gone: no more badges for them", n < 7 and S.gives <= n + 1, S.gives) check("no script errors", #F.errors == 0, F.errors[1]) F.close()
end
print(bad == 0 and "ALL GOOD" or bad .. " WRONG")
