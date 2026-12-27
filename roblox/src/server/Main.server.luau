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
local Policy = game:GetService("PolicyService")
local Market = game:GetService("MarketplaceService")
local STUDIO = RunService:IsStudio()
local rng = Random.new()
local Street = require(Shared.Street)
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
-- Without this, rejoining quickly could bring back an older save.
local function stamp()
	return { job = game.JobId, t = os.time() }
end
local function load(player)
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
				new.lock, got = stamp(), new
				return new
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
			else
				warn("Horde Street: could not load this player's save, so it will not be changed", err)
			end
		end
	end
	local P = Progress.clean(ok and got or nil, os.time())
	P.canSave = ok and store ~= nil -- if loading failed, saving would wipe real progress
	return P
end

local function copyOf(v) -- a plain copy, without the two marks only the server needs
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, q in v do
		if k ~= "canSave" and k ~= "dirty" and k ~= "lock" and k ~= "pals" then
			out[k] = copyOf(q)
		end
	end
	return out
end
local saving = 0
local function save(player, P, last) -- last: they are leaving, so let go of the save
	P = P or profiles[player]
	if not P or not P.canSave or not (P.dirty or last) then
		return
	end
	P.dirty = false
	saving += 1
	local ok, err, taken
	local tries = last and 4 or 2
	for try = 1, tries do
		ok, err = pcall(function()
			store:UpdateAsync("p" .. player.UserId, function(old)
				local lock = type(old) == "table" and old.lock
				taken = type(lock) == "table" and lock.job ~= game.JobId
				if taken then
					return nil
				end
				local copy = copyOf(P) -- the newest state, even if two saves overlap
				copy.passes, copy.friends = nil, nil -- Roblox remembers those
				copy.lock = not last and stamp() or nil
				return copy
			end)
		end)
		if ok or try == tries then
			break
		end
		task.wait(try)
	end
	saving -= 1
	if taken then
		P.canSave = false
		warn("Horde Street: this player is on another server now, so this one stops saving")
		return false
	elseif not ok then
		P.dirty = true
		warn("Horde Street: could not save", err)
	end
	return ok
end

local function tellProfile(player, note)
	local P = profiles[player]
	if P then
		Progress.newDay(P, os.time())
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

-- ---------- Runs ----------
local sim, phase, overT, tick, clock = nil, "lobby", 0, 0, 0

local function rootOf(player)
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end
local function human(player)
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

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
		local p = r.CFrame.Position
		if down then
			r.CFrame = CFrame.new(p.X, 1.2, p.Z) * CFrame.Angles(-math.pi / 2, 0, 0)
		else
			r.CFrame = CFrame.new(p.X, 3.5, p.Z)
		end
	end
end

local function news(player) -- what a run is, for someone who joins it
	Msg:FireClient(player, "start", { level = sim.level, id = player.UserId, look = sim.daily and select(3, Data.daily(sim.daily)) or nil })
end
local function join(player)
	local P = profiles[player]
	if not (sim and P and ready[player]) or sim.players[player.UserId] then
		return
	end
	local r = rootOf(player)
	local own = Progress.power(P)
	for other in ready do -- a beginner next to a strong friend gets a hand, or they would fall at once
		if other ~= player and profiles[other] then
			local q = Progress.power(profiles[other])
			own.atk, own.hp, own.armor = math.max(own.atk, q.atk * 0.6), math.max(own.hp, q.hp * 0.6), math.max(own.armor, q.armor * 0.6)
		end
	end
	sim:addPlayer(player.UserId, own, r and r.Position.X, r and r.Position.Z)
	news(player)
end

local function canOffer(p, P) -- may this fallen player still get back up?
	return p.down and not p.quit and (p.revived or 0) < (sim.level == 0 and 1 or Store.MAX_REVIVES) and (P.revives > 0 or Store.PRODUCTS.revive.id ~= 0 or STUDIO)
