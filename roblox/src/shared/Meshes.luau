-- Rebuilds the smooth models from the files in the Mesh folder, using Roblox's EditableMesh.
-- Works in Studio straight away. In a published game the owner must be ID verified and switch on
-- Game Settings > Security > "Allow Mesh / Image APIs". If it is not allowed, Models.luau uses its part versions.
local AssetService = game:GetService("AssetService")
local Meshes = { on = false, why = nil, hold = {} } -- hold: [name] = true: in use somewhere else, so free leaves it alone
Meshes.keep = {} -- [name] = true: needed all the time, such as the zombies. Never thrown away
local ALIAS = { saw = "mower", boom = "boombox", mine = "banana", bowl = "ball", bird = "pigeon" }
-- A name that ends in "+" is the light version from the MeshLite folder (tools/lite.py): same joints, a quarter of the triangles
Meshes.light = false -- true: take the light version of everything that has one. Set once, before the first load
local ready = {} -- [name/tint] = list of pieces
local function real(full)
	if Meshes.light and string.sub(full, -1) ~= "+" and script.Parent.MeshLite:FindFirstChild((string.split(full, "/")[1])) then
		return full .. "+"
	end
	return full
end

local CODE = buffer.create(256)
for i = 1, 64 do
	buffer.writeu8(CODE, string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i), i - 1)
