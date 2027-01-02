-- The biggest crowd of the game on the screen of one player, counted and timed. lune run test/crowd [touch] [level]
-- Prints what Roblox would have to draw and how long our own scripts take for one picture, and fails when that grows past the budget.
-- The time is real Luau time on this computer (a cheap phone needs perhaps 5 to 10 times as long); drawing itself is not in it
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Fake = require("./fake")
local touch = table.find(process.args, "touch") ~= nil
local plain = table.find(process.args, "plain") ~= nil
local level = tonumber(process.args[#process.args]) or 40
local size = touch and roblox.Vector2.new(844, 390) or roblox.Vector2.new(1920, 1080)
local F = Fake.new({ touch = touch, size = size, live = true, nomesh = plain, roomy = process.env.ROOMY ~= nil, saved = { p7 = { ver = 2, level = 60, beaten = 60, coins = 0 } } })
F.runServer()
F.me = F.addPlayer("Tester", 7)
local SH = F.place:GetService("ReplicatedStorage").Shared
local L = F.server(SH.Data).LEVELS[level]
L.dmg = 0
L.time = 9999
local Sim = F.server(F.place:GetService("ServerScriptService").Sim)
local new = Sim.new
local sim
Sim.new = function(...)
	sim = new(...)
	local add = sim.addPlayer
	sim.addPlayer = function(q, ...)
		local p = add(q, ...)
		p.inv, p.dmg = {}, 0
		return p
	end
	return sim
end
F.runClient()
F.apply = true
for _ = 1, 400 do F.step(1 / 30) end
table.clear(F.errors)
local function count(where)
	local o = { parts = 0, tris = 0, shadow = 0, clear = 0, kinds = {}, shown = 0 }
	for _, p in where:GetDescendants() do
		if not p:IsA("BasePart") or p.Transparency >= 1 then continue end
		o.parts += 1
		if p.CFrame.Position.Y < -100 then continue end
		o.shown += 1
		local id = p.ClassName == "MeshPart" and p.MeshId or p.ClassName .. (p:FindFirstChildOfClass("SpecialMesh") and "ball" or p.ClassName == "Part" and p.Shape.Name or "")
		local t = p.ClassName == "MeshPart" and #F.meshes[tonumber(id:sub(5))].f or 100
		o.tris += t
		if p.CastShadow then o.shadow += t end
		if p.Transparency > 0 then o.clear += 1 end
		o.kinds[id .. p.Material.Name .. p.Transparency] = true
	end
	o.calls = 0
	for _ in o.kinds do o.calls += 1 end
	return o
end
F.ask(F.me, "play", level)
local worst, all, peak = 0, {}, 0
local moved = 0
local ws = F.place:GetService("Workspace")
local snaps = {}
for i = 1, 30 * 100 do
	local r = F.root(F.me)
	local a = i / 30 * 0.3
	local goal = roblox.Vector3.new(math.sin(a) * 34, 3, math.cos(a) * 34)
	local d = goal - r.CFrame.Position
	if d.Magnitude > 1 then r.CFrame = roblox.CFrame.new(r.CFrame.Position + d.Unit * math.min(d.Magnitude, 0.7)) end
	local render = F.render
	F.step(1 / 30)
	if i > 30 * 85 then
		F.render = nil
		F.apply, F.later = false, {} -- moving the parts of this pretend Roblox is not our own time: afterwards
		-- three pictures for each step of the server, as on a screen
		for _ = 1, 3 do
			local t0 = os.clock()
			render(1 / 90)
			table.insert(all, (os.clock() - t0) * 1000)
			moved += F.moved
		end
		F.render = render
		for _, q in F.later do for n, p in q[1] do p.CFrame = q[2][n] end end
		F.apply, F.later = true, nil
	end
	if #F.errors > 0 then break end
end
F.apply = true
for _ = 1, 4 do F.step(1 / 60) end
if #F.errors > 0 or #all == 0 then
	print("WRONG the fight stopped:", F.errors[1])
	process.exit(1)
end
table.sort(all)
local foes = 0
for _ in sim.foes do foes += 1 end
local drawn, street = count(ws.Drawn), { parts = 0, tris = 0, shadow = 0, calls = 0, shown = 0 }
local lights, labels, inst = 0, 0, 0
for _, o in ws:GetDescendants() do
	inst += 1
	if o:IsA("PointLight") and o.Enabled then lights += 1 end
end
for _, f in ws:GetChildren() do
	if f:IsA("Folder") and f.Name ~= "Drawn" or f.Name == "Street" then
		local s = count(f)
		for k in street do street[k] += s[k] end
	end
end
local shown = 0 -- labels: all there are, most of them on menu pages that are closed now. shown: those Roblox draws
local function open(o) while o and o:IsA("GuiObject") do if not o.Visible then return false end o = o.Parent end return true end
for _, o in F.me.PlayerGui:GetDescendants() do if o.ClassName == "TextLabel" and o.Visible then labels += 1 shown += open(o) and 1 or 0 end end
local editable, verts, tris = #F.meshes, 0, 0
for _, e in F.meshes do verts += #e.v tris += #e.f end
print(`{touch and "phone" or "computer"}{plain and ", simple models" or ""}, level {level}: {foes} zombies in the game`)
print(`  crowd and effects: {drawn.parts} parts, {drawn.shown} on the street, {drawn.tris} triangles, {drawn.shadow} more for shadows, {drawn.calls} kinds to draw, {drawn.clear} see-through`)
print(`  street: {street.shown} parts, {street.tris} triangles, {street.shadow} more for shadows, {street.calls} kinds to draw; {lights} lights`)
print(`  {inst} instances in the world, {labels} labels ({shown} on the screen); {editable} meshes made, {verts} corners, {tris} triangles`)
print(`  parts moved for one picture: {moved // math.max(1, #all)}; script time: usual {math.floor(all[#all // 2] * 100) / 100} ms, best (1 in 10) {math.floor(all[#all // 10] * 100) / 100} ms, slow (1 in 20) {math.floor(all[math.floor(#all * 0.95)] * 100) / 100} ms`)
if table.find(process.args, "what") then -- which models the triangles are in
	local by, list = {}, {}
	for _, p in ws.Drawn:GetDescendants() do
		if p.ClassName == "MeshPart" and p.CFrame.Position.Y > -100 then by[p.Name] = (by[p.Name] or 0) + #F.meshes[tonumber(p.MeshId:sub(5))].f end
	end
	for k, n in by do table.insert(list, { k, n }) end
	table.sort(list, function(a, b) return a[2] > b[2] end)
	for i = 1, math.min(12, #list) do print("    ", list[i][1], list[i][2]) end
end
print("errors", #F.errors)
-- The budget. A little above what was measured when it was set, and far below the 1,000,000 triangles and 1,000 draw calls that
-- Roblox's own guide names as an example for a weak device. Time is only printed: it depends on the computer
local bad = 0
local function most(what, got, max)
	if got > max then bad += 1 print(`WRONG {what}: {got}, at most {max}`) end
end
if level == 40 then
	if foes < 80 then bad += 1 print("WRONG not a full street, so this measured nothing:", foes) end
	most("triangles", drawn.tris + street.tris, touch and 450000 or 600000)
	most("triangles for shadows", drawn.shadow + street.shadow, touch and 220000 or 480000)
	most("parts on the street", drawn.shown + street.shown, 1700)
	most("kinds to draw", drawn.calls + street.calls, 220)
	most("parts moved for one picture", moved // #all, touch and 850 or 1300)
	most("labels", labels, 800)
	most("labels on the screen", shown, 60)
	most("lights", lights, 8)
end
print(bad == 0 and "ALL GOOD" or bad .. " WRONG")
if bad > 0 then process.exit(1) end
