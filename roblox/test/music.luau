-- Music and sound files: every file has a place for its id, and the right song plays at the right time. Run: lune run test/music
local fs = require("@lune/fs")
local process = require("@lune/process")
local Fake = require("./fake")
local wrong = 0
local function check(what, ok, more)
	if not ok then wrong += 1 end
	print((ok and "ok     " or "WRONG  ") .. what .. (more and "  " .. tostring(more) or ""))
end
local function count(t) local n = 0 for _ in t do n += 1 end return n end

local audio = process.args[1] == "uploaded" -- the second half, which this test starts by itself: a pretend Roblox can be made only once
do
	print(audio and "-- as if everything was uploaded" or "-- nothing uploaded yet")
	local F = Fake.new({ audio = audio, touch = true, saved = { p7 = { ver = 2, level = 30 } } })
	F.runServer()
	F.me = F.addPlayer("Tester", 7)
	F.root(F.me).Parent:FindFirstChildOfClass("Humanoid").PlatformStand = false -- the server would have done this
	F.runClient()
	local SS = F.place:GetService("SoundService")
	local client = F.place:GetService("StarterPlayer").StarterPlayerScripts
	local shared = F.place:GetService("ReplicatedStorage").Shared
	-- the same copies the client uses: "c" is its side
	local Audio = F.client(shared.Audio)
	local Music = F.client(client.Music)

	if not audio then
		local have, files = {}, 0
		for _, t in { Audio.MUSIC, Audio.JINGLES, Audio.SFX } do
			for k, q in t do
				check("name used once: " .. k, not have[k] and type(q.id) == "number" and q.volume > 0 and q.volume <= 1)
				have[k] = true
			end
		end
		for _, f in fs.readDir("audio") do
			files += 1
			local k = f:match("^([%w_]+)%.ogg$")
			check("a place for " .. f, k and have[k])
		end
		check("a file for every place", files == count(have), files)
		local block = client.Main.Source:match("local SOUNDS = (%b{})")
		local n = 0
		for k in block:gmatch("([%a]+) = {") do
			n += 1
			check("our own sound for " .. k, Audio.SFX[k] ~= nil)
		end
		check("found the list of sounds", n >= 26, n)
	end

	local plays, worst = {}, 0
	F.onPlay = function(s)
		if s.Name:find("^Music") then
			table.insert(plays, { t = F.t, name = s.Name, speed = s.PlaybackSpeed, volume = s.Volume })
		end
	end
	local function run(secs, dt)
		table.clear(plays)
		dt = dt or 1 / 30
		for _ = 1, secs / dt do
			local before = #plays
			F.step(dt)
			worst = math.max(worst, #plays - before)
		end
		return #plays
	end
	-- what is heard now: the loud songs, or which small tune (by its first notes)
	local function songs()
		local l = {}
		for s in F.playing do
			if s.Looped and s.Volume > 0.01 then table.insert(l, (s.Name:gsub("Music ", ""))) end
		end
		table.sort(l)
		return table.concat(l, "+")
	end
	local function tune()
		local l = {}
		for _, p in plays do
			if p.name:find("lead") then table.insert(l, string.format("%.2f", p.speed)) end
		end
		return table.concat(l, " ", 1, math.min(5, #l))
	end
	run(3)
	local made = #SS:GetChildren()
	local own = 0
	for _, s in SS:GetChildren() do if s.Name:find("^Music") then own += 1 end end
	check("few sounds made for music", own <= 8, own)
	local tellMe = function(boss) F.tell("me", { hp = 9, max = 9, coins = 0, kills = 0, streak = 0, thanks = 0, done = 0, goal = "", boss = boss, inv = {}, evo = {}, items = {}, kick = 0, t = 1 }) end

	if audio then
		check("menu", songs() == "menu", songs())
		F.tell("start", { level = 1 }) run(0.5)
		check("both during the change", songs() == "menu+street", songs())
		run(1)
		check("street", songs() == "street", songs())
		tellMe(true) run(2)
		check("boss", songs() == "boss", songs())
		tellMe(false) run(2)
		check("street again", songs() == "street", songs())
		F.tell("over", { won = true, level = 1, kills = 5, time = 80, stars = 2, got = {}, rank = 1, ups = 0 }) run(3.2)
		check("quiet for the jingle", songs() == "" and F.sounds["Music jingle_win"] == 1, songs())
		run(4.5)
		check("menu again", songs() == "menu", songs())
		for lv, name in { [0] = "night", [-1] = "street", [20] = "street", [21] = "night", [60] = "night" } do
			F.tell("start", { level = lv, look = 1 }) run(2)
			check("level " .. lv, songs() == name, songs())
		end
		F.tell("fx", { { "s", "bark", 0, 0 } }) run(0.1)
		check("own bark", (F.sounds.bark or 0) >= 1)
	else
		check("menu tune plays", #plays > 5, #plays)
		local heard = {}
		for _, name in { "street", "night", "boss", "menu" } do
			Music.mode(name) run(6)
			local first = tune()
			check(name .. " tune", #plays > 10 and not heard[first], #plays)
			heard[first] = true
			for _, p in plays do
				if p.volume > 0.2 or p.speed < 0.4 or p.speed > 2.5 then check("soft and in range", false, p.speed) end
			end
		end
		run(60)
		local n = #plays
		check("goes round and round", n > 100, `{n} notes a minute`)
		run(20, 0.7)
		check("slow frames do not pile up notes", worst <= 3, worst)
	end
	Music.on(false) run(0.1)
	check("sound off is silent", run(3) == 0 and songs() == "")
	Music.on(true)
	check("sound on again", run(3) > 0)
	Music.mode(nil) run(2)
	check("no song", run(3) == 0 and songs() == "")
	check("no new sounds made on the way", #SS:GetChildren() == made, made)
	check("no errors", #F.errors == 0, #F.errors)
end
print(wrong == 0 and "ALL GOOD" or `{wrong} WRONG`)
if not audio then
	local out = (process.exec or process.spawn)("lune", { "run", "test/music", "uploaded" })
	print(out.stdout .. out.stderr)
	wrong += out.ok and 0 or 1
end
if wrong > 0 then error("music test failed") end
