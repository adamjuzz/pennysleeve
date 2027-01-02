-- The big moments: rows, close calls, bosses, the last seconds, winning, losing, and the calm switch. lune run test/feel
-- It checks the rules on the server first, and then what a player sees.
local roblox = require("@lune/roblox")
local Fake = require("./fake")
local bad = 0
local function check(name, ok, got)
	if not ok then bad += 1 end
	print((ok and "ok    " or "WRONG ") .. name .. (got ~= nil and " -> " .. tostring(got) or ""))
end
local F = Fake.new({})
F.runServer()
local Sh = F.place:GetService("ReplicatedStorage").Shared
local D, Pr, M = F.server(Sh.Data), F.server(Sh.Progress), F.server(Sh.Moments)
local Rules = F.server(F.place:GetService("ServerScriptService").Sim)
local NOW = 1.8e9

-- ---------- The rules ----------
local function quiet(lv, seed) -- a street with nobody on it
	local s = Rules.new(lv, seed or 1, lv)
	local p = s:addPlayer(1, Pr.power(Pr.clean(nil, NOW)), 0, 0)
	s.director, s.weapons, s.campStep = function() end, function() end, function() end
	s.t, p.safe = 1, 0
	return s, p
end
local function clear(s, p, n, pause)
	for _ = 1, n do
		local e = s:spawn("walker", 60, 60) s:kill(e, p) table.clear(s.foes)
		s.t += pause or 0.1
	end
end
do
	local s, p = quiet(2)
	s.rng = { NextNumber = function() return 0.99 end, NextInteger = function(_, a) return a end } -- no coins on the street
	clear(s, p, 24) check("a row counts what you clear", s:rowOf(p) == 24 and p.coins == 0, s:rowOf(p))
	clear(s, p, 1) check("the first step pays its coins", p.coins == M.ROWS[1].coins, p.coins)
	s:hurtPlayer(p, 5) check("being hurt ends it", s:rowOf(p) == 0)
	clear(s, p, 40) check("the same step pays once in a run", p.coins == M.ROWS[1].coins, p.coins)
	s.t += M.GAP check("a pause ends it too", s:rowOf(p) == 0) clear(s, p, 1) check("and it starts at one again", s:rowOf(p) == 1)
	local most = 0 for _, R in M.ROWS do most += R.coins end
	clear(s, p, 2000) check("a whole run never pays more than a few coins", p.coins == most and most <= 10, p.coins) check("the best row is remembered", p.rowBest == 2001, p.rowBest)
	p.hurt, p.bubble = 0, true s.popBubble = function(_, q) q.bubble = nil end s:hurtPlayer(p, 5) check("a soap bubble saves the row", s:rowOf(p) == 2001)
	p.down = true clear(s, p, 3) check("nobody counts while lying down", s:rowOf(p) == 2001)
end
do -- what got you
	local s, p = quiet(10) check("nobody did anything yet", s:why(p) == "any")
	local e = s:spawn("walker", 1, 0) e.rise = 0 for _ = 1, 30 do s:step(0.05) end check("a walker", s:why(p) == "walker", s:why(p))
	s.campStep = nil table.clear(s.foes) p.hp, s.t = p.max, s.t + 20 for _ = 1, 140 do s:step(0.05) end check("tyres, for standing still", s:why(p) == "tyres", s:why(p))
	s, p = quiet(10) local b = s:spawn("foreman", 12, 0) b.rise, b.sp = 0, 0 for _ = 1, 400 do p.hp, p.safe = p.max, 0 s:step(0.05) end check("a boss, also for what it throws or drops", s:why(p) == "boss", s:why(p))
	s, p = quiet(10) local g = s:spawn("spitter", 12, 0) g.rise, g.act, g.sp = 0, 0, 0 for _ = 1, 200 do p.hp = p.max s:step(0.05) end check("a spitter, for its slime", s:why(p) == "spitter", s:why(p))
	s, p = quiet(10) local q = s:spawn("bomber", 4, 0) q.rise = 0 for _ = 1, 40 do s:step(0.05) end check("a bomber, for its bang", s:why(p) == "bomber", s:why(p))
	s, p = quiet(10) for _ = 1, 3 do p.hurt = 0 s:hurtPlayer(p, 0, 1) end s.blame = b p.hurt = 0 s:hurtPlayer(p, 0, 50) s.blame = nil check("the one who took most", s:why(p) == "boss") s.t += 30 check("but not long ago", s:why(p) == "any")
	s, p = quiet(7) s.director = nil s:jobStep(0.05) s.job.hp = 0 check("the stand", s:why(p) == "stand")
	for _, k in { "walker", "runner", "elite", "boss", "tyres", "stand", "any" } do check("a line for " .. k, type(M.LINES[k]) == "string") end
