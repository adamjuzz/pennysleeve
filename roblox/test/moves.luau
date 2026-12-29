-- Draws moves as rows of frames, to check the animation. lune run test/moves OUT.json kind:move,kind:move,... [columns] [side|front|game]
-- moves: walk, stop, corner, claw, rise, dance, hit, kicked, fall0-3, or a boss act (charge, girders, tyres ...), or "go", "jump" and "idle" for weapons and buddies
-- "kind#5:walk" is number 5 of its kind: many have their own habits. Everything is played from the start at 60 frames a second
local process, roblox = require("@lune/process"), require("@lune/roblox")
local Fake = require("./fake")
local F = Fake.new({})
local SH = F.place:GetService("ReplicatedStorage").Shared
local Models, D = F.use(SH.Models), F.use(SH.Data)
local Animate = F.use(F.place:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("Animate", true))
local CF, V3, rows, parts, need = roblox.CFrame, roblox.Vector3, process.args[2]:split(","), {}, {}
local function split(r)
	local kind, move = table.unpack(r:split(":"))
	local name, id = table.unpack(kind:split("#"))
	return name, tonumber(id) or 1, move
end
for _, r in rows do table.insert(need, (split(r))) end
assert(F.use(SH.Meshes).load(need))
local COLS, view = tonumber(process.args[3]) or 10, process.args[4] or "side"
local gap, deep = 8, 8.5 -- every row has its own floor, one above the other
local LEN = { idle = 6.2, walk = 0.6, stop = 0.7, corner = 1, claw = 0.8, rise = 0.75, hit = 0.55, kicked = 0.6, dance = 1.7, go = 0.5, jump = 0.8 }
local ACT = { charge = 0.9, girders = 1.2, tyres = 0.7, burst = 0.8, fuse = 0.75, spit = 0.5, snowballs = 0.8, spikes = 0.7, juggle = 0.8, vanish = 0.45, hat = 0.9, shout = 0.7, toss = 0.6, leap = 0.95, arms = 0.8, heal = 0.7, scratch = 0.9, floor = 1, crowd = 0.9, deliver = 0.7, trolley = 1, dizzy = 1.8, hush = 2.5, hands = 0.7, chime = 0.9, gong = 0.9, yarn = 0.8, stitch = 0.7, cage = 1, bubbles = 0.8, spin = 0.8, socks = 0.7, anchor = 0.8, cannons = 1.1, tide = 1.4, swarm = 0.8, comb = 1, zap = 0.9, decree = 1.9, stamps = 0.8, medals = 0.8, pounce = 0.75, gulp = 0.6, cast = 0.95, reel = 2.2, haul = 0.5, roots = 0.9, acorns = 1.1, saplings = 0.8, tongue = 0.8, flop = 1.7, spew = 0.8 }
local BIG = { brute = 1.2, heap = 1.2 }
for k, T in D.FOES do if T.boss then BIG[k] = 1.45 end end
for _, r in rows do
	if (BIG[split(r)] or 1) > 1.3 then gap, deep = 10, 13.5 end
end
for ri, r in rows do
	local name, id, move = split(r)
	local kind = name:gsub("%d$", "") -- another outfit, the same walk
	local big, m = D.FOES[kind] and D.FOES[kind].boss ~= nil, Models.build(name, BIG[kind] or 1, nil)
	local act, fall = ACT[move], move:match("^fall(%d)")
	local len = act and act + math.min(1.6, Animate.LINGER[move]) + 0.15 or fall and (big and 1.7 or 0.78) or LEN[move]
	local sp = D.FOES[kind] and D.FOES[kind].sp or 18
	local start = move == "rise" and 0 or 1.2 -- time to get going first
	local e = { m = m, kind = kind, id = id, phase = id * 1.7, hp = move == "dizzy" and 40 or 100, born = move == "rise" and 0 or -9, v = 0, gone = 0, bank = 0, x = 0, z = 0, rot = 0, a = 0 }
	local now, c, d = 0, 0, nil
	while c < COLS do
		local dt = 1 / 60
		now += dt
		local t = now - start
		local v = sp
		if act and move ~= "spit" and move ~= "shout" and move ~= "heal" and move ~= "toss" or move == "idle" or move == "claw" or move == "dance" or move == "rise" or move == "hit" or fall then v = 0 end
		if move == "charge" and t > 0.9 and t < 1.75 then v = 52 end
		if move == "stop" and t > 0.1 then v = 0 end
		if move == "kicked" and t > 0 and t < 0.25 then v = -45 end
		if move == "corner" and t > 0 and t < 0.6 then e.rot += 3 * dt e.bank += (0.5 - e.bank) * dt * 6 else e.bank -= e.bank * dt * 6 end
		e.x += math.sin(e.rot) * v * dt e.z += math.cos(e.rot) * v * dt
		e.v += (math.abs(v) - e.v) * math.min(1, dt * 8) e.gone += v * dt
		if act and t >= 0 and not e.did then e.did, e.act, e.actAt, e.actLen = true, move, now, act end
		if move == "dance" then e.dance = true end
		if move == "hit" and t >= 0 then e.hitAt = e.hitAt or now end
		if move == "jump" then e.a = t > 0 and t < 0.35 and 1 or 0 end
		if kind == "rocket" then e.a = math.clamp(t / len, 0, 1) * 100 end
		local J, at = {}, nil
		if fall and t >= 0 then
			d = d or { m = m, big = big, style = tonumber(fall), f = e.f }
			at = Animate.fall(J, d, t)
		elseif Animate.GAIT[kind] then
			at = Animate.foe(J, e, now, dt, move == "claw" and 1 or 99)
		else
			at = Animate.thing(J, e, now)
		end
		if t < len * c / (COLS - 1) * 0.99 or not at then
			if not at then break end
			continue
		end
		local base, chain = CF.new((c - (COLS - 1) / 2) * gap, ((#rows + 1) / 2 - ri) * deep, 0) * CF.Angles(0, e.rot + (view == "side" and 1.25 or view == "front" and 0.25 or 0.75), 0) * at, {}
		c += 1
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
for ri in rows do
	table.insert(parts, { k = "Block", m = { CF.new(0, ((#rows + 1) / 2 - ri) * deep - 0.25, 0):GetComponents() }, s = { COLS * gap + 4, 0.5, 9 }, c = "#8a7f92", o = 1, n = false, sh = false })
end
local wide, high = COLS * gap + 4, #rows * deep + 2
local tilt = view == "game" and 0.7 or 0.2
local far = 400
local cam = CF.lookAt(V3.new(0, 3 + math.sin(tilt) * far, math.cos(tilt) * far), V3.new(0, 3, 0))
require("@lune/fs").writeFile(process.args[1], require("@lune/serde").encode("json", { w = 1500, h = math.floor(1500 * high / wide), cam = { cam:GetComponents() }, fov = math.deg(math.atan(high / 2 / far)) * 2, parts = parts, meshes = F.meshList(), gui = {}, bright = 2.6, amb = "#c0a8a0", me = { 0, 0 } }))
