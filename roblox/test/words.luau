-- The game in other languages. ./build.sh first, then: lune run test/words
-- lune run test/words signs      the shop signs
-- LOCALE=fr lune run test/words   plays the session in French instead of German
-- lune run test/words small      also shows which texts had to shrink a lot
local bad = 0
local function check(name, ok, got)
	if not ok then bad += 1 end
	print((ok and "ok    " or "WRONG ") .. name .. (got ~= nil and " -> " .. tostring(got) or ""))
end
if require("@lune/process").args[1] == "signs" then
-- The shop signs are only there on the simple street, for games without the smooth models
local G = require("./fake").new({ locale = "de-de", nomesh = true })
G.env.warn = function() end
G.runServer()
G.me = G.addPlayer("Tester", 7)
G.runClient()
for _ = 1, 3 do G.step(1 / 30) end
local signs, english = 0, 0
for _, o in G.place:GetService("Workspace").Street:GetDescendants() do if o.ClassName == "TextLabel" then signs += 1 if o.Text == "BOOKS" or o.Text == "TOYS" then english += 1 end end end
local W = G.client(G.place:GetService("ReplicatedStorage").Shared.Words)
check("names stay names", W.say("Xq_Play7 joined your team") == "Xq_Play7 ist jetzt in deinem Team" and W.say("Hats (level 3) wants to play with you") == "Hats (Level 3) will mit dir spielen", W.say("Hats (level 3) wants to play with you"))
check("the street signs too", signs > 0 and english == 0, `{signs} signs, {english} English`)
print(bad == 0 and "ALL GOOD" or "WRONG " .. bad)
return
end
local LANG = require("@lune/process").env.LOCALE or "de"
-- One session in another language. Every text that had to shrink a lot is written down
local small, over, count = {}, {}, 0
local all, F = require("./collect")(LANG, function(W)
	local fit = W.fit
	W.fit = function(o, english, s, size, wraps)
		local n, two = fit(o, english, s, size, wraps)
		count += 1
		if n < size * 0.62 then small[s] = `{size} to {n}` end
		if n <= math.max(7, size * 0.5) and n < size then over[s] = `{size} to {n}` end
		return n, two
	end
end)
check(`a session in "{LANG}" has no errors`, #F.errors == 0, #F.errors)
local W = F.client(F.place:GetService("ReplicatedStorage").Shared.Words)
local left, badly = 0, nil
for _, g in F.me.PlayerGui:GetDescendants() do
	local en = (g.ClassName == "TextLabel" or g.ClassName == "TextButton") and not g:GetAttribute("Raw") and g:GetAttribute("En")
	if en and g.Text ~= W.say(en) then left += 1 badly = en .. " / " .. g.Text end
end
check("everything on the screen is translated", left == 0, badly)
local tight = 0
for s, n in over do tight += 1 print("      too long for its place: " .. s:gsub("\n", " | ") .. ", " .. n) end
check(`all {count} texts fit`, tight == 0, tight)
if require("@lune/process").args[1] == "small" then for s, n in small do print("      small: " .. s:gsub("\n", " | ") .. ", " .. n) end end

-- Names of players are left alone, also when they look like a word of the game
F.tell("start", { level = 0 }) F.tell("over", { won = false, level = 0, kills = 1, secs = 5, got = {} })
F.tell("top", { { id = 1, name = "Walker", secs = 100 }, { id = 2, name = "Street", secs = 90 } }) F.step(1 / 30)
local names = {}
for _, g in F.me.PlayerGui:GetDescendants() do if g.ClassName == "TextLabel" then names[g.Text] = true end end
check("player names are not translated", names["1. Walker"] and names["2. Street"])
F.tell("top", {}) F.step(1 / 30)
names = {}
for _, g in F.me.PlayerGui:GetDescendants() do if g.ClassName == "TextLabel" then names[g.Text] = true end end
check("but the empty list is", names[W.say("Nobody yet. Be first!")])

-- Every dictionary has every text, and every hole
for _, lang in { "de", "es", "fr", "id", "pt" } do
	check(lang .. " is found from the locale", W.set(lang .. "-xx") == lang and W.set(lang:upper()) == lang)
	W.missing = {}
	local n = 0
	for s in all do
		local t = W.say(s)
		if not W.missing[s] then
			local a, b = {}, {}
			for d in s:gmatch("%d+") do table.insert(a, d) end
			for d in t:gsub("P3K", ""):gsub("1re", ""):gmatch("%d+") do table.insert(b, d) end
			table.sort(a) table.sort(b)
			if table.concat(a, " ") ~= table.concat(b, " ") and not s:find("half") then n += 1 print("      other numbers: ", s, t) end
			if t:find("[{}]") then n += 1 print("      a hole is left: ", t) end
		end
	end
	local miss, one = 0, nil
	for s in W.missing do miss += 1 one = s end
	check(lang .. " has all texts", miss == 0, miss > 0 and `{miss} missing, like "{one}". lune run tools/words {lang}` or nil)
	check(lang .. " keeps the numbers", n == 0)
	W.missing = nil
	check(lang .. " leaves unknown text alone", W.say("Xyzzy plugh 12") == "Xyzzy plugh 12" and W.say("Someone_99") == "Someone_99" and W.say("Guard the stand for Xyzzy seconds") == "Guard the stand for Xyzzy seconds" and W.say("12:40") == "12:40" and W.say("") == "")
	for _, s in { "Guard the stand for 45 seconds", "Great hard hat, level 3 of 30", "Next: Adopt: Duckling", "Clear 190 zombies. Small fry!", "Fireworks + Lawnmower + 2 more" } do print("      " .. s .. " -> " .. W.say(s)) end
	local t0 = os.clock()
	for i = 1, 10000 do W.say(i % 4 == 0 and `{i} / 9999 cleared` or i % 4 == 1 and `{i} coins   {i // 3} cleared` or i % 4 == 2 and "Next groceries" or tostring(i)) end
	local ms = (os.clock() - t0) * 1000
	check(lang .. " is quick: 10,000 texts, half of them new", ms < 400, math.floor(ms) .. " ms")
end
check("English and languages we do not have stay English", W.set("en-us") == nil and W.say("Play") == "Play" and W.set("ja-jp") == nil and W.say("Play") == "Play" and W.set(nil) == nil)
local t0 = os.clock()
for i = 1, 10000 do W.say("Next groceries") end
print(`      English: 10,000 texts in {math.floor((os.clock() - t0) * 1e5) / 100} ms`)
print(bad == 0 and "ALL GOOD" or "WRONG " .. bad)
