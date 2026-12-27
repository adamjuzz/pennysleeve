-- What keeps a run from winning itself: whoever stays in one spot gets a tyre thrown at them, and zombies who have been
-- waiting for long lose their patience. The numbers are in Data.HARD.
-- Several games run at once, so everything is kept in `self` or in the player `p`.
return function(Sim, api)
	local min, max, floor = math.min, math.max, math.floor
	local function near(p, x, z, r)
		local dx, dz = p.x - x, p.z - z
		return dx * dx + dz * dz < r * r
	end

	-- Did the game ask this player to stay here? Then nobody throws anything, but the crowd still comes
	function Sim:mayStand(p)
		if self:mustStand(p) or (p.rest or 0) > self.t then
			return true
		end
		local shh, job, f = self.shh, self.job, self.fav
		if shh and self.t < shh.to and near(p, shh.x, shh.z, shh.r) then -- she is about to say it
			return true
		end
		if job and near(p, job.x, job.z, job.r + 1) then -- a lantern, the van, the lemonade stand
			return true
		end
		if f and f.k == "lamp" and near(p, f.x, f.z, 9) then
			return true
		end
		for _, q in self.players do -- helping a friend back up
			if q ~= p and q.down and not q.quit and near(p, q.x, q.z, 7) then
				return true
			end
		end
		return false
	end

	-- Three seconds in one spot: a red circle under your feet, then a tyre. Every next one hits harder, until you walk again
	function Sim:campStep(p, dt)
		local H = api.data().HARD
		p.still = (p.still or 0) + dt
		if self.t <= 0 or p.down or not p.campX or not near(p, p.campX, p.campZ, H.spot) then
			p.campX, p.campZ, p.campT, p.still = p.x, p.z, 0, 0
		elseif self:mayStand(p) then
			p.campT = 0
		else
			p.campT += dt
		end
		p.campN = max(0, (p.campN or 0) - (p.campT < 1 and dt / H.forget or 0))
		if p.campT < H.wait then
			return
		end
		local soft = self.level > 0 and max(0, 1 - (self.level - 1) / H.learn) or 0 -- 1 on the first level, 0 when you know how it works
		p.campT = H.wait - H.again * (1 + 0.6 * soft)
		local n, x, z = floor(p.campN), floor(p.x * 10) / 10, floor(p.z * 10) / 10
		p.campN = min(9, n + 1.99) -- it takes a while before they forget about you
		self:show("camp", x, z, H.fall, H.wide, p.id)
		table.insert(self.later, { t = H.fall, fn = function()
			local much = min(H.most, H.first + n * H.more) * (1 - (1 - H.one) * soft)
			for _, q in self.players do
				if near(q, x, z, H.wide) then
					self:hurtPlayer(q, 0, q.max * much)
				end
			end
		end })
	end

	-- Where the game asks you to stay nobody throws tyres, but whoever stands on one spot there for long meets a tougher crowd.
	-- A few steps around the stand are enough. In a team everybody has to stand still for this
	function Sim:bored()
		local least = 1e9
		for _, p in self.players do
			least = p.down and least or min(least, p.still or 0)
		end
		local H = api.data().HARD
		return least > 1e8 and 1 or min(H.gang, 1 + max(0, least - H.long) * H.dull)
	end

	-- How much faster a zombie walks that has been around for a while. Clear them, or they catch up with you
	function Sim:hurry(e, sp)
		local H = api.data().HARD
		if e.T.boss or e.thief or e.trait or sp <= 0 then
			return sp
		end
		return max(sp, min(H.top, sp + (self.t - e.born - (self.L.calm or H.calm)) * H.boil))
	end
end