end
local function offer(player, secs)
	local P, p = profiles[player], sim and sim.players[player.UserId]
	if P and p and canOffer(p, P) then
		p.offer = os.clock() + secs
		Msg:FireClient(player, "offer", { secs = secs, have = P.revives })
	end
end
local function useRevive(player)
	local P, p = profiles[player], sim and phase == "run" and sim.players[player.UserId]
	if P and p and P.revives > 0 and canOffer(p, P) then
		P.revives -= 1
		P.dirty = true
		p.revived = (p.revived or 0) + 1
		p.offer = nil
		sim:revive(p)
	end
end
local function waiting()
	for player, P in profiles do
		local p = sim.players[player.UserId]
		if p and canOffer(p, P) and (p.offer == nil or os.clock() < p.offer) then
			return true
		end
	end
	return false
end

local function start(level, base)
	local lv, encore = Extra.split(level)
	sim = Sim.new(lv, nil, base, math.floor(os.time() / 86400), Extra.encore(lv, encore))
	sim.wait = waiting
	phase = "run"
	for player in profiles do
		lie(player, false)
		join(player)
	end
end

local function stop()
	phase, overT = "over", 5
	for player, P in profiles do
		local p = sim.players[player.UserId]
		if p then
			local r = Progress.finish(P, {
				level = sim.level, base = sim.base, won = sim.won, done = sim.L.goal == "boss" and math.clamp(sim.t / 90, 0, 1) or sim:progress(),
				coins = p.coins, coinMult = p.st.coin, kills = p.kills, hp = p.down and 0 or p.hp / p.max, secs = (p.quitAt or sim.t) - p.since, album = p.album, favs = p.favs,
				encore = sim.encore, evo = p.evo, twists = sim.twists,
			}, os.time(), rng)
			if r.record then
				task.spawn(sendNight, player, r.secs)
			end
			P.dirty = true
			Msg:FireClient(player, "over", { won = sim.won, level = sim.level, encore = sim.encore, got = r.got, stars = r.stars, ups = r.ups, rank = r.rank, kills = p.kills, opened = r.opened, time = math.max(0, math.floor(sim.t)), secs = r.secs, record = r.record, first = r.first })
			tellProfile(player)
			task.spawn(save, player)
		end
		lie(player, false)
	end
end

local function sendMe(player, p)
	local done, text = sim:progress()
	local need = p.lvl < 3 and 1 or p.lvl < 14 and 2 or 3
	Msg:FireClient(player, "me", {
		hp = math.ceil(p.hp), max = math.floor(p.max + 0.5), down = p.down, quit = p.quit, up = p.up, coins = math.floor(p.coins), kills = sim.kills, streak = sim.streak,
		thanks = p.bags and 1 or math.min(1, (p.pending + p.xp / Data.xpFor(p.lvl)) / need), done = done, goal = text, boss = sim.boss ~= nil,
		inv = p.inv, evo = p.evo, items = p.items, kick = math.max(0, p.kickT), move = p.move, t = sim.t, fav = sim:favourText(), aim = sim:aim(),
	})
end

local function flush() -- send this tick's news
	if #sim.fx > 0 then
		for player in ready do
			Msg:FireClient(player, "fx", sim.fx)
		end
		sim.fx = {}
	end
	for player in profiles do
		local p = sim.players[player.UserId]
		if p then
			for _, m in p.out do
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
					p.offer = nil
				end
			end
			if h and not p.down then
				local want = Data.WALK * p.st.speed
				if math.abs(h.WalkSpeed - want) > 0.01 then
					h.WalkSpeed = want
				end
			end
			if tick % 4 == 0 then
				sendMe(player, p)
			end
		end
	end
	if tick % 4 ~= 3 then -- 15 pictures a second is plenty, clients smooth it out
		for _, b in Net.pack(sim:snapshot()) do
			for player in ready do
				Snap:FireClient(player, b, tick)
			end
		end
	end
end

