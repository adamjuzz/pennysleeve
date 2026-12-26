-- A pretend Roblox for tests: opens the real place file and runs its real scripts, with a clock we control.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local Fake = {}

local function signal()
	local s = { list = {} }
	function s:Connect(fn)
		table.insert(s.list, fn)
		return { Disconnect = function() table.remove(s.list, table.find(s.list, fn)) end }
	end
	return s
end

function Fake.new(opt)
	local F = { t = 0, saved = opt.saved or {}, sounds = {}, errors = {}, bytes = 0, reliable = 0, touch = opt.touch or false, size = opt.size or roblox.Vector2.new(1100, 620) }
	local place = roblox.deserializePlace(fs.readFile("HordeStreet.rbxl"))
	F.place = place
	local ws = place:GetService("Workspace")
	local svc = function(n) return place:GetService(n) end

	-- time
	local queue = {}
	local function run(co, ...)
		local ok, err = coroutine.resume(co, ...)
		if not ok then
			local m = tostring(err) .. "\n" .. debug.traceback(co)
			table.insert(F.errors, m)
			print("ERROR " .. m)
		end
	end
	local function fire(s, ...)
		for _, fn in table.clone(s.list) do
			run(coroutine.create(fn), ...)
		end
	end
	F.fire = fire
	local task = {}
	function task.spawn(fn, ...) run(type(fn) == "thread" and fn or coroutine.create(fn), ...) end
	function task.delay(t, fn, ...) table.insert(queue, { t = F.t + t, co = coroutine.create(fn), a = { ... } }) end
	task.defer = task.spawn
	function task.wait(t)
		table.insert(queue, { t = F.t + (t or 0.03), co = coroutine.running(), a = {} })
		return coroutine.yield()
	end

	-- events: made the first time something asks for them
	local events = setmetatable({}, { __mode = "k" })
	local byId = {}
	local function event(class, name)
		roblox.implementProperty(class, name, function(inst)
			for _, e in byId do
				if e.inst == inst and e.name == name then return e.s end
			end
			local e = { inst = inst, name = name, s = signal() }
			table.insert(byId, e)
			return e.s
		end)
	end
	F.event = function(inst, name) return inst[name] end
	event("Players", "PlayerAdded") event("Players", "PlayerRemoving") event("Player", "CharacterAdded") event("GuiButton", "Activated")
	event("RunService", "Heartbeat")
	F.players = {}
	local chars = {}
	local input = svc("UserInputService")
	input.TouchEnabled, input.KeyboardEnabled = F.touch, not F.touch
	local cam = ws:FindFirstChildOfClass("Camera") or roblox.Instance.new("Camera")
	cam.Parent = ws
	cam.ViewportSize = F.size
	ws.CurrentCamera = cam
	F.cam = cam
	local m = roblox.implementMethod
	m("Players", "GetPlayers", function() return table.clone(F.players) end)
	m("Players", "GetPlayerByUserId", function(_, id) for _, p in F.players do if p.UserId == id then return p end end return nil end)
	m("Instance", "WaitForChild", function(i, n) return i:FindFirstChild(n) or error("WaitForChild: no " .. n .. " in " .. i:GetFullName()) end)
	m("DataModel", "BindToClose", function(_, fn) F.close = fn end)
	m("RunService", "BindToRenderStep", function(_, _, _, fn) F.render = fn end)
	m("StarterGui", "SetCoreGuiEnabled", function() end)
	m("ContextActionService", "BindAction", function(_, _, fn) F.action = fn end)
	m("Sound", "Play", function(s) F.sounds[s.Name] = (F.sounds[s.Name] or 0) + 1 end)
	m("TweenService", "Create", function(_, o, _, goal) return { Play = function() for k, v in goal do o[k] = v end end } end)
	m("WorldRoot", "BulkMoveTo", function(_, parts, cfs)
		assert(#parts == #cfs)
		F.moved = #parts
		if F.apply then for i, p in parts do p.CFrame = cfs[i] end end
	end)
	m("Camera", "WorldToViewportPoint", function(c, v)
		local q = c.CFrame:PointToObjectSpace(v)
		local h = F.size.Y / 2 / math.tan(math.rad(c.FieldOfView) / 2)
		local x, y = F.size.X / 2 + q.X / -q.Z * h, F.size.Y / 2 - q.Y / -q.Z * h
		return roblox.Vector3.new(x, y, -q.Z), q.Z < 0 and x > 0 and y > 0 and x < F.size.X and y < F.size.Y
	end)
	m("DataStoreService", "GetDataStore", function()
		if opt.nostore then error("You must publish this place to the web to access DataStore.") end
		return {
			GetAsync = function(_, k) if opt.badload then error("502") end return F.saved[k] end,
			UpdateAsync = function(_, k, fn) F.saved[k] = fn(F.saved[k]) end,
		}
	end)
	-- remotes: one server, and one client (F.me); other players are only counted
	local toClient, toServer = {}, {}
	for _, n in { "Msg", "Snap" } do toClient[n], toServer[n] = signal(), signal() end
	for _, class in { "RemoteEvent", "UnreliableRemoteEvent" } do
		roblox.implementProperty(class, "OnClientEvent", function(i) return toClient[i.Name] end, function() end)
		roblox.implementProperty(class, "OnServerEvent", function(i) return toServer[i.Name] end, function() end)
		local function got(i, ...)
			local a = ...
			if type(a) == "buffer" then
				F.bytes += buffer.len(a) + 12
				assert(buffer.len(a) + 12 <= 1000, "unreliable message too big")
			else
				F.reliable += #require("@lune/serde").encode("json", { ... })
			end
			if F.clientOn then fire(toClient[i.Name], ...) end
		end
		m(class, "FireClient", function(i, p, ...) if p == F.me then got(i, ...) end end)
		m(class, "FireAllClients", got)
		m(class, "FireServer", function(i, ...) fire(toServer[i.Name], F.me, ...) end)
	end
	function F.ask(p, ...) fire(toServer.Msg, p, ...) end

	-- running scripts
	local env = {}
	for _, k in { "Instance", "Enum", "CFrame", "Vector3", "Vector2", "Color3", "UDim2", "UDim", "Font", "ColorSequence", "NumberSequence" } do env[k] = roblox[k] end
	env.TweenInfo = { new = function(...) return { ... } end }
	env.task, env.game, env.workspace = task, place, ws
	env.warn = function(...) table.insert(F.errors, "warn") print("WARN", ...) end
	env.print = print
	env.os = setmetatable({ clock = function() return F.t end }, { __index = os })
	env.Random = { new = function(seed)
		local s = math.floor(seed or 1) % 2147483646 + 1
		local function nxt() s = (s * 48271) % 2147483647 return s / 2147483647 end
		return { NextNumber = function(_, a, b) return a and a + (b - a) * nxt() or nxt() end, NextInteger = function(_, a, b) return a + math.floor(nxt() * (b - a + 1)) end }
	end }
	F.env = env
	local cache = {}
	local function start(s, side)
		local e = table.clone(env)
		e.script = s
		e.require = function(q)
			local key = side .. q:GetFullName()
			if cache[key] == nil then cache[key] = start(q, side) end
			return cache[key]
		end
		return luau.load(s.Source, { debugName = s.Name, environment = e })()
	end
	F.start = start
	function F.runServer() task.spawn(function() start(svc("ServerScriptService").Main, "s") end) end
	function F.runClient()
		svc("Players").LocalPlayer = F.me
		F.clientOn = true
		task.spawn(function() start(svc("StarterPlayer").StarterPlayerScripts.Main, "c") end)
	end
	function F.char(p, x, z)
		for i, c in chars do if c.p == p then c.c:Destroy() table.remove(chars, i) break end end
		local c = roblox.Instance.new("Model")
		c.Name = p.Name
		local h, r = roblox.Instance.new("Humanoid"), roblox.Instance.new("Part")
		r.Name, r.Size, r.CFrame = "HumanoidRootPart", roblox.Vector3.new(2, 2, 1), roblox.CFrame.new(x or 0, 3, z or 0)
		h.Parent, r.Parent, c.Parent = c, c, ws
		r.Position = r.CFrame.Position
		table.insert(chars, { p = p, c = c, r = r })
		p.Character = c
		fire(p.CharacterAdded, c)
		return r
	end
	function F.root(p) for _, c in chars do if c.p == p then return c.r end end return nil end
	function F.addPlayer(name, id)
		local p = roblox.Instance.new("Player")
		p.Name, p.UserId = name, id
		p.Parent = svc("Players")
		local g = roblox.Instance.new("PlayerGui")
		g.Parent = p
		table.insert(F.players, p)
		fire(svc("Players").PlayerAdded, p)
		F.char(p)
		return p
	end
	function F.step(dt, noclient)
		F.t += dt
		for _, c in chars do c.r.Position = c.r.CFrame.Position end -- lune keeps these two apart
		for i = #queue, 1, -1 do
			local q = queue[i]
			if q and q.t <= F.t then
				table.remove(queue, i)
				run(q.co, table.unpack(q.a))
			end
		end
		fire(svc("RunService").Heartbeat, dt)
		if F.render and not noclient then run(coroutine.create(F.render), dt) end
	end
	return F
end
return Fake
