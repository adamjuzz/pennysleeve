-- The giant boss, played by a team of bots. Run ./build.sh first.
-- lune run test/giant                 the check: teams that play well win about half to two thirds of their first tries, teams that stand still never
-- lune run test/giant LEVEL PLAYERS TRIES [still|solo|nolure|noplates]    one line for one team, to try numbers. TUNE="front=0.4 dazed=7" changes Sim.GIANT
local process = require("@lune/process")
local Fake = require("./fake")
local F = Fake.new({})
local Shared, SSS = F.place:GetService("ReplicatedStorage").Shared, F.place:GetService("ServerScriptService")
local Data, Progress, Giant = F.use(Shared.Data), F.use(Shared.Progress), F.use(Shared.Giant)
local Sim = F.use(SSS.Sim)
Sim.init(Data)
for k, v in (process.env.TUNE or ""):gmatch("(%w+)=([%d.]+)") do Sim.GIANT[k] = tonumber(v) end
for env, list in { HP = Sim.GIANT.hp, DMG = Sim.GIANT.dmg } do -- HP=4 or HP=4,5,5,5,5,5
	local l = (process.env[env] or ""):split(",")
	for i in list do list[i] = tonumber(l[i] or l[1]) or list[i] end
end
if process.env.POWER then Sim.GIANT.power = { { 5, tonumber(process.env.POWER) }, { 60, tonumber(process.env.POWER) } } end

-- Somebody who has won `lv` levels the way a player does: every level on the second try, and everything spent
local function profile(lv, luck)
	local clock, rng = 1.8e9, F.env.Random.new(lv * 7 + luck * 1000)
	local P, A = Progress.clean(nil, clock), Progress.ACT
	local function spend()
		A.gift(P, nil, clock) A.patrol(P, nil, clock)
		for i = 1, 3 do A.quest(P, i, clock) end
		while A.open(P, "gold", clock, rng) do end
		while A.open(P, "wood", clock, rng) do end
		A.mergeall(P)
		local best = {}
		for _, g in P.gear do
			local s = Progress.GEAR[g.k].slot
			if not best[s] or Progress.stat(g) + g.q / 1000 > Progress.stat(best[s]) + best[s].q / 1000 then best[s] = g end
		end
		for _, g in best do A.wear(P, g.id) end
		repeat
			local did = A.talent(P) ~= nil
			local i = Progress.talents.waiting(P)
			while i do A.pick(P, Progress.TALENTS[i].pick[rng:NextInteger(1, 2)].k) i = Progress.talents.waiting(P) end
			for _, s in Progress.SLOTS do if best[s] and A.up(P, best[s].id) then did = true end end
		until not did
	end
	for n = 1, lv - 1 do
		for _, won in { false, true } do Progress.finish(P, { level = n, won = won, done = 0.6, coins = 60, coinMult = 1 + Progress.power(P).coin, kills = 200 + n * 15, hp = 0.6 }, clock, rng) clock += 3000 end
		spend()
	end
	return P
end

local function length(x, z) return math.sqrt(x * x + z * z) + 0.01 end
local function value(b)
	local v = 0
	for _, o in b.items do v += o.type == "evo" and 9 or o.type == "weapon" and 2 * o.n + (o.to > o.n and 1 or 0) or 1.4 end
	return v
