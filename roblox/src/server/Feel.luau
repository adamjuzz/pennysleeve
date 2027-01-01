-- What the big moments need to know from the rules: how long you have not been hurt, who hurt you, and how near you were.
-- It only watches. The one thing it gives is a few coins for a long row, with a fixed most for a run.
-- Several games run at once, so everything is kept in `self` or in the player `p`.
local Moments = require(game:GetService("ReplicatedStorage").Shared.Moments)
return function(Sim)
	local max, floor, ceil = math.max, math.floor, math.ceil
	local BACK = 10 -- what hurt you longer ago does not count as what got you

	-- `self.blame` is who is acting right now: a zombie, or a word. Whatever it throws or sets off later keeps it as `by_`
	local function acting(self, who, fn, ...)
		local was, n, m = self.blame, #self.later, #self.props
		self.blame = who
		fn(...)
		for i = n + 1, #self.later do
			self.later[i].by_ = self.later[i].by_ or who
		end
		for i = m + 1, #self.props do
			self.props[i].by_ = self.props[i].by_ or who
		end
		self.blame = was
	end
	local foeStep = Sim.foeStep
	function Sim:foeStep(e, dt)
		acting(self, e, foeStep, self, e, dt)
	end
	function Sim:run(l) -- something that was due now
		acting(self, l.by_, l.fn)
	end

	local function name(who)
		if type(who) ~= "table" then
			return who or "any"
		end
		return who.T.boss and "boss" or who.trait and "elite" or who.k
	end
	local hurtPlayer = Sim.hurtPlayer
	function Sim:hurtPlayer(p, ...)
		local hp, life = p.hp, p.life
		hurtPlayer(self, p, ...)
		if p.hp == hp and p.life == life then -- a bubble, or too soon after the last one
			return
		end
		p.row = 0
		local H = p.hits or {}
		p.hits = H
		table.insert(H, { t = self.t, k = name(self.blame), n = max(0, hp - p.hp) })
		if #H > 30 then
			table.remove(H, 1)
		end
	end
	function Sim:why(p) -- who took most of your health at the end
		if self.job and self.job.k == "stand" and self.job.hp <= 0 then
			return "stand"
		end
		local sum, best = {}, nil
		for _, h in p.hits or {} do
			if h.t > self.t - BACK then
				sum[h.k] = (sum[h.k] or 0) + h.n
				if not best or sum[h.k] > sum[best] then
					best = h.k
				end
			end
		end
		return best or "any"
	end
	function Sim:short() -- how near you were, in words. nil when there is nothing nice to say
		local L = self.L
		if self.won or L.goal == "night" or L.goal == "boss" and not self.boss then
			return nil
		end
		local u = self:progress()
		if L.goal == "boss" then
			return `The boss had {max(1, ceil(u * 100))}% left`
		elseif u < 0.2 then
			return nil
		elseif L.goal == "survive" or L.goal == "guard" then
			return `{max(1, ceil(L.need - self.t))} more seconds and you had it`
		elseif L.goal == "kills" then
			return `{max(1, floor(L.need * self:crowd()) - self.done)} more zombies and you had it`
		elseif L.goal == "push" then
			return `The van was {floor(u * 100)}% of the way there`
		end
		local left = max(1, L.need - self.done)
		if L.goal == "hunt" then
			return left == 1 and "One more elite and you had it" or `{left} more elites and you had it`
		end
		return left == 1 and "One more lantern and you had it" or `{left} more lanterns and you had it`
	end

	-- ---------- Rows ----------
	local kill = Sim.kill
	function Sim:kill(e, p)
		if p and not p.down then
			p.row = self.t < (p.rowT or 0) and (p.row or 0) + 1 or 1
			p.rowT, p.rowBest = self.t + Moments.GAP, max(p.rowBest or 0, p.row)
			local i = Moments.row(p.row)
			if i > (p.rowPaid or 0) then -- once in a run, however often you get there
				p.rowPaid = i
				p.coins += Moments.ROWS[i].coins
			end
		end
		kill(self, e, p)
	end
	function Sim:rowOf(p)
		return self.t < (p.rowT or 0) and p.row or 0
	end
end
