-- How much is drawn, so that the game runs on a cheap phone and still looks its best on a good computer, and the switches for comfort.
-- Level 3: everything. 2: light bodies, fewer shadows, zombies at the back move in every second picture. 1: no shadows or glow on the crowd,
-- the ones at the back in every third picture. "auto" measures how long a picture takes and changes the level by itself.
-- Nothing here touches the rules: where the zombies are and what they do is the server's business.
local GuiService = game:GetService("GuiService")
local Q = {
	level = 3, -- what is drawn now
	pick = 0, -- what the player chose: 0 by itself, or 1 to 3
	shake = true, -- may the picture shake? Never when calm is set
	calm = false,
	buzz = true, -- may the phone or the controller buzz?
	changed = nil, -- called after the level changed
}
local SLOW, FAST = 1 / 27, 1 / 50 -- seconds for one picture: slower than this is too slow (a phone that is held at 30 is fine), faster has room to spare
local BAD, GOOD = 3, 25 -- seconds it must last before something changes
local REST = 6 -- seconds after a change in which nothing is counted
Q.CROWD = 48 -- with more zombies than this, new ones get the light body, whatever the level
local top = 3 -- better than this is never tried by itself
local avg, slow, quick, rest = 1 / 60, 0, 0, REST
local fell = 0 -- how often it had to step down

local bloom
local function set(level)
	if Q.level ~= level then
		Q.level = level
		if Q.changed then
			Q.changed(level)
		end
	end
end
function Q.start(touch, glow)
	bloom = glow
	top = touch and 2 or 3 -- a phone never draws the heavy bodies: on its screen nobody can see the difference
	Q.level = top
	pcall(function() -- somebody who asked Roblox for less motion gets it here too
		Q.calm = GuiService.ReducedMotionEnabled
	end)
end
function Q.set(C) -- the saved choices: { pick, shake, buzz }
	if Q.pick ~= C.pick then
		Q.pick = C.pick
		slow, quick, rest, fell = 0, 0, REST, 0
		set(C.pick == 0 and top or C.pick)
	end
	Q.shake, Q.buzz = C.shake, C.buzz
end
-- Once for every picture. real: seconds since the last one, as Roblox measured it
function Q.frame(real, inRun)
	if real > 0.25 then -- back from another app, or Roblox was busy: says nothing about the phone
		rest = math.max(rest, 2)
		return
	end
	if rest > 0 then
		rest -= real
		avg = real
		return
	end
	avg += (real - avg) * 0.05
	if Q.pick ~= 0 or not inRun then
		return
	end
	slow = avg > SLOW and slow + real or math.max(0, slow - real)
	quick = avg < FAST and quick + real or 0
	if slow > BAD and Q.level > 1 then
		slow, quick, rest = 0, 0, REST
		fell += 1
		set(Q.level - 1)
	elseif quick > GOOD and Q.level < top and fell < 3 then -- going up and down all the time is worse than staying low
		slow, quick, rest = 0, 0, REST
		set(Q.level + 1)
	end
end
function Q.light(count) -- does a new zombie get the light body?
	return Q.level < 3 or count > Q.CROWD
end

-- ---------- What can be seen ----------
-- Returns a function: is anything of something `big` studs around this spot on the screen?
function Q.eye(camera)
	local cf, size = camera.CFrame, camera.ViewportSize
	local p, look, right, up = cf.Position, cf.LookVector, cf.RightVector, cf.UpVector
	local px, py, pz = p.X, p.Y, p.Z
	local lx, ly, lz, rx, rz, ux, uy, uz = look.X, look.Y, look.Z, right.X, right.Z, up.X, up.Y, up.Z
	local high = math.tan(math.rad(camera.FieldOfView / 2))
	local wide = high * size.X / math.max(1, size.Y)
	local edgeX, edgeY = math.sqrt(1 + wide * wide), math.sqrt(1 + high * high) -- the edge of the picture is slanted
	return function(x, z, big)
		local dx, dy, dz = x - px, big * 0.5 - py, z - pz
		local deep = dx * lx + dy * ly + dz * lz
		local a, b = dx * rx + dz * rz, dx * ux + dy * uy + dz * uz
		return deep > 0 and (a < 0 and -a or a) < deep * wide + big * edgeX and (b < 0 and -b or b) < deep * high + big * edgeY
	end
end
-- In how many pictures does a zombie that is `far` from the middle move once?
function Q.every(far, count)
	if Q.level == 3 or count <= 20 then
		return 1
	elseif avg < 1 / 42 then -- 60 pictures a second: half of that still looks smooth in a crowd
		return far > (Q.level == 2 and 12 or 7) and 2 or 1
	elseif Q.level == 2 then
		return far > 30 and 2 or 1
	end
	return far > 34 and 3 or far > 15 and 2 or 1
end

-- ---------- Shadows ----------
-- Small pieces never throw one: nobody can see it, and every piece with a shadow is drawn twice
local LARGE = { body = true, head = true, legL = true, legR = true, shinL = true, shinR = true }
function Q.shade(m, boss)
	if m.shade == Q.level or not m.rig then
		return
	end
	m.shade = Q.level
	for i, p in m.parts do
		local j = m.rig.joint[i]
		p.CastShadow = Q.level == 3 and (boss or LARGE[j]) or Q.level == 2 and (j == "body" or boss and LARGE[j]) or false
	end
end
function Q.street(folder) -- glow and lamps
	if bloom then
		bloom.Enabled = Q.level > 1
	end
	for _, o in folder and folder:GetDescendants() or {} do
		if o:IsA("PointLight") then
			o.Enabled = Q.level > 1
		elseif o:IsA("BasePart") and o.Transparency < 1 then
			if o:GetAttribute("Shade") == nil then
				o:SetAttribute("Shade", o.CastShadow)
			end
			o.CastShadow = Q.level > 1 and o:GetAttribute("Shade")
		end
	end
end
return Q
