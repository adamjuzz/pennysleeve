-- Watches every creature and thing move for a while. lune run test/anim [speed]
-- Checks: no broken numbers, joints within what a body can do, feet that stay where they are while they carry, and that it is quick
-- "speed" also prints how long one zombie takes
local process, roblox = require("@lune/process"), require("@lune/roblox")
local Fake = require("./fake")
local F = Fake.new({})
local SH = F.place:GetService("ReplicatedStorage").Shared
local Models, D = F.use(SH.Models), F.use(SH.Data)
local Animate = F.use(F.place:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("Animate", true))
local CF, V3 = roblox.CFrame, roblox.Vector3
local bad, most = 0, { slide = 0, jump = 0 }
local function check(what, ok, x)
	if not ok then
		bad += 1
		print("WRONG", what, x)
	end
end
local THINGS = { "mower", "robot", "dog", "cat", "raccoon", "hedgehog", "tortoise", "duck", "rocket", "gnome", "star", "bee", "spark", "medal", "record", "lantern", "stand", "van", "boombox", "tramp", "kite", "vacuum", "pigeon", "gull", "coin", "meal", "toolbox", "parcel", "crate", "banana", "glob", "ticker", "puddle", "bubble" }
local names = table.clone(THINGS)
for k in Animate.GAIT do
	table.insert(names, k)
end
assert(F.use(SH.Meshes).load(names))
local function numbers(cf)
	for _, v in { cf:GetComponents() } do
		if v ~= v or math.abs(v) > 1e4 then
			return false
		end
	end
	return true
end
-- Where a joint is, all parents counted
local function where(m, base, J)
	local g, at = m.rig, {}
	for i in m.parts do
		local up = g.up[i]
		at[i] = (up == 0 and base or at[up]) * g.rel[i] * (J[g.joint[i]] or CF.identity)
	end
	return at
end
local function lowest(m, at, name, L2, toe, heel) -- the part of the foot that touches the ground: toes, sole or heel
	local cf = at[table.find(m.rig.joint, name)]
	local best, from
	for _, z in { toe, 0, -heel } do
		local p = (cf * CF.new(0, -L2, z)).Position
		if not best or p.Y < best.Y - 0.02 then
			best, from = p, z
		end
	end
	return best, from
end
local STEP = { 1 / 60, 1 / 30, 1 / 20, 1 / 45 }
local BIG = { brute = 1.3, foreman = 2.1, tyreking = 2.1, frost = 2, ringmaster = 2, dj = 2, captain = 2, queen = 2, professor = 2, mayor = 2.1, gong = 2, purl = 2, suds = 2 }
local function foe(kind, id, s, more)
	local e = { id = id, kind = kind, s = 1, x = 0, z = 0, rot = 0, born = -9, v = 0, gone = 0, bank = 0, m = Models.build(kind, s, nil), hp = 100, phase = id * 1.7 }
	for k, v in more or {} do
		e[k] = v
	end
	return e
end
-- Joints: how far each may turn, as the angle between it and the rest pose
local LIMIT = { body = 1.75, head = 1.75, jaw = 1.3, shinL = 2.7, shinR = 2.7, legL = 2.4, legR = 2.4 }
local function look(kind, e, J, at, what)
	check(kind .. " " .. what .. ": a broken number", numbers(at))
	for k, cf in J do
		if not numbers(cf) then
			check(kind .. " " .. what .. ": a broken number in " .. k, false)
		elseif LIMIT[k] then
			local _, turn = cf:ToAxisAngle()
			check(`{kind} {what}: {k} turns too far`, math.min(math.abs(turn), math.pi * 2 - math.abs(turn)) < LIMIT[k], turn)
		end
	end
