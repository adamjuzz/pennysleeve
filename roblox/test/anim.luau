-- Watches every creature and thing move for a while. lune run test/anim [speed] [light]
-- "light": with the light bodies that phones get (tools/lite.py), and with the long steps of zombies at the back on a slow phone
-- Checks: no broken numbers, joints within what a body can do, feet and paws that stay where they are while they carry, hands above the street,
-- and blows that land when the server says they do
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
local THINGS = { "mower", "robot", "dog", "cat", "raccoon", "hedgehog", "tortoise", "duck", "rocket", "gnome", "star", "bee", "spark", "medal", "record", "lantern", "stand", "van", "boombox", "tramp", "kite", "vacuum", "pigeon", "gull", "coin", "meal", "toolbox", "parcel", "crate", "banana", "glob", "ticker", "puddle", "bubble", "acorn", "sapling", "slime" }
local names = table.clone(THINGS)
for k in Animate.GAIT do
	table.insert(names, k)
end
local light = table.find(process.args, "light") ~= nil
F.use(SH.Meshes).light = light
assert(F.use(SH.Meshes).load(names))
-- A zombie whose smooth model is not made yet borrows the body of another one, so that its movements are watched anyway
local LOAN, build = {}, Models.build
for k in Animate.GAIT do
	if not SH.Mesh:FindFirstChild(k) then
		LOAN[k] = k == "angler" and "brute" or "walker"
		print("no smooth model yet, borrowed one:", k)
	end
end
Models.build = function(name, ...) return build(LOAN[name] or name, ...) end
for k, joint in { floaty = "balloons", angler = "jaw", mutt = "jaw" } do
	check(k .. ": has a joint " .. joint, LOAN[k] or table.find(Models.build(k, 1, nil).rig.joint, joint))
end
local look4 = { down = 0, up = 0 } -- the front paws of the mutt
for k in table.clone(Animate.GAIT) do -- without its smooth model there are no joints to look at
	if not F.use(SH.Meshes).has(k) then
		check(k .. ": there is no smooth model yet, src/shared/Mesh/" .. k .. ".luau", false)
		Animate.GAIT[k], D.FOES[k] = nil, nil
	end
end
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
local STEP = light and { 1 / 60, 1 / 30, 1 / 10, 1 / 15 } or { 1 / 60, 1 / 30, 1 / 20, 1 / 45 }
local BIG = { brute = 1.3, foreman = 2.1, tyreking = 2.1, frost = 2, ringmaster = 2, dj = 2, captain = 2, queen = 2, professor = 2, mayor = 2.1, gong = 2, purl = 2, suds = 2, heap = 1.2, oak = 2, slobber = 2 }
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
				local p, from = lowest(e.m, all, leg, long - L1, e.f.toe * s, e.f.heel * s)
				if kind == "floaty" then -- hangs from its balloons: no foot may touch the street
					check("floaty: a foot on the street", not q.on and p.Y > 0.8, p.Y)
				elseif q.on and i > 0.6 / dt then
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
			if kind == "mutt" then -- its hands are paws, and stand on the street as well
				for n, arm in { "foreL", "foreR" } do
					local q = e.f.paws[n + 2]
					local p = (all[table.find(g.joint, arm)] * CF.new(0, -e.f.fore, 0)).Position
					look4[q.on and "down" or "up"] += 1
					if q.on and i > 0.6 / dt then
						local slide = math.sqrt((p.X - q.x) ^ 2 + (p.Z - q.z) ^ 2)
						most.slide = math.max(most.slide, slide)
						check("mutt: a front paw slides", slide < 0.2, slide)
						check("mutt: a front paw under or above the street", math.abs(p.Y) < 0.16, p.Y)
					else
						check("mutt: a front paw in the street", p.Y > -0.1, p.Y)
					end
				end
				local tilt = math.asin(math.clamp(-(at * J.body).LookVector.Y, -1, 1))
				check("mutt: the body lies level", math.abs(tilt) < 0.45, tilt)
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
check("mutt: runs, and does not shuffle", look4.up > look4.down * 1.2 and look4.down > 20, look4.up .. " " .. look4.down)
-- Moves that only one of them makes, on its own body: they end, and nothing goes through the street
for kind, list in { mutt = { "pounce", "dizzy" }, gobbler = { "gulp" }, angler = { "cast", "reel", "haul" }, floaty = { "toss", "dizzy" } } do
	for _, act in list do
		local e, now, wide, high = foe(kind, 4, 1), 20, 0, 0
		if act == "dizzy" then e.hp = 40 end
		for i = 1, 20 do Animate.foe({}, e, now, 1 / 60, 99) now += 1 / 60 end
		e.act, e.actAt, e.actLen = act, now, act == "dizzy" and 1.8 or 0.75
		for i = 1, 1.8 * 60 + Animate.LINGER[act] * 60 do
			local J = {}
			local at = Animate.foe(J, e, now, 1 / 60, 99)
			look(kind, e, J, at, act)
			local all = where(e.m, at, J)
			for _, side in { "L", "R" } do
				local n = table.find(e.m.rig.joint, "fore" .. side)
				local y = (all[n] * CF.new(0, 0.25 - e.f.fore, 0)).Position.Y
				check(`{kind} {act}: a hand in the street`, y > -0.15, y)
			end
			if J.head then wide = math.max(wide, -J.head.LookVector.Y) end
			high = math.max(high, at.Position.Y)
			now += 1 / 60
		end
		check(`{kind} {act}: it ends`, e.act == nil or act == "dizzy")
		if act == "gulp" then check("gobbler: the lid opens wide", wide > 0.85, wide) end
		if act == "pounce" then check("mutt: it jumps", high > 1.2, high) end
	end
