-- The extra bits of a run, added to Sim: the opening of the very first game, going on from half way,
-- wild bags for when there is nothing left to upgrade, and the silly award at the end.
-- Several games run at once, so everything is kept in `self` or in the player `p`.
return function(Sim, api)
	local sin, cos, max, floor = math.sin, math.cos, math.max, math.floor
	local TAU = math.pi * 2
	local push, SURPRISE = api.push, api.SURPRISE

	-- ---------- The opening: you are a hero, until Big Bertram takes your toolbox ----------
	local LONG = 13.6
	function Sim:opening()
		self.intro = { t = 0, step = 0 }
	end
	local function reset(self, p, inv, evo)
		p.inv, p.evo, p.items, p.cds, p.team = inv, evo, {}, {}, {}
		p.xp, p.pending, p.lvl, p.gold, p.coins, p.kills, p.bags, p.album, p.fun = 0, 0, 1, 0, 0, 0, nil, {}, {}
		self:stats(p)
		self:showGear(p)
	end
	local function clear(self, but) -- everybody falls over
		for _, e in self.foes do
			if not e.dead and e ~= but then
				e.dead = true
				self:show("pop", e.id)
			end
		end
	end
	function Sim:introStep(dt)
		local I = self.intro
		local hero = self:nearestPlayer(0, 0)
		I.t += dt
		self.t = -0.05 -- the level itself has not begun
		for _, p in self.players do
			p.safe, p.xp, p.pending, p.bagWait = 2, 0, 0, 1
		end
		if not hero then
			return
		end
		if I.step == 0 then
			I.step = 1
			for _, p in self.players do
				reset(self, p, { nail = 5, saw = 5, bowl = 5, rocket = 5 }, { nail = 1, rocket = 1 })
			end
			self:show("say", "Show them what you can do!")
		elseif I.step == 1 and I.t > 9 then
			I.step = 2
			local a = self:rnd(0, TAU)
			local o = { x = hero.x + sin(a) * 15, z = hero.z + cos(a) * 11 }
			push(o, 4)
			I.big = self:spawn("brute", o.x, o.z, { s = 2 })
			I.big.hp, I.big.max, I.big.rise = 1e7, 1e7, 0.8
			self:show("elite", I.big.id, "Big Bertram", "ff5a4a", false)
			self:show("rage", I.big.id, "Big Bertram")
		elseif I.step == 2 and I.t > LONG - 1.6 then
			I.step, I.x, I.z = 3, floor(hero.x), floor(hero.z)
			self:show("warn", "circle", I.x, I.z, 17, 0, 1.6)
		elseif I.step == 3 and I.t > LONG then
			local big = I.big
			big.x, big.z, big.vx, big.vz, big.dance = I.x + math.clamp(hero.x - I.x, -12, 12), I.z + math.clamp(hero.z - I.z, -12, 12) - 8, 0, 0, 3.2 -- he lands next to you and dances: he won
			self:show("slam", I.x, I.z, 17)
			self:show("boom", I.x, I.z, 17)
			clear(self, big)
			table.insert(self.later, { t = 2.8, fn = function() -- and off he goes with it
				big.dead = true
				self:show("pop", big.id)
			end })
			for i = #self.props, 1, -1 do -- your weapons fly off with him
				local o = self.props[i]
				if o.owner and o.k ~= "buddy" or o.loot then
					o.gone = true
					table.remove(self.props, i)
				end
			end
			for _, p in self.players do
				reset(self, p, { [p.own.start or "nail"] = p.own.startLevel or 1 }, {})
				p.hp, p.safe = p.max, 3
				table.insert(p.out, { "begin" })
			end
			self.kills, self.done, self.streak, self.pace, self.t = 0, 0, 0, 0, -1.6
			self.intro, self.rival = nil, true
			return
		end
		if I.step < 3 and #self.foes < 46 then
			for _ = 1, 2 do
				local x, z = self:spot(16, 38)
				self:spawn(self.rng:NextNumber() < 0.25 and "runner" or "walker", x, z, { hp = 0.6 }).rise = 0.4
			end
		end
	end
	function Sim:rivalStep() -- he comes back for the end of the level, and this time you win
		if self.rival == true and self.t > self.L.need - 24 then
			local x, z = self:spot(28, 36)
			local e = self:spawn("brute", x, z, { s = 1.8 })
			e.hp, e.max = 620, 620
			self.rival = e
			self:show("elite", e.id, "Big Bertram", "ff5a4a", false)
			self:show("say", "Big Bertram is back. Get your toolbox!")
		elseif type(self.rival) == "table" and self.rival.dead then
			self:show("boom", self.rival.x, self.rival.z, 14)
			self.rival, self.gotBack = nil, true
			self:finish(true)
		end
	end

	-- ---------- Going on from half way ----------
	-- Kept when half of the job is done: what everybody had by then. After a loss Main.server may hand it to a new game
	function Sim:keepHalf()
		local goal = self.L.goal
		if self.half or self.halfway or goal == "night" or self.daily or self.level <= 1 then
			return
		end
		if goal == "boss" and not self.met or goal ~= "boss" and self:progress() < 0.5 then
			return
		end
		self.halfway = { t = self.t, done = self.done, who = {} }
		for id, p in self.players do
			self.halfway.who[id] = { inv = table.clone(p.inv), evo = table.clone(p.evo), items = table.clone(p.items), lvl = p.lvl, xp = p.xp, pending = p.pending + (p.bags and 1 or 0) }
		end
	end
	function Sim:goOn(H) -- before the players are added
		self.half = H
		self.t, self.done = self.L.goal == "boss" and self.L.at - 4 or H.t, H.done
	end
	function Sim:goOnAs(p)
		local q = self.half and self.half.who[p.id]
		if q then
			p.inv, p.evo, p.items, p.lvl, p.xp, p.pending = table.clone(q.inv), table.clone(q.evo), table.clone(q.items), q.lvl, q.xp, q.pending
			p.safe = 4
			self:stats(p)
			p.hp = p.max
			self:showGear(p)
		end
	end

	-- ---------- Wild bags ----------
	local WILD = {}
	function WILD.giant(_, p)
		p.giant, p.stomp = 11, 0
	end
	function WILD.party(self)
		self:show("s", "bags", 0, 0)
		for i = 0, 3 do
			table.insert(self.later, { t = i * 1.5, fn = function()
				for _, e in self.foes do
					if not e.dead and not e.under and not e.T.boss then
						e.dance = 2.2
					end
				end
			end })
		end
	end
	function WILD.risk(self, p)
		p.risk, p.riskFrom, self.riskT = 18, p.coins, 18
	end
	function WILD.show(self, p)
		for i = 0, 2 do
			table.insert(self.later, { t = i * 2.4, fn = function()
				if self.players[p.id] then
					SURPRISE.fireworks(self, p)
				end
			end })
		end
	end
	function WILD.money(self, p)
		SURPRISE.money(self, p)
		table.insert(self.later, { t = 2.5, fn = function()
			SURPRISE.money(self, p)
		end })
	end
	function Sim:wild(p, k)
		WILD[k](self, p)
	end
	function Sim:wildBags(p, list, form) -- one of the three when your weapons are done, all three when everything is
		local evos = 0
		for _ in p.evo do
			evos += 1
		end
		local all = #self:options(p, p.inv, p.items) == 0 and not form
		if not all and evos < api.data().SLOTS then
			return
		end
		local names = table.clone(api.data().WILD_ORDER)
		for i = all and 1 or 3, 3 do
			local k = table.remove(names, self.rng:NextInteger(1, #names))
			list[i].items, list[i].big = { { type = "wild", k = k, icon = api.data().WILD[k].icon, n = 1, to = 1 } }, true
		end
	end
	function Sim:wildStep(dt)
		self.riskT = max(0, (self.riskT or 0) - dt)
		for _, p in self.players do
			if p.giant then
				p.giant -= dt
				p.stomp -= dt
				p.safe = max(p.safe, 0.3)
				if p.stomp <= 0 and not p.down then
					p.stomp = 0.4
					self:show("beat", floor(p.x), floor(p.z), 10)
					self:blast(p.x, p.z, 10, 34 * self:strength(), p, 60)
				end
				if p.giant <= 0 then
					p.giant = nil
				end
			end
			if p.risk then
				p.risk -= dt
				if p.risk <= 0 or self.over then
					local n = floor(max(0, p.coins - p.riskFrom) + 25)
					p.risk = nil
					if not p.down then
						p.coins += n
						table.insert(p.out, { "say", `You made it! {n} extra coins` })
					end
				end
			end
		end
	end

	-- ---------- The silly award ----------
	function Sim:count(p, k, n)
		if p and p.fun then
			p.fun[k] = (p.fun[k] or 0) + n
		end
	end
	function Sim:awards() -- [player id] = { k, n }: everybody gets the one they stand out in, and no two the same
		local out, used = {}, {}
		local ids = {}
		for id in self.players do
			table.insert(ids, id)
		end
		table.sort(ids)
		for _, id in ids do
			local p, best, most = self.players[id], nil, 0
			p.fun.coins = p.coins
			for _, A in api.data().AWARDS do
				local n = p.fun[A.k] or 0
				if n >= A.par * 0.4 and not used[A.k] and n / A.par > most then
					best, most = A, n / A.par
				end
			end
			if best then
				used[best.k] = true
				out[id] = { best.k, floor(p.fun[best.k]) }
			end
		end
		return out
	end
end