end
-- Where a good player walks. They see a warning 0.35 s late, think five times a second, and know the three rules of the fight
local function steer(s, p, marks, how)
	local ax, az = -p.x * 0.004, -p.z * 0.004
	local boss = s.boss and s.boss.giant and not s.boss.dead and s.boss or nil
	for _, e in s.foes do
		if e.under or e == boss then continue end
		local dx, dz = p.x - e.x, p.z - e.z
		local d = length(dx, dz)
		if d < 20 + e.r then local w = ((22 + e.r - d) / 14) ^ 2 / d ax += dx * w az += dz * w end
	end
	for _, o in s.props do
		if o.dmg and not o.owner then local dx, dz = p.x - o.x, p.z - o.z if length(dx, dz) < 11 then ax += -o.dz * 2 az += o.dx * 2 end end
	end
	for _, m in marks do
		if s.t < m.seen or s.t > m.t + 0.05 then continue end
		if m.kind == "circle" then
			local dx, dz = p.x - m.x, p.z - m.z
			local d = length(dx, dz)
			if d < m.a + 1.5 then ax += dx / d * 4 az += dz / d * 4 end
		else
			local dx, dz, sn, cs = p.x - m.x, p.z - m.z, math.sin(m.a), math.cos(m.a)
			local along, side = dx * sn + dz * cs, dx * cs - dz * sn
			if along > -2 and along < m.b + 2 and math.abs(side) < 6 then local q = side < 0 and -3 or 3 ax += cs * q az -= sn * q end
		end
	end
	local function go(x, z, pull)
		local dx, dz = x - p.x, z - p.z
		local d = length(dx, dz)
		if d > 1.5 then ax += dx / d * pull az += dz / d * pull end
	end
	if p.bags then
		local best, bv = nil, -1
		for _, b in p.bags.list do local v = value(b) if v > bv then best, bv = b, v end end
		go(best.x, best.z, 1.3)
	else
		for _, o in s.props do
			if o.loot and (o.k ~= "meal" or p.hp < p.max * 0.8) and length(o.x - p.x, o.z - p.z) < 30 then go(o.x, o.z, 1) break end
		end
	end
	for _, q in s.players do -- a friend is down
		if q.down and q ~= p and p.hp > p.max * 0.3 and length(q.x - p.x, q.z - p.z) < 60 then go(q.x, q.z, length(q.x - p.x, q.z - p.z) > 5 and 2 or 0) end
	end
	if boss then
		local dx, dz = p.x - boss.x, p.z - boss.z
		local d = length(dx, dz)
		if d < boss.r + 8 then local w = ((boss.r + 10 - d) / 5) ^ 2 ax += dx / d * w az += dz / d * w end
		local plates = s.giant.plates
		if plates and how ~= "noplates" then -- everybody takes the one that is nearest to them and not taken by a friend
			local best, far = nil, 1e9
			for i, o in plates do
				local mine, taken = length(o.x - p.x, o.z - p.z), false
				for _, q in s.players do if q ~= p and not q.down and length(o.x - q.x, o.z - q.z) < 5 then taken = true end end
				if not taken and (not o.down or mine < 6) and mine < far then best, far = o, mine end
			end
			if best then go(best.x, best.z, 3) end
		elseif boss.after == p and s:alive() > 1 then -- it is after me: run round the street, so its back is towards the others
			local a = math.atan2(p.x, p.z) + 0.5
			go(math.sin(a) * 45, math.cos(a) * 45, 1.5)
		elseif not p.bags and how ~= "nolure" then -- its back is soft
			local a = boss.rot + math.pi
			go(boss.x + math.sin(a) * (boss.r + 11), boss.z + math.cos(a) * (boss.r + 11), 1)
		end
	end
	local m = length(ax, az)
	if m < 0.06 then return 0, 0 end
	return ax / m, az / m
