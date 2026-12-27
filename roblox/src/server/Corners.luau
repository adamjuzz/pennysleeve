-- Who is in whose corner. The place itself is empty for the server: a floor and four walls nobody can see, the same for
-- every corner. What stands there is in the owner's profile, and each client draws it (src/client/CornerView.luau).
local Players = game:GetService("Players")
local Corner = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Corner)
local Corners = {}

local function build()
	local f, A, B = Instance.new("Folder"), Corner.AT, Corner.ROOM
	f.Name = "CornerRoom"
	local mx, mz, w, d = (B.x0 + B.x1) / 2, (B.z0 + B.z1) / 2, B.x1 - B.x0, B.z1 - B.z0
	for _, q in { { mx, -3, mz, w + 24, 6, d + 24 }, { B.x0 - 3, 30, mz, 4, 70, d + 12 }, { B.x1 + 3, 30, mz, 4, 70, d + 12 }, { mx, 30, B.z0 - 3, w + 12, 70, 4 }, { mx, 30, B.z1 + 3, w + 12, 70, 4 }, { mx, 66, mz, w + 12, 4, d + 12 } } do
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CastShadow, p.Transparency = true, true, false, false, 1
		p.Size, p.CFrame = Vector3.new(q[4], q[5], q[6]), CFrame.new(A + Vector3.new(q[1], q[2], q[3]))
		p.Parent = f
	end
	f.Parent = workspace
end

