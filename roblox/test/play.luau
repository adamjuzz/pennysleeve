-- Runs server and client together from the finished place file. lune run test/play OUTDIR LEVEL SECONDS WIDTH HEIGHT touch|keys
-- LEVEL 2005 is level 5 of encore 2, played by someone who has come that far
-- TALENTS=12 starts with that many steps of the talent path
-- LOOKS=petals,ladybird,leafpile wears a trail, a paint and a pop
-- ONLY=season,paints writes only these pictures
-- LOCALE=de lune run test/play ... plays it in another language
local process = require("@lune/process")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Fake = require("./fake")
local dir, level, secs, w, h, touch = process.args[1], tonumber(process.args[2]), tonumber(process.args[3]), tonumber(process.args[4]), tonumber(process.args[5]), process.args[6] == "touch"
local V2 = require("@lune/roblox").Vector2
local veteran = level >= 1000
local F = Fake.new({ locale = process.env.LOCALE, size = V2.new(w, h), touch = touch, nomesh = process.args[7] == "plain", badmesh = process.env.BADMESH and 0, saved = { p7 = { ver = 2, level = math.max(20, tonumber(process.args[2]) or 20), coins = 1700, bolts = 64, wood = 2, gold = 1, kills = 4210, rank = 14, rxp = 60, talents = tonumber(process.env.TALENTS) or 17, path = process.env.TALENTS and 2 or nil, picks = process.env.TALENTS and { 1, 2, 1, 2, 1, 2, 1, 2, 1, 2 } or nil, stars = { 3, 3, 2, 3, 2, 1 }, patrolAt = os.time() - 9000, quests = { 3, 210, 1 }, day = os.time() // 86400, season = { n = ((os.time() // 86400 + 3) // 7 + 1) // 4, pts = 430, free = 2 }, night = 700, look = { paint = "mint" }, looks = { mint = true },
	worn = { tool = 1, hat = 2, gloves = 3, jacket = 4, shoes = 5 }, gear = { { id = 1, k = "nail", q = 3, l = 12 }, { id = 2, k = "hardhat", q = 2, l = 8 }, { id = 3, k = "boxgloves", q = 1, l = 4 }, { id = 4, k = "raincoat", q = 4, l = 21 }, { id = 5, k = "wellies", q = 2, l = 3 },
	{ id = 6, k = "toolbelt", q = 5, l = 1 }, { id = 7, k = "lunchbox", q = 1, l = 1 }, { id = 8, k = "woolhat", q = 2, l = 1 }, { id = 9, k = "workgloves", q = 3, l = 1 }, { id = 10, k = "boxgloves", q = 1, l = 1 }, { id = 11, k = "boxgloves", q = 1, l = 2 }, { id = 12, k = "bird", q = 1, l = 1 }, { id = 13, k = "vest", q = 1, l = 1 }, { id = 14, k = "shoes", q = 2, l = 1 }, { id = 15, k = "bowl", q = 4, l = 1 } } } } })