end
do -- balloons: there, gone, and they stay gone
	local e, J = foe("floaty", 2, 1), {}
	local at = Animate.foe(J, e, 1, 1 / 60, 99)
	check("floaty: up in the air", at.Position.Y > 1.5 and J.balloons.Position.Magnitude < 3, at.Position.Y)
	e.hp = 45
	for i = 1, 60 do J = {} at = Animate.foe(J, e, 1 + i / 60, 1 / 60, 99) end
	check("floaty: down on the street", at.Position.Y < 0.3 and at.Position.Y > -3 and J.balloons.Position.Y < -100, at.Position.Y)
	e.hp = 90
	Animate.foe(J, e, 2.1, 1 / 60, 99)
	check("floaty: burst is burst", J.balloons.Position.Y < -100)
end
do -- standing about, a bin stays shut
	local e, most_ = foe("gobbler", 2, 1), 0
	for i = 1, 600 do
		local J = {}
		Animate.foe(J, e, 1 + i / 60, 1 / 60, i % 200 < 100 and 2 or 99)
		most_ = math.max(most_, -J.head.LookVector.Y)
		check("gobbler: the lid goes into the bin", J.head.LookVector.Y < 0.001)
	end
	check("gobbler: shut while it waits", most_ < 0.2, most_)
end
-- Every special move, from the first moment to after the last
for act, more in Animate.LINGER do
	for _, kind in { "foreman", "walker", "suds", "oak", "slobber" } do
		if not Animate.GAIT[kind] then continue end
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
		e.z += e.v * dt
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
-- Hands and the street: in special moves and in falls nobody reaches through it
local function fist(m, at, side) -- the middle of the hand
	local i = table.find(m.rig.joint, "fore" .. side)
	local U = -m.rig.rel[i].Position.Y
	local long = math.min(m.parts[i].Size.Y / 2 - m.rig.off[i].Position.Y, U * 2.4)
	return (at[i] * CF.new(0, 0.25 * m.scale - long, 0)).Position
