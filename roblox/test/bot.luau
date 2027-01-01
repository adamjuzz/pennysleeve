-- Plays the rules without any graphics, to check that levels can be won. lune run test/bot FROM TO [PLAYERS]
-- ENCORE=2 plays the levels of that encore. MAXED=1 plays them with the best gear and every talent
local process = require("@lune/process")
local Fake = require("./fake")
local F = Fake.new({})
local RS = F.place:GetService("ReplicatedStorage")
local Data = F.start(RS.Shared.Data, "b")
local Sim = F.start(F.place:GetService("ServerScriptService").Sim, "b").init(Data)
local Progress = F.start(RS.Shared.Progress, "b")
local Extra = F.start(RS.Shared.Extra, "b")
local encore, maxed = tonumber(process.env.ENCORE) or 0, process.env.MAXED == "1"
local from, to, n = tonumber(process.args[1]) or 1, tonumber(process.args[2]) or 5, tonumber(process.args[3]) or 1
-- LAZY=still never moves, never takes a bag and uses no move. LAZY=noups plays as usual but never takes a bag.
-- LAZY=stand never moves, but the bags land on it, and it uses its move. LAZY=corner is still, in a corner of the street.
-- LAZY=jiggle is still, but wiggles on the spot. LAZY=job walks to the place of the level and stays there for ever.
-- LAZY=bags only walks to the bags, and stands still in between. LAZY=hop takes a few steps to and fro. LAZY=round walks the same small circle.
-- These three take the bags they walk over and use their move, as somebody does who hardly looks at the screen
-- These play every level TRIES times (3) and do not grow from it. HELP=5: with the help you get after so many losses
-- NEW=1 plays like somebody who has never seen the game: slow to react, unsure of the way, takes the nearest bag, stops to read,
-- sees a tyre circle late and mostly forgets the kick. NEW=0.5 is half as clumsy
local fresh = tonumber(process.env.NEW)
local lazy, tries_, helped = process.env.LAZY, tonumber(process.env.TRIES) or 3, tonumber(process.env.HELP) or 0
local HALF = { bags = true, hop = true, round = true }
local stuck = lazy ~= nil and lazy ~= "noups"
-- TUNE="grow=2 top=18" tries other numbers from Data.HARD
for k, v in (process.env.TUNE or ""):gmatch("(%w+)=([%d.]+)") do Data.HARD[k] = tonumber(v) end
-- PAST=24: somebody who has won 24 levels, for the daily challenge (-1) and All night (0)
-- LV="alive=30 dmg=0.7" changes the levels that are played
for lv = from, to do for k, v in (process.env.LV or ""):gmatch("(%w+)=([%d.]+)") do Data.LEVELS[lv][k] = tonumber(v) end end
-- One profile that grows the way a player's does: open crates, merge, wear the best, upgrade, learn talents
-- PICKS=1 or PICKS=2 always takes the first or the second of a choice, otherwise luck decides
local clock = 1.8e9
if process.env.LATE then for lv = 1, 60 do Data.LEVELS[lv].grow = 1 + math.max(0, lv - 10) / 50 * tonumber(process.env.LATE) end end
local rng = F.env.Random.new(from * 7 + n + 1000 * (tonumber(process.args[4]) or 0))
local P = Progress.clean(nil, clock)
local A = Progress.ACT
local taste = F.env.Random.new((tonumber(process.args[4]) or 0) + 77)
local function choose() -- every choice on the talent path that is still open
	local i = Progress.talents.waiting(P)
	while i do
		A.pick(P, Progress.TALENTS[i].pick[tonumber(process.env.PICKS) or taste:NextInteger(1, 2)].k)
		i = Progress.talents.waiting(P)
	end
end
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
		choose()
		for _, s in Progress.SLOTS do if best[s] and A.up(P, best[s].id) then did = true end end
	until not did
end
local function beaten(lv)
	for _, won in { false, true } do Progress.finish(P, { level = lv, won = won, done = 0.6, coins = 60, coinMult = 1 + Progress.power(P).coin, kills = 200 + lv * 15, hp = 0.6 }, clock, rng) clock += 3000 end
	spend()