if process.args[8] == "first" then F.saved.p7 = nil end -- somebody who has never played
if veteran then
	local P = F.saved.p7
	P.level, P.beaten, P.kills, P.dailies, P.enc, P.week, P.event, P.weeks = 60, 60, 38420, 31, {}, (os.time() // 86400 + 3) // 7, 143, 2
	for i = 1, 60 do P.stars[i] = i % 7 == 0 and 2 or 3 end
	for n = 1, level // 1000 do P.enc[n] = n < level // 1000 and 60 or level % 1000 + 3 end
	P.evoWins, P.elites, P.album, P.eventGot, P.titles, P.title = { nail = 10, saw = 4, bird = 7 }, { stomp = 20, split = 11 }, { foreman = 40, mayor = 9 }, { true, true, true, true, true, true, true }, { gran = true }, "enc1"
end
if process.args[8] == "corner" then -- a corner that somebody worked on for a while
	local P = F.saved.p7
	F.saved.p21 = { ver = 2, level = 30, beaten = 30, album = { foreman = 3 }, buddies = { duck = 1 }, coins = 0, corner = { own = { fountain = true, carousel = true, sofa = true, telescope = true, musicbox = true, bubbler = true, teatable = true }, plant = { n = 2, day = 1 }, spots = { "teatable", "telescope", "musicbox", "bubbler", "fountain", "carousel", "bench", "pot", "lamp", "boom", "st_foreman", "snowman" } } }
	P.level, P.beaten, P.coins, P.dailies, P.favs, P.kills, P.nices, P.blooms, P.weeks, P.masters = 40, 40, 2600, 9, 40, 9000, 23, 4, 1, 0
	P.album, P.buddies = { foreman = 9, frost = 3, ringmaster = 2, walker = 900, runner = 900, brute = 90, spitter = 90, bomber = 90 }, { duck = 3, cat = 2, hedgehog = 1 }
	P.corner = { seen = true, own = { sofa = true, campfire = true, pond = true, pinwheel = true, hammock = true, carousel = true, musicbox = true, bubbler = true, telescope = true, teatable = true, fountain = true }, plant = { n = 4, day = 5 },
		spots = { "hammock", "st_foreman", "lamp", "tramp", "campfire", "petbed", "duck", "pond", "sofa", "gnome", "", "pinwheel" } }
end
F.runServer()
F.me = F.addPlayer("Tester", 7)
F.client(F.place:GetService("ReplicatedStorage").Shared.Words).trace = function(o, s) o:SetAttribute("En", s) end -- so buttons can still be found by their English name
F.runClient()
F.apply = true
if process.args[8] == "crew" then -- other people on the server, and a friend in your team
	for i, q in { "Mango", "Biscuit", "Pebble", "Turnip", "Noodle" } do local p = F.addPlayer(q, 20 + i) F.ask(p, "hello") F.step(1 / 30) end
	for i = 21, 22 do F.ask(F.me, "ask", i) for _, p in F.players do if p.UserId == i then F.ask(p, "yes", 7) end end end
	for _, p in F.players do if p.UserId == 24 then F.ask(p, "play", 1) elseif p.UserId == 23 then F.ask(p, "ask", 7) end end
	for _ = 1, 45 do F.step(1 / 30) end
end
local function n(x) return math.floor(x * 100 + 0.5) / 100 end
local function hex(c) return string.format("#%02x%02x%02x", math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255)) end
local function partOut(p)
	if not p:IsA("BasePart") or p.ClassName == "Terrain" or p.ClassName == "SpawnLocation" or p.Transparency >= 1 or p.CFrame.Position.Y < -100 then return nil end
	local mesh = p:FindFirstChildOfClass("SpecialMesh")
	local kind = p.ClassName == "MeshPart" and p.MeshId or mesh and "ball" or p.Shape.Name
	local c, s = { p.CFrame:GetComponents() }, p.Size
	for i, v in c do c[i] = math.floor(v * 1000) / 1000 end
	return { k = kind, m = c, s = { n(s.X), n(s.Y), n(s.Z) }, c = hex(p.Color), o = 1 - p.Transparency, n = p.Material.Name == "Neon", sh = p.CastShadow }
