--!native
-- The rules of one run: zombies, weapons, grocery bags, bosses. No Roblox objects in here, only numbers,
-- so it is quick and can be tested without Studio. Main.server.luau feeds it player positions and sends the results.
local Data = nil -- set by Sim.init
local Sim = {}
Sim.__index = Sim

local TAU = math.pi * 2
local sin, cos, atan2, sqrt, abs, min, max, floor, clamp = math.sin, math.cos, math.atan2, math.sqrt, math.abs, math.min, math.max, math.floor, math.clamp
local CELL = 7
local ODD, LAST = {}, {} -- the newer zombies: what they do each tick, and what happens when they are beaten. See "Late arrivals"
local BORN = {} -- what happens when one of them turns up
local LIGHT = { r = 14, tough = 0.6, quick = 1.25 } -- what the light of a lamp post does for the others
local BLOCKS = {} -- of the street that is being played; everything that moves things sets it first

function Sim.init(data)
	Data = data
	return Sim
end

local function dist(ax, az, bx, bz)
	local dx, dz = ax - bx, az - bz
	return sqrt(dx * dx + dz * dz)
end

-- `solo` starts right away; `seed` makes a run repeatable for tests
-- base and day: only for the daily challenge. encore: what Extra.encore returns, or nil
function Sim.new(level, seed, base, day, encore)
	local self = setmetatable({}, Sim)
	self.level, self.L = level, Data.LEVELS[level]
	self.base = level
	self.tier = level -- how tough elites and crowds are; it grows during an endless night
	if self.L.goal == "daily" then -- as hard as the level you are on, with today's twists
		self.base = base or 5
		self.tier, self.daily = floor(self.base * 0.75), day or 0
		local like = Data.LEVELS[max(2, floor(self.base * 0.6))] -- easier than your own level: the twists make up for it, and there is no help after a loss
		self.L = { goal = "survive", need = Data.DAILY_SECS, alive = floor(like.alive * 0.9), hp = like.hp * 0.85, dmg = like.dmg * 0.85, grow = like.grow, rest = max(0.6, like.rest or 0), mix = table.clone(like.mix) }
	end
	if self.L.goal == "night" then
		self.L = table.clone(self.L)
		self.L.mix = table.clone(self.L.mix)
		self.minute, self.twist = 0, nil
	end
	if self.L.goal ~= "night" and not self.daily then
		self.L = table.clone(self.L) -- a rule may change the crowd
		self.L.mix = table.clone(self.L.mix)
	end
	self.rng = Random.new(seed or os.clock() * 1000)
	self.t, self.done, self.kills, self.streak, self.streakT = -2.5, 0, 0, 0, 0
	self.foes, self.props, self.players, self.warns, self.later, self.lures = {}, {}, {}, {}, {}, {}
	self.spawnT, self.eliteT, self.crateT, self.hordeT, self.vanT, self.nextId = 0, 14, 10, 40, 34, 0
	self.favT, self.fav, self.lastFav, self.pace = level == 1 and 1e9 or 20, nil, nil, 0 -- pace: zombies cleared lately
	self.fx, self.over, self.won, self.boss = {}, false, false, nil
	self.numbers = 0
	self.map = Data.map(self.daily and select(3, Data.daily(self.daily)) or level)
	self.surpriseT = level <= 2 and not self.daily and level ~= 0 and 1e9 or 24 -- the first two levels stay simple
	self.encore, self.twists = 0, {} -- twists: the ones that came by
	if encore then -- a level of long ago, but nothing is simple any more
		self.encore, self.L, self.tier, self.favT, self.surpriseT = encore.n, encore.L, encore.tier, 20, 24
	end
	return self
end

function Sim:rnd(a, b)
	return a + (b - a) * self.rng:NextNumber()
end
function Sim:id()
	self.nextId = self.nextId % 65000 + 1
	return self.nextId
end
-- Something for every client to show or play
local SMALL = { n = true, s = true, nail = true, beat = true, star = true, water = true, chain = true, suck = true } -- may be skipped when a lot goes on; warnings never are
function Sim:show(...)
	if #self.fx < (SMALL[(...)] and 90 or 400) then
		table.insert(self.fx, { ... })
	end
end

-- ---------- Players ----------
-- own: what talents and gear add up to, from Progress.power
function Sim:addPlayer(id, own, x, z)
	BLOCKS = self.map.blocks -- several games run on one server, each on its own street
	local best = 0
	for _, q in self.players do
		best = max(best, q.lvl + q.pending)
	end
	local p = {
		team = {}, id = id, move = own.move or "kick", album = {}, favs = 0, px = x or 0, pz = z or 0, since = max(0, self.t), own = own, x = x or 0, z = z or 0, hp = 1, max = 1, lvl = 1, xp = 0, pending = 0, gold = 0, coins = 0, kills = 0,
		inv = { [own.start or "nail"] = own.startLevel or 1 }, evo = {}, items = {}, cds = {}, fun = {}, bags = nil, bagWait = 0, safe = 2, hurt = 0, down = false, up = 0, life = own.life or 0, kickT = 0, out = {}, face = 0, walk = 0,
	}
	p.inv.nail = p.inv.nail or 1 -- a banana skin alone is not enough, so the small nail gun always comes along
	self:perkStart(p)
	p.pending = floor(best * 0.6) -- someone who joins late catches up
	self.players[id] = p
	self:stats(p)
	p.hp = p.max
	if own.buddy then
		self:own(p, "buddy", own.buddy, p.x - 3, p.z - 3, { b = own.buddy, lv = own.buddyLv, cd = 3, s = 1.4 })
	end
	self:goOnAs(p)
	for _, q in self.players do
		self:showGear(q)
	end
	for _, e in self.foes do -- a late player also sees who the elites are
		if e.trait then
			self:show("elite", e.id, Data.TRAITS[e.trait].name, Data.TRAITS[e.trait].color, e.bub ~= nil)
		end
	end
	return p
end

function Sim:removePlayer(id)
	self.players[id] = nil
	for i = #self.props, 1, -1 do
		if self.props[i].owner == id then
			self.props[i].gone = true
			table.remove(self.props, i)
		end
	end
end

function Sim:stats(p)
	local own = p.own
	local s = { atk = 1 + (own.atk or 0), haste = own.haste or 0, dur = 1 + (own.dur or 0), area = 1 + (own.area or 0), speed = 1 + (own.speed or 0), armor = own.armor or 0, regen = own.regen or 0, crit = 0.04 + (own.crit or 0), coin = 1 + (own.coin or 0) }
	for k, n in p.items do
		local I = Data.ITEMS[k]
		s[I.stat] += I.v * n
	end
	local took = min(40, p.took or 0)
	s.atk *= 1 + Data.HARD.bag * took + Data.HARD.soon * min(6, took)
	s.armor = min(s.armor, 0.7)
	local team = Data.teams(p.inv)
	for k, T in team do
		if not p.team[k] then
			table.insert(p.out, { "team", T.name, T.text })
		end
	end
	p.team = team
	if (p.sugar or 0) > 0 then -- Sugar rush
		s.speed, s.haste = s.speed + 0.25, s.haste + 1
	end
	local was = p.max
	p.max = 100 * (1 + (own.hp or 0))
	p.hp = min(p.max, p.hp + max(0, p.max - was))
	p.st = s
	return s
end

function Sim:alive()
	local n = 0
	for _, p in self.players do
		if not p.down then
			n += 1
		end
	end
	return n
end
@native
function Sim:nearestPlayer(x, z)
	local best, bd = nil, 1e9
	for _, p in self.players do
		if not p.down then
			local d = dist(x, z, p.x, p.z)
			if d < bd then
				best, bd = p, d
			end
		end
	end
	return best, bd
end

function Sim:hurtPlayer(p, dmg, share) -- share: this much health, whatever you wear, also right after another bump
	if p.down or p.hurt > 0 and not share or p.safe > 0 or self.over then
		return
	end
	if p.shell then -- the tortoise was ready for this one
		p.shell, p.hurt = nil, 0.6
		self:show("shell", floor(p.x * 10) / 10, floor(p.z * 10) / 10)
		return
	end
	if p.bubble then -- Soap bubble
		self:popBubble(p)
		return
	end
	p.hp -= share or min(p.max * Data.HARD.worst, dmg * self.L.dmg * (1 - p.st.armor)) -- nothing knocks you over in one go
	p.hurt = self.L.rest or 0.35
	self:count(p, "ouch", 1)
	table.insert(p.out, { "hurt" })
	p.sting = true
	if p.hp <= 0 then
		if p.life > 0 then
			p.life -= 1
			p.hp, p.safe = p.max * 0.5, 3
			self:blast(p.x, p.z, 16, 60, p, 60)
			self:show("ring", p.x, p.z, 16, "ffd23e")
			table.insert(p.out, { "say", "Second wind" })
			return
		end
		p.hp, p.down, p.up, p.bags = 0, true, 0, nil
		self:show("down", p.id)
	end
end

function Sim:revive(p) -- back on your feet with full health and some room
	BLOCKS = self.map.blocks
	p.down, p.hp, p.safe, p.up = false, p.max, 3, 0
	self:gridUp()
	self:blast(p.x, p.z, 18, 60, p, 70)
	self:show("ring", p.x, p.z, 18, "ffd23e")
	self:show("up", p.id)
end

-- ---------- Zombies ----------
function Sim:spawn(kind, x, z, opt)
	local T = Data.FOES[kind]
	local scale = (opt and opt.s) or (T.boss and 1 or self:rnd(0.94, 1.08))
	local hp = T.boss and (self.L.bossHp or T.hp) * self:crowd() or T.hp * self.L.hp * (self.L.tough or 1) * Data.hpScale(max(0, self.t), self.L) * self:bored() * ((opt and opt.hp) or 1)
	local e = { id = self:id(), kind = Data.KIND_ID[kind], k = kind, T = T, x = x, z = z, vx = 0, vz = 0, rot = self:rnd(0, TAU), hp = hp, max = hp, r = T.r * scale, s = scale, sp = T.sp * self:rnd(0.9, 1.1), rise = 0.7, bite = 0, nails = 0, dance = 0, skid = 0, elite = opt and opt.elite, act = 2, cool = {}, born = self.t }
	e.side = self:rnd(-1, 1) -- nobody walks in a straight line, so they come from everywhere
	if (self.twist == "tiny" or self.twist == "giant") and not T.boss and not e.elite then
		local big = self.twist == "giant"
		e.s *= big and 1.5 or 0.66
		e.r *= big and 1.45 or 0.75
		e.sp *= big and 0.82 or 1.08
		e.hp *= big and 2 or 0.68
		e.max, e.punch = e.hp, big and 1.3 or 0.65
	end
	table.insert(self.foes, e)
	if T.boss then
		e.T = table.clone(T)
		e.T.dmg *= Data.HARD.boss
	end
	if BORN[kind] and not (opt and opt.mate) then
		BORN[kind](self, e)
	end
	return e
