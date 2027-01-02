-- What you see of the late arrivals (levels 11 to 57): their looks in the tables of Main.client, and their effects.
-- C is what Main.client lends: its tables and small helpers. Returns a function to call every frame.
return function(C)
	local FX, things, get, put, pose, ring, burst, streak, play, near, plain, bump = C.FX, C.things, C.get, C.put, C.pose, C.ring, C.burst, C.streak, C.play, C.near, C.plain, C.bump
	local hud, lite, world = C.hud, C.lite, C.world
	local sin, cos, min, max, pi = math.sin, math.cos, math.min, math.max, math.pi
	local hex = Color3.fromHex
	local AWAY = CFrame.new(0, -200, 0)
	local now = 0

	-- kind: speed of the simple animation, size on the street, colour of the crumbs
	for k, q in {
		courier = { 1.3, 1, "2f6fd0" }, trolley = { 1, 1.05, "aeb8c8" }, paster = { 1, 1, "fff3c4" }, washer = { 1.2, 1, "ff9ac0" }, ladder = { 0.9, 1.05, "e0a24a" }, hush = { 0.8, 1, "ff5fb0" },
		mutt = { 1.6, 1, "8a6fd0" }, gobbler = { 1, 1, "57b89c" }, heap = { 0.7, 1.2, "7fbf4a" }, angler = { 1, 1, "c9a23a" }, floaty = { 1, 1, "ff8fc0" }, lamppost = { 0.7, 1, "fff2a0" },
		gong = { 0.6, 2, "ffc62e" }, purl = { 0.7, 2, "9a7af0" }, suds = { 0.7, 2, "e4f4ff" },
		oak = { 0.6, 2, "8fae3a" }, slobber = { 0.8, 2, "9be05a" },
	} do
		C.ZOMBIE[k], C.HEAVY[k], C.BLOOD[k] = q[1], q[2], hex(q[3])
	end
	C.BOSS.gong, C.BOSS.purl, C.BOSS.suds, C.BOSS.oak, C.BOSS.slobber = true, true, true, true, true
	for k, s in {
		courier = "The courier leaves a ticking box. Step on it before time is up",
		trolley = "Let the trolley racer crash into a car or a tree. Dizzy zombies take triple damage",
		paster = "The poster man's glue makes everyone slow. Walk around it",
		washer = "Never walk through a washing line. Beat one of the two and it falls",
		ladder = "When a window cleaner is beaten, his ladder falls. Step aside",
		hush = "When the librarian says shh, stand still until the circle is gone",
		mutt = "A mutt crouches before it jumps. Step off the line, then hit it while it sees stars",
		gobbler = "That bin bites! Hits do little while the lid is shut. Wait until it opens",
		heap = "A compost heap falls apart into three small quick ones",
		angler = "The angler pulls you in with his line. Step off the mark, then hit him while he winds it back",
		floaty = "Hit the balloon zombie until the balloons burst. Then it lies dazed on the street",
		lamppost = "Zombies in the light of a lamp post are tougher and faster. Beat the lamp post first",
	} do
		C.TIPS[k] = s
	end

	local SUN, RED, VIOLET, FOAM, GLUE, GOLD, WHITE = hex("ffc62e"), hex("ff5a4a"), hex("b06aff"), hex("e4f4ff"), hex("fff3c4"), hex("ffd76a"), Color3.new(1, 1, 1)
	local WOOL = { hex("9a7af0"), hex("ff8fc0"), hex("4bc0c8"), hex("ffd23e") }
	local function part(shape, c, neon)
		local p = plain(shape, neon)
		p.Color, p.CastShadow, p.CFrame = c, false, AWAY
		p.Parent = world
		return p
	end
	local function me(x, z, r) -- am I in there?
		local q = C.rootOf(C.player)
		return q and (q.Position - Vector3.new(x, q.Position.Y, z)).Magnitude < r
	end

	-- ---------- The courier's box ----------
	local boxes = {}
	function FX.ticker(x, z, r, t)
		FX.warn("circle", x, z, r, 0, t, SUN)
		boxes[`{math.floor(x)} {math.floor(z)}`] = C.lastWarn()
		if near(x, z) then
			play("bags")
		end
	end
	function FX.stamped(x, z)
		local w = boxes[`{x} {z}`]
		if w then
			w.life = 0
			boxes[`{x} {z}`] = nil
		end
		ring(x, z, 6, SUN, 0.35)
		burst(x, 1.5, z, RED, 8, 18, 1)
		burst(x, 1.5, z, SUN, 5, 22, 0.7)
		if near(x, z) then
			play("take")
			play("kick")
		end
	end
	local function goal(x, z, r, t, c) -- a coloured circle that says: go there
		FX.warn("circle", x, z, r, 0, t, c, true)
		boxes[`{x} {z}`] = C.lastWarn()
	end
	local function reached(x, z)
		local w = boxes[`{x} {z}`]
		if w then
			w.life = 0
			boxes[`{x} {z}`] = nil
		end
	end
	-- ---------- Crashes and stars ----------
	local dizzy, freeStars = {}, {}
	function FX.crash(x, z)
		ring(x, z, 6, WHITE, 0.3)
		burst(x, 2, z, hex("aeb8c8"), 9, 24, 0.9)
		burst(x, 2, z, hex("57b85a"), 4, 20, 0.8)
		if near(x, z) then
			play("clang")
			bump(0.35)
		end
	end
	function FX.stars(id, t)
		local q = dizzy[id] or { p = table.remove(freeStars) or { part("ball", GOLD, true), part("ball", GOLD, true), part("ball", GOLD, true) } }
		q.t = t
		dizzy[id] = q
	end
	-- ---------- Glue ----------
	function FX.glue(x, z, r)
		ring(x, z, r, GLUE, 0.3)
		burst(x, 0.8, z, GLUE, 9, 15, 1)
		if near(x, z) then
			play("pop")
		end
	end
	-- ---------- The washing line ----------
	local ropes, freeRopes = {}, {}
	local WASH = { hex("4bd5f0"), hex("fff6e6"), hex("ff5d7e"), hex("9be05a") }
	function FX.rope(a, b)
		local q = table.remove(freeRopes)
		if not q then
			q = { line = {}, wash = {}, floor = part("box", RED, true) }
			q.floor.Transparency = 0.6
			for i = 1, 5 do
				q.line[i] = part("box", hex("fff6e6"), true)
			end
			for i = 1, 4 do
				q.wash[i] = part("box", WASH[i])
			end
		end
		q.a, q.b, q.t = a, b, 0
		table.insert(ropes, q)
	end
	function FX.snag(x, z)
		burst(x, 4, z, WASH[1], 5, 16, 0.9)
		burst(x, 4, z, WASH[3], 5, 16, 0.9)
		play("slip")
	end
	local function drawRopes(dt)
		for i = #ropes, 1, -1 do
			local q = ropes[i]
			local a, b = things[q.a], things[q.b]
			q.t += dt
			if not a or not b or not hud.inRun then
				if q.t > 1.5 or q.seen or not hud.inRun then -- it falls down
					local e = a or b
					if q.seen and e and hud.inRun then
						for n = 1, 4 do
							burst(e.x, 3, e.z, WASH[n], 2, 12, 1)
						end
					end
					for _, list in { q.line, q.wash, { q.floor } } do
						for _, p in list do
							p.CFrame = AWAY
						end
					end
					q.seen = nil
					table.insert(freeRopes, q)
					table.remove(ropes, i)
				end
				continue
			end
			q.seen = true
			local from, to = Vector3.new(a.x, 3.9 * a.s, a.z), Vector3.new(b.x, 3.9 * b.s, b.z)
			local len = (to - from).Magnitude
			local on = len > 2 and len < 22 and not a.away and not b.away and now - a.born > 0.6
			if not on then
				for _, p in q.line do
					p.CFrame = AWAY
				end
				for _, p in q.wash do
					p.CFrame = AWAY
				end
				q.floor.CFrame = AWAY
				continue
			end
			local function at(u) -- it hangs through in the middle, and swings
				return from:Lerp(to, u) + Vector3.new(0, sin(u * pi) * (-0.7 + sin(now * 5 + q.a) * 0.18), 0)
			end
			for n, p in q.line do
				local s, e = at((n - 1) / 5), at(n / 5)
				p.Size = Vector3.new(0.18, 0.18, (e - s).Magnitude + 0.05)
				p.CFrame = CFrame.lookAt((s + e) / 2, e)
			end
			local way = CFrame.lookAt(Vector3.zero, to - from).Rotation
			for n, p in q.wash do
				local s = at(n / 5)
				local h = n % 2 == 0 and 1.9 or 1.3
				p.Size = Vector3.new(0.12, h, min(1.3, len / 7))
				p.CFrame = CFrame.new(s) * way * CFrame.Angles(0, 0, sin(now * 4 + n) * 0.3) * CFrame.new(0, -h / 2, 0)
			end
			local flat = Vector3.new(1, 0, 1)
			q.floor.Size = Vector3.new(2.6, 0.12, len * 0.8)
			q.floor.CFrame = CFrame.lookAt((from + to) / 2 * flat + Vector3.new(0, 0.14, 0), to * flat + Vector3.new(0, 0.14, 0))
		end
	end
	-- ---------- The ladder ----------
	local falling = {}
	function FX.ladder(x, z, a, _, t)
		table.insert(falling, { m = get("steps", 1), x = x, z = z, a = a, t = 0, len = t })
		if near(x, z) then
			play("slip")
		end
	end
	local function drawLadders(dt)
		for i = #falling, 1, -1 do
			local q = falling[i]
			q.t += dt
			local u = q.t / q.len
			if u >= 1.6 or not hud.inRun then
				put(q.m)
				table.remove(falling, i)
				continue
			end
			if u >= 1 and not q.down then
				q.down = true
				for d = 3, 18, 5 do
					burst(q.x + sin(q.a) * d, 0.6, q.z + cos(q.a) * d, hex("d9c9b0"), 3, 14, 1)
				end
				if near(q.x, q.z) then
					play("clang")
					bump(0.3)
				end
			end
			local tip = u < 0.25 and sin(u * 25) * 0.05 or min(1, ((u - 0.25) / 0.75) ^ 2.4) -- wobbles first
			local hop = u > 1 and max(0, sin((u - 1) * 9)) * 0.05 * max(0, 1.4 - u) or 0
			pose(q.m, CFrame.new(q.x, 0.4, q.z) * CFrame.Angles(0, q.a, 0) * CFrame.Angles((tip - hop) * pi / 2, 0, 0))
		end
	end
	-- ---------- The librarian ----------
	local quiet = {}
	function FX.hush(x, z, r, notice, secs)
		FX.warn("circle", x, z, r, 0, notice, VIOLET)
		local one = { C.lastWarn() }
		quiet = one
		if me(x, z, r + 4) then
			hud.banner("Shh! Stand still", notice + secs)
		end
		if near(x, z) then
			play("ice")
		end
		task.delay(notice, function()
			if quiet == one and hud.inRun then
				FX.warn("circle", x, z, r, 0, secs, RED)
				one[2] = C.lastWarn()
			end
		end)
	end
	function FX.hushEnd()
		for _, w in quiet do
			w.life = 0
		end
		quiet = {}
	end
	function FX.fine(x, z)
		ring(x, z, 5, VIOLET, 0.35)
		burst(x, 5, z, WHITE, 8, 14, 1)
		burst(x, 5, z, VIOLET, 5, 16, 0.8)
		if me(x, z, 4) then
			hud.banner("Too loud!")
		end
		play("shout")
	end
	-- ---------- Grandpa Gong ----------
	function FX.chime(x, z, r)
		ring(x, z, r, GOLD, 0.35)
		burst(x, 1, z, GOLD, 5, 18, 0.9)
		play("coin")
		bump(r > 6 and 0.5 or 0.15)
	end
	function FX.gong(x, z, r)
		ring(x, z, r, GOLD, 0.5, 0.4, 0.5)
		for i = 0, lite and 5 or 11 do
			local a = i / (lite and 6 or 12) * pi * 2
			burst(x + sin(a) * (r - 5), 1, z + cos(a) * (r - 5), GOLD, 2, 16, 1)
		end
		play("clang")
		play("boom")
		bump(0.6)
	end
	-- ---------- Auntie Purl ----------
	function FX.stitch(x, z, a, len) -- a thread jumps up along the line, in and out
		local n, c = math.floor(len / 3), WOOL[math.random(#WOOL)]
		local fx, fy, fz = x, 0.3, z
		for i = 1, n do
			local d, side = len * i / n, i % 2 == 0 and 1.5 or -1.5
			local tx, ty, tz = x + sin(a) * d + cos(a) * side, i % 2 == 0 and 0.3 or 2.4, z + cos(a) * d - sin(a) * side
			streak(fx, fy, fz, tx, ty, tz, c, 0.6, 0.45)
			fx, fy, fz = tx, ty, tz
		end
		if near(x, z) then
			play("zap")
			bump(0.2)
		end
	end
	local threads, freeThreads, shine = {}, {}, nil
	local function drawThreads()
		for id, e in things do
			if e.kind == "yarn" and not threads[id] and hud.inRun then
				local p = table.remove(freeThreads) or part("box", WOOL[1], true)
				threads[id] = { p = p, x = e.x, z = e.z }
			elseif e.kind == "lamppost" and hud.inRun then
				shine(id)
			end
		end
		for id, q in threads do
			local e = things[id]
			local from = Vector3.new(q.x, 0.6, q.z)
			if not e or e.kind ~= "yarn" or not hud.inRun then
				q.p.CFrame = AWAY
				table.insert(freeThreads, q.p)
				threads[id] = nil
			else
				local to = Vector3.new(e.x, 0.6, e.z)
				local len = (to - from).Magnitude
				q.p.Size = Vector3.new(0.4, 0.3, max(0.1, len))
				q.p.CFrame = len > 0.5 and CFrame.lookAt((from + to) / 2, to) or AWAY
			end
		end
	end
	-- ---------- Duchess Suds ----------
	function FX.foam(x, z, r)
		ring(x, z, r, FOAM, 0.35)
		burst(x, 1, z, FOAM, 6, 16, 1.3)
		if near(x, z) then
			play("pop")
		end
	end
	function FX.sock(x, z, a)
		local c = WASH[math.random(#WASH)]
		ring(x, z, 4.6, c, 0.3)
		streak(x - sin(a) * 2.2, 0.5, z - cos(a) * 2.2, x + sin(a) * 2.2, 0.5, z + cos(a) * 2.2, c, 2, 0.6) -- a wet footprint
		burst(x, 0.8, z, hex("9fe4ff"), 5, 15, 1)
		if near(x, z) then
			play("spray")
			play("beat")
			bump(0.15)
		end
	end
	-- ---------- Old Crookwood ----------
	local BARK, LEAF = { hex("8a5a34"), hex("6b4426"), hex("a8743e") }, hex("9be05a")
	function FX.roots(x, z, a, len) -- crooked roots jump up along the line
		local n = lite and 3 or 5
		for i = 1, n do
			local d, side = len * (i - 0.5) / n, i % 2 == 0 and 1.6 or -1.6
			local fx, fz = x + sin(a) * d + cos(a) * side, z + cos(a) * d - sin(a) * side
			streak(fx, 0, fz, fx - cos(a) * side * 0.9, 3.4 + i % 3 * 0.7, fz + sin(a) * side * 0.9, BARK[i % 3 + 1], 1.3, 0.55)
			burst(fx, 0.5, fz, BARK[2], 2, 16, 1)
		end
		if near(x, z) then
			play("kick")
			bump(0.35)
		end
	end
	local nuts = {}
	function FX.nut(x, z, t) -- on its way down
		table.insert(nuts, { m = get("acorn", 1.2), x = x, z = z, t = t, spin = math.random() * 6 })
	end
	local function drawNuts(dt)
		for i = #nuts, 1, -1 do
			local q = nuts[i]
			q.t -= dt
			if q.t <= 0 or not hud.inRun then
				put(q.m)
				table.remove(nuts, i)
			else
				pose(q.m, q.t > 1.1 and AWAY or CFrame.new(q.x, q.t * 48, q.z) * CFrame.Angles(q.spin + q.t * 5, q.spin, 0))
			end
		end
	end
	function FX.nutstay(x, z, t)
		goal(x, z, 3.6, t, SUN)
		if near(x, z) then
			hud.tip("acorn", "Run into a giant acorn and it flies back at Old Crookwood")
		end
	end
	function FX.nutgo(x, z)
		reached(x, z)
		ring(x, z, 5, SUN, 0.3)
		burst(x, 1, z, WHITE, 5, 14, 0.8)
		if near(x, z) then
			play("kick")
			play("launch")
		end
	end
	function FX.nutend(x, z)
		reached(x, z)
		burst(x, 1.5, z, BARK[3], 6, 14, 0.9)
	end
	function FX.nuthit(x, z)
		ring(x, z, 8, SUN, 0.35)
		burst(x, 6, z, BARK[3], 8, 22, 1.2)
		burst(x, 8, z, LEAF, 10, 18, 1)
		if near(x, z) then
			play("clang")
			bump(0.4)
		end
	end
	function FX.sprout(x, z, r, t)
		goal(x, z, r, t, LEAF)
		burst(x, 0.5, z, BARK[2], 5, 14, 0.9)
		if near(x, z) then
			play("pop")
			hud.tip("sapling", "Step on the saplings before they are grown, or more zombies come")
		end
	end
	function FX.sprung(x, z)
		reached(x, z)
		ring(x, z, 4, LEAF, 0.3)
		burst(x, 2, z, LEAF, 8, 18, 0.9)
	end
	-- ---------- Old Slobber ----------
	local SLIME, PINK = hex("8fdc3c"), hex("ff6f9a")
	local licks, freeLicks = {}, {}
	function FX.tongue(id, a, len, who) -- who: the user id of the one that was caught, 0 for nobody
		local e = things[id]
		if not e then
			return
		end
		e.licked = who ~= 0
		local q = licks[id] or table.remove(freeLicks) or { p = { part("box", PINK), part("box", PINK), part("box", PINK), part("box", PINK), part("ball", PINK) } }
		q.a, q.len, q.who, q.t = a, len, who, 0
		licks[id] = q
		if near(e.x, e.z) then
			play("slip")
			if who == 0 then
				hud.tip("tongue", "When the tongue of the toad misses, it gets stuck. Hit it now, it hurts twice as much")
			end
		end
		if who ~= 0 and who == C.player.UserId then -- your own device moves you, like on the skateboard. The server has decided who is caught
			local r, t0 = C.rootOf(C.player), now
			task.spawn(function()
				while r and r.Parent and hud.inRun and things[id] == e and now - t0 < 0.6 do
					local to = Vector3.new(e.x - r.Position.X, 0, e.z - r.Position.Z)
					if to.Magnitude < 8.6 then
						break
					end
					r.AssemblyLinearVelocity = to.Unit * 75
					task.wait()
				end
				if r and r.Parent then
					r.AssemblyLinearVelocity = Vector3.zero
				end
			end)
		end
	end
	local function drawLicks(dt)
		for id, q in licks do
			local e = things[id]
			q.t += dt
			local stay = q.who ~= 0 and 0.62 or 1.78
			if not e or e.away or not hud.inRun or q.t > stay + 0.14 then
				for _, p in q.p do
					p.CFrame = AWAY
				end
				table.insert(freeLicks, { p = q.p })
				licks[id] = nil
				continue
			end
			local m, from = e.m, nil
			local i = m.rig and (table.find(m.rig.joint, "tongue") or table.find(m.rig.joint, "jaw"))
			if i then
				from = m.parts[i].CFrame.Position
			else
				from = Vector3.new(e.x + sin(q.a) * 3, 3.6 * m.scale, e.z + cos(q.a) * 3)
			end
			local tip = Vector3.new(e.x + sin(q.a) * q.len, 0.7, e.z + cos(q.a) * q.len)
			local r = q.who ~= 0 and C.rootOf(C.Players:GetPlayerByUserId(q.who))
			if r then
				tip = r.CFrame.Position
			end
			local out = min(1, q.t / 0.07) * (1 - max(0, q.t - stay) / 0.14)
			tip = from:Lerp(tip, out)
			local len = (tip - from).Magnitude
			local slack = q.who == 0 and 2.2 + sin(now * 19) * 0.5 or 0.4
			local was = from
			for n = 1, 4 do
				local u = n / 4
				local at = from:Lerp(tip, u) - Vector3.new(0, sin(u * pi) * slack * min(1, len / 20), 0)
				at = Vector3.new(at.X, max(0.5, at.Y), at.Z)
				local p, long = q.p[n], (at - was).Magnitude
				p.Size = Vector3.new(1.9 - n * 0.15, 0.7, long + 0.3)
				p.CFrame = long > 0.05 and CFrame.lookAt((was + at) / 2, at) or AWAY
				was = at
			end
			q.p[5].Size, q.p[5].CFrame = Vector3.new(2.7, 1.5, 2.7), CFrame.new(tip)
		end
	end
	function FX.belly(x, z, r)
		ring(x, z, r, SLIME, 0.4)
		ring(x, z, r * 0.7, WHITE, 0.3)
		burst(x, 1, z, SLIME, 12, 24, 1.3)
		play("boom")
		bump(0.8)
	end
	function FX.wave(x, z, r) -- the ring rolls outwards
		ring(x, z, r, WHITE, 0.4, 0.55, 0.3)
		ring(x, z, r, SLIME, 0.5, 0.5, 0.2)
		if near(x, z) then
			play("kick")
			bump(0.3)
		end
	end
	function FX.slime(x, z, r)
		ring(x, z, r, SLIME, 0.3)
		burst(x, 0.8, z, SLIME, 6, 15, 1.1)
		if near(x, z) then
			play("pop")
			hud.tip("slime", "The slime of the toad makes everyone slow, zombies too. Walk around it")
		end
	end
	-- ---------- The big umbrella ----------
	local open = {}
	function FX.brolly(id, t)
		local q = open[id] or { m = get("brolly", 1) }
		q.t, q.len = 0, t
		open[id] = q
		local r = C.rootOf(C.Players:GetPlayerByUserId(id))
		if r then
			ring(r.Position.X, r.Position.Z, 9, hex("4bd5f0"), 0.4)
			ring(r.Position.X, r.Position.Z, 6, WHITE, 0.3)
		end
		play("boing")
	end
	local function drawBrollies(dt)
		for id, q in open do
			q.t += dt
			local r = C.rootOf(C.Players:GetPlayerByUserId(id))
			if q.t > q.len or not r or not hud.inRun then
				if r and hud.inRun then
					burst(r.Position.X, 6, r.Position.Z, WHITE, 6, 14, 0.8)
				end
				put(q.m)
				open[id] = nil
			else
				local u = min(1, q.t / 0.18)
				local last = q.len - q.t < 0.6 and sin(now * 45) * 0.12 or 0 -- shakes: it is about to close
				pose(q.m, CFrame.new(r.Position.X, r.Position.Y - 0.4 - (1 - u) * 3, r.Position.Z) * CFrame.Angles(last, now * 7, last))
			end
		end
	end

	-- ---------- The light of a lamp post ----------
	local lights, freeLights = {}, {}
	function shine(id)
		if not lights[id] then
			local p = table.remove(freeLights) or part("cyl", hex("9dffc8"), true)
			p.Transparency = 0.78
			lights[id] = p
		end
	end
	local function drawLights()
		for id, p in lights do
			local e = things[id]
			if e and e.kind == "lamppost" and hud.inRun then
				local d = 28 * min(1, max(0.05, (now - e.born - 0.4) * 2)) * (e.under and 0 or 1)
				p.Size = Vector3.new(0.1, d, d)
				p.CFrame = CFrame.new(e.x, 0.08, e.z) * CFrame.Angles(0, 0, pi / 2)
			else
				p.CFrame = AWAY
				table.insert(freeLights, p)
				lights[id] = nil
			end
		end
	end
	function FX.dark(x, z)
		ring(x, z, 14, hex("9dffc8"), 0.4)
		burst(x, 6, z, hex("fff2a0"), 9, 20, 0.8)
		if near(x, z) then
			play("clang")
		end
	end
	-- ---------- The bin ----------
	function FX.chomp(x, z, a, len)
		for d = 2, len, 3 do
			burst(x + sin(a) * d, 1.4, z + cos(a) * d, d < 5 and hex("ff5d7e") or hex("57b89c"), 3, 14, 0.9)
		end
		if near(x, z) then
			play("clang")
			bump(0.15)
		end
	end
	-- ---------- The angler's line ----------
	local lines, freeLines = {}, {}
	function FX.cast(id, x, z, t, who) -- from the rod to where it landed, or to who is on it
		table.insert(lines, { p = table.remove(freeLines) or { part("box", WHITE, true), part("ball", RED) }, id = id, x = x, z = z, t = 0, len = t, who = who })
		burst(x, 0.6, z, WHITE, 4, 10, 0.6)
		if near(x, z) then
			play(who and "slip" or "roll")
		end
	end
	local function drawLines(dt)
		for i = #lines, 1, -1 do
			local q = lines[i]
			q.t += dt
			local e = things[q.id]
			local r = q.who and C.rootOf(C.Players:GetPlayerByUserId(q.who))
			if q.t > q.len or not e or not hud.inRun then
				q.p[1].CFrame, q.p[2].CFrame = AWAY, AWAY
				table.insert(freeLines, q.p)
				table.remove(lines, i)
				continue
			end
			local a = e.rot
			local from = Vector3.new(e.x + sin(a) * 3.4 - cos(a) * 1.1, 5.6 * e.s, e.z + cos(a) * 3.4 + sin(a) * 1.1)
			local u = q.who and 1 or min(1, q.t / 0.12) * (1 - max(0, q.t / q.len - 0.12) / 0.88 * 0.95) -- flies out, and is wound in again
			local to = r and r.Position or from:Lerp(Vector3.new(q.x, 0.5, q.z), u)
			q.p[1].Size = Vector3.new(0.12, 0.12, max(0.1, (to - from).Magnitude))
			q.p[1].CFrame = CFrame.lookAt((from + to) / 2, to + Vector3.new(0, 0, 0.01))
			q.p[2].Size = Vector3.one * 0.7
			q.p[2].CFrame = CFrame.new(to)
		end
	end
	function FX.tug(id, x, z, t) -- the server says where to; your own device moves you there, so that it feels smooth
		if id ~= C.player.UserId then
			return
		end
		bump(0.3)
		local t0 = now
		task.spawn(function()
			local r = C.rootOf(C.player)
			while r and r.Parent and hud.inRun and now - t0 < t + 0.25 do
				local dx, dz = x - r.Position.X, z - r.Position.Z
				local d = math.sqrt(dx * dx + dz * dz)
				if d < 1 then
					break
				end
				local v = min(60, max(18, d / max(0.05, t - (now - t0))))
				r.AssemblyLinearVelocity = Vector3.new(dx / d * v, 0, dz / d * v)
				task.wait()
			end
			if r and r.Parent then
				r.AssemblyLinearVelocity = Vector3.zero
			end
		end)
	end
	-- ---------- Floaty ----------
	local drops, freeDrops = {}, {}
	local BALLOON = { hex("e8432f"), hex("ffd23e"), hex("4bd5f0") }
	function FX.wet(id, x, z, t)
		local e = things[id]
		if e then
			table.insert(drops, { p = table.remove(freeDrops) or part("ball", BALLOON[3]), fx = e.x, fz = e.z, x = x, z = z, t = 0, len = t })
		end
	end
	local function drawDrops(dt)
		for i = #drops, 1, -1 do
			local q = drops[i]
			q.t += dt
			local u = (q.t - 0.3) / (q.len - 0.3) -- first the arm goes back
			if u >= 1 or not hud.inRun then
				q.p.CFrame = AWAY
				table.insert(freeDrops, q.p)
				table.remove(drops, i)
			elseif u > 0 then
				local k = 1.5 + sin(q.t * 22) * 0.12
				q.p.Size = Vector3.new(k, 3 - k, k)
				q.p.CFrame = CFrame.new(q.fx + (q.x - q.fx) * u, 6 * (1 - u) + sin(u * pi) * 5 + 0.6, q.fz + (q.z - q.fz) * u)
			end
		end
	end
	function FX.soak(x, z, r)
		ring(x, z, r, hex("9fe4ff"), 0.35)
		burst(x, 0.8, z, BALLOON[3], 8, 17, 1)
		if near(x, z) then
			play("spray")
		end
	end
	function FX.unfly(x, z)
		for i, c in BALLOON do
			burst(x + i - 2, 8, z, c, 4, 16, 0.8)
		end
		if near(x, z) then
			play("pop")
		end
	end

	local drawGiant = require(script.Parent:WaitForChild("GiantView"))(C)
	return function(t, dt)
		now = t
		drawGiant(dt)
		for id, q in dizzy do
			local e = things[id]
			q.t -= dt
			if q.t <= 0 or not e or not hud.inRun then
				for _, p in q.p do
					p.CFrame = AWAY
				end
				table.insert(freeStars, q.p)
				dizzy[id] = nil
			else
				for i, p in q.p do
					local a = now * 6 + i * 2.09
					p.Size = Vector3.one * 0.75
					p.CFrame = e.away and AWAY or CFrame.new(e.x + sin(a) * 1.9, 6.4 * e.s + sin(a * 2) * 0.25, e.z + cos(a) * 1.9)
				end
			end
		end
		drawRopes(dt)
		drawLadders(dt)
		drawThreads()
		drawNuts(dt)
		drawLicks(dt)
		drawBrollies(dt)
		drawLights()
		drawLines(dt)
		drawDrops(dt)
	end
end
