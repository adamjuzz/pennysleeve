-- What you see of the fight against the giant boss: the plates, the shell it hides in, and the mark over the one it runs after.
-- C is what Main.client lends (see Zoo.luau). Returns a function to call every frame.
return function(C)
	local FX, things, burst, ring, play, plain, hud, lite = C.FX, C.things, C.burst, C.ring, C.play, C.plain, C.hud, C.lite
	local sin, cos, max, min, pi = math.sin, math.cos, math.max, math.min, math.pi
	local SUN, GREEN, RED, SHELL = Color3.fromHex("ffc62e"), Color3.fromHex("6fd44a"), Color3.fromHex("ff5a4a"), Color3.fromHex("bfe3f0")
	local AWAY, FLAT = CFrame.new(0, -200, 0), CFrame.Angles(0, 0, pi / 2)
	local id, shut, after = nil, false, nil
	local plates, shell, mark = {}, {}, nil
	local now = 0
	local function part(shape, c, clear)
		local p = plain(shape, true)
		p.Color, p.CastShadow, p.CFrame, p.Transparency = c, false, AWAY, clear
		p.Parent = C.world
		return p
	end
	function FX.giant(e)
		id, shut, after = e, false, nil
		C.bump(1.4)
		hud.tip("giant", "Run from it when it looks at you. When it looks at a friend, hit its back")
	end
	function FX.after(who)
		after = who
		if who == C.player.UserId and #C.Players:GetPlayers() > 1 then
			hud.banner("It is after you!", 0)
			play("bags")
		end
	end
	function FX.plate(i, x, z, r)
		local q = plates[i] or { base = part("cyl", SUN, 0.25), edge = part("cyl", RED, 0.55), light = part("cyl", SUN, 0.75) }
		plates[i] = q
		q.x, q.z, q.r, q.down, q.on = x, z, r, false, true
		ring(x, z, r + 3, SUN, 0.8)
	end
	function FX.plateon(i, down)
		local q = plates[i]
		if q and q.on then
			q.down = down
			if down then
				ring(q.x, q.z, q.r + 2, GREEN, 0.4)
				play("take")
			end
		end
	end
	function FX.plates(yes)
		shut = yes
		local e = things[id]
		if yes then
			hud.tip("plates", "Yellow plates: stand on all of them at once. Green means somebody is on it")
			play("lose")
		else
			for _, q in plates do
				q.on = false
			end
			if e then
				C.bump(1)
				burst(e.x, 9, e.z, SHELL, 26, 34, 1.6)
				ring(e.x, e.z, 16, SHELL, 0.6)
			end
			play("up")
		end
	end
	return function(dt)
		now += dt
		if not id then
			return
		end
		local e = things[id]
		if not hud.inRun then
			id, shut, after = nil, false, nil
		end
		for _, q in plates do
			if not (id and q.on) then
				q.on = false
				q.base.CFrame, q.edge.CFrame, q.light.CFrame = AWAY, AWAY, AWAY
				continue
			end
			local c, beat = q.down and GREEN or SUN, 1 + sin(now * 5) * 0.04
			q.base.Color, q.light.Color, q.edge.Color = c, c, q.down and GREEN or RED
			local high = q.down and 0.15 or 0.5
			q.edge.Size, q.edge.CFrame = Vector3.new(0.2, q.r * 2 * beat, q.r * 2 * beat), CFrame.new(q.x, 0.12, q.z) * FLAT
			q.base.Size, q.base.CFrame = Vector3.new(high, q.r * 1.7, q.r * 1.7), CFrame.new(q.x, high / 2 + 0.1, q.z) * FLAT
			q.light.Size, q.light.CFrame = Vector3.new(26, 1.2, 1.2), q.down and AWAY or CFrame.new(q.x, 13, q.z) * FLAT -- seen from far away
		end
		local n = lite and 6 or 10
		for i = 1, n do
			local p = shell[i]
			if not p then
				p = part("box", SHELL, 0.35)
				shell[i] = p
			end
			if id and shut and e and not e.away then -- shields go round it
				local a = now * 0.9 + i / n * pi * 2
				p.Size = Vector3.new(5.2, 9, 0.5)
				p.CFrame = CFrame.new(e.x + sin(a) * 9.5, 6 + sin(now * 2 + i) * 0.5, e.z + cos(a) * 9.5) * CFrame.Angles(0, a, 0)
			else
				p.CFrame = AWAY
			end
		end
		mark = mark or part("cyl", RED, 0.45)
		local who = id and not shut and after and C.Players:GetPlayerByUserId(after)
		local r = who and C.rootOf(who)
		if r and e then
			local w = 6 + sin(now * 8) * 0.6
			mark.Size = Vector3.new(0.12, w, w)
			mark.CFrame = CFrame.new(r.Position.X, 0.2, r.Position.Z) * FLAT
		else
			mark.CFrame = AWAY
		end
	end
end
