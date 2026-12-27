-- Rebuilds the smooth models from the files in the Mesh folder, using Roblox's EditableMesh.
-- Works in Studio straight away. In a published game the owner must be ID verified and switch on
-- Game Settings > Security > "Allow Mesh / Image APIs". If it is not allowed, Models.luau uses its part versions.
local AssetService = game:GetService("AssetService")
local Meshes = { on = false, why = nil, hold = {} } -- hold: [name] = true: in use somewhere else, so free leaves it alone
local ALIAS = { saw = "mower", boom = "boombox", mine = "banana", bowl = "ball", bird = "pigeon" }
local ready = {} -- [name/tint] = list of pieces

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

local function piece(q, tint)
	local b, p = unpack64(q.data), 6
	local nv, nf, nc = buffer.readu16(b, 0), buffer.readu16(b, 2), buffer.readu16(b, 4)
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		error("no memory left for meshes")
	end
	local colours, verts, normals, vc = table.create(nc), table.create(nv), table.create(nv), table.create(nv)
	for i = 1, nc do
		local r, g, l = buffer.readu8(b, p) / 255, buffer.readu8(b, p + 1) / 255, buffer.readu8(b, p + 2) / 255
		if tint then
			r, g, l = r * tint.R, g * tint.G, l * tint.B
		end
		colours[i] = mesh:AddColor(Color3.new(r, g, l), 1)
		p += 3
	end
	local k = q.half / 32000
	for i = 1, nv do
		verts[i] = mesh:AddVertex(Vector3.new(buffer.readi16(b, p) * k, buffer.readi16(b, p + 2) * k, buffer.readi16(b, p + 4) * k))
		normals[i] = mesh:AddNormal(Vector3.new(buffer.readi8(b, p + 6), buffer.readi8(b, p + 7), buffer.readi8(b, p + 8)).Unit)
		vc[i] = colours[buffer.readu16(b, p + 9) + 1]
		p += 11
	end
	for _ = 1, nf do
		local x, y, z = buffer.readu16(b, p) + 1, buffer.readu16(b, p + 2) + 1, buffer.readu16(b, p + 4) + 1
		local f = mesh:AddTriangle(verts[x], verts[y], verts[z])
		mesh:SetFaceNormals(f, { normals[x], normals[y], normals[z] })
		mesh:SetFaceColors(f, { vc[x], vc[y], vc[z] })
		p += 6
	end
	-- A copy with a fixed size takes far less memory
	local ok, small = pcall(function()
		return AssetService:CreateEditableMeshAsync(Content.fromObject(mesh), { FixedSize = true })
	end)
	if ok and small then
		mesh:Destroy()
		mesh = small
	end
	local part = AssetService:CreateMeshPartAsync(Content.fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.Material, part.Color = Enum.Material.SmoothPlastic, Color3.new(1, 1, 1)
	return part, mesh
end

-- Builds models by name, a few each frame. "car/e35d4a" makes one in that colour. Returns false if Roblox says no
-- `limit`: give up after this many seconds. Whatever is ready by then is used, the rest gets the simple version
-- One bad model does not spoil the rest: only that one gets the simple version
Meshes.failed = {} -- [name] = why
function Meshes.load(names, progress, limit)
	local last, good, bad = os.clock(), 0, 0
	local t0 = last
	for i, full in names do
		if limit and os.clock() - t0 > limit then
			Meshes.why = "this device needs too long"
			return good > 0
		end
		if not ready[full] then
			local name, hex = table.unpack(string.split(full, "/"))
			local file = script.Parent.Mesh:FindFirstChild(name)
			local ok, err = pcall(function()
				local list = {}
				if not file then
					error("there is no file for it")
				end
				for _, q in require(file) do
					local part, mesh = piece(q, hex and Color3.fromHex(hex))
					part.Name = name
					table.insert(list, { part = part, mesh = mesh, size = part.Size, at = Vector3.new(q.x, q.y, q.z), q = q })
				end
				ready[full] = list
				Meshes.on = true
				good += 1
			end)
			if not ok then
				Meshes.why = tostring(err)
				Meshes.failed[full] = Meshes.why
				bad += 1
				if bad >= 3 and good == 0 and not next(ready) then -- Roblox does not allow it at all
					return false
				end
			end
		end
		if progress then
			progress(i / #names)
		end
		if os.clock() - last > 0.02 then
			task.wait()
			last = os.clock()
		end
	end
	Meshes.on = next(ready) ~= nil
	return bad == 0 or good > 0
end

function Meshes.all(names)
	for _, k in names do
		if not ready[k] then
			return false
		end
	end
	return true
end

function Meshes.has(name)
	return ready[name] ~= nil
end

-- Lets go of models that the next street does not use
function Meshes.free(names, keep)
	for _, k in names do
		if ready[k] and not Meshes.hold[k] and not table.find(keep, k) then
			for _, e in ready[k] do
				e.part:Destroy()
				e.mesh:Destroy()
			end
			ready[k] = nil
		end
	end
end

-- A copy to place in the world, in the same shape Models.build returns
function Meshes.clone(name, scale, tint)
	local list = ready[tint and (ALIAS[name] or name) .. "/" .. tint or ALIAS[name] or name]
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
