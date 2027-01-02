-- Friends on the real server script: the list, joining a friend, invites, and teams that change in the middle. lune run test/together
-- Each part needs a Roblox of its own: lune run test/together 1 (to 3)
local Fake = require("./fake")
local part = require("@lune/process").args[1] or "1"
local bad = 0
local function check(name, ok, got)
	if not ok then bad += 1 end
	print((ok and "ok    " or "WRONG ") .. name .. (got ~= nil and " -> " .. tostring(got) or ""))
end
local function world(opt)
	local F, got, sims = Fake.new(opt), {}, {}
	F.runServer()
	F.clientOn = true
	F.heard = function(p, what, a)
		if type(what) == "string" then
			local g = got[p.UserId] or { toasts = {} }
			got[p.UserId] = g
			g[what] = a
			if what == "toast" then g.toasts[a] = true end
		end
	end
	local Rules = F.server(F.place:GetService("ServerScriptService").Sim)
	local make = Rules.new
	Rules.new = function(...) local s = make(...) table.insert(sims, s) return s end
	return F, got, sims
end
local function run(F, secs) for _ = 1, math.floor(secs * 30) do F.step(1 / 30, true) end end
local function come(F, id) local p = F.addPlayer("P" .. id, id) F.me = F.me or p F.ask(p, "hello") return p end
local function gone(F, p) table.remove(F.players, table.find(F.players, p)) p.Parent = nil F.fire(F.place:GetService("Players").PlayerRemoving, p) end
local function save(level, more) local P = { ver = 2, level = level, beaten = level - 1, kills = 500 } for k, v in more or {} do P[k] = v end return P end

if part == "1" then -- the list
	local F, got = world({ saved = { p1 = save(20, { night = 300 }), p2 = save(9) }, pals = { [1] = { 2, 3, 4, 5, 6 }, [2] = { 1 } } })
	local Friends = F.server(F.place:GetService("ServerScriptService").Friends)
	local now = os.time()
	local week = (now // 86400 + 3) // 7
	local v = Friends.pack({ level = 60, enc = { 60, 7 }, night = 754, week = week, event = 143 })
	local far, night, stamps = Friends.unpack(v, now)
	check("one number holds it all", far == 207 and night == 754 and v < 2 ^ 53, `{far} {night} {stamps}`)
	check("junk is not a number of ours", Friends.unpack("x", now) == nil and Friends.unpack(0 / 0, now) == nil and Friends.unpack(5, now) == nil and Friends.unpack(1e15, now) == nil)
	F.mates["3"] = Friends.pack({ level = 33, enc = {}, night = 0, week = 0, event = 0 })
	F.mates["4"] = 7 -- broken
	local a = come(F, 1) come(F, 2) run(F, 2)
	F.ask(a, "pals") run(F, 6)
	local L = got[1].pals
	local by = {} for _, q in L.rows do by[q.id] = q end
	check("you, the friend who is here, and the one who played", L.done and by[1] and by[2] and by[3] and #L.rows == 3, #L.rows)
	check("a friend in the menu is not busy", not by[2].busy)
	check("with their numbers", by[1].far == 20 and by[1].night == 300 and by[2].far == 9 and by[2].here and by[3].far == 33 and by[3].name == "Pal3" and not by[3].here)
	local asks = F.asks
	for _ = 1, 5 do F.ask(a, "pals") run(F, 1) end run(F, 4) check("asking again costs Roblox nothing", F.asks == asks, F.asks - asks)
	gone(F, a) run(F, 2) check("your own number is written when you leave", F.mates["1"] ~= nil and Friends.unpack(F.mates["1"], now) == 20)
	F.close() check("no script errors", #F.errors == 0, F.errors[1])
elseif part == "2" then -- joining
	local F, got, sims = world({ saved = { p1 = save(20), p2 = save(3), p3 = save(2), p4 = save(8), p5 = save(2) }, pals = { [1] = { 2, 4 }, [2] = { 1 }, [4] = { 1, 9 }, [5] = { 1 } }, follow = { [2] = 1, [3] = 1 }, away = { [9] = "other" }, join = { [5] = { LaunchData = '{"host":1}' } } })
	local a = come(F, 1) run(F, 1)
	local b = come(F, 2) run(F, 2)
	check("who followed a friend is in their team", #got[1].crew.crew == 2 and got[1].toasts["P2 joined your team"] and got[2].toasts["You are in the team of P1"])
	local c = come(F, 3) run(F, 2) check("who followed a stranger is not", #got[3].crew.crew == 1 and #got[1].crew.crew == 2)
	come(F, 5) run(F, 2) check("an invite leads to the team", #got[1].crew.crew == 3, #got[1].crew.crew)
	local d = come(F, 4) run(F, 1)
	F.ask(d, "follow", 1) run(F, 1) check("Join on the list, same server", #got[1].crew.crew == 4, #got[1].crew.crew)
	F.ask(d, "part") run(F, 9) F.ask(d, "follow", 9) run(F, 1)
	check("Join on the list, other server", #F.trips == 1 and F.trips[1].to == "other" and F.trips[1].data.host == 9, #F.trips)
	F.ask(d, "follow", 9) run(F, 1) check("not twice in a moment", #F.trips == 1)
	run(F, 9) F.ask(c, "follow", 1) F.ask(c, "follow", 9) run(F, 1) check("strangers cannot join that way", #F.trips == 1 and #got[3].crew.crew == 1)
	for _, v in { 0 / 0, -1, {}, "x", 1e99, 0.5 } do run(F, 9) F.ask(d, "follow", v) end F.ask(d, "follow") run(F, 1)
	check("nonsense does nothing", #F.trips == 1)
	F.close() check("no script errors", #F.errors == 0, F.errors[1])
else -- the giant boss with a team that changes
	local F, got, sims = world({ friends = true, saved = { p1 = save(20), p2 = save(3), p3 = save(20) } })
	local a, b, c = come(F, 1), come(F, 2), come(F, 3) run(F, 1)
	F.ask(b, "play", -2) run(F, 1) check("closed for somebody at level 3", #sims == 0)
	F.ask(a, "ask", 2) F.ask(b, "yes", 1) run(F, 1)
	F.ask(a, "play", -2) run(F, 1)
	local s = sims[1]
	check("the giant boss starts, and a friend of any level comes along", s and s.giant ~= nil and s.players[1] and s.players[2] and got[1].start.level == -2)
	for _, p in s.players do p.max, p.hp, p.life = 1e7, 1e7, 5 end
	for _ = 1, 40 do run(F, 1) if s.boss and s.boss.giant then break end end
	local e = s.boss
	check("it comes", e ~= nil and e.giant == true)
	local was = e.max
	F.ask(a, "ask", 3) F.ask(c, "yes", 1) run(F, 0.5)
	check("a third player makes it tougher, in step", s.players[3] ~= nil and math.abs(e.max / was - 2.2 / 1.6) < 0.01, e.max / was)
	F.ask(c, "part") run(F, 0.5) check("and when they go it is as before", s.players[3] == nil and math.abs(e.max / was - 1) < 0.01, e.max / was)
	F.ask(a, "ask", 3) F.ask(c, "yes", 1) run(F, 0.5)
	s.won, s.over = true, true run(F, 1)
	check("the team gets the prize", got[1].over.won and got[1].over.first == true and got[1].over.level == -2)
	check("who came for the last moments is paid for those only", got[3].over.brief == true and not got[3].over.first and got[3].profile.giants == 0)
	F.close() check("no script errors", #F.errors == 0, F.errors[1])
end
print(bad == 0 and "ALL GOOD" or "WRONG " .. bad)
