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

local function load(player)
	local ok, got = true, nil
	if store then
		for try = 1, 3 do
			ok, got = pcall(function()
				return store:GetAsync("p" .. player.UserId)
			end)
			if ok then
				break
			end
			task.wait(try)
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
		if k ~= "canSave" and k ~= "dirty" then
			out[k] = copyOf(q)
		end
	end
	return out
end
local saving = 0
local function save(player)
	local P = profiles[player]
	if not P or not P.canSave or not P.dirty then
		return
	end
	P.dirty = false
	saving += 1
	local ok, err = pcall(function()
		store:UpdateAsync("p" .. player.UserId, function()
			local copy = copyOf(P) -- the newest state, even if two saves overlap
			copy.passes = nil -- Roblox remembers those
			return copy
		end)
	end)
	saving -= 1
	if not ok then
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
	end
end

-- ---------- Runs ----------
local sim, phase, overT, tick, clock, lastLevel = nil, "lobby", 0, 0, 0, 1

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

local function join(player)
	local P = profiles[player]
	if not (sim and P) or sim.players[player.UserId] then
		return
	end
	local r = rootOf(player)
	sim:addPlayer(player.UserId, Progress.power(P), r and r.Position.X, r and r.Position.Z)
	Msg:FireClient(player, "start", { level = sim.level, id = player.UserId })
end

local function canOffer(p, P) -- may this fallen player still get back up?
	return p.down and not p.quit and (p.revived or 0) < Store.MAX_REVIVES and (P.revives > 0 or Store.PRODUCTS.revive.id ~= 0 or STUDIO)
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

local function start(level)
	sim = Sim.new(level)
	sim.wait = waiting
	phase, lastLevel = "run", level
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
				level = sim.level, won = sim.won, done = sim.L.goal == "boss" and math.clamp(sim.t / 90, 0, 1) or sim:progress(),
				coins = p.coins, coinMult = p.st.coin, kills = p.kills, hp = p.down and 0 or p.hp / p.max,
			}, os.time(), rng)
			P.dirty = true
			Msg:FireClient(player, "over", { won = sim.won, level = sim.level, got = r.got, stars = r.stars, ups = r.ups, rank = r.rank, kills = p.kills, opened = r.opened, time = math.max(0, math.floor(sim.t)) })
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
		hp = math.ceil(p.hp), max = math.floor(p.max + 0.5), down = p.down, up = p.up, coins = math.floor(p.coins), kills = sim.kills, streak = sim.streak,
		thanks = p.bags and 1 or math.min(1, (p.pending + p.xp / Data.xpFor(p.lvl)) / need), done = done, goal = text, boss = sim.boss ~= nil,
		inv = p.inv, evo = p.evo, items = p.items, kick = math.max(0, p.kickT), t = sim.t,
	})
end

local function flush() -- send this tick's news
	if #sim.fx > 0 then
		Msg:FireAllClients("fx", sim.fx)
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
				p.offer = nil
				if p.down then
					offer(player, Store.OFFER)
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
			Snap:FireAllClients(b, tick)
		end
	end
end

RunService.Heartbeat:Connect(function(dt)
	clock = math.min(clock + dt, 0.25)
	while clock >= Data.TICK do
		clock -= Data.TICK
		tick += 1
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
	local P = profiles[player]
	local now = os.clock()
	if not P or now - (asked[player] or -1) < 0.05 then
		return
	end
	asked[player] = now
	if what == "hello" then -- a client that is ready to listen
		tellProfile(player)
		local p = sim and phase == "run" and sim.players[player.UserId]
		if p then
			Msg:FireClient(player, "start", { level = sim.level, id = player.UserId })
			if p.bags then
				sim:tellBags(p)
			end
		end
	elseif what == "play" and type(arg) == "number" and arg == math.floor(arg) and arg >= 1 and arg <= P.level then
		if phase == "lobby" or (phase == "over" and overT < 4) then
			start(arg)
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
			p.hp, p.life, p.down, p.bags, p.quit = 0, 0, true, nil, true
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
	if not player.Parent then
		return -- left while loading
	end
	P.passes = {}
	profiles[player] = P
	tellProfile(player)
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
				local ok, has = pcall(function()
					return Market:UserOwnsGamePassAsync(player.UserId, Q.id)
				end)
				if ok and has then
					ownPass(player, key)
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
		P.dirty = true
	end
	if sim then
		sim:removePlayer(player.UserId)
	end
	save(player)
	profiles[player], asked[player] = nil, nil
	if sim and phase == "run" and next(sim.players) == nil then
		phase, sim = "lobby", nil
	end
end)
game:BindToClose(function()
	for player in profiles do
		task.spawn(save, player)
	end
	local t0 = os.clock()
	while saving > 0 and os.clock() - t0 < 20 do
		task.wait(0.1)
	end
end)
