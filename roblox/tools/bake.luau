-- Run by build.sh: puts the finished street into the place file, so it is visible in Studio before you press Play.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local env = { Instance = roblox.Instance, Enum = roblox.Enum, CFrame = roblox.CFrame, Vector3 = roblox.Vector3, Color3 = roblox.Color3, UDim2 = roblox.UDim2, Font = roblox.Font }
env.Random = {
	new = function(seed)
		local s = seed
		local function nxt()
			s = (s * 16807) % 2147483647
			return s / 2147483647
		end
		return { NextNumber = function() return nxt() end, NextInteger = function(_, a, b) return a + math.floor(nxt() * (b - a + 1)) end }
	end,
}
local function load(p)
	return luau.load(fs.readFile(p), { debugName = p, environment = env })()
end
local place = roblox.deserializePlace(fs.readFile("HordeStreet.rbxl"))
load("src/shared/Street.luau").build(load("src/shared/Data.luau"), load("src/shared/Models.luau")).Parent = place:GetService("Workspace")
fs.writeFile("HordeStreet.rbxl", roblox.serializePlace(place))
print("street parts: " .. #place:GetService("Workspace"):GetDescendants())
