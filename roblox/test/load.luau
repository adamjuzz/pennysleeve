-- How heavy a full server is: 12 players, each in a game of their own, on crowded levels. lune run test/load [LEVEL] [SECONDS]
-- Prints the time of one heartbeat and the bytes a second for one player. Time here is lune's, not a Roblox server's.
local roblox = require("@lune/roblox")
local Fake = require("./fake")
local args = require("@lune/process").args
local level, secs = tonumber(args[1]) or 60, tonumber(args[2]) or 40
local bad = 0
local function check(name, ok, got)
	if not ok then bad += 1 end
	print((ok and "ok    " or "WRONG ") .. name .. (got ~= nil and " -> " .. tostring(got) or ""))
end
-- about what Roblox sends: a number 9 bytes, a text its length and 2, a table 2, a key as text
local function size(v)
	local t = type(v)
	if t == "number" then return 9 elseif t == "string" then return #v + 2 elseif t == "boolean" then return 2 elseif t == "buffer" then return buffer.len(v) + 4 elseif t ~= "table" then return 1 end
	local n = 2
	for k, q in v do n += (type(k) == "string" and #k + 2 or 0) + size(q) end
	return n
end
local saved = {}
for i = 1, 12 do saved["p" .. i] = { ver = 2, level = 60, beaten = 60, enc = { 60, 60, 60, 60, 60 } } end
local F = Fake.new({ saved = saved })
local Rules, sims = F.server(F.place:GetService("ServerScriptService").Sim), {}
local make = Rules.new
Rules.new = function(...) local s = make(...) table.insert(sims, s) return s end
F.runServer()
local bytes, by, on = 0, {}, false
F.heard = function(p, what, ...)
	if not on or p ~= F.me then return end
	local n = 9 + size(what)
	for _, v in { ... } do n += size(v) end
	bytes += n
	local k = type(what) == "buffer" and "pictures" or what
	by[k] = (by[k] or 0) + n
end
local all = {}
for i = 1, 12 do all[i] = F.addPlayer("P" .. i, i) end
F.me = all[1]
F.step(0.1, true)
for _, p in all do F.ask(p, "hello") end
F.step(0.1, true)
for _, p in all do F.ask(p, "play", level) end
local n, sum, worst, most, t = 0, 0, 0, 0, 0
while t < secs + 20 do
	for i, s in sims do
		local p = s.players[i]
		if p then
			p.hp, p.safe, p.down, s.over = p.max, 1, false, false -- nobody falls over
			if s.boss then s.boss.hp = s.boss.max end
			local a = t * 0.35 + i
			F.root(all[i]).CFrame = roblox.CFrame.new(math.sin(a) * 45, 3, math.cos(a) * 45)
		end
	end
	on = t > 20
	local t0 = os.clock()
	F.step(1 / 20, true)
	local ms = (os.clock() - t0) * 1000
	if on then
		n += 1 sum += ms worst = math.max(worst, ms)
		for _, s in sims do most = math.max(most, #s.foes) end
	end
	t += 1 / 20
end
local foes, props = 0, 0
for _, s in sims do foes += #s.foes props += #s.props end
print(`      level {level}: {foes} zombies and {props} things in {#sims} games at the end, at most {most} zombies in one`)
print(`      one tick of all games: {math.floor(sum / n * 10) / 10} ms on average, worst {math.floor(worst * 10) / 10} ms (50 ms is the limit)`)
local list = {}
for k, v in by do table.insert(list, { k, v }) end
table.sort(list, function(a, b) return a[2] > b[2] end)
for i = 1, math.min(5, #list) do print(`      {list[i][1]}: {math.floor(list[i][2] / secs / 102.4) / 10} KB a second`) end
check("under 50 KB a second for one player", bytes / secs < 50 * 1024, math.floor(bytes / secs / 102.4) / 10)
check("all games still run", #sims == 12)
check("no script errors", #F.errors == 0, F.errors[1])
print(bad == 0 and "ALL GOOD" or bad .. " WRONG")
