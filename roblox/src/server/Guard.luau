-- Where a player really is. Roblox lets every device move its own body, so a changed one could jump across the street.
-- The rules follow the body, but no faster than a person can go over a longer time. Nobody is ever thrown out or pulled back for it:
-- after a pause in the connection the rules just catch up, so a bad connection costs nothing.
local Guard = {}
Guard.BANK = 90 -- studs that may come all at once: more than three seconds of running without a word from the device
Guard.MORE = 1.4 -- this much faster than walking is still fine
Guard.PULL = 95 -- studs a second more while dashing or being pulled
Guard.WAIT = 0.25 -- a place that is too far away must last this long: right after we move a body, old places can still come in
Guard.OUT = 14 -- studs beyond the street: nobody belongs there

-- p: the player in Sim, x and z: where the body is, walk: how fast they may walk, half: the size of the street.
-- Returns true when the body itself has to be put back to p.x, p.z
function Guard.move(p, x, z, dt, walk, half)
	if x ~= x or z ~= z or math.abs(x) == math.huge or math.abs(z) == math.huge then -- not a place at all
		return true
	end
	local pulled = (p.dash or 0) > 0 or p.pull or p.tug or p.put
	if pulled then
		p.fast = 0.6 -- also just after it: the device hears of it later than we do
	end
	p.fast = math.max(0, (p.fast or 0) - dt)
	p.bank = math.min(Guard.BANK, (p.bank or Guard.BANK) + (walk * Guard.MORE + (p.fast > 0 and Guard.PULL or 0)) * dt)
	local out = math.max(math.abs(x), math.abs(z)) > half + Guard.OUT
	p.out_ = out and (p.out_ or 0) + dt or 0
	if out then
		return p.out_ > 1
	end
	x, z = math.clamp(x, -half, half), math.clamp(z, -half, half)
	local dx, dz = x - p.x, z - p.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d <= p.bank then
		p.x, p.z, p.far = x, z, 0
		p.bank -= d
		return false
	end
	p.far = (p.far or 0) + dt
	if p.far > Guard.WAIT then
		p.x += dx / d * p.bank
		p.z += dz / d * p.bank
		p.bank = 0
	end
	return false
end

return Guard
