-- The server owns the game: it runs the rules, saves progress and tells every client what to draw.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Data = require(Shared.Data)
local Net = require(Shared.Net)
local Models = require(Shared.Models)
local Progress = require(Shared.Progress)
local Store = require(Shared.Store)
local Extra = require(Shared.Extra)
local Giant = require(Shared.Giant)
local Season, Looks = require(Shared.Season), require(Shared.Looks)
local Market = game:GetService("MarketplaceService")
local STUDIO = RunService:IsStudio()
local rng = Random.new()
local Street = require(Shared.Street)
local Track = require(script.Parent.Track)
local Guard = require(script.Parent.Guard)
local Sim = require(script.Parent.Sim).init(Data)
local Msg: RemoteEvent = ReplicatedStorage:WaitForChild("Msg") :: any
local Snap: UnreliableRemoteEvent = ReplicatedStorage:WaitForChild("Snap") :: any

if not workspace:FindFirstChild("Street") then
	Street.build(Data, Models).Parent = workspace
end

-- ---------- Saving ----------
-- Needs a published place. In Studio, also turn on Game Settings > Security > "Enable Studio Access to API Services".
-- Without it the game still works, it just forgets your progress.
local store
do
	local ok, got = pcall(function()
		return DataStoreService:GetDataStore("HordeStreet-v1")
	end)
	if ok then
		store = got
	else
		warn("Horde Street: saving is off (" .. tostring(got) .. ")")
	end
end
local profiles = {} -- [player] = what Progress.clean returns, plus canSave and dirty
local ready = {} -- [player] = true once their game has loaded and is listening
local leaving = {} -- [user id] = how many last saves are still being written

-- Only one server may write a player's save at a time. The save carries the name of the server that has it (`lock`).
-- Without this, rejoining quickly could bring back an older save. `id` is different for every visit, also on the same server.
local visits = 0
local function stamp(id)
	return { job = game.JobId, id = id, t = os.time() }
end
local function load(player, quiet) -- quiet: trying again after it failed
	visits += 1
	local visit = visits
	local key, ok, got = "p" .. player.UserId, store == nil, nil
	local t0 = os.clock()
	while leaving[player.UserId] and os.clock() - t0 < 20 do -- this same server is still writing their last visit
		task.wait(0.2)
	end
	local fails, waits = 0, 0
	while store and not ok and fails < 4 and player.Parent do
		local busy = false
		local fine, err = pcall(function()
			store:UpdateAsync(key, function(old)
				busy = false
				local lock = type(old) == "table" and old.lock
				if type(lock) == "table" and lock.job ~= game.JobId and os.time() - (tonumber(lock.t) or 0) < 180 and waits < 6 then
					busy = true
					return nil -- another server has it: change nothing
				end
				local new = type(old) == "table" and old or {}
				new.lock, got = stamp(visit), new
				return new, { player.UserId } -- so that Roblox can tell whose it is
			end)
		end)
		if fine and not busy then
			ok = true
		elseif fine then
			waits += 1 -- after about 15 seconds that server must be gone, so take it over
			task.wait(2.5)
		else
			fails += 1
			if fails < 4 then
				task.wait(fails)
			elseif not quiet then
				warn("Horde Street: could not load this player's save, so it will not be changed", err)
			end
		end
	end
	local fine, P = pcall(Progress.clean, ok and got or nil, os.time())
	if not fine then -- a save nobody can read: play without it and leave it as it is, so it can still be rescued
		warn("Horde Street: this player's save is broken and will not be changed", P)
		ok, P = false, Progress.clean(nil, os.time())
	end
	P.canSave = ok and store ~= nil -- if loading failed, saving would wipe real progress
	P.visit = visit
	return P
end

local function copyOf(v) -- a plain copy, without the two marks only the server needs
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, q in v do
		if k ~= "canSave" and k ~= "dirty" and k ~= "lock" and k ~= "pals" and k ~= "visit" and k ~= "gone" then
			out[k] = copyOf(q)
		end
	end
	return out
end
local saving = 0
local function save(player, P, last) -- last: they are leaving, so let go of the save
	P = P or profiles[player]
	if not P or not P.canSave or P.gone or not (P.dirty or last) then
		return
	end
	P.gone = last -- nothing is written after the last save
	P.dirty = false
	saving += 1
	local ok, err, taken
	local tries, try_ = last and 4 or 2, 1
	for try = 1, tries do
		try_ = try
		ok, err = pcall(function()
			store:UpdateAsync("p" .. player.UserId, function(old)
				local lock = type(old) == "table" and old.lock
				-- no mark at all: the last save let go of it, and somebody else may have been here since
				taken = type(old) == "table" and not (type(lock) == "table" and lock.job == game.JobId and lock.id == P.visit)
				if taken or P.gone and not last then
					return nil
				end
				local copy = copyOf(P) -- the newest state, even if two saves overlap
				copy.passes, copy.friends = nil, nil -- Roblox remembers those
				copy.lock = not last and stamp(P.visit) or nil
				return copy, { player.UserId }
			end)
		end)
		if ok or try == tries then
			break
		end
		task.wait(try)
	end
	saving -= 1
	if P.gone and not last then
		return false
	elseif taken then
		P.canSave = false
		if last and try_ > 1 then -- an earlier try did arrive after all
			return true
		end
		warn("Horde Street: this player is on another server now, so this one stops saving")
		return false
	elseif not ok then
		P.dirty = true
		warn("Horde Street: could not save", err)
	end
	return ok
end

