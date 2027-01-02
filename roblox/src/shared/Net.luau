-- Packs positions into small buffers, so a hundred zombies fit in one unreliable message.
local Net = {}
local SIZE, MAX = 10, 88 -- bytes per thing, things per message (messages must stay under 1000 bytes)
local TAU = math.pi * 2

-- Each thing: id, kind (number), x, z, rot, a (0-255), s (size)
@native
function Net.pack(things)
	local out = {}
	for from = 1, math.max(1, #things), MAX do
		local n = math.min(MAX, #things - from + 1)
		local b = buffer.create(n * SIZE)
		for i = 0, n - 1 do
			local e, o = things[from + i], i * SIZE
			buffer.writeu16(b, o, e.id)
			buffer.writeu8(b, o + 2, e.kind)
			buffer.writei16(b, o + 3, math.clamp(math.round(e.x * 100), -32000, 32000))
			buffer.writei16(b, o + 5, math.clamp(math.round(e.z * 100), -32000, 32000))
			buffer.writeu8(b, o + 7, math.floor((e.rot or 0) % TAU / TAU * 255))
			buffer.writeu8(b, o + 8, math.clamp(math.floor(e.a or 0), 0, 255))
			buffer.writeu8(b, o + 9, math.clamp(math.floor((e.s or 1) * 20 + 0.5), 0, 255))
		end
		table.insert(out, b)
	end
	return out
end

function Net.each(b, fn)
	for o = 0, buffer.len(b) - SIZE, SIZE do
		fn(
			buffer.readu16(b, o),
			buffer.readu8(b, o + 2),
			buffer.readi16(b, o + 3) / 100,
			buffer.readi16(b, o + 5) / 100,
			buffer.readu8(b, o + 7) / 255 * TAU,
			buffer.readu8(b, o + 8),
			buffer.readu8(b, o + 9) / 20
		)
	end
end

return Net
