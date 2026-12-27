-- Draws moves as rows of frames, to check the animation. lune run test/moves OUT.json kind:move,kind:move,...
-- moves: walk, claw, rise, dance0-2, hit, fall0-2, or a boss act (charge, girders, tyres, burst, fuse, spit), or "go" for weapons and birds
local process, roblox = require("@lune/process"), require("@lune/roblox")
local Fake = require("./fake")
local F = Fake.new({})
local SH = F.place:GetService("ReplicatedStorage").Shared
local Models = F.use(SH.Models)
local Animate = F.use(F.place:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("Animate", true))
local CF, rows, parts, need = roblox.CFrame, process.args[2]:split(","), {}, {}
for _, r in rows do table.insert(need, r:split(":")[1]) end
assert(F.use(SH.Meshes).load(need))
local COLS, gap, deep = 9, 8, 9.5
local LEN = { toss = 0.9, leap = 0.95, arms = 3, heal = 0.7, scratch = 2.4, floor = 4, crowd = 1.2, snowballs = 1.1, spikes = 1.1, juggle = 1.8, vanish = 0.45, hat = 1.3, shout = 0.7, walk = 1, claw = 0.8, rise = 0.64, hit = 0.26, charge = 1.7, girders = 1.5, tyres = 1.1, burst = 1.2, fuse = 0.75, spit = 0.5, fall0 = 0.72, fall1 = 0.72, fall2 = 0.72, go = 0.5, dance0 = 0.85, dance1 = 0.85, dance2 = 0.85, deliver = 0.7, trolley = 2.2, dizzy = 1.5, hush = 2.4, hands = 3, chime = 2, gong = 1.5, yarn = 1.1, stitch = 1.2, cage = 1.4, bubbles = 1.2, spin = 1.6, socks = 1.4 }
local SPEED = { runner = 13, bomber = 11, brute = 5, foreman = 6, tyreking = 6 }
local BIG = { gong = 1.5, purl = 1.5, suds = 1.5, captain = 1.5, queen = 1.5, professor = 1.5, mayor = 1.5, dj = 1.5, frost = 1.5, ringmaster = 1.5, brute = 1.3, foreman = 1.5, tyreking = 1.5 }
for ri, r in rows do
	local kind, move = table.unpack(r:split(":"))
	local big = kind == "foreman" or kind == "tyreking" or kind == "frost" or kind == "ringmaster" or kind == "dj" or kind == "captain" or kind == "queen" or kind == "professor" or kind == "mayor" or kind == "gong" or kind == "purl" or kind == "suds"
	for c = 0, COLS - 1 do
		local m = Models.build(kind, BIG[kind] or 1, nil)
		local len = LEN[move] * (move:sub(1, 4) == "fall" and big and 2.3 or 1)
		local t, J = len * c / (COLS - 1) * 0.99, {}
		local e = { m = m, kind = kind, id = tonumber(move:sub(6)) or 0, phase = 0.4, born = move == "rise" and 0 or -9, v = move == "claw" and 0 or SPEED[kind] or 7, gone = t * 14, bank = 0.5, reach = 0 }
		if kind == "rocket" then e.a = c / (COLS - 1) * 100 end
		e.dance = move:sub(1, 5) == "dance"
		if move == "hit" then e.hitAt = 0 end
		if Animate.LINGER[move] then e.act, e.actAt, e.actLen = move, 0, ({ charge = 0.9, girders = 1.2, tyres = 0.7, burst = 0.8, fuse = 0.75, spit = 0.5, snowballs = 0.8, spikes = 0.7, juggle = 0.8, vanish = 0.45, hat = 0.9, shout = 0.7, toss = 0.6, leap = 0.95, arms = 0.8, heal = 0.7, scratch = 0.9, floor = 1, crowd = 0.9, deliver = 0.7, trolley = 1, dizzy = 1.5, hush = 2.5, hands = 0.7, chime = 0.9, gong = 0.9, yarn = 0.8, stitch = 0.7, cage = 1, bubbles = 0.8, spin = 0.8, socks = 0.7 })[move] end
		local at
		if kind:match("%d$") then e.kind = kind:gsub("%d$", "") end -- another outfit, the same walk
		if move:sub(1, 4) == "fall" then
			at = Animate.fall(J, { m = m, big = big, style = tonumber(move:sub(5)) }, t)
		elseif Animate.GAIT[kind] then
			for i = 0, 20 do table.clear(J) if i < 20 and e.act then continue end at = Animate.foe(J, e, i < 20 and move == "walk" and t * i / 20 or t, move == "walk" and t / 21 or 0.05, move == "claw" and 1 or 99) end
		else
			at = Animate.thing(J, e, t)
		end
		local base, chain = CF.new((c - (COLS - 1) / 2) * gap, 0, (ri - (#rows + 1) / 2) * deep) * CF.Angles(0, 0.75, 0) * at, {}
		for i, p in m.parts do
			local cf = base * m.offs[i]
			if m.rig then
				local w = (m.rig.up[i] == 0 and base or chain[m.rig.up[i]]) * m.rig.rel[i]
				if J[m.rig.joint[i]] then w *= J[m.rig.joint[i]] end
				chain[i], cf = w, w * m.rig.off[i]
			end
			table.insert(parts, { k = p.MeshId, m = { cf:GetComponents() }, s = { p.Size.X, p.Size.Y, p.Size.Z }, c = "#ffffff", o = 1, n = false, sh = true })
		end
	end
end
table.insert(parts, { k = "Block", m = { CF.new(0, -0.5, 0):GetComponents() }, s = { 200, 1, 200 }, c = "#8a7f92", o = 1, n = false, sh = false })
local cam = CF.lookAt(roblox.Vector3.new(0, 46, 40) * (#rows * deep / 30 + 0.35), roblox.Vector3.new(0, 1, 0))
require("@lune/fs").writeFile(process.args[1], require("@lune/serde").encode("json", { w = 1400, h = 1000, cam = { cam:GetComponents() }, fov = 34, parts = parts, meshes = F.meshList(), gui = {}, bright = 2.6, amb = "#c0a8a0", me = { 0, 0 } }))