end
for lv = 1, tonumber(process.env.PAST) or from - 1 do beaten(lv) end -- the levels before, won on the second try, about 14 levels a day
local function value(b)
	local v = 0
	for _, o in b.items do v += o.type == "evo" and 9 or o.type == "weapon" and 2 * o.n + (o.to > o.n and 1 or 0) or 1.4 end
	return v
end
local function steer(s, p, slow)
	if s:mustStand(p) then return 0, 0 end -- the librarian said shh
	local ax, az = -p.x * 0.004, -p.z * 0.004
	for _, e in s.foes do
		if e.under then continue end
		local dx, dz = p.x - e.x, p.z - e.z
		local d = math.sqrt(dx * dx + dz * dz) + 0.1
		if d < 20 + e.r then local w = (e.T.boss and 5 or 1) * ((22 + e.r - d) / 14) ^ 2 / d ax += dx * w az += dz * w end
	end
	for _, o in s.props do
		if o.dmg and not o.owner then local dx, dz = p.x - o.x, p.z - o.z local d = math.sqrt(dx * dx + dz * dz) + 0.1 if d < 11 then ax += -o.dz * 2 az += o.dx * 2 end end
	end
	for _, c in s.circles or {} do -- tyres are coming down here
		local dx, dz = p.x - c.x, p.z - c.z
		local d = math.sqrt(dx * dx + dz * dz) + 0.1
		if s.t < c.t and d < c.r + 1.5 then ax += dx / d * 3 az += dz / d * 3 end
	end
	local tx, tz
	if p.bags and lazy ~= "noups" then
		local best, bv = nil, -1
		for _, b in p.bags.list do local v = fresh and 1e3 - math.abs(b.x - p.x) - math.abs(b.z - p.z) or value(b) if v > bv then best, bv = b, v end end
		tx, tz = best.x, best.z
	else
		local bd = 45
		for _, o in s.props do
			if o.loot and (o.k ~= "meal" or p.hp < p.max * 0.8) then local d = math.sqrt((o.x - p.x) ^ 2 + (o.z - p.z) ^ 2) if d < bd then bd, tx, tz = d, o.x, o.z end end
		end
	end
	if tx then
		local dx, dz = tx - p.x, tz - p.z
		local d = math.sqrt(dx * dx + dz * dz) + 0.1
		ax += dx / d * 1.3
		az += dz / d * 1.3
	end
	for _, o in s.props do -- a box that ticks
		if o.k == "ticker" and p.hp > p.max * 0.4 then
			local dx, dz = o.x - p.x, o.z - p.z
			local d = math.sqrt(dx * dx + dz * dz) + 0.1
			if d < 30 then ax += dx / d * 1.2 az += dz / d * 1.2 end
		end
	end
	local j = s.job
	if j then -- the job of the level
		local dx, dz = j.x - p.x, j.z - p.z
		local d = math.sqrt(dx * dx + dz * dz) + 0.1
		local pull = d > j.r * 0.75 and (p.hp > p.max * 0.35 and 2 or 0.8) or 0
		ax += dx / d * pull
		az += dz / d * pull
	end
	local m = math.sqrt(ax * ax + az * az)
	if m < 0.05 then return 0, 0 end
	return ax / m, az / m
end
local function gearText()
	local t = {}
	for _, g in P.gear do if P.worn[Progress.GEAR[g.k].slot] == g.id then table.insert(t, g.q .. "." .. g.l) end end
	return table.concat(t, " ")
end
local worst = 0
local favN, favW = 0, 0
if process.args[7] then P.buddy = process.args[7] P.buddies[P.buddy] = tonumber(process.args[8]) end
if process.args[6] then Data.MOVES[process.args[6]].at = 1 P.move = process.args[6] end
if process.args[5] then -- start as someone who has already reached this level
	local lv = tonumber(process.args[5])
	P.level, P.talents, P.coins, P.bolts = lv, math.min(lv, 20) // 3, lv * 300, lv * 20
	P.wood = lv * 2
