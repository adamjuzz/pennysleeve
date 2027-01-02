-- Loading, memory and comfort on a phone. ./build.sh first, then: lune run test/phone (all parts, one after the other) or test/phone 2
local process = require("@lune/process")
local part = tonumber(process.args[1])
if not part then -- the pretend Roblox can be started once in a program
	local failed = {}
	for n = 1, 8 do
		local r = process.exec("lune", { "run", "test/phone", tostring(n) })
		print((r.stdout:gsub("%s+$", "")))
		if not r.ok then table.insert(failed, n) print(r.stderr) end
	end
	print(#failed == 0 and "EVERYTHING GOOD" or "WRONG in part " .. table.concat(failed, ", "))
	process.exit(#failed == 0 and 0 or 1)
end
local roblox = require("@lune/roblox")
local Fake = require("./fake")
local bad = 0
local function check(name, ok, got)
	if not ok then bad += 1 end
	print((ok and "ok    " or "WRONG ") .. name .. (got ~= nil and " -> " .. tostring(got) or ""))
end
local PHONE = roblox.Vector2.new(844, 390)
local function client(opt)
	opt.touch, opt.size, opt.live = true, PHONE, true
	local F = Fake.new(opt)
	F.warned = {}
	F.env.warn = function(...) table.insert(F.warned, table.concat({ ... }, " ")) end
	F.env.print = function() end
	F.runServer()
	F.me = F.addPlayer("Tester", 7)
	F.runClient()
	return F, F.place:GetService("ReplicatedStorage").Shared
end
local function smooth(ws) -- how many smooth and how many simple bodies are on the street
	local a, b = 0, 0
	for _, p in ws.Drawn:GetChildren() do
		if p.Name == "runner" or p.Name:find("^walker") then if p.ClassName == "MeshPart" then a += 1 else b += 1 end end
	end
	return a, b
end

-- 1. The light versions are of today's models, and fit the same joints
if part == 1 then
	local F = Fake.new({})
	local SH = F.place:GetService("ReplicatedStorage").Shared
	local D = F.use(SH.Data)
	local old, heavy, joints, missing, n = {}, {}, {}, {}, 0
	local function tris(q)
		local A = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
		local v = 0
		for i = 1, 4 do v = v * 64 + A:find(q.data:sub(i, i), 1, true) - 1 end
		local w = 0
		for i = 5, 8 do w = w * 64 + A:find(q.data:sub(i, i), 1, true) - 1 end
		return v % 256 + w // 65536 * 256
	end
	for _, file in SH.MeshLite:GetChildren() do
		n += 1
		local a, b = F.use(SH.Mesh[file.Name]), F.use(file)
		local all, few = 0, 0
		for i, q in a do
			all += tris(q)
			few += b[i] and tris(b[i]) or 0
			local p = b[i]
			if not p or p.joint ~= q.joint or p.up ~= q.up or q.pivot and (p.pivot[1] ~= q.pivot[1] or p.pivot[2] ~= q.pivot[2] or p.pivot[3] ~= q.pivot[3]) then joints[file.Name] = true end
		end
		if file.Source:match("From: (%d+ %d+)") ~= `{#a} {all}` or #a ~= #b then table.insert(old, file.Name) end
		local boss = all > 7000
		if D.FOES[file.Name] and few > (boss and 3300 or 2100) then table.insert(heavy, file.Name .. " " .. few) end
	end
	for k in D.FOES do if not SH.MeshLite:FindFirstChild(k) and SH.Mesh:FindFirstChild(k) then table.insert(missing, k) end end
	check("every zombie and boss has a light version", #missing == 0, table.concat(missing, " "))
	check(`{n} light versions are up to date (python3 tools/lite.py NAME)`, #old == 0, table.concat(old, " "))
	check("they have the same joints", next(joints) == nil, next(joints))
	check("they are light", #heavy == 0, table.concat(heavy, ", "))
end

-- 2. A phone as Roblox has them: room for 8 meshes, and the slow calls take a moment
if part == 2 then
	local F, SH = client({ slowmesh = 0.04 })
	local pg, ws = F.me.PlayerGui, F.place:GetService("Workspace")
	local secs = 0
	while pg:FindFirstChild("Loading") and secs < 60 do F.step(1 / 30) secs += 1 / 30 end
	check("the loading message is gone soon", secs < 15, `{math.floor(secs * 10) / 10} s`)
	local M = F.client(SH.Meshes)
	F.step(1 / 30)
	F.ask(F.me, "play", 1)
	for _ = 1, 30 * 8 do F.step(1 / 30) secs += 1 / 30 end
	local a, b = smooth(ws)
	check("the first zombies are smooth", a > 0 and b == 0, `{a} smooth parts, {b} simple ones`)
	while secs < 180 and not M.has("yarn") do F.step(1 / 30) secs += 1 / 30 end
	check("the rest comes by itself, while you play", secs < 120, `{math.floor(secs)} s`)
	for _ = 1, 1800 do if F.room.open + F.room.fixed == 0 then break end F.step(1 / 30) end
	check("nothing failed", next(M.failed) == nil and #F.warned == 0, next(M.failed) or F.warned[1])
	check("never more than 8 meshes at a time", F.room.most <= 8 and F.room.open == 0 and F.room.fixed == 0, `{F.room.most}, {F.room.open} left open`)
	check("all of them baked", M.loose == 0, M.baked)
	check("a phone gets the light bodies", M.light and ws.Drawn:FindFirstChild("walker") ~= nil)
	check("no errors", #F.errors == 0, F.errors[1])
end

-- 3. An older Roblox without baking, or no room left to bake: as many as fit, simple ones for the rest, and the game goes on
if part >= 3 and part <= 5 then
	local name = ({ "no baking", "the store is full", "not allowed" })[part - 2]
	local opt = ({ { nobake = true, slowmesh = 0.04 }, { full = 60, slowmesh = 0.04 }, { nomesh = true } })[part - 2]
	local F, SH = client(opt)
	local secs = 0
	while F.me.PlayerGui:FindFirstChild("Loading") and secs < 60 do F.step(1 / 30) secs += 1 / 30 end
	check(`{name}: the message goes away`, secs < 25, `{math.floor(secs * 10) / 10} s`)
	for _ = 1, 60 do F.step(1 / 30) end
	F.ask(F.me, "play", 1)
	for _ = 1, 30 * 10 do F.step(1 / 30) end
	local a, b = smooth(F.place:GetService("Workspace"))
	check(`{name}: there are zombies, and no errors`, a + b > 0 and #F.errors == 0, F.errors[1] or `{a} smooth parts, {b} simple ones`)
	check(`{name}: not too many meshes`, F.room.most <= 8, F.room.most)
end

-- 4. The level of detail finds its own way, and leaves a player who chose alone
if part == 6 then
	local F = Fake.new({})
	local function new(touch)
		local Q = F.start(F.place:GetService("StarterPlayer").StarterPlayerScripts.Quality, "q")
		Q.start(touch, nil)
		return Q
	end
	local function run(Q, fps, secs, inRun) for _ = 1, secs * fps do Q.frame(1 / fps, inRun ~= false) end end
	local Q = new(true)
	check("a phone starts in the middle", Q.level == 2)
	run(Q, 30, 60) check("30 pictures a second is fine", Q.level == 2, Q.level)
	run(Q, 20, 2) check("a short hiccup changes nothing", Q.level == 2, Q.level)
	run(Q, 60, 10) run(Q, 20, 12) check("too slow: less to draw", Q.level == 1, Q.level)
	run(Q, 20, 60) check("and never less than that", Q.level == 1)
	run(Q, 60, 50) check("fast again: back up, but a phone never gets the heavy bodies", Q.level == 2, Q.level)
	for _ = 1, 6 do run(Q, 20, 15) run(Q, 60, 50) end check("it does not go up and down for ever", Q.level == 1, Q.level)
	Q = new(false)
	run(Q, 15, 60, false) check("the menu does not count", Q.level == 3, Q.level)
	Q.frame(40, true) run(Q, 60, 3) check("nor does coming back from another app", Q.level == 3)
	Q.set({ pick = 1, shake = false, buzz = true }) check("the player decides", Q.level == 1 and Q.shake == false)
	run(Q, 120, 60) check("and it stays so", Q.level == 1)
	Q.set({ pick = 0, shake = true, buzz = true }) check("by itself again", Q.level == 3)
end

-- 5. The Settings panel, the stripes around a red circle, shaking and buzzing
if part == 7 then
	local F, SH = client({})
	for _ = 1, 30 do F.step(1 / 30) end
	local gui = F.me.PlayerGui.HordeStreetSettings
	local function press(s) for _, b in gui:GetDescendants() do if b.ClassName == "TextButton" and b.Text == s then F.t += 1 F.fire(b.Activated) F.step(1 / 30) return true end end return false end
	local function open() for _, b in F.me.PlayerGui.HordeStreet:GetDescendants() do if b.ClassName == "TextButton" and b.Text == "Settings" then F.fire(b.Activated) F.step(1 / 30) return true end end return false end
	local panel = gui:FindFirstChild("Panel", true)
	check("nothing lies over the menu", not panel.Visible)
	check("Settings opens", open() and panel.Visible)
	F.pad = true
	for _ = 1, 20 do F.step(1 / 30) end
	local at = F.picked()
	check("a controller stays in the panel", at and at:IsDescendantOf(panel), at and at.Text)
	F.pad = nil
	local P
	F.heard = function(_, what, p) if what == "profile" then P = p end end
	check("the picture", press("Fast") and P.cfg.pick == 1, P and P.cfg.pick)
	check("shaking off", press("Shaking on") and P.cfg.shake == false)
	check("buzzing off", press("Buzzing on") and P.cfg.buzz == false)
	check("nonsense is refused", (function() P = nil for _, x in { "pick9", "pick", 3, "mute", {} } do F.ask(F.me, "comfort", x) end return P == nil end)())
	check("sound off", press("Sound on") and P.mute == true)
	check("and on again", press("Sound off") and not P.mute)
	check("Close closes", press("Close") and not panel.Visible)
	F.ask(F.me, "play", 1)
	for _ = 1, 20 do F.step(1 / 30) end
	local at = F.cam.CFrame.Position
	F.tell("fx", { { "boom", 0, 0, 14 } })
	F.step(1 / 30)
	check("the picture stays still when shaking is off", (F.cam.CFrame.Position - at).Magnitude < 0.01, (F.cam.CFrame.Position - at).Magnitude)
	F.tell("hurt") F.step(1 / 30) check("and nothing buzzes", next(F.buzzed) == nil)
	local ws = F.place:GetService("Workspace")
	F.apply = true
	local function rims() local n = 0 for _, p in ws.Drawn:GetChildren() do if p.Name:find("^hazard") and p.CFrame.Position.Y > -1 then n += 1 end end return n end
	local none = rims()
	F.tell("fx", { { "warn", "circle", 5, 5, 6, 0, 1 }, { "warn", "line", 5, 5, 1, 20, 1 }, { "hint", 9, 9, 6, 1 } })
	F.step(1 / 30)
	check("stripes around what hurts, none around what helps", rims() - none == 2, rims() - none)
	for _ = 1, 45 do F.step(1 / 30) end
	check("and gone in time", rims() <= none, rims())
	check("no errors", #F.errors == 0, F.errors[1])
end

-- 6. An evening: many runs, with every kind of zombie. What is kept for later must not pile up
if part == 8 then
	local F, SH = client({})
	for _ = 1, 30 do F.step(1 / 30) end
	local Net, D = F.server(SH.Net), F.server(SH.Data)
	local ws, snap = F.place:GetService("Workspace"), F.place:GetService("ReplicatedStorage").Snap
	local kinds = {}
	for i, k in D.KINDS do if D.FOES[k] then table.insert(kinds, i) end end
	local function inst() return #ws:GetDescendants() + #F.me.PlayerGui:GetDescendants() end
	local function round(n)
		F.tell("start", { level = n % 50 + 1 })
		for i = 1, 24 do
			local list = {}
			for j = 1, 70 do list[j] = { id = j, kind = kinds[(n * 7 + j) % #kinds + 1], x = j % 12 * 4 - 20, z = j // 12 * 5 - 12, rot = 1, a = 100, s = 1 + (n + j) % 5 / 10 } end
			for _, b in Net.pack(list) do snap:FireClient(F.me, b) end
			F.tell("fx", { { "warn", "circle", 3, 3, 5, 0, 0.3 }, { "boom", 1, 1, 9 }, { "pop", i }, { "n", 2, 2, 14, true }, { "pot", 2, 3, 0.5, 5 }, { "elite", i, "Stomper", "ff0000", true } })
			F.step(1 / 15)
		end
		F.tell("over", { won = false, level = 5, kills = 1, time = 5, stars = 0, ups = 0, rank = 1, done = 0.1, grit = 0, got = {} })
		for _ = 1, 30 do F.step(1 / 15) end
		F.tell("lobby")
		for _ = 1, 10 do F.step(1 / 15) end
	end
	for n = 1, 4 do round(n) end
	local early = inst()
	for n = 5, 24 do round(n) end
	local late = inst()
	check("twenty more runs leave no heap of things", late < early * 1.25 + 300, `{early} things after 4 runs, {late} after 24`)
	check("no errors", #F.errors == 0, F.errors[1])
end
print(bad == 0 and "ALL GOOD" or bad .. " WRONG")
if bad > 0 then process.exit(1) end
