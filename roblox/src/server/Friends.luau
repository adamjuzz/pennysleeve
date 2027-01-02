-- Playing with friends: the list that compares you with them, and the shortest way into each other's team.
-- The numbers of somebody who is not here come from one ordered store: one whole number per player, so one request per friend.
-- Names come from Roblox's own list of your friends, so nobody sees a name that is not a friend's.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local Extra = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Extra)
local Friends = {}

local MOST = 200 -- friends looked at; Roblox lets most people have no more
local ROWS = 60 -- sent at once
local FRESH, NEVER, LIST = 600, 1800, 900 -- seconds a number, "has never played" and a list of friends are good for
local SPARE = 25 -- requests a minute that stay free for the other things
local WRITE = 60 -- seconds between two writes for one player

-- ---------- One number for everything ----------
-- From the left: how far (3 digits: encore times 100 plus the level), best night in seconds (5), which week (3), stamps in that week (4).
-- 15 digits, so Roblox keeps it exactly
function Friends.pack(P)
	local far = P.level
	for n, lv in P.enc do
		far = lv > 0 and n * 100 + lv or far
	end
	return (math.min(far, 999) * 1e5 + math.min(P.night, 99999)) * 1e7 + P.week % 1000 * 1e4 + math.min(P.event, 9999)
end
function Friends.unpack(v, now) -- far, night, stamps this week. nil when it is not one of ours
	if type(v) ~= "number" or v ~= v or v < 1e12 or v >= 1e15 then
		return nil
	end
	v = math.floor(v)
	local low, high = v % 1e7, v // 1e7
	return high // 1e5, high % 1e5, low // 1e4 == Extra.week(now) % 1000 and low % 1e4 or 0
end

