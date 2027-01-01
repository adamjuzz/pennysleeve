-- Lines up models for a picture. lune run test/gallery OUT.json name,name,... A name with a + is the light version (tools/lite.py)
local process = require("@lune/process")
local Fake = require("./fake")
local F = Fake.new({})
local roblox = require("@lune/roblox")
local Models = F.use(F.place:GetService("ReplicatedStorage").Shared.Models)
local parts, names = {}, process.args[2]:split(",")
local SH = F.place:GetService("ReplicatedStorage").Shared
local need = {}
for _, n in names do table.insert(need, n) end
local ok = F.use(SH.Meshes).load(need)
print("meshes", ok, F.use(SH.Meshes).why)
local gap, zoom = tonumber(process.args[3] or 6), tonumber(process.args[4] or 1)
for i, n in names do
	local at = roblox.CFrame.new(((i - 1) % 7 - 3) * gap, 0, ((i - 1) // 7 * 8 - 6) * gap / 6) * roblox.CFrame.Angles(0, 0.35, 0)
	local light = n:sub(-1) == "+"
	if light then n = n:sub(1, -2) end
	local m = Models.build(n:split("/")[1], 1, nil, n:split("/")[2], light)
	for j, p in m.parts do
		local cf = at * m.offs[j]
		table.insert(parts, { k = p.ClassName == "MeshPart" and p.MeshId or p:FindFirstChildOfClass("SpecialMesh") and "ball" or p.Shape.Name, m = { cf:GetComponents() }, s = { p.Size.X, p.Size.Y, p.Size.Z }, c = "#" .. p.Color:ToHex(), o = 1, n = p.Material.Name == "Neon", sh = true })
	end
end
local cam = roblox.CFrame.lookAt(roblox.Vector3.new(0, 24, 30) * (gap / 6 * zoom), roblox.Vector3.new(0, 1, 2))
require("@lune/fs").writeFile(process.args[1], require("@lune/serde").encode("json", { w = 1300, h = 900, cam = { cam:GetComponents() }, fov = 45, parts = parts, meshes = F.meshList(), gui = {}, bright = 2.4, amb = "#b08a80", me = { 0, 0 } }))