end
-- An elite: bigger, tougher, and with a trick of its own
function Sim:elite(x, z)
	local k = self:pickKind()
	if not Data.CAN_LEAD[k] or self.tier <= 6 then
		k = "walker"
	end
	local hard = self.tier > 6
	local e = self:spawn(k, x, z, { hp = (hard and 270 or 120) * (self.L.goal == "hunt" and hard and 0.65 or 1) / Data.FOES[k].hp * self:crowd(), s = k == "brute" and 1.45 or 1.7, elite = true })
	local last = self.lastTrait
	repeat
		e.trait = Data.TRAIT_ORDER[self.rng:NextInteger(1, #Data.TRAIT_ORDER)]
	until e.trait ~= last
	self.lastTrait, e.trick = e.trait, 2.5
	if e.trait == "bubble" then
		e.bub = e.max * 0.3
	end
	local N = Data.TRAITS[e.trait]
	self:show("elite", e.id, N.name, N.color, e.bub ~= nil)
	self:show("say", `Elite: {N.name}`)
	return e
end

-- A spot away from every player, inside the street
function Sim:spot(near, far, ahead)
	local list = {}
	for _, p in self.players do
		if not p.down then
			table.insert(list, p)
		end
	end
	local p = list[self.rng:NextInteger(1, max(1, #list))] or { x = 0, z = 0 }
	local H = Data.HALF - 4
	for _ = 1, 12 do
		local a, d = self:rnd(0, TAU), self:rnd(near, far)
		if ahead and p.goX and p.goX ^ 2 + p.goZ ^ 2 > 60 then -- this one is where you are going
			a = atan2(p.goX, p.goZ) + self:rnd(-0.8, 0.8)
		end
		local x, z = p.x + sin(a) * d, p.z + cos(a) * d
		if abs(x) < H and abs(z) < H then
			local _, m = self:nearestPlayer(x, z)
			if m > near * 0.8 then
				return x, z
			end
		end
	end
	return clamp(-p.x, -H, H), clamp(-p.z, -H, H)
end

function Sim:pickKind()
	local sum = 0
	for _, w in self.L.mix do
		sum += w
	end
	local q = self.rng:NextNumber() * sum
	for k, w in self.L.mix do
		q -= w
		if q <= 0 then
			return k == "lamppost" and self:lamps() > 1 and "walker" or k
		end
	end
	return "walker"
end

@native
local function push(o, r) -- out of cars and trees, and back inside the street
	for _, b in BLOCKS do
		local dx, dz = o.x - b[1], o.z - b[2]
		local m2, want = dx * dx + dz * dz, b[3] + r
		if m2 < want * want then
			local m = sqrt(m2)
			if m < 0.01 then
				dx, m = 1, 1
			end
			o.x, o.z = b[1] + dx / m * want, b[2] + dz / m * want
		end
	end
	local H = Data.HALF - r
	o.x, o.z = clamp(o.x, -H, H), clamp(o.z, -H, H)
end

@native
function Sim:gridUp()
	local g = {}
	for _, e in self.foes do
		if not e.dead and not e.giant then -- a giant is wider than the squares: see within
			local key = floor(e.x / CELL) * 1000 + floor(e.z / CELL)
			local c = g[key]
			if c then
				table.insert(c, e)
			else
				g[key] = { e }
			end
		end
	end
	self.grid = g
end
-- Every living zombie touching a circle
@native
function Sim:within(x, z, r)
	local out, reach = {}, r + 3
	for cx = floor((x - reach) / CELL), floor((x + reach) / CELL) do
		for cz = floor((z - reach) / CELL), floor((z + reach) / CELL) do
			for _, e in self.grid[cx * 1000 + cz] or {} do
				local dx, dz, m = e.x - x, e.z - z, r + e.r
				if not e.dead and not e.under and dx * dx + dz * dz < m * m then
					table.insert(out, e)
				end
			end
		end
	end
	local g = self.boss
	if g and g.giant and not g.dead and dist(x, z, g.x, g.z) < r + g.r then
		table.insert(out, g)
	end
	return out
end
function Sim:nearestFoe(x, z, reach, skip)
	local best, bd = nil, reach
	for _, e in self.foes do
		if not e.dead and not e.under and e.rise <= 0 and not (skip and skip[e]) then
			local d = dist(x, z, e.x, e.z) - e.r
			if d < bd then
				best, bd = e, d
			end
		end
	end
	return best, bd
end

function Sim:shove(e, dx, dz, power, dmg)
	if e.T.boss then
		return
	end
	if e.T.heavy or e.elite then
		power *= 0.35
	end
	if self.twist == "ice" then
		power *= 1.8
	end
	local m = sqrt(dx * dx + dz * dz)
	if m < 0.01 then
		dx, dz, m = 1, 0, 1
	end
	e.vx, e.vz = dx / m * power, dz / m * power
	e.open = 1.6 -- a dustbin lid is no use while you tumble
	e.skid = dmg or 0 -- while it slides fast, it hurts whoever it bumps into
end

function Sim:hit(e, dmg, p)
	if e.dead or e.under then
		return
	end
	if e.bub then -- the bubble takes it
		e.bub -= dmg * (p and p.st.atk or 1)
		if e.bub <= 0 then
			e.bub, e.trick = nil, 8
			self:show("bubble", e.id, false)
		end
		return
	end
	local double = false
	if (e.ice or 0) > 0 or (e.dizzy or 0) > 0 then
		dmg *= 3
	elseif e.stuck and e.stuck > self.t then -- the toad cannot get its tongue back
		dmg *= 2
	end
	if e.soft then -- a shut bin takes little, an open one more than usual
		dmg *= e.soft
		if e.soft < 1 and (e.rang or -9) < self.t then
			e.rang = self.t + 0.5
			self:show("s", "clang", floor(e.x), floor(e.z))
		end
	end
	if e.giant then
		dmg = self:giantHit(e, dmg, p)
	end
	if e.lit and e.lit > self.t then -- in the light of a lamp post
		dmg *= LIGHT.tough
	end
	if p then
		dmg *= p.st.atk
		if self.rng:NextNumber() < p.st.crit then
			dmg *= 2
			double = true
		end
		if p.perk.tenth then
			dmg, double = self:tenth(e, dmg, p, double)
		end
	end
	e.hp -= dmg
	if e.fly and e.hp <= e.max * 0.5 and e.hp > 0 then
		self:unfly(e)
	end
	self.numbers += 1
	if self.numbers < 7 or double then
		self:show("n", floor(e.x * 10) / 10, floor(e.z * 10) / 10, max(1, floor(dmg + 0.5)), double)
	end
	if e.hp <= 0 then
		self:kill(e, p)
	end
end

function Sim:kill(e, p)
	e.dead = true
	self.kills += 1
	self.streak += 1
	self.streakT = 2.6
	self.pace += 1
	if self.fav and (self.fav.k == "clear" or self.fav.e == e) then
		self.fav.done += 1
	end
	if p then
		p.kills += 1
		self:perkKill(e, p)
	end
	for _, q in self.players do -- the album counts what the whole team clears
		if not q.quit and not e.bit then
			q.album[e.k] = (q.album[e.k] or 0) + 1
			if e.trait then
				q.album["elite_" .. e.trait] = (q.album["elite_" .. e.trait] or 0) + 1
			end
		end
	end
	self:show("pop", e.id)
	local thanks = e.T.xp * Data.THANKS * (1 + min(0.4, self.streak / 250)) / self:crowd() * (self.twist == "rush" and 1.4 or 1)
	for _, q in self.players do
		q.xp += thanks
	end
	if e.k == "trench" and #self.foes < 130 then -- it was two of them all along
		self:show("split", floor(e.x), floor(e.z))
		for g = -1, 1, 2 do
			local o = { x = e.x + g * 1.6, z = e.z }
			push(o, 1.5)
			self:spawn("runner", o.x, o.z, { s = 0.74, hp = 0.6 }).rise = 0.5
		end
	end
	if LAST[e.k] then
		LAST[e.k](self, e, p)
	end
	if e.trait == "split" then
		self:show("split", floor(e.x), floor(e.z))
		for i = 1, 4 do
			local o = { x = e.x + sin(i * 1.57) * 3, z = e.z + cos(i * 1.57) * 3 }
			push(o, 1.5)
			self:spawn(e.k, o.x, o.z, { s = 0.85, hp = 1.5 }).rise = 0.5
		end
	end
	if e.k == "bomber" then
		self:explode(e.x, e.z, 8, 26 * self.L.hp, p)
	end
	if self.L.goal == "kills" then
		self.done += 1
	end
	if e.elite then
		if self.L.goal == "hunt" then
			self.done += 1
		end
		self:drop("toolbox", e.x, e.z)
	elseif self.rng:NextNumber() < ((self.twist == "pay" or (self.riskT or 0) > 0) and 0.14 or 0.03) then
		self:drop("coin", e.x, e.z)
	end
	if e == self.pal or e == self.boss and self.pal then -- one of the two is beaten
		self.boss, self.pal = e == self.pal and self.boss or self.pal, nil
		self:show("boom", e.x, e.z, 18)
		self:show("say", `{e.T.boss} is beaten. One to go`)
		self:drop("toolbox", e.x, e.z)
		self:drop("meal", e.x, e.z + 4)
	elseif e == self.boss then
		self.boss = nil
		self:show("boom", e.x, e.z, 18)
		if self.L.goal == "night" then -- the night goes on
			self:show("say", `{e.T.boss} is beaten`)
			self:drop("toolbox", e.x - 4, e.z)
			self:drop("toolbox", e.x + 4, e.z)
			self:drop("meal", e.x, e.z + 4)
		else
			self:finish(true)
		end
	end
end

-- A bang that hurts zombies (and players, if `hot`)
function Sim:explode(x, z, r, dmg, p, hot)
	self:show("boom", floor(x * 10) / 10, floor(z * 10) / 10, r)
	self:blast(x, z, r, dmg, p, 40)
	if hot then
		for _, q in self.players do
			if dist(x, z, q.x, q.z) < r then
				self:hurtPlayer(q, hot)
			end
		end
	end
end
function Sim:blast(x, z, r, dmg, p, power)
	for _, e in self:within(x, z, r) do
		if power then
			self:shove(e, e.x - x, e.z - z, power, 0)
		end
		self:hit(e, dmg, p)
	end
end

function Sim:drop(k, x, z)
	local o = { id = self:id(), kind = Data.KIND_ID[k], k = k, x = x, z = z, rot = self:rnd(0, TAU), s = 1, loot = true, t = 0 }
	push(o, 2)
	table.insert(self.props, o)
	return o
end

-- ---------- Grocery bags ----------
-- Clearing zombies makes the neighbours thankful. When they are thankful enough they parachute three bags into the
-- street. You can see what is in each one, and you run to the one you want.
function Sim:options(p, inv, items)
	local out, nw, ni = {}, 0, 0
	for _ in inv do
		nw += 1
	end
	for _ in items do
		ni += 1
	end
	for k, W in Data.WEAPONS do
		local have = inv[k]
		if have then
			if have < 5 then
				table.insert(out, { type = "weapon", k = k, w = W.weight * (2 + have * 1.3) })
			end
		elseif nw < Data.SLOTS and Data.weaponOpen(k, p.own.level) then
			table.insert(out, { type = "weapon", k = k, w = W.weight * (W.at and p.own.level == W.at and 4 or 1.3) }) -- just opened: you get to try it
		end
	end
	for k in Data.ITEMS do
		local have = items[k]
		if have then
			if have < 5 then
				table.insert(out, { type = "item", k = k, w = 0.8 + have * 0.12 })
			end
		elseif ni < Data.SLOTS then
			table.insert(out, { type = "item", k = k, w = 0.8 })
		end
	end
	return out
end
function Sim:ready(p) -- weapons that can take their final form
	local out = {}
	for k, n in p.inv do
		if n >= 5 and not p.evo[k] then
			table.insert(out, k)
		end
	end
	table.sort(out)
	return out
end

function Sim:draw(list, used)
	local sum = 0
	for _, o in list do
		if not (used and used[o.k]) then
			sum += o.w
		end
	end
	if sum <= 0 then
		return nil
	end
	local q = self.rng:NextNumber() * sum
	local last
	for _, o in list do
		if not (used and used[o.k]) then
			last = o
			q -= o.w
			if q <= 0 then
				return o
			end
		end
	end
	return last
end

function Sim:pack(p, n, lead, used)
	local inv, items, out = table.clone(p.inv), table.clone(p.items), {}
	for i = 1, n do
		if i == 1 and lead then
			table.insert(out, lead)
			continue
		end
		local all = self:options(p, inv, items)
		local o = (i == 1 and self:draw(all, used)) or self:draw(all)
		if not o then
			table.insert(out, { type = i % 2 == 1 and "heal" or "cash", k = i % 2 == 1 and "meal" or "coin", n = 1, to = 1 })
			continue
		end
		local have = o.type == "weapon" and inv or items
		have[o.k] = (have[o.k] or 0) + 1
		used[o.k] = true
		local same
		for _, a in out do
			if a.k == o.k and a.type == o.type then
				same = a
			end
		end
		if same then
			same.to += 1
			same.n += 1
		else
			table.insert(out, { type = o.type, k = o.k, to = have[o.k], n = 1 })
		end
	end
	return out
end

function Sim:sendBags(p, n, gold)
	local ready, used, list = self:ready(p), {}, {}
	local k = ready[1]
	local more = p.perk.door and self:doorstep(p) -- one more thing in every bag
	for i = 1, p.perk.four and 4 or 3 do
		local lead = k and i <= 2 and { type = "evo", k = k, path = i, n = 1, to = 1 } or nil
		local big = self.rng:NextNumber() < 0.08 + (p.own.roll or 0) * 0.07 or more
		table.insert(list, { items = self:pack(p, n + (big and 1 or 0), lead, used), big = big, got = 0, land = 1 + i * 0.12, x = 0, z = 0 })
	end
	self:wildBags(p, list, k)
	p.bags = { list = list, gold = gold, form = k }
	self:placeBags(p)
end
function Sim:placeBags(p)
	local a0, edge = self:rnd(0, TAU), Data.HALF - 4
	for i, b in p.bags.list do
		local a, near = a0 + i / #p.bags.list * TAU, p.perk.door and 0.66 or 1
		b.x, b.z, b.got, b.land = p.x + sin(a) * 17 * near, p.z + cos(a) * 14 * near, 0, 1 + i * 0.12
		if abs(b.x) > edge then -- the street ends here, so on your other side: a bag never lands on your head
			b.x = 2 * p.x - b.x
		end
		if abs(b.z) > edge then
			b.z = 2 * p.z - b.z
		end
		for _ = 1, 3 do
			push(b, 3)
		end
	end
	self:tellBags(p)
end
function Sim:tellBags(p)
	local B, list = p.bags, {}
	if B then
		for _, b in B.list do
			table.insert(list, { x = b.x, z = b.z, land = b.land, big = b.big, items = b.items })
		end
	end
	table.insert(p.out, { "bags", list, B and B.gold or false, B and B.form and Data.WEAPONS[B.form].name or nil })
end
local function bagSize(p)
	return p.lvl < 3 and 1 or p.lvl < 14 and 2 or 3
end

function Sim:give(p, o)
	p.took = (p.took or 0) + o.n
	if o.type == "evo" then
		if p.inv[o.k] and p.inv[o.k] >= 5 and not p.evo[o.k] then
			p.evo[o.k] = o.path
		end
	elseif o.type == "weapon" then
		p.inv[o.k] = min(5, (p.inv[o.k] or 0) + o.n)
	elseif o.type == "item" then
		p.items[o.k] = min(5, (p.items[o.k] or 0) + o.n)
	elseif o.type == "wild" then
		self:wild(p, o.k)
	elseif o.type == "heal" then
		p.hp = min(p.max, p.hp + p.max * 0.4)
	else
		p.coins += 20 * p.st.coin
	end
	self:stats(p)
	self:showGear(p)
end
function Sim:showGear(p) -- everyone sees what you carry
	local list = {}
	for k in p.inv do
		table.insert(list, k)
	end
	self:show("gear", p.id, list)
end

function Sim:bagStep(p, dt)
	while p.xp >= Data.xpFor(p.lvl) do
		p.xp -= Data.xpFor(p.lvl)
		p.lvl += 1
		p.pending += 1
	end
	if p.down then
		return
	end
	local B = p.bags
	if not B then
		p.bagWait -= dt
		if p.bagWait > 0 then
			return
		end
		local n = bagSize(p)
		if p.gold > 0 then
			p.gold -= 1
			self:sendBags(p, 2, true)
		elseif p.pending >= n then
			local q = min(4, p.pending)
			p.pending -= q
			self:sendBags(p, q, false)
		end
		return
	end
	local far = true
	for i, b in B.list do
		b.land -= dt
		local m = dist(b.x, b.z, p.x, p.z)
		if m < 48 then
			far = false
		end
		b.got = clamp(b.got + ((b.land <= 0 and m < 4) and dt or -dt * 2), 0, Data.HOLD)
		if b.got >= Data.HOLD then
			for _, o in b.items do
				self:give(p, o)
			end
			table.insert(p.out, { "took", i, b.items })
			self:count(p, "bags", 1)
			p.bags, p.bagWait, p.safe = nil, 0.9, max(p.safe, 0.8)
			if p.perk.sugar then
				self:sugar(p, 5)
			end
			return
		end
	end
	if far then -- left behind: they try again where you are now
		self:placeBags(p)
	end
end

-- ---------- Weapons ----------
-- The numbers for a weapon at its current level or final form
function Sim:weapon(p, k)
	local W, lv, path = Data.WEAPONS[k], p.inv[k], p.evo[k]
	local E, out = path and W.evo[path], {}
	for _, q in { "dmg", "n", "cd", "r", "pierce", "jump" } do
		local v = E and E[q]
		if v == nil and W[q] then
			v = W[q][lv]
		end
		out[q] = v
	end
	if out.r then
		out.r *= p.st.area
	end
	out.path = path or 0
	return out
end

function Sim:nailShot(p, x, z, a, dmg, pierce, w, from)
	table.insert(self.props, { k = "nail", hidden = true, owner = p.id, x = x, z = z, dx = sin(a), dz = cos(a), t = 0.55, dmg = dmg, pierce = pierce, w = w, hits = from and { [from] = true } or {}, burst = from ~= nil })
	self:show("nail", floor(x * 10) / 10, floor(z * 10) / 10, floor(a * 100) / 100, from == nil and p.id or nil)
end

function Sim:owned(p, k)
	local out = {}
	for _, o in self.scan or self.props do
		if o.k == k and o.owner == p.id then
			table.insert(out, o)
		end
	end
	return out
end
function Sim:own(p, k, look, x, z, extra)
	local o = { id = self:id(), kind = Data.KIND_ID[look], k = k, owner = p.id, x = x, z = z, rot = 0, s = 1, t = 0 }
	for q, v in extra or {} do
		o[q] = v
	end
	table.insert(self.props, o)
	return o
end

local FIRE = {}
function FIRE.nail(self, p, w)
	local e = self:nearestFoe(p.x, p.z, 46)
	if not e then
		return false
	end
	local a = atan2(e.x - p.x, e.z - p.z)
	p.face = a
	for i = 1, w.n do
		self:nailShot(p, p.x, p.z, a + (i - (w.n + 1) / 2) * 0.13, w.dmg, w.pierce, w)
	end
	return true
end
function FIRE.boom(self, p, w)
	for i = 1, w.n do
		local e = self:nearestFoe(p.x, p.z, 34)
		local a, d = self:rnd(0, TAU), w.n > 1 and 10 or 0
		local x, z = (e and i == 1) and (e.x + p.x) / 2 or p.x + sin(a) * d, (e and i == 1) and (e.z + p.z) / 2 or p.z + cos(a) * d
		self:own(p, "boom", "boombox", x, z, { life = 4.2 * p.st.dur, beat = 0.3, w = w, rot = a })
	end
	return true
end
function Sim:peel(p, w, x, z, life)
	return self:own(p, "mine", "banana", x, z, { life = life, w = w, rot = self:rnd(0, TAU), arm = 0.25 })
end
function FIRE.mine(self, p, w)
	local mine = {}
	for _, o in self:owned(p, "mine") do -- the ones from a team-up come on top
		if not o.extra then
			table.insert(mine, o)
		end
	end
	for i = 1, w.n do
		local a, d = self:rnd(0, TAU), w.n > 1 and self:rnd(2, 7) or 0
		self:peel(p, w, p.x + sin(a) * d, p.z + cos(a) * d, 12 * p.st.dur)
		if #mine + i > 14 then -- the oldest one goes
			mine[i].life = 0
		end
	end
	return true
end
function FIRE.bowl(self, p, w)
	local e = self:nearestFoe(p.x, p.z, 50)
	if not e then
		return false
	end
	local a = atan2(e.x - p.x, e.z - p.z)
	for i = 1, w.n do
		local q = w.path == 2 and a + i / w.n * TAU or a + (i - (w.n + 1) / 2) * 0.35
		local big = w.path == 1 and 2.4 or 1
		self:own(p, "bowl", "ball", p.x, p.z, { dx = sin(q), dz = cos(q), rot = q, life = 2.1, w = w, s = big * p.st.area, hits = {} })
	end
	self:show("s", "roll", p.x, p.z)
	return true
end

function FIRE.rocket(self, p, w)
	local list = {}
	for _, e in self.foes do
		if not e.dead and not e.under and e.rise <= 0 and dist(e.x, e.z, p.x, p.z) < 44 then
			table.insert(list, e)
		end
	end
	if #list == 0 then
		return false
	end
	for i = 1, w.n do
		local best, most = nil, -1
		for _ = 1, w.n > 4 and 1 or 5 do -- the thickest of a few places
			local e = list[self.rng:NextInteger(1, #list)]
			local c = #self:within(e.x, e.z, w.r) + (e.T.boss and 12 or 0)
			if c > most then
				best, most = e, c
			end
		end
		local x, z = best.x + self:rnd(-1, 1) * (i - 1), best.z + self:rnd(-1, 1) * (i - 1)
		self:own(p, "rocket", "rocket", p.x, p.z, { x0 = p.x, z0 = p.z, x1 = x, z1 = z, rot = atan2(x - p.x, z - p.z), fly = 0.75, wait = (i - 1) * 0.12, w = w, a = 0, s = w.path == 1 and 1.1 or w.path == 2 and 2.6 or 1 })
	end
	self:show("s", "launch", p.x, p.z)
	return true
end

-- A line of water: pushes everyone in it away and leaves them wet
function Sim:spray(p, x, z, a, w)
	local sx, cz, wide = sin(a), cos(a), w.path == 2 and 2.4 or 1.7
	self:show("water", floor(x * 10) / 10, floor(z * 10) / 10, floor(a * 100) / 100, floor(w.r), wide)
	for _, e in self:within(x + sx * w.r / 2, z + cz * w.r / 2, w.r / 2 + 1) do
		local dx, dz = e.x - x, e.z - z
		if dx * sx + dz * cz > -1 and abs(dx * cz - dz * sx) < wide + e.r then
			e.wet = 3
			local power = w.path == 2 and 24 or 13
			if abs(e.vx) + abs(e.vz) < power then
				self:shove(e, sx, cz, power, w.dmg * 0.4)
			end
			self:hit(e, w.dmg, p)
		end
	end
end
function FIRE.hose(self, p, w)
	local e = self:nearestFoe(p.x, p.z, min(w.r, 34))
	if not e then
		return false
	end
	local a = w.path == 1 and self.t * 1.3 or atan2(e.x - p.x, e.z - p.z)
	for i = 1, w.n do
		self:spray(p, p.x, p.z, a + (i - 1) / w.n * TAU, w)
	end
	self:show("s", "spray", p.x, p.z)
	return true
end
-- Up in the air and down again somewhere else. f: { p, dmg, r, left = more bounces after this one, wet }
function Sim:fling(e, x, z, f)
	if e.T.boss or e.dead or e.rise > 0 or e.air then
		return
	end
	local o = { x = x, z = z }
	push(o, 1.5)
	e.air, e.tox, e.toz, e.flung, e.vx, e.vz, e.skid = 0.8, o.x, o.z, f, 0, 0, 0
	self:show("act", e.id, "leap", 0.8)
end
function Sim:land(e, f)
	self:show("hop", floor(e.x), floor(e.z), f.r)
	for _, q in self:within(e.x, e.z, f.r) do
		if f.wet then
			q.wet = 3
		end
		self:hit(q, f.dmg, f.p)
	end
	if f.left > 0 and not e.dead then
		local a = self:rnd(0, TAU)
		self:fling(e, e.x + sin(a) * 8, e.z + cos(a) * 8, { p = f.p, dmg = f.dmg, r = f.r, left = f.left - 1, wet = f.wet })
	end
end
function Sim:bounce(p, w) -- what a landing from the trampoline does
	local wet = p.team.park ~= nil
	return { p = p, dmg = w.dmg * (wet and 1.3 or 1), r = w.r * (wet and 1.35 or 1), left = w.path == 2 and 2 or 0, wet = wet }
end
function FIRE.tramp(self, p, w)
	local used = {}
	for i = 1, w.n do
		local e = self:nearestFoe(p.x, p.z, 34, used)
		if not e then
			return i > 1
		end
		for _, q in self:within(e.x, e.z, 7) do
			used[q] = true
		end
		used[e] = true
		local o = { x = p.x + (e.x - p.x) * 0.75, z = p.z + (e.z - p.z) * 0.75 }
		push(o, 2.5)
		self:own(p, "tramp", "tramp", o.x, o.z, { life = 6 * p.st.dur, w = w, a = 0, rot = self:rnd(0, TAU), s = w.path == 1 and 2.5 or w.path == 2 and 0.9 or 1, arm = 0.35 })
	end
	self:show("s", "slip", p.x, p.z)
	return true
end
-- Lightning from one zombie to the next
function Sim:chain(p, x, z, e, dmg, jump)
	local pts, used = { floor(x), floor(z) }, {} -- where it starts, then every zombie
	for _ = 1, jump do
		used[e] = true
		table.insert(pts, floor(e.x))
		table.insert(pts, floor(e.z))
		local ex, ez = e.x, e.z
		self:hit(e, dmg * (p.team.wires and e.wet and 2 or 1), p)
		e = self:nearestFoe(ex, ez, 12, used)
		if not e then
			break
		end
	end
	self:show("chain", pts)
end
function Sim:thick(p, r, reach, used) -- somebody in the middle of a crowd: the best of a few
	local list, best, most = {}, nil, -1
	for _, e in self.foes do
		if not e.dead and not e.under and e.rise <= 0 and not used[e] and dist(e.x, e.z, p.x, p.z) < reach then
			table.insert(list, e)
		end
	end
	for _ = 1, min(7, #list) do
		local e = list[self.rng:NextInteger(1, #list)]
		local c = #self:within(e.x, e.z, r)
		if c > most then
			best, most = e, c
		end
	end
	return best
end
function FIRE.vacuum(self, p, w)
	local used = {}
	for i = 1, w.n do
		local e = self:thick(p, w.r, 27, used)
		if not e then
			return i > 1
		end
		for _, q in self:within(e.x, e.z, w.r * 0.8) do
			used[q] = true
		end
		used[e] = true
		local o = { x = e.x, z = e.z }
		push(o, 2)
		local life = 3.4 * p.st.dur
		self:own(p, "vacuum", "vacuum", o.x, o.z, { life = life, full = life, w = w, tick = 0.3, a = 0, spark = 0.4, rot = atan2(e.x - p.x, e.z - p.z), s = w.path == 1 and 1.9 or w.path == 2 and 0.8 or 1 })
	end
	self:show("s", "suck", p.x, p.z)
	return true
end

local MOVE = {}
local ALWAYS = { saw = "mower", bird = "pigeon", dog = "dog", kite = "kite" }
function Sim:weapons(p, dt)
	if p.down then
		return
	end
	for k in p.inv do
		local w = self:weapon(p, k)
		if FIRE[k] then
			p.cds[k] = (p.cds[k] or 0.5) - dt
			if p.cds[k] <= 0 then
				p.cds[k] = FIRE[k](self, p, w) and w.cd / (1 + p.st.haste) or 0.1
			end
		else -- mowers, birds and dogs are always out; keep the right number of them
			local have = self:owned(p, k)
			for _ = #have + 1, w.n do
				local a = self:rnd(0, TAU)
				self:own(p, k, ALWAYS[k], p.x + sin(a) * 5, p.z + cos(a) * 5, { cd = 0 })
			end
			for i, o in have do
				o.w, o.i = w, i
				if k == "saw" then
					o.kind = Data.KIND_ID[w.path == 2 and "robot" or "mower"]
					o.s = w.r / 3.2 * (w.path == 2 and 0.9 or 1)
				elseif k == "dog" then
					o.s = w.path == 1 and 2.4 or w.path == 2 and 0.7 or 1
				elseif k == "kite" then
					o.s = w.path == 1 and 1.35 or w.path == 2 and 0.8 or 1
				else
					o.kind = Data.KIND_ID[w.path == 1 and "gull" or "pigeon"]
				end
				if i > w.n then
					o.life = 0
				end
			end
		end
	end
end

function MOVE.nail(self, o, dt, p)
	for _ = 1, 2 do -- two half steps, so fast nails do not jump over anyone
		o.x += o.dx * 88 * dt / 2
		o.z += o.dz * 88 * dt / 2
		for _, e in self:within(o.x, o.z, 0.9) do
			if not o.hits[e] and e.rise < 0.4 then
				o.hits[e] = true
				o.pierce -= 1
				if not o.burst then
					e.nails += 1
				end
				if e.k == "lid" and (e.open or 0) <= 0 and e.dance <= 0 and o.dx * sin(e.rot) + o.dz * cos(e.rot) < -0.45 then -- clang
					self:show("s", "clang", floor(e.x), floor(e.z))
					self:hit(e, o.dmg * 0.2, p)
					return true
				end
				self:hit(e, o.dmg * (p.team.beat and e.dance > 0 and 1.7 or 1), p)
				if e.nails >= 4 then
					e.nails = 0
					local n = o.w.path == 2 and 14 or 6
					for i = 1, n do
						self:nailShot(p, e.x, e.z, i / n * TAU, o.dmg * 0.6, 1, o.w, e)
					end
				end
				if o.pierce <= 0 then
					return true
				end
			end
		end
	end
	o.t -= dt
	return o.t <= 0
end
function MOVE.saw(self, o, dt, p)
	local w = o.w
	if not w then
		return
	end
	if p.team.salad and self.t > (o.peelT or 0) then
		o.peelT = self.t + 2.4
		self:peel(p, self:weapon(p, "mine"), o.x, o.z, 7).extra = true
	end
	local sp = 30 * (1 + p.st.haste * 0.5)
	if w.path == 2 then
		local e = o.aim
		if not e or e.dead or dist(e.x, e.z, p.x, p.z) > 46 then
			local taken = {}
			for _, q in self:owned(p, "saw") do
				if q.aim then
					taken[q.aim] = true
				end
			end
			e = self:nearestFoe(o.x, o.z, 50, taken)
			o.aim = e
		end
		local tx, tz = e and e.x or p.x + sin(self.t + o.i) * 8, e and e.z or p.z + cos(self.t + o.i) * 8
		local want = atan2(tx - o.x, tz - o.z)
		local turn = (want - o.rot + math.pi) % TAU - math.pi
		o.rot += clamp(turn, -7 * dt, 7 * dt)
		o.x += sin(o.rot) * sp * 0.9 * dt
		o.z += cos(o.rot) * sp * 0.9 * dt
	else
		-- circles its owner, moving in and out so no gap stays safe
		local far = 12.5 + sin(self.t * 0.7 + o.i * 2.1) * 5.5
		o.th = (o.th or 0) + sp / far * dt
		local a = o.th + o.i / w.n * TAU
		local tx, tz = p.x + sin(a) * far, p.z + cos(a) * far
		local dx, dz = tx - o.x, tz - o.z
		local m = sqrt(dx * dx + dz * dz)
		local go = min(m, (sp + 40) * dt)
		if m > 0.01 then
			o.x += dx / m * go
			o.z += dz / m * go
		end
		o.rot = a + math.pi / 2
	end
	o.x, o.z = clamp(o.x, -Data.HALF, Data.HALF), clamp(o.z, -Data.HALF, Data.HALF)
	for _, e in self:within(o.x, o.z, w.r * 0.9) do
		if (e.cool[o.id] or -9) < self.t then
			e.cool[o.id] = self.t + 0.4
			if w.path == 1 then
				self:shove(e, e.x - o.x, e.z - o.z, 60, w.dmg * 0.3)
			end
			self:hit(e, w.dmg, p)
		end
	end
end
function MOVE.boom(self, o, dt, p)
	o.life -= dt
	o.beat -= dt
	if o.beat <= 0 then
		o.beat = 0.5
		self:show("beat", floor(o.x), floor(o.z), o.w.r)
		local last = o.life <= 0.5 and o.w.path == 2
		for _, e in self:within(o.x, o.z, o.w.r) do
			if not e.T.boss then
				e.dance = 0.7
			end
			if last then
				self:shove(e, e.x - o.x, e.z - o.z, 85, o.w.dmg)
			end
			self:hit(e, o.w.dmg * (last and 3 or 1), p)
		end
	end
	return o.life <= 0
end
function MOVE.mine(self, o, dt, p)
	o.life -= dt
	o.arm -= dt
	if o.arm <= 0 then
		local got = self:within(o.x, o.z, 1.6)
		if #got > 0 then
			for i = 1, min(#got, o.w.path == 1 and 4 or 2) do
				local e = got[i]
				self:shove(e, sin(e.rot), cos(e.rot), 62, o.w.dmg * 0.6)
				self:hit(e, o.w.dmg, p)
				self:count(p, "slip", 1)
			end
			if o.w.path == 2 then
				self:show("splat", o.x, o.z, o.w.r)
				self:blast(o.x, o.z, o.w.r, o.w.dmg * 0.7, p, 20)
			end
			self:show("s", "slip", o.x, o.z)
			return true
		end
	end
	return o.life <= 0
end
function MOVE.bowl(self, o, dt, p)
	o.life -= dt
	if p.team.back and not o.turned and (o.life < 1.3 or abs(o.x) > Data.HALF - 3 or abs(o.z) > Data.HALF - 3) then -- a bit bigger, and at somebody
		local e = self:nearestFoe(p.x, p.z, 40) or p
		local a = atan2(e.x - o.x, e.z - o.z)
		o.turned, o.life, o.hits, o.s = true, 1.8, {}, o.s * 1.35
		o.dx, o.dz, o.rot = sin(a), cos(a), a
	end
	if p.team.lane and self.t > (o.peelT or 0) then
		o.peelT = self.t + 0.42
		self:peel(p, self:weapon(p, "mine"), o.x, o.z, 5).extra = true
	end
	for _ = 1, 2 do
		o.x += o.dx * 46 * dt / 2
		o.z += o.dz * 46 * dt / 2
		for _, e in self:within(o.x, o.z, 1.9 * o.s) do
			if not o.hits[e] then
				o.hits[e] = true
				self:count(p, "bowl", 1)
				self:shove(e, o.dx * 1.4 + (e.x - o.x) * 0.25, o.dz * 1.4 + (e.z - o.z) * 0.25, 70, o.w.dmg * 0.5)
				self:hit(e, o.w.dmg, p)
			end
		end
	end
	return o.life <= 0 or abs(o.x) > Data.HALF or abs(o.z) > Data.HALF
end
function MOVE.bird(self, o, dt, p)
	local w, e = o.w, o.aim
	if not w then
		return
	end
	if not e or e.dead or dist(e.x, e.z, p.x, p.z) > 44 then
		local taken = {}
		for _, q in self:owned(p, "bird") do
			if q.aim then
				taken[q.aim] = true
			end
		end
		e = self:nearestFoe(p.x, p.z, 40, taken) or self:nearestFoe(p.x, p.z, 40)
		o.aim = e
	end
	local a = self.t * 1.6 + (o.i or 1) * 1.3
	local tx, tz = e and e.x or p.x + sin(a) * 6, e and e.z or p.z + cos(a) * 6
	local dx, dz = tx - o.x, tz - o.z
	local m = sqrt(dx * dx + dz * dz)
	local go = min(m, 58 * dt)
	if m > 0.05 then
		o.x += dx / m * go
		o.z += dz / m * go
		if m > 1 then
			o.rot = atan2(dx, dz)
		end
	end
	o.a = (e and m < 2) and 1 or 0 -- 1: sitting on a zombie
	o.cd -= dt
	if e and m < 2.5 and o.cd <= 0 then
		o.cd = w.cd / (1 + p.st.haste) / (p.team.friends and 1.35 or 1)
		if p.team.disco and not e.T.boss then
			e.dance = max(e.dance, 0.5)
		end
		self:hit(e, w.dmg, p)
	end
end

function MOVE.tramp(self, o, dt, p)
	o.life -= dt
	o.arm -= dt
	if o.arm > 0 then
		return
	end
	for _, e in self:within(o.x, o.z, 2.3 * o.s) do
		if not e.air and e.rise <= 0 and (e.cool[o.id] or -9) < self.t then
			e.cool[o.id] = self.t + 1.5
			o.a = (o.a + 1) % 200
			self:show("s", "boing", floor(o.x), floor(o.z))
			if e.T.boss then
				self:hit(e, o.w.dmg, p)
				continue
			end
			-- away from you, onto somebody if there is anybody
			local a, far = atan2(e.x - p.x, e.z - p.z) + self:rnd(-0.6, 0.6), self:rnd(8, 13)
			local x, z = e.x + sin(a) * far, e.z + cos(a) * far
			local q = self:nearestFoe(x, z, 9, { [e] = true })
			if q then
				x, z = q.x, q.z
			end
			self:fling(e, x, z, self:bounce(p, o.w))
		end
	end
	return o.life <= 0
end
function MOVE.kite(self, o, dt, p)
	local w = o.w
	if not w then
		return
	end
	local a = self.t * 0.7 + (o.i or 1) / w.n * TAU
	local far = 7 + sin(self.t * 0.9 + (o.i or 1)) * 2.5
	local dx, dz = p.x + sin(a) * far - o.x, p.z + cos(a) * far - o.z
	local u = min(1, dt * 3)
	o.x += dx * u
	o.z += dz * u
	o.rot = a + math.pi / 2
	o.cd -= dt
	if o.cd <= 0 then
		local e = self:nearestFoe(o.x, o.z, 32)
		if e then
			o.cd = w.cd / (1 + p.st.haste)
			self:chain(p, o.x, o.z, e, w.dmg, w.jump)
		else
			o.cd = 0.15
		end
	end
end
function MOVE.vacuum(self, o, dt, p)
	local w = o.w
	o.life -= dt
	o.tick -= dt
	o.a = floor(clamp(1 - o.life / o.full, 0, 1) * 100)
	if w.path == 2 then
		local e = self:nearestFoe(o.x, o.z, 40)
		if e then
			local turn = (atan2(e.x - o.x, e.z - o.z) - o.rot + math.pi) % TAU - math.pi
			o.rot += clamp(turn, -5 * dt, 5 * dt)
			o.x = clamp(o.x + sin(o.rot) * 11 * dt, -Data.HALF, Data.HALF)
			o.z = clamp(o.z + cos(o.rot) * 11 * dt, -Data.HALF, Data.HALF)
		end
	else
		o.rot += dt * 1.6
	end
	local hurts = o.tick <= 0
	if hurts then
		o.tick = 0.35
		self:show("suck", floor(o.x), floor(o.z), floor(w.r))
	end
	for _, e in self:within(o.x, o.z, w.r) do
		if not e.T.boss and not e.air and e.rise <= 0 then
			local dx, dz = o.x - e.x, o.z - e.z
			local m = sqrt(dx * dx + dz * dz)
			if m > 1.5 then
				local go = min(m - 1.5, ((e.T.heavy or e.elite) and 7 or 18) * dt)
				e.x += dx / m * go
				e.z += dz / m * go
			end
		end
		if hurts then
			self:hit(e, w.dmg, p)
		end
	end
	if p.team.static then
		o.spark -= dt
		if o.spark <= 0 then
			o.spark = 0.7
			local e = self:nearestFoe(o.x, o.z, 16)
			if e then
				local q = self:weapon(p, "kite")
				self:chain(p, o.x, o.z, e, q.dmg, min(q.jump, 6))
			end
		end
	end
	if o.life <= 0 then -- the bag bursts
		local r = w.path == 1 and 13 or 7.5
		self:show("puff", floor(o.x), floor(o.z), r)
		local got = self:within(o.x, o.z, r)
		for i, e in got do
			self:hit(e, w.dmg * 4, p)
			if p.team.blow and i <= 14 then
				local a = self:rnd(0, TAU)
				self:fling(e, o.x + sin(a) * self:rnd(5, 11), o.z + cos(a) * self:rnd(5, 11), self:bounce(p, self:weapon(p, "tramp")))
			else
				self:shove(e, e.x - o.x, e.z - o.z, 50, w.dmg)
			end
		end
		return true
	end
end

function MOVE.lantern() end -- these are moved by jobStep
function MOVE.job() end
function MOVE.stand() end
function MOVE.rocket(self, o, dt, p)
	if o.wait > 0 then
		o.wait -= dt
		o.x, o.z, o.hidden = p.x, p.z, true
		o.x0, o.z0 = p.x, p.z
		return
	end
	o.hidden = nil
	o.t += dt
	local u = min(1, o.t / o.fly)
	o.x, o.z, o.a = o.x0 + (o.x1 - o.x0) * u, o.z0 + (o.z1 - o.z0) * u, floor(u * 100)
	if u >= 1 then
		self:show("star", floor(o.x), floor(o.z), o.w.r)
		self:blast(o.x, o.z, o.w.r, o.w.dmg, p, 26)
		if p.team.poppers then
			local w = self:weapon(p, "nail")
			for i = 1, 8 do
				self:nailShot(p, o.x, o.z, i / 8 * TAU, w.dmg, 2, w, o)
			end
		end
		return true
	end
end
-- Runs at the nearest zombie and jumps on it. When something is lying about, it brings it to you
function MOVE.dog(self, o, dt, p)
	local w = o.w
	if not w then
		return
	end
	o.cd -= dt
	o.rest = (o.rest or 2) - dt
	local got = o.got
	if got and (got.done or got.by ~= o) then
		o.got, got = nil, nil
	end
	if not got and o.rest <= 0 then
		for _, q in self.scan do
			if q.loot and (q.k == "coin" or q.k == "toolbox") and (not q.by or q.by.gone) and dist(q.x, q.z, p.x, p.z) < 48 and dist(q.x, q.z, p.x, p.z) > 7 then
				q.by, o.got, got = o, q, q
				break
			end
		end
	end
	local tx, tz, e
	if got then
		tx, tz = got.x, got.z
		if o.carry then
			tx, tz = p.x, p.z
			got.x, got.z = o.x + sin(o.rot) * 1.6 * o.s, o.z + cos(o.rot) * 1.6 * o.s
			if dist(o.x, o.z, p.x, p.z) < 4.5 then
				got.by, o.got, o.carry, o.rest = nil, nil, nil, 3
			end
		elseif dist(o.x, o.z, tx, tz) < 2.5 then
			o.carry = true
		end
	else
		o.carry = nil
		e = o.aim
		if not e or e.dead or e.under or dist(e.x, e.z, p.x, p.z) > 36 then
			local taken = {}
			for _, q in self:owned(p, "dog") do
				if q.aim then
					taken[q.aim] = true
				end
			end
			e = self:nearestFoe(o.x, o.z, 34, taken) or self:nearestFoe(p.x, p.z, 34)
			o.aim = e
		end
		tx, tz = e and e.x or p.x + sin(o.i * 2.4) * 5, e and e.z or p.z + cos(o.i * 2.4) * 5
	end
	local dx, dz = tx - o.x, tz - o.z
	local m = sqrt(dx * dx + dz * dz)
	local reach = e and e.r + 1 or 0.6
	if m > reach then
		local go = min(m - reach * 0.9, 36 * (1 + p.st.speed * 0.1) * dt)
		o.x += dx / m * go
		o.z += dz / m * go
		o.rot = atan2(dx, dz)
	end
	push(o, 1)
	o.a = (e and m < reach + 5) and 1 or o.carry and 2 or 0
	if e and m < reach + 1.6 and o.cd <= 0 then
		o.cd, o.aim = w.cd / (1 + p.st.haste) / (p.team.friends and 1.35 or 1), nil -- then on to the next one
		o.bites = (o.bites or 0) + 1
		if p.team.fetch and o.bites % 3 == 0 then
			local q = self:weapon(p, "rocket")
			self:show("star", floor(o.x), floor(o.z), min(q.r, 9))
			self:blast(o.x, o.z, min(q.r, 9), min(q.dmg, 80) * 0.7, p, 20)
		end
		for _, q in self:within(o.x, o.z, w.r) do
			self:shove(q, q.x - o.x + dx, q.z - o.z + dz, w.path == 1 and 75 or 40, w.dmg * 0.4)
			self:hit(q, w.dmg, p)
		end
		self:show("s", "bark", floor(o.x), floor(o.z))
	end
end
-- The ice cream van. It is on your side, but it does not brake
function MOVE.van(self, o, dt)
	for _ = 1, 2 do
		o.x += o.dx * 78 * dt / 2
		o.z += o.dz * 78 * dt / 2
		for _, e in self:within(o.x, o.z, 5) do
			if not o.hits[e] then
				o.hits[e] = true
				self:shove(e, o.dx * 2 + (e.x - o.x) * 0.3, o.dz * 2 + (e.z - o.z) * 0.3, 95, 20 * self.L.hp)
				self:hit(e, e.T.boss and e.max * 0.04 or 60 * self:strength())
			end
		end
	end
	o.gift -= dt
	if o.gift <= 0 and o.gifts > 0 then
		o.gift, o.gifts = 0.55, o.gifts - 1
		self:drop(o.gifts == 1 and "meal" or "coin", o.x + self:rnd(-4, 4), o.z + self:rnd(-4, 4))
	end
	return abs(o.x) > Data.HALF + 16 or abs(o.z) > Data.HALF + 16
end
-- What only happens on this street. Zombies always get the worst of it
local CALM = { dead = false }
function Sim:whack(x, z, r, much, power) -- everybody but you
	for _, e in self:within(x, z, r) do
		if power then
			self:shove(e, e.x - x, e.z - z, power, 0)
		end
		self:hit(e, e.T.boss and e.max * 0.02 or much * self:strength())
	end
end
local SURPRISE = {}
function SURPRISE.pipes(self, p)
	for i = 0, 3 do
		local x: number, z: number = p.x + self:rnd(-20, 20), p.z + self:rnd(-18, 18)
		self:show("hint", x, z, 10, 1.4 + i * 0.4)
		table.insert(self.later, { t = 1.4 + i * 0.4, fn = function()
			self:show("geyser", x, z, 10)
			self:whack(x, z, 10, 45, 100)
		end })
	end
end
function SURPRISE.wave(self, p)
	local dry, H = self.rng:NextInteger(-1, 1), Data.HALF
	local way = self.rng:NextNumber() < 0.5 and 1 or -1
	local mid = clamp(floor(p.z), -H + 34, H - 34)
	for i = -3, 3 do
		if i ~= dry then
			local z = mid + i * 9
			self:warn("line", -way * H, z, way * math.pi / 2, H * 2, 1.9, function()
				self:show("surf", -way * H, z, way)
				self:strip(CALM, -way * H, z, way * math.pi / 2, H * 2, 10)
				for _, e in self.foes do
					if not e.dead and abs(e.z - z) < 4.5 then
						self:shove(e, way, 0, 100, 0)
						self:hit(e, e.T.boss and e.max * 0.02 or 40 * self:strength())
					end
				end
			end)
		end
	end
end
function SURPRISE.snow(self, p)
	for i = 0, 5 do
		local x: number, z: number = p.x + (i == 0 and 0 or self:rnd(-26, 26)), p.z + (i == 0 and 0 or self:rnd(-22, 22))
		self:warn("circle", x, z, 8, 0, 1.4 + i * 0.18, function()
			self:show("ice", x, z, 8)
			for _, e in self:within(x, z, 8) do
				if not e.T.boss and not e.under then
					e.ice, e.vx, e.vz, e.dance, e.fuse = 3.5, 0, 0, 0, nil
				end
			end
			self:circle(CALM, x, z, 8, 8)
		end)
	end
end
function SURPRISE.fireworks(self, p)
	for i = 0, 8 do
		local x: number, z: number = p.x + self:rnd(-26, 26), p.z + self:rnd(-22, 22)
		self:warn("circle", x, z, 7, 0, 1.3 + i * 0.25, function()
			self:show("firework", x, z, 7, i)
			self:whack(x, z, 7, 60, 50)
			self:circle(CALM, x, z, 7, 8)
		end)
	end
end
function SURPRISE.surge(self, p)
	for i = -1, 1 do
		for v = 0, 1 do
			local x: number, z: number, a = p.x - 36, p.z + i * 15 + 4, math.pi / 2
			if v == 1 then
				x, z, a = p.x + i * 15 + 4, p.z - 36, 0
			end
			self:warn("line", x, z, a, 72, 1.6, function()
				self:show("bolt", x, z, a, 72)
				self:strip(CALM, x, z, a, 72, 9)
				for _, e in self.foes do
					local dx, dz = e.x - x, e.z - z
					local along = dx * sin(a) + dz * cos(a)
					if not e.dead and along > 0 and along < 72 and abs(dx * cos(a) - dz * sin(a)) < 4.5 then
						if not e.T.boss then
							e.dance = 2.5 -- it tingles
						end
						self:hit(e, e.T.boss and e.max * 0.015 or 40 * self:strength())
					end
				end
			end)
		end
	end
end
function SURPRISE.crane(self, p)
	for i = 0, 4 do
		local x: number, z: number = p.x + (i == 0 and 0 or self:rnd(-24, 24)), p.z + (i == 0 and 0 or self:rnd(-20, 20))
		self:warn("circle", x, z, 7, 0, 1.5 + i * 0.3, function()
			self:show("slam", floor(x), floor(z), 7)
			self:whack(x, z, 7, 80, 60)
			self:circle(CALM, x, z, 7, 12)
			if i % 2 == 0 then
				self:drop("crate", x, z)
			end
		end)
	end
end
function SURPRISE.blossom(self, p)
	local o = { x = p.x + self:rnd(-14, 14), z = p.z + self:rnd(-12, 12) }
	push(o, 6)
	self:show("petals", o.x, o.z, 10, 7)
	for i = 1, 14 do
		table.insert(self.later, { t = i * 0.5, fn = function()
			for _, q in self.players do
				if not q.down and dist(q.x, q.z, o.x, o.z) < 10 then
					q.hp, q.rest = min(q.max, q.hp + q.max * 0.022), self.t + 0.6
				end
			end
		end })
	end
end
function SURPRISE.lightning(self, p)
	for i = 0, 7 do
		local e = i > 0 and #self.foes > 0 and self.foes[self.rng:NextInteger(1, #self.foes)]
		local x: number, z: number = e and e.x or p.x, e and e.z or p.z
		if dist(x, z, p.x, p.z) < 55 then
			self:warn("circle", x, z, 6, 0, 1.1 + i * 0.22, function()
				self:show("thunder", x, z, 6)
				self:whack(x, z, 6, 90)
				self:circle(CALM, x, z, 6, 10)
			end)
		end
	end
end
function SURPRISE.money(self, p)
	local x: number, z: number = p.x, p.z
	for i = 1, 14 do
		table.insert(self.later, { t = 0.4 + i * 0.12, fn = function()
			local a, d = self:rnd(0, TAU), self:rnd(7, 22)
			local o = self:drop("coin", x + sin(a) * d, z + cos(a) * d)
			self:show("tinkle", floor(o.x), floor(o.z))
		end })
	end
end
function Sim:surprise()
	local p = self:nearestPlayer(0, 0)
	if not p then
		return
	end
	local k = self.map.surprise
	self:show("say", (Data.SURPRISES[k]:match("^[^!]+!") :: string))
	self:show("surprise", k)
	SURPRISE[k](self, p)
end
function Sim:callVan()
	local p = self:nearestPlayer(0, 0)
	if not p then
		return
	end
	local shut = self.map.shut
	local across, way, lane = abs(p.z) < abs(p.x) and not shut.e and not shut.w, self.rng:NextNumber() < 0.5 and 1 or -1, self:rnd(-5, 5) -- down the road nearest to you
	local far = Data.HALF + 12
	local x, z, dx, dz = across and -way * far or lane, across and lane or -way * far, across and way or 0, across and 0 or way
	self:show("van", x, z, atan2(dx, dz), far * 2, 2)
	table.insert(self.later, { t = 2, fn = function()
		table.insert(self.props, { id = self:id(), kind = Data.KIND_ID.van, k = "van", x = x, z = z, dx = dx, dz = dz, rot = atan2(dx, dz), s = 1, hits = {}, gift = 0.9, gifts = 4 })
	end })
end

-- Things zombies throw
local BREAKS = { glob = true, star = true, record = true, bee = true, spark = true, medal = true, bubble = true } -- gone once it has hit somebody
function MOVE.glob(self, o, dt)
	if o.back then
		return self:returned(o, dt)
	end
	o.x += o.dx * o.sp * dt
	o.z += o.dz * o.sp * dt
	o.life -= dt
	if o.k == "tyre" or o.k == "snowball" then
		o.rot = atan2(o.dx, o.dz)
	end
	for _, p in self.players do
		if not p.down and dist(o.x, o.z, p.x, p.z) < o.r + 1.3 then
			self:hurtPlayer(p, o.dmg)
			if BREAKS[o.k] then
				return true
			end
		end
	end
	return o.life <= 0 or abs(o.x) > Data.HALF or abs(o.z) > Data.HALF
end
MOVE.tyre, MOVE.snowball, MOVE.star, MOVE.record = MOVE.glob, MOVE.glob, MOVE.glob, MOVE.glob
MOVE.spark, MOVE.medal = MOVE.glob, MOVE.glob
function MOVE.bee(self, o, dt) -- turns after you, but not sharply
	local p = self:nearestPlayer(o.x, o.z)
	if p and not o.back then
		local want = atan2(p.x - o.x, p.z - o.z)
		o.rot += clamp((want - o.rot + math.pi) % TAU - math.pi, -1.7 * dt, 1.7 * dt)
		o.dx, o.dz = sin(o.rot), cos(o.rot)
	end
	return MOVE.glob(self, o, dt)
end

function Sim:throw(k, x, z, a, sp, dmg, life)
	table.insert(self.props, { id = self:id(), kind = Data.KIND_ID[k], k = k, x = x, z = z, dx = sin(a), dz = cos(a), rot = a, sp = sp, dmg = dmg, life = life, r = k == "tyre" and 2.4 or k == "snowball" and 2.8 or 1, s = 1 })
end

function Sim:loot(o, dt)
	if self:lootStep(o, dt) then
		o.done = true
		return true
	end
end
function Sim:lootStep(o, dt)
	o.t += dt
	self:magnet(o, dt)
	for _, p in self.players do
		if not p.down and dist(o.x, o.z, p.x, p.z) < 5 then
			if o.k == "crate" then
				self:show("s", "crack", o.x, o.z)
				local q = self.rng:NextNumber()
				if q < Data.HARD.lunch then
					self:drop("meal", o.x, o.z)
				else
					for _ = 1, 3 do
						self:drop("coin", o.x + self:rnd(-4, 4), o.z + self:rnd(-4, 4))
					end
				end
			elseif o.k == "meal" then
				if p.hp > p.max * 0.96 then
					continue
				end
				p.hp = min(p.max, p.hp + p.max * Data.HARD.meal)
				table.insert(p.out, { "say", "Hot meal" })
			elseif o.k == "parcel" then
				if self.fav == o.fav then
					self.fav.done += 1
				end
			else -- coins and toolboxes are for everyone
				if o.k == "coin" and p.perk.snack and p.hp < p.max then -- Sweet coins
					p.hp = min(p.max, p.hp + p.max * 0.025)
					self:show("heal", floor(p.x), floor(p.z), floor(o.x), floor(o.z))
				end
				for _, q in self.players do
					q.coins += (o.k == "coin" and 5 or 25) * q.st.coin
					if o.k == "toolbox" then
						q.gold += 1
						table.insert(q.out, { "say", "Toolbox found" })
					end
				end
			end
			self:show("s", o.k == "coin" and "coin" or "take", o.x, o.z)
			return true
		end
	end
	if o.fav and self.fav ~= o.fav then -- too late, or all found
		return true
	end
	return o.t > 60 and o.k ~= "toolbox" and (not o.by or o.by.gone)
end

-- ---------- Buddies ----------
local HELP = {} -- what each one does when it is ready. True: it did something
function HELP.duck(self, o)
	self:drop("coin", o.x + self:rnd(-2, 2), o.z + self:rnd(-2, 2))
	return true
end
function HELP.cat(self, o, p)
	local e = o.aim
	if e and dist(o.x, o.z, e.x, e.z) < e.r + 3 then
		self:shove(e, e.x - o.x, e.z - o.z, 22, 0)
		self:hit(e, Data.buddy("cat", "dmg", o.lv), p)
		o.aim = nil
		return true
	end
	return false
end
function HELP.hedgehog(self, o, p)
	local near = self:within(o.x, o.z, 7)
	if #near == 0 then
		return false
	end
	for _, e in near do
		self:shove(e, e.x - o.x, e.z - o.z, 42, 0)
		self:hit(e, Data.buddy("hedgehog", "dmg", o.lv), p)
	end
	self:show("ring", floor(o.x), floor(o.z), 7, "e0a35c")
	return true
end
function HELP.raccoon(self, o, p)
	if p.hp > p.max * 0.65 then
		return false
	end
	self:drop("meal", o.x, o.z)
	table.insert(p.out, { "say", "The raccoon found lunch" })
	return true
end
function HELP.tortoise(self, _, p)
	if p.shell then
		return false
	end
	p.shell = true
	return true
end
function MOVE.buddy(self, o, dt, p)
	o.cd -= dt
	o.busy = (o.busy or 0) - dt
	local tx, tz, near = p.x, p.z, 5
	local far = o.b == "cat" and 26 or o.b == "hedgehog" and o.cd < 0.8 and 13
	if far and not p.down then
		local e = o.aim
		if not e or e.dead or e.under or dist(e.x, e.z, p.x, p.z) > far then
			e = self:nearestFoe(o.x, o.z, far - 6) or self:nearestFoe(p.x, p.z, far - 2)
			o.aim = e
		end
		if e and dist(e.x, e.z, p.x, p.z) <= far then
			tx, tz, near = e.x, e.z, e.r + 1
		end
	end
	local dx, dz = tx - o.x, tz - o.z
	local m = sqrt(dx * dx + dz * dz)
	if m > 60 then -- lost: it finds a short cut
		o.x, o.z = p.x - 3, p.z - 3
	elseif m > near then
		local go = min(m - near * 0.9, (m > 14 and 42 or 27) * dt)
		o.x += dx / m * go
		o.z += dz / m * go
		o.rot = atan2(dx, dz)
	end
	push(o, 1)
	if not p.down and o.cd <= 0 and HELP[o.b](self, o, p) then
		o.cd, o.busy = Data.buddy(o.b, "cd", o.lv), 0.35
	end
	o.a = o.busy > 0 and 1 or o.b == "tortoise" and p.shell and 2 or 0
end

-- ---------- Street favours ----------
local FAV = {}
function FAV.parcels(self, f)
	for _ = 1, f.need do
		local x, z = self:spot(12, 24)
		self:drop("parcel", x, z).fav = f
	end
end
function FAV.lamp(self, f)
	local o = { x = 0, z = 0 }
	o.x, o.z = self:spot(12, 24)
	push(o, 4)
	f.x, f.z = floor(o.x), floor(o.z)
	self:show("spot", f.x, f.z, 8, f.t)
end
function FAV.clear(self, f)
	f.need = clamp(floor(self.pace / 8 * f.t * 1.1), 12, 220)
end
function FAV.thief(self, f)
	local x, z = self:spot(16, 22)
	f.e = self:spawn("runner", x, z, { hp = 9, s = 1.25 })
	f.e.thief, f.e.rise = true, 0
	self:show("thief", f.e.id, f.t)
end
function Sim:favours(dt)
	self.pace *= math.exp(-dt / 8)
	local f = self.fav
	if not f then
		self.favT -= dt
		if self.favT > 0 or self.boss then
			return
		end
		local k
		repeat
			k = Data.FAVOUR_ORDER[self.rng:NextInteger(1, #Data.FAVOUR_ORDER)]
			if self.job and k == "lamp" then -- one place to stand is enough
				k = "clear"
			end
		until k ~= self.lastFav or self.job
		local F = Data.FAVOURS[k]
		f = { k = k, t = F.secs, need = F.need, done = 0 }
		self.fav, self.lastFav = f, k
		self:show("fav", F.name, F.text)
		FAV[k](self, f)
		return
	end
	f.t -= dt
	if f.k == "lamp" then
		for _, p in self.players do
			if not p.down and dist(p.x, p.z, f.x, f.z) < 8 then
				f.done += dt
			end
		end
	end
	local won = f.done >= f.need
	if not won and f.t > 0 and not self.boss and not (f.e and f.e.dead) then
		return
	end
	self.fav, self.favT = nil, 34
	if f.e and not f.e.dead then -- got away
		f.e.dead = true
	end
	self:show("favEnd", won)
	if won then
		local p = self:nearestPlayer(f.x or 0, f.z or 0)
		if p then
			self:drop("toolbox", clamp(p.x + self:rnd(-7, 7), -Data.HALF + 3, Data.HALF - 3), clamp(p.z + 7, -Data.HALF + 3, Data.HALF - 3))
		end
		for _, q in self.players do
			if not q.quit then
				q.favs += 1
			end
		end
		if f.k == "lamp" then -- the light is so bright that they dance
			for _, e in self:within(f.x, f.z, 45) do
				if not e.T.boss and not e.under then
					e.dance = 3
				end
			end
		end
	end
end
function Sim:favourText()
	local f = self.fav
	if f then
		return { text = Data.FAVOURS[f.k].text, done = clamp(f.done / f.need, 0, 1), n = f.need > 1 and `{min(floor(f.done), f.need)}/{f.need}` or "", t = max(0, math.ceil(f.t)) }
	end
	return nil
end

-- ---------- Special moves ----------
-- One button. Which move it does is chosen in the menu
function Sim:strength() -- so a move stays useful late in a run
	return Data.moveScale(max(0, self.t)) * self.L.hp
end
local SPECIAL = {}
function SPECIAL.kick(self, p)
	p.safe = max(p.safe, 0.5)
	self:show("kick", floor(p.x * 10) / 10, floor(p.z * 10) / 10, 15)
	self:blast(p.x, p.z, 15, 26 * self:strength(), p, 90)
end
function SPECIAL.dash(self, p)
	p.dash, p.ran, p.way = 0.45, {}, p.way or 0
	p.safe = max(p.safe, 0.7)
	self:show("dash", p.id, floor(p.way * 100) / 100, 0.42)
end
function SPECIAL.gnome(self, p)
	local o = self:own(p, "gnome", "gnome", p.x, p.z, { life = 99, left = 4.5, note = 0 })
	table.insert(self.lures, o)
end
function MOVE.gnome(self, o, dt, p)
	o.left -= dt
	o.note -= dt
	o.rot += dt * 3
	if o.note <= 0 then
		o.note = 0.5
		self:show("beat", floor(o.x), floor(o.z), 6)
	end
	if o.left <= 0 then
		self:show("star", floor(o.x), floor(o.z), 14)
		self:blast(o.x, o.z, 14, 52 * self:strength(), p, 55)
		return true
	end
end
function SPECIAL.soda(self, p)
	self:show("fizz", floor(p.x), floor(p.z), 21)
	for _, e in self:within(p.x, p.z, 21) do
		if not e.T.boss then
			e.ice, e.vx, e.vz, e.dance, e.fuse = 4, 0, 0, 0, nil
		else
			self:hit(e, 30 * self:strength(), p)
		end
	end
end
function SPECIAL.pots(self, p)
	local list, used = self:within(p.x, p.z, 22), {}
	for i = 1, 9 do
		local e = #list > 0 and list[self.rng:NextInteger(1, #list)]
		local a, d = self:rnd(0, TAU), self:rnd(5, 18)
		local x, z = e and e.x or p.x + sin(a) * d, e and e.z or p.z + cos(a) * d
		if e and used[e] then
			x, z = x + self:rnd(-4, 4), z + self:rnd(-4, 4)
		end
		used[e or i] = true
		x, z = floor(x * 10) / 10, floor(z * 10) / 10
		local t = 0.45 + i * 0.07
		self:show("pot", x, z, t, 6)
		table.insert(self.later, { t = t, fn = function()
			self:blast(x, z, 6, 62 * self:strength(), self.players[p.id] and p, 35)
		end })
	end
end
function Sim:kick(id)
	BLOCKS = self.map.blocks
	local p = self.players[id]
	if not p or p.down or p.kickT > 0 or self.over or not self.grid then
		return
	end
	p.kickT = Data.MOVES[p.move].cd
	self:count(p, "kick", #self:within(p.x, p.z, 15))
	self:perkMove(p)
	SPECIAL[p.move](self, p)
	self:kickNuts(p)
end

-- ---------- The choices on the talent path (Talents.luau) ----------
-- p.perk says which ones this player brought. Everything they remember is kept in p
function Sim:perkStart(p)
	p.perk = p.own.perk or {}
	p.sugar, p.count, p.moved, p.pops, p.party = 0, 0, 0, 0, 0
	p.bubbleT, p.lunchT, p.helpT = 3, 0, 18
	local start = p.own.start or "nail"
	if p.perk.head then
		p.inv[start] = min(5, p.inv[start] + 1)
	end
	if p.perk.backpack then
		local list = {}
		for k in Data.WEAPONS do
			if not p.inv[k] and Data.weaponOpen(k, p.own.level or 1) then
				table.insert(list, k)
			end
		end
		table.sort(list)
		if #list > 0 then
			p.inv[list[self.rng:NextInteger(1, #list)]] = 1
		end
	end
end
function Sim:tenth(e, dmg, p, double) -- Lucky ten
	p.count += 1
	if p.count % 10 ~= 0 then
		return dmg, double
	end
	if (p.bamT or -9) < self.t then -- not every one makes a noise, there are a lot
		p.bamT = self.t + 0.35
		self:show("bam", floor(e.x * 10) / 10, floor(e.z * 10) / 10)
	end
	return dmg * 2.5, true
end
function Sim:perkKill(e, p)
	if p.perk.firework and p.kills % 20 == 0 then
		self:show("star", floor(e.x), floor(e.z), 13)
		self:blast(e.x, e.z, 13, 28 * self:strength(), p, 45)
	end
	if p.perk.confetti and p.party > self.t and p.pops > 0 then
		p.pops -= 1
		local x, z = e.x, e.z
		table.insert(self.later, { t = 0.12, fn = function()
			self:show("confetti", floor(x), floor(z), 9)
			self:blast(x, z, 9, 18 * self:strength(), p, 25)
		end })
	end
end
function Sim:doorstep(p) -- every third delivery is a bigger one
	p.sent = (p.sent or 0) + 1
	return p.sent % 3 == 0
end
function Sim:sugar(p, secs)
	local on = p.sugar > 0
	p.sugar = secs
	self:stats(p)
	if secs > 0 and not on then
		self:show("sugar", p.id, secs)
	end
end
function Sim:popBubble(p)
	p.bubble, p.bubbleT, p.hurt = nil, 20, 0.8
	self:show("guard", p.id, false)
	for _, e in self:within(p.x, p.z, 7) do
		self:shove(e, e.x - p.x, e.z - p.z, 40, 0)
	end
end
function Sim:magnet(o, dt) -- things on the ground come to whoever has the magnet
	if o.k ~= "coin" and o.k ~= "toolbox" and o.k ~= "meal" then
		return
	end
	local best, bd = nil, 24
	for _, p in self.players do
		if p.perk.magnet and not p.down and (o.k ~= "meal" or p.hp <= p.max * 0.96) then
			local d = dist(o.x, o.z, p.x, p.z)
			if d < bd then
				best, bd = p, d
			end
		end
	end
	if best and o.t > 0.25 and bd > 1 then
		if not o.fly then
			o.fly = true
			self:show("s", "slip", floor(o.x), floor(o.z))
		end
		local go = min(bd, 38 * dt)
		o.x += (best.x - o.x) / bd * go
		o.z += (best.z - o.z) / bd * go
		o.rot += dt * 9
	end
end
function Sim:perkMove(p)
	if p.perk.quick then
		p.kickT *= 0.65
	end
	if p.perk.confetti then
		p.party, p.pops = self.t + 3, 14
	end
	if p.perk.dance then
		self:show("disco", floor(p.x), floor(p.z), 20)
		for _, e in self:within(p.x, p.z, 20) do
			if not e.T.boss then
				e.dance = 2.4
			end
		end
	end
	if p.perk.echo then
		table.insert(self.later, { t = 1.3, fn = function()
			if not p.down and self.players[p.id] == p then
				if p.perk.confetti then
					p.party, p.pops = self.t + 3, 14
				end
				self:show("again", floor(p.x), floor(p.z))
				SPECIAL[p.move](self, p)
			end
		end })
	end
end
function Sim:perkStep(p, dt, going)
	local K = p.perk
	if p.sugar > 0 then
		p.sugar -= dt
		if p.sugar <= 0 then
			self:sugar(p, 0)
		end
	end
	if p.down or self.t <= 0 then
		p.moved = 0
		return
	end
	if K.bubble and not p.bubble then
		p.bubbleT -= dt
		if p.bubbleT <= 0 then
			p.bubble = true
			self:show("guard", p.id, true)
		end
	end
	if K.bouncy and p.sting then -- somebody hurt you a moment ago
		p.sting = nil
		self:show("bounce", floor(p.x), floor(p.z), 12)
		self:blast(p.x, p.z, 12, 14 * self:strength(), p, 80)
	end
	if K.lunch then
		p.lunchT -= dt
		if p.lunchT <= 0 and p.hp < p.max * 0.45 then
			p.lunchT = 45
			self:drop("meal", p.x + self:rnd(-7, 7), p.z + 7)
			table.insert(p.out, { "say", "Lunch is ready" })
		end
	end
	if K.roll then
		p.still = going and 0 or (p.still or 0) + dt
		if p.still > 0.3 then
			p.moved, p.rolling = 0, nil
		end
		p.moved += dt
		if not p.rolling and p.moved > 3.5 then
			p.rolling, p.moved, p.bumped = 2, 0, {}
			self:show("zoom", p.id, 2)
		elseif p.rolling then
			p.rolling, p.moved = p.rolling - dt, 0
			for _, e in self:within(p.x, p.z, 4) do
				if not p.bumped[e] then
					p.bumped[e] = true
					self:shove(e, sin(p.way or 0) + (e.x - p.x) * 0.25, cos(p.way or 0) + (e.z - p.z) * 0.25, 70, 10 * self.L.hp)
					self:hit(e, 10 * self:strength(), p)
				end
			end
			if p.rolling <= 0 then
				p.rolling = nil
			end
		end
	end
	if K.pots or K.gnome then
		p.helpT -= dt
		if p.helpT <= 0 and #self:within(p.x, p.z, 22) >= 6 then
			p.helpT = 32
			table.insert(p.out, { "say", K.pots and "Flower pots from above!" or "A gnome came to help" })
			SPECIAL[K.pots and "pots" or "gnome"](self, p)
		end
	end
end

-- ---------- Bosses ----------
function Sim:warn(kind, x, z, a, b, t, fn)
	self:show("warn", kind, floor(x * 10) / 10, floor(z * 10) / 10, a, b, t)
	table.insert(self.later, { t = t, fn = fn })
end
local ACT = {}
local WIND = { charge = 0.9, girders = 1.2, tyres = 0.7, burst = 0.8, snowballs = 0.8, spikes = 0.7, juggle = 0.8, vanish = 0.45, hat = 0.9, scratch = 0.9, floor = 1, crowd = 0.9, anchor = 0.8, cannons = 1.1, tide = 1.4, swarm = 0.8, comb = 1, zap = 0.9, arms = 0.8, decree = 1.9, stamps = 0.8, medals = 0.8, hands = 0.7, chime = 0.9, gong = 0.9, yarn = 0.8, stitch = 0.7, cage = 1, bubbles = 0.8, spin = 0.8, socks = 0.7, roots = 0.9, acorns = 1.1, saplings = 0.8, tongue = 0.8, flop = 1.7, spew = 0.8 } -- how long each one takes to wind up, for the animation
function ACT.charge(self, e, p)
	local a = atan2(p.x - e.x, p.z - e.z)
	e.rot, e.hold = a, 0.9
	self:warn("line", e.x, e.z, a, 46, 0.9, function()
		if not e.dead then
			e.charge, e.rot = 0.85, a
		end
	end)
	return 3.6
end
function ACT.girders(self, e, p)
	for i = 1, 5 do
		local x, z = p.x + (i == 1 and 0 or self:rnd(-20, 20)), p.z + (i == 1 and 0 or self:rnd(-18, 18))
		self:warn("circle", x, z, 6, 0, 1.2, function()
			self:show("slam", floor(x), floor(z), 6)
			for _, q in self.players do
				if dist(x, z, q.x, q.z) < 6 then
					self:hurtPlayer(q, e.T.dmg)
				end
			end
		end)
	end
	return 3.4
end
function ACT.tyres(self, e, p)
	local a = atan2(p.x - e.x, p.z - e.z)
	e.hold = 0.7
	for i = -1, 1 do
		self:warn("line", e.x, e.z, a + i * 0.4, 60, 0.7, function()
			if not e.dead then
				self:throw("tyre", e.x, e.z, a + i * 0.4, 38, e.T.dmg, 2.6)
			end
		end)
	end
	return 3
end
function ACT.burst(self, e)
	e.hold = 0.8
	self:warn("circle", e.x, e.z, 7, 0, 0.8, function()
		if not e.dead then
			for i = 1, 14 do
				self:throw("glob", e.x, e.z, i / 14 * TAU, 20, e.T.dmg * 0.6, 3)
			end
		end
	end)
	return 3
end

function ACT.snowballs(self, e, p)
	local a = atan2(p.x - e.x, p.z - e.z)
	e.hold = 0.8
	for i = -2, 2 do
		self:warn("line", e.x, e.z, a + i * 0.42, 52, 0.8, function()
			if not e.dead then
				self:throw("snowball", e.x, e.z, a + i * 0.42, 30, e.T.dmg, 3)
			end
		end)
	end
	return 3.4
end
function ACT.spikes(self, e, p) -- ice comes up in lines, one after the other
	local a = atan2(p.x - e.x, p.z - e.z)
	e.hold = 1.1
	for i = -1, 1 do
		for n = 1, 6 do
			local q, d = a + i * 0.55, 3 + n * 7.5
			local x, z = e.x + sin(q) * d, e.z + cos(q) * d
			if abs(x) < Data.HALF and abs(z) < Data.HALF then
				self:warn("circle", x, z, 3.8, 0, 0.7 + n * 0.13, function()
					self:show("ice", floor(x), floor(z), 3.8)
					for _, o in self.players do
						if dist(x, z, o.x, o.z) < 4.2 then
							self:hurtPlayer(o, e.T.dmg)
						end
					end
				end)
			end
		end
	end
	return 3.6
end
function ACT.juggle(self, e, p) -- three turning rings of stars; the gaps move
	e.hold = 1.9
	self:warn("circle", e.x, e.z, 6, 0, 0.8, function() end)
	for ring = 0, 2 do
		table.insert(self.later, { t = 0.8 + ring * 0.45, fn = function()
			if not e.dead then
				for i = 1, 10 do
					self:throw("star", e.x, e.z, (i + ring * 0.35) / 10 * TAU, 21, e.T.dmg * 0.6, 3)
				end
			end
		end })
	end
	return 4.2
end
function ACT.vanish(self, e, p) -- a puff of smoke, and out again next to you
	e.hold = 2
	table.insert(self.later, { t = 0.45, fn = function()
		if e.dead then
			return
		end
		e.under = true
		self:show("smoke", floor(e.x), floor(e.z))
		local a = self:rnd(0, TAU)
		local at = { x = p.x + sin(a) * 6, z = p.z + cos(a) * 6 }
		push(at, e.r)
		self:warn("circle", at.x, at.z, 9, 0, 1.1, function()
			e.under = nil
			e.x, e.z = at.x, at.z
			self:show("smoke", floor(at.x), floor(at.z))
			for _, q in self.players do
				if dist(at.x, at.z, q.x, q.z) < 9 then
					self:hurtPlayer(q, e.T.dmg)
				end
			end
		end)
	end })
	return 4
end
function ACT.hat(self, e) -- pulls a crowd out of the hat
	e.hold = 1.4
	table.insert(self.later, { t = 0.9, fn = function()
		if not e.dead and #self.foes < 130 then
			for i = 1, 8 do
				local a = i / 8 * TAU
				local o = { x = e.x + sin(a) * 9, z = e.z + cos(a) * 9 }
				push(o, 2)
				self:spawn(i % 4 == 0 and "bomber" or "runner", o.x, o.z)
			end
			self:show("smoke", floor(e.x), floor(e.z))
		end
	end })
	return 3.6
end
function ACT.scratch(self, e, p) -- rings of records, each with one opening
	e.hold = 2.6
	self:warn("circle", e.x, e.z, 7, 0, 0.9, function() end)
	local a = atan2(p.x - e.x, p.z - e.z)
	for ring = 0, 2 do
		local open = a + (ring - 1) * 0.7 * (self.rng:NextNumber() < 0.5 and 1 or -1)
		table.insert(self.later, { t = 0.9 + ring * 0.75, fn = function()
			if not e.dead then
				self:show("beat", floor(e.x), floor(e.z), 8)
				for i = 3, 21 do -- 24 places, and nothing in five of them
					self:throw("record", e.x, e.z, open + i / 24 * TAU, 19, e.T.dmg * 0.6, 3)
				end
			end
		end })
	end
	return 5
end
function ACT.floor(self, e) -- the street becomes a dance floor: every beat the other half of the tiles lights up
	e.hold = 4.4
	local T = Data.TILE
	for beat = 0, 3 do
		table.insert(self.later, { t = 0.05 + beat * 1.1, fn = function()
			if e.dead then
				return
			end
			for _, q in self.players do
				if not q.down then
					self:show("floor", floor(q.x / T), floor(q.z / T), beat % 2, 1)
				end
			end
			table.insert(self.later, { t = 1, fn = function()
				for _, q in self.players do
					local ix, iz = floor(q.x / T), floor(q.z / T)
					local mx, mz = abs(q.x / T - ix - 0.5), abs(q.z / T - iz - 0.5)
					if not e.dead and not q.down and (ix + iz + beat) % 2 == 0 and max(mx, mz) < 0.44 then -- the edge is safe
						self:hurtPlayer(q, e.T.dmg * 0.8)
					end
				end
			end })
		end })
	end
	return 6.2
end
function ACT.crowd(self, e) -- calls the fans, and everybody goes faster
	e.hold = 1.4
	table.insert(self.later, { t = 0.9, fn = function()
		if e.dead then
			return
		end
		self:show("hype", floor(e.x), floor(e.z), 30)
		for _, q in self:within(e.x, e.z, 30) do
			if q ~= e then
				q.hype = 3
			end
		end
		for i = 1, #self.foes < 120 and 6 or 0 do
			local a = i / 6 * TAU
			local o = { x = e.x + sin(a) * 10, z = e.z + cos(a) * 10 }
			push(o, 2)
			self:spawn(i % 2 == 0 and "trench" or "runner", o.x, o.z)
		end
	end })
	return 3.4
end
-- Everybody on a strip of road is hit
function Sim:strip(e, x, z, a, len, dmg)
	for _, q in self.players do
		local dx, dz = q.x - x, q.z - z
		local along, side = dx * sin(a) + dz * cos(a), dx * cos(a) - dz * sin(a)
		if not e.dead and not q.down and along > -1 and along < len + 1 and abs(side) < 4.4 then
			self:hurtPlayer(q, dmg)
		end
	end
end
function Sim:circle(e, x, z, r, dmg)
	for _, q in self.players do
		if not e.dead and not q.down and dist(x, z, q.x, q.z) < r then
			self:hurtPlayer(q, dmg)
		end
	end
end
function ACT.anchor(self, e, p) -- the anchor comes round, strip by strip
	local a, g = atan2(p.x - e.x, p.z - e.z), self.rng:NextNumber() < 0.5 and 1 or -1
	e.hold = 1.9
	for i = 0, 6 do
		local q = a + g * (i - 3) * 0.32
		self:warn("line", e.x, e.z, q, 42, 0.8 + i * 0.13, function()
			self:strip(e, e.x, e.z, q, 42, e.T.dmg)
			if i % 2 == 0 and not e.dead then
				self:show("slam", floor(e.x + sin(q) * 24), floor(e.z + cos(q) * 24), 5)
			end
		end)
	end
	return 4.2
end
function ACT.cannons(self, e, p) -- cannonballs out of nowhere
	e.hold = 1.2
	for i = 0, 7 do
		local x: number, z: number = p.x + (i == 0 and 0 or self:rnd(-22, 22)), p.z + (i == 0 and 0 or self:rnd(-20, 20))
		self:warn("circle", x, z, 6, 0, 1.1 + i * 0.12, function()
			self:show("slam", floor(x), floor(z), 6)
			self:circle(e, x, z, 6, e.T.dmg)
		end)
	end
	return 3.6
end
function ACT.tide(self, e, p) -- waves across the whole street with one dry lane, and then from the other side
	e.hold = 3
	for wave = 0, 1 do
		table.insert(self.later, { t = 0.05 + wave * 1.7, fn = function()
			if e.dead then
				return
			end
			local dry, cx: number, cz: number = self.rng:NextInteger(-1, 1), p.x, p.z
			for i = -2, 2 do
				if i ~= dry then
					local x, z, a = cx - 34, cz + i * 9, math.pi / 2
					if wave == 1 then
						x, z, a = cx + i * 9, cz - 34, 0
					end
					self:warn("line", x, z, a, 68, 1.4, function()
						self:show("splash", floor(x), floor(z), a, 68)
						self:strip(e, x, z, a, 68, e.T.dmg)
					end)
				end
			end
		end })
	end
	return 5
end
function ACT.swarm(self, e) -- bees that come after you for a while
	e.hold = 1
	table.insert(self.later, { t = 0.8, fn = function()
		if not e.dead then
			for i = 1, 9 do
				self:throw("bee", e.x, e.z, i / 9 * TAU, 16, e.T.dmg * 0.5, 5)
			end
		end
	end })
	return 4
end
function ACT.comb(self, e, p) -- a honeycomb closes around you: first the edge, then the middle
	e.hold = 1.6
	local x: number, z: number = p.x, p.z
	for i = 0, 6 do
		local a = i / 6 * TAU
		local ox: number, oz: number = i < 6 and x + sin(a) * 11 or x, i < 6 and z + cos(a) * 11 or z
		self:warn("circle", ox, oz, 5.7, 0, i < 6 and 1 or 1.9, function()
			self:show("splat", floor(ox), floor(oz), 5.7)
			self:circle(e, ox, oz, 5.7, e.T.dmg * 0.9)
		end)
	end
	return 4
end
function ACT.zap(self, e, p) -- lightning in a cross, then in an X, then in a cross
	e.hold = 2.6
	for n = 0, 2 do
		table.insert(self.later, { t = 0.05 + n * 0.85, fn = function()
			if e.dead then
				return
			end
			for k = 0, 1 do
				local a = (n % 2) * math.pi / 4 + k * math.pi / 2
				local x, z = p.x - sin(a) * 30, p.z - cos(a) * 30
				self:warn("line", x, z, a, 60, 0.85, function()
					self:show("bolt", floor(x), floor(z), a, 60)
					self:strip(e, x, z, a, 60, e.T.dmg * 0.8)
				end)
			end
		end })
	end
	return 4.6
end
function ACT.arms(self, e) -- two turning arms of sparks. Walk round with them
	e.hold = 3.4
	self:warn("circle", e.x, e.z, 6, 0, 0.8, function() end)
	local a, g = self:rnd(0, TAU), self.rng:NextNumber() < 0.5 and 1 or -1
	for i = 0, 17 do
		table.insert(self.later, { t = 0.8 + i * 0.14, fn = function()
			if not e.dead then
				for k = 0, 1 do
					self:throw("spark", e.x, e.z, a + g * i * 0.2 + k * math.pi, 18, e.T.dmg * 0.55, 3)
				end
			end
		end })
	end
	return 5
end
function ACT.decree(self, e) -- the whole street is closed, except for a green circle near each of you
	e.hold = 2.2
	local safe = {}
	for _, q in self.players do
		if not q.down then
			local a = self:rnd(0, TAU)
			local o = { x = clamp(q.x + sin(a) * 13, -Data.HALF + 9, Data.HALF - 9), z = clamp(q.z + cos(a) * 13, -Data.HALF + 9, Data.HALF - 9) }
			push(o, 3)
			table.insert(safe, o)
			self:show("decree", floor(o.x), floor(o.z), 7, 1.9)
		end
	end
	table.insert(self.later, { t = 1.9, fn = function()
		for _, q in self.players do
			local ok = e.dead or q.down
			for _, o in safe do
				ok = ok or dist(floor(o.x), floor(o.z), q.x, q.z) < 7.6
			end
			if not ok then
				self:hurtPlayer(q, e.T.dmg * 1.2)
			end
		end
		if not e.dead then
			self:show("slam", floor(e.x), floor(e.z), 16)
		end
	end })
	return 4.4
end
function ACT.stamps(self, e, p) -- the stamp follows your feet. Do not stop
	e.hold = 2.4
	for i = 0, 5 do
		table.insert(self.later, { t = 0.05 + i * 0.36, fn = function()
			if e.dead then
				return
			end
			local x: number, z: number = p.x, p.z
			self:warn("circle", x, z, 5.6, 0, 0.8, function()
				self:show("slam", floor(x), floor(z), 5.6)
				self:circle(e, x, z, 5.6, e.T.dmg * 0.9)
			end)
		end })
	end
	return 4.6
end
function ACT.medals(self, e, p) -- five at you, then a ring with room between
	e.hold = 1.8
	local a = atan2(p.x - e.x, p.z - e.z)
	for ring = 0, 1 do
		table.insert(self.later, { t = 0.8 + ring * 0.7, fn = function()
			if not e.dead then
				for i = 1, ring == 0 and 5 or 14 do
					self:throw("medal", e.x, e.z, ring == 0 and a + (i - 3) * 0.24 or i / 14 * TAU, 23, e.T.dmg * 0.6, 3)
				end
			end
		end })
	end
	return 3.8
end

-- Grandpa Gong
function ACT.hands(self, e, p) -- two clock hands sweep round, tick by tick. Walk round with them
	local a, g = atan2(p.x - e.x, p.z - e.z), self.rng:NextNumber() < 0.5 and 1 or -1
	e.hold = 5
	for i = 0, 8 do
		table.insert(self.later, { t = 0.05 + i * 0.5, fn = function()
			if e.dead then
				return
			end
			for k = 0, 1 do -- the big hand is long and quick, the small one short and slow
				local q, len = a + g * (i * (k == 0 and 0.42 or 0.2) + (k == 0 and -0.5 or math.pi)), k == 0 and 44 or 24
				self:warn("line", e.x, e.z, q, len, 0.65, function()
					self:strip(e, e.x, e.z, q, len, e.T.dmg)
				end)
			end
			self:show("s", "beat", floor(e.x), floor(e.z))
		end })
	end
	return 6.4
end
function ACT.chime(self, e, p) -- twelve strokes in a circle around you, and the thirteenth is for the middle
	e.hold = 2
	local x: number, z: number = p.x, p.z
	local a, g = self.rng:NextInteger(0, 11) / 12 * TAU, self.rng:NextNumber() < 0.5 and 1 or -1
	for i = 0, 12 do
		local q = a + g * i / 12 * TAU
		local ox: number, oz: number, r = i < 12 and x + sin(q) * 14 or x, i < 12 and z + cos(q) * 14 or z, i < 12 and 5 or 9
		self:warn("circle", ox, oz, r, 0, i < 12 and 0.9 + i * 0.13 or 3, function()
			self:show("chime", floor(ox), floor(oz), r)
			self:circle(e, ox, oz, r, e.T.dmg * (i < 12 and 0.8 or 1))
		end)
	end
	return 5
end
function ACT.gong(self, e) -- the sound rolls outwards: near, then further, then far. Step in behind it
	e.hold = 2.8
	for n, q in { { 0, 1, 12, 0.9 }, { 18, 10, 6.4, 1.7 }, { 30, 16, 6.6, 2.5 } } do
		for i = 1, q[2] do
			local a = i / q[2] * TAU
			local x: number, z: number = e.x + sin(a) * q[1], e.z + cos(a) * q[1]
			if abs(x) < Data.HALF and abs(z) < Data.HALF then
				self:warn("circle", x, z, q[3], 0, q[4], function()
					if i == 1 then
						self:show("gong", floor(e.x), floor(e.z), q[1] + q[3])
					end
					self:circle(e, x, z, q[3], e.T.dmg)
				end)
			end
		end
	end
	return 5
end
-- Auntie Purl
function ACT.yarn(self, e, p) -- balls of wool roll out, and roll back in
	local a = atan2(p.x - e.x, p.z - e.z)
	e.hold = 3.2
	for i = -2, 2 do
		self:warn("line", e.x, e.z, a + i * 0.5, 34, 0.8, function()
			if not e.dead then
				local o = self:toss("yarn", e.x, e.z, a + i * 0.5, 56, e.T.dmg, 2.3)
				o.r, o.hx, o.hz = 2.3, e.x, e.z
			end
		end)
	end
	return 4.6
end
function MOVE.yarn(self, o, dt)
	if o.back then
		return self:returned(o, dt)
	end
	o.t += dt
	local v = o.sp * (1 - o.t / 1.15)
	o.x += o.dx * v * dt
	o.z += o.dz * v * dt
	o.rot = v >= 0 and atan2(o.dx, o.dz) or atan2(-o.dx, -o.dz)
	self:circle(CALM, o.x, o.z, o.r + 1.3, o.dmg)
	return o.t > o.life
end
function ACT.stitch(self, e, p) -- the needle goes in and out, in a zigzag after you
	local a = atan2(p.x - e.x, p.z - e.z)
	e.hold = 1.9
	for k = -1, 1, 2 do
		local x: number, z: number = e.x, e.z
		for i = 0, 5 do
			local q = a + k * 0.35 + (i % 2 == 0 and 0.75 or -0.75)
			local fx, fz = x, z
			self:warn("line", fx, fz, q, 13, 0.75 + i * 0.16, function()
				self:show("stitch", floor(fx * 10) / 10, floor(fz * 10) / 10, q, 13)
				self:strip(e, fx, fz, q, 13, e.T.dmg)
			end)
			x += sin(q) * 13
			z += cos(q) * 13
		end
	end
	return 4
end
function ACT.cage(self, e, p) -- three sides close and one stays open. Go out there before the middle goes
	e.hold = 2
	local x: number, z: number = p.x, p.z
	local open = self.rng:NextInteger(0, 3)
	for i = 0, 3 do
		if i ~= open then
			local out, along = i * math.pi / 2, (i + 1) * math.pi / 2
			local fx, fz = x + sin(out) * 13 - sin(along) * 17, z + cos(out) * 13 - cos(along) * 17
			for n = 0, 1 do -- twice, so there is no slipping through
				self:warn("line", fx, fz, along, 34, 0.9 + n * 0.8, function()
					self:show("stitch", floor(fx * 10) / 10, floor(fz * 10) / 10, along, 34)
					self:strip(e, fx, fz, along, 34, e.T.dmg * 0.9)
				end)
			end
		end
	end
	self:warn("circle", x, z, 9.5, 0, 1.9, function()
		self:show("slam", floor(x), floor(z), 9.5)
		self:circle(e, x, z, 9.5, e.T.dmg)
	end)
	return 4.4
end
-- Duchess Suds
function ACT.bubbles(self, e) -- big slow bubbles, and each one bursts into small ones
	e.hold = 1.4
	self:warn("circle", e.x, e.z, 7, 0, 0.8, function()
		if not e.dead then
			local a = self:rnd(0, TAU)
			for i = 1, 8 do
				local o = self:toss("bubble", e.x, e.z, a + i / 8 * TAU, 13, e.T.dmg * 0.8, 1.7)
				o.s, o.r, o.big = 2.2, 2.4, true
			end
		end
	end)
	return 4.4
end
function MOVE.bubble(self, o, dt)
	if o.back then
		return self:returned(o, dt)
	end
	local gone = MOVE.glob(self, o, dt)
	if gone and o.big then
		self:show("foam", floor(o.x), floor(o.z), 4)
		for i = 1, 5 do
			self:toss("bubble", o.x, o.z, o.rot + i / 5 * TAU, 17, o.dmg * 0.7, 1.5)
		end
	end
	return gone
end
function ACT.spin(self, e) -- the drum turns: two arms of foam curl outwards
	e.hold = 2.6
	local a, g = self:rnd(0, TAU), self.rng:NextNumber() < 0.5 and 1 or -1
	for k = 0, 1 do
		for i = 0, 13 do
			local q, d = a + g * i * 0.42 + k * math.pi, 5 + i * 2.5
			local x: number, z: number = e.x + sin(q) * d, e.z + cos(q) * d
			if abs(x) < Data.HALF and abs(z) < Data.HALF then
				self:warn("circle", x, z, 4.8, 0, 0.8 + i * 0.12, function()
					self:show("foam", floor(x), floor(z), 4.8)
					self:circle(e, x, z, 4.8, e.T.dmg)
				end)
			end
		end
	end
	return 4.6
end
function ACT.socks(self, e, p) -- wet socks march after you: left, right, left, right
	e.hold = 1.8
	local a = atan2(p.x - e.x, p.z - e.z)
	for k = -1, 1 do
		local q = a + k * 0.62
		for i = 1, 8 do
			local g, d = i % 2 == 0 and 3.6 or -3.6, 3 + i * 5.2
			local x: number, z: number = e.x + sin(q) * d + cos(q) * g, e.z + cos(q) * d - sin(q) * g
			if abs(x) < Data.HALF and abs(z) < Data.HALF then
				self:warn("circle", x, z, 4.6, 0, 0.65 + i * 0.15, function()
					self:show("sock", floor(x), floor(z), floor(q * 100) / 100)
					self:circle(e, x, z, 4.6, e.T.dmg * 0.9)
				end)
			end
		end
	end
	return 4
end

-- Old Crookwood
function ACT.roots(self, e, p) -- roots run out under the street, turn a corner, and come up: first the near half, then the far one
	local a = atan2(p.x - e.x, p.z - e.z)
	e.hold = 1.7
	for i = -2, 2 do
		local x: number, z: number, q = e.x, e.z, a + i * 0.66
		for n = 0, 1 do
			local fx, fz, way, len = x, z, q, n == 0 and 22 or 19
			self:warn("line", fx, fz, way, len, 0.9 + n * 0.28, function()
				if not e.dead then
					self:show("roots", floor(fx * 10) / 10, floor(fz * 10) / 10, floor(way * 100) / 100, len)
					self:strip(e, fx, fz, way, len, e.T.dmg)
				end
			end)
			x += sin(way) * len
			z += cos(way) * len
			q += (self.rng:NextNumber() < 0.5 and 1 or -1) * self:rnd(0.3, 0.6)
		end
	end
	return 3.8
end
local NUT = 8 -- how many seconds an acorn lies there
function ACT.acorns(self, e, p) -- giant acorns come down. Every third one stays: run into it, or use your move, and it flies back
	e.hold = 1.8
	for i = 0, 8 do
		local x: number, z: number, t = p.x + (i == 0 and 0 or self:rnd(-23, 23)), p.z + (i == 0 and 0 or self:rnd(-20, 20)), 1.1 + i * 0.12
		x, z = clamp(x, -Data.HALF + 3, Data.HALF - 3), clamp(z, -Data.HALF + 3, Data.HALF - 3)
		self:show("nut", floor(x * 10) / 10, floor(z * 10) / 10, t)
		self:warn("circle", x, z, 5.6, 0, t, function()
			self:show("slam", floor(x), floor(z), 5.6)
			self:circle(e, x, z, 5.6, e.T.dmg * 0.9)
			if i % 3 == 1 and not e.dead then
				local o = { x = x, z = z }
				push(o, 2)
				table.insert(self.props, { id = self:id(), kind = Data.KIND_ID.acorn, k = "acorn", x = o.x, z = o.z, rot = self:rnd(0, TAU), s = 1, t = NUT, from = e })
				self:show("nutstay", floor(o.x), floor(o.z), NUT)
			end
		end)
	end
	return 4
end
function Sim:kickNut(o)
	o.go, o.t = true, 2.5
	self:show("nutgo", floor(o.x), floor(o.z))
end
function Sim:kickNuts(p) -- every special move sends the acorns around you on their way
	for _, o in self.props do
		if o.k == "acorn" and not o.go and dist(o.x, o.z, p.x, p.z) < 13 then
			self:kickNut(o)
		end
	end
end
function MOVE.acorn(self, o, dt)
	local e = o.from
	o.t -= dt
	if e.dead or o.t <= 0 then
		self:show("nutend", floor(o.x), floor(o.z))
		return true
	elseif not o.go then
		if o.t < NUT - 0.3 then
			for _, q in self.players do
				if not q.down and dist(o.x, o.z, q.x, q.z) < 3.6 then
					self:kickNut(o)
					break
				end
			end
		end
		return false
	end
	local d = dist(o.x, o.z, e.x, e.z)
	o.rot = atan2(e.x - o.x, e.z - o.z)
	local v = min(d, 62 * dt)
	o.x += sin(o.rot) * v
	o.z += cos(o.rot) * v
	for _, q in self:within(o.x, o.z, 2.5) do -- whoever is in the way falls over
		if not q.T.boss and (q.cool.nut or -9) < self.t then
			q.cool.nut = self.t + 0.6
			self:shove(q, sin(o.rot), cos(o.rot), 50, 0)
			self:hit(q, 40 * self:strength())
		end
	end
	if d < e.r + 2 and not e.dead then
		self:show("nuthit", floor(e.x), floor(e.z))
		self:hit(e, e.max * 0.025)
		return true
	end
	return false
end
local GROW = 4.5
function ACT.saplings(self, e, p) -- plants four of them around you. Stamp on them, or two zombies come out of each
	e.hold = 1.4
	table.insert(self.later, { t = 0.8, fn = function()
		local n = 0
		for _, o in self.props do
			n += o.k == "sapling" and 1 or 0
		end
		if e.dead or n > 4 then
			return
		end
		local a = self:rnd(0, TAU)
		for i = 1, 4 do
			local q, d = a + i / 4 * TAU, self:rnd(9, 14)
			local o = { x = clamp(p.x + sin(q) * d, -Data.HALF + 3, Data.HALF - 3), z = clamp(p.z + cos(q) * d, -Data.HALF + 3, Data.HALF - 3) }
			push(o, 3)
			table.insert(self.props, { id = self:id(), kind = Data.KIND_ID.sapling, k = "sapling", x = o.x, z = o.z, rot = self:rnd(0, TAU), s = 1, t = GROW, a = 0, from = e })
			self:show("sprout", floor(o.x), floor(o.z), 3.4, GROW)
		end
	end })
	return 3.6
end
function MOVE.sapling(self, o, dt)
	o.t -= dt
	o.a = clamp(floor((1 - o.t / GROW) * 100), 0, 100)
	local flat = o.from.dead -- the old tree is gone, and they wither
	for _, q in self.players do
		flat = flat or not q.down and dist(o.x, o.z, q.x, q.z) < 3.4
	end
	if flat then
		self:show("stamped", floor(o.x), floor(o.z))
		return true
	elseif o.t <= 0 then
		self:show("sprung", floor(o.x), floor(o.z))
		for i = 1, #self.foes < 125 and 2 or 0 do
			local at = { x = o.x + i * 2 - 3, z = o.z }
			push(at, 1.5)
			self:spawn(i == 1 and "walker" or "runner", at.x, at.z, { s = 0.9, hp = 1.3 }).rise = 0.4
		end
		return true
	end
	return false
end
-- Old Slobber
local LICK, STUCK = 40, 2
function ACT.tongue(self, e, p) -- one line. Whoever stands in it is pulled in. If nobody does, the tongue sticks to the street
	local a = atan2(p.x - e.x, p.z - e.z)
	e.hold, e.rot = 3.2, a
	self:warn("line", e.x, e.z, a, LICK, 0.8, function()
		if e.dead then
			return
		end
		local who, far = nil, LICK + 1
		for _, q in self.players do
			local dx, dz = q.x - e.x, q.z - e.z
			local along, side = dx * sin(a) + dz * cos(a), dx * cos(a) - dz * sin(a)
			if not q.down and q.safe <= 0 and along > -1 and along < far and abs(side) < 4.2 then
				who, far = q, along
			end
		end
		self:show("tongue", e.id, floor(a * 100) / 100, floor(who and far or LICK), who and who.id or 0)
		if not who then
			e.hold, e.stuck = STUCK, self.t + STUCK
			return
		end
		e.hold = 1.4
		local shield = who.bubble or who.shell
		self:hurtPlayer(who, e.T.dmg * 0.45)
		if not shield and not who.down then
			who.pull = { e = e, t = 0.6 }
		end
	end)
	return 3
end
function Sim:pulled(p, dt) -- your own device moves you (FX.tongue); this is the same rule for the numbers
	local q = p.pull
	local e = q.e
	local d = dist(p.x, p.z, e.x, e.z)
	q.t -= dt
	if e.dead or p.down or q.t <= 0 or d < e.r + 4 then
		p.pull, p.safe = nil, max(p.safe, 0.5) -- a moment to get away
		return
	end
	local v = min(75 * dt, d - e.r - 3.5) / d
	p.x += (e.x - p.x) * v
	p.z += (e.z - p.z) * v
end
function ACT.flop(self, e, p) -- up, and belly first onto the spot where you stood
	e.hold = 3
	local o = { x = p.x, z = p.z }
	push(o, e.r)
	e.rot = atan2(o.x - e.x, o.z - e.z)
	self:show("warn", "circle", floor(o.x * 10) / 10, floor(o.z * 10) / 10, 9.5, 0, 1.7)
	table.insert(self.later, { t = 0.7, fn = function()
		if not e.dead then
			e.air, e.tox, e.toz = 1, o.x, o.z
		end
	end })
	return 3.6
end
function Sim:belly(e) -- the landing, and a ring that rolls outwards. In the middle and far away it is safe
	e.hold = 1.5
	self:show("belly", floor(e.x), floor(e.z), 9.5)
	self:circle(e, e.x, e.z, 9.5, e.T.dmg)
	for i = 1, 10 do
		local a = i / 10 * TAU
		local x: number, z: number = e.x + sin(a) * 16, e.z + cos(a) * 16
		if abs(x) < Data.HALF and abs(z) < Data.HALF then
			self:warn("circle", x, z, 5.4, 0, 0.85, function()
				if i == 10 or i == 5 then
					self:show("wave", floor(e.x), floor(e.z), 21)
				end
				self:circle(e, x, z, 5.4, e.T.dmg * 0.8)
			end)
		end
	end
end
function ACT.spew(self, e, p) -- a fan of slime that stays for a while. Everybody in it is slow, zombies too
	local a = atan2(p.x - e.x, p.z - e.z)
	e.hold = 1.5
	for row = 0, 2 do
		local n = row == 0 and 2 or 3
		for i = 1, n do
			local q, d = a + (i - (n + 1) / 2) * (row == 0 and 0.8 or 0.62), 11 + row * 9
			local x: number, z: number = e.x + sin(q) * d, e.z + cos(q) * d
			if abs(x) < Data.HALF and abs(z) < Data.HALF then
				self:warn("circle", x, z, 5.5, 0, 0.8 + row * 0.14, function()
					if e.dead then
						return
					end
					self:show("slime", floor(x), floor(z), 5.5)
					self:circle(e, x, z, 5.5, e.T.dmg * 0.7)
					table.insert(self.props, { id = self:id(), kind = Data.KIND_ID.slime, k = "slime", x = x, z = z, rot = self:rnd(0, TAU), s = 1, t = 7 })
				end)
			end
		end
	end
	return 3.6
end

-- ---------- Late arrivals ----------
-- Zombies that turn up from level 27 on. ODD: every tick, returns the speed and the way to go. e.dizzy: sees stars, and takes triple damage
function Sim:toss(k, x, z, a, sp, dmg, life)
	self:throw(k, x, z, a, sp, dmg, life)
	local o = self.props[#self.props]
	o.t = 0
	return o
end
local function stars(e, dt) -- too dizzy to do anything
	if (e.dizzy or 0) <= 0 then
		return false
	end
	e.dizzy -= dt
	e.bite = max(e.bite, 0.3)
	return true
end
function Sim:daze(e, secs)
	e.dizzy = secs
	self:show("act", e.id, "dizzy", secs)
	self:show("stars", e.id, secs)
end
-- The courier puts down a box that ticks. Run there and stamp on it, or four small ones come out
local TICK = 6
function ODD.courier(self, e, p, d, a, dt, sp, lure)
	e.act -= dt
	if (e.hold or 0) > 0 then
		e.hold -= dt
		return 0, a
	end
	if e.act <= 0 and d < 30 and not lure then
		e.act = 9
		local n = 0
		for _, o in self.props do
			n += o.k == "ticker" and 1 or 0
		end
		if n < 3 then
			e.hold = 0.7
			self:show("act", e.id, "deliver", 0.7)
			local o = { x = e.x + sin(a) * 3, z = e.z + cos(a) * 3 }
			push(o, 3)
			table.insert(self.props, { id = self:id(), kind = Data.KIND_ID.ticker, k = "ticker", x = o.x, z = o.z, rot = 0, s = 1, t = TICK, a = 100 })
			self:show("ticker", floor(o.x), floor(o.z), 4, TICK)
		end
	end
	return sp * (e.act > 6 and -0.9 or d < 16 and -0.4 or d < 22 and 0 or 1), a -- delivers and runs
end
function MOVE.ticker(self, o, dt)
	o.t -= dt
	o.a = clamp(math.ceil(o.t / TICK * 100), 0, 100)
	for _, q in self.players do
		if not q.down and dist(o.x, o.z, q.x, q.z) < 4 then
			self:show("stamped", floor(o.x), floor(o.z))
			self:drop("coin", o.x, o.z)
			return true
		end
	end
	if o.t <= 0 then
		self:show("split", floor(o.x), floor(o.z))
		for i = 1, #self.foes < 125 and 4 or 0 do
			local at = { x = o.x + sin(i * 1.57) * 2, z = o.z + cos(i * 1.57) * 2 }
			push(at, 1.5)
			self:spawn("runner", at.x, at.z, { s = 0.78, hp = 1.3 }).rise = 0.4
		end
		return true
	end
end
-- The trolley racer: straight ahead, through everybody. If he hits a car or a tree he sees stars
function ODD.trolley(self, e, _, d, a, dt, sp, lure)
	if stars(e, dt) then
		return 0, e.rot
	end
	if e.ride then
		e.ride -= dt
		for _, q in self:within(e.x, e.z, e.r + 0.8) do
			if q ~= e and (q.cool[e.id] or -9) < self.t then
				q.cool[e.id] = self.t + 0.8
				self:shove(q, sin(e.rot) + (q.x - e.x) * 0.3, cos(e.rot) + (q.z - e.z) * 0.3, 60, 10 * self.L.hp)
				self:hit(q, 16 * self:strength())
			end
		end
		local bang = abs(e.x) > Data.HALF - e.r - 1 or abs(e.z) > Data.HALF - e.r - 1
		for _, b in BLOCKS do
			bang = bang or dist(e.x, e.z, b[1], b[2]) < b[3] + e.r + 0.4
		end
		if bang then
			e.ride, e.act = nil, 4
			self:show("crash", floor(e.x), floor(e.z))
			self:daze(e, 3.2)
			return 0, e.rot
		elseif e.ride <= 0 then
			e.ride, e.act = nil, self:rnd(3.5, 5)
		end
		return 40, e.rot
	elseif e.wind then
		e.wind -= dt
		if e.wind <= 0 then
			e.wind, e.ride = nil, 1.35
		end
		return 0, e.rot
	end
	e.act -= dt
	if e.act <= 0 and not lure and d > 3 and d < 32 then
		e.wind, e.rot = 1, a
		self:show("act", e.id, "trolley", 1)
		self:show("warn", "line", floor(e.x * 10) / 10, floor(e.z * 10) / 10, a, 54, 1)
		return 0, a
	end
	return sp, a
end
-- The poster man: a splash of glue in front of you, and it stays there. Everybody in it is slow, zombies too
function ODD.paster(self, e, p, d, a, dt, sp, lure)
	e.act -= dt
	if e.act <= 0 and d < 30 and not lure then
		e.act = 3.6
		local n = 0
		for _, o in self.props do
			n += o.k == "puddle" and 1 or 0
		end
		if n < 7 then
			self:show("act", e.id, "toss", 0.6)
			local go = (p.going or 0) > 3 and 8 or 0 -- where you are going, not where you are
			local o = { x = p.x + sin(p.way or 0) * go, z = p.z + cos(p.way or 0) * go }
			push(o, 5.5)
			self:warn("circle", o.x, o.z, 5.5, 0, 1.1, function()
				self:show("glue", floor(o.x), floor(o.z), 5.5)
				self:circle(CALM, o.x, o.z, 5.5, e.T.dmg)
				table.insert(self.props, { id = self:id(), kind = Data.KIND_ID.puddle, k = "puddle", x = o.x, z = o.z, rot = self:rnd(0, TAU), s = 1, t = 9 })
			end)
		end
	end
	return sp * (d < 15 and -0.5 or d < 22 and 0 or 1), a
end
function MOVE.puddle(self, o, dt)
	o.t -= dt
	for _, q in self.players do
		if dist(o.x, o.z, q.x, q.z) < 5.5 then
			q.slow = 0.25
		end
	end
	for _, q in self:within(o.x, o.z, 4) do
		q.glued = 0.3
	end
	return o.t <= 0
end
MOVE.slime = MOVE.puddle -- what Old Slobber leaves behind
-- The washing line: two zombies, and a line full of laundry between them. Beat one and it falls down
function BORN.washer(self, e)
	if #self.foes > 130 then
		return
	end
	local at = { x = e.x + 7, z = e.z }
	push(at, e.r)
	local o = self:spawn("washer", at.x, at.z, { mate = true, s = e.s })
	e.mate, o.mate, e.flank, o.flank = o, e, -1, 1
	self:show("rope", e.id, o.id)
end
function ODD.washer(self, e, p, d, a, dt, sp, lure)
	if stars(e, dt) then
		return 0, e.rot
	end
	local o = e.mate
	if not o then
		return sp, a
	elseif o.dead then
		e.mate = nil
		self:daze(e, 1.8)
		return 0, a
	end
	local m = dist(e.x, e.z, o.x, o.z)
	if d > 5 and not lure then -- one passes you on the left, the other on the right
		local sx, sz = cos(a) * 6 * e.flank, -sin(a) * 6 * e.flank
		a = atan2(p.x + sx - e.x, p.z + sz - e.z)
	end
	if m > 13 then -- wait for the other one, or catch up
		local far = dist(o.x, o.z, p.x, p.z) > d
		if m > 18 then
			a = atan2(o.x - e.x, o.z - e.z)
		end
		sp *= far and 0.35 or 1.3
	end
	if e.flank == 1 and o.rise <= 0 and not o.ice and m > 3 and m < 22 then
		for _, q in self.players do
			local u = ((q.x - e.x) * (o.x - e.x) + (q.z - e.z) * (o.z - e.z)) / (m * m)
			if not q.down and u > 0.1 and u < 0.9 and dist(q.x, q.z, e.x + (o.x - e.x) * u, e.z + (o.z - e.z) * u) < 1.7 and (e.snag or 0) < self.t then
				e.snag = self.t + 1.2
				self:show("snag", floor(q.x), floor(q.z))
				self:hurtPlayer(q, e.T.dmg)
			end
		end
	end
	return sp, a
end
-- The window cleaner: an ordinary zombie, until he is beaten. Then his ladder comes down, on you or on the others
function LAST.ladder(self, e)
	local p = self:nearestPlayer(e.x, e.z)
	local a = p and atan2(p.x - e.x, p.z - e.z) or e.rot
	local x, z, much = e.x, e.z, 45 * self:strength()
	self:show("ladder", floor(x * 10) / 10, floor(z * 10) / 10, a, 18, 1)
	self:warn("line", x, z, a, 18, 1, function()
		self:strip(CALM, x, z, a, 18, e.T.dmg)
		local had = {}
		for d = 2, 17, 5 do
			for _, q in self:within(x + sin(a) * d, z + cos(a) * d, 3.4) do
				if not had[q] then
					had[q] = true
					self:shove(q, cos(a), -sin(a), 30, 0)
					self:hit(q, much)
				end
			end
		end
	end)
end
-- The librarian: "Shh!" Whoever moves in her circle gets a fine. The other zombies are just as quiet
local SHH = { r = 19, notice = 1.2, quiet = 1.3 }
function ODD.hush(self, e, _, d, a, dt, sp, lure)
	e.act -= dt
	if (e.hold or 0) > 0 then
		e.hold -= dt
		return 0, a
	end
	if e.act <= 0 and d < 17 and not lure and self.t > (self.hushT or 0) then
		e.act, e.hold, self.hushT = 7, SHH.notice + SHH.quiet, self.t + 9 -- never two at the same time
		self:show("act", e.id, "hush", e.hold)
		self:show("hush", floor(e.x), floor(e.z), SHH.r, SHH.notice, SHH.quiet)
		self.shh = { x = e.x, z = e.z, r = SHH.r, to = self.t + e.hold }
		local x, z = e.x, e.z
		table.insert(self.later, { t = SHH.notice, fn = function()
			if e.dead then
				return
			end
			self.hushed = { e = e, x = x, z = z, from = self.t, to = self.t + SHH.quiet, fined = {} }
			for _, q in self:within(x, z, SHH.r) do
				if not q.T.boss then
					q.quiet = self.t + SHH.quiet
				end
			end
		end })
	end
	return sp * (d < 11 and -0.5 or d < 15 and 0 or 1), a
end
function LAST.hush(self, e) -- she is gone, and everybody may talk again
	for _, q in self.foes do
		q.quiet = nil
	end
	if self.hushed and self.hushed.e == e then
		self.hushed = nil
	end
	self:show("hushEnd")
end
-- ---------- Six more: a dog, a bin, a heap, an angler, balloons and a street lamp ----------
-- How far you get from here before there is a car, a tree or the end of the street
local function clearWay(x, z, a, len, r)
	local sx, sz, H = sin(a), cos(a), Data.HALF - r
	for d = 0, len, 0.5 do
		local px, pz = x + sx * d, z + sz * d
		if abs(px) > H or abs(pz) > H then
			return max(0, d - 0.5)
		end
		for _, b in BLOCKS do
			local dx, dz = px - b[1], pz - b[2]
			if dx * dx + dz * dz < (b[3] + r) ^ 2 and dx * sx + dz * sz < 0 then -- on the way in, not on the way out
				return max(0, d - 0.5)
			end
		end
	end
	return len
end
-- The mutt: three of them run circles around you. One at a time crouches, and jumps along the line. If it misses, it needs a moment
local POUNCE = { far = 17, wind = 0.75, sp = 44 }
function BORN.mutt(self, e)
	e.pack, e.way = { t = self.t + 2 }, self.rng:NextNumber() < 0.5 and 1 or -1
	for i = 1, #self.foes < 125 and 2 or 0 do
		local at = { x = e.x + sin(i * 2.1) * 4, z = e.z + cos(i * 2.1) * 4 }
		push(at, e.r)
		local o = self:spawn("mutt", at.x, at.z, { mate = true })
		o.pack, o.way = e.pack, e.way
	end
end
function ODD.mutt(self, e, p, d, a, dt, sp, lure)
	if stars(e, dt) then
		return 0, e.rot
	end
	if e.ride then
		e.ride -= dt
		e.bite = 0.5
		for _, q in self.players do
			if not e.fed and not q.down and dist(e.x, e.z, q.x, q.z) < e.r + 1.8 then
				e.fed = true
				self:hurtPlayer(q, e.T.dmg * (e.punch or 1))
			end
		end
		if e.ride <= 0 then
			e.ride, e.act = nil, self:rnd(2, 4)
			if not e.fed then
				self:daze(e, 1.7)
			end
			e.fed = nil
		end
		return POUNCE.sp, e.rot
	elseif e.wind then
		e.wind -= dt
		if dist(e.x, e.z, e.fromx, e.fromz) > 3 then -- kicked off its line
			e.wind, e.act = nil, 1.5
			self:daze(e, 1)
			return 0, e.rot
		elseif e.wind <= 0 then
			e.wind, e.ride = nil, POUNCE.far / POUNCE.sp
		end
		return 0, e.rot
	end
	local to = atan2(p.x - e.x, p.z - e.z)
	if lure or d > 19 then
		return sp, a
	end
	e.act -= dt
	if e.act <= 0 and self.t > e.pack.t and d < POUNCE.far - 2 then
		e.pack.t = self.t + 1.4
		e.wind, e.rot, e.fromx, e.fromz = POUNCE.wind, to, e.x, e.z
		self:show("act", e.id, "pounce", POUNCE.wind)
		self:show("warn", "line", floor(e.x * 10) / 10, floor(e.z * 10) / 10, floor(to * 100) / 100, POUNCE.far, POUNCE.wind)
		return 0, to
	end
	if (abs(e.x) > Data.HALF - 4 or abs(e.z) > Data.HALF - 4) and (e.turned or -9) < self.t then -- the street ends here: the other way round
		e.way, e.turned = -e.way, self.t + 2
	end
	return sp, to + e.way * (math.pi / 2 + clamp((11 - d) * 0.13, -1, 0.8))
end
-- The bin: hops nearer while you are far away, then stands there like any other bin. Come close and it bites; after that it hangs open for a while
local BIN = { near = 8, still = 16, wind = 0.6, open = 2.5, bite = 9 }
function BORN.gobbler(_, e)
	e.soft, e.wait = 0.2, 0
end
function ODD.gobbler(self, e, p, d, a, dt, sp, lure)
	if e.gape then
		e.gape -= dt
		e.bite = 0.3
		if e.gape <= 0 then
			e.gape, e.soft, e.wait = nil, 0.2, 1.5
		end
		return 0, e.rot
	elseif e.wind then
		e.wind -= dt
		if e.wind <= 0 then
			e.wind, e.gape, e.soft = nil, BIN.open, 1.6
			self:show("chomp", floor(e.x * 10) / 10, floor(e.z * 10) / 10, floor(e.rot * 100) / 100, BIN.bite)
			self:strip(e, e.x, e.z, e.rot, BIN.bite, e.T.dmg)
		end
		return 0, e.rot
	end
	e.soft = lure and 1 or 0.2 -- when it is after lemonade it forgets to stay shut
	if lure then
		return sp, a
	end
	e.bite = 0.3 -- a shut bin does not bite
	if d < BIN.near then
		e.wind, e.rot = BIN.wind, atan2(p.x - e.x, p.z - e.z)
		self:show("act", e.id, "gulp", BIN.wind)
		self:show("warn", "line", floor(e.x * 10) / 10, floor(e.z * 10) / 10, floor(e.rot * 100) / 100, BIN.bite, BIN.wind)
		return 0, e.rot
	end
	e.wait -= dt
	if e.wait > 0 then
		return 0, e.rot
	elseif d < BIN.still and e.wait > -0.05 then
		e.wait = -0.1
	elseif d < BIN.still and e.wait < -1.3 then -- hops a bit, and freezes again
		e.wait = self:rnd(1.6, 2.6)
	elseif d >= BIN.still then
		e.wait = -1.4 -- the moment you are near, it stops
	end
	return sp, a
end
-- The compost heap: falls apart into three small ones. Those are quick, and do not fall apart again
local CRUMB = nil
function LAST.heap(self, e)
	if e.bit then
		return
	end
	self:show("split", floor(e.x), floor(e.z))
	if not CRUMB then
		CRUMB = table.clone(Data.FOES.heap)
		CRUMB.dmg, CRUMB.xp, CRUMB.heavy = 6, 1, nil
	end
	for i = 1, #self.foes < 125 and 3 or 0 do
		local at = { x = e.x + sin(i * 2.1) * 2.4, z = e.z + cos(i * 2.1) * 2.4 }
		push(at, 1.4)
		local o = self:spawn("heap", at.x, at.z, { s = 0.52, hp = 0.14 })
		o.bit, o.T, o.rise, o.sp = true, CRUMB, 0.4, 13 * self:rnd(0.9, 1.1)
	end
end
-- The angler: throws his line along the mark and pulls you in. If there is nobody on it, he is busy winding it back
local CAST = { far = 26, wind = 0.95, reel = 2.2, pull = 13, secs = 0.4 }
function ODD.angler(self, e, p, d, a, dt, sp, lure)
	if (e.hold or 0) > 0 then
		e.hold -= dt
		if e.hold <= 0 then
			e.soft = nil
		end
		return 0, e.rot
	elseif e.wind then
		e.wind -= dt
		if e.wind > 0 then
			return 0, e.rot
		end
		e.wind, e.act = nil, 3.4
		local got, gd = nil, 99
		for _, q in self.players do
			local dx, dz = q.x - e.fromx, q.z - e.fromz
			local on, off = dx * sin(e.rot) + dz * cos(e.rot), dx * cos(e.rot) - dz * sin(e.rot)
			if not q.down and on > 0 and on < e.long + 1 and abs(off) < 3.6 and on < gd then
				got, gd = q, on
			end
		end
		if got and dist(e.x, e.z, e.fromx, e.fromz) < 3 then
			e.hold = 0.8
			self:show("act", e.id, "haul", 0.5)
			if got.safe <= 0 then
				self:tug(got, e)
			end
			self:hurtPlayer(got, e.T.dmg)
		else
			e.hold, e.soft = CAST.reel, 2
			self:show("act", e.id, "reel", CAST.reel)
			self:show("cast", e.id, floor((e.fromx + sin(e.rot) * e.long) * 10) / 10, floor((e.fromz + cos(e.rot) * e.long) * 10) / 10, CAST.reel)
		end
		return 0, e.rot
	end
	e.act -= dt
	if e.act <= 0 and d < CAST.far - 1 and d > 5 and not lure then
		local to = atan2(p.x - e.x, p.z - e.z)
		e.long = clearWay(e.x, e.z, to, CAST.far, 0.6) -- not through a car
		if e.long > d - 2 then
			e.wind, e.rot, e.fromx, e.fromz = CAST.wind, to, e.x, e.z
			self:show("act", e.id, "cast", CAST.wind)
			self:show("warn", "line", floor(e.x * 10) / 10, floor(e.z * 10) / 10, floor(to * 100) / 100, floor(e.long), CAST.wind)
			return 0, to
		end
		e.act = 0.6
	end
	return sp * (d < 14 and -0.5 or d < 20 and 0 or 1), a
end
-- Pulled along by the line, but never through a car or over the edge. p.put: where that ends; Main.server looks if the player got there
function Sim:tug(p, e)
	local a, d = atan2(e.x - p.x, e.z - p.z), dist(e.x, e.z, p.x, p.z)
	local len = clearWay(p.x, p.z, a, clamp(d - e.r - 3, 0, CAST.pull), 1.2)
	self:show("cast", e.id, floor(p.x * 10) / 10, floor(p.z * 10) / 10, CAST.secs, p.id)
	if len > 0.5 then
		local x, z = p.x + sin(a) * len, p.z + cos(a) * len
		p.tug, p.put = { x = x, z = z, t = CAST.secs }, nil
		self:show("tug", p.id, floor(x * 10) / 10, floor(z * 10) / 10, CAST.secs)
	end
end
function Sim:tugStep(p, dt)
	local q = p.tug
	if p.down or (p.dash or 0) > 0 then -- gets loose
		p.tug = nil
		return
	end
	local u = min(1, dt / max(q.t, dt))
	p.x += (q.x - p.x) * u
	p.z += (q.z - p.z) * u
	q.t -= dt
	if q.t <= 0.001 then
		p.tug, p.put = nil, q
	end
end
-- The balloon zombie: hangs above everything and lets water balloons fall. Half hurt, the balloons burst and it comes down
local WET = { r = 5, t = 1.25 }
function BORN.floaty(_, e)
	e.fly = true
end
function Sim:unfly(e)
	e.fly, e.act = nil, 9
	push(e, e.r)
	self:show("unfly", floor(e.x), floor(e.z))
	self:daze(e, 2.8)
end
function ODD.floaty(self, e, p, d, a, dt, sp, lure)
	if stars(e, dt) then
		return 0, e.rot
	elseif not e.fly then
		return sp * 0.75, a -- crawls
	end
	e.bite = 0.3 -- up there it cannot reach you
	e.act -= dt
	if e.act <= 0 and d < 22 and not lure then
		e.act = 3 + self:rnd(0, 0.8)
		local go = (p.going or 0) > 3 and 6 or 0
		local o = { x = p.x + sin(p.way or 0) * go, z = p.z + cos(p.way or 0) * go }
		push(o, 1)
		self:show("act", e.id, "toss", 0.6)
		self:show("wet", e.id, floor(o.x), floor(o.z), WET.t)
		self:warn("circle", o.x, o.z, WET.r, 0, WET.t, function()
			self:show("soak", floor(o.x), floor(o.z), WET.r)
			for _, q in self.players do
				if not q.down and dist(o.x, o.z, q.x, q.z) < WET.r then
					q.slow = max(q.slow or 0, 0.8)
					self:hurtPlayer(q, e.T.dmg)
				end
			end
		end)
	end
	return sp * (d < 7 and -0.5 or d < 10 and 0 or 1), a
end
function LAST.floaty(self, e)
	if e.fly then
		self:show("unfly", floor(e.x), floor(e.z))
	end
end
-- The street lamp: whoever walks in its light is tougher and quicker. Two lamps are not brighter than one
function Sim:lamps()
	local n = 0
	for _, e in self.foes do
		n += e.k == "lamppost" and not e.dead and 1 or 0
	end
	return n
end
function ODD.lamppost(self, e, _, _, a, dt, sp)
	e.act -= dt
	if e.act <= 0 then
		e.act = 0.2
		for _, q in self:within(e.x, e.z, LIGHT.r) do
			if q.k ~= "lamppost" and not q.T.boss then
				q.lit = self.t + 0.3
			end
		end
	end
	return sp, a
end
function LAST.lamppost(self, e)
	for _, q in self.foes do -- dark at once. In the light of another one it is back a moment later
		q.lit = nil
	end
	self:show("dark", floor(e.x), floor(e.z))
end
function Sim:mustStand(p) -- is this player in a quiet circle right now?
	local h = self.hushed
	return h ~= nil and self.t < h.to and not p.down and dist(p.x, p.z, h.x, h.z) < SHH.r
end
-- What happens around a player's feet. v: how fast you are walking
function Sim:feet(p, v, dt)
	p.going, p.slow = v, max(0, (p.slow or 0) - dt)
	if p.pull then
		self:pulled(p, dt)
	end
	local h = self.hushed
	if self:mustStand(p) and self.t > h.from + 0.3 and v > 5 and not h.fined[p.id] then -- a moment to stop, because messages take time
		p.noisy = (p.noisy or 0) + dt
		if p.noisy > 0.18 then
			h.fined[p.id], p.noisy = true, 0
			self:show("fine", floor(p.x), floor(p.z))
			self:hurtPlayer(p, h.e.T.dmg)
		end
	elseif not h or self.t > h.to then
		p.noisy = 0
	end
	if (p.brolly or 0) > 0 then
		p.brolly -= dt
		p.safe = max(p.safe, 0.2)
		for _, o in self.props do
			if o.dmg and not o.owner and not o.back and dist(o.x, o.z, p.x, p.z) < 6.5 + o.r then
				o.back, o.life, o.big = p.id, 1.6, nil
				local a = atan2(o.x - p.x, o.z - p.z)
				o.dx, o.dz, o.rot, o.sp = sin(a), cos(a), a, max(o.sp, 24) * 1.4
				self:show("s", "boing", floor(o.x), floor(o.z))
			end
		end
		for _, e in self:within(p.x, p.z, 5) do
			if (e.cool.brolly or -9) < self.t then
				e.cool.brolly = self.t + 0.5
				self:shove(e, e.x - p.x, e.z - p.z, 55, 8 * self.L.hp)
				self:hit(e, 14 * self:strength(), p)
			end
		end
	end
end
function Sim:returned(o, dt) -- something they threw is on its way back
	o.x += o.dx * o.sp * dt
	o.z += o.dz * o.sp * dt
	o.life -= dt
	for _, e in self:within(o.x, o.z, o.r + 0.5) do
		self:shove(e, o.dx, o.dz, 40, 0)
		self:hit(e, 45 * self:strength(), self.players[o.back])
		return true
	end
	return o.life <= 0 or abs(o.x) > Data.HALF or abs(o.z) > Data.HALF
end
-- Two more special moves
function SPECIAL.brolly(self, p)
	p.brolly = 3
	p.safe = max(p.safe, 0.3)
	self:show("brolly", p.id, 3)
	self:blast(p.x, p.z, 9, 24 * self:strength(), p, 70)
end
function SPECIAL.cheese(self, p) -- towards the biggest crowd
	local best, much = p.way or 0, 0
	for i = 0, 11 do
		local a, n = i / 12 * TAU, 0
		for d = 6, 34, 7 do
			for _, e in self:within(p.x + sin(a) * d, p.z + cos(a) * d, 4) do
				n += e.T.boss and 6 or e.elite and 3 or 1
			end
		end
		if n > much then
			best, much = a, n
		end
	end
	p.safe = max(p.safe, 0.3)
	self:show("s", "roll", floor(p.x), floor(p.z))
	self:own(p, "cheese", "cheese", p.x, p.z, { way = best, rot = best, far = 0, ran = {} })
end
function MOVE.cheese(self, o, dt, p)
	local v = 44 * dt
	if o.home then
		o.way = atan2(p.x - o.x, p.z - o.z)
		if dist(p.x, p.z, o.x, o.z) < 4 or o.far > 170 then
			self:show("puff", floor(o.x), floor(o.z), 4)
			return true
		end
	end
	o.x += sin(o.way) * v
	o.z += cos(o.way) * v
	o.far += v
	o.rot = o.way
	if not o.home and (o.far > 44 or abs(o.x) > Data.HALF - 4 or abs(o.z) > Data.HALF - 4) then
		o.home, o.ran = true, {} -- everybody gets it a second time
		self:show("s", "clang", floor(o.x), floor(o.z))
	end
	for _, e in self:within(o.x, o.z, 4.2) do
		if not o.ran[e] then
			o.ran[e] = true
			self:shove(e, sin(o.way) + (e.x - o.x) * 0.3, cos(o.way) + (e.z - o.z) * 0.3, 60, 10 * self.L.hp)
			self:hit(e, (e.T.boss and 90 or 62) * self:strength(), p)
		end
	end
end

-- ---------- One tick ----------
-- Head down, a line on the ground, and then straight ahead. True while that goes on
function Sim:bull(e, p, d, a, dt)
	if e.charge and e.charge > 0 then
		e.charge -= dt
		return true
	elseif e.wind then
		e.wind -= dt
		if e.wind <= 0 then
			e.wind, e.charge = nil, 0.55
		end
		return true
	end
	e.trick = (e.trick or self:rnd(1, 4)) - dt
	if e.trick <= 0 and d > 7 and d < 24 then
		e.trick, e.wind = self:rnd(5, 7), 0.85
		e.rot = atan2(p.x - e.x, p.z - e.z)
		self:show("act", e.id, "charge", 0.85)
		self:show("warn", "line", floor(e.x * 10) / 10, floor(e.z * 10) / 10, e.rot, 24, 0.85)
		return true
	end
	return false
end
function Sim:trick(e, p, d, a, dt) -- what elites do. True: it stands still or charges
	if e.trait == "dash" then
		return self:bull(e, p, d, a, dt)
	end
	e.hold = (e.hold or 0) - dt
	e.trick -= dt
	if e.trick <= 0 then
		if e.trait == "stomp" and d < 15 then
			e.trick, e.hold = 3.6, 1
			self:show("act", e.id, "shout", 1)
			self:warn("circle", e.x, e.z, 9, 0, 1, function()
				if not e.dead then
					self:show("slam", floor(e.x), floor(e.z), 9)
					self:circle(e, e.x, e.z, 9, e.T.dmg * 1.6)
				end
			end)
		elseif e.trait == "caller" and #self.foes < 125 then
			e.trick, e.hold = 7, 0.8
			self:show("act", e.id, "shout", 0.8)
			self:show("hype", floor(e.x), floor(e.z), 12)
			for i = 1, 5 do
				local o = { x = e.x + sin(i * 1.26) * 5, z = e.z + cos(i * 1.26) * 5 }
				push(o, 1.5)
				self:spawn("walker", o.x, o.z)
			end
		elseif e.trait == "bubble" then
			e.trick = 9
			if not e.bub then
				e.bub = e.max * 0.18
				self:show("bubble", e.id, true)
			end
		end
	end
	return e.hold > 0
end
function Sim:rage(e) -- half way down, a boss loses its temper
	e.angry, e.hold, e.act = true, 1.2, 1.6
	self:show("rage", e.id, e.T.boss)
	self:show("act", e.id, "shout", 1.1)
	self:warn("circle", e.x, e.z, 13, 0, 1.1, function()
		if e.dead then
			return
		end
		self:show("slam", floor(e.x), floor(e.z), 13)
		self:circle(e, e.x, e.z, 13, e.T.dmg)
		for i = 1, min(8, 125 - #self.foes) do -- friends come up around it
			local o = { x = e.x + sin(i * 0.785) * 9, z = e.z + cos(i * 0.785) * 9 }
			push(o, 1.5)
			self:spawn("walker", o.x, o.z)
		end
	end)
end
-- Keeps some room between them. Like `within`, but without making a list: this runs for every zombie, every tick
@native
function Sim:apart(e)
	local x, z, r, grid = e.x, e.z, e.r, self.grid
	local reach = r + 3
	for cx = floor((x - reach) / CELL), floor((x + reach) / CELL) do
		for cz = floor((z - reach) / CELL), floor((z + reach) / CELL) do
			local c = grid[cx * 1000 + cz]
			if c then
				for _, q in c do
					local far = r + q.r
					local ax, az = q.x - x, q.z - z
					if q ~= e and ax * ax + az * az < far * far and not q.dead and not q.under and not q.fly then
						local dx, dz = e.x - q.x, e.z - q.z
						local m = sqrt(dx * dx + dz * dz)
						local over = far - m
						if over > 0 then
							if m < 0.01 then
								dx, dz, m = self:rnd(-1, 1), 1, 1
							end
							e.x += dx / m * over * 0.5
							e.z += dz / m * over * 0.5
						end
					end
				end
			end
		end
	end
end
@native
function Sim:foeStep(e, dt)
	if e.rise > 0 then
		e.rise -= dt
		return
	end
	if (e.quiet or 0) > self.t then -- the librarian said so
		return
	end
	if e.ice then
		e.ice -= dt
		if e.ice <= 0 then
			e.ice = nil
		end
		return
	end
	if e.air then -- a frog in the middle of a jump
		e.air -= dt
		local step = min(1, dt / max(dt, e.air + dt))
		e.x += (e.tox - e.x) * step
		e.z += (e.toz - e.z) * step
		if e.air <= 0 then
			e.air = nil
			local f = e.flung
			if f then -- it did not mean to jump
				e.flung = nil
				self:land(e, f)
				return
			end
			if e.T.boss then
				self:belly(e)
				return
			end
			self:show("hop", floor(e.x), floor(e.z), 4.5)
			self:circle(e, e.x, e.z, 5, e.T.dmg * (e.elite and 1.5 or 1))
		end
		return
	end
	local p, d = self:nearestPlayer(e.x, e.z)
	if e.after and not e.after.down then -- a giant keeps after one of you
		p, d = e.after, dist(e.x, e.z, e.after.x, e.after.z)
	end
	local lure = false
	if not e.T.boss then
		for _, o in self.lures do -- a singing gnome is more interesting than you
			local m = dist(e.x, e.z, o.x, o.z)
			if m < 38 and not o.gone then
				p, d, lure = o, m, true
			end
		end
	end
	local job = self.job
	if job and job.k == "stand" and not e.T.boss and not lure and e.id % 2 == 0 then -- every second one wants lemonade
		local m = dist(e.x, e.z, job.x, job.z)
		if d > 7 and not e.thief then
			p, d, lure = job, max(0, m - 3.5), true
			if m < e.r + 5.5 and e.bite <= 0 and e.dance <= 0 and not e.under then
				e.bite = 0.9
				job.hits += (e.T.heavy and 3 or 1) * (e.elite and 2 or 1) * (e.punch or 1)
				job.calm = 3
			end
		end
	end
	local sp = self:hurry(e, e.sp * (1 + min(0.25, max(0, self.t) / 600)))
	if self.twist == "rush" and not e.T.boss then
		sp *= 1.2
	end
	if e.wet then
		e.wet -= dt
		if not e.T.boss then
			sp *= 0.7
		end
		if e.wet <= 0 then
			e.wet = nil
		end
	end
	if e.glued then
		e.glued -= dt
		sp *= e.T.boss and 1 or 0.5
		if e.glued <= 0 then
			e.glued = nil
		end
	end
	if e.lit then
		if e.lit > self.t then
			sp *= LIGHT.quick
		else
			e.lit = nil
		end
	end
	if e.hype then -- a coach is shouting at them
		e.hype -= dt
		sp *= 1.3
		if e.hype <= 0 then
			e.hype = nil
		end
	end
	if e.open then
		e.open -= dt
	end
	e.dance -= dt
	e.bite -= dt
	local fast = abs(e.vx) + abs(e.vz)
	if fast > 1 then
		e.x += e.vx * dt
		e.z += e.vz * dt
		local f = math.exp(-4.2 * dt)
		e.vx *= f
		e.vz *= f
		if e.skid > 0 and fast > 16 then
			for _, q in self:within(e.x, e.z, e.r) do
				if q ~= e and (q.cool[e.id] or -9) < self.t then
					q.cool[e.id] = self.t + 0.6
					self:hit(q, e.skid)
				end
			end
		end
	end
	if e.dance > 0 then
		e.rot += dt * 7
	elseif p and fast < 26 then
		local a = atan2(p.x - e.x, p.z - e.z)
		if not e.T.boss and not lure and not e.thief and not ODD[e.k] and e.k ~= "spitter" then
			local x, z = self:ahead(e, p, d)
			if x then
				a = atan2(x - e.x, z - e.z)
			end
		end
		if not e.T.boss and d > 9 and not e.trait then -- spread out on the way, runners the most
			a += e.side * (e.k == "runner" and 0.95 or 0.6) * min(1, (d - 9) / 20)
		end
		if e.trait and self:trick(e, p, d, a, dt) then
			sp = (e.charge or 0) > 0 and 40 or 0
			a = e.rot
		elseif e.k == "brute" and not e.trait and self.tier >= 9 and not lure and self:bull(e, p, d, a, dt) then
			sp = (e.charge or 0) > 0 and 36 or 0
			a = e.rot
		elseif e.thief then -- runs away from you, and turns before the end of the street
			local ax, az = (e.x - p.x) / max(d, 1) - (e.x / Data.HALF) ^ 3 * 1.6, (e.z - p.z) / max(d, 1) - (e.z / Data.HALF) ^ 3 * 1.6
			a = atan2(ax, az) + sin(self.t * 1.3) * 0.5
			sp = d < 34 and 17 or 5
		elseif e.T.boss then
			e.hold = (e.hold or 0) - dt
			if e.charge and e.charge > 0 then
				e.charge -= dt
				sp = 52
				a = e.rot
			elseif e.hold > 0 then
				sp = 0
				a = e.rot
			elseif not e.angry and e.hp < e.max * 0.5 then
				self:rage(e)
				sp = 0
			else
				if e.angry then
					sp *= 1.12
				end
				e.act -= dt
				if e.act <= 0 then
					local m = e.T.moves
					e.turn = (e.turn or 0) % #m + 1
					self:show("act", e.id, m[e.turn], WIND[m[e.turn]])
					e.act = ACT[m[e.turn]](self, e, p) * (e.angry and 0.72 or 1) * Data.HARD.pause
				end
			end
		elseif e.k == "spitter" then
			e.act -= dt
			if d < 32 then
				sp *= d < 20 and -0.4 or 0
				if e.act <= 0 then
					e.act = 2.6
					self:show("act", e.id, "spit", 0.5)
					for q = self.level > 40 and -1 or 0, self.level > 40 and 1 or 0 do -- three at once in overtime
						self:throw("glob", e.x, e.z, a + q * 0.3, 24, e.T.dmg * (self.level > 40 and 0.6 or 1), 2.4)
					end
				end
			end
		elseif e.k == "mole" then -- digs towards you, comes up close, digs again when you get away
			if e.under then
				sp = 15
				e.act -= dt
				if d < 6 or e.act <= 0 then
					e.under, e.rise, e.act = nil, 0.7, 3.5
				end
			else
				e.act -= dt
				if e.act <= 0 and d > 9 then
					e.under, e.act = true, 7
				end
			end
		elseif e.k == "coach" then
			e.act -= dt
			sp *= d < 16 and -0.7 or d < 24 and 0 or 1
			if e.act <= 0 then
				e.act = 2.2
				self:show("act", e.id, "shout", 0.7)
				self:show("hype", floor(e.x), floor(e.z), 17)
				for _, q in self:within(e.x, e.z, 17) do
					if q ~= e and not q.T.boss then
						q.hype = 2.4
					end
				end
			end
		elseif e.k == "gran" then -- slow, until you hurt her
			if e.mad then
				sp *= 3
			elseif e.hp < e.max * 0.6 then
				e.mad = true
				self:show("act", e.id, "shout", 0.6)
				self:show("mad", floor(e.x), floor(e.z))
			end
		elseif e.k == "cook" then
			e.act -= dt
			if d < 30 then
				sp *= d < 16 and -0.5 or d < 24 and 0 or 1
				if e.act <= 0 and not lure then
					e.act = 3.4
					self:show("act", e.id, "toss", 0.6)
					local x, z = p.x, p.z
					self:warn("circle", x, z, 4.6, 0, 1.2, function()
						self:show("splat", floor(x), floor(z), 4.6)
						for _, q in self.players do
							if not q.down and dist(x, z, q.x, q.z) < 4.6 then
								self:hurtPlayer(q, e.T.dmg)
							end
						end
					end)
				end
			end
		elseif e.k == "frog" then
			e.act -= dt
			if e.act <= 0 and d < 34 and d > 5 then
				e.act = 2.4 + self:rnd(0, 0.8)
				local far = min(d, 20)
				local o = { x = e.x + sin(a) * far, z = e.z + cos(a) * far }
				push(o, e.r)
				e.flung = nil
				e.air, e.tox, e.toz, e.rot = 0.95, o.x, o.z, a
				self:show("act", e.id, "leap", 0.95)
				self:show("warn", "circle", floor(o.x * 10) / 10, floor(o.z * 10) / 10, 4.5, 0, 0.95)
				return
			end
		elseif e.k == "sheet" then -- there, not there, there
			e.act -= dt
			if e.act <= 0 then
				e.under = not e.under or nil
				e.act = e.under and 1.7 or 2.6
			end
		elseif e.k == "nurse" then -- keeps behind the others and patches them up
			e.act -= dt
			sp *= d < 16 and -0.7 or d < 24 and 0 or 1
			if e.act <= 0 then
				e.act = 0.6
				local list = {}
				for _, q in self:within(e.x, e.z, 16) do
					if q ~= e and not q.dead and not q.under and not q.T.boss and q.hp < q.max * 0.9 and #list < 5 then
						table.insert(list, q)
					end
				end
				if #list > 0 then -- only when somebody needs it
					e.act = 3
					self:show("act", e.id, "heal", 0.7)
					for _, q in list do
						q.hp = min(q.max, q.hp + q.max * 0.4)
						self:show("heal", floor(q.x), floor(q.z), floor(e.x), floor(e.z))
					end
				end
			end
		elseif ODD[e.k] then
			sp, a = ODD[e.k](self, e, p, d, a, dt, sp, lure)
		elseif e.k == "bomber" then
			if e.fuse then
				e.fuse -= dt
				sp = 0
				if e.fuse <= 0 then
					e.dead = true
					self:show("pop", e.id)
					self:explode(e.x, e.z, 8.5, 20 * self.L.hp, nil, e.T.dmg)
					return
				end
			elseif d < 6 then
				e.fuse = 0.75
				self:show("act", e.id, "fuse", 0.75)
				self:show("warn", "circle", floor(e.x * 10) / 10, floor(e.z * 10) / 10, 8.5, 0, 0.75)
			end
		end
		e.rot = a
		if d > e.r + 1 or sp < 0 or (e.charge or 0) > 0 or e.ride then
			e.x += sin(a) * sp * dt
			e.z += cos(a) * sp * dt
		end
		if d < e.r + 2 and e.bite <= 0 and e.k ~= "bomber" and not e.under and not lure and not e.thief then
			e.bite = 0.8
			self:hurtPlayer(p, e.T.dmg * (e.elite and 1.5 or 1) * (e.punch or 1) * (e.T.boss and 1 or Data.HARD.bite))
		end
	end
	if e.fly then -- over the cars and over the others
		local H = Data.HALF - e.r
		e.x, e.z = clamp(e.x, -H, H), clamp(e.z, -H, H)
		return
	end
	if not e.T.boss and not e.under then
		self:apart(e)
	end
	push(e, e.r * 0.8)
end

function Sim:setTwist(T, mix)
	self.twist, self.twistName = T.k, T.name
	self.twists[T.k] = true
	self:show("twist", T.name, T.text)
	mix.bomber = T.k == "fuses" and 5 or mix.bomber
	if T.k == "big" then
		self.eliteT = 2
	elseif T.k == "vans" then
		self.vanT = 2
	end
end
function Sim:party(dt)
	self.disco = (self.disco or 0) - dt
	if self.twist == "disco" and self.disco <= 0 then
		self.disco = 8
		for _, e in self.foes do
			if not e.dead and not e.under and not e.T.boss then
				e.dance = 2.2
			end
		end
		self:show("say", "Everybody dance")
		self:show("s", "bags", 0, 0)
	end
end
function Sim:night(dt) -- a new minute: more of everything, and another twist
	local L, m = self.L, floor(self.t / 60)
	self:party(dt)
	if m <= self.minute then
		return
	end
	self.minute = m
	self.tier = 4 + m * 2
	L.alive, L.dmg, L.hp = min(84, 38 + m * 9), 1 + m * 0.34, 1.15 + m * 0.4
	L.mix = { walker = 4, runner = 1.5 + m * 0.4 }
	for _, q in Data.NIGHT_MIX do
		if m >= q[1] then
			L.mix[q[2]] = q[3]
		end
	end
	local new
	repeat
		new = Data.TWISTS[self.rng:NextInteger(1, #Data.TWISTS)]
	until new.k ~= self.twist
	self:setTwist(new, L.mix)
	if m % 2 == 0 and not self.boss then
		local kind = Data.NIGHT_BOSSES[(m // 2 - 1) % #Data.NIGHT_BOSSES + 1]
		local two = m // 2 > #Data.NIGHT_BOSSES and Data.DUOS[(m // 2 - 1) % #Data.DUOS + 1] -- everybody has had a turn: from now on they come in pairs
		L.bossHp = 2300 * Data.moveScale(self.t)
		local x, z = self:spot(30, 40)
		self.boss = self:spawn(two and two[1] or kind, x, z)
		if two then
			self:partner(two[2])
		end
		self:show("boss", self.boss.T.boss .. (self.pal and ` and {self.pal.T.boss}` or ""))
	end
end
function Sim:partner(kind) -- two bosses at once, each with a bit more than half the health
	local x, z = self:spot(30, 40)
	self.pal = self:spawn(kind, x, z)
	self.pal.act = 4 -- they take turns
	for _, e in { self.boss, self.pal } do
		e.hp, e.max = e.hp * 0.55, e.max * 0.55
		e.T = table.clone(e.T) -- and three quarters of the punch
		e.T.dmg *= 0.75
	end
end

-- A crowd arrives together, and not always in the same way
local SHAPES = { "wall", "ring", "sides", "line", "band" }
function Sim:horde()
	local p = self:nearestPlayer(0, 0)
	if not p then
		return
	end
	local a, k = self:rnd(0, TAU), self:pickKind()
	if k ~= "walker" and k ~= "bomber" then
		k = "runner"
	end
	local shape
	repeat
		shape = self.tier < 4 and "wall" or SHAPES[self.rng:NextInteger(1, #SHAPES)]
	until shape ~= self.lastShape or shape == "wall"
	self.lastShape = shape
	local n = floor(14 + min(self.tier, 40) * 0.85)
	self:show("say", shape == "ring" and "They are all around you!" or shape == "sides" and "From both sides!" or shape == "line" and "Here comes a parade" or shape == "band" and "The coach brought a team" or "Here comes a crowd")
	for i = 1, n do
		local q: number, far: number = a + (i % 6 - 2.5) * 0.11, 46 + i // 6 * 4
		if shape == "ring" then -- with one way out
			q, far = a + 0.45 + i / n * (TAU - 0.9), 36
		elseif shape == "sides" then
			q += i % 2 * math.pi
		elseif shape == "line" then
			q, far = a + sin(i * 0.5) * 0.12, 36 + i * 2.4
		end
		local o = { x = clamp(p.x + sin(q) * far, -Data.HALF + 2, Data.HALF - 2), z = clamp(p.z + cos(q) * far, -Data.HALF + 2, Data.HALF - 2) }
		push(o, 2)
		local e = self:spawn(shape == "band" and i == 1 and "coach" or shape == "band" and self.tier >= 9 and i <= 3 and "brute" or k, o.x, o.z)
		if shape == "line" then
			e.side = 0
		end
	end
end

-- The jobs of a level: lanterns to light, a van to push, a stand to guard. self.job is the thing it is about
function Sim:jobStep(dt)
	local L, job = self.L, self.job
	-- Nobody should be at it for much longer than two minutes: after a while the neighbours lend a hand. Somebody still has to be there
	local late = (L.goal == "light" or L.goal == "push") and self.t - 65 or 0
	local help = clamp(late / 20, 0, 2.5)
	if help > 0 and not self.helping then
		self.helping = true
		self:show("say", L.goal == "push" and "The neighbours help you push!" or "The neighbours bring matches!")
	end
	if L.goal == "light" then
		if not job then
			local o = { x = 0, z = 0 }
			o.x, o.z = self:spot(22, 38)
			o.x, o.z = clamp(o.x, -78, 78), clamp(o.z, -78, 78)
			push(o, 5)
			self.job = { id = self:id(), kind = Data.KIND_ID.lantern, k = "lantern", x = floor(o.x), z = floor(o.z), rot = 0, s = 1, a = 0, r = 10, on = 0 }
			table.insert(self.props, self.job)
			return
		end
		local near = 0
		for _, p in self.players do
			if not p.down and dist(p.x, p.z, job.x, job.z) < job.r then
				near += 1
			end
		end
		if near > 0 then
			job.on += dt * (1 + (near - 1) * 0.25 + help)
		end
		job.u = min(1, job.on / 10)
		job.a = floor(job.u * 100)
		if job.u >= 1 then
			self.done += 1
			self:show("lit", job.x, job.z)
			self:drop(self.done % 2 == 1 and "toolbox" or "meal", job.x, job.z + 5)
			for _, e in self:within(job.x, job.z, 34) do -- so bright that they dance
				if not e.T.boss and not e.under then
					e.dance = 3
				end
			end
			if self.done < L.need then
				self:show("say", self.done == L.need - 1 and "One lantern left" or `{L.need - self.done} lanterns left`)
			end
			self.job = nil -- it stays on the street, lit
		end
	elseif L.goal == "push" then
		if not job then
			local p = self:nearestPlayer(0, 0)
			local way = self.half and self.half.way or p and p.z > 0 and -1 or 1
			self.job = { id = self:id(), kind = Data.KIND_ID.van, k = "job", x = 0, z = way * (self.done - Data.PUSH / 2), way = way, rot = way > 0 and 0 or math.pi, s = 1, a = 0, r = 13, u = 0 }
			table.insert(self.props, self.job)
			return
		end
		local near = 0
		for _, p in self.players do
			if not p.down and dist(p.x, p.z, job.x, job.z) < job.r then
				near += 1
			end
		end
		job.a = near > 0 and 1 or 0
		if near > 0 and self.done < L.need then
			local go = min(L.need - self.done, 2.7 * (1 + (near - 1) * 0.2 + help * 0.5) * dt)
			self.done += go
			job.z += job.way * go
			local quarter = floor(self.done / L.need * 4)
			if quarter > (job.quarter or 0) then
				job.quarter = quarter
				if quarter < 4 then
					self:show("say", quarter == 2 and "Half way there" or quarter == 3 and "Nearly home" or "The van radio comes on!")
					for _, e in self:within(job.x, job.z, 30) do -- and what a tune
						if not e.T.boss and not e.under then
							e.dance = 3
						end
					end
					self:drop(quarter == 2 and "toolbox" or "meal", job.x + 7, job.z)
				end
			end
		end
		job.u = self.done / L.need
		for _, e in self:within(job.x, job.z, 5) do -- nobody walks through it
			local dx, dz = e.x - job.x, e.z - job.z
			local m = max(0.1, sqrt(dx * dx + dz * dz))
			e.x, e.z = job.x + dx / m * (5 + e.r), job.z + dz / m * (5 + e.r)
		end
	elseif L.goal == "guard" then
		if not job then
			local hp = Data.STAND_HP * (1 + (self:crowd() - 1) * 0.7)
			self.job = { id = self:id(), kind = Data.KIND_ID.stand, k = "stand", x = 0, z = 0, rot = 0, s = 1, a = 100, r = 16, hp = hp, max = hp, u = 0, calm = 0, hits = 0 }
			table.insert(self.props, self.job)
			return
		end
		local fast = Data.HARD.stand
		job.hp -= min(job.hits, fast * dt) -- however many there are, it takes them a while
		job.hits = max(0, min(job.hits, fast) - fast * dt)
		job.calm -= dt
		if job.calm <= 0 then -- somebody repairs it when it is quiet
			job.hp = min(job.max, job.hp + job.max * 0.02 * dt)
		end
		job.a = clamp(math.ceil(job.hp / job.max * 100), 0, 100)
		if job.a < 50 and not job.told then
			job.told = true
			self:show("say", "The stand needs you!")
		end
		job.u = clamp(self.t / L.need, 0, 1)
		if job.hp <= 0 then
			self:show("boom", job.x, job.z, 10)
			self:show("say", "The stand is broken")
			self:finish(false)
		end
	end
end
function Sim:aim() -- where to go, for the arrow and the circle
	local j = self.job
	return j and { x = j.x, z = j.z, r = j.r, u = j.k ~= "stand" and j.u or nil, bad = j.k == "stand" and j.a < 40 } or nil
end

function Sim:director(dt)
	local L, t = self.L, self.t
	if L.goal == "night" then
		self:night(dt)
	elseif self.daily then
		self:party(dt)
		local one, two = Data.daily(self.daily)
		if not self.twist then
			self:setTwist(one, L.mix)
		elseif t > L.need / 2 and self.twist ~= two.k then
			L.mix.bomber = one.k == "fuses" and 0.5 or L.mix.bomber
			self:setTwist(two, L.mix)
		end
	end
	if L.twist and not self.twist then
		self:setTwist(Data.twist(L.twist), L.mix)
	end
	if L.extra and self.twist ~= L.extra and self:progress() > 0.5 then -- an encore brings a second rule half way
		L.mix.bomber = self.twist == "fuses" and 0.5 or L.mix.bomber
		self:setTwist(Data.twist(L.extra), L.mix)
	end
	if L.twist == "disco" or L.extra == "disco" then
		self:party(dt)
	end
	self:jobStep(dt)
	if not self.last and L.goal ~= "boss" and L.goal ~= "night" and self:progress() > 0.8 then -- everybody at once
		self.last, self.hordeT = true, 0
		self:show("say", "Last push!")
	end
	local grow = clamp(0.4 + t / 55, 0.4, 1) * (self.last and 1.15 or 1) * ((self.riskT or 0) > 0 and 1.5 or 1) * (self.twist == "tiny" and 1.35 or self.twist == "giant" and 0.6 or 1)
	local want = min(120, L.alive * grow * self:crowd())
	self.spawnT -= dt
	if #self.foes < want and self.spawnT <= 0 then
		self.spawnT = 0.09 / self:crowd()
		for _ = 1, #self.foes < want * 0.5 and 2 or 1 do
			local x, z = self:spot(34, 56, self:rnd(0, 1) < Data.HARD.front * (1 - self:soft()))
			self:spawn(self:pickKind(), x, z)
		end
	end
	self.eliteT -= dt
	if self.eliteT <= 0 and not self.boss then
		self.eliteT = self.twist == "big" and 9 or L.goal == "hunt" and 11.5 or 32
		local n = 0
		for _, e in self.foes do
			n += e.elite and not e.dead and 1 or 0
		end
		if n < 3 then -- never a whole gang of them
			local x, z = self:spot(34, 48)
			self:elite(x, z)
		end
	end
	self.crateT -= dt
	if self.crateT <= 0 then
		self.crateT = 16
		local x, z = self:spot(22, 40)
		self:drop("crate", x, z)
	end
	self:favours(dt)
	self.vanT -= dt
	if self.vanT <= 0 then
		self.vanT = self.twist == "vans" and 8 or 52
		self:callVan()
	end
	self.surpriseT -= dt
	if self.surpriseT <= 0 then
		self.surpriseT = 36
		self:surprise()
	end
	self.hordeT -= dt
	if self.hordeT <= 0 then
		self.hordeT = 38
		self:horde()
	end
	if L.goal == "boss" and not self.boss and not self.met and t >= L.at then
		self.met = true
		local x, z = self:spot(30, 40)
		self.boss = self:spawn(L.boss, x, z)
		if L.duo then
			self:partner(L.duo)
		end
		self:show("boss", self.boss.T.boss .. (self.pal and ` and {self.pal.T.boss}` or ""))
	end
end

function Sim:finish(won)
	if self.over then
		return
	end
	self.over, self.won = true, won
	if won then
		for _, p in self.players do -- a dare still going on counts
			p.risk = p.risk and 0
		end
		self:wildStep(0)
		for _, e in self.foes do
			if not e.dead then
				e.dead = true
				self:show("pop", e.id)
			end
		end
	end
end

-- How far along the goal is: 0 to 1, and what to write
function Sim:progress()
	local L = self.L
	if L.goal == "survive" then
		return clamp(self.t / L.need, 0, 1), `{max(0, math.ceil(L.need - max(0, self.t)))}s left` .. (self.daily and self.twistName and `  {self.twistName}` or "")
	elseif L.goal == "kills" then
		local need = floor(L.need * self:crowd()) -- a bigger team has more to do
		return min(1, self.done / need), `{min(self.done, need)} / {need} cleared`
	elseif L.goal == "hunt" then
		return min(1, self.done / L.need), `{min(self.done, L.need)} / {L.need} elites`
	elseif L.goal == "light" then
		return min(1, (self.done + (self.job and self.job.u or 0)) / L.need), `{self.done} / {L.need} lanterns`
	elseif L.goal == "push" then
		return min(1, self.done / L.need), self.job and self.job.a == 0 and "Go to the van" or `{floor(self.done / L.need * 100)}% of the way`
	elseif L.goal == "guard" then
		return clamp(self.t / L.need, 0, 1), `{max(0, math.ceil(L.need - max(0, self.t)))}s left  Stand {self.job and self.job.a or 100}%`
	elseif L.goal == "night" and not self.boss then
		local t = max(0, self.t)
		return t % 60 / 60, Data.clock(floor(t)) .. (self.twistName and `  {self.twistName}` or "")
	elseif self.boss then
		local b, q = self.boss, self.pal
		if q then
			return clamp((b.hp + q.hp) / (b.max + q.max), 0, 1), `{b.T.boss} and {q.T.boss}`
		end
		return clamp(b.hp / b.max, 0, 1) * (self.L.duo and 0.5 or 1), b.T.boss
	end
	return clamp(self.t / L.at, 0, 1), `Boss in {max(0, math.ceil(L.at - max(0, self.t)))}s`
end

function Sim:step(dt)
	self.numbers = 0
	BLOCKS = self.map.blocks
	self.t += dt
	self:gridUp()
	if self.over then
		return
	end
	self:wildStep(dt)
	self:keepHalf()
	self.streakT -= dt
	if self.streakT <= 0 then
		self.streak = 0
	end
	for _, p in self.players do
		p.safe -= dt
		p.hurt -= dt
		p.kickT -= dt
		local mx, mz = p.x - p.px, p.z - p.pz -- which way you are walking, for the skateboard
		local going = mx * mx + mz * mz > 0.09 and mx * mx + mz * mz < 25
		if going then
			p.way = atan2(mx, mz)
			self:count(p, "walk", sqrt(mx * mx + mz * mz) / 3)
		end
		self:perkStep(p, dt, going)
		if p.tug then
			self:tugStep(p, dt)
		end
		p.px, p.pz = p.x, p.z
		self:feet(p, sqrt(mx * mx + mz * mz) / dt, dt)
		self:campStep(p, dt)
		if p.dash and p.dash > 0 then
			p.dash -= dt
			p.safe = max(p.safe, 0.3)
			for _, e in self:within(p.x, p.z, 5.5) do
				if not p.ran[e] then
					p.ran[e] = true
					self:shove(e, sin(p.way or 0) + (e.x - p.x) * 0.2, cos(p.way or 0) + (e.z - p.z) * 0.2, 80, 12 * self.L.hp)
					self:hit(e, 30 * self:strength(), p)
				end
			end
		end
		if p.down then -- a friend standing next to you gets you back up
			local help = false
			for _, q in self.players do
				if not q.down and not p.quit and (q.idle or 0) < Data.HARD.long and dist(p.x, p.z, q.x, q.z) < 7 then -- a whole team that never moves cannot keep itself up
					help = true
				end
			end
			p.up = clamp(p.up + (help and dt / 2.5 or -dt / 6), 0, 1)
			if p.up >= 1 then
				p.down, p.hp, p.safe, p.up = false, p.max * 0.4, 2.5, 0
				self:show("up", p.id)
			end
		else
			p.hp = min(p.max, p.hp + p.max * p.st.regen * dt)
		end
	end
	if self.t > 0 then
		self:director(dt)
	end
	for i = #self.later, 1, -1 do
		local l = self.later[i]
		l.t -= dt
		if l.t <= 0 then
			table.remove(self.later, i)
			self:run(l)
		end
	end
	for _, p in self.players do
		self:weapons(p, dt)
		self:bagStep(p, dt)
	end
	local keep = {}
	local props = self.props
	self.scan = props
	self.props = {} -- anything dropped or fired during this loop lands in the new list
	for _, o in props do
		local gone
		if o.loot then
			gone = self:loot(o, dt)
		else
			local p = o.owner and self.players[o.owner]
			if o.owner and (not p or (o.life and o.life <= 0)) then
				gone = true
			else
				self.blame = o.by_
				gone = MOVE[o.k](self, o, dt, p)
				self.blame = nil
			end
		end
		o.gone = gone and true or nil
		if not gone then
			table.insert(keep, o)
		end
	end
	for _, o in self.props do
		table.insert(keep, o)
	end
	self.props, self.scan = keep, nil
	for i = #self.lures, 1, -1 do
		if self.lures[i].gone then
			table.remove(self.lures, i)
		end
	end
	for _, e in self.foes do
		if not e.dead then
			self:foeStep(e, dt)
		end
	end
	for i = #self.foes, 1, -1 do
		if self.foes[i].dead then
			self.foes[i] = self.foes[#self.foes]
			self.foes[#self.foes] = nil
		end
	end
	if self:alive() == 0 and not (self.wait and self.wait()) then -- wait: someone may still get back up
		self:finish(false)
	elseif self.L.goal ~= "boss" and self.L.goal ~= "night" and self:progress() >= 1 then
		self:finish(true)
	end
end

-- Everything a client needs to draw
function Sim:snapshot()
	local out = {}
	for _, e in self.foes do
		if not e.dead then
			e.a = e.under and 127 or e.ice and 101 + floor(clamp(e.hp / e.max, 0, 1) * 25) or clamp(math.ceil(e.hp / e.max * 100), 1, 100) + (e.dance > 0 and 128 or 0)
			table.insert(out, e)
		end
	end
	for _, o in self.props do
		if not o.hidden then
			table.insert(out, o)
		end
	end
	return out
end

require(script.Parent.Crew)(Sim)
require(script.Parent.Camp)(Sim, { data = function()
	return Data
end })
require(script.Parent.Feel)(Sim)
require(script.Parent.Fun)(Sim, { SURPRISE = SURPRISE, data = function()
	return Data
end })
require(script.Parent.Giants)(Sim, { ACT = ACT, WIND = WIND, push = push, data = function()
	return Data
end })
return Sim
