-- Tells Roblox what players do, so you can see where they stop. Look at it in the Creator Dashboard under Analytics:
-- "Funnels" for the first steps of a new player, "Economy" for coins, "Custom events" for the rest.
-- Nothing here may ever break the game, so every call is wrapped. No names or chat are sent.
local Track = {}
local Service
pcall(function()
	Service = game:GetService("AnalyticsService")
end)
Track.STEPS = { "Joined", "Pressed Play", "Took a first bag", "Finished level 1", "Started level 2", "Learned a talent", "Finished level 3", "Finished level 5" }

local function try(fn)
	if Service then
		task.spawn(function()
			pcall(fn)
		end)
	end
end
-- One step of the first visit. P.steps remembers how far they got, so each step counts once
function Track.step(player, P, n)
	if n == P.steps + 1 or n > P.steps and P.steps > 0 then
		for i = P.steps + 1, n do
			try(function()
				Service:LogOnboardingFunnelStepEvent(player, i, Track.STEPS[i])
			end)
		end
		P.steps = n
		P.dirty = true
	end
end
local function mode(level, encore)
	return (encore or 0) > 0 and `Encore {encore}` or level == 0 and "Night" or level == -1 and "Daily" or level == -2 and "Giant" or "Levels"
end
function Track.start(player, level, name, encore)
	try(function()
		Service:LogProgressionStartEvent(player, mode(level, encore), math.max(level, 1), name)
	end)
end
-- r: won, level, done (0 to 1), secs, team
function Track.finish(player, r, name, goal)
	try(function()
		if r.won or r.level == 0 then
			Service:LogProgressionCompleteEvent(player, mode(r.level, r.encore), math.max(r.level, 1), name)
		else
			Service:LogProgressionFailEvent(player, mode(r.level, r.encore), math.max(r.level, 1), name)
		end
	end)
	try(function()
		Service:LogCustomEvent(player, r.won and "Won " .. goal or "Lost " .. goal, math.floor(r.secs or 0))
	end)
	if not r.won and r.level > 0 and (r.encore or 0) == 0 then -- how close it was tells you if a level is too hard
		try(function()
			-- the level goes in a field of its own: Roblox keeps only 100 different event names
			Service:LogCustomEvent(player, "Lost a level", math.floor((r.done or 0) * 100), { [Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = `Level {r.level}` })
		end)
	end
	if (r.team or 1) > 1 then
		try(function()
			Service:LogCustomEvent(player, "Played as a team", r.team)
		end)
	end
end
function Track.coins(player, n, total, why) -- earned (more than 0) or spent
	if n ~= 0 then
		try(function()
			Service:LogEconomyEvent(player, n > 0 and Enum.AnalyticsEconomyFlowType.Source or Enum.AnalyticsEconomyFlowType.Sink, "Coins", math.abs(n), total, n > 0 and "Gameplay" or "Shop", why)
		end)
	end
end
function Track.event(player, name, n)
	try(function()
		Service:LogCustomEvent(player, name, n or 1)
	end)
end
return Track