end
-- list: one profile per player. Returns the finished game
local function play(list, which, seed, how)
	local sum = 0
	for _, P in list do sum += P.level end
	local s = Sim.giantRun(Giant, sum / #list, which, seed)
	local best = {}
	for i, P in list do best[i] = Progress.power(P) end
	for i, P in list do s:addPlayer(i, best[i], i * 4, 0) end
	local dirs, marks, downs, note = {}, {}, 0, {}
	while not s.over and s.t < 600 do
		for id, p in s.players do
			if not p.down then
				if math.floor(s.t * 20 + id) % 4 == 0 then dirs[id] = how == "still" and { 0, 0 } or { steer(s, p, marks, how) } end
				local d = dirs[id] or { 0, 0 }
				local sp = Data.WALK * ((p.slow or 0) > 0 and 0.55 or 1) * p.st.speed / 20
				p.x = math.clamp(p.x + d[1] * sp, -Data.HALF + 2, Data.HALF - 2)
				p.z = math.clamp(p.z + d[2] * sp, -Data.HALF + 2, Data.HALF - 2)
				for _, b in s.map.blocks do local dx, dz = p.x - b[1], p.z - b[2] local m = length(dx, dz) if m < b[3] + 1 then p.x, p.z = b[1] + dx / m * (b[3] + 1), b[2] + dz / m * (b[3] + 1) end end
				if s.grid and how ~= "still" and #s:within(p.x, p.z, 8) >= 5 then s:kick(id) end
			end
		end
		s:step(0.05)
		for _, f in s.fx do
			if f[1] == "warn" then table.insert(marks, { kind = f[2], x = f[3], z = f[4], a = f[5], b = f[6], seen = s.t + 0.35, t = s.t + f[7] })
			elseif f[1] == "camp" then table.insert(marks, { kind = "circle", x = f[2], z = f[3], a = f[5], seen = s.t, t = s.t + f[4] })
			elseif f[1] == "down" then downs += 1
			elseif f[1] == "plates" then table.insert(note, (f[2] and "shut" or "open") .. math.floor(s.t)) end
		end
		for i = #marks, 1, -1 do if marks[i].t < s.t then table.remove(marks, i) end end
		for _, p in s.players do p.out = {} end
		s.fx = {}
	end
	s.note, s.downs = table.concat(note, " "), downs
	return s
end
local function team(lv, n, tries, how, show)
	local won, secs, done, one = 0, 0, 0, {}
	for i = 1, tries do
		local P = {}
		for k = 1, n do P[k] = profile(lv, i * 10 + k) end
		local s = play(P, Giant.LIST[i % #Giant.LIST + 1], i * 31 + lv, how)
		won += s.won and 1 or 0
		secs += s.won and s.t or 0
		done += s:fought()
		if show then print(`  {s.giant.which.k} {s.won and "won" or "lost"} t={math.floor(s.t)} {math.floor(s:fought() * 100)}% downs={s.downs} {s.note}`) end
	end
	return won, secs / math.max(won, 1), done / tries
end
if process.args[1] then
	local lv, n, tries, how = tonumber(process.args[1]), tonumber(process.args[2]) or 2, tonumber(process.args[3]) or 9, process.args[4]
	local won, secs, done = team(lv, n, tries, how, process.env.SHOW == "1")
	print(`L{lv} x{n} {how or ""} won {won}/{tries} = {math.floor(won / tries * 100)}%  {math.floor(secs)} s when won, {math.floor(done * 100)}% of its health on average`)
	return
end

-- The check. Luck moves one team a lot, so the wins of all teams of a size are counted together
local bad = 0
local function check(name, ok, got)
	if not ok then bad += 1 end
	print((ok and "ok    " or "WRONG ") .. name .. (got ~= nil and " -> " .. tostring(got) or ""))
end
for _, n in { 1, 2, 4 } do
	local won, tries = 0, 0
	for _, lv in { 8, 25, 40, 60 } do
		won += (team(lv, n, 5))
		tries += 5
	end
	check(`{n} who play well win some first tries, not all of them`, won >= tries * 0.3 and won <= tries * 0.9, `{won} of {tries}`)
end
for _, n in { 1, 4 } do
	local won, _, done = team(30, n, 3, "still")
	check(`{n} who stand still never win`, won == 0 and done < 0.34, `{math.floor(done * 100)}% of its health`)
end
do -- what it pays: the prize once a day, a loss a little, and no season points for the daily challenge
	local day, rng = 1.8e9, F.env.Random.new(3)
	local P = Progress.clean({ ver = 2, level = 12, beaten = 11 }, day)
	local function fight(won, now, done) return Progress.finish(P, { level = Giant.CODE, won = won, done = done or 1, coins = 10, coinMult = 1, kills = 50, hp = 0.5, team = 1, secs = 120 }, now, rng) end
	local gold = P.gold
	local lost = fight(false, day, 0.5)
	check("a loss pays a little and keeps the prize", lost.got[1].n > 0 and P.gold == gold and Giant.ready(P, day))
	local one, had = fight(true, day), P.gold
	check("the first win of the day pays the prize", one.first == true and P.gold == gold + 1 and not Giant.ready(P, day))
	check("but not what the daily challenge gives in the season", one.season.add <= 40, one.season.add)
	local two = fight(true, day)
	check("once a day", two.first == nil and P.gold == had)
	for i = 1, 4 do fight(true, day + i * 86400) end
	check("five prizes bring the title", P.giants == 5 and P.titles.giant == true)
	check("it opens no levels", P.level == 12 and P.beaten == 11)
	local Q = Progress.clean({ ver = 2, level = 5 }, day)
	check("closed before level 6", not Giant.may(Q, Giant.CODE) and Giant.may(P, Giant.CODE) and not Giant.may(P, -3))
end
print(bad == 0 and "ALL GOOD" or "WRONG " .. bad)
