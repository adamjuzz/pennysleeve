-- Teams that change while they play: somebody comes late, goes home, or gives up. What was made for a team of that size
-- (the health of a boss, how many zombies to clear, the lemonade stand) follows, and the team stays as far as it was.
return function(Sim)
	local floor, max = math.floor, math.max

	function Sim:crowd() -- more players, more zombies. Whoever gave up does not count
		local n = 0
		for _, p in self.players do
			n += p.quit and 0 or 1
		end
		return 1 + 0.6 * max(0, n - 1)
	end
	function Sim:resize(was) -- was: the crowd before somebody came or went
		local k = self:crowd() / was
		if k == 1 or not self.grid or self.over then -- grid: nobody has moved yet, so the game is still being set up
			return
		end
		for _, e in self.foes do
			if (e.T.boss or e.elite) and not e.dead then
				e.hp, e.max = e.hp * k, e.max * k
			end
		end
		if self.L.goal == "kills" then
			self.done = floor(self.done * k + 0.5)
		end
		local job = self.job
		if job and job.k == "stand" then
			local q = (1 + (self:crowd() - 1) * 0.7) / (1 + (was - 1) * 0.7)
			job.hp, job.max = job.hp * q, job.max * q
		end
	end
	local add, remove, step = Sim.addPlayer, Sim.removePlayer, Sim.step
	function Sim:addPlayer(...)
		local was = self:crowd()
		local p = add(self, ...)
		self:resize(was)
		return p
	end
	function Sim:removePlayer(id)
		local was = self:crowd()
		remove(self, id)
		self:resize(was)
	end
	function Sim:giveUp(p)
		local was = self:crowd()
		p.hp, p.life, p.down, p.bags, p.quit, p.quitAt = 0, 0, true, nil, true, self.t
		self:resize(was)
	end
	function Sim:step(dt)
		local H = self.half
		if H and not self.grid and H.crowd and self.L.goal == "kills" then -- on from half way, with more or fewer people than before
			self.done = floor(H.done * self:crowd() / H.crowd + 0.5)
		end
		return step(self, dt)
	end
	function Sim:brief(p) -- only here for the end: paid for the time, but it is not their win
		local all, mine = max(1, self.t), self.t - p.since
		return p.since > 0 and mine < 45 and mine < all * 0.25
	end
end