end
local function unpack64(s)
	local src, n = buffer.fromstring(s), #s
	local size = n // 4 * 3
	local out, o = buffer.create(size + 4), 0
	local read, put = buffer.readu8, buffer.writeu32
	for i = 0, n - 4, 4 do
		local v = read(CODE, read(src, i)) * 262144 + read(CODE, read(src, i + 1)) * 4096 + read(CODE, read(src, i + 2)) * 64 + read(CODE, read(src, i + 3))
		put(out, o, v // 65536 + (v // 256 % 256) * 256 + v % 256 * 65536)
		o += 3
	end
	return out
end

-- Roblox gives a phone very little room for meshes that can still be changed (about 8 of these at a time), so a finished mesh
-- is baked: Roblox stores it as plain content that can no longer be changed and that does not count towards that room.
-- The fast calls (BatchAdd and friends) and the baking are newer than the rest: without them the slow way is used
local FLY = 6 -- how many models are being made at the same time
local flying, fore = 0, 0 -- fore: how many callers want their models soon; quiet ones wait for them
Meshes.slice = 0.02 -- seconds of work in one frame. Smaller while you play
Meshes.baked, Meshes.loose = 0, 0 -- pieces that were baked, and pieces that were not
local last = 0
local function breathe()
	if os.clock() - last > Meshes.slice then
		task.wait()
		last = os.clock()
	end
end
local batch -- nil: not known yet
local function blank()
	for try = 1, 40 do
		local mesh = AssetService:CreateEditableMesh()
		if mesh then
			if batch == nil then
				batch = pcall(function()
					return mesh.BatchAdd
				end)
			end
			return mesh
		elseif flying <= 1 then
			break
		end
		task.wait() -- no room right now: another one is finished in a moment
	end
	error("no memory left for meshes")
end
local bake = true -- false once Roblox has said no for good
local function piece(q, tint)
	local b, p = unpack64(q.data), 6
	local nv, nf, nc = buffer.readu16(b, 0), buffer.readu16(b, 2), buffer.readu16(b, 4)
	local mesh = blank()
	local ok, part = pcall(function()
		local colours, verts, normals, vc = table.create(nc), table.create(nv), table.create(nv), table.create(nv)
		for i = 1, nc do
			local r, g, l = buffer.readu8(b, p) / 255, buffer.readu8(b, p + 1) / 255, buffer.readu8(b, p + 2) / 255
			if tint then
				r, g, l = r * tint.R, g * tint.G, l * tint.B
			end
			colours[i] = Color3.new(r, g, l)
			p += 3
		end
		local k = q.half / 32000
		for i = 1, nv do
			verts[i] = Vector3.new(buffer.readi16(b, p) * k, buffer.readi16(b, p + 2) * k, buffer.readi16(b, p + 4) * k)
			normals[i] = Vector3.new(buffer.readi8(b, p + 6), buffer.readi8(b, p + 7), buffer.readi8(b, p + 8)).Unit
			vc[i] = buffer.readu16(b, p + 9) + 1
			p += 11
		end
		if batch then
			colours = mesh:BatchAdd(Enum.MeshAttribute.Color, colours, table.create(nc, 1))
			breathe()
			verts = mesh:BatchAdd(Enum.MeshAttribute.Vertex, verts)
			breathe()
			normals = mesh:BatchAdd(Enum.MeshAttribute.Normal, normals)
			breathe()
			for from = 1, nf, 600 do -- a few hundred at a time: a whole house at once would be felt
				local n = math.min(600, nf - from + 1)
				local f, fn, fc = table.create(n), table.create(n), table.create(n)
				for i = 1, n do
					local x, y, z = buffer.readu16(b, p) + 1, buffer.readu16(b, p + 2) + 1, buffer.readu16(b, p + 4) + 1
					f[i], fn[i], fc[i] = { verts[x], verts[y], verts[z] }, { normals[x], normals[y], normals[z] }, { colours[vc[x]], colours[vc[y]], colours[vc[z]] }
					p += 6
				end
				f = mesh:BatchAdd(Enum.MeshAttribute.Face, f)
				mesh:BatchSetFaceAttributes(f, fn)
				mesh:BatchSetFaceAttributes(f, fc)
				breathe()
			end
		else
			for i = 1, nc do
				colours[i] = mesh:AddColor(colours[i], 1)
			end
			for i = 1, nv do
				verts[i], normals[i] = mesh:AddVertex(verts[i]), mesh:AddNormal(normals[i])
			end
			for i = 1, nf do
				local x, y, z = buffer.readu16(b, p) + 1, buffer.readu16(b, p + 2) + 1, buffer.readu16(b, p + 4) + 1
				local f = mesh:AddTriangle(verts[x], verts[y], verts[z])
				mesh:SetFaceNormals(f, { normals[x], normals[y], normals[z] })
				mesh:SetFaceColors(f, { colours[vc[x]], colours[vc[y]], colours[vc[z]] })
				p += 6
				if i % 200 == 0 then
					breathe()
				end
			end
		end
		local content
		if bake then
			local fine, result, made = pcall(function()
				return AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
			end)
			if fine and result == Enum.CreateContentResult.Success then
				content = made
			elseif not fine or result == Enum.CreateContentResult.PermissionDenied then
				bake = false
			end
		end
		if content then
			Meshes.baked += 1
			local out = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Automatic })
			mesh:Destroy()
			mesh = nil
			return out
		end
		-- Not baked. A copy with a fixed size takes less memory at least
		Meshes.loose += 1
		local fine, small = pcall(function()
			return AssetService:CreateEditableMeshAsync(Content.fromObject(mesh), { FixedSize = true })
		end)
		if fine and small then
			mesh:Destroy()
			mesh = small
		end
		return AssetService:CreateMeshPartAsync(Content.fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
	end)
	if not ok then
		if mesh then
			mesh:Destroy() -- or its room stays taken
		end
		error(part, 0)
	end
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.Material, part.Color = Enum.Material.SmoothPlastic, Color3.new(1, 1, 1)
	return part, mesh
end

-- Builds models by name, several at a time and a little in each frame. "car/e35d4a" makes one in that colour. Returns false if Roblox says no
-- `limit`: give up after this many seconds. Whatever is ready by then is used, the rest gets the simple version
-- `quiet`: nobody is waiting for these. They let all others go first
-- One bad model does not spoil the rest: only that one gets the simple version
Meshes.failed = {} -- [name] = why
local making = {} -- [name] = true: somebody is at it right now
local urgent = {} -- these first, see Meshes.first
local function make(full)
	local lite = string.sub(full, -1) == "+"
	local name, hex = table.unpack(string.split(lite and string.sub(full, 1, -2) or full, "/"))
	local file = script.Parent[lite and "MeshLite" or "Mesh"]:FindFirstChild(name)
	local list = {}
	local ok, err = pcall(function()
		if not file then
			error("there is no file for it")
		end
		for _, q in require(file) do
			local part, mesh = piece(q, hex and Color3.fromHex(hex))
			part.Name = name
			table.insert(list, { part = part, mesh = mesh, size = part.Size, at = Vector3.new(q.x, q.y, q.z), q = q })
		end
	end)
	if ok then
		ready[full] = list
		Meshes.failed[full] = nil
		Meshes.on = true
	else
		for _, e in list do -- half a zombie is no use
			e.part:Destroy()
			if e.mesh then
				e.mesh:Destroy()
			end
		end
		Meshes.why = tostring(err)
		Meshes.failed[full] = Meshes.why
	end
	return ok
