-- Collects every English text a player can see: from the source files, from the tables with names and descriptions,
-- and from a pretend player who opens every page and gets every message. Used by tools/words and test/words.
-- Returns { [text] = where it came from }. \1 stands for a number or a name that is filled in while playing.
local fs = require("@lune/fs")
local Fake = require("./fake")

local FILES = { "client/Hud", "client/Main.client", "client/Zoo", "server/Sim", "server/Main.server", "shared/Data", "shared/Progress", "shared/Store", "shared/Extra", "client/Pages", "client/CornerView", "shared/Corner", "server/Corners", "client/Together", "client/GiantView", "shared/Giant", "server/Giants", "server/Friends", "server/Crew", "shared/Looks", "shared/Season", "client/SeasonView", "client/Feel", "server/Feel", "shared/Moments" }
-- Text in these places is never shown
local CODE = "^(GetService|new|make|IsA|FindFirstChild|FindFirstChildOfClass|FindFirstChildWhichIsA|WaitForChild|SetAttribute|GetAttribute|GetPropertyChangedSignal|SetCore|StarterGui|warn|print|error|assert|implement|Create|BindAction|BindToRenderStep|GetDataStore|GetOrderedDataStore|Kick)$"
local CODES = {}
for w in CODE:gmatch("%a+") do CODES[w] = true end
-- Not for players, or half a sentence whose whole is checked with the pretend player. Add to this when the tool lists something that is not a text
local SKIP = { ["{1} went home"] = true, ["{1} says your corner is nice! +{2} coins"] = true, ["Corner"] = true, ["Visited a corner"] = true, ["Went to their corner"] = true, ["HordeStreet"] = true, ["Joined a friend"] = true, ["Giant"] = true, ["HordeStreet-friends-v1"] = true, ["HordeStreetWorld"] = true, ["Horde Street"] = true, ["Horde Street\n\1%"] = true, ["Horde Street\n0%"] = true, ["Label"] = true, ["Right Hip"] = true, ["Right Shoulder"] = true, ["Torso"] = true, ["Someone"] = true, ["People"] = true, ["Run"] = true, ["Joined a team"] = true, ["Zombies"] = true, ["Loading"] = true, ["Night"] = true, ["Today"] = true, ["Level"] = true, ["Rank"] = true, ["HORDE STREET"] = true, ["VIP"] = true, ["Tap "] = true, ["Gamepad"] = true, ["HumanoidRootPart"] = true, ["PlayerGui"] = true }
for m in ("January February March April May June July August September October November December"):gmatch("%a+") do SKIP[m] = true end -- only ever with a day: "4 January"

local function trim(s) return (s:gsub("^[%s,%.%(]+", ""):gsub("[%s,:%(%)]+$", "")) end
local function literals(src, found) -- walks through Luau source and hands over every string
	local i, n = 1, #src
	local function quoted(q)
		local out, start = "", i
		i += 1
		while i <= n do
			local c = src:sub(i, i)
			if c == "\\" then
				local e = src:sub(i + 1, i + 1)
				out ..= e == "n" and "\n" or e
				i += 2
			elseif c == q then
				i += 1
				break
			elseif c == "{" and q == "`" then
				local depth, from = 1, i + 1
				i += 1
				while depth > 0 do
					local d = src:sub(i, i)
					if d == '"' or d == "`" then quoted(d) continue end
					depth += d == "{" and 1 or d == "}" and -1 or 0
					i += 1
				end
				out ..= "\1"
			else
				out ..= c
				i += 1
			end
		end
		found(out, start, i)
	end
	while i <= n do
		local c = src:sub(i, i)
		if src:sub(i, i + 3) == "--[[" then
			i = (select(2, src:find("]]", i, true)) or n) + 1
		elseif src:sub(i, i + 1) == "--" then
			i = (src:find("\n", i, true) or n) + 1
		elseif c == '"' or c == "`" then
			quoted(c)
		else
			i += 1
		end
	end
end