end
for kind in Animate.GAIT do
	local s = BIG[kind] or 1
	local moves = D.FOES[kind].moves
	if not moves then moves = kind == "brute" and { "charge" } or kind == "angler" and { "cast" } or {} end
	for _, act in moves do
		local e, now = foe(kind, 4, s), 20
		for _ = 1, 20 do now += 1 / 60 Animate.foe({}, e, now, 1 / 60, 99) end
		e.act, e.actAt, e.actLen = act, now, 0.9
		local low, tip = 9, 9
		for _ = 1, (0.9 + Animate.LINGER[act]) * 60 do
			now += 1 / 60
			local J = {}
			local all = where(e.m, Animate.foe(J, e, now, 1 / 60, 99), J)
			low = math.min(low, fist(e.m, all, "L").Y / s, fist(e.m, all, "R").Y / s)
			local n = table.find(e.m.rig.joint, "foreR")
			local p, o = e.m.parts[n].Size, e.m.rig.off[n].Position
			if p.Z / 2 + o.Z > 3 * s / 2 and act ~= "charge" then tip = math.min(tip, (all[n] * CF.new(o.X, o.Y - 0.6 * s, o.Z + p.Z / 2 - 0.2 * s)).Position.Y / s) end
		end
		check(`{kind} {act}: what it holds goes into the street`, tip > -0.6, tip)
		check(`{kind} {act}: a hand in the street`, low > (light and -0.12 or -0.1), low)
	end
	for style = 0, Animate.FALLS - 1 do
		local big = D.FOES[kind].boss ~= nil
		local e = foe(kind, 4, s)
		for i = 1, 30 do Animate.foe({}, e, 20 + i / 60, 1 / 60, 99) end
		local d, low = { m = e.m, style = style, big = big, f = e.f }, 9
		for i = 0, ((big and 1.75 or 0.8) - 0.27) * 60 do
			local J = {}
			local all = where(e.m, Animate.fall(J, d, i / 60), J)
			low = math.min(low, fist(e.m, all, "L").Y / s, fist(e.m, all, "R").Y / s)
		end
		check(`{kind} falling {style}: a hand in the street`, low > -0.05, low)
	end
end
-- When do the blows land? The server says so: every boss does every move once, against somebody who stands still
local Sim = F.use(F.place:GetService("ServerScriptService").Sim).init(D)
local HIT = { slam = true, ice = true, smoke = true, hype = true, splash = true, bolt = true, stitch = true, chime = true, gong = true, foam = true, sock = true, splat = true, roots = true, sprout = true, tongue = true, belly = true, wave = true, slime = true }
local function blows(kind, turn)
	local s = Sim.new(5, 5)
	s:addPlayer(1, { start = "nail", hp = 1e7 }, 0, 0)
	s.t = 1
	s.spawnT, s.eliteT, s.hordeT, s.crateT, s.vanT, s.favT = 1e9, 1e9, 1e9, 1e9, 1e9, 1e9
	local e = s:spawn(kind, 0, 14)
	local list, start, len = {}, nil, nil
	for i = 1, 60 * 9 do
		if start and i / 60 - start > 5 then break end
		if not start then e.rise, e.hold, e.act, e.turn = 0, 0, 0, turn - 1 else e.act, e.angry = 9, true end
		e.hp = e.max
		s.fx = {}
		local had = {}
		for _, o in s.props do had[o] = true end
		s:step(1 / 60)
		local t = i / 60
		for _, q in s.fx do
			if q[1] == "act" and q[2] == e.id and not start then start, len = t, q[4] end
			if start and q[1] == "warn" then table.insert(list, t - start + q[7]) end
			if start and HIT[q[1]] then table.insert(list, t - start) end
			if start and q[1] == "floor" then table.insert(list, t - start + 1) end
		end
		for _, o in s.props do
			if start and not had[o] and (o.k == "star" or o.k == "record" or o.k == "spark" or o.k == "medal" or o.k == "bee") then table.insert(list, t - start) end
		end
	end
	table.sort(list)
	return list, len
end
-- How much an animation moves: hands, head and hips, in every frame
local function force(kind, act, len, to)
	local s = BIG[kind] or 1
	local e, now = foe(kind, 4, s), 20
	for _ = 1, 30 do now += 1 / 60 Animate.foe({}, e, now, 1 / 60, 99) end
	e.act, e.actAt, e.actLen = act, now, len
	local v, feet, last = {}, {}, nil
	for i = 0, to * 60 do
		local J = {}
		local all = where(e.m, Animate.foe(J, e, now, 1 / 60, 99), J)
		local at = { fist(e.m, all, "L"), fist(e.m, all, "R"), all[2].Position, all[1].Position }
		local sum = 0
		for k, p in at do sum += last and (p - last[k]).Magnitude * 60 / s or 0 end
		v[i], last = sum, at
		feet[i] = 0
		for _, leg in { "shinL", "shinR" } do
			local n = table.find(e.m.rig.joint, leg)
			feet[i] = math.max(feet[i], (all[n].Position.Y - 0.4 * s) / s - e.f.L2 + 0.4)
		end
		now += 1 / 60
	end
	return v, feet
