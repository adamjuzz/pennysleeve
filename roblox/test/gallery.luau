-- Lines up models for a picture. lune run test/gallery OUT.json name,name,...
local process = require("@lune/process")
local Fake = require("./fake")
local F = Fake.new({})
local roblox = require("@lune/roblox")
local Models = F.start(F.place:GetService("ReplicatedStorage").Shared.Models, "g")
local parts, names = {}, process.args[2]:split(",")
for i, n in names do
	local at = roblox.CFrame.new(((i - 1) % 7 - 3) * 6, 0, (i - 1) // 7 * 8 - 6) * roblox.CFrame.Angles(0, 0.35, 0)
	local m = Models.build(n, n == "foreman" and 1.2 or 1, nil, "4bd5f0")
	for j, p in m.parts do
		local cf = at * m.offs[j]
		table.insert(parts, { k = p:FindFirstChildOfClass("SpecialMesh") and "ball" or p.Shape.Name, m = { cf:GetComponents() }, s = { p.Size.X, p.Size.Y, p.Size.Z }, c = "#" .. p.Color:ToHex(), o = 1, n = p.Material.Name == "Neon", sh = true })
	end
end
local cam = roblox.CFrame.lookAt(roblox.Vector3.new(0, 30, 28), roblox.Vector3.new(0, 1, 2))
require("@lune/fs").writeFile(process.args[1], require("@lune/serde").encode("json", { w = 1300, h = 900, cam = { cam:GetComponents() }, fov = 45, parts = parts, gui = {}, bright = 2.4, amb = "#b08a80", me = { 0, 0 } }))
