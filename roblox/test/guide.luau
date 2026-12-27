-- A brand-new player's first run: what they are told, and when. Run: lune run test/guide
local Fake = require("./fake")
local V3 = require("@lune/roblox").Vector3
local F = Fake.new({ touch = true })
F.runServer()
F.me = F.addPlayer("New", 7)
F.runClient()
for _ = 1, 30 do F.step(1 / 30) end
local want
F.event(F.place:GetService("ReplicatedStorage").Msg, "OnClientEvent"):Connect(function(what, a) if what == "bags" then want = #a > 0 and a[1] or nil end end)
F.ask(F.me, "play", 1)
local steps, seen, count = { "Drag on the left", "He took your toolbox", "Walk onto the bag", "Every bag makes you", "Every zombie you clear", "You are doing great" }, {}, 0
for i = 1, 1700 do
	local r = F.root(F.me)
	local p, a = r.CFrame.Position, i / 30 * 0.7
	local d = V3.new((want and want.x or math.sin(a) * 26) - p.X, 0, (want and want.z or math.cos(a) * 26) - p.Z)
	if d.Magnitude > 1 then r.CFrame += d.Unit * 21 / 30 end
	F.step(1 / 30)
	for _, q in F.me:FindFirstChild("PlayerGui"):GetDescendants() do
		if q.ClassName == "TextLabel" and q.Visible then
			for _, s in steps do if not seen[s] and q.Text:find(s, 1, true) == 1 then seen[s] = true count += 1 print(string.format("%5.1f s  %s", i / 30, q.Text)) end end
		end
	end
end
print(count == #steps and #F.errors == 0 and "ALL GOOD" or "WRONG", count, "of", #steps, "errors", #F.errors)