end
local FLOW = { arms = true, spin = true, anchor = true } -- these keep going, without one big blow
local FIRST = { cannons = true, spikes = true, chime = true, acorns = true } -- one blow sets off many
for kind, T in D.FOES do
	for turn, act in T.moves or {} do
		local list, len = blows(kind, turn)
		check(`{kind} {act}: nothing happens`, len and #list > 0)
		local ends = len + Animate.LINGER[act]
		local v, feet = force(kind, act, len, ends + 0.3)
		check(`{kind} {act}: the first blow is not at the end of the wind-up`, math.abs(list[1] - len) < 0.16, list[1] - len)
		local last = -9
		for _, b in list do
			if b < ends and b - last > 0.29 and not FLOW[act] and (last < 0 or not FIRST[act]) then
				last = b
				local top = 0
				for i = math.max(1, math.floor((b - 0.16) * 60)), math.min(#v, math.ceil((b + 0.05) * 60)) do
					top = math.max(top, v[i])
				end
				check(`{kind} {act}: something hits at {math.floor(b * 100) / 100}, but nobody strikes`, top > 45, top)
				if act == "socks" then
					check(`socks: no foot comes down at {math.floor(b * 100) / 100}`, feet[math.floor(b * 60 + 0.5)] < 0.3, feet[math.floor(b * 60 + 0.5)])
				end
			end
		end
	end
end
-- Buddies: a paw that is down stays where it is, on straights, in corners, when they stop, and after a jump
local slid = 0
for _, kind in { "dog", "cat", "raccoon", "hedgehog", "tortoise", "duck" } do
	local m = Models.build(kind, 1, nil)
	for run, speed in { 6, 14, 27, 42 } do
		local e = { id = run, kind = kind, m = m, x = 0, z = 0, rot = 0, born = 0, v = 0, gone = 0, bank = 0, phase = run * 1.7, a = 0 }
		local now, dt, up, held = 0, STEP[run], 0, {}
		for i = 1, math.floor(9 / dt) do
			now += dt
			local part = now % 3
			local go = part < 2 and speed or 0
			local a = part > 1 and part < 1.3 and 1 or 0
			if a ~= e.a then e.a, e.aAt = a, now end
			e.rot += (part > 0.5 and part < 1 and 2 or part > 2.2 and part < 2.4 and 3 or 0) * dt
			e.x += math.sin(e.rot) * go * dt
			e.z += math.cos(e.rot) * go * dt
			e.v += (go - e.v) * math.min(1, dt * 8)
			e.gone += go * dt
			local J = {}
			local at = Animate.thing(J, e, now)
			local all = where(m, CF.new(e.x, 0, e.z) * CF.Angles(0, e.rot, 0) * at, J)
			local down = 0
			for _, q in e.F do
				if type(q) ~= "table" or not q.k then continue end
				local g = table.find(m.rig.joint, q.k)
				local p = (all[g] * CF.new(0, -m.rig.rel[g].Position.Y, 0)).Position
				if q.on then
					down += 1
					local was = held[q.k]
					if was and at.Position.Y < 0.05 then
						local far = math.sqrt((p.X - was.X) ^ 2 + (p.Z - was.Z) ^ 2)
						slid = math.max(slid, far)
						check(`{kind}: a paw slides at {speed}`, far < 0.12, far)
						check(`{kind}: a paw under or above the street`, math.abs(p.Y) < 0.2, p.Y)
					end
				end
				held[q.k] = q.on and p or nil
			end
			if part > 2.9 then check(`{kind}: does not stand on its paws`, down == #e.F, down) end
		end
	end
end
if table.find(process.args, "speed") then
	local list, now = {}, 10
	local kinds = { "walker", "walker", "walker", "runner", "runner", "spitter", "bomber", "lid" }
	for i = 1, 120 do
		list[i] = foe(kinds[i % #kinds + 1], i, 1)
	end
	local J, best = {}, 1e9
	for _ = 1, 60 do -- the best of many: other programs are running too
		local t0 = os.clock()
		for _ = 1, 10 do
			now += 1 / 60
			for _, e in list do
				e.v, e.z = 8, e.z + 8 / 60
				table.clear(J)
				Animate.foe(J, e, now, 1 / 60, 99)
			end
		end
		best = math.min(best, (os.clock() - t0) / 10)
	end
	print(`120 zombies: {math.floor(best * 1e5) / 100} ms a frame`)
end
print(`most slide {math.floor(most.slide * 100) / 100}, most jump of a head {math.floor(most.jump * 100) / 100}, most slide of a paw {math.floor(slid * 100) / 100}`)
print(bad == 0 and "ALL GOOD" or bad .. " WRONG")
