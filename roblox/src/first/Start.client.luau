-- The first thing that runs when somebody joins: our own loading screen instead of Roblox's. See Loading.luau
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local Loading = require(script.Parent:WaitForChild("Loading"))
Loading.show()
ReplicatedFirst:RemoveDefaultLoadingScreen()
Loading.step(0.05)
if not game:IsLoaded() then
	game.Loaded:Wait()
end
Loading.step(0.2)
