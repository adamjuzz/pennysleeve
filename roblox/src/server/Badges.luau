-- Roblox badges: a keepsake on your Roblox profile for what you did here.
-- 1. Make each one in the Creator Dashboard (your game > Engagement > Badges). Five a day are free. Make them in the order below.
--    Picture: store/badges/KEY.png. Name and description: copy them from here.
-- 2. Copy its number ("Copy Asset ID") and paste it into `id`. While an id is 0 nobody gets that badge, and nothing else changes.
-- Whoever earned a badge before it had a number gets it on the next visit. Roblox itself shows the message when somebody gets one.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local BadgeService = game:GetService("BadgeService")
local Data = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Data)
local Badges = {}

-- got: what the save says. A save only ever grows in these things, so a badge can always be given later
local function level(n)
	return function(P)
		return P.beaten >= n
	end
end
Badges.LIST = {
	-- the first visits
	{ key = "first", id = 0, name = "First Street Cleared", text = "Win level 1.", got = level(1) },
	{ key = "boss", id = 0, name = "Boss Beater", text = "Beat your first boss.", got = function(P)
		for _, e in Data.ALBUM do
			if Data.FOES[e[1]].boss and (P.album[e[1]] or 0) > 0 then
				return true
			end
		end
		return false
	end },
	{ key = "team", id = 0, name = "Better Together", text = "Win in a team with another player.", got = function(P)
		return P.teamDay > 0
	end },
	{ key = "daily", id = 0, name = "Daily Winner", text = "Win a daily challenge. It opens at level 3.", got = function(P)
		return P.dailies >= 1
	end },
	{ key = "level10", id = 0, name = "Level 10: Tyre King", text = "Win level 10 and beat Tyre King.", got = level(10) },
	-- the first weeks
	{ key = "night", id = 0, name = "Night Owl", text = "Hold out 5 minutes in All night. It opens at level 5.", got = function(P)
		return P.night >= 300
	end },
	{ key = "level20", id = 0, name = "Level 20: The Ringmaster", text = "Win level 20 and beat The Ringmaster.", got = level(20) },
	{ key = "week", id = 0, name = "What a Week", text = "Finish a weekly event.", got = function(P)
		return P.weeks >= 1
	end },
	{ key = "level30", id = 0, name = "Level 30: Madame Honeywax", text = "Win level 30 and beat Madame Honeywax.", got = level(30) },
	{ key = "level40", id = 0, name = "Level 40: DJ Moan", text = "Win level 40 and beat DJ Moan.", got = level(40) },
	-- the long road
	{ key = "level50", id = 0, name = "Level 50: Auntie Purl", text = "Win level 50 and beat Auntie Purl.", got = level(50) },
	{ key = "level60", id = 0, name = "Level 60: Mayor Mould", text = "Win level 60, the last street, and beat Mayor Mould.", got = level(60) },
	{ key = "encore", id = 0, name = "Once More!", text = "Finish Encore 1: all 60 levels again, but tougher.", got = function(P)
		return P.encores >= 1
	end },
	{ key = "album", id = 0, name = "Met Them All", text = "Clear every zombie, monster and boss in the album at least once.", got = function(P)
		for _, e in Data.ALBUM do
			if (P.album[e[1]] or 0) < 1 then
				return false
			end
		end
		return true
	end },
	{ key = "encore5", id = 0, name = "Star of Horde Street", text = "Finish all five encores. There is nothing harder here.", got = function(P)
		return P.encores >= 5
	end },
}

Badges.TRY = { 3, 10, 30 } -- seconds to wait after Roblox did not answer
Badges.REST = 120 -- after that, how long to leave it alone
local state = {} -- [player] = { done = { [key] = true }, known, busy, rest }
Players.PlayerRemoving:Connect(function(player)
	state[player] = nil
end)

local function ask(S, player, what, fn) -- a few tries, slower each time. Returns: did it answer, what it said
	for try = 0, #Badges.TRY do
		if state[player] ~= S then -- they left
			return false
		end
		local ok, got = pcall(fn)
		if ok then
			return true, got
		elseif try == #Badges.TRY then
			warn(`Horde Street: badges: {what} did not work`, got)
			S.rest = os.clock() + Badges.REST
		else
			task.wait(Badges.TRY[try + 1])
		end
	end
	return false
end
local function due(S, P) -- the next badge to hand over
	for _, B in Badges.LIST do
		if B.id ~= 0 and not S.done[B.key] and B.got(P) then
			return B
		end
	end
	return nil
end
local function work(S, player, P)
	if not S.known then -- once per visit: which ones do they have already?
		local ids = {}
		for _, B in Badges.LIST do
			if B.id ~= 0 then
				table.insert(ids, B.id)
			end
		end
		local ok, have = ask(S, player, "looking up what a player has", function()
			return BadgeService:GetUserBadgesAsync(player.UserId, ids)
		end)
		if not ok then
			return
		end
		for _, H in have do
			for _, B in Badges.LIST do
				if B.id == H.BadgeId then
					S.done[B.key] = true
				end
			end
		end
		S.known = true
	end
	while true do
		local B = due(S, P)
		if not B or state[player] ~= S then
			return
		end
		local ok, given = ask(S, player, `giving "{B.name}"`, function()
			return BadgeService:AwardBadgeAsync(player.UserId, B.id)
		end)
		if not ok then
			return
		end
		S.done[B.key] = true -- also when Roblox said no: asking again on this visit changes nothing
		if not given then
			warn(`Horde Street: Roblox did not give the badge "{B.name}". Is it enabled, and is its number right?`)
		end
		task.wait(0.5)
	end
end
local function check(player, P)
	local S = state[player]
	if not S then
		if not player.Parent then
			return
		end
		S = { done = {}, rest = 0 }
		state[player] = S
	end
	if RunService:IsStudio() then
		for _, B in Badges.LIST do
			if B.id == 0 and not S.done[B.key] and B.got(P) then
				S.done[B.key] = true
				print(`Horde Street: badge earned: {B.name}. Put its number in Badges.luau to really give it`)
			end
		end
	end
	if S.busy or os.clock() < S.rest or not due(S, P) then
		return
	end
	S.busy = true
	task.spawn(function()
		pcall(work, S, player, P)
		S.busy = false
	end)
end
-- Called whenever something in the save changed. Cheap when there is nothing to give; never waits, never breaks the caller.
function Badges.check(player, P)
	local ok, err = pcall(check, player, P)
	if not ok then
		warn("Horde Street: badges: " .. tostring(err))
	end
end
return Badges
