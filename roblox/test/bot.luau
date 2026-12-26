-- Plays the rules without any graphics, to check that levels can be won. lune run test/bot FROM TO [COINS] [PLAYERS]
local process = require("@lune/process")
local Fake = require("./fake")
local F = Fake.new({})
local RS = F.place:GetService("ReplicatedStorage")
local Data = F.start(RS.Shared.Data, "b")
local Sim = F.start(F.place:GetService("ServerScriptService").Sim, "b").init(Data)
local from, to, coins, n = tonumber(process.args[1]) or 1, tonumber(process.args[2]) or 5, tonumber(process.args[3]) or 0, tonumber(process.args[4]) or 1
local shop = {}
local function spend()
	while true do
		local best, cost
		for _, k in { "atk", "hp", "armor" } do
			local c = Data.price(k, shop[k] or 0) * (k == "armor" and 1.2 or 1)
			if (shop[k] or 0) < Data.SHOP[k].max and (not cost or c < cost) then best, cost = k, c end
		end
		if not best or Data.price(best, shop[best] or 0) > coins then return end
		coins -= Data.price(best, shop[best] or 0)
		shop[best] = (shop[best] or 0) + 1
	end
end
local function value(b)
	local v = 0
	for _, o in b.items do v += o.type == "evo" and 9 or o.type == "weapon" and 2 * o.n + (o.to > o.n and 1 or 0) or 1.4 end
	return v
end
local function steer(s, p, slow)
	local ax, az = -p.x * 0.004, -p.z * 0.004
	for _, e in s.foes do
		local dx, dz = p.x - e.x, p.z - e.z
		local d = math.sqrt(dx * dx + dz * dz) + 0.1
		if d < 20 + e.r then local w = (e.T.boss and 5 or 1) * ((22 + e.r - d) / 14) ^ 2 / d ax += dx * w az += dz * w end
	end
	for _, o in s.props do
		if o.dmg and not o.owner then local dx, dz = p.x - o.x, p.z - o.z local d = math.sqrt(dx * dx + dz * dz) + 0.1 if d < 11 then ax += -o.dz * 2 az += o.dx * 2 end end
	end
	local tx, tz
	if p.bags then
		local best, bv = nil, -1
		for _, b in p.bags.list do local v = value(b) if v > bv then best, bv = b, v end end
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
	local m = math.sqrt(ax * ax + az * az)
	if m < 0.05 then return 0, 0 end
	return ax / m, az / m
end
local worst = 0
for lv = from, to do
	local tries, notes = 0, {}
	repeat
		tries += 1
		spend()
		local s = Sim.new(lv, lv * 100 + tries)
		for i = 1, n do s:addPlayer(i, shop, i * 4, 0) end
		local sp, dirs, kicks = Data.WALK, {}, 0
		local peak = 0
		while not s.over and s.t < 400 do
			local around = 0
			for id, p in s.players do
				if not p.down then
					if math.floor(s.t * 20) % 4 == 0 then dirs[id] = { steer(s, p) } end -- people do not react every tick
					local d = dirs[id] or { 0, 0 }
					p.x = math.clamp(p.x + d[1] * sp * p.st.speed / 20, -Data.HALF + 2, Data.HALF - 2)
					p.z = math.clamp(p.z + d[2] * sp * p.st.speed / 20, -Data.HALF + 2, Data.HALF - 2)
					for _, b in Data.BLOCKS do local dx, dz = p.x - b[1], p.z - b[2] local m = math.sqrt(dx * dx + dz * dz) if m < b[3] + 1 then p.x, p.z = b[1] + dx / m * (b[3] + 1), b[2] + dz / m * (b[3] + 1) end end
				end
				local c = 0
				if s.grid then c = #s:within(p.x, p.z, 8) end
				if c >= 5 then s:kick(id) end
			end
			local t0 = os.clock()
			s:step(0.05)
			worst = math.max(worst, os.clock() - t0)
			for _, p in s.players do p.out = {} end
			s.fx = {}
			peak = math.max(peak, #s:snapshot())
		end
		local p = s.players[1]
		local evos, inv = 0, {}
		for _ in p.evo do evos += 1 end
		for k, v in p.inv do table.insert(inv, k .. v) end
		coins += p.coins + (s.won and Data.pay(lv) or Data.pay(lv) * 0.35 * s:progress())
		if s.won or tries >= 8 then
			print(`L{lv} {s.L.goal} {s.won and "won" or "LOST"} tries={tries} t={math.floor(s.t)}s kills={s.kills} thanks={p.lvl} final={evos} hp={math.floor(p.hp)}/{math.floor(p.max)} things={peak} {table.concat(inv, " ")} shop {shop.atk or 0}/{shop.hp or 0}/{shop.armor or 0} {table.concat(notes, ",")}`)
			if s.won then break end
		else
			table.insert(notes, `lost {math.floor(s.t)}s@{math.floor(s:progress() * 100)}`)
		end
	until tries >= 8
end
print("slowest tick ms", math.floor(worst * 10000) / 10)
