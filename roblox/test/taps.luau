-- The sounds of buttons and menus: every button has them, one at a time, and success is only heard after the server said yes. Run: lune run test/taps
local Fake = require("./fake")
local wrong = 0
local function check(what, ok, more)
	if not ok then wrong += 1 end
	print((ok and "ok     " or "WRONG  ") .. what .. (more ~= nil and "  " .. tostring(more) or ""))
end
local F = Fake.new({ saved = { p7 = { ver = 2, level = 30, coins = 500, bolts = 50, wood = 1 } } })
F.runServer()
F.me = F.addPlayer("Tester", 7)
F.root(F.me).Parent:FindFirstChildOfClass("Humanoid").PlatformStand = false
F.runClient()
local heard, starts = {}, {}
local over = 0
F.onPlay = function(s)
	local k = s.Name:match("^Tap (%a+)$")
	if k then
		table.insert(starts, { k = k, t = F.t })
		if heard[#heard] ~= k then table.insert(heard, k) end
	end
end
local function go(n) for _ = 1, n or 40 do F.step(1 / 30) end end
local function what() local s = table.concat(heard, " ") table.clear(heard) return s end
go(60)
what()
local gui = F.me.PlayerGui
local function shown(b) while b and b.ClassName ~= "ScreenGui" do if b.Visible == false then return false end b = b.Parent end return true end
local function find(name, all) for _, b in gui:GetDescendants() do if b.ClassName == "TextButton" and b.Text:sub(1, #name) == name and (all or shown(b)) then return b end end error("no button " .. name) end
local function press(name) F.fire(find(name).Activated) go() return what() end

-- every button of every page
local n, bare = 0, {}
for _, b in gui:GetDescendants() do
	if b.ClassName == "TextButton" and b.AutoButtonColor and not b:GetAttribute("Quiet") then
		n += 1
		F.fire(b.MouseEnter) go(8)
		if what() ~= "hover" then table.insert(bare, b.Text ~= "" and b.Text or b:GetFullName()) end
	end
end
check("every button ticks under the mouse", #bare == 0 and n > 100, `{n} buttons {table.concat(bare, ", ")}`)
F.fire(find("Kick", true).MouseEnter) go(8)
check("the kick keeps its own sound", what() == "")

check("a page opens", press("Gear") == "open")
check("the same page again is only a press", press("Gear") == "press")
check("back to the street closes", press("Street") == "close")
check("a page of a page", press("Skills") == "open" and press("Hats") == "open")

local function ask(w, a) F.ask(F.me, w, a) go() return what() end
check("yes from the server", ask("sound") == "", "turned off: silent")
check("silent while off", press("Gear") == "" and press("Street") == "" and ask("open", "gold") == "")
check("on again", ask("sound") == "set")
check("a prize", ask("open", "wood") == "good")
check("no key left", ask("open", "wood") == "bad")
check("not open yet", ask("play", 60) == "bad")
check("nonsense for sale", ask("buy", "nothing") == "bad")
check("close the prize", press("Continue") == "close")

-- the wheel: nothing before it stands still
press("Daily") press("Spin")
heard = {}
F.fire(find("Spin (").Activated) go(45)
check("the wheel turns: only the press so far", what() == "press")
go(120)
check("the wheel stands still: the prize", what() == "good")
press("Continue")

-- never through each other
table.clear(starts)
local Taps = F.client(F.place:GetService("StarterPlayer").StarterPlayerScripts.Taps)
for _ = 1, 6 do for k in Taps.KINDS do Taps.play(k) end go(1) end
local t, most = {}, 0
for _, q in starts do t[q.t] = (t[q.t] or 0) + 1 most = math.max(most, t[q.t]) over += q.k ~= "good" and 1 or 0 end
check("all at once: only the strongest one", most == 1 and over == 0, `{#starts} notes`)
go() heard = {}
Taps.play("good") go(3) Taps.play("hover") Taps.play("open") go(1) go()
check("a weaker one does not cut in", what() == "good")
Taps.play("press") go(2) Taps.play("bad") go()
check("an answer follows the press", what() == "press bad")

-- a run and its result
Taps.hush(1) Taps.play("good") Taps.play("open") go(2)
check("quiet for the tune after a run", what() == "")
go()
check("Play", ask("play", 1) == "set")
F.tell("over", { won = false, level = 1, kills = 5, time = 80, stars = 0, got = {}, rank = 1, ups = 0, done = 0.1 }) go(20)
check("no menu sounds through the result tune", what() == "")
-- a finger does not hover
F.finger = true
F.fire(find("Gear", true).MouseEnter) go(5)
check("a finger does not hover", what() == "")
check("no errors", #F.errors == 0, F.errors[1])
print(wrong == 0 and "ALL GOOD" or `{wrong} WRONG`)
if wrong > 0 then error("taps test failed") end
