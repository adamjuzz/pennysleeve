-- Players joining, leaving, falling over, buying, cheating and saving. lune run test/server 1|2|3|4
local roblox = require("@lune/roblox")
local Fake = require("./fake")
local bad = 0
local function check(name, ok, got)
	if not ok then bad += 1 end
	print((ok and "ok    " or "WRONG ") .. name .. (got ~= nil and " -> " .. tostring(got) or ""))
end
local function world(opt)
	local F = Fake.new(opt or {})
	F.runServer()
	local seen = {}
	F.clientOn = true
	local rs = F.place:GetService("ReplicatedStorage")
	rs.Msg.OnClientEvent:Connect(function(what, a, b) seen[what] = a seen.n = (seen.n or 0) + 1 if what == "me" then seen.last = a end end)
	return F, seen
end
local function run(F, secs) for _ = 1, math.floor(secs * 30) do F.step(1 / 30, true) end end

local part = require("@lune/process").args[1] or "1"
if part == "1" then
-- Buying, and asking for things you may not have
local F, seen = world({ saved = { p1 = { level = 3, coins = 100, shop = { atk = 1 } } } })
F.me = F.addPlayer("One", 1) F.ask(F.me, "hello")
check("save loads", seen.profile.level == 3 and seen.profile.coins == 100 and seen.profile.shop.atk == 1)
run(F, 0.2) F.ask(F.me, "buy", "hp") run(F, 0.2)
check("buying takes coins", seen.profile.coins == 60 and seen.profile.shop.hp == 1, seen.profile.coins)
F.ask(F.me, "buy", "life") run(F, 0.2) check("cannot buy without coins", seen.profile.shop.life == 0)
for _, junk in { { "play", 9 }, { "play", 0 / 0 }, { "play", 1.5 }, { "play", "x" }, { "play", -1 }, { "buy", "nope" }, { "buy", {} }, { {}, {} }, { nil }, { "kick" }, { "leave" } } do F.ask(F.me, junk[1], junk[2]) run(F, 0.1) end
check("junk messages do nothing", seen.start == nil and #F.errors == 0)

-- Two players, one joins late, one falls and is helped up
F.ask(F.me, "play", 1) run(F, 6)
check("run starts", seen.start and seen.start.level == 1)
local two = F.addPlayer("Two", 2)
run(F, 2)
check("late player is in", two.Character ~= nil and #F.errors == 0)
F.root(F.me).CFrame = roblox.CFrame.new(60, 3, 60)
run(F, 0.2) F.ask(F.me, "leave") run(F, 0.5)
check("player falls over", seen.last.down == true and F.root(F.me).Anchored == true)
F.root(two).CFrame = roblox.CFrame.new(62, 3, 60) run(F, 3.2)
check("friend helps them up", seen.last.down == false and F.root(F.me).Anchored == false, seen.last.up)
-- a new body in the middle of the run
F.char(two, 0, 0) run(F, 1) check("respawn keeps the place", F.root(two).CFrame.Position.X > 40, F.root(two).CFrame.Position.X)
-- the other one leaves
table.remove(F.players, table.find(F.players, two)) F.fire(F.place:GetService("Players").PlayerRemoving, two) run(F, 1)
check("leaving saves", F.saved.p2 ~= nil and F.saved.p2.level == 1)
run(F, 75)
check("level ends and pays", seen.over ~= nil and seen.over.coins > 0, seen.over and (seen.over.won and "won " or "lost ") .. seen.over.coins)
check("progress saved", F.saved.p1.coins == seen.profile.coins, F.saved.p1.coins)
run(F, 7) seen.start = nil F.ask(F.me, "play", 2) run(F, 1) check("can play again", seen.start and seen.start.level == 2)
F.close() check("no script errors", #F.errors == 0, #F.errors)

elseif part == "2" then
-- Alone and everyone leaves
local G = world() G.me = G.addPlayer("A", 5) G.ask(G.me, "hello") run(G, 0.2) G.ask(G.me, "play", 1) run(G, 5)
table.remove(G.players, 1) G.fire(G.place:GetService("Players").PlayerRemoving, G.me) run(G, 5)
check("empty server is quiet", #G.errors == 0)

elseif part == "3" then
-- If loading fails, the old save must not be overwritten
local H, hs = world({ badload = true, saved = { p1 = { level = 9, coins = 5000 } } })
H.me = H.addPlayer("One", 1) H.ask(H.me, "hello") run(H, 8)
check("plays without a save", hs.profile and hs.profile.level == 1 and hs.profile.saving == false)
H.ask(H.me, "play", 1) run(H, 4) H.ask(H.me, "leave") run(H, 2)
check("old save is safe", H.saved.p1.level == 9 and H.saved.p1.coins == 5000)
elseif part == "4" then
-- Not published yet: no saving at all, still playable
local I, is = world({ nostore = true }) I.me = I.addPlayer("One", 1) I.ask(I.me, "hello") run(I, 0.3) I.ask(I.me, "play", 1) run(I, 3)
check("works in Studio without saving", is.start ~= nil, #I.errors)
end
print(bad == 0 and "ALL GOOD" or bad .. " WRONG")