end
local function dump(name)
	if process.env.ONLY and not table.find(process.env.ONLY:split(","), name) then return end
	F.settle()
	local parts, gui = {}, {}
	for _, p in F.place:GetService("Workspace"):GetDescendants() do
		local q = partOut(p)
		if q then table.insert(parts, q) end
	end
	local function walk(o, x, y, pw, ph, k, z)
		local class = o.ClassName
		if class == "ScreenGui" then for _, c in o:GetChildren() do walk(c, 0, 0, w, h, 1, 0) end return end
		if not (class == "Frame" or class == "TextLabel" or class == "TextButton" or class == "ViewportFrame" or class == "ScrollingFrame") or not o.Visible then return end
		local us = o:FindFirstChildOfClass("UIScale")
		local own = us and us.Scale or 1
		local S, P, A = o.Size, o.Position, o.AnchorPoint
		local bw, bh = (S.X.Scale * pw + S.X.Offset * k) * own, (S.Y.Scale * ph + S.Y.Offset * k) * own
		local list = o:FindFirstChildOfClass("UIListLayout")
		local kids = o:GetChildren()
		if list then
			table.sort(kids, function(a, b) return (a:IsA("GuiObject") and a.LayoutOrder or 0) < (b:IsA("GuiObject") and b.LayoutOrder or 0) end)
			bh = 14 * k
			for _, c in kids do if c.ClassName == "Frame" then bh += (c.Size.Y.Offset + 5) * k end end
		end
		local ax, ay = x + P.X.Scale * pw + P.X.Offset * k - A.X * bw, y + P.Y.Scale * ph + P.Y.Offset * k - A.Y * bh
		local st, co = o:FindFirstChildOfClass("UIStroke"), o:FindFirstChildOfClass("UICorner")
		local e = { x = n(ax), y = n(ay), w = n(bw), h = n(bh), bg = hex(o.BackgroundColor3), a = 1 - o.BackgroundTransparency, z = z + o.ZIndex, r = co and n(co.CornerRadius.Offset * k * own + co.CornerRadius.Scale * bh) or 0, st = st and { st.Thickness, hex(st.Color) } or nil }
		if class:sub(1, 4) == "Text" and o.Text ~= "" then
			e.t, e.tc, e.ts, e.ta, e.wrap, e.al, e.f = o.Text, hex(o.TextColor3), o.TextSize * k * own, 1 - o.TextTransparency, o.TextWrapped, o.TextXAlignment.Name, o.Font.Name == "FredokaOne" and "F" or "G"
			e.stroke = o.TextStrokeTransparency < 1
		elseif class == "ViewportFrame" and o:FindFirstChildOfClass("Camera") then
			local cam = o:FindFirstChildOfClass("Camera")
			e.v = { cam = { cam.CFrame:GetComponents() }, fov = cam.FieldOfView, parts = {} }
			for _, p in o:GetChildren() do local q = partOut(p) if q then table.insert(e.v.parts, q) end end
		end
		table.insert(gui, e)
		local cx, cy = ax, ay
		if list then
			local yy = ay + 7 * k
			for _, c in kids do
				if c.ClassName == "Frame" then walk(c, ax + 8 * k, yy, bw - 16 * k, bh, k * own, z + o.ZIndex) yy += (c.Size.Y.Offset + 5) * k end
			end
			return
		end
		for _, c in kids do
			local down = class == "ScrollingFrame" and o.CanvasPosition.Y or 0 -- how far it is scrolled
			if class == "ScrollingFrame" and c:IsA("GuiObject") and ((c.Position.Y.Offset + c.Size.Y.Offset - down) * k > bh or c.Position.Y.Offset - down < -4) then continue end
			walk(c, cx, cy - down * k, bw, bh, k * own, z + o.ZIndex)
		end
	end
	local pg = F.me:FindFirstChild("PlayerGui")
	for _, g in pg:GetChildren() do walk(g, 0, 0, w, h, 1, 0) end
	local L = F.place:GetService("Lighting")
	local r = F.root(F.me).CFrame.Position
	fs.writeFile(`{dir}/{name}.json`, serde.encode("json", { w = w, h = h, cam = { F.cam.CFrame:GetComponents() }, fov = F.cam.FieldOfView, parts = parts, meshes = F.meshList(), gui = gui, clock = L.ClockTime, bright = L.Brightness, amb = hex(L.OutdoorAmbient), me = { r.X, r.Z } }))
