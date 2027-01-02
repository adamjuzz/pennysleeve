-- Writes down how the screens look, so that tools/look.py can draw them. After ./build.sh:
--   lune run test/look OUTDIR 844x390,1920x1080 [new|mid|far] [page,page]
--   python3 tools/look.py OUTDIR
-- new: never played. mid: level 20. far: everything open, encores too. Without page names it takes every page there is, also new
-- ones, and these: loading, won, lost, ask, settings, corner, run, down. A page under Skills is Skills.Hats. LOCALE=de in front: another language.
-- A phone (less than 600 high or wide) gets a notch, fingers and Roblox's own buttons. PLAIN=1: the simple models, much quicker
local process = require("@lune/process")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local Fake = require("./fake")
local dir, sizes, who, want = process.args[1], {}, process.args[3] or "mid", process.args[4] and process.args[4]:split(",")
for _, s in (process.args[2] or "844x390,1920x1080"):split(",") do
	local w, h = s:match("(%d+)x(%d+)")
	table.insert(sizes, { name = s, w = tonumber(w), h = tonumber(h) })
end
fs.writeDir(dir)

local day = os.time() // 86400
local P = { ver = 2, level = 20, beaten = 19, coins = 1700, bolts = 64, wood = 2, gold = 1, kills = 4210, rank = 14, rxp = 60, talents = 17, stars = { 3, 3, 2, 3, 2, 1 }, patrolAt = os.time() - 9000, quests = { 3, 210, 1 }, day = day, album = { foreman = 3, walker = 900, runner = 220, brute = 30 }, buddies = { duck = 2 },
	worn = { tool = 1, hat = 2, gloves = 3, jacket = 4, shoes = 5 }, gear = { { id = 1, k = "nail", q = 3, l = 12 }, { id = 2, k = "hardhat", q = 2, l = 8 }, { id = 3, k = "boxgloves", q = 1, l = 4 }, { id = 4, k = "raincoat", q = 4, l = 21 }, { id = 5, k = "wellies", q = 2, l = 3 },
	{ id = 6, k = "toolbelt", q = 5, l = 1 }, { id = 7, k = "lunchbox", q = 1, l = 1 }, { id = 8, k = "woolhat", q = 2, l = 1 }, { id = 9, k = "workgloves", q = 3, l = 1 }, { id = 10, k = "boxgloves", q = 1, l = 1 }, { id = 11, k = "boxgloves", q = 1, l = 2 }, { id = 12, k = "vest", q = 1, l = 1 }, { id = 13, k = "shoes", q = 2, l = 1 } } }
if who == "far" then
	P.level, P.beaten, P.kills, P.coins, P.bolts, P.dailies, P.enc, P.night, P.week, P.event, P.talents = 60, 60, 38420, 1284000, 12800, 31, { 60, 60, 12 }, 754, (day + 3) // 7, 143, 30
	for i = 1, 60 do P.stars[i] = 3 end
end
local first = sizes[1]
local function phone(z) return math.min(z.w, z.h) < 600 end
local F = Fake.new({ locale = process.env.LOCALE, size = roblox.Vector2.new(first.w, first.h), touch = phone(first), nomesh = process.env.PLAIN ~= nil, saved = { p7 = who ~= "new" and P or nil } })
local now = first
local function insets(o, z) -- left, top, right, bottom: what a phone with a notch leaves free
	local kind = o.ScreenInsets.Name
	local l, t, r, b = 0, 0, 0, 0
	if kind ~= "None" and phone(z) then
		if z.w > z.h then l, r, b = 47, 47, 21 else t, b = 47, 34 end
	end
	if kind == "CoreUISafeInsets" then t += 58 end
	return l, t, r, b
end
function F.gui:GetInsetArea(kind)
	local l, t, r, b = insets({ ScreenInsets = kind }, now)
	return roblox.Rect.new(l, t - 58, now.w - r, now.h - b - 58)
end
local function bar(z) -- the free part of the top bar
	F.gui.TopbarInset = roblox.Rect.new(phone(z) and 112 or 116, 0, z.w - (phone(z) and z.w > z.h and 94 or 0), 58)
end
bar(first)

