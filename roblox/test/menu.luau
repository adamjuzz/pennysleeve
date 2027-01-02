-- The loading screen, the logo and the first screen. Run: lune run test/menu (or only one part: load, never, late, nosave, menu)
-- How it looks: test/look.luau and tools/look.py
local roblox = require("@lune/roblox")
local Fake = require("./fake")
local process = require("@lune/process")
local part = process.args[1]
if not part then -- one pretend Roblox for each part
	local bad = 0
	for _, k in { "load", "never", "late", "nosave", "menu" } do
		local r = process.exec("lune", { "run", "test/menu", k })
		print((r.stdout:gsub("%s+$", "")))
		if not r.ok then bad += 1 print("WRONG  part " .. k .. " " .. r.stderr) end
	end
	print(bad == 0 and "ALL GOOD" or `{bad} WRONG`)
	if bad > 0 then error("menu test failed") end
	return
end
local wrong = 0
local function check(what, ok, more)
	if not ok then wrong += 1 end
	print((ok and "ok     " or "WRONG  ") .. what .. (more ~= nil and "  " .. tostring(more) or ""))
end
local function new(saved, w, h, opt)
	opt = opt or {}
	opt.saved, opt.size, opt.touch, opt.nomesh = { p7 = saved }, roblox.Vector2.new(w or 844, h or 390), (h or 390) < 1000, true
	local F = Fake.new(opt)
	F.env.warn, F.env.print = function() end, function() end
	F.go = function(n) for _ = 1, n do F.step(1 / 30) end end
	F.wait = function(secs) for _ = 1, secs * 5 do F.step(0.2) end end
	F.first = function() F.place:GetService("Players").LocalPlayer = F.me coroutine.wrap(function() F.start(F.place:GetService("ReplicatedFirst").Start, "c") end)() end
	F.runServer()
	F.me = F.addPlayer("Tester", 7)
	return F
end
local function loading(F) return F.me.PlayerGui:FindFirstChild("Loading") end
local function percent(F) for _, t in loading(F):GetDescendants() do if t.ClassName == "TextLabel" and t.Text:find("%%$") then return tonumber(t.Text:match("%d+")) end end return nil end

-- ---------- The loading screen ----------
local F
if part == "load" then
	F = new()
	F.loading = true
	F.first()
	check("the loading screen is there at once, and Roblox's own one is gone", loading(F) ~= nil and F.ownScreen == true)
	F.go(60)
	local logo = loading(F):FindFirstChild("Logo", true)
	local word, low, spots, moved = {}, true, {}, 0
	for _, t in logo:GetDescendants() do
		if t.ClassName == "TextLabel" then
			word[t.Text] = (word[t.Text] or 0) + 1
			low = low and t.Visible and t.Position.Y.Offset > 0 and t.Position.Y.Offset < logo.Size.Y.Offset
			spots[t] = t.Position
		end
	end
	check("the logo has all letters, landed where they belong", low and word.H == 8 and word.E == 24 and word.T == 16 and word.O == 8 and word.S == 8)
	local was = percent(F)
	F.wait(25)
	for t, p in spots do moved += t.Position ~= p and 1 or 0 end
	check("after the hop the letters are still", moved == 0)
	check("it waits while Roblox still loads, and the bar does not pretend", loading(F) ~= nil and percent(F) == was, percent(F))
	F.loading = false
	F.go(5)
	check("the bar moves when Roblox has everything", percent(F) > was, percent(F))
	F.runClient()
	F.go(3)
	local n = 0
	while loading(F) and n < 300 do F.go(1) n += 1 end
	check("gone as soon as your progress is here", n < 30, `{n} frames`)
	check("the menu is behind it", F.me.PlayerGui.HordeStreet.Menu.Visible)
	F.wait(12)
	check("and it does not come back", loading(F) == nil)
elseif part == "never" then
	F = new()
	F.loading = true
	F.first()
	F.wait(62)
	check("Roblox never gets ready: you get in after a minute", loading(F) == nil)
elseif part == "late" then
	F = new()
	F.first()
	F.wait(22)
	check("the game's own script never starts: gone after 20 seconds", loading(F) == nil)
elseif part == "nosave" then
	F = new(nil, 844, 390, { badload = true })
	F.first()
	F.runClient()
	F.wait(10)
	check("saving is down: still gone within 10 seconds", loading(F) == nil)