end
do -- how near you were
	local function at(lv, fn) local s = quiet(lv) fn(s) return s:short() end
	check("seconds", at(1, function(s) s.t = 50.5 end) == "10 more seconds and you had it") check("nothing when it was not near", at(1, function(s) s.t = 5 end) == nil)
	check("zombies", at(2, function(s) s.done = D.LEVELS[2].need - 12 end) == "12 more zombies and you had it")
	check("lanterns", at(3, function(s) s.done = 2 end) == "One more lantern and you had it") check("elites", at(4, function(s) s.done = 1 end) == "2 more elites and you had it")
	check("a boss", at(5, function(s) s.boss = s:spawn("foreman", 9, 9) s.boss.hp = s.boss.max * 0.118 end) == "The boss had 12% left") check("no boss yet", at(5, function() end) == nil)
	check("the van", at(9, function(s) s.done = 75 end) == "The van was 50% of the way there") check("All night has its own words", at(0, function() end) == nil)
end
check("every boss has a card", (function() for k, T in D.FOES do if T.boss and not M.BOSSES[k] then return false end end return true end)())
check("the shake switch: on for an old save, junk is on, and it is remembered", Pr.clean(nil, NOW).cfg.shake and Pr.clean({ ver = 2, cfg = "x" }, NOW).cfg.shake and not Pr.clean({ ver = 2, cfg = { shake = false } }, NOW).cfg.shake) do local P = Pr.clean(nil, NOW) Pr.ACT.comfort(P, "shake") check("and can be turned", not P.cfg.shake) Pr.ACT.comfort(P, "shake") check("back too", P.cfg.shake) end

-- ---------- What a player sees ----------
F.me = F.addPlayer("New", 7)
local cur local new = Rules.new Rules.new = function(...) cur = new(...) return cur end
F.runClient()
local hold -- keeps the run from ending by itself
local function go(secs, each) if hold then cur.t = hold end for _ = 1, math.floor(secs * 30 + 0.5) do if each then each() end F.step(1 / 30) end end
local gui = F.me:FindFirstChild("PlayerGui")
local function shown(s) -- is this text on the screen?
	for _, o in gui:GetDescendants() do
		if o.ClassName == "TextLabel" and o.Text:find(s, 1, true) and o.TextTransparency < 1 then
			local up, yes = o, true
			while up and up ~= gui do if (up:IsA("GuiObject") and not up.Visible) then yes = false end up = up.Parent end
			if yes then return o end
		end
	end
	return nil
end
local function spot(x, z) F.root(F.me).CFrame = roblox.CFrame.new(x, 3, z) end
local function still(s) s.director, s.campStep, s.weapons = function() end, function() end, function() end end
go(1)
local function buttons() local n = 0 for _, o in gui:GetDescendants() do if o.ClassName == "TextButton" and (o.Text == "Gear" or o.Text == "Shop" or o.Text == "All night" or o.Text == "Your corner") then local up, yes = o, true while up and up ~= gui do if up:IsA("GuiObject") and not up.Visible and up.Name ~= "over" then yes = false end up = up.Parent end n += yes and 1 or 0 end end return n end
check("before the first run the menu is short", buttons() == 0, buttons())
F.ask(F.me, "play", 1) go(0.6)
check("level 1 says what is new", shown("Groceries") ~= nil and shown("It makes you stronger") ~= nil) go(8) check("and the card leaves again", shown("It makes you stronger.") == nil and shown("Stand on a bag to take it") == nil)
still(cur) table.clear(cur.foes) cur.players[7].safe = 1e9 hold = 20 go(6)
local function serverQuiet() for _, p in cur.players do p.bags, p.pending, p.xp, p.hp = nil, 0, 0, p.max end end
serverQuiet()
-- a close one
local function dodge(how, color)
	spot(0, 0) go(6) spot(0, 0) go(0.1)
	F.tell("fx", { { "warn", "circle", 0, 0, 5, 0, 1, color } })
	go(0.8) if how ~= "stay" then spot(12, 0) end go(how == "early" and 0.05 or 0.1) if how == "hurt" then go(0.15) F.tell("hurt") end
	local seen = false go(0.9, function() seen = seen or shown("Close one!") ~= nil end) return seen
