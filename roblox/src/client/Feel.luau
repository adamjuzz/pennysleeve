-- How the fight feels: rows, hits, big clears, close calls, bosses coming and going, the last seconds, winning and losing.
-- It only draws and plays; the server counts (server/Feel.luau). Nothing in here covers the shapes on the ground that warn
-- you: rings are small and clear, and words stand at the edges. Everything is used again, and phones get less of it.
-- C is what Main.client lends: its tables and small helpers.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Data = require(Shared.Data)
local Moments = require(Shared.Moments)
local SoundService = game:GetService("SoundService")
local GuiService = game:GetService("GuiService")
local Feel = {}

local sin, cos, min, max, abs, floor, exp = math.sin, math.cos, math.min, math.max, math.abs, math.floor, math.exp
local hex = Color3.fromHex
local INK, PAPER, SUN, RED, WHITE = hex("2c1a33"), hex("fff8ec"), hex("ffc62e"), hex("ff5a4a"), Color3.new(1, 1, 1)
local PARTY = { hex("ff5d7e"), hex("4bd5f0"), hex("ffd23e"), hex("9be05a"), hex("c98aff") }
local HEAD, BODY = Enum.Font.FredokaOne, Enum.Font.GothamBold
local AWAY = CFrame.new(0, -200, 0)
local TICK, LAND, JUMP, BANG = "volume_slider.ogg", "action_jump_land.mp3", "action_jump.mp3", "impact_explosion_03.mp3"
local function out(u) -- quick first, then slow
	return 1 - (1 - math.clamp(u, 0, 1)) ^ 3
end

