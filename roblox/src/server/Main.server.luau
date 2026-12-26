-- The server owns the game: it runs the rules, saves progress and tells every client what to draw.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Data = require(Shared.Data)
local Net = require(Shared.Net)
local Models = require(Shared.Models)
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
local profiles = {} -- [player] = { level, coins, shop, runs, canSave }

local function clean(d) -- never trust a save blindly
	d = type(d) == "table" and d or {}
	local function num(v, lo, hi, def)
		return type(v) == "number" and v == v and math.clamp(math.floor(v), lo, hi) or def
	end
	local shop = {}
	for k, S in Data.SHOP do
		shop[k] = num(type(d.shop) == "table" and d.shop[k], 0, S.max, 0)
	end
	return { level = num(d.level, 1, #Data.LEVELS, 1), coins = num(d.coins, 0, 1e9, 0), kills = num(d.kills, 0, 1e12, 0), beaten = num(d.beaten, 0, #Data.LEVELS, 0), shop = shop }
end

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
	local P = clean(ok and got or nil)
	P.canSave = ok and store ~= nil -- if loading failed, saving would wipe real progress
	return P
end

local saving = 0
local function save(player)
	local P = profiles[player]
	if not P or not P.canSave or not P.dirty then
		return
	end
	P.dirty = false
	local copy = { level = P.level, coins = P.coins, kills = P.kills, beaten = P.beaten, shop = table.clone(P.shop) }
	saving += 1
	local ok, err = pcall(function()
		store:UpdateAsync("p" .. player.UserId, function()
			return copy
		end)
	end)
	saving -= 1
	if not ok then
		P.dirty = true
		warn("Horde Street: could not save", err)
	end
end

local function tellProfile(player, note)
	local P = profiles[player]
	if P then
		Msg:FireClient(player, "profile", { level = P.level, coins = P.coins, kills = P.kills, beaten = P.beaten, shop = P.shop, saving = P.canSave }, note)
		local stats = player:FindFirstChild("leaderstats")
		if stats then
			stats.Level.Value = P.level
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
	sim:addPlayer(player.UserId, table.clone(P.shop), r and r.Position.X, r and r.Position.Z)
	Msg:FireClient(player, "start", { level = sim.level, id = player.UserId })
end

local function start(level)
	sim = Sim.new(level)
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
			local pay = sim.won and Data.pay(sim.level) or Data.pay(sim.level) * 0.35 * (sim.L.goal == "boss" and math.clamp(sim.t / 90, 0, 1) or sim:progress())
			local total = math.floor(p.coins + pay * p.st.coin + 0.5)
			P.coins += total
			P.kills += p.kills
			local opened = false
			if sim.won then
				P.beaten = math.max(P.beaten, sim.level)
				if P.level == sim.level and P.level < #Data.LEVELS then
					P.level += 1
					opened = true
				end
			end
			P.dirty = true
			Msg:FireClient(player, "over", { won = sim.won, level = sim.level, coins = total, kills = p.kills, opened = opened, time = math.max(0, math.floor(sim.t)) })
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
			sim:step(Data.TICK)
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
	elseif what == "buy" and type(arg) == "string" and Data.SHOP[arg] then
		local own, cost = P.shop[arg], Data.price(arg, P.shop[arg])
		if own < Data.SHOP[arg].max and P.coins >= cost then
			P.coins -= cost
			P.shop[arg] = own + 1
			P.dirty = true
			tellProfile(player, "bought")
		end
	elseif what == "leave" and phase == "run" then -- give up; the others play on
		local p = sim.players[player.UserId]
		if p then
			p.hp, p.life, p.down, p.bags = 0, 0, true, nil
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
	for _, n in { "Level", "Zombies" } do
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
	profiles[player] = P
	tellProfile(player)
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