end
check("out at the last moment: close one!", dodge("out")) check("who stays inside hears nothing", not dodge("stay")) check("nor does who was hit after all", not dodge("hurt")) check("a coloured circle is no danger", not dodge("out", roblox.Color3.new(0, 1, 0)))
do spot(0, 0) go(6) F.tell("fx", { { "warn", "circle", 0, 0, 5, 0, 1 } }) go(0.3) spot(12, 0) local seen = false go(1.6, function() seen = seen or shown("Close one!") ~= nil end) check("out in good time is nothing special", not seen) end
-- rows
local was = F.sounds.Feel or 0
cur.rowOf = function(_, p) return p.fake or 0 end
cur.players[7].fake = 30 go(0.4) check("a row has a name", shown("On a roll!") ~= nil and shown("30 in a row") ~= nil and (F.sounds.Feel or 0) > was) cur.players[7].fake = 310 go(0.4) check("a longer one has a bigger name", shown("Unstoppable!") ~= nil) cur.players[7].fake = 0 go(3) check("over: gone", shown("in a row") == nil and shown("Unstoppable!") == nil)
-- hurt, and weak
local function edge() for _, o in gui:GetDescendants() do if o.Name == "Edge" then return o end end end
F.tell("hurt") go(0.07) local red = edge().BackgroundTransparency check("a hit colours the edge, never all of it", edge().Visible and red < 0.6 and math.min(edge().Size.X.Scale, edge().Size.Y.Scale) < 0.2, red) go(1) check("for a moment", not edge().Visible)
for _, o in gui:GetDescendants() do if o.Name == "Hurt" then F.tell("hurt") check("the whole screen stays clear enough to see the circles", o.BackgroundTransparency >= 0.85, o.BackgroundTransparency) end end
go(1) cur.players[7].hp = cur.players[7].max * 0.2 cur.players[7].st.regen = 0 go(1) check("weak: the edge beats", edge().Visible) cur.players[7].hp = cur.players[7].max go(1) check("healed: it stops", not edge().Visible)
-- camera
local function shaken() local a, most = F.cam.CFrame.Position, 0 F.tell("fx", { { "boom", 0, 0, 14 } }) go(0.5, function() local r = F.root(F.me).CFrame.Position most = math.max(most, (F.cam.CFrame.Position - a).Magnitude) end) return most end
spot(0, 0) go(3) local much = shaken() check("a bang shakes the camera", much > 0.05, much)
F.ask(F.me, "comfort", "shake") go(1) check("the button says so", (function() for _, o in gui:GetDescendants() do if o.ClassName == "TextButton" and o.Text == "Shaking off" then return true end end end)()) much = shaken() check("switched off: it does not move at all", much < 1e-3, much) F.ask(F.me, "comfort", "shake") go(0.5)
-- the last seconds
local goalBox = shown("s left").Parent:FindFirstChildOfClass("UIScale") hold = nil cur.t = 49.9 local a = F.sounds.Feel or 0 local top = 1 go(3, function() top = math.max(top, goalBox.Scale) end) check("the last ten seconds tick", top > 1.05 and (F.sounds.Feel or 0) - a >= 5, top)
-- winning
cur.players[7].coins = 200 cur.t = 60.1 go(0.5) check("won", cur.over and cur.won) go(1.7) local done = false
local first = shown("+") check("the prizes count up", first ~= nil and shown("New there: Runners") ~= nil, first and first.Text) go(2.5) local got = {} for _, o in gui:GetDescendants() do if o.ClassName == "TextLabel" and o.Text:match("^%+%d+$") then table.insert(got, o.Text) end end
F.ask(F.me, "hello") check("and end on what you got", #got > 0 and not table.find(got, "+0"), table.concat(got, " "))
-- a boss: comes, and goes
F.ask(F.me, "leave") go(6) local P7 P7 = F.saved.p7 F.ask(F.me, "play", 1) go(0.5)
do
	still(cur) table.clear(cur.foes) cur.players[7].safe = 1e9 spot(0, 0) go(4) serverQuiet()
	local b = cur:spawn("foreman", 34, 0) b.sp, b.act, cur.boss, cur.L.goal = 0, 1e9, b, "boss" cur.met = true cur:show("boss", "The Foreman")
	local out_, far = false, 0 go(1.2, function() local v, on = F.cam:WorldToViewportPoint(F.root(F.me).CFrame.Position) out_ = out_ or not on or v.X < 150 or v.X > F.size.X - 150 far = math.max(far, F.cam.CFrame.Position.X) end)
	check("a boss gets a name card", shown("The Foreman") ~= nil and shown("Hard hat, harder head") ~= nil) check("the camera leans over", far > 8, far) check("and you stay in the picture", not out_) go(3) check("then it is as before", math.abs(F.cam.CFrame.Position.X) < 1 and shown("Hard hat, harder head") == nil, F.cam.CFrame.Position.X)
	local t0 = F.t cur:gridUp() cur:kill(b, cur.players[7]) go(0.2) check("beaten: the run is won", cur.over and cur.won) local secs = 0 while not shown("Level 1 clear") and secs < 6 do go(0.1) secs = F.t - t0 end check("a slow look first, and the results before the street closes", secs > 2 and secs < 4.5, secs)
	cur.L.goal = "survive"
end
go(6)
check("after it there is more: gear, shop, your corner", buttons() == 3, buttons())
-- losing
F.tell("start", { level = 2 }) go(0.1) F.tell("over", { won = false, level = 2, kills = 90, stars = 0, ups = 0, rank = 1, done = 0.7, grit = 70, got = {}, by = "tyres", short = "9 more seconds and you had it" }) go(0.2)
check("a loss says how near it was, and what helps", shown("9 more seconds and you had it. Tyres fall where you stay. Keep walking") ~= nil)
F.tell("start", { level = 2 }) go(0.1) F.tell("over", { won = false, level = 2, kills = 90, stars = 0, ups = 0, rank = 1, done = 0.1, grit = 70, got = {}, by = "spitter" }) go(0.2) check("somebody special has a line of their own", shown("Spitters keep their distance") ~= nil)
check("no script errors", #F.errors == 0, F.errors[1])
print(bad == 0 and "ALL GOOD" or bad .. " WRONG")