end
for _ = 1, 20 do F.step(1 / 30) end
dump("menu")
if process.args[8] == "pages" then -- every page of the menu, used the way a finger would
	local function press(want, nth)
		local hit
		for _, b in F.me:FindFirstChild("PlayerGui"):GetDescendants() do
			if b.ClassName == "TextButton" and b.Visible and (b:GetAttribute("En") or b.Text):find(want, 1, true) then hit = b if not nth then break end end
		end
		assert(hit, "no button " .. want) F.fire(hit.Activated) for _ = 1, 45 do F.step(1 / 30) end
	end
	press("Gear") dump("gear") press("Upgrade") press("Skills") for _, b in F.me.PlayerGui:GetDescendants() do if b.ClassName == "TextButton" and b.Visible and (b:GetAttribute("En") or b.Text):find("Learn for", 1, true) then press("Learn for") break end end dump("talents") press("Weapons") dump("weapons") press("Moves") dump("moves") press("Buddies") press("Adopt") press("Feed") dump("buddies") press("Album") dump("album") press("Crates") dump("crates") press("Open (") dump("found") press("Continue")
	press("Daily") dump("daily") press("Spin") dump("spin") press("Spin (") for _ = 1, 150 do F.step(1 / 30) end press("Continue") press("Back") press("Take") press("Continue") press("Gear") press("Merge everything") dump("gear2") press("Continue") press("Shop") dump("shop")
	press("Street") press("All night") F.tell("top", { { id = 1, name = "Example one", secs = 734 }, { id = 7, name = "Tester", secs = 391 }, { id = 3, name = "Example two", secs = 208 } }) dump("night") press("Back") press("Daily challenge") dump("today") press("Back") press("Skills") press("Hats") dump("hats0") F.ask(F.me, "hat", "propeller") for _ = 1, 45 do F.step(1 / 30) end dump("hats")
	press("Daily") press("Weekly event") dump("week") press("Daily") press("Mastery") dump("mastery") press("Your titles") dump("titles")
	press("Daily") press("Season") dump("season") press("See the season pass") dump("seasonpass") press("Daily") press("Looks") dump("trails") press("Paints") dump("paints") press("Pops") dump("pops")
	F.ask(F.me, "season") for _ = 1, 45 do F.step(1 / 30) end dump("seasongot") press("Continue") F.tell("over", { won = true, level = 6, kills = 420, time = 80, stars = 2, opened = true, ups = 1, rank = 6, season = { add = 26, double = true, pts = 426 }, award = { "bowl", 312 }, got = { { k = "coins", n = 188 }, { k = "event", n = 3 } } }) for _ = 1, 50 do F.step(1 / 30) end dump("seasonover") press("Continue")
	if veteran then
		press("Street") dump("encore") press("Story") dump("story") press(tostring(level // 1000)) press("<")
		press("Daily") press("Weekly event") F.ask(F.me, "week", 10) for _ = 1, 45 do F.step(1 / 30) end dump("weekgot") press("Continue")
		F.tell("over", { won = true, level = 5, encore = 2, kills = 420, opened = true, ups = 1, rank = 15, got = { { k = "coins", n = 688 }, { k = "bolts", n = 6 }, { k = "gold", n = 1 }, { k = "gear", gear = "woolhat", q = 3, n = 1 }, { k = "event", n = 5 } } }) for _ = 1, 50 do F.step(1 / 30) end dump("encoreover") press("Continue")
	end
end
if process.args[8] == "corner" then
	local V3 = require("@lune/roblox").Vector3
	local other = F.addPlayer("Mango", 21) F.ask(other, "hello")
	local function go(n) for _ = 1, n do F.step(1 / 30) end end
	local function walk(x, z) local r = F.root(F.me) r.CFrame = require("@lune/roblox").CFrame.new(700 + x, 3, z) go(20) end
	F.fire(F.players[2].CharacterAdded, F.players[2].Character) go(20)
	F.ask(F.me, "corner") go(90) dump("corner")
	walk(11, 9) dump("cornerempty") F.actions.Corner(nil, { Name = "Begin" }, nil) -- nothing is tied to no key
	F.actions.Corner(nil, require("@lune/roblox").Enum.UserInputState.Begin, { KeyCode = require("@lune/roblox").Enum.KeyCode.F }) go(60) dump("cornerpick")
	F.ask(F.me, "cornerput", "11 st_frost") F.actions.Corner(nil, require("@lune/roblox").Enum.UserInputState.Begin, { KeyCode = require("@lune/roblox").Enum.KeyCode.ButtonB }) go(5)
	for _, b in F.me.PlayerGui:GetDescendants() do if b.ClassName == "TextButton" and b.Text == "Close" and b.Parent.Visible then F.fire(b.Activated) end end go(30)
	walk(-7, -8) F.ask(F.me, "cornerwater") go(40) dump("cornerplant")
	F.ask(F.me, "cornerlist") for _, b in F.me.PlayerGui.HordeStreetCorner:GetDescendants() do if b.ClassName == "TextButton" and b.Text == "Visit others" and b.Visible and b.Parent.Visible then F.t += 1 F.fire(b.Activated) break end end for i = 1, 2 do F.tell("corners", { { id = 21, name = "Mango", n = 12, friend = true, nice = true, home = true }, { id = 30, name = "Averyveryverylongname99", n = 4, nice = true }, { id = 31, name = "Pebble", n = 0, nice = false } }) end go(10) dump("cornervisits")
	F.server(F.place:GetService("ReplicatedStorage").Shared.Progress) F.ask(F.me, "corner", 21) go(60) dump("cornerother")
	print("errors", #F.errors) process.exit(0)
end
if process.args[8] == "crew" then
	dump("home") for _, b in F.me:FindFirstChild("PlayerGui"):GetDescendants() do if b.ClassName == "TextButton" and b.Text:sub(1, 5) == "Team " then F.fire(b.Activated) end end for _ = 1, 9 do F.step(1 / 30) end dump("team")
	for _, b in F.me:FindFirstChild("PlayerGui"):GetDescendants() do if b.ClassName == "TextButton" and b.Text:find("Before you publish", 1, true) then F.fire(b.Activated) end end dump("check")
end
if process.args[9] == "boss" then -- meet the boss early, van early, and take little damage, to look at the fight
	local L = F.server(F.place:GetService("ReplicatedStorage").Shared.Data).LEVELS[level % 1000]
	L.at, L.dmg, L.mix.mole, L.mix.coach = 5, 0.1, 1, 0.5
	F.server(F.place:GetService("ServerScriptService").Sim).new = (function(old) return function(...) local s = old(...) s.vanT = 14 local add = s.addPlayer s.addPlayer = function(...) local p = add(...) p.inv.dog, p.inv.rocket = 4, 4 return p end return s end end)(F.server(F.place:GetService("ServerScriptService").Sim).new)
end
if process.args[10] then F.ask(F.me, "move", process.args[10]) for _ = 1, 9 do F.step(1 / 30) end end
if process.args[11] then -- a buddy and a favour of your choice
	local Rules, D = F.server(F.place:GetService("ServerScriptService").Sim), F.server(F.place:GetService("ReplicatedStorage").Shared.Data)
	local old = Rules.new
	Rules.new = function(...) local s = old(...) s.favT = 5 if process.args[9] == "street" then s.favT, s.surpriseT = 1e9, 7.4 end local add = s.addPlayer s.addPlayer = function(q, id, own, ...) own.buddy, own.buddyLv = process.args[11], 5 local p = add(q, id, own, ...) if process.args[13] == "teams" then p.inv = { nail = 3, rocket = 2, dog = 5, bird = 2 } p.items = { kit = 5, clover = 5, battery = 5, shoes = 5 } p.pending = 2 end return p end return s end
	table.clear(D.FAVOUR_ORDER) table.insert(D.FAVOUR_ORDER, process.args[12]) table.insert(D.FAVOUR_ORDER, process.args[12])
end
if process.args[15] then -- weapons of your choice: hose=5+kite=6 (6 and 7 are the final forms)
	local Sim = F.server(F.place:GetService("ServerScriptService").Sim)
	local old = Sim.new
	Sim.new = function(...) local s = old(...) local add = s.addPlayer s.addPlayer = function(q, ...) local p = add(q, ...) p.inv = {} for _, t in process.args[15]:split("+") do local k, n = table.unpack(t:split("=")) p.inv[k] = math.min(5, tonumber(n)) if tonumber(n) > 5 then p.evo[k] = tonumber(n) - 5 end end q:stats(p) q:showGear(p) return p end return s end
end
if process.args[14] then F.me:SetAttribute("Hat", process.args[14]) end
if process.env.LOOKS then -- LOOKS=petals,ladybird,leafpile: a trail, a paint and a pop
	local Sh, l = F.place:GetService("ReplicatedStorage").Shared, process.env.LOOKS:split(",")
	F.me:SetAttribute("Trail", l[1]) F.me:SetAttribute("Paint", l[2]) F.client(F.place:GetService("StarterPlayer").StarterPlayerScripts.LooksView).worn = F.client(Sh.Looks).GET[l[3]]
end
F.ask(F.me, "play", level)
if process.args[8] == "first" then -- wild bags and a loss
	for _ = 1, 30 do F.step(1 / 30) end
	local function wild(k, t) return { x = F.root(F.me).CFrame.Position.X + t, z = F.root(F.me).CFrame.Position.Z - 7, land = 0.1, big = true, items = { { type = "wild", k = k, icon = ({ giant = "shoes", party = "boombox", risk = "fuel" })[k], n = 1, to = 1 } } } end
	F.tell("bags", { wild("giant", -10), wild("party", 0), wild("risk", 10) }) for _ = 1, 40 do F.step(1 / 30) end dump("wild")
	F.tell("over", { won = false, level = 6, kills = 420, time = 80, stars = 1, ups = 0, rank = 6, done = 0.87, grit = 112, half = true, award = { "slip", 214 }, got = { { k = "coins", n = 88 }, { k = "bolts", n = 6 } } }) for _ = 1, 50 do F.step(1 / 30) end dump("close")
	print(`errors {#F.errors} {F.errors[1]}`)
	return
end
-- a simple player: runs in a big circle, and goes for bags
local want, shots, near = nil, {}, 0
local pat = F.place:GetService("ReplicatedStorage")
local tapped = {}
F.event(pat.Msg, "OnClientEvent"):Connect(function(what, a) if what == "bags" then want = #a > 0 and a or nil end end)
local worst, sum, count = 0, 0, 0
for i = 1, secs * 30 do
	local r = F.root(F.me)
	local p = r.CFrame.Position
	local a = i / 30 * 0.25
	local tx, tz = math.sin(a) * 40, math.cos(a) * 40
	if want then tx, tz = want[1].x, want[1].z end
	local d = require("@lune/roblox").Vector3.new(tx - p.X, 0, tz - p.Z)
	if d.Magnitude > 1 then r.CFrame = require("@lune/roblox").CFrame.new(p + d.Unit * 21 / 30) * r.CFrame.Rotation end
	local t0 = os.clock()
	F.step(1 / 30)
	local ms = (os.clock() - t0) * 1000
	worst, sum, count = math.max(worst, ms), sum + ms, count + 1
	if i % 90 == 0 then F.ask(F.me, "kick") end
	if process.args[10] and i > 360 and (i % 90 == 10 or i % 90 == 24) then dump("move" .. i) end
	if want and want[1].land and not tapped[want] and i > secs * 15 then tapped[want] = 0 end
	if want and tapped[want] then
		tapped[want] += 1
		if tapped[want] == 26 and process.args[13] == "teams" and not shots.near then shots.near = true dump("near") end
		if tapped[want] == 16 and not shots.air then shots.air = true dump("air") end
		if tapped[want] == 36 and not shots.bags then shots.bags = true dump("bags") end
	end
	if process.args[9] and i % 60 == 0 and i > 240 then dump("t" .. i // 30) end
	if #F.errors > 3 then break end
end
F.tell("fx", { { "gear", 7, { "nail", "boom", "bowl", "mine", "bird" } } })
for _ = 1, 3 do F.step(1 / 30) end
dump("end")
F.tell("offer", { secs = 10, have = 0 }) F.step(1 / 30) dump("down")
F.tell("over", { won = true, level = 6, kills = 420, time = 80, stars = 2, opened = true, ups = 1, rank = 6, award = { "bowl", 312 }, got = { { k = "coins", n = 188 }, { k = "bolts", n = 6 }, { k = "wood", n = 1 }, { k = "gear", gear = "woolhat", q = 3, n = 1 } } })
for _ = 1, 100 do F.step(1 / 30) if _ == 25 then dump("finale") end end
dump("over")
print(`errors {#F.errors} | average frame {n(sum / count)} ms, worst {n(worst)} | parts moved per frame {F.moved} | {math.floor(F.bytes / secs / 1000)} KB/s fast, {math.floor(F.reliable / secs / 1000)} KB/s sure`)
local s = {}
for k, v in F.sounds do table.insert(s, k .. v) end
print("sounds " .. table.concat(s, " "))