local function beat()
	if phase == "run" then
		for player in profiles do
			local p, r = sim.players[player.UserId], rootOf(player)
			if p and r and not p.down then
				local at = r.Position
				p.x, p.z = math.clamp(at.X, -Data.HALF, Data.HALF), math.clamp(at.Z, -Data.HALF, Data.HALF)
			end
		end
		if sim:alive() > 0 or not waiting() then -- the street holds its breath while the last player decides
			sim:step(Data.TICK)
		end
		flush()
		if sim.over then
			stop()
		end
	elseif phase == "over" then
		overT -= Data.TICK
		if overT <= 0 then
			phase, sim = "lobby", nil
			Msg:FireAllClients("lobby")
		end
	end
end
local trouble = 0
RunService.Heartbeat:Connect(function(dt)
	clock = math.min(clock + dt, 0.25)
	while clock >= Data.TICK do
		clock -= Data.TICK
		tick += 1
		local ok, err = xpcall(beat, debug.traceback)
		if ok then
			trouble = math.max(0, trouble - 0.05)
		else -- one bad moment is skipped; if it keeps going wrong, everyone goes back to the menu instead of being stuck
			trouble += 1
			warn("Horde Street: " .. tostring(err))
			if trouble > 10 then
				trouble, phase, sim = 0, "lobby", nil
				for player in profiles do
					pcall(lie, player, false)
				end
				Msg:FireAllClients("lobby")
			end
		end
	end
end)

-- ---------- Robux ----------
local function ownPass(player, key)
	local P = profiles[player]
	if P and not P.passes[key] then
		P.passes[key] = true
		tellProfile(player)
		tag(player)
	end
end
local function deliver(player, key, receipt)
	local P = profiles[player]
	local got = Progress.bought(P, key, receipt)
	if got then
		P.dirty = true
		local p = sim and phase == "run" and sim.players[player.UserId]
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
	if not Q or Q.once and P.starter or P.passes[key] then
		return
	end
	local p = sim and phase == "run" and sim.players[player.UserId]
	if Q.id == 0 then
		if STUDIO then -- nothing set up yet: hand it over, so it can be tried
			print(`Horde Street: test purchase of {Q.name}. Put its id in Store.luau to sell it`)
			if Store.PASSES[key] then
				ownPass(player, key)
			else
				deliver(player, key)
			end
		end
	elseif Store.PASSES[key] then
		Market:PromptGamePassPurchase(player, Q.id)
	else
		if key == "revive" and p and p.down then
			p.offer = os.clock() + 60 -- time to answer Roblox's own window
		end
		Market:PromptProductPurchase(player, Q.id)
	end
