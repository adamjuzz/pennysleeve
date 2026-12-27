-- The extra bits of a run, added to Sim: going on from half way,
-- wild bags for when there is nothing left to upgrade, and the silly award at the end.
-- Several games run at once, so everything is kept in `self` or in the player `p`.
return function(Sim, api)
	local sin, cos, max, floor = math.sin, math.cos, math.max, math.floor
	local TAU = math.pi * 2
	local push, SURPRISE = api.push, api.SURPRISE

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
			self.halfway.who[id] = { inv = table.clone(p.inv), evo = table.clone(p.evo), items = table.clone(p.items), lvl = p.lvl, took = p.took, xp = p.xp, pending = p.pending + (p.bags and 1 or 0) }
		end
	end
	function Sim:goOn(H) -- before the players are added
		self.half = H
		self.t, self.done = self.L.goal == "boss" and self.L.at - 4 or H.t, H.done
	end
	function Sim:goOnAs(p)
		local q = self.half and self.half.who[p.id]
		if q then
			p.inv, p.evo, p.items, p.lvl, p.took, p.xp, p.pending = table.clone(q.inv), table.clone(q.evo), table.clone(q.items), q.lvl, q.took, q.xp, q.pending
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