return function(locale, listen) -- listen(Words, Fake) is called before the pretend player starts
	local all = {}
	local function add(s, where)
		if type(s) == "string" and s:find("%a%a") and not SKIP[s] and not all[s] then all[s] = where end
	end
	local halves = {} -- pieces of a longer text, and texts with holes: the real thing on the screen counts, when there is one
	-- 1. The source
	for _, f in FILES do
		local src = fs.readFile(`src/{f}.luau`)
		literals(src, function(s, a, b)
			local before, after = src:sub(math.max(1, a - 60), a - 1):match("[^\n]*$"), src:sub(b, b + 20)
			local call = before:match("(%a+)%(%s*$") or before:match("(%a+)%([%w_%.]+, $")
			if call and CODES[call] or before:find("Name%s*=+%s*$") or before:find("%.Name, [%w_%., ]+ = $") or before:find("require%($") then return end
			local part = before:find("%.%.%s*$") or before:find("%.%. %(.*$") or after:find("^%s*%.%.") or s:find("^[%s,]") or s:find(" $")
			local t = part and trim(s) or s
			if SKIP[s] or not t:find("%a%a") or t:find("^\1") and not t:find("%l%l") then return end
			if t:find("^[%u\1+]") and t:find("%l") and not t:find("^%u%l+%u%l") or t:find("%l %l") or part and s:find("^[%s,]") then
				add(t, f)
				if part or t:find("\1") or t:find("^%l") then halves[t] = (part or t:find("^%l")) and "" or "^" end
			end
		end)
	end
	-- 2. The tables
	local F = Fake.new({ locale = locale or "es-es", touch = true, saved = { p7 = { ver = 2, level = 60, coins = 90000, bolts = 900, wood = 3, gold = 3, kills = 4210, rank = 30, talents = 17, dailies = 2, patrolAt = os.time() - 9000, quests = { 3, 210, 1 }, day = os.time() // 86400 } } })
	local Shared = F.place:GetService("ReplicatedStorage").Shared
	local D, P, St, W = F.client(Shared.Data), F.client(Shared.Progress), F.client(Shared.Store), F.client(Shared.Words)
	local TEXTS, seenT = { name = true, text = true, short = true, limited = true, boss = true }, {}
	local function walk(t, where)
		if seenT[t] then return end
		seenT[t] = true
		for k, v in t do
			if type(v) == "table" then
				if k == "text" then for _, s in v do add(s, where) end else walk(v, where .. "." .. tostring(k)) end
			elseif TEXTS[k] and type(v) == "string" and v:find("^%u") or TEXTS[k] and type(v) == "string" and v:find(" ") then
				add(v, where)
			end
		end
	end
	walk(D, "Data") walk(P, "Progress") walk(St, "Store")
	for _, t in { D.SURPRISES, P.SLOT_NAMES } do for _, s in t do add(s, "Data") end end
	for _, s in D.SURPRISES do add(s:match("^[^!]+!"), "Data.SURPRISES") end
	for _, e in D.ALBUM do add(e[2], "Data.ALBUM") end
	for lv in D.LEVELS do add(D.goalText(lv), "Data.goalText") end
	for _, q in { "heal", "cash" } do local a, b = D.describe({ type = q }) add(a, "bag") add(b, "bag") end
	for k in D.WEAPONS do
		for n = 1, 5 do local a, b, c = D.describe({ k = k, type = "weapon", to = n, n = n == 1 and 1 or 2 }) add(a, "bag") add(b, "bag") add(`{a} ({c})`, "bag") end
		for o in D.WEAPONS do for to = 1, 3, 2 do local h = D.teamHint({ [o] = 3, [k] = 1 }, { type = "weapon", k = k, to = to }) add(h, "bag") end end
	end
	for k in D.ITEMS do for n = 1, 2 do add(select(2, D.describe({ k = k, type = "item", to = n, n = n })), "bag") end end
	for k in P.GEAR do for q = 1, 5 do local g = { k = k, q = q, l = 3 } add(P.statText(g), "gear") add(P.perkText(g), "gear") add(P.statText(g) .. ".  " .. P.perkText(g), "gear") end end
	-- 3. A pretend player
	W.trace = function(o, s) o:SetAttribute("En", s) if not o:GetAttribute("Raw") then add(s, "screen") end end
	if listen then listen(W, F) end
	F.runServer()
	F.me = F.addPlayer("Tester", 7)
	F.runClient()
	local function steps(n) for _ = 1, n do F.step(1 / 30) end end
	local function press(want, nth)
		local n = 0
		for _, b in F.me:FindFirstChild("PlayerGui"):GetDescendants() do
			if b.ClassName == "TextButton" and (b:GetAttribute("En") or "") == want then n += 1 if n == (nth or 1) then F.fire(b.Activated) F.step(1 / 30) return end end
		end
		error("no button " .. want)
	end
	steps(5)
	local profile
	F.event(F.place:GetService("ReplicatedStorage").Msg, "OnClientEvent"):Connect(function(what, a) if what == "profile" then profile = a end end)
	F.ask(F.me, "hello") steps(2)
	for _ = 1, 59 do press("<") end
	for _, page in { "Gear", "Skills", "Talents", "Weapons", "Moves", "Buddies", "Album", "Hats", "Crates", "Daily", "Shop", "Street", "All night", "Daily challenge" } do press(page) end
	assert(profile, "no profile came")
	-- a beginner, someone half way, and someone who has everything
	for step, change in {
		{ level = 1, night = 0, dailyDay = 0, coins = 0, wood = 0, gold = 0, rank = 1, talents = 0, buddies = { duck = 0, cat = 0, hedgehog = 0, raccoon = 0, tortoise = 0 }, passes = {}, gear = {} },
		{ level = 8, night = 200, friends = 2, wood = 1, gold = 0, dailyDay = 1e9, buddies = { duck = 1, cat = 0, hedgehog = 0, raccoon = 0, tortoise = 0 }, buddy = "duck", pity = 9 },
		{ level = 60, saving = false, night = 900, mute = true, talents = #P.TALENTS, giftDay = 1e9, buddies = { duck = 10, cat = 3, hedgehog = 1, raccoon = 1, tortoise = 1 }, passes = { vip = true, double = true, random = true }, starter = true, claimed = { true, true, true }, album = { walker = 60, foreman = 30, mayor = 3, dj = 1 } },
	} do
		local Q = table.clone(profile)
		for k, v in change do Q[k] = v end
		for _, page in { "Street", "Gear", "Skills", "Crates", "Daily", "Shop", "All night", "Daily challenge" } do
			press(page) F.tell("profile", Q) F.step(1 / 30)
			if page == "Daily" then press("Take", 1) press("Back", 1) end
		end
		if step == 2 then -- everything there is to do next, one after the other
			local R = table.clone(Q)
			for _, c in { { giftDay = 1e9, wood = 3 }, { wood = 0, gold = 0, level = 7 }, { level = 7, buddies = { duck = 1, cat = 1, hedgehog = 1, raccoon = 1, tortoise = 1 } }, { hats = (function() local h = {} for _, H in D.HATS do h[H.k] = true end return h end)(), dailyDay = 0 }, { dailyDay = 1e9 }, { gear = {} }, { talents = #P.TALENTS }, { album = {}, stamps = {} }, { claimed = { true, true, true }, patrolAt = os.time(), night = 0, quests = { 0, 0, 0 } } } do
				for k, v in c do R[k] = v end
				F.tell("profile", R) F.step(1 / 30)
			end
			for _, H in D.HATS do local h = {} for _, O in D.HATS do h[O.k] = O.k ~= H.k end R.hats, R.dailyDay, R.level, R.kills, R.night, R.dailies = h, 0, 60, 1e5, 900, 99 R.album, R.stamps = { trench = 99, dj = 9, mayor = 9, foreman = 9 }, { walker = 99 } F.tell("profile", R) F.step(1 / 30) end
		end
	end
	-- the season and the looks: every month, theme and state
	local Sn, Lk, SV = F.client(Shared.Season), F.client(Shared.Looks), F.client(F.place:GetService("StarterPlayer").StarterPlayerScripts.SeasonView)
	walk(Sn.THEMES, "Season") walk(Lk.LIST, "Looks")
	for _, m in SV.MONTHS do add(`Ends on 4 {m}`, "Season") add(`It ends on 4 {m}`, "Season") end
	for _, T in Sn.THEMES do add(`Season pass: {T.name}`, "Season") end
	local sn, sT = Sn.at(os.time())
	for _, c in { { pts = 0 }, { pts = 430 }, { pts = 430, free = 4 }, { pts = 2900, free = 30 }, { pts = 1250, free = 13, pass = 13, paid = true, spare = 1 }, { pts = 0, n = 1 }, { pts = 0, looks = true }, { pts = 90, paid = true } } do
		local Q = table.clone(profile)
		Q.season = { n = c.n or sn, pts = c.pts, free = c.free or 0, pass = c.pass or 0, paid = c.paid == true, spare = c.spare or 0, ask = 0, old = { n = 0, pts = 0, pass = 0, paid = false } }
		Q.looks, Q.look, Q.night, Q.coins = {}, { trail = "", paint = "", pop = "" }, c.pts == 0 and 0 or 900, 90000
		if c.looks then for _, L in Lk.LIST do Q.looks[L.k] = true end Q.look.trail, Q.look.paint = "chalk", "mint" elseif c.pts == 430 then Q.looks[sT.pass[1]] = true end
		F.tell("profile", Q) F.step(1 / 30)
		for _, page in { "Daily", "Season", c.n and "Season" or c.paid and "You have the pass" or "See the season pass", "Daily", "Looks", "Paints", "Pops", "Trails" } do press(page) end
		for _, b in F.me.PlayerGui.HordeStreet:GetDescendants() do if c.pts == 430 and b.ClassName == "TextLabel" and b:GetAttribute("En") == "Chalk line" then F.fire(b.Parent.Activated) F.step(1 / 30) end end
	end
	for _, L in Lk.LIST do
		if L.need then local Q = table.clone(profile) Q.looks = {} for _, O in Lk.LIST do Q.looks[O.k] = O ~= L or nil end Q.level, Q.night, Q.stamps, Q.album = 60, 9999, { walker = 99 }, {} F.tell("profile", Q) F.step(1 / 30) end
		F.tell("profile", profile, { did = "season", got = { { k = "look", id = L.k, icon = "star", n = 1 } } }) F.step(1 / 30)
	end
	F.tell("profile", profile, { did = "season", got = { { k = "look", id = "mint", icon = "star", n = 1 }, { k = "hat", id = "lights", icon = "hatlights", n = 1 } } }) F.step(1 / 30)
	for _, q in { { add = 23, pts = 430 }, { add = 23, pts = 430, double = true }, { add = 1, pts = 3000 } } do F.tell("over", { won = true, level = 6, kills = 420, time = 80, secs = 200, stars = 2, ups = 0, rank = 6, got = {}, season = q }) F.step(1 / 30) end
	F.tell("profile", profile) F.step(1 / 30)
	for _, did in { "open", "buy", "merge", "gift" } do -- everything you can win
		local got = {}
		for k in P.NAMES do table.insert(got, { k = k, n = 1 }) table.insert(got, { k = k, n = 5 }) end
		for k in P.GEAR do for q = 1, 5 do table.insert(got, { k = "gear", gear = k, q = q, n = 1 }) end end
		for i = 1, #got, 7 do F.tell("profile", profile, { did = did, got = table.move(got, i, i + 6, 1, {}) }) F.step(1 / 30) end
		F.tell("profile", profile, { did = did, got = got }) F.step(1 / 30)
	end
	-- your corner: every state of it, the list of things for somebody who has nothing and everything, visits
	local C, V3 = F.client(Shared.Corner), require("@lune/roblox").Vector3
	local function walk_(x, z) F.root(F.me).CFrame = require("@lune/roblox").CFrame.new(C.AT + V3.new(x, 3, z)) steps(3) end
	for i, plant in { "water", "pick", "wait" } do
		for _, mine in { true, false } do
			F.tell("corner", { id = mine and 7 or 9, name = "Zed", mine = mine, spots = { "lamp", "", "", "", "", "", "", "", "", "", "", "" }, pals = {}, grown = 2, plant = plant, nices = 3, can = i == 1 and not mine or nil }) steps(12)
			walk_(C.PLANT[1], -8) walk_(C.POST[1], -8) walk_(C.SPOTS[1][1], -8) walk_(C.SPOTS[2][1], -8)
			if mine then press("Put something here") steps(8) press("Close") end
			F.tell("corners", {}) press("Visit others") F.tell("corners", {}) steps(1)
			F.tell("corners", { { id = 9, name = "Zed", n = 4, nice = true }, { id = 10, name = "Zed", n = 4, friend = true, nice = true }, { id = 11, name = "Zed", n = 4, nice = false }, { id = 12, name = "Zed", n = 4, nice = true, home = true } }) steps(1) press("Close")
		end
	end
	F.tell("cornerfx", "nice", 15) steps(1) F.tell("cornerfx", "bloom", { { k = "coins", n = 150 }, { k = "bolts", n = 10 } }) steps(1) F.tell("cornerfx", "bloom", { { k = "coins", n = 150 }, { k = "bolts", n = 10 }, { k = "wood", n = 1 } }) steps(1)
	F.tell("corner") steps(2)
	-- the giant boss and the list of friends: nobody, everybody, and every kind of row
	for _, c in { { level = 3 }, { level = 12, giantDay = 0 }, { level = 12, giantDay = 1e9, giants = 3 } } do
		local Q = table.clone(profile) for k, v in c do Q[k] = v end
		F.tell("crew", { crew = { { id = 7, name = "Zed", level = 3 } }, lead = 7, others = {} }) steps(1)
		F.tell("profile", Q) press("Street") press("Team") press("Giant boss") press("Street") press("Team")
		F.tell("crew", { crew = { { id = 7, name = "Zed", level = 3 }, { id = 8, name = "Zed", level = 3 } }, lead = 7, others = {} }) steps(1)
		press("Friends")
		for _, q in { { rows = { { id = 7, name = "Zed", far = 9, night = 0, week = 1 } }, done = true }, { rows = {}, off = true, done = true }, { rows = { { id = 7, name = "Zed", far = 109, night = 99, week = 5 }, { id = 8, name = "Zed", far = 3, night = 0, week = 0, here = true }, { id = 9, name = "Zed", far = 4, night = 0, week = 0, here = true }, { id = 10, name = "Zed", far = 4, night = 9, week = 2, here = true, busy = true }, { id = 11, name = "Zed", far = 4, night = 9, week = 2 } }, done = false } } do
			F.tell("pals", q) steps(1) press("Best night") press("This week") press("Furthest")
		end
		press("Street")
	end
	for _, c in { { won = true, first = true, plus = 20 }, { won = true }, { won = false, done = 0.9 }, { won = false, done = 0.4, brief = true } } do
		c.level, c.kills, c.secs, c.ups, c.rank, c.got = -2, 420, 200, 1, 6, {} F.tell("over", c) F.step(1 / 30)
	end
	-- the results
	for lv = -1, #D.LEVELS do
		for _, won in { true, false } do F.tell("over", { won = won, level = lv, kills = 420, time = 80, secs = 200, record = won, first = won and lv % 2 ~= 0, stars = 2, opened = won and lv < #D.LEVELS, ups = lv % 2, rank = 6, got = {} }) F.step(1 / 30) end
	end
	-- a run: every goal, message and tip
	for lv = -2, #D.LEVELS do F.tell("start", { level = lv }) F.step(1 / 30) end
	local Sim = F.server(F.place:GetService("ServerScriptService").Sim)
	F.ask(F.me, "play", 60) steps(3)
	local me = { hp = 50, max = 100, up = 0, coins = 5, kills = 99, streak = 40, thanks = 0, done = 0.5, goal = "Boss in 12s", inv = { nail = 3 }, evo = { nail = 1 }, items = {}, kick = 0, move = "kick", t = 5 }
	F.tell("me", me) F.step(1 / 30)
	for _, M in D.MOVES do for _, how in { "Tap " .. M.short, "Press Space or Q" } do add(`Surrounded? {how}. {M.text}`, "Main.client") end end
	for _, c in { { down = true }, { quit = true }, { quit = false, up = 0.5 }, { down = false, thanks = 1 } } do for k, v in c do me[k] = v end F.tell("me", me) F.step(1 / 30) end
	for _, V in D.FAVOURS do me.fav = { text = V.text, done = 0.5, n = "1/2", t = 4 } F.tell("me", me) F.tell("fx", { { "fav", V.name, V.text } }) F.step(1 / 30) end
	for _, T in D.TWISTS do F.tell("fx", { { "twist", T.name, T.text } }) F.step(1 / 30) F.tell("me", (function() me.goal = `12s left  {T.name}` return me end)()) F.step(1 / 30) me.goal = `3:20  {T.name}` F.tell("me", me) F.step(1 / 30) end
	for _, s in { "Hit it now!", "Step on every plate, quickly", "Stand on all 2 plates at once" } do me.goal = s F.tell("me", me) F.step(1 / 30) end
	F.tell("fx", { { "giant", 9 }, { "after", 7 }, { "plate", 1, 5, 5, 6 }, { "plates", true }, { "plateon", 1, true } }) steps(3) F.tell("fx", { { "plates", false } }) steps(2)
	for _, T in D.TEAMS do F.tell("team", T.name, T.text) steps(32) end
	for k, b in D.FOES do if b.boss then F.tell("fx", { { "boss", b.boss }, { "say", `{b.boss} is beaten` } }) F.step(1 / 30) F.tell("fx", { { "rage", 9, b.boss } }) F.step(1 / 30) end end
	for _, U in D.DUOS do if U[2] then local s = `{D.FOES[U[1]].boss} and {D.FOES[U[2]].boss}` F.tell("fx", { { "boss", s } }) me.goal = s F.tell("me", me) F.step(1 / 30) end end
	for _, T in D.TRAITS do F.tell("fx", { { "elite", 9, T.name, T.color }, { "say", `Elite: {T.name}` } }) F.step(1 / 30) end
	for k in D.SURPRISES do for _ = 1, 160 do F.step(1 / 30, true) end F.tell("fx", { { "surprise", k } }) F.step(1 / 30) end
	F.tell("offer", { secs = 3, have = 1 }) F.step(1 / 30) F.tell("offer", { secs = 3, have = 0 }) steps(5)
	local list = {}
	for k in D.WEAPONS do table.insert(list, { k = k, type = "weapon", to = 1, n = 1 }) end
	local forms = { { k = "nail", type = "evo", path = 1 }, { k = "nail", type = "heal" } }
	for _, q in { { list }, { { list[1] }, true }, { forms, false, "Nail gun" }, { { list[1], list[2] } } } do
		F.tell("bags", { { x = 0, z = 0, land = 0, items = q[1] } }, q[2], q[3]) F.step(1 / 30) F.tell("took", 1, q[1]) F.step(1 / 30)
	end
	if #F.errors > 0 then error("the pretend player had errors") end
	local real = {}
	for s, where in all do if where == "screen" or where == "gear" then table.insert(real, s) end end
	for t, edge in halves do
		if not all[t] then continue end
		local pat = edge .. t:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"):gsub("\1", ".-") .. (edge == "^" and "$" or "")
		for _, s in real do if s:find(pat) then all[t] = nil break end end
	end
	return all, F
end