end
if maxed then
	P.level, P.beaten, P.talents, P.gear, P.worn = 60, 60, #Progress.TALENTS, {}, {}
	for i, k in { "nail", "hardhat", "boxgloves", "vest", "toolbelt", "wellies" } do
		table.insert(P.gear, { id = 1000 + i, k = k, q = 5, l = 50 })
		P.worn[Progress.GEAR[k].slot] = 1000 + i
	end
elseif encore > 0 then
	P.level, P.beaten = 60, 60
end
for n = 1, encore do P.enc[n] = n < encore and 60 or from - 1 end
for lv = from, to do
	local tries, notes = 0, {}
	local wins, secs, far = 0, {}, 0
	repeat
		tries += 1
		spend()
		local s = Sim.new(lv, lv * 100 + tries + 10000 * (tonumber(process.args[4]) or 0), P.level, tonumber(process.args[4]) or 0, Extra.encore(lv, encore)) -- level -1: the luck number is the day
		for i = 1, n do
			local own = Progress.power(P)
			Progress.lend(own, lazy and helped or Progress.helped(P, lv)) -- as in Main.server
			s:addPlayer(i, own, lazy == "corner" and 101 or i * 4, lazy == "corner" and 101 or 0)
		end
		local sp, dirs, kicks = Data.WALK, {}, 0
		local peak = 0
		while not s.over and s.t < (lv == 0 and 1500 or 400) do
			local around = 0
			for id, p in s.players do
				if not p.down then
					if not fresh and math.floor(s.t * 20) % 4 == 0 then dirs[id] = { steer(s, p) } end -- people do not react every tick
					local d = dirs[id] or { 0, 0 }
					if fresh then
						if s.t >= (p.look_ or -9) then -- decides again only now and then, and never quite right
							local circles = s.circles
							s.circles = {}
							for _, c in circles or {} do if s.t > c.t - 1.3 + 0.5 * fresh then table.insert(s.circles, c) end end
							local x, z = steer(s, p)
							s.circles = circles
							local a = math.atan2(x, z) + (rng:NextNumber() - 0.5) * 1.8 * fresh
							dirs[id] = (x ~= 0 or z ~= 0) and rng:NextNumber() > 0.06 * fresh and { math.sin(a), math.cos(a) } or { 0, 0 }
							p.look_ = s.t + 0.2 + rng:NextNumber() * 0.5 * fresh
						end
						d = dirs[id]
					end
					if s:mustStand(p) then d = { 0, 0 } end
					if lazy == "jiggle" then d = { math.floor(s.t * 2) % 2 * 1.6 - 0.8, 0 } elseif lazy == "job" and s.job then
						local dx, dz = s.job.x + 5 - p.x, s.job.z - p.z
						local m = math.sqrt(dx * dx + dz * dz)
						d = m > 2 and { dx / m, dz / m } or { 0, 0 }
					elseif HALF[lazy] then
						local tx, tz
						if p.bags then local b = p.bags.list[1] tx, tz = b.x, b.z end
						p.homeX, p.homeZ = p.homeX or p.x, p.homeZ or p.z
						if not tx and lazy == "hop" then tx, tz = p.homeX + (math.floor(s.t / 2) % 2 * 12 - 6), p.homeZ end
						if not tx and lazy == "round" then tx, tz = p.homeX + math.sin(s.t * 1.2) * 12, p.homeZ + math.cos(s.t * 1.2) * 12 end
						local dx, dz = (tx or p.x) - p.x, (tz or p.z) - p.z
						local m = math.sqrt(dx * dx + dz * dz)
						d = m > 1.5 and not s:mustStand(p) and { dx / m, dz / m } or { 0, 0 }
					elseif stuck then d = { 0, 0 } end
					if lazy == "noups" and p.bags then for _, b in p.bags.list do b.land = 9 end end -- or it would step on one by accident
					if lazy == "stand" and p.bags then
						local best, bv = nil, -1
						for _, b in p.bags.list do local v = value(b) if v > bv then best, bv = b, v end end
						best.x, best.z = p.x, p.z
					end
					sp = Data.WALK * ((p.slow or 0) > 0 and 0.55 or 1)
					p.x = math.clamp(p.x + d[1] * sp * p.st.speed / 20, -Data.HALF + 2, Data.HALF - 2)
					p.z = math.clamp(p.z + d[2] * sp * p.st.speed / 20, -Data.HALF + 2, Data.HALF - 2)
					for _, b in s.map.blocks do local dx, dz = p.x - b[1], p.z - b[2] local m = math.sqrt(dx * dx + dz * dz) if m < b[3] + 1 then p.x, p.z = b[1] + dx / m * (b[3] + 1), b[2] + dz / m * (b[3] + 1) end end
				end
				local c = 0
				if s.grid then c = #s:within(p.x, p.z, 8) end
				if c >= (fresh and 14 or 5) and (not stuck or lazy == "stand" or HALF[lazy]) then s:kick(id) end
			end
			local t0 = os.clock()
			s:step(0.05)
			worst = math.max(worst, os.clock() - t0)
			for _, f in s.fx do if f[1] == "favEnd" then favN += 1 favW += f[2] and 1 or 0 end end
			s.circles = s.circles or {}
			for _, f in s.fx do if f[1] == "camp" then table.insert(s.circles, { x = f[2], z = f[3], r = f[5], t = s.t + f[4] }) end end
			for _, p in s.players do p.out = {} end
			s.fx = {}
			peak = math.max(peak, #s:snapshot())
		end
		if lazy then
			wins += s.won and 1 or 0
			far += (s.L.goal == "boss" and (s.met and 1 - s:progress() * 0.5 or s:progress() * 0.5) or s:progress()) / tries_
			table.insert(secs, s.won and "WON" .. math.floor(s.t) or s.over and math.floor(s.t) or "NOEND")
			if tries < tries_ then continue end
			print(`L{lv} {s.L.goal} {lazy} won {wins}/{tries_} secs {table.concat(secs, " ")} done {math.floor(far * 100)}%`)
			if lv > 0 then beaten(lv) end
			break
		end
		local p = s.players[1]
		local evos, inv = 0, {}
		for _ in p.evo do evos += 1 end
		for k, v in p.inv do table.insert(inv, k .. v) end
		clock += 900
		Progress.finish(P, { encore = s.encore, evo = p.evo, twists = s.twists, album = p.album, level = lv, won = s.won, done = s.L.goal == "boss" and math.clamp(s.t / 90, 0, 1) or s:progress(), secs = s.t, coins = p.coins, coinMult = p.st.coin, kills = p.kills, hp = p.down and 0 or p.hp / p.max }, clock, rng)
		if s.won or tries >= 8 or lv == 0 then
			print(`{encore > 0 and `E{encore} ` or ""}L{lv} {s.L.goal} {s.L.twist or ""} {s.L.extra or ""} {s.won and "won" or "LOST"} tries={tries} t={math.floor(s.t)}s kills={s.kills} thanks={p.lvl} final={evos}{s.job and s.job.k == "stand" and " stand=" .. s.job.a or ""} hp={math.floor(p.hp)}/{math.floor(p.max)} things={peak} row={p.rowBest or 0} {table.concat(inv, " ")} | rank {P.rank} talents {P.talents} strength {Progress.score(P)} coins {P.coins} bolts {P.bolts} gear {gearText()} {table.concat(notes, ",")}`)
			if s.won or lv == 0 then break end
		else
			table.insert(notes, `lost {math.floor(s.t)}s@{math.floor(s:progress() * 100)} {s.why and s:why(p) or ""} row {p.rowBest or 0}`)
		end
	until tries >= 8 and not lazy
end
print("slowest tick ms", math.floor(worst * 10000) / 10)

print(`favours {favW} of {favN}`)