function Feel.new(C)
	local FX, hud, things, near, play, burst, ring, bump = C.FX, C.hud, C.things, C.near, C.play, C.burst, C.ring, C.bump
	local make, icon, parts = C.make, C.icon, hud.parts
	local self = { low = C.lite, still = false }
	local now, clock = 0, 0 -- now: time in the picture, slower in a slow moment. clock: real time
	local upright = false
	local run -- what Main says about this run; nil between runs
	local pace = 1 / 60 -- how long a frame takes, on average

	-- ---------- Sounds: a few voices, with any height ----------
	local voices = {}
	for file, n in { [TICK] = 4, [LAND] = 2, [JUMP] = 1, [BANG] = 1 } do
		voices[file] = { turn = 0 }
		for i = 1, n do
			local s = Instance.new("Sound")
			s.Name, s.SoundId, s.SoundGroup = "Feel", "rbxasset://sounds/" .. file, C.group
			s.Parent = SoundService
			voices[file][i] = s
		end
	end
	local function tone(file, volume, speed)
		local v = voices[file]
		v.turn = v.turn % #v + 1
		local s = v[v.turn]
		s.Volume, s.PlaybackSpeed = volume, speed
		s:Play()
	end
	local function tune(volume, gap, speeds)
		for i, p in speeds do
			if i == 1 then
				tone(TICK, volume, p)
			else
				task.delay((i - 1) * gap, tone, TICK, volume, p)
			end
		end
	end

	local function mine() -- where I stand
		local r = C.rootOf(C.player)
		return r and r.Position
	end
	local function word(size, color, parent) -- a label that waits, unseen
		return make("TextLabel", { BackgroundTransparency = 1, Font = HEAD, Text = "", TextSize = size, TextColor3 = color, TextStrokeTransparency = 0, TextStrokeColor3 = INK, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(260, 40), Visible = false, ZIndex = 6 }, parent)
	end

	-- ---------- The edge of the screen: red when you are hurt, and a slow beat when there is not much left ----------
	local edges = {}
	for i, q in {
		{ UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.13), 90 }, { UDim2.fromScale(0, 0.87), UDim2.fromScale(1, 0.13), -90 },
		{ UDim2.fromScale(0, 0), UDim2.fromScale(0.09, 1), 0 }, { UDim2.fromScale(0.91, 0), UDim2.fromScale(0.09, 1), 180 },
	} do
		edges[i] = make("Frame", { Name = "Edge", Position = q[1], Size = q[2], BackgroundColor3 = RED, BorderSizePixel = 0, BackgroundTransparency = 1, Visible = false, ZIndex = 0 }, hud.labels)
		make("UIGradient", { Rotation = q[3], Transparency = NumberSequence.new(0, 1) }, edges[i])
	end
	local sting, health, beatAt, glow = 0, 1, 0, 0 -- sting: how fresh the last hit is, 1 to 0
	local lost = make("Frame", { Name = "Lost", Size = UDim2.fromScale(1, 1), BackgroundColor3 = PAPER, BorderSizePixel = 0, ZIndex = 1 }, parts.hp) -- the health that just went
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, lost)
	local had = 1
	local function edgeStep(dt)
		sting = max(0, sting - dt * 2.6)
		local weak = run and not run.ended and health > 0 and health < 0.3
		if weak and clock > beatAt then
			beatAt = clock + 0.55 + health * 1.6
			tone(LAND, 0.2, 0.62)
			glow = 1
		end
		glow = max(0, glow - dt * 1.7)
		local a = max(sting * 0.6, weak and 0.2 + glow * 0.3 or 0)
		for _, e in edges do
			e.Visible = a > 0.01
			e.BackgroundTransparency = 1 - a
		end
		had = health >= had and health or max(health, had - dt * (0.15 + (had - health) * 2.5))
		lost.Size = UDim2.fromScale(max(had, 0.02), 1)
	end

	-- ---------- Rows ----------
	local rowScale = make("UIScale", { Scale = 1 }, parts.streak)
	local rowWord = word(30, SUN, parts.streak.Parent)
	rowWord.AnchorPoint = Vector2.new(0.5, 0)
	local row, rowStep, rowTick, rowPop, rowWordT = 0, 0, 0, 0, 9
	local function rowIs(n) -- the server says how long it is now
		local i = Moments.row(n)
		if n < row then
			rowStep = min(rowStep, i)
		elseif n > row then
			rowPop = max(rowPop, 0.35)
			if n // 10 > rowTick // 10 and n >= 10 and n < 1000 then -- every ten, a little higher
				tone(TICK, 0.22, 1 + min(1.2, n / 260))
			end
		end
		if i > rowStep then
			rowStep, rowPop, rowWordT = i, 1, 0
			local R = Moments.ROWS[i]
			rowWord.Text, rowWord.TextColor3, rowWord.TextSize = R.name, hex(R.color), 26 + i * 2
			local up = {}
			for k = 1, 2 + i do
				up[k] = (1 + i * 0.12) * ({ 1, 1.26, 1.5, 2, 2.52, 3, 4 })[k]
			end
			tune(0.5, 0.08, up)
			local at = mine()
			if at and not self.low then
				for k = 1, 2 + i do
					burst(at.X, 5, at.Z, PARTY[k % #PARTY + 1], 3, 16, 0.6)
				end
			end
		end
		row, rowTick = n, n
		parts.streak.TextColor3 = i > 0 and hex(Moments.ROWS[i].color) or SUN
	end
	local function rowDraw(dt)
		rowPop = max(0, rowPop - dt * 4)
		rowScale.Scale = 1 + rowStep * 0.07 + rowPop * (self.still and 0.1 or 0.3)
		rowWordT += dt
		local on = rowWordT < 1.5 and run ~= nil
		rowWord.Visible = on
		if on then
			local drop = 4 * (1 - out(rowWordT * 4))
			rowWord.Position = upright and UDim2.new(0.5, 0, 0, 330 + drop) or parts.streak.Position + UDim2.fromOffset(0, 30 + drop)
			local t = max(0, (rowWordT - 1.1) / 0.4)
			rowWord.TextTransparency, rowWord.TextStrokeTransparency = t, t
		end
	end

	-- ---------- Many at once ----------
	local pops, usual, bigAt = {}, 6, -9 -- usual: how many go at once around now, so "big" stays something special
	local bigWord = word(40, SUN, hud.labels)
	local bigT, bigSpot = 9, Vector3.zero
	local pop = FX.pop
	local boss -- { name, x, z, t }: the one that was just beaten
	function FX.pop(id)
		local e = things[id]
		if e and C.BOSS[e.kind] then
			self.bossDown(e)
		elseif e and not e.away and not (run and run.ended) then
			table.insert(pops, { x = e.x, z = e.z, t = clock })
		end
		pop(id)
	end
	local function popStep(dt)
		while pops[1] and clock - pops[1].t > 0.4 do
			table.remove(pops, 1)
		end
		local n = #pops
		if n > max(10, usual * 1.9) and clock - bigAt > 3 and run then
			bigAt = clock
			local x, z = 0, 0
			for _, q in pops do
				x, z = x + q.x / n, z + q.z / n
			end
			bigWord.Text, bigWord.TextSize = `{n} at once!`, min(48, 28 + n // 2)
			bigSpot, bigT = Vector3.new(x, 7, z), 0
			tone(BANG, 0.3, 0.75)
			tune(0.4, 0.07, { 1.5, 2, 2.52 })
			bump(min(0.5, 0.2 + n * 0.008))
			ring(x, z, 9, SUN, 0.35, 0.3, 0.72)
			if not self.low then
				burst(x, 4, z, SUN, 10, 24, 0.8)
				burst(x, 4, z, WHITE, 6, 20, 0.6)
			end
		end
		usual += (max(4, n) - usual) * min(1, dt * 0.5)
		bigT += dt
		local on = bigT < 1
		if on then
			local v, seen = workspace.CurrentCamera:WorldToViewportPoint(bigSpot + Vector3.new(0, bigT * 4, 0))
			on = seen
			bigWord.Position = UDim2.fromOffset(v.X, v.Y)
			local t = max(0, (bigT - 0.65) / 0.35)
			bigWord.TextTransparency, bigWord.TextStrokeTransparency = t, t
		end
		bigWord.Visible = on
	end

	-- ---------- A close one: out of a red shape at the last moment ----------
	local watched = {}
	local warn = FX.warn
	local closeWord = word(26, hex("9ff0ff"), hud.labels)
	local closeT, closeAt, saved = 9, -9, nil
	function FX.warn(kind, x, z, a, b, t, c)
		warn(kind, x, z, a, b, t, c)
		if not c and #watched < 40 then -- a colour means something else: a hint, or a place to be
			table.insert(watched, { kind = kind, x = x, z = z, a = a, b = b, t = 0, life = t, inside = 0 })
		end
	end
	local function within(w, at)
		local dx, dz = at.X - w.x, at.Z - w.z
		if w.kind == "circle" then
			return dx * dx + dz * dz < w.a * w.a
		elseif w.kind == "line" then
			local along, side = dx * sin(w.a) + dz * cos(w.a), dx * cos(w.a) - dz * sin(w.a)
			return along > 0 and along < w.b and abs(side) < 4
		end
		return false
	end
	local function closeStep(dt)
		local at = mine()
		local out_, danger = nil, false
		for i = #watched, 1, -1 do
			local w = watched[i]
			w.t += dt
			if not at or not run or w.t > w.life + 0.3 then
				table.remove(watched, i)
			elseif w.t >= w.life then
				table.remove(watched, i)
				if within(w, at) then
					danger = true
				elseif w.inside > 0.15 and w.last > w.life - 0.4 then
					out_ = true
				end
			elseif within(w, at) then
				w.inside += dt
				w.last = w.t
			end
		end
		if danger then
			saved = nil
		elseif out_ and clock - closeAt > 5 then
			saved = clock + 0.3 -- first wait if the server agrees
		end
		if saved and clock > saved then
			saved, closeAt, closeT = nil, clock, 0
			closeWord.Text = "Close one!"
			tone(JUMP, 0.35, 2.2)
			tune(0.35, 0.07, { 2, 2.52 })
			if at then
				burst(at.X, 1, at.Z, WHITE, 5, 14, 0.6)
			end
		end
		closeT += dt
		local on = closeT < 1 and at ~= nil
		if on then
			local v, seen = workspace.CurrentCamera:WorldToViewportPoint(at + Vector3.new(0, 5 + closeT * 2, 0))
			on = seen
			closeWord.Position = UDim2.fromOffset(v.X, v.Y)
			local t = max(0, (closeT - 0.7) / 0.3)
			closeWord.TextTransparency, closeWord.TextStrokeTransparency = t, t
		end
		closeWord.Visible = on
	end

	-- ---------- A card that slides in: a boss, or something new ----------
	local function card(w, size)
		local f = make("Frame", { Size = UDim2.fromOffset(w, 64), BackgroundColor3 = INK, BackgroundTransparency = 0.12, BorderSizePixel = 0, Visible = false, ZIndex = 8 }, hud.hud)
		make("UICorner", { CornerRadius = UDim.new(0, 14) }, f)
		local line = make("UIStroke", { Thickness = 3, Color = SUN }, f)
		local pic = icon("bag", f, { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(52, 52), ZIndex = 9 })
		local left = Enum.TextXAlignment.Left
		local a = make("TextLabel", { BackgroundTransparency = 1, Font = HEAD, TextColor3 = SUN, TextSize = size, Text = "", TextXAlignment = left, Position = UDim2.fromOffset(68, 6), Size = UDim2.new(1, -78, 0, 26), ZIndex = 9 }, f)
		local b = make("TextLabel", { BackgroundTransparency = 1, Font = BODY, TextColor3 = PAPER, TextSize = 13, Text = "", TextXAlignment = left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, Position = UDim2.fromOffset(68, 32), Size = UDim2.new(1, -78, 0, 30), ZIndex = 9 }, f)
		return { f = f, line = line, pic = pic, a = a, b = b, t = 99, stay = 0, shown = "bag" }
	end
	local function deal(c, name, title, text, color, stay)
		if c.shown ~= name then
			c.shown = name
			C.fill(c.pic, name)
		end
		c.a.Text, c.b.Text, c.a.TextColor3, c.line.Color, c.t, c.stay = title, text, color, color, 0, stay
	end
	local bossCard, newCard = card(330, 24), card(250, 19)
	bossCard.f.AnchorPoint, newCard.f.AnchorPoint = Vector2.new(0.5, 0), Vector2.new(1, 0)
	local function cardStep(dt)
		for i, c in { bossCard, newCard } do
			if c.t < 90 then
				c.t += dt
				local u = min(out(c.t / 0.35), 1 - math.clamp((c.t - c.stay) / 0.25, 0, 1) ^ 2)
				if not run or c.t > c.stay + 0.25 then
					c.t, u = 99, 0
				end
				c.f.Visible = u > 0
				local off = floor((1 - u) * (self.still and 0 or 420))
				c.f.Position = i == 1 and UDim2.new(0.5, -off, 0, upright and 330 or 84) or UDim2.new(1, off - 16, 0, upright and 138 or 150)
			end
		end
	end

	-- ---------- Bosses ----------
	local lead = { t = 99 } -- the camera leans towards somebody for a moment
	local leanX, leanZ, wide = 0, 0, 1
	function FX.boss(name)
		local id, kind
		for i, e in things do -- the newest one with this name
			local B = Data.FOES[e.kind] and Data.FOES[e.kind].boss
			if B and string.find(name, B, 1, true) and (not id or e.born > things[id].born) then
				id, kind = i, e.kind
			end
		end
		if not kind then -- not on the screen yet
			for k, T in Data.FOES do
				kind = T.boss and string.find(name, T.boss, 1, true) == 1 and k or kind
			end
		end
		deal(bossCard, kind or "foreman", name, string.find(name, " and ", 1, true) and "Two at once!" or Moments.BOSSES[kind] or "", hex("ff8a7d"), 2.6)
		lead = { t = 0, id = id, name = name }
		tone(BANG, 0.45, 0.55)
		tune(0.5, 0.16, { 0.9, 0.9, 0.67 })
		play("lose")
		bump(0.6)
	end
	function self.bossDown(e) -- the picture of a boss that falls. Slow only when the run is over as well: see self.slow
		boss = { x = e.x, z = e.z, t = clock, kind = e.kind, party = 0 }
		tone(BANG, 0.6, 0.5)
		tune(0.6, 0.11, { 1, 1.26, 1.5, 2, 2.52 })
		bump(1)
		ring(e.x, e.z, 14, WHITE, 0.5, 0.1, 0.6)
	end
	local function bossStep(dt)
		lead.t += dt
		local wx, wz, w = 0, 0, 1
		local at = mine()
		if at and run and not self.still then
			if run.ended and boss then -- go and look
				wx, wz = math.clamp(boss.x - at.X, -26, 26), math.clamp(boss.z - at.Z, -22, 22)
			elseif lead.t < 1.5 and not run.ended then -- you stay in the picture, and so does everything around you
				local e = lead.id and things[lead.id]
				if not e then
					for i, q in things do
						if Data.FOES[q.kind] and Data.FOES[q.kind].boss and string.find(lead.name, Data.FOES[q.kind].boss, 1, true) then
							lead.id, e = i, q
						end
					end
				end
				if e then
					wx, wz, w = math.clamp((e.x - at.X) * 0.4, -13, 13), math.clamp((e.z - at.Z) * 0.4, -10, 10), 1.12
				end
			end
		end
		local k = 1 - exp(-5 * dt)
		leanX, leanZ, wide = leanX + (wx - leanX) * k, leanZ + (wz - leanZ) * k, wide + (w - wide) * k
		if boss then
			local t = clock - boss.t
			if t > 2.6 then
				boss = nil
			elseif t > boss.party * 0.32 and boss.party < (self.low and 3 or 7) then -- it rains paper and coins
				boss.party += 1
				local x, z = boss.x + math.random(-5, 5), boss.z + math.random(-5, 5)
				burst(x, 6, z, PARTY[boss.party % #PARTY + 1], 9, 24, 0.9)
				burst(x, 4, z, SUN, 6, 30, 0.7)
				tone(TICK, 0.35, 1.5 + boss.party * 0.17)
			end
		end
	end

	-- ---------- The last seconds ----------
	local goalScale = make("UIScale", { Scale = 1 }, parts.top)
	local goalPop, beat, last = 0, 0, nil
	local function tension(m)
		local secs = tonumber(string.match(m.goal, "(%d+)s"))
		local most = string.find(m.goal, "^Boss%s") and 5 or 10
		if secs and secs <= most and secs > 0 then
			if secs ~= last then -- every second a step higher
				last, goalPop = secs, 1
				tone(TICK, 0.4, 1 + (most - secs) / most)
				tone(LAND, 0.22, 0.8)
			end
			run.hot = true
		else
			last = nil
			run.hot = not secs and m.goal ~= "" and (m.boss and m.done < 0.15 or not m.boss and m.done > 0.9) and run.level ~= 0
		end
		C.Music.rush(not m.down and (run.hot or m.done > 0.8 and not m.boss and run.level ~= 0) and 1.14 or 1)
	end
	local function tensionStep(dt)
		goalPop = max(0, goalPop - dt * 3)
		if run and run.hot and not run.ended and not last and clock > beat then
			beat, goalPop = clock + 0.62, 0.6
			tone(LAND, 0.2, 0.8)
		end
		goalScale.Scale = 1 + goalPop * (self.still and 0.03 or 0.09)
	end

	-- ---------- The first bag ever: an arrow at your feet ----------
	local arrow, bags
	local function arrowStep()
		local at = mine()
		local show = run and run.teach and bags and at
		if not show and not arrow then
			return
		end
		if not arrow then
			arrow = {}
			for i = 1, 2 do
				arrow[i] = C.plain("box", true)
				arrow[i].Color, arrow[i].Transparency, arrow[i].CastShadow, arrow[i].Size = SUN, 0.25, false, Vector3.new(0.8, 0.15, 3.2)
				arrow[i].Parent = C.world
			end
		end
		local best, far = nil, 1e9
		for _, b in show and bags or {} do
			local d = (b.x - at.X) ^ 2 + (b.z - at.Z) ^ 2
			if d < far then
				best, far = b, d
			end
		end
		for i, p in arrow do
			p.CFrame = best and far > 49 and CFrame.new(at.X, 0.5, at.Z) * CFrame.Angles(0, math.atan2(best.x - at.X, best.z - at.Z), 0) * CFrame.new(0, 0, 7 + sin(clock * 6) * 0.6) * CFrame.Angles(0, (i * 2 - 3) * -0.75, 0) * CFrame.new(0, 0, -1.5) or AWAY
		end
	end

	-- ---------- What Main tells us ----------
	function self.start(r)
		run = { level = r.level, teach = r.level == 1 and hud.profile ~= nil and hud.profile.kills == 0 }
		row, rowStep, rowTick, had, health, sting, last, bags, boss, saved = 0, 0, 0, 1, 1, 0, nil, nil, nil, nil
		usual, leanX, leanZ, wide, lead = 6, 0, 0, 1, { t = 99 }
		table.clear(pops)
		table.clear(watched)
		C.Music.rush(1)
		local P, lv = hud.profile, r.level
		if P and lv > 0 and (r.encore or 0) == 0 and not r.half and P.beaten < lv then -- somebody or something new here
			local N = Moments.FIRST[lv]
			local q = not N and Data.nextNew(lv)
			if N then
				deal(newCard, N.icon, N.name, N.text, SUN, 6.5)
			elseif q and q.level == lv and q.kind == "zombie" then
				for _, e in Data.ALBUM do
					if e[2] == q.name then
						deal(newCard, e[1], `New: {q.name}`, C.TIPS[e[1]] or "", SUN, 6.5)
					end
				end
			end
		end
	end
	function self.me(m) -- five times a second
		if not run or run.ended then
			return
		end
		health = m.down and 0 or math.clamp(m.hp / m.max, 0, 1)
		rowIs(m.streak)
		tension(m)
	end
	function self.hurt()
		sting, saved = 1, nil
		bump(0.45)
		tone(LAND, 0.5, 0.9)
		local at = mine()
		if at then
			burst(at.X, 4, at.Z, WHITE, 4, 20, 0.7)
			burst(at.X, 4, at.Z, RED, 4, 16, 0.6)
		end
	end
	function self.bags(list)
		bags = #list > 0 and list or nil
	end
	function self.took(items) -- stronger than before, and it should feel like it
		bags = nil
		if run then
			run.teach = false
		end
		local at, form = mine(), false
		for _, o in items do
			form = form or o.type == "evo"
		end
		tune(0.45, 0.07, form and { 1.2, 1.5, 1.8, 2.4, 3 } or { 1.5, 2, 2.4 })
		if at then
			ring(at.X, at.Z, form and 11 or 7, form and PARTY[5] or SUN, 0.4, 0.15, 0.6)
			for i = 1, (form and 5 or 2) do
				burst(at.X, 2, at.Z, form and PARTY[i] or SUN, 4, form and 26 or 18, 0.7)
			end
		end
		if form then
			bump(0.5)
			tone(BANG, 0.35, 1.2)
		end
	end
	function self.won() -- how long the last look at the street takes, in real seconds
		if not run then
			return 1.7
		end
		run.ended = clock
		C.Music.rush(1)
		return boss and not self.still and 2.5 or 1.7
	end
	function self.slow() -- how fast the picture of a won run goes. The run itself is over by then
		local t = run and run.ended and clock - run.ended or 0
		if not boss then
			return 0.35
		end
		return t < 0.16 and 0.05 or t < 1.4 and 0.28 or 0.6
	end

	-- ---------- The results ----------
	local count -- { list = { label, n }, t, stars }
	local paper = {} -- coloured bits that fall over the results
	local function party()
		if self.still then
			return
		end
		for i = 1, self.low and 10 or 22 do
			local p = paper[i] or make("Frame", { BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 30, Visible = false }, parts.over)
			paper[i] = p
			p.BackgroundColor3, p.Size = PARTY[i % #PARTY + 1], UDim2.fromOffset(7 + i % 3 * 2, 11)
			p:SetAttribute("X", math.random())
			p:SetAttribute("T", -math.random() * 0.8)
		end
		paper.t = 0
	end
	function self.over(r) -- after the results are on the screen
		C.Music.rush(1)
		run = nil
		health, sting, bags = 1, 0, nil
		if r.won then
			count = { list = {}, t = 0, last = -1, stars = {} }
			for _, l in parts.got:GetDescendants() do
				local n = l:IsA("TextLabel") and tonumber(string.match(l.Text, "^%+(%d+)$"))
				if n and n > 1 then
					table.insert(count.list, { l = l, n = n })
					l.Text = "+0"
				end
			end
			for _, s in parts.stars:GetChildren() do
				if s:IsA("Frame") and s.BackgroundColor3 == SUN then
					table.insert(count.stars, { f = s, at = s.Position, size = s.Size, x = s.Position.X.Offset })
					s.Visible = false
				end
			end
			table.sort(count.stars, function(a, b)
				return a.x < b.x
			end)
			party()
			local N = r.opened and (Moments.FIRST[r.level + 1] or Data.nextNew(r.level + 1)) or nil
			if N and r.level > 0 and (not N.level or N.level == r.level + 1) then -- something to look forward to
				parts.text.Text ..= ` New there: {N.name}.`
			end
		elseif r.level ~= 0 and r.by then
			-- how near you were, and one thing that helps against whoever got you
			local line = Moments.LINES[r.by] or C.TIPS[r.by] or Moments.LINES.any
			parts.text.Text = (r.short and r.short .. ". " or "") .. line .. "."
		end
	end
	local function overStep(dt)
		if count then
			count.t += dt
			local open = parts.over.Visible
			local u = open and min(1, max(0, count.t - 0.35) / 1.1) or 1
			local step = floor(u * 16)
			if step ~= count.last then -- sixteen steps, not one for every frame
				count.last = step
				for _, q in count.list do
					if q.l.Parent then
						q.l.Text = `+{u >= 1 and q.n or floor(q.n * out(u))}`
					end
				end
				if open and step > 0 and #count.list > 0 then
					tone(TICK, 0.25, 1.2 + u * 1.2)
				end
			end
			local busy = false
			for i, s in count.stars do
				local t = open and count.t - 0.5 - i * 0.3 or 1
				if s.f.Parent and t >= 0 then
					if not s.f.Visible then
						s.f.Visible = true
						tone(TICK, 0.5, 1.2 + i * 0.35)
					end
					local k = self.still and 0 or floor(8 * max(0, 1 - t / 0.25))
					s.f.Size, s.f.Position = s.size + UDim2.fromOffset(k * 2, k), s.at - UDim2.fromOffset(k, k // 2)
				end
				busy = busy or t < 0.3
			end
			if u >= 1 and not busy then
				count = nil
			end
		end
		if paper.t then
			paper.t += dt
			local done = paper.t > 3.4 or not parts.over.Visible
			for i, p in ipairs(paper) do
				local t = paper.t + p:GetAttribute("T")
				p.Visible = not done and t > 0 and t < 2.4
				if p.Visible then
					p.Position = UDim2.new(p:GetAttribute("X"), floor(sin(t * 4 + i) * 14), 0, floor(t * 190 - 10))
					p.Rotation = t * 260 + i * 40
				end
			end
			if done then
				paper.t = nil
			end
		end
	end

	-- ---------- The switch for a calm picture ----------
	local calm = make("TextButton", { Name = "Calm", Position = UDim2.new(0, 108, 0, 246), Size = UDim2.fromOffset(92, 26), BackgroundColor3 = PAPER, TextColor3 = INK, Font = HEAD, TextSize = 14, Text = "Shake on", AutoButtonColor = true }, parts.left)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, calm)
	make("UIStroke", { Thickness = 3, Color = INK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, calm)
	calm.Activated:Connect(function()
		C.send("shake")
	end)
	function self.profile(P)
		local ok, less = pcall(function() -- Roblox's own switch counts too
			return GuiService.ReducedMotionEnabled
		end)
		self.still = P.still == true or ok and less == true
		calm.Text = P.still and "Shake off" or "Shake on"
		local all = P.level > 1 or P.kills > 0 -- before the very first run there is one thing to press: Play
		for _, b in parts.later do
			b.Visible = all
		end
		for name, t in parts.tabs do
			t.b.Visible = all or name == "Street"
		end
	end

	function self.view() -- what Main adds to the camera: sideways, and how much further away
		return Vector3.new(leanX, 0, leanZ), wide
	end
	function self.step(now_, real, size) -- every frame. real: seconds on the clock on the wall, also in a slow moment
		now, clock, upright = now_, clock + real, size.X < size.Y
		calm.Position = upright and UDim2.fromOffset(208, 211) or UDim2.fromOffset(108, 246) -- held upright, the big words come right under the buttons
		pace += (real - pace) * 0.02
		self.low = C.lite or pace > 1 / 34
		edgeStep(real)
		rowDraw(real)
		popStep(real)
		closeStep(real)
		cardStep(real)
		bossStep(real)
		tensionStep(real)
		arrowStep()
		overStep(real)
		if run and not hud.inRun and not run.ended then -- back in the menu without results
			run = nil
			C.Music.rush(1)
		end
	end
	return self
end

return Feel