else
-- ---------- The first screen ----------
-- where something is, in pixels. inset: what the notch takes on the left and on top
local function rect(o)
	if o.ClassName == "ScreenGui" then return { 0, 0, F.cam.ViewportSize.X, F.cam.ViewportSize.Y, 1 } end
	local p = rect(o.Parent)
	local pad = o.Parent:FindFirstChildOfClass("UIPadding")
	if pad then p[1] += pad.PaddingLeft.Offset * p[5] p[2] += pad.PaddingTop.Offset * p[5] p[3] -= (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) * p[5] p[4] -= (pad.PaddingTop.Offset + pad.PaddingBottom.Offset) * p[5] end
	local us = o:FindFirstChildOfClass("UIScale")
	local own = us and us.Scale or 1
	local w, h = (o.Size.X.Scale * p[3] + o.Size.X.Offset * p[5]) * own, (o.Size.Y.Scale * p[4] + o.Size.Y.Offset * p[5]) * own
	return { p[1] + o.Position.X.Scale * p[3] + o.Position.X.Offset * p[5] - o.AnchorPoint.X * w, p[2] + o.Position.Y.Scale * p[4] + o.Position.Y.Offset * p[5] - o.AnchorPoint.Y * h, w, h, p[5] * own }
end
local function shown(b) while b and b.ClassName ~= "ScreenGui" do if not b.Visible then return false end b = b.Parent end return true end
local function buttons()
	local l = {}
	for _, b in F.me.PlayerGui.HordeStreet.Menu:GetDescendants() do if b.ClassName == "TextButton" and shown(b) then table.insert(l, b) end end
	return l
end
local function area(b) local r = rect(b) return r[3] * r[4] end
local function play() for _, b in buttons() do if b.Text == "Play" then return b end end return nil end
F = new()
local hud
local Hud = F.client(F.place:GetService("StarterPlayer").StarterPlayerScripts.Hud)
local make = Hud.new
Hud.new = function(...) hud = make(...) return hud end
F.runClient() F.go(60)
local names = {}
for _, b in buttons() do table.insert(names, b.Text) end
table.sort(names)
check("somebody new sees only what is needed", #names <= 4, table.concat(names, ", "))
F.ask(F.me, "play", 1) F.go(20) check("and can play", not F.me.PlayerGui.HordeStreet.Menu.Visible)

local base = table.clone(hud.profile)
hud.setRun(false)
for _, z in { { 844, 390 }, { 667, 375 }, { 390, 844 }, { 360, 640 }, { 1024, 768 }, { 1280, 720 }, { 1920, 1080 } } do
	for _, level in { 1, 2, 20 } do
		local P = table.clone(base)
		P.level, P.kills, P.beaten = level, 300, level - 1
		F.cam.ViewportSize = roblox.Vector2.new(z[1], z[2])
		hud.level = level
		hud.setProfile(P) F.go(3)
		local l, off, small, under, most = buttons(), nil, 999, nil, 0
		for _, b in l do
			local r = rect(b)
			if r[1] < 0 or r[2] < 0 or r[1] + r[3] > z[1] or r[2] + r[4] > z[2] then off = b.Text end
			if r[1] < 108 and r[2] < 52 then under = b.Text end
			small = math.min(small, r[3], r[4])
			if b.Text ~= "Play" then most = math.max(most, area(b)) end
		end
		local p = play()
		-- 667 x 375 is the smallest phone that is still around, 360 wide the narrowest
		check(`{z[1]} x {z[2]}, level {level}: {#l} buttons, none under Roblox's own, big enough, Play the biggest`, off == nil and under == nil and small >= (math.min(z[1], z[2]) < 380 and 38 or 43.5) and p ~= nil and area(p) > most * 1.1, `{off or ""}{under or ""} smallest {math.floor(small)}`)
	end
end
-- every page keeps inside the paper
F.cam.ViewportSize = roblox.Vector2.new(844, 390)
local panel, out = F.me.PlayerGui.HordeStreet.Menu.Stage.Panel, {}
local pages = 0
for _, q in panel:GetChildren() do
	if q.ClassName ~= "Frame" or q.Name == "Frame" then continue end
	pages += 1
	hud.open(q.Name) F.go(3)
	local P = rect(panel)
	for _, b in q:GetDescendants() do
		if not b:IsA("GuiObject") or not shown(b) or b:FindFirstAncestorOfClass("ScrollingFrame") then continue end
		local r = rect(b)
		if r[2] + r[4] > P[2] + P[4] + 1 or r[1] + r[3] > P[1] + P[3] + 1 then table.insert(out, `{q.Name}: {b:IsA("TextButton") and b.Text or b.Name}`) end
	end
end
check(`{pages} pages keep inside the paper`, pages >= 13 and #out == 0, table.concat(out, ", "))
end
check("no errors", #F.errors == 0 or part == "nosave", F.errors[1])
if wrong > 0 then error("menu test failed") end