end
function Meshes.first(names) -- a quiet load that is going on takes these next
	for i = #names, 1, -1 do
		table.insert(urgent, real(names[i]))
	end
end
function Meshes.load(names, progress, limit, quiet)
	local t0, good, bad, done, back = os.clock(), 0, 0, 0, 0 -- back: how many of those handed out are finished
	local late, refused = false, false
	if not quiet then
		fore += 1
	end
	local function one(full)
		while making[full] do -- another caller is making it
			task.wait()
		end
		if not ready[full] then
			making[full] = true
			flying += 1
			if make(full) then
				good += 1
			else
				bad += 1
				refused = bad >= 3 and good == 0 and not next(ready) -- Roblox does not allow it at all
			end
			flying -= 1
			making[full] = nil
		end
		back += 1
		done += 1
		if progress and not late then
			progress(math.min(1, done / #names))
		end
	end
	local asked = 0
	local function hand(full)
		asked += 1
		task.spawn(one, full)
	end
	for _, name in names do
		local full = real(name)
		while quiet and #urgent > 0 do
			local k = table.remove(urgent)
			if not ready[k] and not making[k] then
				while flying >= FLY or fore > 0 do
					task.wait()
				end
				hand(k)
			end
		end
		while (flying >= FLY or quiet and fore > 0) and not (limit and os.clock() - t0 > limit) do
			task.wait()
		end
		if limit and os.clock() - t0 > limit then
			late = true
			break
		elseif refused then
			break
		elseif ready[full] then
			done += 1
			if progress then
				progress(math.min(1, done / #names))
			end
		else
			hand(full)
			breathe()
		end
	end
	while back < asked and not late and not refused do -- the last ones are still on their way
		if limit and os.clock() - t0 > limit then
			late = true
		else
			task.wait()
		end
	end
	if not quiet then
		fore -= 1
	end
	if late then
		Meshes.why = "this device needs too long"
		return good > 0
	end
	Meshes.on = next(ready) ~= nil
	return not refused and (bad == 0 or good > 0)
end

function Meshes.all(names)
	for _, k in names do
		if not ready[real(k)] then
			return false
		end
	end
	return true
end

function Meshes.has(name)
	return ready[name] ~= nil or ready[name .. "+"] ~= nil
end

-- Lets go of models that the next street does not use
function Meshes.free(names, keep)
	for _, name in names do
		local k = real(name)
		if ready[k] and not Meshes.hold[name] and not Meshes.keep[name] and not table.find(keep, name) then
			for _, e in ready[k] do
				e.part:Destroy()
				if e.mesh then
					e.mesh:Destroy()
				end
			end
			ready[k] = nil
		end
	end
end

-- A copy to place in the world, in the same shape Models.build returns
-- lite: the light version if there is one. Whatever is there is used when the wanted one is not
function Meshes.clone(name, scale, tint, lite)
	local key = tint and (ALIAS[name] or name) .. "/" .. tint or ALIAS[name] or name
	local list = lite and ready[key .. "+"] or ready[key] or ready[key .. "+"]
	if not list then
		return nil
	end
	local out = { parts = {}, offs = {}, groups = {}, name = name, scale = scale, smooth = true }
	local rig = list[1].q.joint and { up = {}, rel = {}, off = {}, joint = {} } -- jointed: parents come first in the list
	for i, e in list do
		local p, q = e.part:Clone(), e.q
		if scale ~= 1 then
			p.Size = e.size * scale
		end
		out.parts[i], out.offs[i], out.groups[i] = p, CFrame.new(e.at * scale), q.roll and "roll" or ""
		if rig then
			local pivot, up = Vector3.new(table.unpack(q.pivot)) * scale, table.find(rig.joint, q.up)
			local from = up and Vector3.new(table.unpack(list[up].q.pivot)) * scale or Vector3.zero
			rig.joint[i], rig.up[i], rig.rel[i], rig.off[i] = q.joint, up or 0, CFrame.new(pivot - from), CFrame.new(e.at * scale - pivot)
		end
	end
	out.rig = rig or nil
	return out
end

return Meshes