end
for kind in Animate.GAIT do
	local s = BIG[kind] or 1
	local speed = D.FOES[kind].sp
	-- walking straight on, at the speed of the game: a foot that carries does not slide
	for id = 1, 3 do
		local e, dt, now = foe(kind, id, s), STEP[id], 10
		local g = e.m.rig
		local L1 = -g.rel[table.find(g.joint, "shinL")].Position.Y
		local long = g.rel[table.find(g.joint, "legL")].Position.Y
		local last = {}
		for i = 1, math.floor(3 / dt) do
			now += dt
			e.x += math.sin(e.rot) * speed * dt
			e.z += math.cos(e.rot) * speed * dt
			e.v = speed
			local J = {}
			local at = Animate.foe(J, e, now, dt, 99)
			look(kind, e, J, at, "walking")
			local base = CF.new(e.x, 0, e.z) * CF.Angles(0, e.rot, 0) * at
			local all = where(e.m, base, J)
			for n, leg in { "shinL", "shinR" } do
				local q = n == 1 and e.f.L or e.f.R
				local p, from = lowest(e.m, all, leg, long - L1, long * 0.27, long * 0.17)
				if q.on and i > 0.6 / dt then
					check(`{kind}: a foot under or above the street`, p.Y > -0.16 * s and p.Y < 0.22 * s, p.Y)
					-- where this bit of the sole belongs, when the foot stands where it came down
					local slide = math.sqrt((p.X - q.x) ^ 2 + (p.Z - q.z - from) ^ 2)
					most.slide = math.max(most.slide, slide)
					check(`{kind}: a foot slides`, slide < 0.35, slide)
					if last[n] then
						check(`{kind}: the spot itself moves`, math.abs(q.x - last[n][1]) + math.abs(q.z - last[n][2]) < 0.02, q.z - last[n][2])
					end
				end
				last[n] = q.on and { q.x, q.z } or nil
			end
		end
	end
	-- a wild life: starts, stops, corners, hits, being kicked away, a jump of the network, slow phones
	do
		local e, now, was = foe(kind, 7, s), 0, nil
		e.born = 0
		for i = 1, 900 do
			local dt = i % 97 == 0 and 0.4 or STEP[i // 50 % 4 + 1]
			now += dt
			local v = i % 300 < 100 and speed or i % 300 < 140 and 0 or i % 300 < 160 and -50 or i % 300 < 220 and 40 or speed * 0.5
			local turn = i % 200 > 150 and 5 or 0
			e.rot += turn * dt
			e.bank += (turn * 0.3 - e.bank) * math.min(1, dt * 6)
			e.x += math.sin(e.rot) * v * dt
			e.z += math.cos(e.rot) * v * dt
			e.v += (math.abs(v) - e.v) * math.min(1, dt * 8)
			if i % 31 == 0 then e.hitAt = now end
			if i == 500 then e.x += 40 end
			e.dance = i > 600 and i < 660
			e.under = kind == "mole" and i > 700 and i < 720 or nil
			local J = {}
			local at = Animate.foe(J, e, now, dt, i % 80 < 40 and 1 or 99)
			look(kind, e, J, at, "living")
			local head = J.head and e.m.rig and where(e.m, at, J)[table.find(e.m.rig.joint, "head")].Position
			if head and was and now > 1 and dt < 0.02 and not e.under and i < 700 then -- nothing jumps: the head goes less than 1.6 studs in a frame
				local far = (head - was).Magnitude / s
				most.jump = math.max(most.jump, far)
				check(kind .. ": the head jumps at " .. i, far < 1.6, far)
			end
			was = head
		end
	end
	-- dancing, frozen (no time goes by), a statue, falling over
	for id = 0, 4 do
		local e = foe(kind, id, s, { dance = true })
		for i = 1, 90 do
			local J = {}
			look(kind, e, J, Animate.foe(J, e, 5 + i / 30, 1 / 30, 99), "dancing")
		end
		local J1, J2 = {}, {}
		local a = Animate.foe(J1, e, 9, 0, 99)
		local b = Animate.foe(J2, e, 9, 0, 99)
		check(kind .. ": moves while frozen", (a.Position - b.Position).Magnitude < 0.001 and (J1.armL.LookVector - J2.armL.LookVector).Magnitude < 0.001)
	end
	local statue = { kind = kind, m = Models.build(kind, s, nil), id = 3, phase = 2, v = 0, gone = 0, bank = 0, born = -99 }
	local J = {}
	look(kind, statue, J, Animate.foe(J, statue, 3, 0, 99), "a statue")
	for style = 0, Animate.FALLS - 1 do
		for _, big in { false, true } do
			local d = { m = Models.build(kind, s, nil), style = style, big = big }
			local n = 0
			for i = 0, 200 do
				J = {}
				local at = Animate.fall(J, d, i / 60)
				if not at then
					break
				end
				n += 1
				check(kind .. " falling: a broken number", numbers(at))
				for _, cf in J do
					check(kind .. " falling: a broken number", numbers(cf))
				end
			end
			check(kind .. ": falls and is gone", n > 30 and n < 130, n)
		end
	end
end
-- Every special move, from the first moment to after the last
for act, more in Animate.LINGER do
	for _, kind in { "foreman", "walker", "suds" } do
		local e, now = foe(kind, 4, BIG[kind] or 1), 20
		for i = 1, 20 do
			Animate.foe({}, e, now, 1 / 60, 99)
			now += 1 / 60
		end
		e.act, e.actAt, e.actLen = act, now, act == "dizzy" and 1.8 or 0.9
		for i = 1, (0.9 + more + 0.6) * 60 do
			local J = {}
			local at = Animate.foe(J, e, now, 1 / 60, 99)
			look(kind, e, J, at, act)
			check(act .. ": under the street", at.Position.Y > -1.3 * e.m.scale, at.Position.Y)
			now += 1 / 60
		end
		check(act .. ": it ends", e.act == nil or act == "dizzy")
	end
end
-- Weapons, buddies, pickups
for _, kind in THINGS do
	local m = Models.build(kind, 1, nil)
	local e = { id = 3, kind = kind, m = m, x = 0, z = 0, rot = 0, born = 0, v = 0, gone = 0, bank = 0, phase = 2.2, a = 0 }
	local now = 0
	for i = 1, 600 do
		local dt = i % 97 == 0 and 0.4 or STEP[i // 50 % 4 + 1]
		now += dt
		e.v = i % 200 < 120 and 20 or 0
		e.gone += e.v * dt
		e.bank = i % 90 < 20 and 1 or 0
		if i % 60 == 0 then e.a, e.aAt = (i // 60) % 3, now end
		local J = {}
		local at = Animate.thing(J, e, now)
		check(kind .. ": a broken number", numbers(at))
		for k, cf in J do
			check(kind .. ": a broken number in " .. k, numbers(cf))
			check(kind .. ": " .. k .. " flies off", cf.Position.Magnitude < 6, cf.Position)
		end
	end
end
if process.args[1] == "speed" then
	local list, now = {}, 10
	local kinds = { "walker", "walker", "walker", "runner", "runner", "spitter", "bomber", "lid" }
	for i = 1, 120 do
		list[i] = foe(kinds[i % #kinds + 1], i, 1)
	end
	local J, t0 = {}, os.clock()
	for _ = 1, 300 do
		now += 1 / 60
		for _, e in list do
			e.v, e.z = 8, e.z + 8 / 60
			table.clear(J)
			Animate.foe(J, e, now, 1 / 60, 99)
		end
	end
	print(`120 zombies: {math.floor((os.clock() - t0) / 300 * 1e5) / 100} ms a frame`)
end
print(`most slide {math.floor(most.slide * 100) / 100}, most jump of a head {math.floor(most.jump * 100) / 100}`)
print(bad == 0 and "ALL GOOD" or bad .. " WRONG")