local function tone(player, kind) -- how it went, for the ear: "set", "good", "bad" or "close" (Client/Taps.luau)
	Msg:FireClient(player, "ui", kind)
end
local function tellProfile(player, note)
	local P = profiles[player]
	if P then
		Progress.newDay(P, os.time())
		require(script.Parent.Badges).check(player, P)
		local copy = copyOf(P)
		copy.saving, copy.now = P.canSave, os.time()
		Msg:FireClient(player, "profile", copy, note)
		local stats = player:FindFirstChild("leaderstats")
		if stats then
			stats.Level.Value = P.level
			stats.Rank.Value = P.rank
			stats.Zombies.Value = P.kills
		end
		if player:GetAttribute("Hat") ~= P.hat then -- everyone's device puts it on
			player:SetAttribute("Hat", P.hat)
		end
		if player:GetAttribute("Title") ~= P.title then
			player:SetAttribute("Title", P.title)
		end
		Looks.show(player, P)
	end
end

-- ---------- The longest nights in the world ----------
local board, top, names = nil, {}, {}
pcall(function()
	board = DataStoreService:GetOrderedDataStore("HordeStreet-night-v1")
end)
local function readTop()
	if not board then
		return
	end
	local ok, rows = pcall(function()
		return board:GetSortedAsync(false, 10):GetCurrentPage()
	end)
	if not ok then
		return
	end
	local list = {}
	for _, row in rows do
		local id = tonumber(row.key)
		if id and not names[id] then
			local fine, name = pcall(function()
				return Players:GetNameFromUserIdAsync(id)
			end)
			names[id] = fine and name or nil
		end
		table.insert(list, { id = id, name = names[id] or "Someone", secs = row.value })
	end
	top = list
	for player in ready do
		Msg:FireClient(player, "top", top)
	end
