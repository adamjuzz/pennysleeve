-- What keeps a run from winning itself: whoever stays in one spot gets a tyre thrown at them, and zombies who have been
-- waiting for long lose their patience. The numbers are in Data.HARD.
-- Several games run at once, so everything is kept in `self` or in the player `p`.
return function(Sim, api)
	local min, max, floor = math.min, math.max, math.floor
	local function near(p, x, z, r)
		local dx, dz = p.x - x, p.z - z
		return dx * dx + dz * dz < r * r
	end

	-- Does the job keep this player in one part of the street? Lanterns and the van do. A single tyre still comes: their
	-- circles are big enough to walk around in. The lemonade stand does not: walk all the way round it
	function Sim:mayStay(p)
		local job = self.job
		return job and job.k ~= "stand" and near(p, job.x, job.z, job.r + 1) or self:mayStand(p)
	end
	-- Did the game ask this player not to move at all? Then nobody throws anything, but the crowd still comes
	function Sim:mayStand(p)
		if self:mustStand(p) or (p.rest or 0) > self.t then
			return true
		end
		local shh, f = self.shh, self.fav
		if shh and self.t < shh.to and near(p, shh.x, shh.z, shh.r) then -- she is about to say it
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

	-- 1 on the first level, 0 when you know how it works
	function Sim:soft()
		return self.level > 0 and max(0, 1 - (self.level - 1) / api.data().HARD.learn) or 0
	end

	-- One tyre or a whole load of them. spots: { x, z }. A load hits you once, however many circles you stand in
	local function throw(self, p, spots, much, wide, all)
		local H = api.data().HARD
		for i, q in spots do -- only the first one speaks to the player
			self:show("camp", q[1], q[2], H.fall, wide, i == 1 and p.id or 0, all)
		end
		table.insert(self.later, { t = H.fall, by_ = "tyres", fn = function()
			for _, q in self.players do
				for _, o in spots do
					if near(q, o[1], o[2], wide) then
						self:hurtPlayer(q, 0, q.max * much)
						break
					end
				end
			end
		end })
	end
	local function whole(v)
		return floor(v * 10) / 10
	end

	-- Three seconds in one spot: a red circle under your feet, then a tyre. Every next one hits harder, until you walk again
	-- A few steps to and fro, or round and round in a small circle, is no way out: whoever stays in one part of the street
	-- gets a whole load of tyres on that part. Only going somewhere else helps
	function Sim:campStep(p, dt)
		local H = api.data().HARD
		local soft = self:soft()
		local stay = H.stay * (1 + 0.6 * soft)
		if p.wasX then -- which way is this one going? Zombies use it to cut you off
			local k = min(1, dt * 4)
			local vx, vz = (p.x - p.wasX) / dt, (p.z - p.wasZ) / dt
			if vx * vx + vz * vz < 3600 then -- not when something throws you across the street
				p.goX, p.goZ = (p.goX or 0) + (vx - (p.goX or 0)) * k, (p.goZ or 0) + (vz - (p.goZ or 0)) * k
			end
		end
		p.wasX, p.wasZ = p.x, p.z
		local stand = self.job and self.job.k == "stand" -- you have to be near it, but not on one side of it
		p.idle, p.linger = (p.idle or 0) + dt, (p.linger or 0) + dt
		if self.t <= 0 or p.down or not p.campX or not near(p, p.campX, p.campZ, H.spot) then
			p.campX, p.campZ, p.campT, p.idle = p.x, p.z, 0, 0
		elseif self:mayStand(p) then
			p.campT = 0
		else
			p.campT += dt
		end
		if self.t <= 0 or p.down or not p.areaX or not near(p, p.areaX, p.areaZ, stand and H.around or H.area) then
			p.areaX, p.areaZ, p.areaT, p.linger = p.x, p.z, 0, 0
		elseif self:mayStay(p) then
			p.areaT = min(p.areaT, stay - 2) -- when the job is done you still have two seconds to go
		else
			p.areaT += dt
		end
		p.campN = max(0, (p.campN or 0) - (p.campT < 1 and p.areaT < stay and dt / H.forget or 0))
		local n = floor(p.campN)
		local much = min(H.most, H.first + n * H.more) * (1 - (1 - H.one) * soft)
		if p.campT >= H.wait then
			p.campT = H.wait - H.again * (1 + 0.6 * soft)
			p.campN = min(9, n + 1.99) -- it takes a while before they forget about you
			throw(self, p, { { whole(p.x), whole(p.z) } }, much, H.wide)
		end
		if p.areaT >= stay then
			p.areaT = stay - H.again * (1 + 0.6 * soft)
			p.campN = min(9, n + 1.99)
			local list, turn, r = { { whole(p.x), whole(p.z) } }, self:rnd(0, 6.28), H.load * 1.6
			local m = min(H.loads, 3 + n) -- first a few, then so many that there is no gap left
			for i = 1, m do
				local a = turn + i / m * 6.283
				table.insert(list, { whole(p.x + math.sin(a) * r), whole(p.z + math.cos(a) * r) })
			end
			throw(self, p, list, much, H.load, true)
		end
	end

	-- Whoever hangs around in one part of the street for long meets a tougher crowd there, also where the game asks you to stay.
	-- In a team everybody has to do that
	function Sim:bored()
		local least = 1e9
		local H = api.data().HARD
		for _, p in self.players do
			least = p.down and least or min(least, max(p.idle or 0, (p.linger or 0) - H.extra))
		end
		return least > 1e8 and 1 or min(H.gang, 1 + max(0, least - H.long) * H.dull)
	end

	-- Every third zombie does not walk to where you are, but to where you will be
	function Sim:ahead(e, p, d)
		if e.id % 3 ~= 0 or d < 12 or not p.goX then
			return nil
		end
		local secs = min(api.data().HARD.lead, d / 22) * (1 - self:soft())
		return p.x + p.goX * secs, p.z + p.goZ * secs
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