-- ---------- Writing it down ----------
local function n(x) return math.floor(x * 1000 + 0.5) / 1000 end
local function u2(v) return { n(v.X.Scale), v.X.Offset, n(v.Y.Scale), v.Y.Offset } end
local function u1(v) return { n(v.Scale), v.Offset } end
local function hex(c) return "#" .. c:ToHex() end
local views, viewAt, used = {}, {}, {}
local function view(o)
	local cam = o:FindFirstChildOfClass("Camera")
	if not cam then return nil end
	local parts = {}
	for _, p in o:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			local kind = p.ClassName == "MeshPart" and p.MeshId or p:FindFirstChildOfClass("SpecialMesh") and "ball" or p.Shape.Name
			local c = { p.CFrame:GetComponents() }
			for i, v in c do c[i] = n(v) end
			used[kind] = true
			table.insert(parts, { k = kind, m = c, s = { n(p.Size.X), n(p.Size.Y), n(p.Size.Z) }, c = hex(p.Color) })
		end
	end
	local c = { cam.CFrame:GetComponents() }
	for i, v in c do c[i] = n(v) end
	local e = { cam = c, fov = cam.FieldOfView, parts = parts }
	local key = serde.encode("json", e)
	if not viewAt[key] then
		table.insert(views, e)
		viewAt[key] = #views
	end
	return viewAt[key]
end
local function fontOf(o)
	local ok, name = pcall(function() return o.Font.Name end)
	return ok and name or "Gotham"
end
local function walk(o)
	local class = o.ClassName
	if o.Name == "Checklist" then return nil end -- only the owner sees it, in Studio
	local top = class == "ScreenGui"
	if top and not o.Enabled or not top and not (o:IsA("GuiObject") and o.Visible) then return nil end
	local e = { class = class, name = o.Name, kids = {} }
	if top then
		e.order, e.inset = o.DisplayOrder, { insets(o, now) }
	else
		e.pos, e.size, e.anchor, e.z, e.rot, e.order = u2(o.Position), u2(o.Size), { o.AnchorPoint.X, o.AnchorPoint.Y }, o.ZIndex, o.Rotation, o.LayoutOrder
		e.bg, e.ba, e.clip, e.auto = hex(o.BackgroundColor3), n(1 - o.BackgroundTransparency), o.ClipsDescendants, o.AutomaticSize.Name
		if class:sub(1, 4) == "Text" then
			e.t, e.tc, e.ta, e.ts, e.font = o.Text, hex(o.TextColor3), n(1 - o.TextTransparency), o.TextSize, fontOf(o)
			e.wrap, e.scaled, e.ax, e.ay, e.cut, e.rich = o.TextWrapped, o.TextScaled, o.TextXAlignment.Name, o.TextYAlignment.Name, o.TextTruncate.Name ~= "None", o.RichText
			e.sa, e.sc = n(1 - o.TextStrokeTransparency), hex(o.TextStrokeColor3)
			e.en, e.raw = o:GetAttribute("En"), o:GetAttribute("Raw")
		elseif class == "ViewportFrame" then
			e.view = view(o)
		elseif class == "ScrollingFrame" then
			e.canvas, e.down, e.autocanvas = u2(o.CanvasSize), { o.CanvasPosition.X, o.CanvasPosition.Y }, o.AutomaticCanvasSize.Name
			e.bar, e.barc = o.ScrollBarThickness, hex(o.ScrollBarImageColor3)
		end
		if o:IsA("GuiButton") then e.press = o.Active and o.Interactable end
	end
	for _, c in o:GetChildren() do
		local k = c.ClassName
		if k == "UIScale" then e.scale = n(c.Scale)
		elseif k == "UICorner" then e.corner = u1(c.CornerRadius)
		elseif k == "UIStroke" and c.Enabled then
			e.strokes = e.strokes or {}
			table.insert(e.strokes, { w = c.Thickness, c = hex(c.Color), a = n(1 - c.Transparency), text = c.ApplyStrokeMode.Name == "Contextual" and class:sub(1, 4) == "Text" })
		elseif k == "UIGradient" and c.Enabled then
			local cs, ts = {}, {}
			for _, q in c.Color.Keypoints do table.insert(cs, { n(q.Time), hex(q.Value) }) end
			for _, q in c.Transparency.Keypoints do table.insert(ts, { n(q.Time), n(1 - q.Value) }) end
			e.grad = { c = cs, a = ts, rot = c.Rotation, off = { c.Offset.X, c.Offset.Y } }
		elseif k == "UIPadding" then e.pad = { u1(c.PaddingLeft), u1(c.PaddingTop), u1(c.PaddingRight), u1(c.PaddingBottom) }
		elseif k == "UIListLayout" then e.list = { pad = u1(c.Padding), dir = c.FillDirection.Name, hx = c.HorizontalAlignment.Name, vy = c.VerticalAlignment.Name }
		elseif k == "UIGridLayout" then e.grid = { cell = u2(c.CellSize), pad = u2(c.CellPadding) }
		elseif k == "UIAspectRatioConstraint" then e.ratio = c.AspectRatio
		elseif c:IsA("GuiObject") then
			local q = walk(c)
			if q then table.insert(e.kids, q) end
		end
	end
	return e
end