end
local function sendNight(player, secs) -- a new record
	local P = profiles[player]
	if board and P and P.canSave and secs > 0 then
		local ok = pcall(function()
			board:UpdateAsync(tostring(player.UserId), function(old)
				return math.max(tonumber(old) or 0, secs)
			end)
		end)
		if ok and (#top < 10 or secs > top[#top].secs) then
			readTop()
		end
	end
end
task.spawn(function()
	while true do
		readTop()
		task.wait(180)
	end
end)

-- ---------- Friends ----------
local function friendly(player) -- meets everyone already here
	for _, other in Players:GetPlayers() do
		if other ~= player then
			task.spawn(function()
				local ok, yes = pcall(function()
					return player:IsFriendsWithAsync(other.UserId)
				end)
				local A, B = profiles[player], profiles[other]
				if ok and yes and A and B then
					A.pals, B.pals = A.pals or {}, B.pals or {}
					A.pals[other], B.pals[player] = true, true
				end
				for _, q in { player, other } do
					local P = profiles[q]
					if ok and yes and P then
						P.friends = 0
						for _ in P.pals do
							P.friends += 1
						end
						tellProfile(q)
					end
				end
			end)
		end
	end
end
local function goodbye(player)
	for other, P in profiles do
		if P.pals and P.pals[player] then
			P.pals[player] = nil
			P.friends -= 1
			tellProfile(other)
		end
	end
end

-- ---------- Teams ----------
-- Everyone plays in a room of their own. A team is a room with more people in it: they share one game, and nobody else
-- can walk into it. Many rooms run side by side on one server, all on the same spot; each client draws only its own.
-- room: { lead = player, crew = { players }, sim, phase = "lobby" | "run" | "over", overT, clock, n, trouble }
local rooms, roomOf = {}, {}
local serial = 0
local function newRoom(player)
	serial += 1
	local R = { id = serial, lead = player, crew = { player }, sim = nil, phase = "lobby", overT = 0, clock = rng:NextNumber() * Data.TICK, n = 0, trouble = 0 }
	rooms[R], roomOf[player] = true, R
	return R
end
local function mine(player) -- the running game of this player, and their part in it
	local R = roomOf[player]
	local sim = R and R.phase == "run" and R.sim
	return sim and sim.players[player.UserId], sim or nil, R
end
pcall(function() -- players walk through each other: strangers in other games stand on the same street
	local Physics = game:GetService("PhysicsService")
	Physics:RegisterCollisionGroup("People")
	Physics:CollisionGroupSetCollidable("People", "People", false)
end)
local function ghost(c)
	local function set(p)
		if p:IsA("BasePart") then
			pcall(function()
				p.CollisionGroup = "People"
			end)
		end
	end
	for _, p in c:GetDescendants() do
		set(p)
	end
	pcall(function()
		c.DescendantAdded:Connect(set)
	end)
end

local function rootOf(player)
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end
local function human(player)
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

-- ---------- Your corner: the place between runs ----------
local Corners = require(script.Parent.Corners).new({
	profiles = profiles, root = rootOf, tell = tellProfile, event = Track.event,
	busy = function(player)
		return roomOf[player] == nil or roomOf[player].phase ~= "lobby"
	end,
	friend = function(player, other)
		local P = profiles[player]
		return P and P.pals and P.pals[other] == true
	end,
	send = function(player, ...)
		Msg:FireClient(player, ...)
	end,
	spent = function(player, n, why)
		Track.coins(player, n, profiles[player].coins, why)
	end,
})

local Mates -- Friends.luau
local buy
local function tag(player) -- the gold name tag that comes with VIP
	local P, head = profiles[player], player.Character and player.Character:FindFirstChild("Head")
	if P and P.passes.vip and head and not head:FindFirstChild("VIP") then
		local g = Instance.new("BillboardGui")
		g.Name, g.Size, g.StudsOffset, g.AlwaysOnTop = "VIP", UDim2.fromScale(3.2, 1.1), Vector3.new(0, 2.6, 0), true
		local t = Instance.new("TextLabel")
		t.Size, t.BackgroundTransparency, t.Text, t.TextScaled = UDim2.fromScale(1, 1), 1, "VIP", true
		t.Font, t.TextColor3, t.TextStrokeTransparency, t.TextStrokeColor3 = Enum.Font.FredokaOne, Color3.fromHex("ffc62e"), 0, Color3.fromHex("2c1a33")
		t.Parent = g
		g.Parent = head
	end
end

local function lie(player, down) -- knocked over, or back up
	local h, r = human(player), rootOf(player)
	if h and r then
		h.WalkSpeed = down and 0 or Data.WALK
		h.PlatformStand = down
		r.Anchored = down
		if not down then
			pcall(function() -- their own device moves the body again, also when somebody else stands closer
				(r :: any):SetNetworkOwner(player)
			end)
		end
		local p = r.CFrame.Position
		if down then
			r.CFrame = CFrame.new(p.X, 1.2, p.Z) * CFrame.Angles(-math.pi / 2, 0, 0)
		else
			r.CFrame = CFrame.new(p.X, 3.5, p.Z)
		end
	end
end

local function news(player) -- what a run is, for someone who joins it
	local R = roomOf[player]
	local sim = R.sim
	Msg:FireClient(player, "start", { level = sim.level, encore = sim.encore, id = player.UserId, help = R.help and R.help[player], half = sim.half ~= nil or nil, look = sim.look or sim.daily and select(3, Data.daily(sim.daily)) or nil })
end
local function join(player, place)
	local P, R = profiles[player], roomOf[player]
	local sim = R and R.phase == "run" and R.sim
	if not (sim and P and ready[player]) or sim.players[player.UserId] then
		return
	end
	local own = Progress.power(P)
	for _, other in R.crew do -- a beginner next to a strong friend gets a hand, or they would fall at once
		if other ~= player and profiles[other] then
			local q = Progress.power(profiles[other])
			own.atk, own.hp, own.armor = math.max(own.atk, q.atk * 0.6), math.max(own.hp, q.hp * 0.6), math.max(own.armor, q.armor * 0.6)
		end
	end
	local n = Progress.helped(P, sim.level) -- lost here a few times: the neighbours lend a hand
	if n > 0 then
		Progress.lend(own, n)
		R.help = R.help or {}
		R.help[player] = n
	end
	-- everyone starts in the middle, or next to a friend who is already playing: the last street had its shops elsewhere
	local x, z = ((place or 1) - 1) % 3 * 4 - 4, 12 + ((place or 1) - 1) // 3 * 4
	for _, q in sim.players do
		if not place and not q.down then
			x, z = q.x + 2, q.z + 2
		end
	end
	Corners.leave(player)
	local r = rootOf(player)
	if r then
		r.CFrame = CFrame.new(x, 3.5, z)
	end
	sim:addPlayer(player.UserId, own, x, z)
	player:SetAttribute("Playing", true)
	news(player)
	Track.start(player, sim.level, Data.LEVELS[sim.level].name, sim.encore)
end

local function canOffer(sim, p, P) -- may this fallen player still get back up?
	return p.down and not p.quit and (p.revived or 0) < (sim.level == 0 and 1 or Store.MAX_REVIVES) and (P.revives > 0 or Store.PRODUCTS.revive.id ~= 0 or STUDIO)
end
local function offer(player, secs)
	local P, p, sim = profiles[player], mine(player)
	if P and p and canOffer(sim, p, P) then
		p.offerEnd = p.offerEnd or os.clock() + 150 -- a team is not kept waiting for ever
		p.offer = math.min(os.clock() + secs, p.offerEnd)
		Msg:FireClient(player, "offer", { secs = secs, have = P.revives })
	end
end
local function useRevive(player)
	local P, p, sim = profiles[player], mine(player)
	if P and p and P.revives > 0 and canOffer(sim, p, P) then
		P.revives -= 1
		P.dirty = true
		p.revived = (p.revived or 0) + 1
		p.offer, p.offerEnd = nil, nil
		sim:revive(p)
	end
end

local looking, match = {}, nil -- looking: [player] = true: happy to play with anyone
local grow
local function toLobby(R)
	R.phase, R.sim = "lobby", nil
	for _, player in R.crew do
		player:SetAttribute("Playing", false)
		pcall(lie, player, false)
		Msg:FireClient(player, "lobby")
	end
	for _, player in table.clone(R.crew) do
		if looking[player] then
			match(player)
		end
	end
end
local function start(R, level, base, half) -- half: go on from the middle of the game that was just lost
	local lv, encore = Extra.split(level)
	local sim
	if lv == Giant.CODE then -- as strong as the middle of the team
		local sum, n = 0, 0
		for _, player in R.crew do
			if profiles[player] then
				sum, n = sum + profiles[player].level, n + 1
			end
		end
		sim = Sim.giantRun(Giant, sum / math.max(n, 1), Giant.today(os.time()))
	else
		sim = Sim.new(lv, nil, base, math.floor(os.time() / 86400), Extra.encore(lv, encore))
	end
	function sim.wait()
		for _, player in R.crew do
			local P, p = profiles[player], sim.players[player.UserId]
			if P and p and canOffer(sim, p, P) and (p.offer == nil or os.clock() < p.offer) then
				return true
			end
		end
		if #R.crew > 1 then -- the whole team is down. Somebody who still has a revive and only let the time run out is asked once more. Nobody is asked to buy
			for _, player in R.crew do
				local P, p = profiles[player], sim.players[player.UserId]
				if P and p and P.revives > 0 and (p.offer or 0) > 0 and not p.lastCall and canOffer(sim, p, P) then
					p.lastCall = true
					offer(player, Store.OFFER)
					return true
				end
			end
		end
		return false
	end
	if half then
		sim:goOn(half)
	end
	R.sim, R.phase, R.help, R.trouble, R.half, R.code = sim, "run", nil, 0, nil, level
	for i, player in table.clone(R.crew) do
		lie(player, false)
		join(player, i)
	end
end

local function stop(R)
	R.phase, R.overT = "over", 5
	local sim = R.sim
	local team = 0
	for _ in sim.players do
		team += 1
	end
	R.half = not sim.won and sim.halfway or nil
	local awards = sim:awards()
	for _, player in table.clone(R.crew) do
		local P, p = profiles[player], sim.players[player.UserId]
		if P and p then
			local had = P.coins
			local brief = sim:brief(p) -- came in for the last moments
			local data = {
				level = sim.level, base = sim.base, won = sim.won and not brief, done = brief and (sim.t - p.since) / math.max(sim.t, 1) or sim.giant and sim:fought() or sim.L.goal == "boss" and math.clamp(sim.t / 90, 0, 1) or sim:progress(),
				coins = p.coins, coinMult = p.st.coin, kills = p.kills, hp = p.down and 0 or p.hp / p.max, secs = (p.quitAt or sim.t) - p.since, album = p.album, favs = p.favs,
				half = sim.half ~= nil, team = team, gaveUp = p.quit or brief, encore = sim.encore, evo = p.evo, twists = sim.twists,
			}
			local r = Progress.finish(P, data, os.time(), rng)
			if r.record then
				task.spawn(sendNight, player, r.secs)
			end
			P.dirty = true
			Msg:FireClient(player, "over", { won = sim.won, level = sim.level, encore = sim.encore, got = r.got, stars = r.stars, ups = r.ups, rank = r.rank, kills = p.kills, opened = r.opened, time = math.max(0, math.floor(sim.t)), secs = r.secs, record = r.record, first = r.first, guest = r.guest, team = r.team, done = data.done, grit = r.grit, prize = r.prize, season = r.season, award = awards[player.UserId], half = R.half ~= nil and R.lead == player or nil, brief = brief and sim.won or nil, by = not sim.won and sim:why(p) or nil, short = sim:short(), row = p.rowBest, plus = math.floor(Progress.together(P, team) * 100 - 99.5) })
			tellProfile(player)
			Track.finish(player, data, Data.LEVELS[sim.level].name, sim.L.goal)
			Track.coins(player, P.coins - had, P.coins, "Run")
			if sim.won and sim.level > 0 then
				Track.step(player, P, sim.level >= 5 and 8 or sim.level >= 3 and 7 or 4)
			end
			task.spawn(save, player)
			task.spawn(Mates.write, player, P)
		end
		if p and p.wasBig then
			grow(player, 1)
		end
		player:SetAttribute("Playing", false)
		lie(player, false)
	end
end

local function sendMe(sim, player, p)
	local done, text = sim:progress()
	local need = p.lvl < 3 and 1 or p.lvl < 14 and 2 or 3
	Msg:FireClient(player, "me", {
		hp = math.ceil(p.hp), max = math.floor(p.max + 0.5), down = p.down, quit = p.quit, up = p.up, coins = math.floor(p.coins), kills = sim.kills, streak = sim:rowOf(p),
		thanks = p.bags and 1 or math.min(1, (p.pending + p.xp / Data.xpFor(p.lvl)) / need), done = done, goal = text, boss = sim.boss ~= nil,
		inv = p.inv, evo = p.evo, items = p.items, kick = math.max(0, p.kickT), move = p.move, t = sim.t, fav = sim:favourText(), aim = sim:aim(p),
	})
end

local tall = {} -- [character] = how big it really is
function grow(player, k)
	pcall(function()
		local c = player.Character
		tall[c] = tall[c] or c:GetScale()
		c:ScaleTo(tall[c] * k)
		if k == 1 then
			tall[c] = nil
		end
	end)
end
local tick = 0
local function flush(R) -- send this tick's news
	local sim = R.sim
	if #sim.fx > 0 then
		for _, player in R.crew do
			if ready[player] then
				Msg:FireClient(player, "fx", sim.fx)
			end
		end
		sim.fx = {}
	end
	for _, player in R.crew do
		local p = sim.players[player.UserId]
		if p then
			for _, m in p.out do
				if m[1] == "took" then
					Track.step(player, profiles[player], 3)
				end
				Msg:FireClient(player, table.unpack(m, 1, 4))
			end
			p.out = {}
			local h = human(player)
			if h and p.wasDown ~= p.down then
				p.wasDown = p.down
				lie(player, p.down)
				if p.down and p.offer == nil then
					offer(player, Store.OFFER)
				elseif not p.down then
					p.offer, p.offerEnd = nil, nil
				end
			end
			if h and not p.down then
				local want = Data.WALK * p.st.speed * ((p.slow or 0) > 0 and 0.55 or 1) -- slow: in a puddle of glue
				local big = p.giant and 1.8 or nil
				if p.wasBig ~= big then -- a wild bag: twice as tall for a while
					p.wasBig = big
					grow(player, big or 1)
				end
				if math.abs(h.WalkSpeed - want) > 0.01 then
					h.WalkSpeed = want
				end
			end
			if R.n % 4 == 0 then
				sendMe(sim, player, p)
			end
		end
	end
	if R.n % 4 ~= 3 then -- 15 pictures a second is plenty, clients smooth it out
		for _, b in Net.pack(sim:snapshot()) do
			for _, player in R.crew do
				if ready[player] then
					Snap:FireClient(player, b, tick)
				end
			end
		end
	end
end

local function beat(R)
	local sim = R.sim
	if R.phase == "run" then
		for _, player in R.crew do
			local p, r = sim.players[player.UserId], rootOf(player)
			if p and r and not p.down then
				local at = r.Position
				if Guard.move(p, at.X, at.Z, Data.TICK, Data.WALK * p.st.speed, Data.HALF) then
					r.CFrame = CFrame.new(p.x, 3.5, p.z)
				end
				local put = p.put
				if put then -- an angler pulled this one in. The device does it, smoothly; if it did not, it happens here
					put.t += Data.TICK
					local far = (p.x - put.x) ^ 2 + (p.z - put.z) ^ 2
					if far < 25 or p.safe > 0.5 then
						p.put = nil
					elseif put.t > 0.8 then
						if far > 100 then
							r.CFrame = CFrame.new(put.x, at.Y, put.z) * r.CFrame.Rotation
							p.x, p.z = put.x, put.z
						end
						p.put = nil
					end
				end
			end
		end
		if sim:alive() > 0 or not sim.wait() then -- the street holds its breath while the last player decides
			sim:step(Data.TICK)
		end
		flush(R)
		if sim.over then
			stop(R)
		end
	elseif R.phase == "over" then
		R.overT -= Data.TICK
		if R.overT <= 0 then
			toLobby(R)
		end
	end
end
RunService.Heartbeat:Connect(function(dt)
	for R in table.clone(rooms) do
		R.clock = math.min(R.clock + dt, 0.25)
		while R.clock >= Data.TICK do
			R.clock -= Data.TICK
			R.n += 1
			tick += 1
			local ok, err = xpcall(beat, debug.traceback, R)
			if ok then
				R.trouble = math.max(0, R.trouble - 0.05)
			else -- one bad moment is skipped; if it keeps going wrong, this team goes back to the menu instead of being stuck
				R.trouble += 1
				warn("Horde Street: " .. tostring(err))
				if R.trouble > 10 then
					R.trouble = 0
					toLobby(R)
				end
			end
		end
	end
end)

-- ---------- Making a team ----------
local invites = {} -- [player] = { [who asked] = when }
local crewDirty = false
local function dropOut(player) -- leaves a game that goes on: what was earned so far stays theirs
	local P, p, sim = profiles[player], mine(player)
	if P and p then
		P.coins += math.floor(p.coins)
		P.kills += p.kills
		Progress.count(P, p.album, p.favs)
		if sim.level == 0 then
			P.night = math.max(P.night, math.floor((p.quitAt or sim.t) - p.since))
		end
		P.dirty = true
	end
	local R = roomOf[player]
	if R and R.sim then
		R.sim:removePlayer(player.UserId)
	end
end
local function leaveRoom(player)
	local R = roomOf[player]
	if not R then
		return
	end
	dropOut(player)
	roomOf[player] = nil
	local i = table.find(R.crew, player)
	if i then
		table.remove(R.crew, i)
	end
	if #R.crew == 0 then
		rooms[R] = nil
	else
		if R.lead == player then
			R.lead = R.crew[1]
		end
		if R.phase == "run" and next(R.sim.players) == nil then
			toLobby(R)
		end
	end
	crewDirty = true
end
local function moveTo(player, R)
	if roomOf[player] == R or #R.crew >= Data.TEAM or not rooms[R] then
		return false
	end
	leaveRoom(player)
	table.insert(R.crew, player)
	roomOf[player] = R
	looking[player] = nil
	invites[player] = nil
	player:SetAttribute("Room", R.id)
	crewDirty = true
	if R.phase == "run" then
		join(player)
	end
	return true
end
local function alone(player)
	leaveRoom(player)
	player:SetAttribute("Room", newRoom(player).id)
	player:SetAttribute("Playing", false)
end
function match(player) -- somebody else who is looking? The one with the lower level leads, so nobody is dragged ahead
	local P, best, far = profiles[player], nil, 1e9
	for other in looking do
		local Q, R = profiles[other], roomOf[other]
		if other ~= player and P and Q and R ~= roomOf[player] and R.phase ~= "run" and #R.crew < Data.TEAM then
			local d = math.abs(P.level - Q.level)
			if d < far then
				best, far = other, d
			end
		end
	end
	if not best or #roomOf[player].crew > 1 or mine(player) then
		return
	end
	local low, high = player, best
	if #roomOf[best].crew > 1 or profiles[best].level < P.level then
		low, high = best, player
	end
	local R = roomOf[low]
	if moveTo(high, R) then
		looking[low] = nil
		for _, q in R.crew do
			Msg:FireClient(q, "toast", "You found a team!")
		end
	end
end
local function tellCrew(player)
	local R, P = roomOf[player], profiles[player]
	if not (R and P and ready[player]) then
		return
	end
	local crew, others = {}, {}
	for _, q in R.crew do
		if profiles[q] then
			table.insert(crew, { id = q.UserId, name = q.DisplayName, level = profiles[q].level })
		end
	end
	for q, Q in profiles do
		local T = roomOf[q]
		if T and T ~= R then
			table.insert(others, { id = q.UserId, name = q.DisplayName, level = Q.level, busy = T.phase == "run", friend = P.pals and P.pals[q] or nil, team = #T.crew > 1 or nil })
		end
	end
	table.sort(others, function(a, b)
		if (a.friend or false) ~= (b.friend or false) then
			return a.friend == true
		end
		local x, y = math.abs(a.level - P.level), math.abs(b.level - P.level)
		return x < y or x == y and a.id < b.id
	end)
	Msg:FireClient(player, "crew", { lead = R.lead.UserId, crew = crew, others = table.move(others, 1, math.min(#others, 30), 1, {}), looking = looking[player] or nil })
end
task.spawn(function() -- at most twice a second, however much happens
	while true do
		task.wait(0.5)
		if crewDirty then
			crewDirty = false
			for player in profiles do
				pcall(tellCrew, player)
			end
		end
	end
end)
local CREW = {}
function CREW.ask(player, id) -- invite someone on this server
	local other = type(id) == "number" and id == id and Players:GetPlayerByUserId(id)
	local R = roomOf[player]
	if not other or other == player or not profiles[other] or roomOf[other] == R or #R.crew >= Data.TEAM then
		tone(player, "bad")
		return
	end
	local list = invites[other] or {}
	invites[other] = list
	if list[player] and os.clock() - list[player] < 10 then -- no nagging
		tone(player, "bad")
		return
	end
	list[player] = os.clock()
	Msg:FireClient(other, "invited", { id = player.UserId, name = player.DisplayName, level = profiles[player].level })
	Msg:FireClient(player, "toast", `Invite sent to {other.DisplayName}`)
	tone(player, "set")
end
function CREW.yes(player, id)
	local other = type(id) == "number" and id == id and Players:GetPlayerByUserId(id)
	local at = other and invites[player] and invites[player][other]
	if at and os.clock() >= at and os.clock() - at < 60 and roomOf[other] and not mine(player) then
		if moveTo(player, roomOf[other]) then
			Msg:FireClient(other, "toast", `{player.DisplayName} joined your team`)
			tone(player, "good")
			Track.event(player, "Joined a team")
		else
			Msg:FireClient(player, "toast", "That team is full")
			tone(player, "bad")
		end
	else
		tone(player, "bad")
	end
end
function CREW.no(player, id)
	local other = type(id) == "number" and id == id and Players:GetPlayerByUserId(id)
	if other and invites[player] then
		invites[player][other] = invites[player][other] and os.clock() + 50 or nil -- not again for a minute
	end
end
function CREW.part(player)
	if #roomOf[player].crew > 1 then
		local was = mine(player)
		alone(player)
		tone(player, "set")
		if was then
			lie(player, false)
			Msg:FireClient(player, "lobby")
			tellProfile(player)
		end
	end
end
Mates = require(script.Parent.Friends).new({
	profiles = profiles, moveTo = moveTo, tone = tone, event = Track.event,
	rooms = function(player)
		return roomOf[player]
	end,
	playing = function(player)
		return mine(player) and true or false -- mine() says false, not nil, in the menu
	end,
	send = function(player, ...)
		Msg:FireClient(player, ...)
	end,
	friends = function(player, id)
		local ok, yes = pcall(function()
			return player:IsFriendsWithAsync(id)
		end)
		return ok and yes == true
	end,
})
function CREW.look(player)
	looking[player] = not looking[player] or nil
	tone(player, "set")
	crewDirty = true
	if looking[player] then
		match(player)
	end
end

-- ---------- Robux ----------
local function ownPass(player, key, has)
	local P = profiles[player]
	if P and (P.passes[key] or false) ~= has then
		P.passes[key] = has or nil
		tellProfile(player)
		local head = player.Character and player.Character:FindFirstChild("Head")
		local sign = head and head:FindFirstChild("VIP")
		if sign and not P.passes.vip then
			sign:Destroy()
		end
		tag(player)
	end
end
-- Only Roblox's own answer counts. It can also turn into "no": a free trial that is over, or money that was given back.
-- No answer changes nothing
local function askPass(player, key)
	local id = Store.PASSES[key].id
	local ok, has = pcall(function()
		return Market:UserOwnsGamePassAsync(player.UserId, id)
	end)
	if ok then
		ownPass(player, key, has == true)
	end
	return ok, has == true
end
local function askPasses(player)
	for key, Q in Store.PASSES do
		if Q.id ~= 0 then
			task.spawn(askPass, player, key)
		end
	end
end
local function deliver(player, key, receipt)
	local P = profiles[player]
	local got = Progress.bought(P, key, receipt, os.time())
	if got then
		P.dirty = true
		local p = mine(player)
		if key == "revive" and p and p.down then
			useRevive(player)
			tellProfile(player)
		else
			tellProfile(player, { did = "buy", got = got })
		end
	end
end
function buy(player, key)
	local P, Q = profiles[player], Store.get(key)
	if not Q or Q.once and P.starter or P.passes[key] or Q.season and not Season.mayBuy(P, os.time()) then
		tone(player, "bad")
		return
	end
	if Q.id ~= 0 and not (P.canSave or STUDIO) then -- never take Robux for something that cannot be kept
		Msg:FireClient(player, "toast", "Saving does not work right now, so you cannot buy anything")
		tone(player, "bad")
		return
	end
	local p = mine(player)
	if Q.season then
		Season.asked(P)
		P.dirty = true
	end
	if Q.id == 0 then
		if STUDIO then -- nothing set up yet: hand it over, so it can be tried
			print(`Horde Street: test purchase of {Q.name}. Put its id in Store.luau to sell it`)
			if Store.PASSES[key] then
				ownPass(player, key, true)
				tone(player, "good")
			else
				deliver(player, key)
			end
		end
	elseif Store.PASSES[key] then
		Market:PromptGamePassPurchase(player, Q.id)
	else
		if key == "revive" and p and p.down then
			p.offer = math.min(os.clock() + 60, p.offerEnd or 0) -- time to answer Roblox's own window
		end
		Market:PromptProductPurchase(player, Q.id)
	end
end
Market.PromptProductPurchaseFinished:Connect(function(userId, id, paid)
	local player = Players:GetPlayerByUserId(userId)
	local p = player and mine(player)
	if player and not paid then
		if id == Store.PRODUCTS.season.id and profiles[player] then
			profiles[player].season.ask = 0
		end
		tone(player, "close")
	end
	if p and p.down and p.offer and id == Store.PRODUCTS.revive.id then
		if paid then
			p.offer = math.min(os.clock() + 30, p.offerEnd or 0) -- the receipt is on its way
		else
			offer(player, 6)
		end
	end
end)
local asking = {} -- [player] = true: one question at a time
Market.PromptGamePassPurchaseFinished:Connect(function(player, id, paid)
	for key, Q in Store.PASSES do
		if paid and Q.id == id then -- a changed device can say this too, so ask Roblox
			if asking[player] then
				return
			end
			asking[player] = true
			task.spawn(function()
				for _, secs in { 0, 1, 2, 4, 8, 15, 30 } do
					task.wait(secs)
					local _, has = askPass(player, key)
					if has or not player.Parent then
						tone(player, "good")
						break
					end
				end
				asking[player] = nil
			end)
		elseif Q.id == id then -- changed their mind
			tone(player, "close")
		end
	end
end)
-- Roblox calls this after a purchase, and for everything not yet granted when somebody joins. It does not try again by itself,
-- and it waits as long as we like. So: wait until their save is here, or they would only get it on a later visit, or never
Market.ProcessReceipt = function(r)
	local key = Store.byId(r.ProductId)
	local player = Players:GetPlayerByUserId(r.PlayerId)
	if not key then
		warn(`Horde Street: product {r.ProductId} was bought, but Store.luau does not know that number`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	for try = 1, 1e6 do
		local P = player and player.Parent and profiles[player]
		if P and (P.canSave or STUDIO) then
			deliver(player, key, tostring(r.PurchaseId))
			P.dirty = true
			if not P.canSave or save(player, P) then
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end
		end
		if not player or not player.Parent or try > 20 and P and not P.canSave and not P.again then
			break
		end
		task.wait(P and P.canSave and math.min(5 * try, 60) or 1)
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet -- next time they join
end

-- ---------- Messages from players ----------
-- Nothing a client sends is trusted: it can only ask.
local asked = {}
Msg.OnServerEvent:Connect(function(player, what, arg)
	local P, now = profiles[player], os.clock()
	if not player.Parent then
		return
	elseif what == "hello" then
		ready[player] = true -- their save may still be loading; onPlayer goes on from here then
	end
	local q = asked[player] or { n = 12, t = now } -- up to 12 at once, 12 a second; more than that is not a person
	q.n, q.t = math.min(12, q.n + (now - q.t) * 12), now
	asked[player] = q
	if not P or q.n < 1 then
		return
	end
	q.n -= what == "hello" and 4 or 1 -- the answer to hello is a big one
	if what == "hello" then -- a client that is ready to listen
		tellProfile(player)
		Msg:FireClient(player, "top", top)
		crewDirty = true
		if STUDIO then
			task.spawn(function()
				local ok, list = pcall(function()
					return require(script.Parent.Doctor).look()
				end)
				if ok then
					if player == Players:GetPlayers()[1] then
						require(script.Parent.Doctor).print(list)
					end
					Msg:FireClient(player, "doctor", list)
				else
					warn("Horde Street: the checklist failed: " .. tostring(list))
				end
			end)
		end
		local p, sim, R = mine(player)
		if R.phase == "run" and not p then
			join(player)
		elseif p then
			news(player)
			if p.bags then
				sim:tellBags(p)
			end
		end
	elseif what == "play" and type(arg) == "number" and arg == math.floor(arg) and (arg >= 1 and arg <= P.level or arg == 0 and P.level >= Data.NIGHT_FROM or arg == -1 and P.level >= Data.DAILY_FROM or Giant.may(P, arg) or Extra.mayPlay(P, arg)) then
		local R = roomOf[player]
		if R.lead ~= player then -- the leader picks the level and starts
			Msg:FireClient(R.lead, "toast", `{player.DisplayName} wants to play`)
			Msg:FireClient(player, "toast", `{R.lead.DisplayName} starts the game`)
			tone(player, "bad")
		elseif R.phase == "lobby" or (R.phase == "over" and R.overT < 4) then
			Track.step(player, P, arg == 2 and 5 or 2)
			start(R, arg, P.level)
			crewDirty = true
		else
			tone(player, "bad")
		end
	elseif what == "play" then -- not open yet
		tone(player, "bad")
	elseif what == "again" then -- lost: once more from half way
		local R = roomOf[player]
		if R.lead == player and R.half and (R.phase == "lobby" or R.phase == "over" and R.overT < 4) then
			start(R, R.code, P.level, R.half)
			crewDirty = true
		else
			tone(player, "bad")
		end
	elseif what == "kick" then
		local p, sim = mine(player)
		if p then
			sim:kick(player.UserId)
		end
	elseif type(what) == "string" and CREW[what] then
		CREW[what](player, arg)
	elseif type(what) == "string" and Mates.ACT[what] then
		Mates.ACT[what](player, arg)
	elseif type(what) == "string" and Corners.ACT[what] then
		Corners.ACT[what](player, arg)
	elseif type(what) == "string" and Progress.ACT[what] and (type(arg) ~= "number" or arg == arg) then -- gear, talents, crates, daily things
		local had = P.coins
		local got, stop = Progress.ACT[what](P, arg, os.time(), rng)
		if got then
			P.dirty = true
			Track.coins(player, P.coins - had, P.coins, what)
			if what == "talent" then
				Track.step(player, P, 6)
			end
			tellProfile(player, { did = what, got = got, stop = stop })
		else
			tone(player, "bad")
		end
	elseif what == "revive" then
		useRevive(player)
	elseif what == "stay" then
		local p = mine(player)
		if p and p.down then
			p.offer = 0
		end
	elseif what == "buy" and type(arg) == "string" then
		buy(player, arg)
	elseif what == "leave" then -- give up; the others play on
		local p, sim = mine(player)
		if p and p.quit then -- gave up already, and does not want to watch the others
			CREW.part(player)
		elseif p then
			sim:giveUp(p)
		end
	end
end)

-- ---------- Players coming and going ----------
local function onCharacter(player, c)
	ghost(c)
	local p = mine(player)
	local x, z = p and p.x, p and p.z -- where you were, before the new body moves you to the start
	local h = c:WaitForChild("Humanoid", 10)
	local r = c:WaitForChild("HumanoidRootPart", 10)
	if not (h and r) then
		return
	end
	h.WalkSpeed, h.UseJumpPower, h.JumpPower = Data.WALK, true, 0
	tag(player)
	h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	if p then -- came back in the middle of a run: stand where you were
		task.wait()
		r.CFrame = CFrame.new(x, 3.5, z)
		p.x, p.z, p.bank = x, z, nil
		p.wasDown = nil
	end
end

local function loadAgain(player, P) -- their save did not come. Keep asking, and swap it in between two runs
	P.again = true
	for try = 1, 40 do
		task.wait(math.min(10 * try, 60))
		if not player.Parent or profiles[player] ~= P then
			break
		end
		local R = roomOf[player]
		if R and R.phase == "lobby" then
			local new = load(player, true)
			if new.canSave then
				if not player.Parent or profiles[player] ~= P then
					save(player, new, true) -- lets go of it
					break
				end
				while roomOf[player] and roomOf[player].phase ~= "lobby" and player.Parent do -- started a run meanwhile
					task.wait(1)
				end
				if not player.Parent then
					save(player, new, true)
					break
				end
				new.passes, new.pals, new.friends = P.passes, P.pals, P.friends
				Corners.leave(player)
				profiles[player] = new
				crewDirty = true
				tellProfile(player)
				Msg:FireClient(player, "toast", "Your progress is back")
				break
			end
		end
	end
	P.again = nil
end

local function onPlayer(player)
	if profiles[player] then
		return
	end
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, n in { "Level", "Rank", "Zombies" } do
		local v = Instance.new("IntValue")
		v.Name = n
		v.Parent = stats
	end
	stats.Parent = player
	player.CharacterAdded:Connect(function(c)
		onCharacter(player, c)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
	local P = load(player)
	P.passes = {}
	if not player.Parent then -- left while loading
		save(player, P, true)
		return
	end
	profiles[player] = P
	player:SetAttribute("Room", newRoom(player).id)
	crewDirty = true
	tellProfile(player)
	friendly(player)
	Track.step(player, P, 1)
	task.spawn(Mates.arrive, player)
	for key, Q in Store.PASSES do
		if Q.id ~= 0 then
			task.spawn(function()
				for try = 1, 5 do -- someone who paid must not miss out because Roblox was busy
					if askPass(player, key) then
						return
					end
					task.wait(try * 3)
				end
			end)
		end
	end
	if store and not P.canSave then
		task.spawn(loadAgain, player, P)
	end
	join(player)
end
Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
Players.PlayerRemoving:Connect(function(player)
	local P = profiles[player]
	leaveRoom(player)
	profiles[player], asked[player], ready[player], looking[player], invites[player] = nil, nil, nil, nil, nil
	for _, list in invites do
		list[player] = nil
	end
	goodbye(player)
	Corners.gone(player)
	if P then
		task.spawn(Mates.write, player, P, true)
		Mates.gone(player)
		local id = player.UserId
		leaving[id] = (leaving[id] or 0) + 1
		save(player, P, true)
		leaving[id] = leaving[id] > 1 and leaving[id] - 1 or nil
	end
end)
task.spawn(function() -- in case a server stops without warning, at most a minute or two is lost
	while true do
		task.wait(90)
		for player, P in table.clone(profiles) do
			P.dirty = true -- also keeps the lock fresh
			save(player)
			askPasses(player) -- Roblox remembers the answer, so this is cheap
			task.wait(0.5)
		end
	end
end)
game:BindToClose(function()
	for player, P in table.clone(profiles) do
		pcall(dropOut, player) -- what they picked up in a run that now ends
		task.spawn(save, player, P, true)
	end
	local t0 = os.clock()
	while saving > 0 and os.clock() - t0 < 20 do
		task.wait(0.1)
	end
end)
