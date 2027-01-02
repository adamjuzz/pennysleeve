-- The fight against the giant boss, added to Sim. Three things need a team, and each has an answer for one player alone:
--   It keeps after one of you. Its front is hard and its back is soft, so one runs and the others hit it from behind. Alone its front is not hard.
--   Twice it closes up. Then there are plates on the street, and all of them must be down at once. Alone a plate stays down for a while.
--   Whoever falls is helped up by standing next to them. Alone you get one second wind.
-- Several games run at once, so everything is kept in `self`, in the player `p` or in the giant `e`.
return function(Sim, api)
	local sin, cos, atan2, min, max, floor, clamp = math.sin, math.cos, math.atan2, math.min, math.max, math.floor, math.clamp
	local TAU = math.pi * 2
	local ACT, WIND = api.ACT, api.WIND
	local Giant -- set by the first game, because Sim has no Roblox objects in it
	local G = {
		size = 2, -- times as big as the same boss elsewhere
		health = { { 5, 6.2e5 }, { 10, 8.6e5 }, { 15, 1.1e6 }, { 20, 1.45e6 }, { 30, 1.86e6 }, { 40, 2.95e6 }, { 50, 4.2e6 }, { 60, 3.1e6 } }, -- by level, for one player: found with test/giant, for a fight of about two minutes
		power = { { 5, 0.3 }, { 10, 0.25 }, { 20, 0.38 }, { 30, 0.56 }, { 40, 0.54 }, { 50, 0.38 }, { 60, 0.24 } }, -- how hard it hits, by level
		hp = { 0.68, 0.97, 1.22, 1.65, 1.75, 1.85 }, -- the same two for a team of 1 to 6; for health that is on top of Sim:crowd
		dmg = { 0.35, 1, 1.4, 1.8, 2.1, 2.3 },
		alive = 0.38, one = 0.5, -- how much of the usual crowd is there, and how much of that when you are alone
		tough = 0.5, bite = { { 5, 0.5 }, { 40, 0.5 }, { 60, 0.27 } }, -- and how strong those are; `bite` by level
		at = 14, -- seconds until it comes
		close = { 2 / 3, 1 / 3 }, -- it closes up when this much health is left
		plate = 6, press = 1.2, keep = 8, slip = 0.7, -- size of a plate; how long all must be down; how long one stays down after you left it, when there are more plates than people, and when not
		long = 40, -- closed for so long: from now on plates stay down for everybody
		dazed = 6, soft = 2, -- how long it is helpless then, and how much more a hit does
		front = 0.5, back = 1.3,
		look = 9, -- seconds until it goes after somebody else
		late = 240, -- a fight that takes this long gets harder
	}
	Sim.GIANT = G
	local function dist(a, b)
		local x, z = a.x - b.x, a.z - b.z
		return math.sqrt(x * x + z * z)
	end
	local function along(list, lv) -- between two lines of a list it lies in between
		for i = 2, #list do
			local a, b = list[i - 1], list[i]
			if lv <= b[1] or i == #list then
				return a[2] + (b[2] - a[2]) * clamp((lv - a[1]) / (b[1] - a[1]), 0, 1)
			end
		end
	end
	local function one(v)
		return floor(v * 10) / 10
	end

	-- ---------- Starting one ----------
	-- rules: shared/Giant. lv: how strong the team is. which: an entry of Giant.LIST
	function Sim.giantRun(rules, lv, which, seed)
		Giant = rules
		local D = api.data()
		lv = clamp(floor(lv), Giant.FROM - 1, #D.LEVELS)
		local B = D.LEVELS[lv]
		local L = {
			goal = "boss", boss = which.k, at = G.at, bossHp = along(G.health, lv), name = "Giant boss",
			alive = floor(min(B.alive, 84) * G.alive), hp = B.hp * G.tough, tough = B.tough, dmg = B.dmg * along(G.bite, lv), grow = B.grow, rest = max(B.rest or 0, 0.6), mix = table.clone(B.mix),
		}
		local self = Sim.new(Giant.CODE, seed, nil, nil, { n = 0, L = L, tier = lv })
		self.map, self.look, self.favT = D.map(which.look), which.look, 1e9
		self.giant = { lv = lv, which = which, phase = 1, t = 0, look = 0, plates = nil, held = 0 }
		return self
	end
	function Sim:fought() -- how far you got: 0 to 1
		local e = self.boss
		return self.won and 1 or e and clamp(1 - e.hp / e.max, 0, 1) or 0
	end

	-- ---------- Its moves ----------
	local function rock(self, e, x, z, r, t, much)
		local H = api.data().HALF
		if math.abs(x) < H and math.abs(z) < H then
			self:warn("circle", x, z, r, 0, t, function()
				if not e.dead then
					self:show("slam", floor(x), floor(z), r)
					self:circle(e, x, z, r, e.T.dmg * much)
				end
			end)
		end
	end
	WIND.stomp, WIND.sweep, WIND.rubble, WIND.call = 1.4, 1.5, 1.2, 0.9
	function ACT.stomp(self, e) -- under its feet, and then a ring around that. Step out, then back in
		e.hold = 2.8
		self:show("act", e.id, "spikes", 1.4)
		rock(self, e, e.x, e.z, e.r + 8, 1.4, 1)
		for i = 1, 14 do
			local a = i / 14 * TAU
			rock(self, e, e.x + sin(a) * (e.r + 14), e.z + cos(a) * (e.r + 14), 6, 2.6, 0.8)
		end
		return 4.2
	end
	function ACT.sweep(self, e, p) -- everything in front of it. Behind it is safe
		local a = atan2(p.x - e.x, p.z - e.z)
		e.rot, e.hold = a, 2.1
		self:show("act", e.id, "anchor", 1.5)
		for i = -4, 4 do
			local q = a + i * 0.19
			self:warn("line", e.x, e.z, q, 42, 1.5, function()
				self:strip(e, e.x, e.z, q, 42, e.T.dmg)
				if i % 2 == 0 and not e.dead then
					self:show("slam", floor(e.x + sin(q) * 30), floor(e.z + cos(q) * 30), 6)
				end
			end)
		end
		return 4
	end
	function ACT.rubble(self, e) -- three times, where each of you stands. Keep walking
		e.hold = 1.4
		self:show("act", e.id, "cannons", 1.2)
		for n = 0, 2 do
			table.insert(self.later, { t = n * 0.9, fn = function()
				if e.dead then
					return
				end
				for _, q in self.players do
					if not q.down then
						rock(self, e, q.x, q.z, 6, 1.3, 0.9)
						rock(self, e, q.x + self:rnd(-20, 20), q.z + self:rnd(-20, 20), 6, 1.3, 0.9)
					end
				end
			end })
		end
		return 4.6
	end
	function ACT.call(self, e) -- shouts for friends
		e.hold = 1.3
		self:show("act", e.id, "shout", 0.9)
		table.insert(self.later, { t = 0.9, fn = function()
			if e.dead then
				return
			end
			self:show("hype", floor(e.x), floor(e.z), e.r + 8)
			local n = min(4 + 2 * self:alive(), 125 - #self.foes)
			for i = 1, n do
				local a = i / n * TAU
				local H = api.data().HALF - 3
				self:spawn(i % 5 == 0 and "brute" or "runner", clamp(e.x + sin(a) * (e.r + 5), -H, H), clamp(e.z + cos(a) * (e.r + 5), -H, H))
			end
		end })
		return 3.6
	end

	-- ---------- Plates ----------
	local function alone(self)
		return self:alive() <= 1
	end
	local function lay(self) -- far apart, so one person cannot stand on two
		local n = self:alive() >= 4 and 3 or 2
		local g, turn, H = self.giant, self:rnd(0, TAU), 70
		g.plates, g.held, g.shut = {}, 0, 0
		for i = 1, n do
			local a = turn + i / n * TAU
			local o = { x = clamp(sin(a) * 42, -H, H), z = clamp(cos(a) * 42, -H, H) }
			for _ = 1, 4 do -- out of cars and trees
				api.push(o, G.plate)
			end
			g.plates[i] = { x = one(o.x), z = one(o.z), left = 0, down = false }
			self:show("plate", i, g.plates[i].x, g.plates[i].z, G.plate)
		end
	end
	local function onPlate(self, p)
		for _, o in self.giant and self.giant.plates or {} do
			if dist(p, o) < G.plate then
				return o
			end
		end
		return nil
	end
	local stand = Sim.mayStand
	function Sim:mayStand(p) -- the game asks you to stand there
		return stand(self, p) or onPlate(self, p) ~= nil
	end
	local function platesStep(self, e, dt)
		local g = self.giant
		g.shut += dt
		local few = self:alive() < #g.plates or g.shut > G.long
		if g.shut > G.long and not g.told then
			g.told = true
			self:show("say", "The plates stay down longer now")
		end
		local all = true
		for i, o in g.plates do
			local on = false
			for _, p in self.players do
				on = on or not p.down and dist(p, o) < G.plate
			end
			o.left = on and (few and G.keep or G.slip) or max(0, o.left - dt)
			local down = o.left > 0
			if down ~= o.down then
				o.down = down
				self:show("plateon", i, down)
			end
			all = all and down
		end
		g.held = all and g.held + dt or 0
		if g.held < G.press then
			return
		end
		-- It opens, and it cannot do anything for a while
		g.plates, g.told = nil, nil
		g.phase += 1
		g.dazed = G.dazed
		e.soft, e.hold, e.act, e.charge, e.angry = G.soft, G.dazed, 1, nil, true
		self:show("plates", false)
		self:show("act", e.id, "dizzy", G.dazed)
		self:show("say", "It is dizzy! Hit it now")
		self:drop("toolbox", g.px or 0, g.pz or 0)
		self:drop("meal", (g.px or 0) + 5, g.pz or 0)
		local own = g.which.own
		e.T.moves = g.phase == 2 and { "sweep", "rubble", own[1], "stomp" } or { "sweep", "call", "rubble", own[2], "stomp" }
		e.turn = 0
	end

	-- ---------- Who it is after ----------
	local function choose(self, e)
		local g, list = self.giant, {}
		for _, p in self.players do
			if not p.down and p ~= e.after then
				table.insert(list, p)
			end
		end
		table.sort(list, function(a, b)
			return a.id < b.id
		end)
		g.look = G.look
		if #list > 0 then
			e.after = list[self.rng:NextInteger(1, #list)]
			self:show("after", e.after.id)
		end
	end
	function Sim:giantHit(e, dmg, p) -- called by Sim:hit
		if p and not (self.giant.dazed or alone(self)) then
			local a = atan2(p.x - e.x, p.z - e.z) - e.rot
			local c = cos(a)
			dmg *= c > 0.35 and G.front or c < -0.1 and G.back or 1
		end
		return dmg
	end

	-- ---------- Every tick ----------
	local director, aim, progress = Sim.director, Sim.aim, Sim.progress
	function Sim:director(dt)
		local g = self.giant
		if g then
			g.alive = g.alive or self.L.alive
			self.L.alive = g.alive * (self:crowd() == 1 and G.one or 1)
		end
		director(self, dt)
		local e = self.boss
		if not g or not e or e.dead then
			return
		end
		g.t += dt
		if not e.giant then -- here it comes
			local n = clamp(floor((self:crowd() - 1) / 0.6 + 1.5), 1, #G.hp)
			e.giant, e.s, e.r = true, G.size, e.T.r * G.size
			e.hp *= G.hp[n]
			e.max = e.hp
			e.T.moves = { "stomp", g.which.own[1], "rubble" }
			e.T.sp *= 0.95
			e.T.dmg *= along(G.power, g.lv) * G.dmg[n] / along(G.bite, g.lv)
			if n == 1 then
				for _, p in self.players do -- nobody there to help you up
					p.life += 1
				end
			end
			g.px, g.pz = 0, 0
			self:show("giant", e.id)
		end
		g.look -= dt
		if not e.after or e.after.down or self.players[e.after.id] ~= e.after or g.look <= 0 then
			choose(self, e)
		end
		if g.dazed then
			g.dazed -= dt
			e.bite = max(e.bite, 0.3)
			if g.dazed <= 0 then
				g.dazed, e.soft = nil, nil
			end
		elseif g.plates then
			platesStep(self, e, dt)
		elseif G.close[g.phase] and e.hp <= e.max * G.close[g.phase] then
			e.hp = max(e.hp, e.max * (G.close[g.phase] - 0.08)) -- one lucky burst does not skip a part of the fight
			e.soft = 0.03
			lay(self)
			self:show("plates", true)
			self:show("say", "It closes up! Get on the plates")
		end
		if g.t > G.late and not g.wild then
			g.wild = true
			e.T.dmg *= 1.5
			e.sp *= 1.3
			self:show("rage", e.id, e.T.boss)
		end
	end
	function Sim:aim(p) -- the nearest plate nobody is on
		local g = self.giant
		if not (g and g.plates and p) then
			return aim(self)
		end
		local best, far = nil, 1e9
		for _, o in g.plates do
			local d = dist(p, o)
			if d < G.plate then
				best = o
				break
			elseif not o.down and d < far then
				best, far = o, d
			end
		end
		return best and { x = best.x, z = best.z, r = G.plate, u = best.down and clamp(g.held / G.press, 0.1, 1) or 0 } or nil
	end
	function Sim:progress()
		local g = self.giant
		local done, text = progress(self)
		if g and self.boss then
			if g.dazed then
				text = "Hit it now!"
			elseif g.plates then
				text = alone(self) and "Step on every plate, quickly" or `Stand on all {#g.plates} plates at once`
			end
		end
		return done, text
	end
end