-- h: profiles, rooms(player) -> room, playing(player), moveTo(player, room), send(player, ...), tone(player, kind), friends(player, id) -> true or false, event(player, name)
function Friends.new(h)
	local self = { ACT = {} }
	local profiles, send = h.profiles, h.send
	local board
	pcall(function()
		board = DataStoreService:GetOrderedDataStore("HordeStreet-friends-v1")
	end)
	local known, size = {}, 0 -- [user id] = { v = the number or false, t = when }: shared by everybody here
	local lists, busy, asked, wrote, went = {}, {}, {}, {}, {}

	-- ---------- Your own number ----------
	function self.write(player, P, last) -- after a run, and when somebody leaves
		if not (board and P and P.canSave) then
			return
		end
		local v, was = Friends.pack(P), wrote[player] or { t = -1e9 }
		if was.v == v or not last and os.clock() - was.t < WRITE then
			return
		end
		wrote[player] = { v = v, t = os.clock() }
		known[player.UserId] = { v = v, t = os.clock() }
		pcall(function()
			board:SetAsync(tostring(player.UserId), v)
		end)
	end

	-- ---------- The list ----------
	local function room() -- may we ask one more now?
		local ok, n = pcall(function()
			return DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.OrderedRead)
		end)
		return not ok or n > SPARE
	end
	local function names(player) -- who your friends are
		local L = lists[player]
		if L and os.clock() - L.t < LIST then
			return L.list
		end
		local list = {}
		local ok = pcall(function()
			local pages = Players:GetFriendsAsync(player.UserId)
			while true do
				for _, q in pages:GetCurrentPage() do
					if type(q.Id) == "number" and #list < MOST then
						table.insert(list, { id = q.Id, name = q.DisplayName or q.Username })
					end
				end
				if pages.IsFinished or #list >= MOST then
					break
				end
				pages:AdvanceToNextPageAsync()
			end
		end)
		if not ok and #list == 0 then
			return L and L.list or nil
		end
		if profiles[player] then
			lists[player] = { list = list, t = os.clock() }
		end
		return list
	end
	local function rows(player, list, done) -- what we know by now
		local out, now, here = {}, os.time(), {}
		local function add(id, name, v, who)
			local far, night, week = Friends.unpack(v, now)
			if far then
				table.insert(out, { id = id, name = name, far = far, night = night, week = week, here = who ~= nil or nil, busy = who and h.playing(who) or nil })
			end
		end
		local P = profiles[player]
		if not P then
			return
		end
		add(player.UserId, player.DisplayName, Friends.pack(P), player)
		for other in P.pals or {} do
			if profiles[other] then
				here[other.UserId] = true
				add(other.UserId, other.DisplayName, Friends.pack(profiles[other]), other)
			end
		end
		for _, q in list or {} do
			local K = known[q.id]
			if not here[q.id] and K and K.v then
				add(q.id, q.name, K.v)
			end
		end
		table.sort(out, function(a, b)
			if (a.here or false) ~= (b.here or false) then -- the ones who are here always fit
				return a.here == true
			end
			return a.far > b.far or a.far == b.far and a.id < b.id
		end)
		send(player, "pals", { rows = table.move(out, 1, math.min(#out, ROWS), 1, {}), done = done, off = list == nil or nil })
	end
	function self.ACT.pals(player) -- somebody opened the page
		if busy[player] or asked[player] and os.clock() - asked[player] < 3 then
			return
		end
		asked[player], busy[player] = os.clock(), true
		task.spawn(function()
			pcall(function()
				local list = names(player)
				rows(player, list, false)
				local t0, n = os.clock(), 0
				for _, q in board and list or {} do
					local K = known[q.id]
					if K and os.clock() - K.t < (K.v and FRESH or NEVER) then
						continue
					end
					while not room() and os.clock() - t0 < 90 and profiles[player] do
						task.wait(2)
					end
					if not profiles[player] or not room() then
						break
					end
					local ok, v = pcall(function()
						return board:GetAsync(tostring(q.id))
					end)
					if ok then
						if not K then
							size += 1
							if size > 5000 then
								known, size = {}, 1
							end
						end
						known[q.id] = { v = v or false, t = os.clock() }
					end
					n += 1
					if n % 10 == 0 then
						rows(player, list, false)
					end
					task.wait(0.1)
				end
				rows(player, list, true)
			end)
			busy[player] = nil
		end)
	end

	-- ---------- Into the same team ----------
	local function seat(player, host) -- true when they are in one team now
		local R = h.rooms(host)
		if not R or R == h.rooms(player) then
			return R ~= nil
		end
		if h.moveTo(player, R) then
			send(host, "toast", `{player.DisplayName} joined your team`)
			send(player, "toast", `You are in the team of {host.DisplayName}`)
			h.event(player, "Joined a friend")
			return true
		end
		send(player, "toast", "That team is full")
		return false
	end
	local function fetch(player, id, auto) -- to the server where this friend plays
		local ok = pcall(function()
			local Teleport = game:GetService("TeleportService")
			local _, _, place, job = Teleport:GetPlayerPlaceInstanceAsync(id)
			assert(place == game.PlaceId and type(job) == "string" and job ~= "" and job ~= game.JobId)
			local o = Instance.new("TeleportOptions")
			o.ServerInstanceId = job
			o:SetTeleportData({ host = id })
			Teleport:TeleportAsync(place, { player }, o)
		end)
		if not ok and not auto then
			send(player, "toast", "Could not get there. Try again later")
			h.tone(player, "bad")
		end
	end
	local function whom(player) -- who they came for: a user id, and whether a trip to another server may follow
		local id, trip = player.FollowUserId, false
		local ok, J = pcall(function()
			return player:GetJoinData()
		end)
		J = ok and type(J) == "table" and J or {}
		local T = type(J.TeleportData) == "table" and J.TeleportData or nil
		if T then
			id = T.host -- already brought here for this friend: not a second time
		elseif type(id) ~= "number" or id <= 0 then
			id, trip = J.ReferredByPlayerId, true
			if type(id) ~= "number" or id <= 0 then
				pcall(function()
					id = game:GetService("HttpService"):JSONDecode(J.LaunchData).host
				end)
			end
		end
		if type(id) ~= "number" or id ~= id or id <= 0 or id > 2 ^ 53 or id ~= math.floor(id) or id == player.UserId then
			return nil
		end
		return id, trip
	end
	function self.arrive(player) -- followed a friend, or came through an invite: play together right away
		local id, trip = whom(player)
		if not id or not h.friends(player, id) then -- anybody can write a name into a link, so only real friends count
			return
		end
		for _ = 1, 20 do
			local host = Players:GetPlayerByUserId(id)
			if not player.Parent or not profiles[player] then
				return
			elseif host and profiles[host] then
				seat(player, host)
				return
			elseif not host and trip then
				fetch(player, id, true)
				return
			elseif not host then
				return
			end
			task.wait(0.5) -- they are here, but their save is still loading
		end
	end
	function self.ACT.follow(player, id) -- "Join" on the list: a friend in another server, or in this one
		if type(id) ~= "number" or id ~= id or id == player.UserId or h.playing(player) or went[player] and os.clock() - went[player] < 8 then
			h.tone(player, "bad")
			return
		end
		went[player] = os.clock()
		task.spawn(function()
			if not h.friends(player, id) or not profiles[player] or h.playing(player) then
				h.tone(player, "bad")
				return
			end
			local host = Players:GetPlayerByUserId(id)
			if host and profiles[host] then
				h.tone(player, seat(player, host) and "good" or "bad")
			else
				send(player, "toast", "On your way to your friend")
				h.tone(player, "set")
				fetch(player, id)
			end
		end)
	end

	function self.gone(player)
		lists[player], busy[player], asked[player], wrote[player], went[player] = nil, nil, nil, nil, nil
	end
	return self
end

return Friends
