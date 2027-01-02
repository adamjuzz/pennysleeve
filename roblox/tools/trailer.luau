-- Plays the game's own animation for tools/trailer.py and writes down where every piece is in every frame.
-- lune run tools/trailer IN.json OUT.json
-- IN: a list of { key, kind, id, size, fps, path = { { x, z, rot }, ... one for each frame }, acts = { { at, name, len } }, fall = { at, style }, dance, claw, glad, hurry }
--   all times are in frames and may be below 0. OUT: key -> { at = where each piece sits in the model, f = one list of pieces for each frame, 12 numbers each, or false }
local process, roblox, fs, serde = require("@lune/process"), require("@lune/roblox"), require("@lune/fs"), require("@lune/serde")
local F = require("../test/fake").new({})
local SH = F.place:GetService("ReplicatedStorage").Shared
local Models, D = F.use(SH.Models), F.use(SH.Data)
local Animate = F.use(F.place:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("Animate", true))
local CF = roblox.CFrame
local list, need, out = serde.decode("json", fs.readFile(process.args[1])), {}, {}
for _, a in list do
	if not table.find(need, a.kind) then
		table.insert(need, a.kind)
	end
end
assert(F.use(SH.Meshes).load(need))
local SUB, WARM = 3, 30 -- steps for each frame, frames to get going first
for _, a in list do
	local base = a.kind:gsub("%d$", "") -- another outfit, the same walk
	local m, n, fps = Models.build(a.kind, a.size, nil), #a.path, a.fps
	local big = D.FOES[base] and D.FOES[base].boss ~= nil
	local e = { m = m, kind = base, id = a.id, phase = a.id * 1.7, hp = 100, born = -99, v = 0, gone = 0, bank = 0, x = 0, z = 0, rot = 0, a = 0, dance = a.dance, lot = 0 }
	local function place(f) -- before the first frame it went on in the same way
		local function at(i)
			return a.path[math.clamp(i, 1, n)]
		end
		if f < 1 and n > 1 then
			local p, q = a.path[1], a.path[2]
			return p[1] + (q[1] - p[1]) * (f - 1), p[2] + (q[2] - p[2]) * (f - 1), p[3]
		end
		local i = math.floor(f)
		local p, q, u = at(i), at(i + 1), f - i
		return p[1] + (q[1] - p[1]) * u, p[2] + (q[2] - p[2]) * u, p[3] + (q[3] - p[3]) * u
	end
	local from = -WARM
	for _, k in a.acts or {} do
		from = math.min(from, math.floor(k[1]) - 20)
	end
	e.x, e.z, e.rot = place(from)
	local frames, offs, d, now, dt = {}, {}, nil, 0, 1 / fps / SUB
	for i in m.parts do
		local p = m.offs[i].Position / a.size
		offs[i] = { p.X, p.Y, p.Z }
	end
	for step = 1, (n - from) * SUB do
		now += dt
		local f = from + step / SUB
		local x, z, rot = place(f)
		local v = math.sqrt((x - e.x) ^ 2 + (z - e.z) ^ 2) / dt
		e.x, e.z, e.rot = x, z, rot
		e.v += (v - e.v) * math.min(1, dt * 8)
		e.gone += v * dt
		for _, k in a.acts or {} do
			if not k.did and f >= k[1] + 1 then
				k.did, e.act, e.actAt, e.actLen = true, k[2], now, k[3]
			end
		end
		if a.glad and f >= a.glad + 1 and not e.gladAt then
			e.gladAt = now
		end
		local J, at = {}, nil
		if a.fall and f >= a.fall[1] + 1 then
			d = d or { m = m, big = big, style = a.fall[2], f = e.f, t0 = now }
			at = Animate.fall(J, d, now - d.t0)
		elseif Animate.GAIT[base] then
			at = Animate.foe(J, e, now, dt, a.claw and f >= a.claw + 1 and 1 or 99)
		else
			at = Animate.thing(J, e, now)
		end
		if step % SUB == 0 and f >= 1 then
			if not at then
				frames[f] = false
				continue
			end
			local root, chain, row = CF.new(x, 0, z) * CF.Angles(0, rot, 0) * at, {}, {}
			for i in m.parts do
				local cf = root * m.offs[i]
				if m.rig then
					local w = (m.rig.up[i] == 0 and root or chain[m.rig.up[i]]) * m.rig.rel[i]
					if J[m.rig.joint[i]] then
						w *= J[m.rig.joint[i]]
					end
					chain[i], cf = w, w * m.rig.off[i]
				end
				row[i] = { cf:GetComponents() }
			end
			frames[f] = row
		end
	end
	out[a.key] = { at = offs, f = frames }
end
fs.writeFile(process.args[2], serde.encode("json", out))
