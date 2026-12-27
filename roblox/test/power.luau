-- How strong each weapon is on its own: damage per second on a moving crowd, at level 1, 3, 5 and both final forms. lune run test/power weapon,weapon
local Fake = require("./fake")
local process = require("@lune/process")
local F = Fake.new({})
local Sim, D = F.server(F.place:GetService("ServerScriptService").Sim), F.server(F.place:GetService("ReplicatedStorage").Shared.Data)
Sim.init(D)
for _, k in process.args[1]:split(",") do
	local row, hurt = {}, {}
	for _, c in { { 1 }, { 3 }, { 5 }, { 5, 1 }, { 5, 2 } } do
		local sum, bites = 0, 0
		for seed = 1, 2 do
			local s = Sim.new(5, seed)
			s:addPlayer(1, { start = k, startLevel = c[1], hp = 1e6 }, 0, 0)
			s.director = function() end
			local p = s.players[1]
			p.evo[k], p.bagWait, s.t = c[2], 1e9, 1
			for i = 1, 40 do local e = s:spawn("walker", math.sin(i * 2.4) * (12 + i * 0.8), math.cos(i * 2.4) * (12 + i * 0.8)) e.rise, e.hp, e.max = 0, 1e7, 1e7 end
			for t = 1, 20 * 20 do
				p.x, p.z = math.sin(t / 60) * 22, math.cos(t / 45) * 22
				s.fx = {}
				s:step(0.05)
			end
			for _, e in s.foes do sum += 1e7 - e.hp end
			bites += p.max - p.hp
		end
		table.insert(row, math.floor(sum / 40)) table.insert(hurt, math.floor(bites / 2))
	end
	print(string.format("%-7s", k), "damage/s " .. table.concat(row, " "), "  bites " .. table.concat(hurt, " "))
end
