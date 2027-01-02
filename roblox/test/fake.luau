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

-- What Roblox can send or save without losing anything: lists without holes, or tables with only text keys. Returns what is wrong
-- save: also no broken numbers, buffers, or things of the engine
local function wrong(v, save, at)
	at = at or "it"
	local t = type(v)
	if t == "table" then
		local n, text = 0, false
		for k, q in v do
			if type(k) == "string" then text = true elseif type(k) == "number" and k == math.floor(k) and k >= 1 then n += 1 else return at .. " has a key that is not a text" end
			local w = wrong(q, save, at .. "." .. tostring(k))
			if w then return w end
		end
		if n > 0 and text then return at .. " is a list and has text keys too" end
		if n ~= #v or n > 0 and v[n] == nil then return at .. " is a list with holes" end
		return nil
	elseif t == "function" or t == "thread" then return at .. " is a " .. t
	elseif save and t == "number" and (v ~= v or math.abs(v) == math.huge) then return at .. " is not a number"
	elseif save and t ~= "number" and t ~= "string" and t ~= "boolean" then return at .. " cannot be saved" end
	return nil
end
Fake.wrong = wrong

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
	event("Players", "PlayerAdded") event("Players", "PlayerRemoving") event("Player", "CharacterAdded") event("GuiButton", "Activated") event("GuiObject", "MouseEnter") event("GuiObject", "SelectionGained") event("UserInputService", "TouchTapInWorld") event("UserInputService", "InputBegan")
	event("RunService", "Heartbeat") event("RunService", "Stepped")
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
	m("StarterGui", "SetCore", function() end)
	m("ReplicatedFirst", "RemoveDefaultLoadingScreen", function() F.ownScreen = true end)
	F.pad = opt.pad
	m("UserInputService", "GetLastInputType", function() return { Name = F.finger and "Touch" or F.pad and "Gamepad1" or "Keyboard" } end)
	F.gui = { GetGuiInset = function() return roblox.Vector2.new(0, 58), roblox.Vector2.zero end } -- a table: lune cannot set SelectedObject back to nil
	function F.picked() return F.gui.SelectedObject end
	m("ContextActionService", "BindAction", function(_, name, fn) F.actions = F.actions or {} F.actions[name] = fn if name == "Kick" then F.action = fn end end)
	m("UserInputService", "GetMouseLocation", function() return F.mouse or roblox.Vector2.zero end)
	m("Camera", "ViewportPointToRay", function(c, x, y)
		local h = F.size.Y / 2 / math.tan(math.rad(c.FieldOfView) / 2)
		return { Origin = c.CFrame.Position, Direction = c.CFrame:VectorToWorldSpace(roblox.Vector3.new((x - F.size.X / 2) / h, (F.size.Y / 2 - y) / h, -1).Unit) }
	end)
	m("Sound", "Play", function(s) F.sounds[s.Name] = (F.sounds[s.Name] or 0) + 1 F.playing[s] = true if F.onPlay then F.onPlay(s) end end)
	F.playing = {}
	F.buzzed = {} -- how often the phone buzzed, by kind
	m("HapticEffect", "Play", function(h) F.buzzed[h.Type.Name] = (F.buzzed[h.Type.Name] or 0) + 1 end)
	m("Sound", "Stop", function(s) F.playing[s] = nil end)
	m("TweenService", "Create", function(_, o, _, goal) return { Play = function() for k, v in goal do o[k] = v end end } end)
	m("WorldRoot", "BulkMoveTo", function(_, parts, cfs)
		assert(#parts == #cfs)
		F.moved = #parts
		if F.later then table.insert(F.later, { table.clone(parts), table.clone(cfs) }) end
		if F.apply then for i, p in parts do p.CFrame = cfs[i] end end
	end)
	m("Camera", "WorldToViewportPoint", function(c, v)
		local q = c.CFrame:PointToObjectSpace(v)
		local h = F.size.Y / 2 / math.tan(math.rad(c.FieldOfView) / 2)
		local x, y = F.size.X / 2 + q.X / -q.Z * h, F.size.Y / 2 - q.Y / -q.Z * h
		return roblox.Vector3.new(x, y, -q.Z), q.Z < 0 and x > 0 and y > 0 and x < F.size.X and y < F.size.Y
	end)
	-- another language: opt.locale. Roblox tells the game about new texts; here we look for them ourselves after every step
	svc("LocalizationService").RobloxLocaleId = opt.locale or "en-us"
	local roots, watched = {}, {}
	roblox.implementProperty("Instance", "DescendantAdded", function(o)
		local e = { o = o, s = signal(), seen = {} }
		for _, q in o:GetDescendants() do e.seen[q] = true end
		table.insert(roots, e)
		return e.s
	end)
	m("Instance", "GetPropertyChangedSignal", function(o, prop)
		local e = { o = o, prop = prop, last = o[prop], s = signal() }
		table.insert(watched, e)
		return e.s
	end)
	m("TextService", "GetTextSize", function(_, ...) return F.server(svc("ReplicatedStorage").Shared.Words).guess(...) end)
	function F.texts()
		for i = #roots, 1, -1 do
			local e = roots[i]
			if not pcall(function() return e.o:GetDescendants() end) then table.remove(roots, i) continue end -- a body that is gone
			local seen = {}
			for _, q in e.o:GetDescendants() do
				seen[q] = true
				if not e.seen[q] then fire(e.s, q) end
			end
			e.seen = seen
		end
		for i = #watched, 1, -1 do
			local e = watched[i]
			if not e.o.Parent then
				watched[i] = watched[#watched]
				watched[#watched] = nil
			end
			while e.o.Parent and e.o[e.prop] ~= e.last do -- also when the listener changes it itself
				e.last = e.o[e.prop]
				fire(e.s)
			end
		end
	end
	m("RunService", "IsStudio", function() return not opt.live end)
	F.prompts, F.owns, F.prices = {}, {}, {} -- owns: [pass id] = true: bought since. prices: [id] = what GetProductInfoAsync says, or "fail"
	m("HttpService", "JSONDecode", function(_, t) return require("@lune/serde").decode("json", t) end)
	m("HttpService", "JSONEncode", function(_, v) return require("@lune/serde").encode("json", v) end)
	m("SocialService", "CanSendGameInviteAsync", function() return true end)
	m("SocialService", "PromptGameInvite", function(_, _, o) F.invited = true F.inviteOptions = o end)
	-- friends = true: everybody here is a friend of everybody. pals: { [user id] = { id, id } }
	m("Player", "IsFriendsWithAsync", function(p, id) return opt.friends == true or opt.pals ~= nil and table.find(opt.pals[p.UserId] or {}, id) ~= nil end)
	m("Players", "GetFriendsAsync", function(_, id) -- three on a page, so turning pages is tested too
		if opt.badpals then error("502") end
		local l, at = opt.pals and opt.pals[id] or {}, 0
		local P = {}
		function P.GetCurrentPage() local out = {} for i = at + 1, math.min(at + 3, #l) do table.insert(out, { Id = l[i], Username = "user" .. l[i], DisplayName = "Pal" .. l[i] }) end return out end
		function P.AdvanceToNextPageAsync() assert(not P.IsFinished) at += 3 P.IsFinished = at + 3 >= #l end
		P.IsFinished = #l <= 3
		return P
	end)
	F.join, F.follow, F.away, F.trips = opt.join or {}, opt.follow or {}, opt.away or {}, {} -- by user id: join data, whom they followed, the server they are on
	m("Player", "GetJoinData", function(p) return F.join[p.UserId] or {} end)
	m("TeleportService", "GetPlayerPlaceInstanceAsync", function(_, id) if not F.away[id] then error("not online") end return false, "", 0, F.away[id] end)
	m("TeleportService", "TeleportAsync", function(_, _, who, o) table.insert(F.trips, { who = who[1].UserId, to = o.ServerInstanceId, data = F.luggage }) end)
	m("TeleportOptions", "SetTeleportData", function(_, data) F.luggage = data end)
	m("Players", "GetNameFromUserIdAsync", function(_, id) return "Player" .. id end)
	F.board = opt.board or {}
	F.mates, F.asks = opt.mates or {}, 0 -- the numbers of friends, and how often somebody asked for one
	F.budget = opt.budget or 100
	m("DataStoreService", "GetRequestBudgetForRequestType", function() return F.budget end)
	m("DataStoreService", "GetOrderedDataStore", function(_, name)
		if name:find("friends") then
			return {
				GetAsync = function(_, k) F.asks += 1 if opt.badpals then error("502") end return F.mates[k] end,
				SetAsync = function(_, k, v) assert(type(k) == "string" and math.floor(v) == v and v < 2 ^ 53) F.mates[k] = v F.puts = (F.puts or 0) + 1 end,
			}
		end
		return {
			UpdateAsync = function(_, k, fn) F.board[k] = fn(F.board[k]) end,
			GetSortedAsync = function(_, up, n)
				local l = {}
				for k, v in F.board do table.insert(l, { key = k, value = v }) end
				table.sort(l, function(a, b) return a.value > b.value end)
				return { GetCurrentPage = function() return table.move(l, 1, math.min(n, #l), 1, {}) end }
			end,
		}
	end)
	m("PolicyService", "GetPolicyInfoForPlayerAsync", function() if opt.policy == "fail" then error("500") end return { ArePaidRandomItemsRestricted = opt.policy == "no" } end)
	event("MarketplaceService", "PromptProductPurchaseFinished") event("MarketplaceService", "PromptGamePassPurchaseFinished")
	m("MarketplaceService", "PromptProductPurchase", function(_, p, id) table.insert(F.prompts, id) end)
	m("MarketplaceService", "PromptGamePassPurchase", function(_, p, id) table.insert(F.prompts, id) end)
	m("MarketplaceService", "UserOwnsGamePassAsync", function(_, _, id) if F.passfail then error("500") end F.asked = (F.asked or 0) + 1 return opt.pass == id or F.owns[id] == true end)
	m("MarketplaceService", "GetProductInfoAsync", function(_, id) if F.prices[id] == "fail" then error("500") end return F.prices[id] or { PriceInRobux = id * 2, IsForSale = true } end)
	roblox.implementProperty("MarketplaceService", "ProcessReceipt", function() return F.receipt end, function(_, v) F.receipt = v end)
	m("DataStoreService", "GetDataStore", function()
		if opt.nostore then error("You must publish this place to the web to access DataStore.") end
		return {
			GetAsync = function(_, k) if opt.badload then error("502") end return F.saved[k] end,
			UpdateAsync = function(_, k, fn)
				if F.savefail or opt.badload and F.broken ~= false then error("503") end
				if opt.slow then task.wait(opt.slow) end
				local new = fn(F.saved[k]) -- Roblox stores a copy, and nil means: change nothing
				if new ~= nil then local w = wrong(new, true) if w then error("DataStore: " .. w) end end
				if F.lostanswer then F.lostanswer = nil F.saved[k] = require("@lune/serde").decode("json", require("@lune/serde").encode("json", new)) error("504: it was saved, but the answer got lost") end
				if new ~= nil then F.saved[k] = require("@lune/serde").decode("json", require("@lune/serde").encode("json", new)) end
			end,
		}
	end)
	-- meshes made by scripts. As strict as Roblox: room for 8 meshes that can still be changed, and 40 of a fixed size (what developers
	-- report for a player's device; Roblox does not say the number). A baked one takes no room. opt.nobake: a Roblox without baking and batch calls.
	-- opt.roomy: no limit, as in Studio. opt.slowmesh: the calls that end in Async really take a moment
	F.meshes, F.room = {}, { open = 0, fixed = 0, most = 0 }
	local KINDS = { Vertex = "v", Normal = "n", Color = "c" }
	local function editable(from)
		local room = from and "fixed" or "open"
		if F.room[room] >= (from and 40 or 8) and not opt.roomy then return nil end
		F.room[room] += 1
		F.room.most = math.max(F.room.most, F.room.open)
		local e = from and { v = from.v, n = from.n, c = from.c, f = from.f, fn = from.fn, fc = from.fc } or { v = {}, n = {}, c = {}, f = {}, fn = {}, fc = {} }
		e.FixedSize = from ~= nil
		local function new(l, q) assert(not e.gone, "this mesh was destroyed") assert(not e.FixedSize, "a mesh of a fixed size cannot grow") table.insert(l, q) return #l end
		local function is(q, kind) assert(typeof(q) == kind, kind .. " expected, got " .. typeof(q)) return q end
		function e:AddVertex(q) return new(e.v, is(q, "Vector3")) end
		function e:AddNormal(q) return new(e.n, is(q, "Vector3")) end
		function e:AddColor(q, a) assert(type(a) == "number", "AddColor needs the alpha") return new(e.c, is(q, "Color3")) end
		function e:AddTriangle(a, b, c) assert(a ~= b and b ~= c and a ~= c and e.v[a] and e.v[b] and e.v[c]) assert(#e.f < 20000 and #e.v <= 60000, "too big for one mesh") return new(e.f, { a, b, c }) end
		function e:SetFaceNormals(f, l) assert(#l == 3 and e.f[f] and e.n[l[1]] and e.n[l[2]] and e.n[l[3]]) e.fn[f] = l end
		function e:SetFaceColors(f, l) assert(#l == 3 and e.f[f] and e.c[l[1]] and e.c[l[2]] and e.c[l[3]]) e.fc[f] = l end
		if not opt.nobake then
			-- ids are plain numbers here, so which kind they are is remembered: { [list] = "c" }
			local made = {}
			function e:BatchAdd(attr, data, alphas)
				local out = {}
				if attr == roblox.Enum.MeshAttribute.Face then
					for i, q in data do out[i] = e:AddTriangle(q[1].id, q[2].id, q[3].id) end
					return out
				end
				local k = assert(KINDS[attr.Name], "BatchAdd cannot add " .. attr.Name)
				if k == "c" then assert(#alphas == #data, "one alpha for every colour") end
				for i, q in data do out[i] = { id = k == "v" and e:AddVertex(q) or k == "n" and e:AddNormal(q) or e:AddColor(q, alphas[i]), k = k } end
				return out
			end
			function e:BatchSetFaceAttributes(faces, lists)
				assert(#faces == #lists)
				for i, f in faces do
					local l = lists[i]
					assert(l[1].k == l[2].k and l[2].k == l[3].k, "mixed kinds of ids")
					e[l[1].k == "n" and "SetFaceNormals" or "SetFaceColors"](e, f, { l[1].id, l[2].id, l[3].id })
				end
			end
		else
			setmetatable(e, { __index = function(_, k) error(k .. " is not a valid member of EditableMesh") end })
			e.gone = false
		end
		function e:Destroy() if not e.gone then e.gone = true F.room[room] -= 1 end end
		return e
	end
	local function async() -- these calls come back later, in Roblox
		if opt.slowmesh then task.wait(opt.slowmesh) end
	end
	m("AssetService", "CreateEditableMesh", function() if opt.nomesh then error("not allowed here") end if opt.badmesh then opt.badmesh += 1 if opt.badmesh % 7 == 0 then error("no memory left for meshes") end end return editable() end)
	m("AssetService", "CreateEditableMeshAsync", function(_, c, o) async() assert(not o or o.FixedSize ~= false) return editable(c.Object) end)
	if not opt.nobake then
		m("AssetService", "CreateDataModelContentAsync", function(_, c)
			async()
			assert(c.Object and not c.Object.gone, "nothing to bake")
			if opt.full and #F.meshes >= opt.full then return roblox.Enum.CreateContentResult.StorageLimitExceeded, {} end
			return roblox.Enum.CreateContentResult.Success, { baked = c.Object, SourceType = roblox.Enum.ContentSourceType.Opaque }
		end)
	end
	m("AssetService", "CreateMeshPartAsync", function(_, c, o)
		async()
		local e, lo, hi = c.Object or c.baked, roblox.Vector3.one * 1e9, roblox.Vector3.one * -1e9
		assert(e and (c.baked or not e.gone), "no mesh in this content")
		for k in o or {} do assert(k == "CollisionFidelity" or k == "RenderFidelity" or k == "FluidFidelity", "CreateMeshPartAsync does not know " .. k) end
		for i in e.f do assert(e.fn[i] and e.fc[i], "a face without normals or colours") end
		for _, q in e.v do lo, hi = lo:Min(q), hi:Max(q) end
		assert(((lo + hi) / 2).Magnitude < 0.02, "mesh is not centred")
		table.insert(F.meshes, e)
		local p = roblox.Instance.new("MeshPart")
		p.Size, p.MeshId = hi - lo, "mesh" .. #F.meshes
		e.size = hi - lo
		return p
	end)
	-- every mesh as flat lists, for the pictures
	function F.meshList()
		local out = {}
		for i, e in F.meshes do
			local q = { p = {}, n = {}, c = {}, s = { e.size.X, e.size.Y, e.size.Z } }
			for f, t in e.f do
				for k = 1, 3 do
					local v, n, c = e.v[t[k]], e.fn[f][k], e.fc[f][k]
					n, c = e.n[n], e.c[c]
					for _, x in { v.X, v.Y, v.Z } do table.insert(q.p, math.round(x * 1000) / 1000) end
					for _, x in { n.X, n.Y, n.Z } do table.insert(q.n, math.round(x * 100) / 100) end
					for _, x in { c.R, c.G, c.B } do table.insert(q.c, math.round(x * 255) / 255) end
				end
			end
			out[i] = q
		end
		return out
	end
	-- remotes: one server, and one client (F.me); other players are only counted
	local toClient, toServer = {}, {}
	for _, n in { "Msg", "Snap" } do toClient[n], toServer[n] = signal(), signal() end
	for _, class in { "RemoteEvent", "UnreliableRemoteEvent" } do
		roblox.implementProperty(class, "OnClientEvent", function(i) return toClient[i.Name] end, function() end)
		roblox.implementProperty(class, "OnServerEvent", function(i) return toServer[i.Name] end, function() end)
		local function got(i, ...)
			local w = wrong({ n = { ... } }) and wrong((...)) -- holes between the arguments are fine, inside a table they are not
			for _, v in { ... } do w = w or wrong(v) end
			if w then table.insert(F.errors, "sent to a client: " .. w) print("ERROR sent to a client: " .. w) end
			local a = ...
			if type(a) == "buffer" then
				F.bytes += buffer.len(a) + 12
				assert(buffer.len(a) + 12 <= 1000, "unreliable message too big")
			else
				F.reliable += #require("@lune/serde").encode("json", { ... })
			end
			if F.clientOn then fire(toClient[i.Name], ...) end
		end
		m(class, "FireClient", function(i, p, ...) if F.heard then F.heard(p, ...) end if p == F.me then got(i, ...) end end)
		m(class, "FireAllClients", got)
		m(class, "FireServer", function(i, ...) fire(toServer[i.Name], F.me, ...) end)
	end
	function F.tell(...) fire(toClient.Msg, ...) end
	function F.ask(p, ...) fire(toServer.Msg, p, ...) end

	-- running scripts
	local env = {}
	for _, k in { "Instance", "Enum", "CFrame", "Vector3", "Vector2", "Color3", "UDim2", "UDim", "Font", "ColorSequence", "NumberSequence", "ColorSequenceKeypoint", "NumberSequenceKeypoint" } do env[k] = roblox[k] end
	-- Roblox takes half pixels, lune does not: cut them off, as older versions of lune did
	local function whole(x) return type(x) == "number" and (x < 0 and math.ceil(x) or math.floor(x)) or x end
	env.UDim = { new = function(s, o) return roblox.UDim.new(s or 0, whole(o or 0)) end }
	env.UDim2 = {
		new = function(a, b, c, d) if c == nil then return roblox.UDim2.new(a, b) end return roblox.UDim2.new(a, whole(b), c, whole(d)) end,
		fromScale = roblox.UDim2.fromScale,
		fromOffset = function(x, y) return roblox.UDim2.fromOffset(whole(x), whole(y)) end,
	}
	env.Content = { fromObject = function(o) return { Object = o, SourceType = roblox.Enum.ContentSourceType.Object } end, none = {} }
	env.TweenInfo = { new = function(...) return { ... } end }
	env.task, env.workspace = task, ws
	env.game = { JobId = "here", PlaceId = 0, IsLoaded = function() return not F.loading end, Loaded = { Wait = function() while F.loading do task.wait() end end }, GetService = function(_, n) return n == "GuiService" and F.gui or place:GetService(n) end, BindToClose = function(_, fn) F.close = fn end }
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
		if opt.ids and s.Name == "Store" and not F.idsIn then -- pretend the items were made on Roblox
			F.idsIn = true
			local n = 100
			s.Source = s.Source:gsub("id = 0", function() n += 1 return "id = " .. n end)
		end
		if opt.audio and s.Name == "Audio" and not F.audioIn then -- pretend the songs and sounds were uploaded
			F.audioIn = true
			local n = 1000
			s.Source = s.Source:gsub("id = 0", function() n += 1 return "id = " .. n end)
		end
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
	function F.server(q) -- the server's own copy
		local k = "s" .. q:GetFullName()
		cache[k] = cache[k] or start(q, "s")
		return cache[k]
	end
	function F.client(q) -- the client's own copy
		local k = "c" .. q:GetFullName()
		cache[k] = cache[k] or start(q, "c")
		return cache[k]
	end
	function F.use(q) -- the same copy the scripts get
		if cache["g" .. q:GetFullName()] == nil then cache["g" .. q:GetFullName()] = start(q, "g") end
		return cache["g" .. q:GetFullName()]
	end
	local limbs = {} -- body parts and where they sit on the root
	function F.settle() -- what Roblox does with joints and welds
		F.texts()
		for q, e in limbs do
			if not q.Parent then limbs[q] = nil continue end
			if not e.arm then q.CFrame = e.root.CFrame * e.at end
		end
		for q, e in limbs do
			if e.arm == 1 then
				local j = q:FindFirstChildOfClass("Motor6D")
				q.CFrame = j.Part0.CFrame * j.C0 * (pcall(function() return j.Transform.X end) and j.Transform or roblox.CFrame.new()) * j.C1:Inverse()
			end
		end
		for q, e in limbs do if e.arm == 2 then q.CFrame = e.root.CFrame * roblox.CFrame.new(0, -1.1, 0) end end
		for _, w in svc("Workspace"):GetDescendants() do
			if w.ClassName == "Weld" and w.Part0 and w.Part1 then w.Part1.CFrame = w.Part0.CFrame * w.C0 end
		end
	end
	F.limbs = limbs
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
		-- a simple R15 body, enough to hold things
		local function limb(n, sx, sy, sz, x0, y0, z0, col)
			local q = roblox.Instance.new("Part")
			q.Name, q.Size, q.CFrame, q.Color = n, roblox.Vector3.new(sx, sy, sz), r.CFrame * roblox.CFrame.new(x0, y0, z0), roblox.Color3.fromHex(col)
			q.Parent = c
			limbs[q] = { root = r, at = roblox.CFrame.new(x0, y0, z0) }
			return q
		end
		r.Transparency = 1
		local torso = limb("UpperTorso", 2, 1.7, 1, 0, 0.25, 0, "4f8fd6")
		limb("Head", 1.2, 1.2, 1.2, 0, 1.7, 0, "ffd7a8") limb("LeftHand", 0.9, 2, 0.9, -1.45, 0, 0, "ffd7a8") limb("LeftFoot", 0.95, 2, 1, -0.5, -1.7, 0, "33415c") limb("RightFoot", 0.95, 2, 1, 0.5, -1.7, 0, "33415c")
		local arm, hand = limb("RightUpperArm", 0.9, 1.4, 0.9, 1.45, 0.3, 0, "4f8fd6"), limb("RightHand", 0.8, 0.8, 0.8, 1.45, -0.8, 0, "ffd7a8")
		local j = roblox.Instance.new("Motor6D")
		j.Name, j.Part0, j.Part1, j.C0, j.C1 = "RightShoulder", torso, arm, roblox.CFrame.new(1.45, 0.65, 0), roblox.CFrame.new(0, 0.6, 0)
		j.Parent = arm
		limbs[arm].arm, limbs[hand].arm, limbs[hand].root = 1, 2, arm
		h.PlatformStand = false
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
		p.Name, p.DisplayName, p.UserId = name, name, id
		p.FollowUserId = F.follow[id] or 0
		p.Parent = svc("Players")
		local g = roblox.Instance.new("PlayerGui")
		g.Parent = p
		table.insert(F.players, p)
		fire(svc("Players").PlayerAdded, p)
		for _, q in opt.pending or {} do -- bought before and not granted yet: Roblox asks once, as soon as they join
			if q.PlayerId == id and not (F.decided and F.decided[q.PurchaseId] == "PurchaseGranted") then
				task.spawn(function() local d = F.receipt(q) F.decided = F.decided or {} F.decided[q.PurchaseId] = d.Name end)
			end
		end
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
		if not noclient then fire(svc("RunService").Stepped, F.t, dt) end
		if F.render and not noclient then run(coroutine.create(F.render), dt) end
		F.texts()
	end
	return F
end
return Fake