end
Market.PromptProductPurchaseFinished:Connect(function(userId, id, paid)
	local player = Players:GetPlayerByUserId(userId)
	local p = player and sim and sim.players[userId]
	if p and p.down and p.offer and id == Store.PRODUCTS.revive.id then
		if paid then
			p.offer = os.clock() + 30 -- the receipt is on its way
		else
			offer(player, 6)
		end
	end
end)
Market.PromptGamePassPurchaseFinished:Connect(function(player, id, paid)
	for key, Q in Store.PASSES do
		if paid and Q.id == id then
			ownPass(player, key)
		end
	end
end)
-- Roblox calls this until it hears "granted", also on a later visit, so nothing paid for is ever lost
Market.ProcessReceipt = function(r)
	local player = Players:GetPlayerByUserId(r.PlayerId)
	local P, key = player and profiles[player], Store.byId(r.ProductId)
	if not P or not key or not (P.canSave or STUDIO) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	deliver(player, key, r.PurchaseId)
	P.dirty = true
	if P.canSave and not save(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- ---------- Messages from players ----------
-- Nothing a client sends is trusted: it can only ask.
local asked = {}
Msg.OnServerEvent:Connect(function(player, what, arg)
	local P, now = profiles[player], os.clock()
	if what == "hello" and player.Parent then
		ready[player] = true -- their save may still be loading; onPlayer goes on from here then
	end
	local q = asked[player] or { n = 12, t = now } -- up to 12 at once, 12 a second; more than that is not a person
	q.n, q.t = math.min(12, q.n + (now - q.t) * 12), now
	asked[player] = q
	if not P or q.n < 1 then
		return
	end
	q.n -= 1
	if what == "hello" then -- a client that is ready to listen
		tellProfile(player)
		Msg:FireClient(player, "top", top)
		local p = sim and phase == "run" and sim.players[player.UserId]
		if phase == "run" and not p then
			join(player)
		elseif p then
			news(player)
			if p.bags then
				sim:tellBags(p)
			end
		end
	elseif what == "play" and type(arg) == "number" and arg == math.floor(arg) and (arg >= 1 and arg <= P.level or arg == 0 and P.level >= Data.NIGHT_FROM or arg == -1 and P.level >= Data.DAILY_FROM or Extra.mayPlay(P, arg)) then
		if phase == "lobby" or (phase == "over" and overT < 4) then
			start(arg, P.level)
		end
	elseif what == "kick" and phase == "run" then
		sim:kick(player.UserId)
	elseif type(what) == "string" and Progress.ACT[what] and (type(arg) ~= "number" or arg == arg) then -- gear, talents, crates, daily things
		local got, stop = Progress.ACT[what](P, arg, os.time(), rng)
		if got then
			P.dirty = true
			tellProfile(player, { did = what, got = got, stop = stop })
		end
	elseif what == "revive" then
		useRevive(player)
	elseif what == "stay" and phase == "run" then
		local p = sim.players[player.UserId]
		if p and p.down then
			p.offer = 0
		end
	elseif what == "buy" and type(arg) == "string" then
		buy(player, arg)
	elseif what == "leave" and phase == "run" then -- give up; the others play on
		local p = sim.players[player.UserId]
		if p then
			p.hp, p.life, p.down, p.bags, p.quit, p.quitAt = 0, 0, true, nil, true, sim.t
		end
	end
end)

-- ---------- Players coming and going ----------
local function onCharacter(player, c)
	local p = sim and phase == "run" and sim.players[player.UserId]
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
		p.x, p.z = x, z
		p.wasDown = nil
	end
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
	tellProfile(player)
	friendly(player)
	task.spawn(function() -- may this player get random things for Robux? If Roblox does not answer: no
		for try = 1, 3 do
			local ok, info = pcall(function()
				return Policy:GetPolicyInfoForPlayerAsync(player)
			end)
			if ok and info then
				P.passes.random = info.ArePaidRandomItemsRestricted == false
				tellProfile(player)
				return
			end
			task.wait(try * 2)
		end
	end)
	for key, Q in Store.PASSES do
		if Q.id ~= 0 then
			task.spawn(function()
				for try = 1, 5 do -- someone who paid must not miss out because Roblox was busy
					local ok, has = pcall(function()
						return Market:UserOwnsGamePassAsync(player.UserId, Q.id)
					end)
					if ok then
						if has then
							ownPass(player, key)
						end
						return
					end
					task.wait(try * 3)
				end
			end)
		end
	end
	if phase == "run" then
		join(player)
	end
end
Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
Players.PlayerRemoving:Connect(function(player)
	local P, p = profiles[player], sim and sim.players[player.UserId]
	if P and p and phase == "run" then
		P.coins += math.floor(p.coins)
		P.kills += p.kills
		Progress.count(P, p.album, p.favs)
		if sim.level == 0 then
			P.night = math.max(P.night, math.floor((p.quitAt or sim.t) - p.since))
		end
		P.dirty = true
	end
	if sim then
		sim:removePlayer(player.UserId)
	end
	profiles[player], asked[player], ready[player] = nil, nil, nil -- first, so no new run counts on them
	goodbye(player)
	if sim and phase == "run" and next(sim.players) == nil then
		phase, sim = "lobby", nil
	end
	if P then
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
			task.wait(0.5)
		end
	end
end)
game:BindToClose(function()
	for player, P in table.clone(profiles) do
		task.spawn(save, player, P, true)
	end
	local t0 = os.clock()
	while saving > 0 and os.clock() - t0 < 20 do
		task.wait(0.1)
	end
end)