-- h: profiles, ready, busy(player), root(player), friend(player, other), send(player, ...), tell(player), spent(player, n, why), event(player, name)
function Corners.new(h)
	local self = { ACT = {} }
	local ACT, profiles, send = self.ACT, h.profiles, h.send
	local inside, tapped, listed = {}, {}, {} -- inside: [player] = whose corner they are in
	build()

	local function stand(player, i) -- on the middle, a little apart from each other
		local r = h.root(player)
		if r then
			local at = Corner.AT + Corner.START
			r.CFrame = CFrame.new(at.X + ((i or 0) % 3 - 1) * 4, 3.5, at.Z)
		end
	end
	local function show(player) -- what this player sees now
		local owner = inside[player]
		local P, Q = profiles[player], owner and profiles[owner]
		if not (P and Q) then
			return
		end
		local C, now, pals = Q.corner, os.time(), {}
		for k, lv in Q.buddies do
			if lv > 0 then
				table.insert(pals, k)
			end
		end
		table.sort(pals)
		local mine = owner == player
		send(player, "corner", {
			id = owner.UserId, name = owner.DisplayName, mine = mine, spots = table.clone(C.spots), pals = pals, grown = C.plant.n, plant = Corner.plant(Q, now),
			nices = Q.nices, can = not mine and Corner.mayNice(P, owner.UserId, now) or nil,
		})
	end
	local function refresh(owner) -- everybody in this corner sees the change
		for player, o in inside do
			if o == owner then
				show(player)
			end
		end
	end
	local function around(owner)
		local n = 0
		for _, o in inside do
			n += o == owner and 1 or 0
		end
		return n
	end
	local function out(player)
		inside[player], tapped[player] = nil, nil
		player:SetAttribute("Corner", nil)
	end
	function self.leave(player) -- also called when a run starts, before the player is put on the street
		if inside[player] then
			out(player)
			local r = h.root(player)
			if r then
				r.CFrame = CFrame.new(0, 3.5, 12)
			end
			send(player, "corner")
		end
	end
	function self.gone(player) -- left the game
		listed[player] = nil
		inside[player], tapped[player] = nil, nil
		for other, o in table.clone(inside) do
			if o == player then
				self.leave(other)
				send(other, "toast", `{player.DisplayName} went home`)
			end
		end
	end
	function self.where(player)
		return inside[player]
	end
	local function person(id) -- somebody on this server whose save is loaded
		local other = type(id) == "number" and id == id and Players:GetPlayerByUserId(id) or nil
		return other and profiles[other] and other or nil
	end

	function ACT.corner(player, id) -- go to a corner: no id means your own
		local P, owner = profiles[player], id == nil and player or person(id)
		if not owner or h.busy(player) or P.level < Corner.FROM or profiles[owner].level < Corner.FROM or inside[player] == owner then
			send(player, "ui", "bad")
			return
		end
		if owner == player then
			Corner.ACT.open(P)
			P.dirty = true
		end
		inside[player] = owner
		player:SetAttribute("Corner", owner.UserId)
		stand(player, around(owner))
		show(player)
		if owner == player then
			h.tell(player)
		end
		h.event(player, owner == player and "Went to their corner" or "Visited a corner")
	end
	function ACT.cornerleave(player)
		self.leave(player)
	end
	-- Only in your own corner
	for _, k in { "put", "buy", "water" } do
		ACT["corner" .. k] = function(player, arg)
			local P = profiles[player]
			if inside[player] ~= player then
				return
			end
			local had = P.coins
			local ok, got = Corner.ACT[k](P, arg, os.time())
			if ok then
				P.dirty = true
				h.spent(player, P.coins - had, "corner")
				h.tell(player)
				if k == "put" then
					send(player, "ui", "set")
				end
				if k == "buy" then
					send(player, "cornerfx", "bought", arg)
				else
					refresh(player)
				end
				if k == "water" then
					for other, o in inside do
						if o == player then
							send(other, "cornerfx", #got > 0 and "bloom" or "water", other == player and got or nil)
						end
					end
				end
			else
				send(player, "ui", "bad")
			end
		end
	end
	function ACT.cornertap(player, i) -- the others see that somebody plays with a thing
		local owner, now = inside[player], os.clock()
		if owner and type(i) == "number" and Corner.SPOTS[i] and now - (tapped[player] or -1) > 0.4 then
			tapped[player] = now
			for other, o in inside do
				if o == owner and other ~= player then
					send(other, "cornerfx", "tap", i)
				end
			end
		end
	end
	function ACT.cornernice(player)
		local owner = inside[player]
		if not owner or owner == player then
			return
		end
		local P, Q = profiles[player], profiles[owner]
		local a, b = Corner.nice(P, owner.UserId, Q, os.time())
		if not a then
			send(player, "ui", "bad")
			return
		end
		P.dirty, Q.dirty = true, true
		h.spent(player, a, "nice")
		h.tell(player)
		if not h.busy(owner) then -- somebody in a run is left alone; they see it later on their postbox
			h.spent(owner, b, "nice")
			h.tell(owner)
			send(owner, "toast", `{player.DisplayName} says your corner is nice! +{b} coins`)
		end
		refresh(owner)
		for other, o in inside do
			if o == owner then
				send(other, "cornerfx", "nice", other == player and a or nil)
			end
		end
	end
	function ACT.cornerlist(player) -- whom can I visit? Friends first
		local P, now, list = profiles[player], os.time(), {}
		if os.clock() - (listed[player] or -9) < 0.5 then
			return
		end
		listed[player] = os.clock()
		for other, Q in profiles do
			if other ~= player and Q.level >= Corner.FROM then
				local n = 0
				for _, k in Q.corner.spots do
					n += k ~= "" and 1 or 0
				end
				table.insert(list, { id = other.UserId, name = other.DisplayName, n = n, friend = h.friend(player, other) or nil, nice = Corner.mayNice(P, other.UserId, now), home = inside[other] == other or nil })
			end
		end
		table.sort(list, function(a, b)
			if (a.friend or false) ~= (b.friend or false) then
				return a.friend == true
			end
			return a.n > b.n or a.n == b.n and a.id < b.id
		end)
		send(player, "corners", table.move(list, 1, math.min(#list, 40), 1, {}))
	end

	task.spawn(function() -- nobody gets lost: whoever is not where they should be is put back
		while true do
			task.wait(0.5)
			for player in inside do
				local r = h.root(player)
				local at = r and r.CFrame.Position - Corner.AT
				local B = Corner.ROOM
				if at and (at.X < B.x0 - 4 or at.X > B.x1 + 4 or at.Z < B.z0 - 4 or at.Z > B.z1 + 4 or at.Y < -4 or at.Y > 66) then
					stand(player)
				end
			end
		end
	end)
	return self
end

return Corners