local hud
local function go(k) for _ = 1, k or 10 do F.step(1 / 30) end end
local shots = {}
local function shot(name)
	if want and not table.find(want, name) then return end
	for _, z in sizes do
		now, F.size = z, roblox.Vector2.new(z.w, z.h)
		F.cam.ViewportSize = F.size
		bar(z)
		go(hud and 2 or 10)
		local roots = {}
		for _, g in F.me.PlayerGui:GetChildren() do
			if g.ClassName == "ScreenGui" then
				local q = walk(g)
				if q then table.insert(roots, q) end
			end
		end
		fs.writeFile(`{dir}/{name}-{z.name}.json`, serde.encode("json", { w = z.w, h = z.h, phone = phone(z), roots = roots }))
	end
	table.insert(shots, name)
end

-- ---------- Going everywhere ----------
F.runServer()
F.me = F.addPlayer("Tester", 7)
local ok, Words = pcall(function() return F.client(F.place:GetService("ReplicatedStorage").Shared.Words) end)
if ok then Words.trace = function(o, s) o:SetAttribute("En", s) end end
F.loading = true
local early = F.place:GetService("ReplicatedFirst"):FindFirstChildOfClass("LocalScript")
if early then
	F.place:GetService("Players").LocalPlayer = F.me
	coroutine.wrap(function() F.start(early, "c") end)()
	go(50)
	shot("loading")
end
F.loading = false
local Hud = F.client(F.place:GetService("StarterPlayer").StarterPlayerScripts.Hud)
local make = Hud.new
Hud.new = function(...) hud = make(...) return hud end
F.runClient()
go(90)
while not hud do go() end
go(60)
local pg = F.me.PlayerGui
local pages = {}
for _, o in pg.HordeStreet:GetDescendants() do -- a page is a named frame next to the one called Street
	if o.Name == "Street" and o.ClassName == "Frame" then
		for _, q in o.Parent:GetChildren() do
			if q.ClassName == "Frame" and q.Name ~= "Frame" then table.insert(pages, q) end
		end
		break
	end
end
for _, q in pages do
	if want and not table.find(want, q.Name) and q.Name ~= "Skills" then continue end
	hud.open(q.Name)
	go()
	if q.Name == "Skills" then
		for _, s in q:GetChildren() do
			if s.ClassName == "Frame" and s.Name ~= "Frame" then
				hud.pickSub(s.Name)
				go()
				shot("Skills." .. s.Name)
			end
		end
	else
		shot(q.Name)
	end
end
hud.open("Street")
if who ~= "new" then
	F.tell("over", { won = true, level = 6, kills = 420, time = 80, stars = 2, opened = true, ups = 1, rank = 6, award = { "bowl", 312 }, got = { { k = "coins", n = 188 }, { k = "bolts", n = 6 }, { k = "wood", n = 1 }, { k = "gear", gear = "woolhat", q = 3, n = 1 } } }) go(140) shot("won")
	F.tell("over", { won = false, level = 6, kills = 420, time = 80, stars = 1, ups = 0, rank = 6, done = 0.87, grit = 112, half = true, award = { "slip", 214 }, got = { { k = "coins", n = 88 }, { k = "bolts", n = 6 } } }) go(140) shot("lost")
	for _, b in pg:GetDescendants() do if b.ClassName == "TextButton" and (b:GetAttribute("En") or b.Text) == "Continue" and b.Visible then F.fire(b.Activated) end end
	hud.invited({ id = 99, name = "Biscuit", level = 7 }) go() shot("ask")
	hud.invited({ id = 99, name = "Biscuit", level = 7 })
	for _, b in pg:GetDescendants() do if b.ClassName == "TextButton" and (b:GetAttribute("En") or b.Text) == "No thanks" and b.Visible then F.fire(b.Activated) end end
end
if not want or table.find(want, "settings") then
	hud.open("Street") hud.onSettings() go() shot("settings")
	for _, b in pg.HordeStreetSettings:GetDescendants() do if b.ClassName == "TextButton" and (b:GetAttribute("En") or b.Text) == "Close" then F.fire(b.Activated) end end
end
if who ~= "new" and (not want or table.find(want, "corner")) then
	F.ask(F.me, "corner") go(60) shot("corner")
end
if not want or table.find(want, "run") or table.find(want, "down") then
	F.ask(F.me, "play", 1) go(200) shot("run")
	F.tell("offer", { secs = 10, have = 0 }) go(2) shot("down")
end
-- only the models that were seen
local all, meshes = F.meshList(), {}
for i, q in all do if used["mesh" .. i] then meshes["mesh" .. i] = q end end
fs.writeFile(dir .. "/models.json", serde.encode("json", { views = views, meshes = meshes }))
print(`errors {#F.errors} {F.errors[1] or ""}| {#shots} screens: {table.concat(shots, " ")}`)
