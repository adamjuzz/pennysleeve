--!optimize 2
-- How everything moves. Each function fills J (joint name -> CFrame) and returns how the whole model is moved.
-- Limbs hang straight down at rest: a negative angle swings them forward. Models face +Z.
--
-- Zombies work in three steps, once per frame:
--   1. A pose is written into P, a list of 27 numbers that belongs to the zombie (see "The pose" below).
--      walk() writes it for walking, ACTS for special moves, DANCES, rise() and claw() for the rest.
--      Feet are places on the ground, not angles.
--   2. When the zombie starts something else, the old pose fades out over a moment, so nothing ever jumps.
--   3. apply() bends hips and knees so that the feet get where they should be, and fills J.
-- While it walks, a foot that is down stays at one spot of the street until it is lifted again.
local Animate = {}
type Many = { [any]: any }
local sin, cos, min, max, abs, clamp, floor, pi = math.sin, math.cos, math.min, math.max, math.abs, math.clamp, math.floor, math.pi
local sqrt, exp, acos, atan2 = math.sqrt, math.exp, math.acos, math.atan2
local A, V, V3 = CFrame.Angles, CFrame.new, Vector3.new
local TAU = 2 * pi

-- Making a CFrame costs more than all the sums before it. Most joints only bend (x) and tilt (z), so those turns are kept
-- and used again, in steps that are too small to see
local TURNS, many = {} :: { [number]: CFrame }, 0
local function bend(x: number, z: number): CFrame
	local i, k = (x * 128 + 0.5) // 1, (z * 64 + 0.5) // 1
	local n = i * 1024 + k
	local cf = TURNS[n]
	if not cf then
		if many > 12000 then
			table.clear(TURNS)
			many = 0
		end
		cf = A(i / 128, 0, k / 64)
		TURNS[n] = cf
		many += 1
	end
	return cf
end

local SPOTS, several = {} :: { [number]: CFrame }, 0
local function shift(x: number, y: number, z: number): CFrame -- the same for where the hips are
	if z ~= 0 then
		return V(x, y, z)
	end
	local i, k = (x * 128 + 0.5) // 1, (y * 128 + 0.5) // 1
	local n = i * 4096 + k
	local cf = SPOTS[n]
	if not cf then
		if several > 12000 then
			table.clear(SPOTS)
			several = 0
		end
		cf = V(i / 128, k / 128, 0)
		SPOTS[n] = cf
		several += 1
	end
	return cf
end

-- amp: half a step, in leg lengths. knee: how high the feet come. lean: of the body. sway: from side to side.
-- arm, arm2: how high the arms are held. fore: elbows. wild: how much they swing. limp: one leg drags.
-- hop: up in the air between two steps. wide: feet and arms apart. heavy: sinks into every step. two: jumps with both feet
local GAIT = {
	walker = { amp = 0.6, knee = 0.75, lean = 0.2, sway = 0.13, arm = -1.15, arm2 = -0.75, fore = -0.35, wild = 0.22, limp = 0.4, head = 0.16, mirror = true },
	runner = { amp = 0.74, knee = 1.7, lean = 0.5, sway = 0.05, arm = -0.1, arm2 = -0.1, fore = -1.45, wild = 1.0, limp = 0, head = 0.05, hop = 0.42 },
	brute = { amp = 0.6, knee = 0.7, lean = 0.3, sway = 0.2, arm = -0.3, arm2 = -0.3, fore = -0.5, wild = 0.5, limp = 0, head = 0.08, wide = 0.3, heavy = 0.14 },
	spitter = { amp = 0.5, knee = 0.6, lean = -0.02, sway = 0.15, arm = -0.45, arm2 = -0.45, fore = -1.5, wild = 0.12, limp = 0.1, head = 0.12, wide = 0.3, heavy = 0.06 },
	bomber = { amp = 0.72, knee = 1.3, lean = 0.14, sway = 0.14, arm = -2.75, arm2 = -2.75, fore = -0.35, wild = 0.3, limp = 0, head = 0.18, wide = 0.35, hop = 0.35 },
	foreman = { amp = 0.6, knee = 0.75, lean = 0.16, sway = 0.12, arm = -0.3, arm2 = -0.6, fore = -0.8, wild = 0.5, limp = 0, head = 0.07, wide = 0.2, heavy = 0.13 },
	tyreking = { amp = 0.52, knee = 0.6, lean = 0.08, sway = 0.24, arm = -0.3, arm2 = -0.3, fore = -0.9, wild = 0.4, limp = 0, head = 0.07, wide = 0.45, heavy = 0.12 },
	lid = { amp = 0.5, knee = 0.6, lean = 0.26, sway = 0.08, arm = -0.55, arm2 = -0.2, fore = -1.0, wild = 0.1, limp = 0, head = 0.06, wide = 0.1, heavy = 0.1 },
	mole = { amp = 0.66, knee = 0.8, lean = 0.36, sway = 0.18, arm = -1.0, arm2 = -1.0, fore = -0.5, wild = 0.4, limp = 0, head = 0.14, wide = 0.25 },
	coach = { amp = 0.62, knee = 1.6, lean = 0.05, sway = 0.06, arm = -0.35, arm2 = -0.35, fore = -1.5, wild = 0.7, limp = 0, head = 0.08, hop = 0.32 },
	frost = { amp = 0.5, knee = 0.5, lean = 0.04, sway = 0.28, arm = -0.45, arm2 = -0.45, fore = -0.6, wild = 0.35, limp = 0, head = 0.1, wide = 0.5, heavy = 0.1 },
	gran = { amp = 0.4, knee = 0.45, lean = 0.42, sway = 0.12, arm = -0.7, arm2 = -1.2, fore = -0.9, wild = 0.25, limp = 0.15, head = 0.1 },
	cook = { amp = 0.52, knee = 0.6, lean = -0.05, sway = 0.18, arm = -0.4, arm2 = -1.4, fore = -1.1, wild = 0.2, limp = 0, head = 0.1, wide = 0.2, heavy = 0.08 },
	frog = { amp = 0.8, knee = 1.0, lean = 0.3, sway = 0, arm = -0.5, arm2 = -0.5, fore = -0.8, wild = 0.4, limp = 0, head = 0.1, wide = 0.4, two = 1.1 },
	sheet = { amp = 0.42, knee = 0.4, lean = 0.05, sway = 0.22, arm = -1.5, arm2 = -1.5, fore = -0.3, wild = 0.2, limp = 0, head = 0.14, wide = 0.25 },
	captain = { amp = 0.55, knee = 0.6, lean = 0, sway = 0.26, arm = -0.4, arm2 = -0.7, fore = -0.8, wild = 0.35, limp = 0.35, head = 0.1, wide = 0.25, heavy = 0.1 },
	queen = { amp = 0.55, knee = 0.8, lean = 0.02, sway = 0.2, arm = -0.6, arm2 = -0.6, fore = -1.2, wild = 0.3, limp = 0, head = 0.12, wide = 0.1, hop = 0.12 },
	professor = { amp = 0.62, knee = 1.0, lean = 0.26, sway = 0.1, arm = -0.9, arm2 = -0.9, fore = -1.0, wild = 0.45, limp = 0, head = 0.2, wide = 0.15 },
	mayor = { amp = 0.48, knee = 0.45, lean = -0.12, sway = 0.22, arm = -0.3, arm2 = -0.6, fore = -0.6, wild = 0.3, limp = 0, head = 0.06, wide = 0.35, heavy = 0.12 },
	trench = { amp = 0.42, knee = 0.45, lean = 0.02, sway = 0.24, arm = -0.6, arm2 = -0.4, fore = -0.9, wild = 0.2, limp = 0, head = 0.22, wide = 0.12 },
	nurse = { amp = 0.55, knee = 0.9, lean = 0.12, sway = 0.1, arm = -0.6, arm2 = -0.3, fore = -0.9, wild = 0.4, limp = 0, head = 0.12, hop = 0.12 },
	dj = { amp = 0.55, knee = 0.7, lean = -0.04, sway = 0.18, arm = -0.6, arm2 = -0.6, fore = -1.1, wild = 0.4, limp = 0, head = 0.16, wide = 0.3, hop = 0.2 },
	ringmaster = { amp = 0.62, knee = 1.5, lean = -0.1, sway = 0.08, arm = -0.5, arm2 = -0.6, fore = -0.8, wild = 0.6, limp = 0, head = 0.1, wide = 0.1, hop = 0.16 },
	courier = { amp = 0.74, knee = 1.5, lean = 0.36, sway = 0.06, arm = -0.3, arm2 = -0.9, fore = -1.2, wild = 0.6, limp = 0, head = 0.1, hop = 0.35 },
	trolley = { amp = 0.62, knee = 0.8, lean = 0.34, sway = 0.05, arm = -1.15, arm2 = -1.15, fore = -0.25, wild = 0.03, limp = 0, head = 0.1 },
	paster = { amp = 0.55, knee = 0.6, lean = 0.05, sway = 0.15, arm = -0.15, arm2 = -0.9, fore = -0.5, wild = 0.25, limp = 0, head = 0.14, wide = 0.1 },
	washer = { amp = 0.55, knee = 0.7, lean = 0.08, sway = 0.13, arm = -1.5, arm2 = -1.5, fore = -0.5, wild = 0.08, limp = 0, head = 0.12, wide = 0.6, hop = 0.12 },
	ladder = { amp = 0.52, knee = 0.6, lean = 0.2, sway = 0.13, arm = -0.3, arm2 = -0.8, fore = -0.6, wild = 0.35, limp = 0.15, head = 0.1, heavy = 0.08 },
	hush = { amp = 0.36, knee = 0.3, lean = -0.05, sway = 0.03, arm = -0.15, arm2 = -0.5, fore = -1.1, wild = 0.06, limp = 0, head = 0.16 },
	gong = { amp = 0.48, knee = 0.5, lean = 0.04, sway = 0.22, arm = -0.35, arm2 = -0.6, fore = -0.7, wild = 0.3, limp = 0, head = 0.08, wide = 0.25, heavy = 0.12 },
	purl = { amp = 0.52, knee = 0.55, lean = 0.02, sway = 0.26, arm = -0.55, arm2 = -0.55, fore = -0.9, wild = 0.35, limp = 0, head = 0.12, wide = 0.35, heavy = 0.08 },
	suds = { amp = 0.48, knee = 0.6, lean = -0.05, sway = 0.2, arm = -0.45, arm2 = -0.45, fore = -0.9, wild = 0.35, limp = 0, head = 0.1, wide = 0.4, heavy = 0.1 },
	mutt = { amp = 0.46, knee = 1, lean = 0, sway = 0, arm = 0, arm2 = 0, fore = 0, wild = 0, limp = 0, head = 0.1 }, -- on four legs: see OWN
	gobbler = { amp = 0.48, knee = 0.8, lean = 0.05, sway = 0, arm = 0, arm2 = 0, fore = -0.15, wild = 0.1, limp = 0, head = 0, wide = 0.1, two = 0.9 },
	lamppost = { amp = 0.5, knee = 0.45, lean = 0.04, sway = 0.08, arm = -0.2, arm2 = -0.35, fore = -0.4, wild = 0.3, limp = 0.1, head = 0.06, heavy = 0.08 },
	angler = { amp = 0.55, knee = 0.65, lean = 0.08, sway = 0.12, arm = -0.3, arm2 = -0.7, fore = -0.6, wild = 0.25, limp = 0, head = 0.12, wide = 0.15 },
	heap = { amp = 0.5, knee = 0.55, lean = 0.16, sway = 0.26, arm = -0.35, arm2 = -0.35, fore = -0.6, wild = 0.4, limp = 0, head = 0.1, wide = 0.45, heavy = 0.14 },
	floaty = { amp = 0.58, knee = 0.8, lean = 0.2, sway = 0.16, arm = -1.0, arm2 = -0.6, fore = -0.4, wild = 0.35, limp = 0.2, head = 0.16 }, -- see OWN
	oak = { amp = 0.58, knee = 0.45, lean = 0.08, sway = 0.14, arm = -0.6, arm2 = -0.45, fore = -0.75, wild = 0.16, limp = 0.1, head = 0.12, wide = 0.1, heavy = 0.14, sole = 0.6 },
	slobber = { amp = 0.5, knee = 0.9, lean = 0.12, sway = 0, arm = -0.35, arm2 = -0.35, fore = -0.6, wild = 0.35, limp = 0, head = 0.08, wide = 0.05, two = 0.6, sole = 0.5 },
}
Animate.GAIT = GAIT

-- ---------- Curves ----------
local function ease(u: number) -- slow, fast, slow
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end
local function speedup(u: number) -- faster and faster
	u = clamp(u, 0, 1)
	return u * u
end
local function snap(u: number) -- fast, a little too far, and back
	u = clamp(u, 0, 1) - 1
	return 1 + u * u * (2.4 * u + 1.4)
end
local function mix(a: number, b: number, u: number)
	return a + (b - a) * u
end
local function shock(t: number) -- shakes after a blow that landed at 0
	return t > 0 and t < 0.6 and exp(-9 * t) * cos(t * 27) or 0
end
local function bump(t: number, len: number) -- up and down again, once
	return t > 0 and t < len and sin(t / len * pi) or 0
end

-- ---------- The pose ----------
-- Arms: forwards/back, turn, out. Then the elbow. Body and head: nod, turn, tilt.
-- X, Y, Z: where the hips are, compared with standing still. L and R: feet, sideways (out), up, forwards.
-- AIR: 1 when the feet go up with the hips. SQ: the body sinks into the hips and the head into the shoulders.
local ALX, ALY, ALZ, FL, ARX, ARY, ARZ, FR = 1, 2, 3, 4, 5, 6, 7, 8
local BX, BY, BZ, HX, HY, HZ, JAW = 9, 10, 11, 12, 13, 14, 15
local X, Y, Z, YAW, LX, LY, LZ, RX, RY, RZ, AIR, SQ = 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27
local N = 27
local P: { number } = table.create(N, 0) -- the pose of the zombie whose turn it is

local function rest(wide: number)
	for i = 1, N do
		P[i] = 0
	end
	P[LX], P[RX] = wide, wide
end
local function arms(l: number, r: number, fl: number, fr: number, out: number?, twist: number?)
	P[ALX], P[ARX], P[FL], P[FR] = l, r, fl, fr
	P[ALZ], P[ARZ], P[ALY], P[ARY] = out or 0, out or 0, twist or 0, twist or 0
end
local function body(x: number, y: number, z: number)
	P[BX], P[BY], P[BZ] = x, y, z
end
local function head(x: number, y: number, z: number, jaw: number?)
	P[HX], P[HY], P[HZ], P[JAW] = x, y, z, jaw or 0
end
local function hip(x: number, y: number, z: number)
	P[X], P[Y], P[Z] = x, y, z
end
local function feet(l: number, r: number, ly: number?, ry: number?)
	P[LZ], P[RZ], P[LY], P[RY] = l, r, ly or 0, ry or 0
end
local function to(i: number, v: number, u: number) -- part of the way to a value
	P[i] += (v - P[i]) * u
end

-- What a zombie remembers between two frames
local function fresh(e: any)
	local id = e.id or 0
	local function dice(n)
		return (sin(id * 12.9898 + n * 78.233) * 43758.5453) % 1
	end
	return {
		P = table.create(N, 0), D = table.create(N, 0), state = "", at = -9, len = 0.2,
		x = e.x or 0, z = e.z or 0, rot = e.rot or 0, v = 0, slow = 0, w = dice(1), far = 0, turn = 0,
		L = { on = true, x = 0, z = 0, ox = 0, oz = 0 }, R = { on = true, x = 0, z = 0, ox = 0, oz = 0 }, walks = false,
		S = { 0, 0, 0, 0, 0, 0, 0, 0 }, reach = 0, r1 = dice(2), r2 = dice(3), r3 = dice(4), flip = dice(5) < 0.5,
		hip = 0.4, leg = 1.6, L1 = 0.8, L2 = 0.8, toe = 0.4, heel = 0.25, toeL = 1, heelL = 1, toeA = 0, heelA = 0, sr = 0, cr = 1,
		bodyY = 1.6, armX = 1, armY = 1.45, armZ = 0, upper = 0.8, fore = 1.4, back = 0.7, front = 0.9, rels = nil :: any, kind = e.kind, paws = nil :: any, foreX = 1, legZ = 0, popped = false, high = 0, tipL = 0, tipR = 0, side = 1, m = nil, jaw = false, drum = 0, J = {}, K = {}, odd = true, kept = false, owed = 0, move = CFrame.identity,
	}
end
local function measure(f: any, m: any, sole: number?) -- how long are the legs of this one? sole: how long the front of its feet is, in leg lengths
	f.m = m
	local g, s = m.rig, m.scale
	if not g then
		return
	end
	local l, k = table.find(g.joint, "legL"), table.find(g.joint, "shinL")
	if l and k then
		local a, b = g.rel[l].Position, g.rel[k].Position
		f.hip, f.leg, f.L1, f.legZ = a.X / s, a.Y / s, -b.Y / s, a.Z / s
		f.L2 = f.leg - f.L1
		f.toe, f.heel = f.leg * (sole or 0.27), f.leg * 0.17
		f.toeL, f.heelL = sqrt(f.L2 ^ 2 + f.toe ^ 2), sqrt(f.L2 ^ 2 + f.heel ^ 2)
		f.toeA, f.heelA = atan2(f.toe, f.L2), -atan2(f.heel, f.L2)
	end
	f.jaw = table.find(g.joint, "jaw") ~= nil
	local b, arm, fore = table.find(g.joint, "body"), table.find(g.joint, "armL"), table.find(g.joint, "foreL")
	if b and arm and fore then
		local q, o = g.rel[arm].Position, g.off[b].Position
		f.bodyY, f.armX, f.armY, f.armZ = g.rel[b].Position.Y / s, q.X / s, q.Y / s, q.Z / s
		f.foreX = f.armX + g.rel[fore].Position.X / s
		f.upper, f.fore = -g.rel[fore].Position.Y / s, (m.parts[fore].Size.Y * 0.5 - g.off[fore].Position.Y) / s
		f.fore = min(f.fore, f.upper * 2.4) -- without what it holds
		local other = table.find(g.joint, "foreR") or fore
		f.tipL, f.tipR = m.parts[fore].Size.Z * 0.5 + g.off[fore].Position.Z, m.parts[other].Size.Z * 0.5 + g.off[other].Position.Z -- how far something in the hand sticks out
		f.tipL, f.tipR = f.tipL > f.upper * 1.6 * s and f.tipL / s or 0, f.tipR > f.upper * 1.6 * s and f.tipR / s or 0
		local deep = m.parts[b].Size.Z * 0.5
		f.back, f.front = (deep - o.Z) / s, (deep + o.Z) / s
		f.rels = { g.rel[b], g.rel[arm], g.rel[fore], g.rel[table.find(g.joint, "armR") or arm], g.rel[table.find(g.joint, "foreR") or fore] }
	end
end

-- Springs, for everything that swings on afterwards. Stable however long a frame takes
local function spring(S: any, i: number, goal: number, stiff: number, damp: number, dt: number)
	local v = (S[i + 1] + dt * stiff * (goal - S[i])) / (1 + dt * damp + dt * dt * stiff)
	S[i + 1] = v
	S[i] += v * dt
	return S[i]
end
-- The same for the zombies: what depends only on the time is worked out once per frame. push = dt * stiff, hold = the division
local function pull(S: any, i: number, goal: number, push: number, hold: number, dt: number)
	local at = S[i]
	local v = (S[i + 1] + push * (goal - at)) * hold
	S[i + 1], S[i] = v, at + v * dt
end

-- ---------- From pose to joints ----------
-- Two bones, a and b long, from the hip to a point `down` below and `on` in front of it: which way each of them points
local function leg(f: any, P: { number }, side: number, i: number) -- i: where in P this foot is
	local a, b, turn = f.L1, f.L2, 0
	local tilt = (P[i] - P[X] * side) / (a + b * 0.5)
	if tilt > 0.7 or tilt < -0.7 then
		tilt = tilt > 0 and 0.7 or -0.7
	end
	local on, down = P[i + 2] - P[Z], f.leg + P[Y] * (1 - P[AIR]) - P[i + 1]
	a *= 1 - tilt * tilt * 0.5
	local over = down - b
	if on > 0 and on * on + over * over > a * a then -- too far in front to stand flat: the heel comes down first
		on, b, turn = on - f.heel, f.heelL, f.heelA
	else -- the heel comes up: it stands on its toes
		on, b, turn = on + f.toe, f.toeL, f.toeA
	end
	local far, long, more = on * on + down * down, (a + b) * 0.9999, a * a - b * b
	if far > long * long then
		far = long * long
	elseif far < 0.1 then
		far = 0.1
	end
	local d = 2 * sqrt(far)
	local knee = acos((far + more) / (a * d))
	local up, low = atan2(-on, down) - knee, knee + acos((far - more) / (b * d)) + turn
	if low < 0 or low > 2.6 then
		low = low < 0 and 0 or 2.6
	end
	tilt *= side
	local z, z2 = (tilt * 64 + 0.5) // 1, (tilt * -32 + 0.5) // 1
	return TURNS[(up * 128 + 0.5) // 1 * 1024 + z] or bend(up, tilt), TURNS[(low * 128 + 0.5) // 1 * 1024 + z2] or bend(low, tilt * -0.5)
end

-- A hand that would go into the street stops on top of it: the shoulder gives way. i: where in P this arm is
local function hand(f: any, P: { number }, side: number, i: number)
	local x, y, z = f.armX * side, f.armY, f.armZ
	local tip = side == 1 and f.tipL or f.tipR
	if tip > 0 then -- a wrench or a stick must not point into the ground either: the elbow holds it level
		local over = P[i] + P[BX] + P[i + 3] - 0.1
		if over > 0 then
			P[i + 3] -= over
		end
	end
	local by, bz, bx = P[BY], P[BZ], P[BX]
	local sz, cz = sin(bz), cos(bz)
	local high = f.bodyY + P[Y] - P[SQ] + (x * sz + y * cz) * cos(bx) - (z * cos(by) - (x * cz - y * sz) * sin(by)) * sin(bx) -- of the shoulder
	local fore, long = P[i + 3], f.fore
	local down, on = (f.upper + long * cos(fore)) * cos(P[i + 2] + bz * side), -long * sin(fore)
	local far, off = sqrt(down * down + on * on), atan2(on, down)
	local at = P[i] + bx - off
	local room = high - 0.12
	if far * cos(at) > room then
		local want = acos(clamp(room / far, -1, 1))
		P[i] = (at > 0.7 and want or -want) + off - bx -- in front, unless the arm is far behind
	end
end
local function apply(J: Many, f: any, s: number, again: boolean) -- again: legs only, the rest stays as it was in the last frame
	local P, K = P, f.K
	J.legL, J.shinL = leg(f, P, 1, LX)
	J.legR, J.shinR = leg(f, P, -1, RX)
	if again then
		J.armL, J.armR, J.foreL, J.foreR, J.body, J.head = K[1], K[2], K[3], K[4], K[5], K[6]
		return shift(P[X] * s, P[Y] * s, P[Z] * s)
	end
	if not f.paws and (P[BX] > 0.4 or P[Y] < -0.3 or f.tipL + f.tipR > 0 and f.state ~= "walk" and f.state ~= "rise") then
		hand(f, P, 1, ALX)
		hand(f, P, -1, ARX)
	end
	local y, y2, fl, fr = P[ALY], P[ARY], P[FL], P[FR]
	local armL = abs(y) > 0.01 and A(P[ALX], y, P[ALZ]) or bend(P[ALX], P[ALZ])
	local armR = abs(y2) > 0.01 and A(P[ARX], -y2, -P[ARZ]) or bend(P[ARX], -P[ARZ])
	local foreL, foreR = TURNS[(fl * 128 + 0.5) // 1 * 1024] or bend(fl, 0), TURNS[(fr * 128 + 0.5) // 1 * 1024] or bend(fr, 0)
	local sq, chest, top = P[SQ], A(P[BX], P[BY], P[BZ]), A(P[HX], P[HY], P[HZ])
	if abs(sq) > 0.015 then
		chest += V3(0, -sq * s, 0)
		top += V3(0, -sq * 0.8 * s, 0)
	end
	J.armL, J.armR, J.foreL, J.foreR, J.body, J.head = armL, armR, foreL, foreR, chest, top
	K[1], K[2], K[3], K[4], K[5], K[6] = armL, armR, foreL, foreR, chest, top
	if f.jaw and P[JAW] > 0.03 then
		J.jaw = bend(min(P[JAW], 1.29), 0) -- on a slow phone hits pile up
	end
	local yaw = P[YAW]
	if abs(yaw) > 0.002 then
		return A(0, yaw, 0) + V3(P[X] * s, P[Y] * s, P[Z] * s)
	end
	return shift(P[X] * s, P[Y] * s, P[Z] * s)
end

-- ---------- Walking ----------
-- One foot. u: where it is in its cycle, 0 to 1, on the ground until `down`. land: where it comes down, in front of the hips
local function foot(f: any, P: { number }, q: any, i: number, side: number, u: number, down: number, land: number, wide: number, lift: number, s: number, sr: number, cr: number)
	local x, z = f.x, f.z
	if u < down then
		if not q.on then -- touches the ground: from now on it stays there
			q.on = true
			local lx, lz = (f.hip + wide) * side, land * (1 - 2 * u / down)
			q.x, q.z = x + (lx * cr + lz * sr) * s, z + (lz * cr - lx * sr) * s
		end
		local dx, dz = (q.x - x) / s, (q.z - z) / s
		local out, on = (dx * cr - dz * sr) * side - f.hip, dx * sr + dz * cr
		local far = f.leg * 0.98
		if abs(on) > far or out > far * 0.6 or out < -f.hip * 1.3 then -- further than the leg is long: it drags along
			on, out = clamp(on, -far, far), clamp(out, -f.hip * 1.3, far * 0.6)
			local lx = (out + f.hip) * side
			q.x, q.z = x + (lx * cr + on * sr) * s, z + (on * cr - lx * sr) * s
		end
		P[i], P[i + 1], P[i + 2] = out, 0, on
	else
		if q.on then
			q.on = false
			q.ox, q.oz = P[i], P[i + 2]
		end
		local t = (u - down) / (1 - down)
		local k = t * t * (3 - 2 * t)
		P[i], P[i + 1], P[i + 2] = mix(q.ox, wide, k), lift * sin(pi * t * (1.5 - 0.5 * t)), mix(q.oz, land, k)
	end
end

-- How high the hips can be while a foot still gets to where it is
local function reach(f: any, on: number, up: number)
	local far = abs(on) - (on > 0 and f.heel or f.toe) - 0.06
	local long = f.L1 + (on > 0 and f.heelL or f.toeL)
	return (far > 0 and sqrt(max(0.1, long * long - far * far)) or long) * 0.985 + up - f.leg
end

local STYLE = {}
local function walk(e: any, f: any, p: any, s: number, now: number, dt: number, dash: boolean, again: boolean)
	local P = P
	local v = f.v
	local speed, size = abs(v) / s, f.leg
	local go, S = clamp(speed / 2.2, 0, 1), f.S
	local sr, cr = f.sr, f.cr
	if not f.walks then -- the feet are where the last move left them
		f.walks = true
		for n = 1, 2 do
			local q, i, side = n == 1 and f.L or f.R, n == 1 and LX or RX, n == 1 and 1 or -1
			local lx, lz = (f.hip + P[i]) * side, P[i + 2]
			q.on, q.x, q.z = true, f.x + (lx * cr + lz * sr) * s, f.z + (lz * cr - lx * sr) * s
		end
	end
	-- Long steps and little time on the ground when it is fast
	local half = p.amp * size * mix(0.4, 1, clamp(speed / (size * 3.4), 0, 1))
	local down = p.two and 0.42 or mix(0.63, 0.36, clamp(speed / (size * 7.5), 0, 1))
	if dash then
		half, down = size * 0.8, 0.36
	end
	local more = (f.far / s + abs(f.turn) * f.hip) / (2 * half / down)
	local wide = (p.wide or 0) * 0.4
	if speed < 0.8 and (not f.L.on or not f.R.on or abs(P[LZ]) > size * 0.24 or abs(P[RZ]) > size * 0.24 or abs(P[LX] - wide) > size * 0.2 or abs(P[RX] - wide) > size * 0.2) then
		more = max(more, dt * 1.5) -- stands still with one foot in front: puts it back
	end
	f.w = (f.w + min(more, dt * 4.6)) % 1
	local w = f.w
	local a = w * TAU
	local flip = p.mirror and f.flip
	local lim = p.limp
	local land, lift = half * (v < 0 and -1 or 1) * go, p.knee * 0.25 * size * (0.45 + 0.55 * go)
	local L, R, w2, x, z = f.L, f.R, p.two and w or (w + 0.5) % 1, f.x, f.z
	local fit, sk, ck = true, sr / s, cr / s
	if L.on and w < down then -- it stands: all it takes is where that spot is, seen from here
		local dx, dz = L.x - x, L.z - z
		local out, on = dx * ck - dz * sk - f.hip, dx * sk + dz * ck
		P[LX], P[LY], P[LZ] = out, 0, on
		fit = on < size * 0.98 and on > size * -0.98 and out < size * 0.588 and out > f.hip * -1.3
	end
	if not fit or not L.on or w >= down then
		foot(f, P, L, LX, 1, w, down, flip and land * (1 - lim * 0.5) or land, wide, flip and lift * (1 - lim) or lift, s, sr, cr)
	end
	fit = true
	if R.on and w2 < down then
		local dx, dz = R.x - x, R.z - z
		local out, on = dz * sk - dx * ck - f.hip, dx * sk + dz * ck
		P[RX], P[RY], P[RZ] = out, 0, on
		fit = on < size * 0.98 and on > size * -0.98 and out < size * 0.588 and out > f.hip * -1.3
	end
	if not fit or not R.on or w2 >= down then
		foot(f, P, R, RX, -1, w2, down, flip and land or land * (1 - lim * 0.5), wide, flip and lift or lift * (1 - lim), s, sr, cr)
	end
	local idle = now * 1.7 + e.phase
	local i1, i6 = sin(idle), sin(idle * 0.6)
	-- Everything here goes with the step, a bit earlier or later. cos(a - 0.15) is 0.989 cos(a) + 0.149 sin(a), and so on: two sines are enough
	local sa, ca = sin(a) * go, cos(a) * go
	local s2, c2 = 0, 0
	if go > 0 then
		s2, c2 = 2 * sa * ca / go, (ca * ca - sa * sa) / go
	end
	-- Left foot in front: f1 is 1. Right foot in front: -1. Left foot carries: side is 1
	local f1, side = 0.989 * ca + 0.149 * sa, 0.969 * sa + 0.247 * ca
	local beat = 0.878 * c2 + 0.479 * s2 -- highest when a foot has just come down
	local hop, y = p.hop or 0, 0
	if p.two then -- up with both feet
		local t = (w - down) / (1 - down)
		y = (t > 0 and 4 * t * (1 - t) * p.two or -0.34 * sin(w / down * pi) * size) * go - 0.1 * size
	else
		y = -size * (0.02 + go * (0.015 + half / size * 0.07)) + (hop > 0 and hop * 0.5 * (0.939 * c2 - 0.343 * s2) or -(p.heavy or 0.05) * beat)
	end
	local lz, rz, long = P[LZ], P[RZ], size * 0.4 -- a long step brings the hips down, so that no foot has to slide
	if lz > long or lz < -long then
		y = min(y, reach(f, lz, P[LY]))
	end
	if rz > long or rz < -long then
		y = min(y, reach(f, rz, P[RY]))
	end
	-- The body: shoulders turn against the hips, and it leans over the foot that carries
	local twist, sway = f1 * (0.14 + p.wild * 0.22), p.sway
	local limp = lim > 0 and max(0, flip and side or -side) * lim or 0
	hip(side * sway * 0.75 + i6 * 0.05 * (1 - go), y - limp * 0.22, 0)
	if again then
		return a, go
	end
	P[YAW], P[AIR], P[SQ] = 0, 0, 0
	local acc, tilt, lag = S[1], S[3], clamp(S[5] - S[1], -0.7, 0.7)
	local lean, heavy = p.lean, p.heavy or 0.03
	body(lean * (0.45 + 0.55 * go) + acc + limp * 0.16 + i1 * 0.025 + beat * heavy * 0.6, twist, -side * sway + tilt - limp * (flip and 0.14 or -0.14) + i6 * 0.03 * (1 - go))
	-- The head follows a moment later
	local wild, turn = p.wild, p.head
	head(-lean * 0.75 - acc * 0.5 - lag * 0.9 + (0.07 * c2 + 0.998 * s2) * 0.07 - i6 * 0.05, -(0.622 * ca + 0.783 * sa) * (0.12 + wild * 0.17) + sin(idle * 0.45) * turn, ((0.878 * sa - 0.479 * ca) * sway * 0.75 + i6 * turn * 0.6) - tilt * 0.6, 0.1 + abs(i1) * 0.12 + max(0, beat) * 0.1)
	-- The arms: shoulder first, then the elbow
	local l, l2 = 0.939 * ca + 0.343 * sa, 0.454 * ca + 0.891 * sa
	local slack = lag * 1.3 + acc * 0.6
	local up, up2 = p.arm, p.arm2
	if flip then
		up, up2 = up2, up
	end
	arms(up + l * wild + i1 * 0.05 + slack, up2 - l * wild - i6 * 0.05 + slack, p.fore + l2 * wild * 0.45 - lag * 0.5, p.fore - l2 * wild * 0.45 - lag * 0.5, (p.wide or 0.06) + abs(lag) * 0.3)
	P[ALZ] += max(0, -tilt) * 0.8
	P[ARZ] += max(0, tilt) * 0.8
	local more_ = STYLE[e.kind]
	if more_ then
		more_(e, f, a, go, now, idle, l)
	end
	if v < -13 and not dash then -- knocked away: the feet drag behind, the arms fly up
		local k = clamp((-v - 12) / 14, 0, 1)
		to(BX, -0.55, k) to(HX, 0.45, k) to(Y, -0.2 * size, k)
		to(ALX, -1.7 + sin(now * 23) * 0.3, k) to(ARX, -1.5 + cos(now * 21) * 0.3, k) to(FL, -0.4, k) to(FR, -0.2, k) to(ALZ, 0.7, k) to(ARZ, 0.7, k) to(JAW, 0.6, k)
	end
	return a, go
end

-- What makes each of them different. a: the step, go: 1 when walking, l: the swing of the left arm, 1 is back
local function loose(f: any) -- how far the arms are behind the body
	return f.S[5] - f.S[1]
end
function STYLE.walker(e: any, f: any, a: number, go: number, now: number, idle: number, l: number)
	local n = f.r1
	if n < 0.3 then -- both arms straight out, like in the films
		P[ALX], P[ARX] = P[ALX] * 0.35 - 0.95, P[ARX] * 0.35 - 0.95
		P[FL], P[FR] = P[FL] * 0.5, P[FR] * 0.5 - 0.15
	elseif n < 0.55 then -- arms like wet towels
		local slack = loose(f) * 1.6
		P[ALX], P[ARX], P[FL], P[FR] = 0.1 + l * 0.5 + slack, 0.05 - l * 0.45 + slack, -0.15 + min(0, cos(a - 1.2)) * 0.5 * go, -0.15 + min(0, -cos(a - 1.2)) * 0.5 * go
		P[BX] += 0.14
		P[HX] -= 0.05
	elseif n < 0.7 then -- one hand up, for attention
		local i = f.flip and ARX or ALX
		P[i], P[i + 3] = -2.3 + sin(idle * 2.1) * 0.25, -0.5 - sin(idle * 2.1 - 0.7) * 0.35
	end
	P[HZ] += (f.r2 - 0.5) * 0.7 -- a stiff neck, each in its own way
	P[HX] += (f.r3 - 0.5) * 0.3
	P[BZ] += (f.r3 - 0.5) * 0.12
end
function STYLE.runner(e: any, f: any, a: number, go: number) -- head down, elbows pumping, chin first
	P[HX] += 0.12 * cos(2 * a - 1.8) * go
	P[ALZ] += 0.12
	P[ARZ] += 0.12
	P[HZ] += (f.r2 - 0.5) * 0.3
end
function STYLE.brute(e: any, f: any, a: number, go: number) -- the shoulders do the walking
	P[BY] *= 1.5
	P[ALZ] += 0.12 + max(0, sin(a - 0.6)) * 0.2 * go
	P[ARZ] += 0.12 + max(0, -sin(a - 0.6)) * 0.2 * go
	P[SQ] = max(0, cos(2 * a - 1)) * 0.07 * go
end
function STYLE.spitter(e: any, f: any, a: number, go: number, now: number, idle: number) -- holds a very full belly
	P[ALZ], P[ARZ], P[ALY], P[ARY] = -0.1, -0.1, -0.3, -0.3
	local gulp = max(0, sin(idle * 1.1)) ^ 6
	P[BX] -= gulp * 0.14
	P[HX] += gulp * 0.3
	P[SQ] = sin(2 * a - 1) * 0.05 * go
end
function STYLE.bomber(e: any, f: any, a: number, go: number, now: number) -- runs around in a panic
	local q = now * 15 + e.phase
	P[ALX], P[ARX], P[FL], P[FR] = -2.75 + sin(q) * 0.35, -2.75 + sin(q + 2) * 0.35, -0.3 + sin(q - 0.9) * 0.4, -0.3 + sin(q + 1.1) * 0.4
	P[HY] += sin(now * 5 + e.phase) * 0.35
	P[JAW] += 0.3
end
function STYLE.foreman() -- marches as if the street is his
	P[HX] -= 0.06
	P[BY] *= 1.25
end
function STYLE.tyreking(e: any, f: any, a: number, go: number)
	P[ALZ] += max(0, sin(a - 0.5)) * 0.25 * go
	P[ARZ] += max(0, -sin(a - 0.5)) * 0.25 * go
	P[SQ] = max(0, cos(2 * a - 0.9)) * 0.08 * go
end
function STYLE.lid(e: any, f: any, a: number, go: number, now: number, idle: number) -- the lid stays up in front, and he looks over the edge now and then
	local look = max(0, sin(idle * 0.7)) ^ 4
	P[ALX], P[ALY], P[ALZ], P[FL] = -0.6 - P[BX] + loose(f) + look * 0.2, 0, -0.18, -1.0 + cos(2 * a) * 0.05 * go
	P[HX] -= look * 0.15
	P[Y] += look * 0.06
end
function STYLE.mole(e: any, f: any, a: number, go: number, now: number, idle: number) -- paddles with its paws, and sniffs
	P[ALX], P[ARX], P[FL], P[FR] = -1.0 + cos(a - 0.3) * 0.6 * go, -1.0 - cos(a - 0.3) * 0.6 * go, -0.6 + sin(a) * 0.45 * go, -0.6 - sin(a) * 0.45 * go
	P[HX] += max(0, sin(idle * 0.8)) * sin(now * 19 + e.phase) * 0.07
end
function STYLE.coach(e: any, f: any, a: number, go: number, now: number) -- a jog with high knees, always warming up
	if go < 0.5 then -- on the spot
		local q, k = sin(now * 9 + e.phase), 1 - go * 2
		P[LY] += max(0, q) * 0.45 * k
		P[RY] += max(0, -q) * 0.45 * k
		P[ALX] += q * 0.5 * k
		P[ARX] -= q * 0.5 * k
	end
end
function STYLE.frost(e: any, f: any, a: number, go: number) -- three balls on top of each other
	P[HZ] += sin(a - 1.3) * 0.2 * go
	P[HX] -= loose(f) * 0.6
	P[SQ] = max(0, cos(2 * a - 0.9)) * 0.1 * go
end
function STYLE.gran(e: any, f: any, a: number, go: number, now: number, idle: number) -- the stick goes down with the left foot
	local up = max(0, sin(a + 1.2)) * go
	P[ARX], P[FR] = -1.0 - up * 0.45, -0.7 + up * 0.35
	P[HX] -= 0.12 + max(0, sin(idle * 0.6)) ^ 5 * 0.2
end
function STYLE.cook(e: any, f: any, a: number, go: number, now: number, idle: number) -- the pie must stay level
	P[ARX] = -1.4 - P[BX] + sin(2 * a - 0.6) * 0.06 * go
	P[ARZ] = 0.15 - P[BZ]
	P[HY] = -0.2 + sin(idle * 0.7) * 0.15 -- and he watches it
end
function STYLE.frog(e: any, f: any, a: number, go: number) -- legs like springs, hands in front
	local t = (f.w - 0.42) / 0.58
	local air = (t > 0 and sin(t * pi) or 0) * go
	P[BX] += (t < 0 and 0.3 * sin(f.w / 0.42 * pi) or -0.35 * air + t * 0.25) * go
	P[ALX] = mix(-0.7, 0.7, air) - max(0, t) * 0.7 * go
	P[ARX] = P[ALX]
	P[LX] += 0.12 * (1 - air)
	P[RX] += 0.12 * (1 - air)
	P[ALZ] += air * 0.4
	P[ARZ] += air * 0.4
end
function STYLE.sheet(e: any, f: any, a: number, go: number, now: number, idle: number) -- floats more than it walks
	local q = idle * 1.6
	P[Y] += sin(q) * 0.09
	P[ALX], P[ARX], P[FL], P[FR] = -1.5 + sin(q) * 0.25, -1.5 + sin(q - 0.8) * 0.25, -0.3 + sin(q - 1) * 0.35, -0.3 + sin(q - 1.8) * 0.35
	P[BZ] += sin(idle * 0.9) * 0.1
end
function STYLE.captain(e: any, f: any, a: number, go: number, now: number, idle: number) -- the street moves like a ship
	P[BZ] += sin(idle * 0.55) * 0.09
	P[HZ] -= sin(idle * 0.55 - 0.5) * 0.12
	P[ALZ] += 0.1
end
function STYLE.queen(e: any, f: any, a: number, go: number) -- all from the hips
	P[X] *= 1.5
	P[BZ] *= -0.6
	P[ALZ], P[ARZ] = 0.45 + sin(a - 0.8) * 0.1 * go, 0.45 - sin(a - 0.8) * 0.1 * go
end
function STYLE.professor(e: any, f: any, a: number, go: number, now: number) -- too much electricity
	local jerk = (sin(floor(now * 9 + f.r1 * 9) * 12.9) * 43758.5) % 1
	if jerk > 0.72 then
		P[HZ] += (jerk - 0.86) * 3
		P[ALX] -= 0.35
		P[BY] += (jerk - 0.86) * 1.5
	end
	P[ALX] += sin(now * 7) * 0.12
	P[ARX] += sin(now * 7.7 + 1) * 0.12
end
function STYLE.mayor(e: any, f: any, a: number, go: number, now: number, idle: number) -- belly first, nose up, and a wave for the voters
	P[HX] -= 0.1
	local wave = clamp(sin(idle * 0.42) * 3 - 1.6, 0, 1)
	if wave > 0 then
		to(ALX, -2.7, wave) to(FL, -0.3, wave) to(ALZ, 0.35 + sin(now * 8) * 0.25, wave)
	end
end
function STYLE.trench(e: any, f: any, a: number, go: number, now: number, idle: number) -- the one on top has trouble keeping up
	P[BZ] += sin(a - 0.9) * 0.1 * go
	P[HZ] = sin(a - 1.9) * 0.32 * go + sin(idle) * 0.12
	P[HX] = clamp(P[HX] - loose(f) * 1.2, -0.8, 0.8)
	P[HY] += sin(idle * 1.3) * 0.2
end
function STYLE.nurse() -- quick and neat
	P[ALZ], P[ARZ], P[ALY], P[ARY] = 0.28, 0.28, 0.25, 0.25
end
function STYLE.dj(e: any, f: any, a: number, go: number, now: number) -- hears a beat that nobody else hears
	local b = max(0, sin(now * 7.4))
	P[HX] += b * 0.28
	P[Y] -= b * 0.07
	P[BZ] += sin(now * 3.7) * 0.06
end
function STYLE.ringmaster(e: any, f: any, a: number, go: number, now: number) -- a parade of one, with a cane that never stops
	P[ARX], P[FR], P[ARZ] = -1.25 + sin(now * 5) * 0.3, -0.5 + cos(now * 5) * 0.4, 0.3
	P[HY] += sin(now * 0.9) * 0.2
end
function STYLE.courier(e: any, f: any, a: number, go: number, now: number) -- one arm runs, the other one looks after the box
	P[ARX], P[FR], P[ARZ] = -0.85 + cos(2 * a - 0.8) * 0.08 * go, -1.25, 0.02
	P[HY] += clamp(sin(now * 1.9 + e.phase) * 3 - 2, 0, 1) * 0.8 -- is somebody after me?
end
function STYLE.trolley() -- both hands stay on the bar
	local x = -0.82 - P[BX] + P[Y] * 0.45
	P[ALX], P[ARX], P[FL], P[FR], P[ALZ], P[ARZ] = x, x, -0.25, -0.25, 0.05, 0.05
	P[BY] *= 0.3
	P[BZ] *= 0.4
	P[X] *= 0.5
end
function STYLE.paster(e: any, f: any, a: number, go: number, now: number, idle: number, l: number) -- a heavy bucket on one side
	P[ALX], P[FL], P[ALZ] = 0.05 + l * 0.22 + loose(f) * 1.5, -0.1, 0.12
	P[BZ] -= 0.09
	P[ARX] = -0.9 - l * 0.3
end
function STYLE.washer(e: any, f: any, a: number, go: number, now: number) -- holds the line high
	P[ALX], P[ARX] = -1.6 + sin(now * 5) * 0.08 - P[BX], -1.6 + sin(now * 5 + 1) * 0.08 - P[BX]
end
function STYLE.ladder() -- bent under the ladder, one hand on it
	P[ARX], P[FR] = -1.9, -1.5
	P[BZ] += 0.06
end
function STYLE.hush(e: any, f: any, a: number, go: number, now: number, idle: number) -- no sound at all, only the head turns
	P[HY] = sin(idle * 0.5) * 0.55
	P[Y] += 0.05
end
function STYLE.gong(e: any, f: any, a: number, go: number, now: number) -- tick, tock
	P[BZ] += clamp(sin(now * pi) * 5, -1, 1) * 0.07
	P[HZ] -= clamp(sin(now * pi - 0.35) * 5, -1, 1) * 0.12
end
function STYLE.purl(e: any, f: any, a: number, go: number, now: number) -- knits while she walks
	local q, c = sin(now * 11), cos(now * 11)
	P[ALX], P[ARX], P[FL], P[FR], P[ALZ], P[ARZ] = -0.75 + q * 0.12, -0.75 - q * 0.12, -0.95 - c * 0.15, -0.95 + c * 0.15, 0.05, 0.05
	P[HX] += 0.1
end
function STYLE.suds(e: any, f: any, a: number, go: number, now: number) -- something is loose in there
	P[BZ] += sin(now * 31) * 0.012
	P[SQ] = sin(2 * a - 1) * 0.05 * go
end
function STYLE.oak(e: any, f: any, a: number, go: number, now: number, idle: number) -- creaks: slowly over, and a small jerk back
	local q = (now * 0.55 + e.phase) % 1
	local creak = q < 0.85 and ease(q / 0.85) or 1 - snap((q - 0.85) / 0.15)
	P[BZ] += (creak - 0.5) * 0.12
	P[HX] -= (creak - 0.5) * 0.06
	P[ALZ] += 0.18 + sin(idle) * 0.05
	P[ARZ] += 0.12 - sin(idle) * 0.05
end
function STYLE.slobber(e: any, f: any, a: number, go: number, now: number, idle: number) -- the throat goes in and out, and the mouth never quite closes
	local puff = sin(now * 3.4 + e.phase)
	P[SQ] += max(0, puff) * 0.05
	P[JAW] = max(P[JAW], 0.12 + max(0, puff) * 0.14)
	P[HX] += puff * 0.04
end

function STYLE.gobbler(e: any, f: any, a: number, go: number, now: number, idle: number) -- shut, and as straight as a bin. Standing still it sits on the street, and now and then the lid goes up a little
	P[HX], P[HY], P[HZ] = -(max(0, sin(idle * 0.6)) ^ 8) * 0.14 * (1 - go), 0, 0
	P[BX], P[BY], P[BZ] = P[BX] * 0.5, 0, P[BZ] * 0.5 + sin(a * 1) * 0.03 * go
	P[Y] = max(P[Y] - (1 - go) * f.leg * 0.18, f.leg * -0.2) -- its wheels may not go into the street
	P[ALZ], P[ARZ], P[JAW] = 0.06, 0.06, 0
end
function STYLE.lamppost(e: any, f: any, a: number, go: number, now: number, idle: number) -- stiff as a pole, and the lamp on top follows late
	P[BY] *= 0.5
	P[HZ] = sin(a - 1.6) * 0.16 * go + sin(idle * 0.8) * 0.06
	P[HX] -= clamp(loose(f), -0.5, 0.5) * 0.9
end
function STYLE.angler(e: any, f: any, a: number, go: number, now: number, idle: number) -- the rod stays up, the other hand keeps the line tight
	P[ARX], P[FR], P[ARZ] = -0.75 - P[BX] + sin(2 * a - 0.8) * 0.06 * go, -0.75, 0.08
	P[HY] += sin(idle * 0.5) * 0.2
end
function STYLE.heap(e: any, f: any, a: number, go: number) -- soft all the way through
	P[SQ] = max(0, cos(2 * a - 0.9)) * 0.1 * go
	P[HZ] += sin(a - 1.3) * 0.12 * go
end

-- Close to somebody: draws back, then snaps. Small ones use one arm after the other, big ones both
local function swipe(u: number)
	u %= 1
	return u < 0.45 and mix(-0.9, -2.65, ease(u / 0.42)) or u < 0.6 and mix(-2.65, -0.5, speedup((u - 0.45) / 0.15)) or mix(-0.5, -0.9, ease((u - 0.64) / 0.36))
end
local function claw(e: any, f: any, s: number, now: number)
	local k, both = f.reach, s > 1.2
	local u = now * 1.25 + e.phase
	local a, b = swipe(u), swipe(both and u or u + 0.5)
	local n = both and u % 1 or (u + 0.4) % 0.5 + 0.1 -- 0.45 to 0.6 is the blow
	local wind, hit = ease((n - 0.12) / 0.3) * (1 - speedup((n - 0.45) / 0.1)), n > 0.45 and exp(-((n - 0.6) * 9) ^ 2) or 0
	to(ALX, a, k) to(ARX, b, k)
	to(FL, -0.5 + (a + 0.9) * 0.2, k) to(FR, -0.5 + (b + 0.9) * 0.2, k)
	P[BX] += (hit * 0.42 - wind * 0.16) * k
	P[BY] += clamp(b - a, -1, 1) * 0.22 * k
	P[HX] += (wind * 0.2 - hit * 0.4) * k
	P[JAW] += (hit * 0.3 + wind * 0.5) * k
	P[Z] += (hit * 0.35 - wind * 0.12) * k
	P[Y] -= (hit * 0.14 + wind * 0.05) * k
end

-- Out of the ground: one hand comes up and finds the edge, then the other, then it pulls itself out and shakes off the soil
local RISE = 0.65
local function rise(e: any, f: any, u: number)
	rest(0.1)
	local one, two, up = snap(u / 0.22), snap((u - 0.14) / 0.22), ease((u - 0.34) / 0.42)
	local tall = f.leg + 3.4 -- how deep it starts
	local out = clamp((u - 0.72) / 0.28, 0, 1)
	local flip = f.r2 < 0.5
	local a, b = mix(mix(-3.1, -2.2, two), -0.9, up), mix(mix(-3.1, -2.2, ease((u - 0.3) / 0.2)), -0.7, up)
	local grab = sin(u * 40) * 0.25 * (1 - up)
	arms(flip and b or a, flip and a or b, -0.3 - grab, -0.3 + grab, 0.12 + 0.35 * up * (1 - out))
	if u < 0.14 then
		P[flip and ALX or ARX] = -1.6 -- the second hand is still looking for the way
	end
	body(0.55 * bump(u - 0.3, 0.5) - 0.12 * out, (flip and 0.35 or -0.35) * (1 - up), sin(u * 38) * 0.09 * (1 - out))
	head(-0.45 * (1 - up) + 0.25 * bump(u - 0.7, 0.3), sin(u * 34) * 0.4 * up * (1 - out), sin(u * 30) * 0.2, 0.5)
	hip(0, (-tall + 0.55 * one + 0.5 * two + (tall - 1.05) * up) * (1 - out) + bump(u - 0.66, 0.3) * 0.75, 0)
	P[AIR] = 1 - out -- the legs hang until it stands
	feet(0.25, -0.2, 0.5 * (1 - out), 0.2 * (1 - out))
	P[YAW] = (f.r1 - 0.5) * 1.6 * (1 - ease(u / 0.9))
end

-- ---------- Special moves ----------
-- What a boss (or a bomber, or a cook) is winding up for. t: seconds since the warning. The hit lands at `len`, the server counts too.
-- Every blow has the same bones: a small move the other way, a pose that is held, a strike in a few frames, a shock, and slowly back.
local ACTS = {}
local OVER = { shout = true, heal = true, spit = true, toss = true } -- only the upper half: the legs go on walking
Animate.LINGER = { toss = 0.3, leap = 0.14, arms = 2.6, heal = 0, scratch = 1.8, floor = 3.5, crowd = 0.45, snowballs = 0.4, spikes = 0.6, juggle = 1.2, vanish = 0, hat = 0.5, shout = 0, charge = 0.85, girders = 0.5, tyres = 0.5, burst = 0.5, fuse = 0.6, spit = 0, deliver = 0, trolley = 1.4, dizzy = 0, hush = 0, hands = 4.2, chime = 1.8, stitch = 1.2, spin = 1.9, socks = 1.2, anchor = 1.1, cannons = 0.4, tide = 1.75, swarm = 0.4, comb = 0.7, zap = 1.85, decree = 0.45, stamps = 1.75, medals = 1.1, gong = 1.95, yarn = 2.1, cage = 1.05, bubbles = 0.6, pounce = 0.4, gulp = 2.5, cast = 0.5, reel = 0, haul = 0.3, roots = 0.75, acorns = 0.55, saplings = 0.4, tongue = 2, flop = 0.65, spew = 0.6 }

-- Both fists up, held, and down. up and hit: 0 to 1. after: seconds since the hit. k: 1, and 0 when it is over
local function smash(up: number, hit: number, after: number, k: number, wide: number)
	local q, tense = shock(after), up * (1 - hit)
	local arm = mix(-2.95 * up, -0.62, hit) * k
	arms(arm, arm, mix(-0.75 * up, -0.05, hit) * k + q * 0.2, mix(-0.75 * up, -0.05, hit) * k + q * 0.2, 0.12 + tense * 0.08)
	body(mix(-0.36 * up, 0.9, hit) * k + q * 0.1, 0, 0)
	head(mix(-0.3 * up, -0.55, hit) * k - q * 0.2, 0, 0, (0.55 * up + hit * 0.2) * k)
	hip(0, mix(0.02 * up, -0.52, hit) * k - 0.05 - q * 0.12, mix(-0.22 * up, 0.3, hit) * k)
	feet(0.5 * up * k, -0.35 * up * k, tense * 0.12, 0)
	P[SQ] = max(0, hit * exp(-8 * max(0, after))) * 0.18
	P[LX], P[RX] = wide + 0.12 * k, wide + 0.12 * k
end
function ACTS.girders(t: number, len: number, w: number)
	local back = bump(t, len * 0.32) -- a small dip first
	local hit = speedup((t - len + 0.12) / 0.12)
	smash(ease((t - len * 0.12) / (len * 0.42)), hit, t - len, 1 - ease((t - len - 0.2) / 0.3), w)
	P[ALX] += back * 0.55
	P[ARX] += back * 0.55
	P[BX] += back * 0.3
	P[Y] -= back * 0.22
	if t < len then -- trembling with effort
		P[BZ] += sin(t * 46) * 0.025 * ease((t - len * 0.5) / 0.2)
	end
end
function ACTS.charge(t: number, len: number, w: number) -- paws the ground, leaning back like a spring. The run itself is in walk
	local u, go = ease(t / 0.22), speedup((t - len + 0.1) / 0.1)
	local paw = t % 0.3 / 0.3
	local low = 1 - go
	arms(1.05 * u * low + 0.8 * go, 1.05 * u * low + 0.8 * go, -1.5 * u, -1.5 * u, 0.45 * u)
	body(mix(0.5 * u, 0.95, go), sin(t * 21) * 0.07 * u, 0)
	head(mix(-0.5 * u, -0.8, go), 0, sin(t * 42) * 0.05 * u, 0.55 * u)
	hip(0.12 * u, -0.34 * u, mix(-0.5 * u, 0.35, go))
	local back = paw < 0.35 and mix(0.35, 0.55, paw / 0.35) or mix(0.55, -0.55, ease((paw - 0.35) / 0.45)) -- scrapes over the ground
	feet(0.45 * u, mix(back * u, -0.6, go), 0, paw < 0.4 and sin(paw / 0.4 * pi) * 0.32 * u or 0)
	P[LX], P[RX] = w + 0.1, w + 0.1
	P[SQ] = 0.08 * u * low
end
function ACTS.tyres(t: number, len: number, w: number) -- a big bowling throw
	local wind, go = ease(t / (len * 0.6)), snap((t - len + 0.12) / 0.2)
	local k = 1 - ease((t - len - 0.2) / 0.3)
	arms(mix(-1.2 * wind, 0.7, go) * k, mix(1.35 * wind, -2.2, go) * k, -0.35, mix(-0.1, -0.5, go), 0.3)
	body(mix(0.18 * wind, 0.55, go) * k, mix(-0.85 * wind, 0.65, go) * k, mix(-0.14 * wind, 0.1, go) * k)
	head(mix(0, -0.35, go) * k, mix(0.75 * wind, -0.5, go) * k, 0, 0.35 * go * k)
	hip(mix(-0.2 * wind, 0.2, go) * k, (-0.14 * wind - 0.26 * go) * k, mix(-0.3 * wind, 0.42, go) * k)
	feet(mix(0.15 * wind, 0.75, go) * k, mix(-0.35 * wind, -0.5, go) * k, wind * (1 - clamp(go, 0, 1)) * 0.45, 0)
	P[LX], P[RX] = w, w + 0.08
end
function ACTS.burst(t: number, len: number, w: number) -- curls up tight, shakes, then throws everything outwards
	local curl, open = ease(t / (len * 0.6)), snap((t - len + 0.08) / 0.16)
	local back = 1 - ease((t - len - 0.2) / 0.3)
	local k, o = curl * (1 - clamp(open, 0, 1)), open * back
	arms(-1.0 * k - 1.35 * o, -1.0 * k - 1.35 * o, -2.0 * k - 0.1 * o, -2.0 * k - 0.1 * o, -0.25 * k + 1.25 * o)
	body(0.65 * k - 0.38 * o, sin(t * 47) * 0.09 * k * curl, 0)
	head(0.45 * k - 0.55 * o, 0, sin(t * 51) * 0.05 * k, 0.8 * o)
	hip(0, -0.45 * k - 0.04 + bump(t - len + 0.08, 0.3) * 0.45, 0)
	feet(0.1 * o, -0.1 * o)
	P[AIR] = t > len - 0.08 and t < len + 0.22 and 1 or 0
	P[LX], P[RX] = w + 0.2 * o, w + 0.2 * o
	P[SQ] = 0.24 * k
end
function ACTS.fuse(t: number, len: number, w: number, f: any) -- a bomber that knows what comes next: swells, hops, higher and higher
	local q = t * (14 + t * 22)
	local up = abs(sin(q)) * (0.25 + t * 0.6)
	arms(-2.8 + sin(q * 2) * 0.4, -2.8 - sin(q * 2) * 0.4, -0.3 - cos(q * 2) * 0.3, -0.3 + cos(q * 2) * 0.3, 0.45 + t * 0.4)
	body(-0.18, sin(q) * 0.3, cos(q) * 0.14)
	head(-0.35, sin(q * 1.3) * 0.45, 0, 0.8)
	hip(0, up - 0.16, 0)
	feet(sin(q) * 0.3, -sin(q) * 0.3)
	P[AIR] = up > 0.12 and 0.8 or 0
	P[LX], P[RX] = w + 0.15, w + 0.15
	P[SQ] = max(0, -cos(q * 2)) * 0.12
end
function ACTS.spit(t: number, len: number) -- the slime leaves at 0, so this is the lunge and the recovery
	local k = 1 - ease((t - 0.06) / (len - 0.06))
	local q = shock(t)
	to(ALX, 0.7, k) to(ARX, 0.7, k) to(FL, -0.8, k) to(FR, -0.8, k) to(ALZ, 0.6, k) to(ARZ, 0.6, k)
	P[BX] += 0.55 * k + q * 0.1
	P[HX] -= 0.45 * k + q * 0.15
	P[JAW] = max(P[JAW], 0.8 * k)
	P[Z] += 0.32 * k
	P[Y] -= 0.12 * k
end
function ACTS.toss(t: number, len: number) -- the pie goes back, up and over
	local wind, go = ease(t / (len * 0.42)), snap((t - len * 0.48) / 0.14)
	local k = 1 - ease((t - len) / 0.3)
	to(ARX, mix(mix(-1.4, 0.55, wind), -2.35, go), k) to(FR, mix(mix(-1.1, -1.7, wind), -0.1, go), k)
	to(ALX, mix(-1.3 * wind, 0.4, go), k)
	P[BX] += mix(-0.26 * wind, 0.4, go) * k
	P[BY] += mix(-0.5 * wind, 0.5, go) * k
	P[HX] -= 0.22 * go * k
	P[HY] += mix(0.4 * wind, -0.35, go) * k
	P[Z] += mix(-0.16 * wind, 0.22, go) * k
end
function ACTS.shout(t: number, len: number, w: number, f: any, e: any) -- draws breath, and everything goes into the megaphone
	local u = ease(t / 0.14) * (1 - ease((t - len + 0.12) / 0.12))
	local breath = bump(t, 0.2)
	local loud = sin(t * 34)
	to(ALX, -2.3 + sin(t * 17) * 0.35, u) to(FL, -0.4 - cos(t * 17) * 0.3, u) to(ARX, -1.8, u) to(FR, -0.5, u) to(ALZ, 0.25, u) to(ARZ, 0.05, u)
	P[BX] += (-0.24 + breath * 0.1) * u + loud * 0.012
	P[HX] += -0.1 * u - breath * 0.25
	P[HZ] += loud * 0.05 * u
	P[JAW] = max(P[JAW], u * (0.6 + loud * 0.2))
	P[Y] += breath * -0.12 + abs(sin(t * 15)) * 0.13 * u
end
function ACTS.heal(t: number, len: number) -- both arms up, a quick hop
	local u = ease(t / 0.14) * (1 - ease((t - len + 0.15) / 0.15))
	local q = sin(t * 20)
	to(ALX, -2.7 + q * 0.2, u) to(ARX, -2.7 - q * 0.2, u) to(FL, -0.3 - q * 0.25, u) to(FR, -0.3 + q * 0.25, u) to(ALZ, 0.4, u) to(ARZ, 0.4, u)
	P[BX] -= 0.16 * u
	P[HX] -= 0.2 * u
	P[HZ] += q * 0.1 * u
	P[Y] += abs(sin(t * 10)) * 0.25 * u
	P[AIR] = 0.6 * u
end
function ACTS.snowballs(t: number, len: number, w: number) -- digs both hands into the snow and flings it, low to high
	local dig, go = ease(t / (len * 0.5)), snap((t - len + 0.12) / 0.2)
	local k = 1 - ease((t - len - 0.15) / 0.25)
	local stir = sin(t * 26) * 0.2 * dig * (1 - clamp(go, 0, 1))
	arms(mix(-0.55 * dig + stir, -2.7, go) * k, mix(-0.55 * dig - stir, -2.7, go) * k, -0.2, -0.2, mix(0.1, 0.6, go) * k)
	body(mix(0.95 * dig, -0.32, go) * k, stir * 0.3, 0)
	head(mix(-0.5 * dig, -0.15, go) * k, 0, 0, 0.6 * go * k)
	hip(0, mix(-0.55 * dig, 0, go) * k - 0.05, mix(0.1 * dig, 0.25, go) * k)
	feet(0.35 * dig * k, -0.3 * dig * k)
	P[LX], P[RX] = w + 0.12, w + 0.12
end
function ACTS.spikes(t: number, len: number, w: number) -- both hands into the ground, and they push until the last spike is up
	local hit = speedup((t - len + 0.12) / 0.12)
	smash(ease(t / (len * 0.5)), hit, t - len, 1 - ease((t - len - 0.42) / 0.18), w)
	if t > len then
		P[BZ] += sin(t * 41) * 0.03
		P[Y] -= 0.08
	end
end
function ACTS.zap(t: number, len: number, w: number) -- gathers the lightning over his head and lets it go: at len, and twice more
	local n = t < len + 0.06 and 0 or t < len + 0.91 and 1 or 2
	local u = t - (len + n * 0.85)
	local start = n == 0 and len or 0.79
	local up, hit = ease((u + start) / (start * 0.5)), speedup((u + 0.1) / 0.1)
	local k = n == 2 and 1 - ease((u - 0.08) / 0.1) or 1
	arms(mix(mix(-0.7, -2.9, up), -1.5, hit) * k, mix(mix(-0.7, -2.9, up), -1.5, hit) * k, mix(-0.5, 0, hit), mix(-0.5, 0, hit), mix(0.2 + sin(t * 37) * 0.08, 0.9, hit) * k)
	body(mix(-0.25 * up, 0.35, hit) * k, 0, sin(t * 43) * 0.03 * up)
	head(mix(-0.45 * up, 0, hit) * k, 0, sin(t * 39) * 0.08 * up, 0.6 * up * k)
	hip(0, mix(0, -0.26, hit) * k - 0.06, 0)
	feet(0.2, -0.2)
	P[LX], P[RX] = w + 0.15, w + 0.15
end
function ACTS.tide(t: number, len: number, w: number) -- lifts the sea from below, holds it, and pushes. Twice
	local n = t > len + 0.4 and 1 or 0
	local u = t - (len + 0.05 + n * 1.7)
	local up, push = ease((u + 1.2) / 0.85), snap((u + 0.16) / 0.26)
	local k = n == 1 and 1 - ease((u - 0.02) / 0.1) or 1
	local float = sin(t * 9) * 0.08 * up
	arms(mix(mix(-0.3, -2.8, up) + float, -1.45, push) * k, mix(mix(-0.3, -2.8, up) - float, -1.45, push) * k, mix(-0.5, 0, push), mix(-0.5, 0, push), mix(0.5, 0.15, push) * k)
	body(mix(mix(0.4, -0.3, up), 0.5, push) * k, (n == 0 and 0.3 or -0.3) * (1 - clamp(push, 0, 1)) * up, 0)
	head(-0.3 * k, 0, 0, 0.5 * push * k)
	hip(0, (mix(mix(-0.4, 0, up), -0.3, push)) * k, mix(-0.2 * up, 0.4, push) * k)
	feet(mix(0.1, 0.65, push) * k, -0.4 * k)
	P[LX], P[RX] = w + 0.1, w + 0.1
end
function ACTS.cannons(t: number, len: number, w: number) -- an arm up for "ready", and down for "fire"
	local up, hit = ease(t / (len * 0.35)), snap((t - len + 0.09) / 0.16)
	local k = 1 - ease((t - len - 0.2) / 0.2)
	arms(-0.35 * k, mix(-3.0 * up, -1.5, hit) * k, -1.6 * k, mix(-0.15, 0, hit), 0.2)
	body(mix(-0.2 * up, 0.25, hit) * k, mix(-0.25 * up, 0.35, hit) * k, 0)
	head(-0.15 * k, mix(0.1, -0.2, hit), 0, (0.3 + 0.5 * clamp(hit, 0, 1)) * k)
	hip(0, (0.03 * up - 0.22 * clamp(hit, 0, 1)) * k - 0.03, 0.2 * hit * k)
	feet(0.45 * hit * k, -0.15)
	P[LX], P[RX] = w + 0.08, w + 0.08
end
function ACTS.anchor(t: number, len: number, w: number) -- winds up, and the anchor comes all the way round while the strips go off
	local wind, go = ease(t / (len * 0.8)), ease((t - len + 0.08) / 0.86)
	local k = 1 - ease((t - len - 0.85) / 0.25)
	local turn = mix(-1.0 * wind, 1.0, go) * k
	arms(mix(0, -1.5, wind) * k, mix(0, -1.5, wind) * k, -0.15, -0.15, 0.05)
	body(0.12 * k, turn, sin(go * pi) * -0.16)
	head(-0.1, turn * 0.25, 0, 0.4 * go * k)
	hip(turn * 0.25, -0.24 * wind * k, sin(go * pi) * -0.15)
	feet(-0.3 * turn, 0.3 * turn, t < len and wind * 0.2 or 0, 0)
	P[LX], P[RX] = w + 0.2, w + 0.2
	P[ALY], P[ARY] = 0.2 * k, 0.2 * k
end
function ACTS.swarm(t: number, len: number, w: number) -- shakes the hive, and opens both arms
	local go = snap((t - len + 0.08) / 0.18)
	local u, k = ease(t / 0.2), 1 - ease((t - len - 0.2) / 0.2)
	local q = sin(t * 24) * (1 - clamp(go, 0, 1)) * u
	arms(mix(-0.5 * u, -1.5, go) * k, mix(-0.5 * u, -1.5, go) * k, mix(-1.6 * u, 0, go) * k, mix(-1.6 * u, 0, go) * k, mix(0.5 * u, 1.2, go) * k)
	body(mix(0.22 * u, -0.25, go) * k, q * 0.3, q * 0.13)
	head(mix(0.1, -0.35, go) * k, -q * 0.2, 0, 0.7 * clamp(go, 0, 1) * k)
	hip(q * 0.26, -0.18 * u * k, 0)
	feet(0, 0)
	P[LX], P[RX] = w + 0.1, w + 0.1
end
function ACTS.comb(t: number, len: number, w: number) -- arms wide, and they close around you
	local wide, shut = ease(t / (len * 0.55)), mix(snap((t - len + 0.14) / 0.24) * 0.75, 1, ease((t - len - 0.1) / 0.4)) -- snaps when the edge goes off, then squeezes
	local k = 1 - ease((t - len - 0.5) / 0.2)
	arms(-1.45 * wide * k, -1.45 * wide * k, mix(-0.1, -0.9, shut) * k, mix(-0.1, -0.9, shut) * k, mix(1.25 * wide, -0.15, shut) * k)
	body(mix(-0.22 * wide, 0.28, shut) * k, sin(t * 5) * 0.06, 0)
	head(-0.12 * k, 0, sin(t * 5) * 0.12, 0.3)
	hip(sin(t * 5) * 0.08, mix(0.02, -0.2, shut) * k - 0.03, 0.15 * shut * k)
	feet(0.25 * shut, -0.2 * shut)
	P[LX], P[RX] = w, w
end
function ACTS.decree(t: number, len: number, w: number) -- unrolls the paper, reads it out, one finger up, and the stamp comes down
	local read = ease(t / 0.35) * (1 - ease((t - len + 0.75) / 0.25))
	local up, hit = ease((t - len + 0.75) / 0.35), speedup((t - len + 0.11) / 0.11)
	local k = 1 - ease((t - len - 0.2) / 0.25)
	smash(up, hit, t - len, k, w)
	to(ALX, -1.15, read) to(ARX, -1.15 + max(0, sin(t * 7)) * -0.5, read) to(FL, -0.9, read) to(FR, -0.9, read)
	to(BX, -0.14, read) to(HX, 0.22 + sin(t * 6) * 0.05, read) to(HY, sin(t * 5.2) * 0.3, read) to(JAW, 0.2 + abs(sin(t * 15)) * 0.35, read)
end
function ACTS.stamps(t: number, len: number, w: number) -- left fist, right fist, left fist, for every stamp on the street
	local u = (t - len) / 0.36
	local n = clamp(floor(u + 1), 0, 5) -- the next blow
	local q = u - n -- -1 to 0: on its way
	local hit = q > 0 and 1 or speedup((q + 0.3) / 0.3)
	local up = n == 0 and ease(t / (len * 0.5)) or ease((q + 1) / 0.6)
	local k = 1 - ease((u - 5.1) / 0.6)
	local g = n % 2 == 0 and 1 or -1
	local arm = mix(-2.7 * up, -0.75, hit) * k
	arms(g == 1 and arm or -0.75 * k, g == 1 and -0.75 * k or arm, -0.3 * (1 - hit), -0.3 * (1 - hit), 0.12)
	body(mix(0.1, 0.65, hit) * k, g * mix(-0.35, 0.25, hit) * k, g * -0.1 * hit * k)
	head(-0.35 * k, 0, 0, 0.3)
	hip(g * 0.14 * hit * k, (-0.15 - 0.2 * hit) * k, 0.15 * k)
	feet(0.3 * k, -0.25 * k)
	P[LX], P[RX] = w + 0.15, w + 0.15
	P[SQ] = 0.1 * hit * k
end
function ACTS.medals(t: number, len: number, w: number) -- throws with one hand, then a whole ring with both
	if t < len + 0.12 then
		ACTS.tyres(t, len, w)
		return
	end
	local u = t - len - 0.12
	local wind, go = ease(u / 0.4), snap((u - 0.5) / 0.16)
	local k = 1 - ease((u - 0.75) / 0.2)
	arms(mix(-0.8 * wind, -1.5, go) * k, mix(-1.8 + 1.0 * wind, -1.5, go) * k, -1.7 * wind * (1 - clamp(go, 0, 1)), -1.7 * wind * (1 - clamp(go, 0, 1)), mix(-0.2, 1.25, go) * k)
	body(mix(0.35 * wind, -0.25, go) * k, mix(0.6, 0, wind), 0)
	head(mix(0.2 * wind, -0.3, go) * k, 0, 0, 0.6 * clamp(go, 0, 1) * k)
	hip(0, mix(-0.3 * wind, 0, go) * k, 0)
	feet(0.4 * (1 - wind), -0.3 * (1 - wind))
	P[LX], P[RX] = w + 0.1, w + 0.1
end
function ACTS.juggle(t: number, len: number, w: number) -- arms circle, faster and faster, and throw at len and twice more
	local u, q = ease(t / 0.2) * (1 - ease((t - len - 1.0) / 0.2)), t * (9 + t * 4)
	local since = t < len and 9 or min(t - len, 1.05) % 0.45
	local go = since < 0.2 and (1 - since / 0.2) or 0
	arms((-1.75 + sin(q) * 0.6 - go) * u, (-1.75 + sin(q + pi) * 0.6 - go) * u, (-0.9 + cos(q) * 0.5) * u, (-0.9 - cos(q) * 0.5) * u, (0.3 + go * 0.7) * u)
	body((-0.12 - go * 0.2) * u, sin(q * 0.5) * 0.22 * u, 0)
	head(-0.35 * u, sin(q) * 0.25 * u, sin(q) * 0.12 * u, 0.4 * u)
	hip(sin(q * 0.5) * 0.12 * u, -0.1 * u, 0)
	feet(0, 0, max(0, sin(q)) * 0.4 * u, max(0, -sin(q)) * 0.4 * u)
	P[LX], P[RX] = w + 0.05, w + 0.05
end
function ACTS.vanish(t: number, len: number, w: number) -- a deep bow and a twirl
	local bow, spin = ease(t / (len * 0.6)), speedup((t - len * 0.4) / (len * 0.6))
	arms(0.5 * bow - spin * 2, mix(-1.7 * bow, -2.6, spin), 0, -1.2 * bow * (1 - spin), 0.7 * bow)
	body(0.95 * bow * (1 - spin), 0, 0)
	head(-0.35 * bow, 0, 0, 0.3)
	hip(0, -0.2 * bow, -0.2 * bow * (1 - spin))
	feet(0.45 * bow, -0.3 * bow)
	P[LX], P[RX] = w, w
	P[YAW] = spin * 9
end
function ACTS.hat(t: number, len: number, w: number) -- taps the hat three times with the cane, then throws both arms open
	local up, open = ease(t / (len * 0.35)), snap((t - len + 0.1) / 0.18)
	local k = 1 - ease((t - len - 0.25) / 0.25)
	local tap = abs(sin((t - len * 0.3) / (len * 0.6) * pi * 3)) * (t > len * 0.3 and t < len * 0.9 and 1 or 0)
	arms(mix(-0.4 * up, -1.7, open) * k, mix(-2.75 * up + tap * 0.35, -1.7, open) * k, mix(-1.2 * up, 0, open), mix(-1.0 * up - tap * 0.3, 0, open), (0.1 + 1.1 * clamp(open, 0, 1.1)) * k)
	body(mix(0.12 * up, -0.35, open) * k, 0, 0)
	head(mix(0.05 + (1 - tap) * 0.12, -0.35, open) * k, 0, tap * 0.08, 0.7 * clamp(open, 0, 1) * k)
	hip(0, -0.18 * up * (1 - clamp(open, 0, 1)) - (1 - tap) * 0.05 * up + bump(t - len + 0.08, 0.34) * 0.5, 0)
	P[AIR] = t > len - 0.08 and t < len + 0.26 and 0.9 or 0
	feet(0.2 * open * k, -0.2 * open * k)
	P[LX], P[RX] = w + 0.15 * up, w + 0.15 * up
end
function ACTS.crowd(t: number, len: number, w: number) -- a hand behind the ear ("I can't hear you"), and then both arms to the sky
	local ear, up = ease(t / (len * 0.35)), snap((t - len + 0.09) / 0.2)
	local k = 1 - ease((t - len - 0.22) / 0.22)
	local g = clamp(up, 0, 1)
	arms(mix(-0.4 * ear, -2.85, up) * k, mix(-2.2 * ear, -2.85, up) * k, mix(-1.2, -0.1, up), mix(-2.1 * ear, -0.1, up), mix(0.45 * ear, 0.45, up) * k)
	body(mix(0.12 * ear, -0.25, up) * k, 0.45 * ear * (1 - g), 0.2 * ear * (1 - g))
	head(-0.35 * g * k, 0.35 * ear * (1 - g), 0.25 * ear * (1 - g), 0.8 * g * k)
	hip(0.2 * ear * (1 - g), -0.15 * ear * (1 - g) + bump(t - len + 0.05, 0.36) * 0.5, 0)
	P[AIR] = t > len - 0.05 and t < len + 0.31 and 0.9 or 0
	feet(0, 0)
	P[LX], P[RX] = w + 0.15, w + 0.15
end
function ACTS.leap(t: number, len: number, w: number) -- up like a real one, legs behind, and down flat
	local u = clamp(t / len, 0, 1)
	local up, land = sin(u * pi), t - len
	local fold = land > 0 and 1 - ease(land / 0.14) or 0
	arms(mix(0.8, -2.5, ease(u * 1.2)), mix(0.8, -2.5, ease(u * 1.2)), -0.3, -0.3, 0.5 + up * 0.3)
	body(mix(-0.4, 0.8, ease(u)), 0, 0)
	head(mix(0.3, -0.75, ease(u)), 0, 0, 0.5)
	hip(0, up * 4.4 - 0.55 * fold - 0.3 * bump(t, 0.1), 0)
	P[AIR] = land > 0 and 0 or clamp(up * 8, 0, 1)
	local tuck = bump(u - 0.45, 0.55)
	feet(mix(-0.75, 0.35, ease((u - 0.4) / 0.6)), mix(-0.75, 0.35, ease((u - 0.4) / 0.6)), 0.1 + tuck * 0.6, 0.1 + tuck * 0.6)
	if land > 0 then
		P[LY], P[RY] = 0, 0
	end
	P[LX], P[RX] = w + 0.15, w + 0.15
	P[SQ] = 0.2 * fold
end
function ACTS.arms(t: number, len: number, w: number) -- both arms out, and round and round
	local u, spin = ease(t / 0.3), max(0, t - len * 0.7)
	local k = 1 - ease((t - len - 2.3) / 0.3)
	local fast = min(1, spin * 2) * k
	arms(-1.55 * u * k, -1.55 * u * k, -0.1, -0.1, 1.2 * u * k)
	body(-0.12 * u * k, mix(-0.5 * u, 0, ease(spin * 4)), sin(t * 9) * 0.05 * fast)
	head(-0.3 * u, 0, sin(t * 34) * 0.08 * u, 0.7 * u)
	hip(sin(t * 9) * 0.08 * fast, -0.12 * u, 0)
	feet(0.1, -0.1, max(0, sin(t * 12)) * 0.25 * fast, max(0, -sin(t * 12)) * 0.25 * fast)
	P[LX], P[RX] = w + 0.1, w + 0.1
	P[YAW] = min(spin, len * 0.3 + 2.45) * 6 * min(1, spin * 1.5)
end
function ACTS.scratch(t: number, len: number, w: number) -- one hand on the headphones, the other on the record. The body drops with every ring
	local u = ease(t / 0.2) * (1 - ease((t - len - 1.55) / 0.25))
	local q = sin(t * 17)
	local since = t < len and 0.75 + (t - len) or min(t - len, 1.65) % 0.75 -- since the last ring
	local drop = t > len - 0.12 and (since < 0.63 and exp(-6 * since) or speedup((since - 0.63) / 0.12)) or 0
	arms(-2.45 * u, (-1.0 + q * 0.3) * u, -1.9 * u, (-0.75 - q * 0.35) * u, 0.4 * u)
	P[ARZ] = 0.1 * u + drop * 0.5
	body((0.12 + drop * 0.3) * u, q * 0.12 * u, 0.06 * u)
	head((0.05 + abs(sin(t * 8.4)) * 0.22 + drop * 0.15) * u, 0, 0.28 * u, 0.2)
	hip(sin(t * 4.2) * 0.12 * u, (-0.1 - drop * 0.34) * u, 0)
	feet(0.15 * u, -0.1 * u, abs(sin(t * 8.4)) * 0.12 * u * (1 - drop), 0)
	P[LX], P[RX] = w + 0.1, w + 0.1
	P[SQ] = drop * 0.12 * u
end
function ACTS.floor(t: number, len: number, w: number) -- points at the sky and at the ground: there on the beat, when the tiles light up
	local u = ease(t / 0.2) * (1 - ease((t - len - 3.25) / 0.25))
	local beat = (t - 1.05) / 1.1 + 1
	local n = floor(beat + 0.12)
	local g, k = n % 2 == 0 and 1 or -1, snap((beat + 0.12 - n) / 0.24)
	local a = n < 1 and mix(0, -1, ease(t / 0.4)) or mix(-g, g, k)
	local up, down = (a + 1) / 2, (1 - a) / 2
	arms(mix(-0.55, -2.75, up) * u, mix(-0.55, -2.75, down) * u, -0.1, -0.1, 0.65 * u)
	local groove = sin(t * 2 * pi / 0.55) * 0.05
	body(-0.05, a * 0.5 * u, a * -0.18 * u)
	head(-0.1 + groove, a * -0.35 * u, a * 0.1 * u, 0.3)
	hip(a * -0.3 * u, (-0.14 + groove - bump(k, 1) * 0.1) * u, 0)
	feet(0, 0, max(0, a) * 0.22 * u, max(0, -a) * 0.22 * u)
	P[LX], P[RX] = w + 0.25 * u, w + 0.25 * u
end
function ACTS.deliver(t: number, len: number, w: number) -- bends its knees, puts the box down, pats it, and gets away
	local down, back = ease(t / (len * 0.35)), ease((t - len * 0.7) / (len * 0.3))
	local k = down * (1 - back)
	arms(-1.2 * k, -1.2 * k + abs(sin(t * 18)) * 0.3 * k, -0.25, -0.35, 0.02)
	body(0.85 * k, 0, 0)
	head(-0.5 * k, bump(t - len * 0.5, len * 0.5) * 0.6, 0)
	hip(0, -0.55 * k - 0.05, -0.2 * k)
	feet(0.45 * k, -0.3 * k)
	P[LX], P[RX] = w, w
end
function ACTS.trolley(t: number, len: number, w: number) -- rocks the trolley back and forth, then jumps on
	if t < len then
		local u = ease(t / 0.2)
		local rock = sin(t * 13) * (0.5 + t * 0.6)
		arms((-1.25 - rock * 0.12) * u, (-1.25 - rock * 0.12) * u, -0.25 + rock * 0.12, -0.25 + rock * 0.12, 0.05)
		body(0.32 + rock * 0.1, 0, 0)
		head(-0.35, 0, sin(t * 30) * 0.05)
		hip(0, -0.22 * u, rock * 0.3 - 0.3 * u)
		feet(0.4 * u, -0.7 * u)
		P[LX], P[RX] = w, w
		return
	end
	local on, f = snap((t - len) / 0.25), sin(t * 9)
	arms(-1.35, -1.35, -0.2, -0.2, 0.08)
	body(mix(0.3, 0.45, on), 0, f * 0.07)
	head(-0.6, 0, f * 0.12, 0.5)
	hip(f * 0.05, 0.62 * on + bump(t - len, 0.25) * 0.3, 0.2 * on)
	P[AIR] = 1
	feet(-0.95 + sin(t * 13) * 0.12, -1.1 - sin(t * 13 + 1) * 0.12, 0.35, 0.45)
	P[LX], P[RX] = w + 0.05, w + 0.05
end
function ACTS.dizzy(t: number, len: number, w: number) -- one hand on the head, knees like jelly, always just not falling
	local u = ease(t / 0.12) * (1 - ease((t - len + 0.25) / 0.25))
	local q = t * 5
	local s, c = sin(q), cos(q)
	arms(-2.3 * u, (0.2 + sin(q - 0.8) * 0.5) * u, -2.0 * u, -0.4 * u, 0.5 * u)
	body((0.1 + c * 0.2) * u, sin(q * 0.5) * 0.15 * u, s * 0.26 * u)
	head((0.15 + cos(q - 0.7) * 0.3) * u, 0, sin(q - 0.7) * 0.4 * u, 0.4)
	hip(s * -0.28 * u, (-0.2 + sin(q * 2) * 0.06) * u, c * 0.16 * u)
	feet(0.12 * u, -0.12 * u, max(0, s - 0.55) * 0.5 * u, max(0, -s - 0.55) * 0.5 * u)
	P[LX], P[RX] = w + 0.18 * u, w + 0.18 * u
end
function ACTS.hush(t: number, len: number, w: number) -- draws herself up, a finger to the lips, and then she looks round. Nothing else moves
	local u = snap(t / 0.24) * (1 - ease((t - len + 0.15) / 0.15))
	local dip = bump(t, 0.16)
	arms(-0.35 * u, -1.25 * u, -1.2 * u, -2.25 * u, 0.1)
	P[ARY], P[ARZ] = -0.55 * u, -0.12 * u
	body(-0.12 * u + dip * 0.25, 0, 0)
	head(0.12 * u + bump(t - 0.2, 0.2) * -0.15, sin(max(0, t - 0.45) * 2.6) * 0.75 * u, 0)
	hip(0, 0.03 * u - dip * 0.2, 0.08 * u)
	feet(0, 0)
	P[LX], P[RX] = w, w
end
function ACTS.hands(t: number, len: number, w: number) -- points like the two hands of a clock: tick, tick, tick, each on the beat
	local u = ease(t / 0.25) * (1 - ease((t - len - 4.0) / 0.2))
	local b = (t - len) / 0.5 + 1
	local n = floor(b)
	local tick = snap((b - n) / 0.3)
	local k = (n + tick) * pi / 6
	arms(0, 0, -0.05, -0.05, 0)
	P[ALZ], P[ARZ] = (pi * 0.5 + sin(k) * 1.2) * u, (pi * 0.5 + cos(k * 0.5) * 1.2) * u
	local g = n % 2 == 0 and 1 or -1
	local tilt = mix(-g, g, tick)
	body(0, 0, tilt * 0.1 * u)
	head(-0.1, tilt * 0.25 * u, tilt * -0.12 * u, 0.2)
	hip(tilt * -0.12 * u, (-0.08 - bump(b - n, 0.5) * 0.1) * u, 0)
	feet(0, 0)
	P[LX], P[RX] = w + 0.1, w + 0.1
end
function ACTS.chime(t: number, len: number, w: number) -- hits the bells on his own shoulders, one stroke for every two on the street, and one big one at the end
	local u = ease(t / 0.2) * (1 - ease((t - len - 1.6) / 0.2))
	local q = cos((t - len) / 0.26 * pi)
	arms((-1.75 + q * 0.4) * u, (-1.75 - q * 0.4) * u, (-1.3 + q * 0.55) * u, (-1.3 - q * 0.55) * u, 0.05 * u)
	body(-0.08 * u, 0, q * 0.15 * u)
	head(0, 0, cos((t - len) / 0.26 * pi - 0.6) * -0.28 * u, 0.55 * u)
	hip(q * -0.18 * u, (-0.12 + abs(q) * 0.07) * u, 0)
	feet(0, 0, max(0, q) * 0.18 * u, max(0, -q) * 0.18 * u)
	P[LX], P[RX] = w + 0.12, w + 0.12
end
function ACTS.gong(t: number, len: number, w: number) -- swings, and strikes his own belly: at len, and again when the sound is further out
	local n = t < len + 0.08 and 0 or t < len + 0.88 and 1 or 2
	local u = t - (len + n * 0.8)
	local start = n == 0 and len or 0.72
	local wind, hit = ease((u + start) / (start * 0.6)), speedup((u + 0.12) / 0.12)
	local k = n == 2 and 1 - ease((u - 0.15) / 0.2) or 1
	local q = shock(u)
	arms(mix(-0.4, -1.6, wind) * (1 - hit * 0.5) * k, mix(-1.0, mix(-1.0, -1.5, wind), 1 - hit) * k, mix(-1.0, -0.9, hit) * k, mix(-0.4, -1.9, hit) * k, mix(1.0 * wind, 0, hit) * k)
	body(mix(-0.12, 0.22, hit) * k + q * 0.12, mix(-0.55 * wind, 0.25, hit) * k, q * 0.06)
	head(-0.1 - q * 0.2, mix(0.4 * wind, 0, hit) * k, q * 0.15, (0.2 + 0.6 * hit) * k)
	hip(0, mix(-0.05, -0.28, hit) * k - q * 0.1, mix(-0.12 * wind, 0.05, hit) * k)
	feet(0.2 * k, -0.2 * k)
	P[LX], P[RX] = w + 0.15, w + 0.15
	P[SQ] = hit * exp(-7 * max(0, u)) * 0.16 * k
end
function ACTS.yarn(t: number, len: number, w: number) -- a big throw from below, and then the wool is pulled in again, hand over hand
	local wind, go = ease(t / (len * 0.6)), snap((t - len + 0.12) / 0.22)
	local pull = ease((t - len - 0.75) / 0.3) * (1 - ease((t - len - 1.85) / 0.25))
	local k = 1 - ease((t - len - 0.35) / 0.4)
	arms(mix(1.1 * wind, -1.9, go) * k, mix(1.1 * wind, -1.9, go) * k, -0.2, -0.2, 0.25 * k)
	body(mix(0.45 * wind, -0.05, go) * k, 0, 0)
	head(mix(-0.35 * wind, -0.1, go) * k, 0, 0, 0.5 * clamp(go, 0, 1) * k)
	hip(0, mix(-0.4 * wind, -0.06, go) * k, mix(-0.25 * wind, 0.35, go) * k)
	feet(0.45 * wind * k + 0.45 * pull, -0.35 * wind * k - 0.3 * pull)
	if pull > 0 then
		local q, c = sin(t * 14), cos(t * 14)
		to(ALX, -1.15 + q * 0.45, pull) to(ARX, -1.15 - q * 0.45, pull) to(FL, -0.6 + c * 0.55, pull) to(FR, -0.6 - c * 0.55, pull)
		to(BX, -0.25, pull) to(BY, q * 0.22, pull) to(Z, -0.25, pull) to(Y, -0.25, pull)
	end
	P[LX], P[RX] = w + 0.1, w + 0.1
end
function ACTS.stitch(t: number, len: number, w: number) -- one needle in, the other out, faster than you can see. Leans in with every stitch
	local u = ease(t / 0.2) * (1 - ease((t - len - 0.95) / 0.25))
	local q, c = sin(t * 23), cos(t * 23)
	local jab = t > len and exp(-((t - len - 0.05) % 0.16) * 18) or 0
	arms((-1.2 + q * 0.28) * u, (-1.2 - q * 0.28) * u, (-0.6 - c * 0.35) * u, (-0.6 + c * 0.35) * u, -0.25 * u)
	body((0.24 + jab * 0.14) * u, q * 0.08 * u, 0)
	head((0.12 - jab * 0.1) * u, 0, sin(t * 11) * 0.08 * u, 0.2)
	hip(0, (-0.2 - jab * 0.08) * u, 0.1 * u)
	feet(0.25 * u, -0.25 * u)
	P[LX], P[RX] = w + 0.1, w + 0.1
end
function ACTS.cage(t: number, len: number, w: number) -- pulls three sides shut, and then the middle
	local wide, shut = ease(t / (len * 0.6)), snap((t - len + 0.16) / 0.24)
	local again, last = ease((t - len - 0.15) / 0.35), snap((t - len - 0.62) / 0.22)
	local out = mix(mix(mix(0, 1.25, wide), -0.2, shut), mix(1.1, -0.25, last), again)
	local k = 1 - ease((t - len - 0.85) / 0.2)
	arms(-1.45 * wide * k, -1.45 * wide * k, -0.3 * k, -0.3 * k, out * k)
	local tight = clamp(1 - out / 1.1, 0, 1) * wide
	body((tight * 0.4 - 0.15 * wide) * k, 0, sin(t * 6) * 0.05)
	head(-0.15 * k, 0, sin(t * 6) * -0.08, 0.3)
	hip(0, -0.28 * tight * k - 0.03, 0.12 * tight * k)
	feet(0.25 * wide * k, -0.25 * wide * k)
	P[LX], P[RX] = w + 0.1, w + 0.1
	P[SQ] = 0.08 * tight * k
end
function ACTS.bubbles(t: number, len: number, w: number) -- a very deep breath, held, and out
	local breath, blow = ease(t / (len * 0.75)), snap((t - len + 0.08) / 0.16)
	local k = 1 - ease((t - len - 0.32) / 0.28)
	local g = clamp(blow, 0, 1)
	arms(mix(-0.5 * breath, -1.7, blow) * k, mix(-0.5 * breath, -1.7, blow) * k, mix(-2.0 * breath, -0.4, blow) * k, mix(-2.0 * breath, -0.4, blow) * k, mix(0.75 * breath, 0.5, blow) * k)
	body(mix(-0.4 * breath, 0.42, blow) * k, 0, sin(t * 43) * 0.03 * breath * (1 - g))
	head(mix(-0.3 * breath, -0.25, blow) * k, sin(t * 11) * 0.25 * g * k, 0, 0.9 * g * k)
	hip(0, mix(0.02, -0.3, blow) * k - 0.03, mix(-0.2 * breath, 0.3, blow) * k)
	feet(0.4 * g * k, -0.25 * k)
	P[LX], P[RX] = w + 0.1, w + 0.1
	P[SQ] = (-0.12 * breath * (1 - g) + 0.1 * g) * k
end
function ACTS.spin(t: number, len: number, w: number) -- the last minute of the washing: shakes, walks off its feet, and rattles until it stops
	local u = min(1, t / len) ^ 2 * (1 - ease((t - len - 1.5) / 0.35))
	arms(-0.5 * u, -0.5 * u, -1.6 * u, -1.6 * u, (0.85 + sin(t * 41) * 0.12) * u)
	body(sin(t * 47) * 0.06 * u, sin(t * 11) * 0.35 * u, sin(t * 39) * 0.08 * u)
	head(sin(t * 43) * 0.1 * u, 0, sin(t * 37) * 0.14 * u, 0.5 * u)
	hip(sin(t * 33) * 0.12 * u, (-0.12 + abs(sin(t * 22)) * 0.08) * u, 0)
	feet(sin(t * 11) * 0.15 * u, -sin(t * 11) * 0.15 * u, max(0, sin(t * 22)) * 0.3 * u, max(0, -sin(t * 22)) * 0.3 * u)
	P[LX], P[RX] = w + 0.15 * u, w + 0.15 * u
	P[SQ] = max(0, sin(t * 44)) * 0.06 * u
end
function ACTS.socks(t: number, len: number, w: number) -- marches on the spot: a foot comes down for every second sock on the street
	local u = ease(t / 0.15) * (1 - ease((t - len - 1.0) / 0.2))
	local q = (t - len - 0.1) / 0.3 * pi -- left, right: the first sock lands 0.1 after the wind-up, and then one every 0.15
	local l, r = max(0, sin(q)), max(0, -sin(q))
	arms(cos(q - 0.9) * 0.9 * u, -cos(q - 0.9) * 0.9 * u, -1.0 * u, -1.0 * u, 0.2)
	body((-0.12 + abs(cos(q)) * 0.08) * u, cos(q - 0.9) * -0.15 * u, (r - l) * -0.09 * u)
	head(-0.1 * u, 0, (r - l) * 0.1 * u, 0.4)
	hip((r - l) * 0.16 * u, (-0.06 - abs(cos(q)) ^ 6 * 0.14) * u, 0)
	feet(l * 0.35 * u, r * 0.35 * u, l * 0.85 * u, r * 0.85 * u)
	P[LX], P[RX] = w, w
end
-- Old Crookwood
function ACTS.roots(t: number, len: number, w: number) -- both arms go into the ground, and it pushes until the far roots are up
	local hit = speedup((t - len + 0.12) / 0.12)
	smash(ease((t - len * 0.08) / (len * 0.5)), hit, t - len, 1 - ease((t - len - 0.5) / 0.25), w)
	if t > len then
		local u = 1 - ease((t - len - 0.4) / 0.2)
		P[BZ] += sin(t * 37) * 0.04 * u
		P[Y] -= bump(t - len - 0.2, 0.2) * 0.12
	end
end
function ACTS.acorns(t: number, len: number, w: number) -- shakes itself like a tree in autumn, harder and harder, and one last time
	local u, hit = ease(t / (len * 0.7)), snap((t - len + 0.1) / 0.16)
	local k = 1 - ease((t - len - 0.25) / 0.3)
	local g = clamp(hit, 0, 1)
	local q, c = sin(t * 26), sin(t * 26 - 0.9)
	local wild = u * (1 - g)
	arms(mix(-2.5 * u, -1.1, hit) * k, mix(-2.5 * u, -1.1, hit) * k, (-0.5 + q * 0.3 * wild) * k, (-0.5 - q * 0.3 * wild) * k, mix(0.45, 0.9, g) * u * k)
	body(mix(-0.12 * u, 0.4, hit) * k, q * 0.12 * wild, q * 0.13 * wild)
	head(mix(-0.2 * u, 0.15, hit) * k, 0, c * -0.2 * wild, (0.4 * u + 0.3 * g) * k)
	hip(q * -0.08 * wild, mix(0.02, -0.4, hit) * k - 0.04, 0)
	feet(0.1, -0.1, max(0, q) * 0.12 * wild, max(0, -q) * 0.12 * wild)
	P[LX], P[RX] = w + 0.15, w + 0.15
end
function ACTS.saplings(t: number, len: number, w: number) -- a handful of seeds out of the leaves, and a wide throw from the side
	local wind, go = ease(t / (len * 0.6)), snap((t - len + 0.11) / 0.18)
	local k = 1 - ease((t - len - 0.12) / 0.28)
	arms(mix(-0.4, 0.5, go) * k, mix(-2.7 * wind, -1.2, go) * k, -0.5 * k, mix(-1.5 * wind, -0.1, go) * k, mix(0.2, 0.8, clamp(go, 0, 1)) * k)
	body(mix(-0.12 * wind, 0.35, go) * k, mix(-0.6 * wind, 0.7, go) * k, 0)
	head(-0.15 * k, mix(0.4 * wind, -0.35, go) * k, 0, 0.35 * k)
	hip(0, (-0.08 * wind - 0.2 * clamp(go, 0, 1)) * k, mix(-0.15 * wind, 0.25, go) * k)
	feet(mix(0.1, 0.45, go) * k, -0.35 * k)
	P[LX], P[RX] = w + 0.1, w + 0.1
end
-- Old Slobber
function ACTS.tongue(t: number, len: number, w: number, f: any, e: any) -- rears up with full cheeks, and snaps forward. When it missed (e.licked is false) it pulls and pulls
	local wind, go = ease(t / (len * 0.6)), snap((t - len + 0.09) / 0.14)
	local out = e.licked and 0.62 or 1.78
	local back = ease((t - len - out) / 0.16)
	local g = clamp(go, 0, 1)
	local k = g * (1 - back)
	local tug = t > len + 0.2 and not e.licked and sin(t * 19) * k or 0
	arms(mix(0.4 * wind, -0.75 + tug * 0.3, g) * (1 - back), mix(0.4 * wind, -0.75 - tug * 0.3, g) * (1 - back), -0.8 * wind * (1 - back), -0.8 * wind * (1 - back), 0.6 * wind * (1 - back))
	body((mix(-0.36 * wind, 0.3, go) - (tug * 0.12 + (e.licked and ease((t - len - 0.1) / 0.4) * 0.5 or 0))) * (1 - back), 0, tug * 0.05)
	head(mix(-0.25 * wind, -0.35, go) * (1 - back), 0, tug * 0.12, 0.6 * k)
	hip(0, mix(-0.08 * wind, -0.14, go) * (1 - back) - 0.02, (mix(-0.35 * wind, 0.4, go) - tug * 0.1) * (1 - back))
	feet(0.35 * wind * (1 - back), -0.35 * wind * (1 - back))
	P[LX], P[RX] = w + 0.2, w + 0.2
	P[SQ] = (0.14 * wind * (1 - g) + 0.05 * k)
end
function ACTS.flop(t: number, len: number, w: number) -- sinks deep, goes up very high, arms and legs out, and comes down on its belly
	local up0 = len - 1 -- the server counts one second in the air
	local crouch = ease(t / (up0 * 0.7)) * (1 - ease((t - up0 + 0.05) / 0.12))
	local u = clamp((t - up0) / 1, 0, 1)
	local high, land = 4 * u * (1 - u), t - len
	local flat = ease((u - 0.1) / 0.35)
	local down = land > 0 and 1 - ease((land - 0.28) / 0.35) or 0
	local lie = land > 0 and down or flat
	arms(mix(0.7 * crouch, -2.0, lie), mix(0.7 * crouch, -2.0, lie), -0.35 * lie, -0.35 * lie, 0.9 * lie)
	body(0.25 * crouch + 0.8 * lie, 0, land > 0 and sin(land * 34) * 0.06 * down or sin(t * 9) * 0.05 * high)
	head(-0.3 * crouch - 0.75 * lie, 0, 0, 0.3 * high + 0.35 * down)
	hip(0, -0.3 * crouch + high * 8.5 - (land > 0 and 0.1 * down - bump(land - 0.05, 0.22) * 0.35 or 0), 0)
	P[AIR] = land > 0 and 0 or clamp(u * 12, 0, 1)
	feet(-0.8 * lie, -0.8 * lie, 0.35 * high, 0.35 * high)
	P[LX], P[RX] = w + 0.25 * max(crouch, lie), w + 0.25 * max(crouch, lie)
	P[SQ] = 0.22 * crouch + (land > 0 and exp(-9 * land) * 0.3 or 0)
end
function ACTS.spew(t: number, len: number, w: number) -- fills up, and lets it go from one side to the other
	local breath, blow = ease(t / (len * 0.75)), snap((t - len + 0.09) / 0.16)
	local k, g = 1 - ease((t - len - 0.32) / 0.28), clamp(blow, 0, 1)
	local side = mix(-0.55, 0.55, ease((t - len) / 0.32)) * g * k
	arms(mix(-0.2 * breath, 0.5, blow) * k, mix(-0.2 * breath, 0.5, blow) * k, -1.1 * breath * k, -1.1 * breath * k, 0.8 * breath * k)
	body(mix(-0.4 * breath, 0.24, blow) * k, side * 0.6, sin(t * 41) * 0.03 * breath * (1 - g))
	head(mix(-0.3 * breath, -0.3, blow) * k, side, 0, 0.65 * g * k)
	hip(0, mix(0.03, -0.12, blow) * k - 0.03, mix(-0.25 * breath, 0.35, blow) * k)
	feet(0.4 * g * k, -0.3 * k)
	P[LX], P[RX] = w + 0.2, w + 0.2
	P[SQ] = (-0.16 * breath * (1 - g) + 0.12 * g) * k
end

function ACTS.gulp(t: number, len: number, w: number) -- the bin rattles, flies open and snaps forwards. Then it hangs there with its mouth open, and shuts
	local u, open = ease(t / 0.15), snap((t - len + 0.1) / 0.14)
	local wind = u * (1 - clamp(open, 0, 1))
	local k = 1 - ease((t - len - 2.25) / 0.25)
	local lunge = clamp(open, 0, 1) * (1 - ease((t - len - 0.25) / 0.4))
	local pant = sin((t - len) * 9)
	arms(mix(0.5 * wind, -1.1 * lunge, open) * k, mix(0.5 * wind, -1.1 * lunge, open) * k, -0.4, -0.4, 0.15 + 0.3 * open * k)
	body(mix(-0.14 * wind, 0.42 * lunge + 0.1, open) * k, 0, sin(t * 48) * 0.05 * wind)
	head(mix(-0.1 * abs(sin(t * 40)) * wind, -1.12 + pant * 0.05, open) * k, 0, 0, 0.9 * clamp(open, 0, 1) * k)
	hip(0, (mix(-0.4 * wind, -0.25, open) + pant * 0.03 * open) * k, (0.55 * lunge - 0.2 * wind) * k)
	feet(0.4 * lunge, -0.3 * lunge)
	P[LX], P[RX] = w + 0.05, w + 0.05
end
function ACTS.cast(t: number, len: number, w: number) -- the rod goes far back, waits, and whips over the head
	local wind, go = ease(t / (len * 0.5)), snap((t - len + 0.12) / 0.16)
	local k = 1 - ease((t - len - 0.25) / 0.25)
	arms(mix(-1.1 * wind, 0.5, go) * k, mix(-3.0 * wind, -1.05, go) * k, -0.5, mix(-0.85 * wind, -0.1, go) * k, 0.2)
	body(mix(-0.3 * wind, 0.4, go) * k, mix(-0.55 * wind, 0.3, go) * k, 0)
	head(mix(0.1, -0.3, go) * k, mix(0.5 * wind, -0.25, go) * k, 0, 0.5 * clamp(go, 0, 1) * k)
	hip(0, mix(-0.12 * wind, -0.28, go) * k, mix(-0.35 * wind, 0.35, go) * k)
	feet(mix(0.35 * wind, 0.65, go) * k, mix(-0.4 * wind, -0.45, go) * k)
	P[LX], P[RX] = w + 0.08, w + 0.08
end
function ACTS.reel(t: number, len: number, w: number) -- nothing on the hook: winds like mad, and the line is stuck
	local u = ease(t / 0.18) * (1 - ease((t - len + 0.2) / 0.2))
	local q = t * 19
	local jerk = max(0, sin(t * 6.5)) ^ 3
	arms((-1.05 + sin(q) * 0.28) * u, (-1.0 - jerk * 0.35) * u, (-1.0 + cos(q) * 0.4) * u, -0.45 * u, 0)
	P[ALY], P[ALZ] = -0.45 * u, -0.05 * u
	body((-0.12 - jerk * 0.25) * u, -0.2 * u, sin(t * 13) * 0.05 * u)
	head((0.35 - jerk * 0.2) * u, 0.15 * u, sin(t * 13) * 0.12 * u, 0.6 * u)
	hip(0, (-0.25 - jerk * 0.1) * u, (-0.1 - jerk * 0.2) * u)
	feet(0.55 * u, -0.45 * u)
	P[LX], P[RX] = w + 0.12 * u, w + 0.12 * u
end
function ACTS.haul(t: number, len: number, w: number) -- got one! Throws his whole weight back
	local pull = snap(t / (len * 0.6))
	local k = 1 - ease((t - len) / 0.28)
	arms(-1.3 * k, mix(-1.0, -2.2, pull) * k, -0.9 * k, -0.7 * k, 0.05)
	body(mix(0.35, -0.42, pull) * k, 0, 0)
	head(mix(-0.2, 0.3, pull) * k, 0, 0, 0.9 * k)
	hip(0, mix(-0.1, -0.35, pull) * k, mix(0.2, -0.4, pull) * k)
	feet(0.6 * k, -0.35 * k)
	P[LX], P[RX] = w + 0.08, w + 0.08
end

-- ---------- Dances ----------
-- b goes up by pi with every beat. Each kind has a few that suit it
local DANCES = {}
function DANCES.hands(b: number) -- both hands in the air, bouncing
	local f, g = sin(b), abs(sin(b))
	arms(-2.75 + sin(b - 0.5) * 0.35, -2.75 - sin(b - 0.5) * 0.35, -0.35 + cos(b) * 0.35, -0.35 - cos(b) * 0.35, 0.35)
	body(0, f * 0.2, f * -0.16)
	head(0.2 - g * 0.3, 0, f * 0.28, 0.4)
	hip(f * 0.2, g * 0.42 - 0.3, 0)
	P[AIR] = g > 0.7 and 0.6 or 0
	feet(0, 0)
	P[LX], P[RX], P[SQ] = 0.15, 0.15, (1 - g) * 0.12
end
function DANCES.point(b: number) -- the point: up, hold, across, hold
	local n = floor(b / pi)
	local a = mix(n % 2 == 0 and -1 or 1, n % 2 == 0 and 1 or -1, snap((b / pi - n) / 0.45))
	local up, down = (a + 1) / 2, (1 - a) / 2
	arms(-0.9, mix(-0.5, -2.75, up), -1.9, -0.05, 0.55)
	P[ARY], P[ARZ], P[ALZ] = down * -0.7, mix(-0.35, 0.55, up), 0.35
	body(0.05 + down * 0.15, a * -0.35, a * 0.14)
	head(-0.1, a * -0.4, a * -0.1, 0.2)
	hip(a * -0.3, -0.16, 0)
	feet(0, 0.1, 0, up * 0.1)
	P[LX], P[RX] = 0.25, 0.25
end
function DANCES.running(b: number) -- the running man, on the spot: one foot slides back while the other one comes up
	local f, c = sin(b), cos(b)
	arms(f * 0.95, -f * 0.95, -1.6 - c * 0.2, -1.6 + c * 0.2, 0.15)
	body(0.22, f * -0.25, 0)
	head(-0.1 + abs(c) * 0.2, f * 0.15, 0, 0.2)
	hip(0, -0.24 + abs(f) * 0.2, 0.05)
	feet(f * 0.55, -f * 0.55, max(0, c) * 0.75, max(0, -c) * 0.75)
end
function DANCES.twist(b: number) -- shoulders one way, hips the other, elbows out. Lower and lower, and up again
	local f, low = sin(b), 0.5 - 0.5 * cos(b * 0.25)
	arms(-1.0 + f * 0.75, -1.0 - f * 0.75, -1.35 + f * 0.35, -1.35 - f * 0.35, 0.85)
	body(0.1 + low * 0.18, f * 1.15, sin(b * 0.5) * 0.2)
	head(-0.1 - low * 0.15, f * -0.6, sin(b * 0.5) * -0.15, 0.3)
	hip(sin(b * 0.5) * 0.22, -0.12 - low * 0.55, -low * 0.1)
	feet(0.12, 0.12, max(0, f) ^ 3 * 0.12, max(0, -f) ^ 3 * 0.12)
	P[LX], P[RX] = 0.32, 0.32
	P[YAW] = f * -0.62
end
function DANCES.robot(b: number) -- every part stops with a click
	local n = floor(b / pi)
	local k = snap((b / pi - n) / 0.22)
	local function pick(i, m)
		return ((sin((i + m) * 91.7) * 4375.8) % 1 - 0.5) * 2
	end
	local function at(m)
		return mix(pick(n - 1, m), pick(n, m), k)
	end
	arms(-0.8 + at(1) * 0.9, -0.8 + at(2) * 0.9, -1.55, -1.55, 0.12)
	body(0, at(3) * 0.5, 0)
	head(0, at(4) * 0.8, 0)
	hip(0, -0.12 - k * (1 - k) * 0.4, 0)
	feet(0, 0, n % 4 == 0 and bump(k, 1) * 0.4 or 0, n % 4 == 2 and bump(k, 1) * 0.4 or 0)
	P[LX], P[RX] = 0.08, 0.08
end
function DANCES.claws(b: number) -- like in the old music video: claws left, claws right, shoulders up
	local h = b * 0.5
	local n = floor(h / pi)
	local a = mix(n % 2 == 0 and -1 or 1, n % 2 == 0 and 1 or -1, snap((h / pi - n) / 0.4))
	arms(-1.75 + sin(b) * 0.2, -1.75 + sin(b) * 0.2, -1.1, -1.1, 0.25)
	body(0.2, a * 0.65, a * -0.08)
	head(0.05 + abs(sin(b)) * -0.2, a * 0.25, a * -0.3, 0.5)
	hip(a * 0.32, -0.22 - abs(sin(b)) * 0.12, 0)
	feet(a * 0.2, a * -0.2, max(0, -a * cos(h)) * 0.3, max(0, a * cos(h)) * 0.3)
	P[LX], P[RX] = 0.3, 0.3
	P[SQ] = 0.1
end
function DANCES.sway(b: number) -- the slow song: both arms up, all the way over to one side, and all the way back
	local f = sin(b * 0.5)
	local late = sin(b * 0.5 - 0.55)
	arms(-2.95, -2.95, -0.15, -0.15, 0)
	P[ALZ], P[ARZ] = 0.22 + late * 0.75, 0.22 - late * 0.75
	body(-0.04, 0, f * -0.34)
	head(-0.12, 0, late * -0.32, 0.2)
	hip(f * 0.5, -0.14 - cos(b * 0.5) ^ 2 * 0.14, 0)
	feet(0, 0, max(0, -f) ^ 2 * 0.24, max(0, f) ^ 2 * 0.24)
	P[LX], P[RX] = 0.34, 0.34
	P[YAW] = sin(b * 0.125) * 0.35
end
function DANCES.belly(b: number) -- for those who have something to move
	local f, g = sin(b), sin(b - 0.9)
	arms(-2.2 + g * 0.25, -2.2 - g * 0.25, -0.9, -0.9, 0.7)
	body(-0.12 + cos(b) * 0.08, 0, f * 0.2)
	head(0, g * 0.25, f * -0.25, 0.4)
	hip(f * -0.36, -0.2 + abs(f) * 0.08, cos(b) * 0.16)
	feet(0, 0)
	P[LX], P[RX], P[SQ] = 0.25, 0.25, max(0, cos(2 * b)) * 0.1
end
local SUITS = {
	walker = { "hands", "claws", "running", "twist", "point" }, runner = { "running", "twist", "hands" }, bomber = { "hands", "running" }, coach = { "running", "hands" }, courier = { "running", "point" },
	brute = { "belly", "claws" }, spitter = { "belly", "sway" }, cook = { "belly", "twist" }, gran = { "sway", "twist" }, hush = { "sway" }, nurse = { "twist", "sway" }, washer = { "twist", "hands" },
	lid = { "robot", "point" }, mole = { "twist", "claws" }, frog = { "hands", "twist" }, sheet = { "sway", "claws" }, trench = { "robot", "sway" }, trolley = { "twist", "hands" }, paster = { "point", "sway" }, ladder = { "point", "claws" },
	foreman = { "running" }, tyreking = { "belly" }, frost = { "belly" }, ringmaster = { "point" }, dj = { "point" }, captain = { "sway" }, queen = { "belly" }, professor = { "robot" }, mayor = { "sway" }, gong = { "robot" }, purl = { "twist" }, suds = { "belly" }, oak = { "sway" }, slobber = { "belly" },
	mutt = { "hands" }, gobbler = { "robot" }, lamppost = { "sway", "robot" }, angler = { "point", "belly" }, heap = { "belly" }, floaty = { "hands", "twist" },
}
Animate.DANCES, Animate.SUITS = DANCES, SUITS

-- ---------- Things that only one of them has, moving whatever the rest does ----------
local ALSO = {}
function ALSO.trolley(J: Many, e: any, f: any, now: number, s: number)
	local fast = clamp(e.v / 30, 0, 1)
	local rock = f.state == "trolley" and now - e.actAt < e.actLen and sin((now - e.actAt) * 13) * 0.3 or 0
	local y = f.state == "rise" and 0 or -P[Y] -- the wheels stay on the street
	J.cart = V(0, (y + abs(sin(now * 31)) * 0.09 * fast) * s, rock * 0.7 * s) * A(sin(now * 27) * 0.02 * fast - abs(rock) * 0.35, sin(now * 9) * 0.03 * fast + f.S[3] * -0.4, 0)
	J.tail = A(-0.9 + fast * 0.9 + loose(f) * -1.4 + sin(now * 13) * 0.14 * (0.3 + fast), f.S[3] * 2 + sin(now * 8 + e.phase) * 0.12, 0)
end
function ALSO.ladder(J: Many, e: any, f: any, now: number)
	J.steps = A(-0.06 + loose(f) * 0.35, 0, 0.1 - f.S[3] * 0.5 + sin(f.w * TAU - 0.9) * 0.05)
end
function ALSO.gong(J: Many, e: any, f: any, now: number)
	J.pend = A(loose(f) * -0.5, 0, sin(now * pi * 2) * 0.42) -- once a second, there and back
	local n = now * 2
	J.bigHand = A(0, 0, -(floor(n) + snap(n % 1 / 0.3)) * pi / 6 % TAU - (e.act == "hands" and now * 5 or 0))
end
function ALSO.purl(J: Many, e: any, f: any, now: number, s: number)
	J.scarf = A(-0.12 - clamp(e.v / 40, 0, 0.8) - loose(f) * 1.2 + sin(now * 4) * 0.08, f.S[3] * 1.5 + sin(now * 2.6) * 0.2, 0)
	J.wool = V(0, max(0, cos(f.w * 2 * TAU - 1.6)) * 0.1 * s, 0) * A(loose(f) * -0.4, 0, f.S[3] * 0.5 + sin(now * 2.5) * 0.05)
end
function ALSO.suds(J: Many, e: any, f: any, now: number, s: number, dt: number)
	f.drum = (f.drum + (e.act == "spin" and 26 or 3.2) * dt) % TAU
	J.drum = A(0, 0, f.drum)
	J.foam = V(0, sin(now * 6.1) * 0.05 * s, 0) * A(sin(now * 3.3) * 0.05 - loose(f) * 0.8, 0, sin(now * 4.7) * 0.06 + f.S[3] * 0.8)
end
function ALSO.oak(J: Many, e: any, f: any, now: number) -- the branches: they sway in a wind of their own, swing on after every step, and rattle when it is hit or shakes them
	local act = e.act and now - e.actAt or 9
	local rattle = min(0.12, abs(f.S[7]) * 0.3) + (e.act == "acorns" and act < e.actLen + 0.3 and 0.1 or e.act == "roots" and act > e.actLen and act < e.actLen + 0.5 and 0.06 or 0)
	J.crown = A(clamp(sin(now * 1.3) * 0.03 - loose(f) * 0.5 + sin(now * 45) * rattle * 0.6, -0.15, 0.15), sin(now * 0.8) * 0.04, clamp(sin(now * 1.7 + 0.8) * 0.05 + f.S[3] * 0.5 + sin(now * 39) * rattle, -0.15, 0.15)) -- not more: the nest sits on the stump
end
function ALSO.slobber(J: Many, e: any, f: any, now: number, s: number) -- hangs over the lip, straight down however far it bends, and never through the street or back into the throat. While it is out, this is only the root of it: Zoo.luau draws the long part
	local P, act = P, e.act and now - e.actAt or 99
	local t = e.act == "tongue" and act - e.actLen or -1
	local lean, low = P[BX] + P[HX] + max(0, P[JAW]), max(0, -P[Y])
	if t > -0.05 and t < (e.licked and 0.62 or 1.78) then
		J.tongue = V(0, 0, 0.3 * s) * A(-1.35 - max(0, lean) * 0.6, 0, sin(now * 19) * 0.06)
	else
		J.tongue = A(clamp(-lean * 1.05 - low * 0.5 - 0.22 + sin(now * 3.4 + e.phase) * 0.07, -1.9, -0.05), 0, sin(now * 1.9 + e.phase) * 0.08 + f.S[3] * 0.6)
	end
end

local GONE = V(0, -300, 0) -- burst: under the street
local function burstYet(e: any, f: any) -- once the balloons are gone they do not come back, whatever the nurse does
	if (e.hp or 100) <= 50 then
		f.popped = true
	end
	return f.popped
end
function ALSO.floaty(J: Many, e: any, f: any, now: number)
	J.balloons = burstYet(e, f) and GONE or A(loose(f) * -0.9 - P[BX] * 0.7 - clamp(e.v / 40, 0, 0.35), 0, f.S[3] * -1.2 - P[BZ] * 0.7 + sin(now * 1.3 + e.phase) * 0.12)
end
function ALSO.mutt() -- wider, and the lower jaw comes off
	P[JAW] = min(P[JAW], 0.32)
end
function ALSO.gobbler() -- a lid cannot go down into the bin, or turn round
	P[HX], P[HY], P[HZ] = min(P[HX], 0), 0, 0
end

-- ---------- Those with a way of moving of their own ----------
-- walk, claw, rise, dance and acts in place of the usual ones. claw = false: does not do that at all
local OWN = { gobbler = { claw = false }, bomber = { claw = false } } :: { [string]: any }
-- On four legs. The arms are the front legs, the body lies level and turns around the hips at the back.
-- A paw of the front, seen from where it stands: up, on (forwards). The elbow points back
local function paw(f: any, P: { number }, i: number, out: number, up: number, on: number)
	local b, a, c = P[BX], f.upper, f.fore
	local down = f.bodyY + P[Y] - P[SQ] + f.armY * cos(b) - f.armZ * sin(b) - up
	local far = f.armZ + on - P[Z] - f.armY * sin(b) - f.armZ * cos(b)
	local d = clamp(sqrt(down * down + far * far), abs(a - c) + 0.15, (a + c) * 0.9995)
	local k = acos(clamp((a * a + d * d - c * c) / (2 * a * d), -1, 1))
	local low = acos(clamp((c * c + d * d - a * a) / (2 * c * d), -1, 1))
	P[i], P[i + 1], P[i + 2], P[i + 3] = atan2(-far, max(0.1, down)) + k - b, 0, clamp(atan2(out, max(0.5, down)), -0.6, 0.6), -(k + low)
end
local function stand4(f: any, P: { number }) -- all four on the street, right below
	paw(f, P, ALX, 0, 0, 0)
	paw(f, P, ARX, 0, 0, 0)
end
-- One paw, front or back. side and z: where its shoulder or hip is. Keeps out, up and on in q
local function tread(f: any, q: any, u: number, down: number, land: number, lift: number, s: number)
	local x, z, sr, cr, side = f.x, f.z, f.sr, f.cr, q.side
	if u < down then
		if not q.on then
			q.on = true
			local lz = q.oz4 + land * (1 - 2 * u / down)
			q.x, q.z = x + (side * cr + lz * sr) * s, z + (lz * cr - side * sr) * s
		end
		local dx, dz = (q.x - x) / s, (q.z - z) / s
		local out, on, far = dx * cr - dz * sr - side, dx * sr + dz * cr - q.oz4, q.far
		if abs(on) > far or abs(out) > far * 0.6 then -- further than it can reach: it drags along
			on, out = clamp(on, -far, far), clamp(out, -far * 0.6, far * 0.6)
			local lx, lz = out + side, on + q.oz4
			q.x, q.z = x + (lx * cr + lz * sr) * s, z + (lz * cr - lx * sr) * s
		end
		q.out, q.up, q.fwd = out, 0, on
	else
		if q.on then
			q.on = false
			q.ox, q.oz = q.out, q.fwd
		end
		local t = (u - down) / (1 - down)
		local k = t * t * (3 - 2 * t)
		q.out, q.up, q.fwd = mix(q.ox, 0, k), lift * sin(pi * t * (1.5 - 0.5 * t)), mix(q.oz, land, k)
	end
end
local function gallop(e: any, f: any, p: any, s: number, now: number, dt: number)
	local P, G = P, f.paws
	if not G then
		f.L.side, f.L.oz4, f.R.side, f.R.oz4 = f.hip, f.legZ, -f.hip, f.legZ
		local front = f.legZ + f.armZ
		G = { f.L, f.R, { side = f.foreX, oz4 = front }, { side = -f.foreX, oz4 = front } }
		for _, q in G do
			q.on, q.x, q.z, q.ox, q.oz, q.out, q.up, q.fwd, q.far = false, 0, 0, 0, 0, 0, 0, 0, f.leg * 0.62
		end
		f.paws = G
	end
	if not f.walks then
		f.walks = true
		for _, q in G do
			q.on, q.ox, q.oz, q.out, q.fwd = false, 0, 0, 0, 0
		end
	end
	local v, S = f.v, f.S
	local speed, size = abs(v) / s, f.leg
	local go, quick = clamp(speed / 2.2, 0, 1), clamp((speed - 3) / 6, 0, 1)
	local half, down = size * mix(0.24, p.amp, quick), mix(0.6, 0.3, quick)
	local more = (f.far / s + abs(f.turn) * f.armZ * 0.6) / (2 * half / down)
	if speed < 0.8 then -- stands: a paw in the wrong place is put back
		for i = 1, 4 do
			local q = G[i]
			if not q.on or abs(q.fwd) + abs(q.out) > size * 0.18 then
				more = max(more, dt * 2)
				break
			end
		end
	end
	f.w = (f.w + min(more, dt * 4.6)) % 1
	local w, land, lift = f.w, half * go * (v < 0 and -1 or 1), size * mix(0.16, 0.34, quick)
	tread(f, G[1], w, down, land, lift, s) -- first both at the back, then both at the front: a gallop. Slowly it is a trot
	tread(f, G[2], (w + mix(0.5, 0.9, quick)) % 1, down, land, lift, s)
	tread(f, G[3], (w + mix(0.5, 0.52, quick)) % 1, down, land, lift, s)
	tread(f, G[4], (w + mix(0, 0.4, quick)) % 1, down, land, lift, s)
	local a, idle = w * TAU, now * 1.7 + e.phase
	local rock = cos(a - 1.3) * quick * go -- the front goes up while the back pushes
	local b = -0.15 * rock + clamp(S[1], -0.3, 0.3) * 0.35 + sin(idle) * 0.012 * (1 - go)
	local y = size * (-0.07 + 0.05 * go * cos(2 * a + 1.4) * (0.4 + quick * 0.6))
	local cb, sb, long = cos(b), sin(b), f.upper + f.fore
	for i = 1, 4 do -- a paw that is down has to reach the street
		local q = G[i]
		if q.on then
			if i < 3 then
				y = min(y, reach(f, q.fwd, 0))
			else
				local far = f.armZ + q.fwd - f.armY * sb - f.armZ * cb
				y = min(y, sqrt(max(0.1, long * long - far * far)) * 0.995 - f.bodyY - f.armY * cb + f.armZ * sb)
			end
		end
	end
	hip(0, y, 0)
	P[YAW], P[AIR], P[SQ] = 0, 0, 0
	body(b, 0, 0)
	local L, R = G[1], G[2]
	P[LX], P[LY], P[LZ], P[RX], P[RY], P[RZ] = L.out, L.up, L.fwd, -R.out, R.up, R.fwd
	paw(f, P, ALX, G[3].out, G[3].up, G[3].fwd)
	paw(f, P, ARX, -G[4].out, G[4].up, G[4].fwd)
	local lag = clamp(S[5] - S[1], -0.7, 0.7)
	head(-b * 0.7 - lag * 0.6 + cos(a - 2) * 0.1 * quick * go + sin(idle * 0.6) * 0.06, clamp((e.bank or 0) * 0.5, -0.4, 0.4) + sin(idle * 0.45) * 0.3 * (1 - go), S[3] * -0.8 + (f.r2 - 0.5) * 0.25, 0.06 + abs(sin(now * 9 + e.phase)) * 0.12)
	return a, go
end
local function snapping(e: any, f: any, s: number, now: number) -- rears up on its back legs, and comes down with its teeth
	local k, G = f.reach, f.paws
	local u = (now * 1.35 + e.phase) % 1
	local wind, hit = ease(u / 0.35) * (1 - speedup((u - 0.4) / 0.14)), u > 0.4 and exp(-((u - 0.56) * 8) ^ 2) or 0
	P[BX] += (hit * 0.16 - wind * 0.3) * k
	P[Z] += (hit * 0.3 - wind * 0.2) * k
	P[Y] -= (hit * 0.12 + wind * 0.1) * k
	P[HX] += (hit * 0.25 - wind * 0.15) * k
	P[JAW] += (wind * 0.4 - hit * 0.1) * k
	paw(f, P, ALX, G[3].out, G[3].up + wind * 0.55 * k, G[3].fwd + wind * 0.4 * k)
	paw(f, P, ARX, -G[4].out, G[4].up + wind * 0.35 * k, G[4].fwd + wind * 0.2 * k)
end
OWN.lamppost = { -- so tall that a little is a lot: only the arms chop, one after the other
	claw = function(e: any, f: any, s: number, now: number)
		local k, q = f.reach, now * 4.2 + e.phase
		local l, r = max(0, sin(q)), max(0, -sin(q))
		to(ALX, -0.5 - l * 1.7, k) to(ARX, -0.5 - r * 1.7, k) to(FL, -0.35 - l * 0.4, k) to(FR, -0.35 - r * 0.4, k)
		P[BX] += (0.07 + sin(q * 2) * 0.03) * k
		P[BY] += sin(q) * 0.12 * k
		P[HX] += 0.16 * k
	end,
}
OWN.mutt = {
	walk = gallop, claw = snapping, acts = {},
	rise = function(e: any, f: any, u: number) -- digs itself out, nose first, and shakes off the soil
		rest(0.05)
		local up, out = ease(u / 0.6), ease((u - 0.55) / 0.3)
		local tall, dig = f.leg + 3, sin(u * 34)
		hip(0, -tall * (1 - up) - 0.1 + bump(u - 0.5, 0.3) * 0.5, 0)
		P[AIR] = 1 - out
		body(-0.75 * (1 - out) * (1 - 0.4 * up), 0, 0)
		local shake = bump(u - 0.68, 0.32) * sin(u * 70)
		head(-0.2 * (1 - out), shake * 0.4, shake * 0.45, 0.35)
		stand4(f, P)
		to(ALX, -1.5 + dig * 0.55, 1 - out) to(ARX, -1.5 - dig * 0.55, 1 - out) to(FL, -0.4 - dig * 0.3, 1 - out) to(FR, -0.4 + dig * 0.3, 1 - out)
	end,
	dance = function(e: any, f: any, b: number) -- bows with its back in the air and wags, then up on its back legs, paddling
		rest(0.08)
		local g, q = sin(b * 0.5), sin(b * 2)
		local bow, up = max(0, g), max(0, -g)
		hip(q * 0.12 * bow, -0.12 - up * 0.3 + abs(sin(b)) * 0.1, -0.15 * bow)
		body(bow * 0.3 - up * 0.75, 0, 0)
		head(-bow * 0.35 + up * 0.45, sin(b) * 0.2, sin(b) * 0.3, 0.35)
		feet(0.1, -0.1, max(0, q) * 0.15 * bow, max(0, -q) * 0.15 * bow)
		stand4(f, P)
		local k = ease(up * 2.5)
		to(ALX, -0.75 + q * 0.4, k) to(ARX, -0.75 - q * 0.4, k) to(FL, -0.7, k) to(FR, -0.7, k)
		P[YAW] = sin(b * 0.125) * 0.8
	end,
}
OWN.mutt.acts.dizzy = function(t: number, len: number, w: number, f: any) -- sits down hard, and its head goes round
	local u = snap(t / 0.2) * (1 - ease((t - len + 0.25) / 0.25))
	local q = t * 6
	hip(sin(q) * 0.06 * u, -f.leg * 0.42 * u, 0)
	body(-0.27 * u, 0, 0)
	head((0.25 + cos(q) * 0.22) * u, sin(q) * 0.3 * u, sin(q) * 0.45 * u, 0.3)
	feet(0.45 * u, 0.4 * u)
	P[LX], P[RX] = 0.05 + 0.25 * u, 0.05 + 0.25 * u
	stand4(f, P)
	P[ALZ], P[ARZ] = 0.12 * u, 0.12 * u
end
function ACTS.pounce(t: number, len: number, w: number, f: any) -- low at the front, a wiggle at the back, and off it goes, stretched out
	local go = t - len
	if go < 0 then
		local u, wag = ease(t / 0.22), sin(t * 26) * ease((t - 0.25) / 0.2)
		hip(wag * 0.09, -f.leg * 0.24 * u, -0.25 * u)
		body(0.12 * u, 0, 0)
		head(-0.3 * u, 0, wag * -0.05, 0.1 + 0.15 * u)
		feet(0.1 * u, -0.15 * u)
		if f.paws then
			stand4(f, P)
		end
	else
		local v = clamp(go / 0.38, 0, 1)
		hip(0, sin(v * pi) * 1.5 - 0.1, 0.2)
		P[AIR] = 1
		body(mix(-0.35, 0.3, v), 0, 0)
		head(mix(-0.1, -0.35, v), 0, 0, 0.5)
		arms(mix(-1.5, -1.0, v), mix(-1.4, -0.9, v), -0.25, -0.3, 0.05)
		feet(mix(-1.0, 0.1, v), mix(-0.85, 0.2, v), 0.45, 0.5)
	end
	P[LX], P[RX] = 0.05, 0.05
end
-- Under its balloons: no feet on the ground, everything dangles
local HIGH = 2.3
-- Without them it lies on its belly: its feet are not made to stand on. It drags itself along with its arms
local function crawl(e: any, f: any, q: number, go: number)
	rest(0.1)
	local l, r = sin(q), sin(q + pi)
	hip(0, 0.7 - f.leg, 0)
	P[AIR] = 1
	body(1.32, l * 0.16 * go, l * 0.1 * go)
	head(-0.75 + sin(q * 2) * 0.06, l * -0.15 * go, sin(q * 0.5) * 0.12, 0.2)
	arms(-2.35 - l * 0.6 * go, -2.35 - r * 0.6 * go, -0.25 - max(0, -l) * 0.5 * go, -0.25 - max(0, -r) * 0.5 * go, 0.3)
	feet(-1.35 + l * 0.12 * go, -1.35 + r * 0.12 * go, 0.15 + max(0, r) * 0.15 * go, 0.15 + max(0, l) * 0.15 * go)
end
local function drift(e: any, f: any, p: any, s: number, now: number, dt: number, dash: boolean, again: boolean)
	if burstYet(e, f) then
		f.high, f.walks, f.L.on, f.R.on = 0, false, false, false
		f.w = (f.w + abs(f.v) / s * dt * 0.16) % 1
		crawl(e, f, f.w * TAU, clamp(abs(f.v) / 2, 0, 1))
		return 0, 0
	end
	local P, S, q = P, f.S, now * 1.5 + e.phase
	local go, slack = clamp(f.v / 8, -1, 1), loose(f)
	f.walks, f.L.on, f.R.on = false, false, false
	rest(0.05)
	f.high = HIGH + sin(q) * 0.28
	hip(sin(q * 0.6) * 0.2, f.high, 0)
	P[AIR] = 1
	body(0.16 + go * 0.14 + S[1] * 0.6, sin(q * 0.4) * 0.12, sin(q * 0.6 - 0.8) * 0.1 + S[3])
	head(0.15 - go * 0.1, sin(q * 0.5) * 0.35, sin(q * 0.6 - 1.4) * 0.12, 0.2)
	arms(-2.85 + sin(q * 0.8) * 0.12, -0.7 + sin(q) * 0.15 + slack, -0.15, -0.9, 0.12)
	feet(-0.2 * go - slack * 0.8 + sin(q * 1.3) * 0.22, -0.3 * go - slack * 0.8 - sin(q * 1.3 - 0.6) * 0.22, 0.18 + max(0, sin(q * 1.3)) * 0.2, 0.12 + max(0, -sin(q * 1.3)) * 0.2)
	return 0, 0
end
OWN.floaty = {
	walk = drift,
	claw = function(e: any, f: any, s: number, now: number) -- on the street it grabs at your ankles, from up there it only waves
		local k, q = f.reach * (f.popped and 1 or 0.4), now * 7 + e.phase
		P[ALX] += sin(q) * 0.35 * k
		P[ARX] -= sin(q) * 0.35 * k
		P[JAW] += abs(sin(q)) * 0.3 * k
	end,
	rise = function(e: any, f: any, u: number) -- the balloons come up first and pull it out
		rest(0.05)
		f.high = mix(-9.5, HIGH, ease(u) * (1 + bump(u - 0.6, 0.4) * 0.05))
		hip(0, f.high, 0)
		P[AIR] = 1
		body(0.1, sin(u * 9) * 0.25 * (1 - u), sin(u * 12) * 0.12 * (1 - u))
		head(0.1, 0, sin(u * 12) * -0.15 * (1 - u), 0.3)
		arms(-2.85, -0.7 - (1 - u) * 1.4, -0.15, -0.9, 0.12)
		feet(-0.1, 0.1, 0.1, 0.1)
	end,
	acts = {
		dizzy = function(t: number, len: number, w: number, f: any, e: any) -- flat on its belly, and its head goes round
			crawl(e, f, 0, 0)
			local u, q = 1 - ease((t - len + 0.3) / 0.3), t * 6
			P[HX] += cos(q) * 0.2 * u
			P[HY] += sin(q) * 0.3 * u
			P[HZ] += sin(q) * 0.4 * u
			P[ALX] += 0.35 * u
			P[Y] += bump(t - 0.1, 0.25) * 0.35
		end,
	},
	dance = function(e: any, f: any, b: number)
		if burstYet(e, f) then -- lying down: beats the street with its hands
			crawl(e, f, 0, 0)
			P[ALX] -= max(0, sin(b)) * 0.5
			P[ARX] -= max(0, -sin(b)) * 0.5
			P[HZ] += sin(b) * 0.3
			return
		end
		local list = SUITS.floaty
		DANCES[list[(e.id or 0) % #list + 1]](b)
		P[Y] += HIGH -- up there as well
		P[AIR] = 1
		feet(sin(b) * 0.3, -sin(b) * 0.3, 0.15 + max(0, sin(b)) * 0.3, 0.15 + max(0, -sin(b)) * 0.3)
	end,
}

-- ---------- One zombie, one frame ----------
local CALM = { walker = true, runner = true, spitter = true, bomber = true, gran = true, cook = true, nurse = true, courier = true, washer = true, paster = true, ladder = true } -- those whose habits stay above the hips
local was, kv, ks, kr = -1, 0, 0, 0 -- how much of a change comes through in one frame
local TIGHT, SLACK = {}, {} -- the springs of small ones and of big ones, for this frame
local function tune(C: any, d: number, big: number)
	C[1], C[3], C[5], C[7] = d * 130 * big, d * 110 * big, d * 60 * big, d * 150
	C[2], C[4], C[6], C[8] = 1 / (1 + d * 9 * big + d * C[1]), 1 / (1 + d * 9 * big + d * C[3]), 1 / (1 + d * 5.5 * big + d * C[5]), 1 / (1 + d * 10 + d * C[7])
end
-- e.v is its speed in studs a second; near is the gap to the nearest player. e.x, e.z and e.rot: where it is
-- busy: there are very many. Those further away then get a new pose every second frame (they still move in every frame)
function Animate.foe(J: Many, e: any, now: number, dt: number, near: number, busy: boolean?)
	local p, s, age = GAIT[e.kind], e.m.scale, now - e.born
	local f = e.f
	if not f then
		f = fresh(e)
		e.f = f
	end
	if busy and near > 26 and f.kept and f.state == "walk" and f.len == 0 and f.m == e.m and not e.under then
		f.kept, f.owed = false, dt
		for k, turn in f.J do
			J[k] = turn
		end
		return f.move
	end
	dt += f.owed
	f.owed = 0
	if dt ~= was then -- the same for almost all of them
		was, kv, ks, kr = dt, 1 - exp(-12 * dt), 1 - exp(-4.5 * min(dt, 0.1)), 1 - exp(-9 * dt)
		tune(TIGHT, min(dt, 0.1), 1)
		tune(SLACK, min(dt, 0.1), 0.6)
	end
	P = f.P
	if f.m ~= e.m then
		measure(f, e.m, GAIT[e.kind] and GAIT[e.kind].sole)
	end
	if e.kind == "mole" then
		J.mound = V(0, -4 * s, 0)
		if e.under then -- only the soil shows
			J.mound = V(sin(now * 31) * 0.12, 5.9 * s + abs(sin(now * 17)) * 0.3, 0) * A(sin(now * 23) * 0.1, now * 2, 0)
			f.state = ""
			f.x, f.z, f.rot = e.x or 0, e.z or 0, e.rot or 0
			return V(0, -6 * s, 0)
		end
	end
	-- How it moved since the last frame
	local x, z, rot = e.x or 0, e.z or 0, e.rot or 0
	local dx, dz, S = x - f.x, z - f.z, f.S
	local far, turned = sqrt(dx * dx + dz * dz), rot - f.rot
	if turned ~= 0 then
		f.rot, f.sr, f.cr = rot, sin(rot), cos(rot)
		turned = (turned + pi) % TAU - pi
	end
	f.x, f.z, f.turn = x, z, turned
	if far > 9 then -- it is suddenly somewhere else
		far, f.walks = 0, false
		S[2] = -7 -- a ringmaster who pops up again: chest out
	elseif dt > 0 then
		f.v += ((dx * f.sr + dz * f.cr) / dt - f.v) * kv
	end
	f.far = far
	if dt > 0 then -- springs: 1 leans with every change of speed, 3 leans into corners, 5 is what hangs behind
		local d, C = min(dt, 0.1), s > 1.4 and SLACK or TIGHT
		f.slow += (f.v - f.slow) * ks
		if e.hitAt and e.hitAt - (f.hitAt or -9) > (s > 1.2 and 0.4 or 0.12) then -- hit: a push for all of them, but no trembling under a hail of nails
			if s > 1.2 then -- big ones flinch: one shoulder is thrown back. Less when it goes on and on
				f.side = -f.side
				S[8] += 18 * clamp(0.35 + (e.hitAt - (f.hitAt or -9)) * 0.55, 0, 1)
			end
			f.hitAt, f.odd = e.hitAt, true
			local k = s > 1.2 and 4 / s or 12
			S[2] = max(S[2] - k, -14)
			S[4] += (f.r1 < 0.5 and k or -k) * 0.45
			S[6] -= k * 1.6
		end
		local gain = (f.v - f.slow) * 0.05
		pull(S, 1, gain > 0.3 and 0.3 or gain < -0.4 and -0.4 or gain, C[1], C[2], d)
		local bank = e.bank or 0
		if abs(bank) + abs(S[3]) + abs(S[4]) > 0.002 then
			pull(S, 3, -clamp(bank, -1, 1) * 0.3 * clamp(abs(f.v) / 5, 0, 1), C[3], C[4], d)
		end
		pull(S, 5, S[1], C[5], C[6], d)
		if S[7] ~= 0 or S[8] ~= 0 then
			pull(S, 7, 0, C[7], C[8], d)
			if abs(S[7]) + abs(S[8]) < 0.01 then
				S[7], S[8] = 0, 0
			end
		end
	end
	-- What is it doing?
	local act, t = e.act, 0
	if act then
		t = now - e.actAt
		if t >= e.actLen + Animate.LINGER[act] or act == "charge" and t > e.actLen + 0.3 and abs(f.v) < 16 then
			e.act, act = nil, nil
		end
	end
	local dash = act == "charge" and t >= e.actLen
	local state = age < RISE and "rise" or e.dance and "dance" or act and not OVER[act] and not dash and act or dash and "dash" or "walk"
	local new = state ~= f.state
	if new then
		local soft = f.state ~= "" and dt > 0
		if soft then
			for i = 1, N do
				f.D[i] = P[i]
			end
		end
		f.state, f.at, f.len = state, now, soft and (state == "walk" and 0.24 or 0.14) or 0
	end
	-- The pose
	local wide, again, own = (p.wide or 0) * 0.4, false, OWN[e.kind]
	if state == "rise" then
		(own and own.rise or rise)(e, f, age / RISE)
		f.walks = false
	elseif state == "dance" then
		rest(wide)
		if own and own.dance then
			own.dance(e, f, now * 7.4 + e.phase * 0.05)
		else
			local list = SUITS[e.kind]
			DANCES[list[(e.id or 0) % #list + 1]](now * 7.4 + e.phase * 0.05)
		end
		f.walks = false
	elseif state == "walk" or dash then
		-- From a distance the upper body of the small ones gets a new pose in every second frame. The feet always do
		again = near > 14 and not new and not f.odd and dt < 0.025 and f.len == 0 and not dash and not act and f.reach < 0.02 and s < 1.2 and CALM[e.kind] and f.v > -5
		f.odd = again
		local a = (own and own.walk or walk)(e, f, p, s, now, dt, dash, again)
		if again then
			f.reach = 0
		elseif dash then -- flat out, head first
			P[BX], P[HX] = 0.85 + sin(2 * a) * 0.05, -0.75
			P[ALX], P[ARX], P[FL], P[FR], P[ALZ], P[ARZ], P[JAW] = 0.9 + cos(a) * 0.35, 0.9 - cos(a) * 0.35, -0.5, -0.5, 0.5, 0.5, 0.6
		else
			f.reach += ((near < 3.2 + s and not (own and own.claw == false) and 1 or 0) - f.reach) * kr
			if act then
				ACTS[act](t, e.actLen, wide, f, e)
			elseif f.reach > 0.02 then
				(own and own.claw or claw)(e, f, s, now)
			end
		end
	else
		rest(wide)
		local move = own and own.acts and own.acts[act] or ACTS[act]
		move(t, e.actLen, wide, f, e)
		P[BX] += S[1] * 0.4 -- hits still show
		f.walks = false
	end
	-- The old pose fades out
	if f.len > 0 then
		local D = f.D
		if new then
			for i = 1, N do
				D[i] -= P[i]
			end
			D[YAW] = (D[YAW] + pi) % TAU - pi
		end
		local u = (now - f.at) / f.len
		if u < 1 and u >= 0 then
			local k = (1 - u) * (1 - u) * (1 + 2 * u)
			for i = 1, N do
				P[i] += D[i] * k
			end
		else
			f.len = 0
		end
	end
	local j = f.S[7]
	if j ~= 0 then -- the flinch goes on top of whatever it does. The arms of somebody who winds up stay where they are
		local g, free = j * f.side, state == "walk" and 1 or 0.3
		P[BX] -= j * 0.3
		P[BY] += g * 0.42
		P[BZ] += g * 0.13
		P[HX] -= j * 0.22
		P[HY] -= g * 0.3
		P[Z] -= j * 0.14
		P[Y] -= abs(j) * 0.07
		P[SQ] += max(0, j) * 0.1
		P[JAW] += max(0, j) * 0.35
		P[ALX] += (j * 0.25 - g * 0.3) * free
		P[ARX] += (j * 0.25 + g * 0.3) * free
		P[ALZ] += max(0, j) * 0.4 * free
		P[ARZ] += max(0, j) * 0.4 * free
	end
	local more = ALSO[e.kind]
	if more then
		more(J, e, f, now, s, dt)
	end
	local move = apply(J, f, s, again)
	f.kept = busy and near > 26
	if f.kept then
		table.clear(f.J)
		for k, turn in J do
			f.J[k] = turn
		end
		f.move = move
	end
	return move
end

-- ---------- Falling over ----------
-- Returns how the model is moved, and nil when there is nothing left to see. d: style 0 to 3, big for bosses, f: what the zombie remembered
-- 0: flat on the back like a plank. 1: the knees give way, then the face. 2: round and round, then sideways. 3: feet in the air
local BIG, SMALL = 1.75, 0.8
Animate.FALLS = 4
-- While it falls, a hand that would go into the street is turned up at the shoulder until it lies on top
local function above(J: Many, f: any, at: CFrame, arm: string, fore: string, i: number, s: number)
	local rels = f.rels
	local shoulder = at * rels[1] * J.body * rels[i]
	local from = shoulder.Position
	local to_ = (shoulder * J[arm] * rels[i + 1] * J[fore] * V3(0, -(f.fore - 0.25) * s, 0)) - from
	local low = 0.35 * s - from.Y
	if to_.Y >= low then
		return
	end
	local far = to_.Magnitude
	local flat = V3(to_.X, 0, to_.Z)
	if flat.Magnitude < far * 0.1 then
		flat = V3(shoulder.LookVector.X, 0, shoulder.LookVector.Z)
	end
	if flat.Magnitude < 0.01 then
		return
	end
	local y = clamp(low / far, -1, 0.98)
	local want = flat.Unit * sqrt(1 - y * y) + V3(0, y, 0)
	local axis = to_:Cross(want)
	if axis.Magnitude < 0.0001 then
		return
	end
	local turn = CFrame.fromAxisAngle(axis.Unit, acos(clamp(to_:Dot(want) / far, -1, 1)))
	local own = shoulder - from
	J[arm] = own:Inverse() * turn * own * J[arm]
end
-- On four legs: over on its side (or on its back, legs in the air), stiff as a board
local function keel(J: Many, f: any, d: any, t: number)
	local s, D, style = d.m.scale, f.D, d.style
	local u = clamp(t / 0.32, 0, 1)
	local down, past = u ^ 1.8, t - 0.32
	local flop = past > 0 and exp(-7 * past) * sin(past * 30) or 0
	local over = style == 3 and 2.75 or 1.52
	local mid = f.bodyY + f.armY * 0.5 -- the middle of its body
	local k = ease(t / 0.14)
	J.body = A(D[BX] * (1 - k) - 0.1 * k, 0, 0)
	J.head = A(mix(D[HX], (style == 3 and 0.55 or -0.45) + flop * 0.3, k), D[HY] * (1 - k), mix(D[HZ], 0.25, k))
	J.armL, J.armR = A(mix(D[ALX], -0.75 - flop * 0.2, k), 0, 0.12 * k), A(mix(D[ARX], -0.35 + flop * 0.2, k), 0, -0.12 * k)
	J.foreL, J.foreR = bend(mix(D[FL], -0.2, k), 0), bend(mix(D[FR], -0.35, k), 0)
	J.legL, J.legR, J.shinL, J.shinR = A(0.45 * k + flop * 0.2, 0, 0.1 * k), A(0.15 * k - flop * 0.2, 0, -0.1 * k), bend(0.3 * k, 0), bend(0.5 * k, 0)
	if f.jaw then
		J.jaw = A(0.32, 0, 0)
	end
	local thick = style == 3 and 1.25 or 0.8
	local sink = ease((t - SMALL + 0.26) / 0.26) * (thick + 2.4)
	local at = V(0, (mid * (1 - down) + thick * down + bump(t, 0.32) * 1.1 + bump(past, 0.18) * 0.18) * s, 0) * A(0, down * (style - 1) * 0.5, (style % 2 == 0 and -1 or 1) * over * down) * V(0, -mid * s, 0)
	above(J, f, at, "armL", "foreL", 2, s)
	above(J, f, at, "armR", "foreR", 4, s)
	return sink > 0 and at - V3(0, sink * s, 0) or at
end
local LAID = { [0] = -1.5, 1.5, -1.45, -1.6 }
function Animate.fall(J: Many, d: any, t: number)
	local s, big = d.m.scale, d.big
	local len = big and BIG or SMALL
	if t >= len then
		return nil
	end
	local f, style = d.f, big and 0 or d.style
	if not f then
		f = fresh(d)
		d.f = f
	end
	P = f.P
	if f.m ~= d.m then
		measure(f, d.m)
	end
	if not d.last then -- the pose it was in
		d.last = true
		for i = 1, N do
			f.D[i] = P[i]
		end
	end
	if style == 1 and f.kind == "lamppost" then -- never on its face: that is all lamp
		style = 0
	end
	if f.paws and f.rels then
		return keel(J, f, d, t)
	end
	local hang, drop = big and 0.52 or 0, big and 0.4 or style == 3 and 0.42 or 0.32
	local u = clamp((t - hang) / drop, 0, 1)
	local down = u ^ 2.2 -- slow at first, like everything that falls
	local past = t - hang - drop -- since it hit the ground
	local bounce = past > 0 and past < 0.2 and sin(past / 0.2 * pi) * (big and 0.05 or 0.12) or 0
	local flop = past > 0 and exp(-7 * past) * sin(past * 30) or 0
	local reel = big and t < hang and sin(t / hang * pi * 3) or 0 -- a boss first staggers
	local fly = 1 - clamp(past / 0.12, 0, 1)
	local hop = style == 3 and 2.2 or style == 1 and 0.25 or 0.9
	local ll, lr, kl, kr
	if style == 1 then
		local knee = ease(t / 0.16)
		arms(-0.4 - 2.6 * u, -0.2 - 2.75 * u, -0.5 * (1 - u), -0.7 * (1 - u) - 0.25 * u, 0.3 + 0.35 * u) -- flat out in front
		body(0.3 * knee * (1 - u), 0, 0.1)
		head(-0.4 * u + 0.35 * (1 - u), 0.5 * u, 0, 0.6)
		ll, lr, kl, kr = mix(-0.55 * knee, 0.1, u), mix(-0.45 * knee, 0.05, u), mix(1.5 * knee, 0.35, u) + flop * 0.5, mix(1.3 * knee, 0.15, u) - flop * 0.4
	else
		-- They fly up first. Then one lies over the head, and the other drops on the belly (0), or beside it (2, 3)
		local v = ease((t - hang - drop * 0.75) / (big and 0.34 or 0.2))
		arms(-1.0 - 1.7 * u + reel * 0.6 + flop * 0.12, -0.8 - 1.7 * u * (1 - v) - reel * 0.6, -0.5 * (1 - u) - 0.3 * v, -0.35, 0.35 + 0.55 * u)
		if style == 0 then
			to(ARX, -0.95 + flop * 0.15, v) to(FR, -0.95, v) to(ARZ, 0.15, v)
			P[ARY] = -0.75 * v
		else
			to(ARX, -0.3 + flop * 0.2, v) to(FR, -0.3, v) to(ARZ, 1.3, v)
		end
		body(-0.35 * (1 - u) + reel * 0.18, reel * 0.2, reel * 0.12)
		head(-0.45 * u * fly + 0.3 * bounce * 8 * 0.4 + reel * 0.2, (d.style - 1) * 0.3, reel * 0.2, 0.6)
		ll, lr, kl, kr = (-0.55 - 0.35 * fly) * u - bounce * 3, (-0.2 - 0.3 * fly) * u - bounce * 1.6, 0.75 * u + abs(flop) * 0.4, 0.35 * u + abs(flop) * 0.3
		if style == 3 then
			ll, lr = ll - 0.7 * fly * u, lr - 0.9 * fly * u
		end
		if big and t < hang then
			ll, lr, kl, kr = -0.15 - max(0, reel) * 0.5, -0.15 - max(0, -reel) * 0.5, 0.35 + max(0, reel) * 0.5, 0.35 + max(0, -reel) * 0.5
		end
	end
	P[SQ] = bounce * 0.6
	local k = 1 - ease(t / 0.12)
	if k > 0 then
		for i = 1, JAW do
			to(i, f.D[i], k)
		end
	end
	J.armL, J.armR, J.foreL, J.foreR = A(P[ALX], P[ALY], P[ALZ]), A(P[ARX], -P[ARY], -P[ARZ]), bend(P[FL], 0), bend(P[FR], 0)
	J.body, J.head = A(P[BX], P[BY], P[BZ]), V(0, -P[SQ] * s, 0) * A(P[HX], P[HY], P[HZ])
	J.legL, J.legR, J.shinL, J.shinR = A(ll, 0, 0.18 * u), A(lr, 0, -0.18 * u), A(kl, 0, 0), A(kr, 0, 0)
	if f.jaw then
		J.jaw = A(P[JAW], 0, 0)
	end
	if f.kind == "floaty" then
		J.balloons = GONE
	elseif f.kind == "gobbler" then
		J.head = A(-0.9 * u - abs(flop) * 0.4, 0, 0)
	end
	local tip = LAID[style] * (down - bounce)
	local thick = f.kind == "floaty" and 0.4 or style == 1 and f.front * 0.75 or f.kind == "lamppost" and 0.9 or f.back * 0.85 -- (the lamp post has a long tail, and that may go in). It lies on its belly or on its back, not in the street
	local up = thick * down + bump(t, drop) * (big and 0 or hop) + bounce * 1.5
	local sink = ease((t - len + 0.26) / 0.26) * (thick + (big and 2.7 or 2.1))
	local dip = big and t < hang and -0.12 or style == 1 and -0.42 * ease(t / 0.16) * (1 - u) * f.leg or 0
	local at = V(reel * 0.15 * s, (up + dip + f.high * (1 - speedup(t / 0.34))) * s, 0) -- high: it was in the air
	if style == 2 then
		at = at * A(0, down * 4 + t * 3, 0) * A(tip, 0, 0.25 * down)
	else
		at = at * A(tip, 0, (d.style - 1) * 0.15 * down)
	end
	if f.rels then
		above(J, f, at, "armL", "foreL", 2, s)
		above(J, f, at, "armR", "foreR", 4, s)
	end
	return sink > 0 and at - V3(0, sink * s, 0) or at
end

-- ---------- Weapons, buddies and pickups ----------
local THING = {}
-- What swings on a thing. S: 1 jump, 3 behind (ears, tail, bag), 5 to the side. Returns the time since the last frame
local function swing(e: any, now: number, up: number?)
	local dt = clamp(now - (e.tick or now), 0, 0.1)
	e.tick = now
	local S = e.S
	if not S then
		S = { 0, 0, 0, 0, 0, 0 }
		e.S, e.slow, e.w = S, e.v or 0, (e.phase or 0) * 0.37 % 1
	end
	if dt > 0 then
		e.slow += (e.v - e.slow) * (1 - exp(-5 * dt))
		spring(S, 1, up or 0, 170, 15, dt)
		spring(S, 3, clamp((e.v - e.slow) * 0.07 + S[2] * 0.06, -0.8, 0.8), 90, 7, dt)
		spring(S, 5, clamp(e.bank or 0, -1, 1), 80, 7, dt)
	end
	return dt, S
end
-- Something was picked up: Main sets Animate.glad to the time. A little hop, each a moment later than the other
Animate.glad = -9
local function glad(e: any, now: number)
	local at = Animate.glad + (e.phase or 0) % 0.25
	if e.a == 2 and e.was2 ~= 2 then -- a dog that has found something
		at = now
		e.gladAt = now
	elseif now >= at and now - at < 0.2 and now - (e.gladAt or -9) > 3 then
		e.gladAt = now
	end
	e.was2 = e.a
	return now - (e.gladAt or -9) < 0.16 and 0.75 or 0
end
local function engine(now: number, q: any) -- a motor that is never quite even
	return sin(now * 47 * q) * 0.6 + sin(now * 71 * q) * 0.4
end
function THING.mower(J: Many, e: any, now: number)
	local _, S = swing(e, now)
	local start = clamp((now - (e.born or -9)) / 0.7, 0, 1) -- coughs, and then it runs
	J.front, J.back = A((e.gone / 0.61) % TAU, clamp(e.bank, -1, 1) * 0.35, 0), A((e.gone / 0.83) % TAU, 0, 0)
	J.fan, J.blade = A(0, now * 31 * start % TAU, 0), A(0, -now * 43 * start % TAU, 0)
	local m = engine(now, 1) * (1 + (1 - start) * 2.5)
	J.body = V(0, abs(m) * 0.07, 0) * A(S[3] * -0.16 + sin(now * 39) * 0.014, 0, m * 0.014 - S[5] * 0.13)
	return CFrame.identity
end
function THING.robot(J: Many, e: any, now: number)
	local _, S = swing(e, now)
	J.brushL, J.brushR = A(0, -now * 17 % TAU, 0), A(0, now * 17 % TAU, 0)
	local blink = (now * 0.55 + e.phase) % 1 < 0.045 and -0.45 or 0
	local look = clamp(sin(now * 1.3 + e.phase) * 2.2, -1, 1) -- looks, stops, looks the other way
	J.eyes = V(look * 0.13 + S[5] * 0.1, blink, 0) * A(0, look * 0.22 + S[5] * 0.25, 0)
	J.ant = A(-S[3] * 1.5 + sin(now * 9) * 0.1, 0, cos(now * 7.3) * 0.1 - S[5] * 0.7)
	J.body = V(0, abs(sin(now * 12)) * 0.08, 0) * A(S[3] * -0.3 + clamp(e.v / 30, 0, 1) * 0.06, 0, S[5] * -0.14 + sin(now * 6) * 0.025)
	return CFrame.identity
end

-- Stiff legs. A paw that is down stays at one spot of the street until it is lifted again
local PAWS = { fl = 0, fr = 0, bl = 0, br = 0 }
local CAP = 9 -- steps in a second, at most
local function paws(J: Many, e: any, dt: number, long: number, amp: number, slow: number, fast: number, quick: number, late: number, last: number, air: number)
	local s, F = e.m.scale, e.F
	local x, z, rot = e.x or 0, e.z or 0, e.rot or 0
	local sr, cr = sin(rot), cos(rot)
	if not F or F.m ~= e.m then
		F = { m = e.m, x = x, z = z, rot = rot, calm = 0 }
		e.F = F
		local g = e.m.rig
		for i, k in g and g.joint or {} do
			if PAWS[k] then
				local at = g.rel[i].Position / s
				table.insert(F, { k = k, x = at.X, z = at.Z, on = false, wx = 0, wz = 0, out = 0, fwd = 0, ox = 0, oz = 0, y = 0, up = true, here = true })
			end
		end
	end
	local far = sqrt((x - F.x) ^ 2 + (z - F.z) ^ 2) / s
	local turned = abs((rot - F.rot + pi) % TAU - pi)
	F.x, F.z, F.rot = x, z, rot
	if far > 12 / s then -- a short cut
		far = 0
		for _, q in F do
			if type(q) == "table" and q.k then
				q.on, q.out, q.fwd = false, 0, 0
			end
		end
	end
	local speed = dt > 0 and far / dt or 0
	local go = clamp(speed / 2.5, 0, 1)
	F.calm = (go > 0.05 or air > 0.05) and 0 or F.calm + dt
	local half = long * amp * (0.45 + 0.55 * quick) * max(go, 0.15)
	-- Very fast ones touch the ground for a moment only, and fly in between
	local down = min(mix(slow, fast, quick), max(0.08, 2 * half * CAP / max(speed, 0.1)))
	if go < 0.3 then
		down = 0.75
	end
	local more = (far + turned * long * 0.7) / (2 * half / down)
	if go < 0.3 then -- stands still with a paw in the wrong place: puts it back
		for i = 1, #F do
			local q = F[i]
			if not q.on or abs(q.fwd) + abs(q.out) > long * 0.16 then
				more = max(more, dt * 2)
				break
			end
		end
	end
	local w = (e.w + min(more, dt * CAP)) % 1
	e.w = w
	local land, lift = go > 0.05 and half or 0, long * 0.4 * max(go, 0.35)
	for i = 1, #F do
		local q = F[i]
		local k = q.k
		local front = k == "fl" or k == "fr"
		local u = (w + (k == "fr" and late or k == "bl" and 0.5 or k == "br" and last or 0)) % 1
		if air > 0.05 then -- in the air: front paws forwards, back paws backwards
			local m = 1 - exp(-16 * dt)
			q.on, q.up, q.here, q.y = false, true, true, mix(q.y, 0.12 * long, m)
			q.fwd, q.out = mix(q.fwd, long * (front and 0.6 or -0.6) * min(1, air * 2), m), mix(q.out, 0, m)
		elseif u < down and not q.late then
			if not q.on then
				local fwd = q.here and q.fwd or land * (1 - 2 * u / down) -- after a jump: right where it is
				local lx, lz = q.x + (q.here and q.out or 0), q.z + fwd
				q.on, q.up, q.here, q.y = true, true, false, 0
				q.wx, q.wz = x + (lx * cr + lz * sr) * s, z + (lz * cr - lx * sr) * s
			end
			local dx, dz = (q.wx - x) / s, (q.wz - z) / s
			local out, fwd = dx * cr - dz * sr - q.x, dx * sr + dz * cr - q.z
			local off = sqrt(out * out + fwd * fwd)
			if off > long * 0.9 then -- further than the leg is long: it goes up early
				q.on, q.late = false, true
				out, fwd = out * long * 0.9 / off, fwd * long * 0.9 / off
			end
			q.out, q.fwd = out, fwd
		elseif u < down then -- waits for its turn to come down again
			local m = 1 - exp(-22 * dt)
			q.out, q.fwd, q.y = mix(q.out, 0, m), mix(q.fwd, land * 0.5, m), mix(q.y, lift * 0.6, m)
			q.up = true
		else
			q.late = false
			if q.up then -- from here
				q.up, q.on, q.ox, q.oz, q.oy = false, false, q.out, q.fwd, q.y
			end
			local v = (u - down) / (1 - down)
			local m = v * v * (3 - 2 * v)
			q.out, q.fwd, q.y = mix(q.ox, 0, m), mix(q.oz, land, m), lift * sin(pi * v) + q.oy * (1 - v)
		end
		local a, b = clamp(q.fwd / long, -0.95, 0.95), clamp(q.out / long, -0.7, 0.7)
		local c = sqrt(max(0.06, 1 - a * a - b * b))
		J[k] = A(-atan2(a, c), 0, math.asin(b)) + V3(0, (q.y - long * (1 - c)) * s, 0)
	end
	return w, go, F.calm
end
-- Buddies on four legs: they trot, and gallop when it is far. long: their legs, bouncy: how much the back bends
local function four(long: number, amp: number, bouncy: number, roll: boolean, tail: number)
	return function(J: Many, e: any, now: number)
		local dt, S = swing(e, now, e.a == 1 and 1 or glad(e, now))
		local s = e.m.scale
		local jump, quick = S[1], clamp(e.v / (long * s * 22), 0, 1)
		e.roll = e.a == 1 or e.roll and jump > 0.05
		local w, go, calm = paws(J, e, dt, long, amp, 0.55, 0.26, quick, mix(0.5, 0.14, quick), mix(1, 0.64, quick), max(0, jump))
		local idle = 1 - go
		local a = w * TAU
		local rock = cos(a - 0.7) * quick * bouncy -- the back goes up and down in a gallop
		local bob = mix(cos(2 * a + 0.6) * 0.5, sin(a - 1.2), quick) * bouncy * go
		local breath = sin(now * 2.3 + e.phase) * 0.02 * idle
		local crouch = S[2] < 0 and max(0, 0.25 - jump) * -S[2] * 0.12 or 0 -- lands soft
		-- Standing around: looks about, tilts its head, shakes itself, or sits down for a while
		local rest_ = clamp(calm * 2.5 - 0.6, 0, 1)
		local turn = now / 3.1 + (e.phase or 0)
		local n = floor(turn)
		local part, what = (turn - n) * 3.1, (sin(n * 12.9898 + (e.phase or 0) * 7.1) * 43758.5453) % 1
		local soft = rest_ * ease(part / 0.35) * (1 - ease((part - 2.7) / 0.4))
		local sit, tilt, shake = 0, 0, 0
		if what < 0.35 and bouncy >= 0.8 then
			sit = soft
		elseif what < 0.6 then
			tilt = soft * (what < 0.48 and 1 or -1)
		elseif what < 0.8 then
			shake = part < 0.8 and rest_ * sin(part / 0.8 * pi) * sin(now * 44) or 0
		end
		J.body = A(rock * -0.24 - S[2] * 0.045 + S[3] * -0.12 - sit * 0.42, S[5] * 0.12, S[5] * -0.22 + sin(a) * 0.05 * go * (1 - quick) + shake * 0.17) + V3(0, (bob * long * 0.3 + breath - crouch - sit * long * 0.2) * s, 0)
		local look = clamp(sin(now * 0.8 + e.phase) * 2, -1, 1) * idle * (1 - abs(tilt))
		J.head = A(rock * 0.2 + cos(2 * a - 0.5) * 0.06 * go + S[3] * 0.2 + (e.a == 2 and 0.18 or 0) + sit * 0.3 - abs(tilt) * 0.12, look * 0.6 + S[5] * 0.35 + shake * 0.3, sin(now * 0.8 + e.phase - 0.4) * 0.16 * idle + tilt * 0.42 - shake * 0.35)
		local happy = e.a == 2 or now - (e.gladAt or -9) < 1.6
		local wag = happy and 24 or 6 + 5 * go + sit * 5
		J.tail = A(S[3] * -0.9 + sin(now * 2.1 + e.phase) * 0.12 * idle - rock * 0.4 + sit * 0.4, sin(now * wag + e.phase) * tail * (happy and 1.25 or 1) - S[5] * 0.6, 0)
		local flick = sin(now * 1.9 + e.phase) > 0.96 and sin(now * 40) * 0.25 or 0
		local flop = S[3] * 0.7 + S[2] * -0.05 + sin(a - 1.6) * 0.22 * quick * bouncy + shake * 0.6
		local perk = -S[3] * 0.4 - abs(tilt) * 0.2
		J.earL, J.earR = A(perk, 0, flop - flick), A(perk, 0, -flop + (what > 0.5 and flick or 0))
		if roll and e.roll and jump > 0.05 then -- a ball of spikes
			return V(0, (jump * 0.9 + 1.2) * s, 0) * A(now * 22 % TAU, 0, 0) * V(0, -1.2 * s, 0)
		end
		return V(0, max(0, jump) * long * 1.7 * s, 0)
	end
end
THING.cat, THING.raccoon, THING.tortoise = four(0.93, 0.8, 1, false, 0.35), four(0.83, 0.78, 0.8, false, 0.4), four(0.52, 0.6, 0.35, false, 0.3)
THING.hedgehog, THING.dog = four(0.57, 0.75, 0.5, true, 0.2), four(1.13, 0.82, 1.25, false, 0.75)
function THING.duck(J: Many, e: any, now: number) -- waddles; the head stays still for a moment and then catches up
	local dt, S = swing(e, now, e.a == 1 and 1 or glad(e, now))
	local s = e.m.scale
	local quick, jump = clamp(e.v / (18 * s), 0, 1), max(0, S[1])
	paws(J, e, dt, 0.78, 0.72, 0.6, 0.3, quick, 0.5, 0, jump * 0.7)
	local go, calm = clamp(e.v / 3, 0, 1), e.F.calm
	local a = e.w * TAU
	local turn = now / 3.7 + (e.phase or 0)
	local n0 = floor(turn)
	local part, what = (turn - n0) * 3.7, (sin(n0 * 12.9898 + (e.phase or 0) * 7.1) * 43758.5453) % 1
	local still = clamp(calm * 2.5 - 0.6, 0, 1)
	local preen = what < 0.35 and still * ease(part / 0.4) * (1 - ease((part - 2) / 0.4)) or 0 -- looks under its own wing
	local shiver = what > 0.7 and part < 0.7 and still * sin(part / 0.7 * pi) * sin(now * 46) or 0 -- from the tail up
	local q = now * 26
	local flap = min(1, jump * 1.4) * (0.75 + sin(q + 0.4 * sin(q)) * 0.75) + quick * (0.35 + sin(a * 2) * 0.2) + abs(S[3]) * 0.5 + abs(shiver) * 0.6
	J.wingL, J.wingR = A(0, 0, flap + preen * 0.55), A(0, 0, -flap)
	local side = sin(a + 0.2) * go
	J.body = V(side * 0.09 * s, cos(2 * a + 0.4) * 0.05 * go * s, 0) * A(quick * 0.12 - S[3] * 0.2 - S[2] * 0.05, cos(a) * 0.14 * go, side * -0.2 - S[5] * 0.15 + shiver * 0.12)
	local n = (2 * e.w) % 1
	local look = clamp(sin(now * 1.1 + e.phase) * 2.5, -1, 1) * (1 - go)
	J.head = V(0, 0, ((n < 0.3 and n / 0.3 or 1 - (n - 0.3) / 0.7) - 0.5) * 0.26 * go * s) * A(S[3] * 0.3 + preen * (0.5 + sin(now * 15) * 0.12), look * 0.7 * (1 - preen) + S[5] * 0.4 + preen * 1.25, side * 0.16 + shiver * 0.3)
	J.tail = A(jump * -0.3, (sin(now * 3 + e.phase) > 0.6 or e.a == 2 or now - (e.gladAt or -9) < 1.6) and sin(now * 24) * 0.45 or side * 0.25 + shiver * 0.5, 0)
	return V(0, jump * 1.7 * s, 0)
end
function THING.rocket(_, e: any, now: number) -- up, over and down, nose first. Wobbles on its way up
	local u = clamp(((e.a or 0) + (now - (e.aAt or now)) * 133) / 100, 0, 1)
	local w = (1 - u) * 0.1
	return V(0, sin(u * pi) * 15, 0) * A(0.25 + 2.6 * ease(u * 0.6 + u * u * 0.4) + sin(now * 37) * w, 0, cos(now * 31) * w) * A(0, now * 14, 0) * V(0, -2.2, 0)
end
function THING.gnome(_, e: any, now: number) -- sings with its whole body: crouches, jumps, leans into the long notes
	local q = now * 12.5
	local h, n = abs(sin(q)), floor(q / pi)
	local g = n % 2 == 0 and 1 or -1
	return V(0, h * 0.95, 0) * A(-0.14 + (1 - h) * 0.2, g * 0.16 * h, g * 0.17 * ease(q / pi - n) + g * -0.085)
end
function THING.star(_, e: any, now: number)
	return V(0, sin(now * 6 + e.phase) * 0.3, 0) * A(0, now * 7, 0) * V(0, 2.2, 0) * A(0, 0, now * 9) * V(0, -2.2, 0)
end
function THING.bee(_, e: any, now: number) -- a wobbly eight
	local q = now * 5 + e.phase
	return V(sin(q) * 0.45, 2.2 + sin(2 * q) * 0.45, 0) * A(cos(2 * q) * 0.2, cos(q) * 0.3, sin(now * 31 + e.phase) * 0.12 - cos(q) * 0.3) * V(0, -2.2, 0)
end
function THING.spark(_, e: any, now: number)
	local k = floor(now * 18 + e.phase)
	return V(sin(k * 7.1) * 0.15, 2.2 + sin(k * 3.7) * 0.15, 0) * A(k * 1.3, now * 9, k * 0.7) * V(0, -2.2, 0)
end
function THING.medal(_, e: any, now: number)
	return V(0, 2.2, 0) * A(0, now * 5, 0) * A(now * 13 + e.phase, 0, 0) * V(0, -2.2, 0)
end
function THING.record(_, e: any, now: number)
	return V(0, 2.2, 0) * A(sin(now * 8 + e.phase) * 0.14, now * 15, 0) * V(0, -2.2, 0)
end
function THING.lantern(_, e: any, now: number)
	local a = e.a or 0
	local lit = a >= 100 and now - (e.aAt or -9) -- jumps to its feet when the light comes on
	return A(0, 0, lit and (lit < 1 and sin(lit * 16) * exp(-5 * lit) * 0.07 or 0) or a > 0 and sin(now * 30) * 0.012 or 0)
end
function THING.stand(_, e: any, now: number) -- hit: a short, springy shake
	local t = now - (e.aAt or -9)
	return A(0, 0, (e.a or 100) < 100 and t < 0.6 and sin(t * 38) * exp(-7 * t) * 0.07 or 0)
end
function THING.van(_, e: any, now: number)
	if e.v < 20 then -- broken down: it rolls, or it coughs
		return A(0, -pi / 2, 0) * A(0, 0, e.a == 1 and sin(now * 14) * 0.025 or max(0, sin(now * 2.2) - 0.9) * sin(now * 50) * 0.15)
	end
	return V(0, abs(sin(now * 21)) * 0.3, 0) * A(0, -pi / 2, 0) * A(sin(now * 13) * 0.03, 0, sin(now * 9) * 0.02 + 0.02)
end
function THING.boombox(J: Many, e: any, now: number) -- crouches on the beat, jumps, tilts, lands
	local n = now * 2.1
	local b = n % 1
	local hit, up = exp(-9 * b), b > 0.12 and b < 0.72 and sin((b - 0.12) / 0.6 * pi) or 0
	local g = floor(n) % 2 == 0 and 1 or -1
	local land = b > 0.72 and exp(-12 * (b - 0.72)) or 0
	J.cones = V(0, 0, hit * 0.32 + land * 0.1)
	J.body = V(0, up * 0.95 - hit * 0.06, 0) * A(hit * 0.09 - up * 0.08, g * up * 0.1, g * (up * 0.16 - land * 0.05))
	return CFrame.identity
end
function THING.tramp(J: Many, e: any, now: number)
	if e.a ~= e.hopped then -- somebody just bounced
		e.hopped, e.hopAt = e.a, now
	end
	local t = now - (e.hopAt or -9)
	local give = t < 1.2 and -cos(t * 24) * exp(-3.4 * t) or 0
	J.mat = V(0, give * 0.62, 0)
	J.body = A(0, 0, t < 1.2 and sin(t * 24) * exp(-5 * t) * 0.05 or 0)
	local u = clamp((now - e.born) / 0.35, 0, 1)
	return V(0, sin(u * pi) * 3.5, 0) * A((1 - u) * -3, 0, 0)
end
function THING.kite(J: Many, e: any, now: number)
	local _, S = swing(e, now)
	local q = now * 3.1 + e.phase
	local pull = clamp(e.v / 25, 0, 1)
	J.tail = A(sin(q) * 0.2 - pull * 0.12, sin(now * 2.3 + e.phase) * 0.35 - S[5] * 0.6, 0)
	J.tip = A(sin(q - 1) * 0.3, sin(now * 2.3 + e.phase - 1.1) * 0.55 - S[5] * 0.8, 0)
	local dive = max(0, sin(now * 0.7 + e.phase)) ^ 8
	return V(sin(now * 1.1 + e.phase) * 0.6, 10 + sin(now * 1.7 + e.phase) * 0.8 - dive * 1.2, 0) * A(-0.14 + sin(now * 2.2 + e.phase) * 0.08 + dive * 0.4 - S[3] * 0.25, 0, sin(now * 1.4 + e.phase) * 0.2 - S[5] * 0.45)
end
function THING.vacuum(J: Many, e: any, now: number)
	local _, S = swing(e, now)
	local full = (e.a or 0) / 100
	local q = now * (14 + full * 22)
	J.mouth = V(0, 0, sin(now * 37) * 0.08) * A(S[3] * 0.3 + sin(now * 5) * 0.06, sin(now * 7) * 0.22 + S[5] * 0.4, 0)
	J.bag = V(0, full * 0.6 + (0.5 + 0.5 * sin(q)) * (0.1 + full * 0.35), 0) * A(-S[3] * 0.5, 0, sin(q * 0.5) * full * 0.16 - S[5] * 0.35)
	J.body = V(0, abs(engine(now, 0.8)) * 0.05 * (1 + full), 0) * A(sin(now * 41) * 0.015 - S[3] * 0.12, 0, sin(now * 33) * (0.012 + full * 0.05) - S[5] * 0.1)
	return CFrame.identity
end
function THING.pigeon(J: Many, e: any, now: number)
	local dt, S = swing(e, now)
	local gull = e.kind == "gull"
	local q = now * (gull and 13 or 23) + e.phase
	if e.a == 1 then -- on top of a zombie: pecks, wings out for balance
		local n = now * 2.4 + e.phase
		local u = n % 1
		local peck = u < 0.35 and -0.25 * sin(u / 0.35 * pi) or u < 0.5 and speedup((u - 0.35) / 0.15) or 1 - ease((u - 0.5) / 0.3)
		J.head, J.tail = V(0, max(0, peck) * -0.25, peck * 0.25) * A(peck * 0.95, 0, 0), A(-peck * 0.4, 0, 0)
		local up = 0.75 + sin(q * 1.4) * 0.35
		J.wingL, J.wingR, J.tipL, J.tipR = A(0, 0, up), A(0, 0, -up), A(0, 0, -0.55 + sin(q * 1.4 - 0.9) * 0.3), A(0, 0, 0.55 - sin(q * 1.4 - 0.9) * 0.3)
		J.body = A(0.3 + peck * 0.18, 0, sin(q) * 0.06)
		return V(0, 1.5 + peck * 0.15, 0)
	end
	local want = sin(now * 0.9 + e.phase) > (gull and 0.1 or 0.75) and S[3] < 0.15 and 0.1 or 1 -- glides now and then
	e.flap = mix(e.flap or 1, want, 1 - exp(-7 * dt))
	local k = e.flap
	-- The wing goes down hard and comes up folded. The body is pushed up a moment later
	local beat = q + 0.45 * sin(q)
	local a, b = sin(beat) * 0.78 * k + 0.12, (sin(beat - 1.0) * 0.6 - max(0, cos(beat)) * 0.35) * k - 0.08 * (1 - k)
	local sweep = max(0, cos(beat)) * -0.25 * k
	J.wingL, J.wingR, J.tipL, J.tipR = A(0, -sweep, a), A(0, sweep, -a), A(0, 0, b), A(0, 0, -b)
	J.body = V(0, sin(beat + 2.3) * 0.2 * k, 0) * A(-0.1 - S[3] * 0.4 + (1 - k) * 0.12, 0, S[5] * -0.6)
	J.head = A(0.1 + S[3] * 0.4 - (1 - k) * 0.12, S[5] * 0.35, S[5] * 0.45)
	J.tail = A(sin(beat + 0.8) * 0.12 * k - S[3] * 0.5, 0, S[5] * 0.35)
	return V(0, 2.5 + sin(now * 2 + e.phase) * 0.35, 0)
end
THING.gull = THING.pigeon

-- Pops out, lands, and bounces once more. Returns the height and how far along it is
local function hop(e: any, now: number, high: number, len: number)
	local t = (now - e.born) / len
	if t < 1 then
		return sin(max(0, t) * pi) * high, max(0, t)
	end
	return t < 1.5 and sin((t - 1) * TAU) * high * 0.22 or 0, 1
end
function THING.coin(_, e: any, now: number)
	local y, u = hop(e, now, 3.2, 0.4)
	return V(0, y + 0.4 + sin(now * 3 + e.phase) * 0.3 * u, 0) * A(0, now * 3 + e.phase + (1 - u) * 9, 0)
end
function THING.meal(_, e: any, now: number)
	local y, u = hop(e, now, 3, 0.45)
	return V(0, y + 0.7 + sin(now * 2.6 + e.phase) * 0.3 * u, 0) * A(0.16, now * 1.3 + e.phase, sin(now * 2.6 + e.phase - 0.8) * 0.08)
end
function THING.toolbox(_, e: any, now: number)
	local y = hop(e, now, 5, 0.6)
	local q = now % 1.6 -- hops: pick me up
	local ready = q < 0.2 and sin(q / 0.2 * pi) or 0 -- first it shakes with excitement
	local up = q > 0.2 and q < 0.62 and sin((q - 0.2) / 0.42 * pi) or 0
	local land = q > 0.62 and exp(-9 * (q - 0.62)) * sin((q - 0.62) * 30) or 0
	return V(0, y + up * 1.4, 0) * A(up * -0.1, now * 0.8, ready * sin(now * 60) * 0.05 + up * sin(q * 9) * 0.16 + land * 0.09)
end
THING.parcel = THING.toolbox
function THING.crate(_, e: any, now: number)
	local t = (now - e.born) / 0.5
	if t < 1 then
		return V(0, (1 - t * t) * 14, 0) * A(0, 0, sin(t * pi * 5) * (1 - t) * 0.12)
	end
	local u = t - 1 -- a heavy thump and a rattle
	return V(0, u < 0.4 and sin(u / 0.4 * pi) * 0.5 or 0, 0) * A(0, 0, u < 1.2 and sin(u * 24) * exp(-5 * u) * 0.06 or 0)
end
function THING.banana(_, e: any, now: number)
	local y, u = hop(e, now, 4.5, 0.42)
	local t = now - e.born - 0.42
	return V(0, y, 0) * A((1 - u) * TAU, u * 2, t > 0 and t < 1 and sin(t * 18) * exp(-5 * t) * 0.25 or 0)
end
function THING.glob(_, e: any, now: number)
	local q = now * 13 + e.phase
	return V(0, 2.2 + sin(q) * 0.25, 0) * A(q * 0.6, 0, sin(q * 0.8) * 0.5) * V(0, -2.2, 0)
end
function THING.ticker(J: Many, e: any, now: number) -- jumps up with every tick, and the ticks come faster and faster
	local left = (e.a or 100) / 100
	local fast = 1 - left
	local wild = 0.03 + fast ^ 2 * 0.16
	local q = now * (9 + floor(fast * 5) * 7)
	local y, u = hop(e, now, 1.6, 0.35)
	J.hand = A(0, -fast * TAU, 0)
	return V(0, y + abs(sin(q)) * wild * 3, 0) * A(0, (1 - u) * 3, sin(q) * wild + (fast > 0.8 and sin(now * 53) * 0.03 or 0))
end
function THING.puddle(_, e: any, now: number) -- spreads out, and dries up at the end
	local u = clamp((now - e.born) / 0.3, 0, 1)
	return V(0, (u - 1) * 0.25, 0)
end
function THING.bubble(_, e: any, now: number)
	return V(sin(now * 2.1 + e.phase) * 0.2, sin(now * 3 + e.phase) * 0.35, 0) * A(0, now * 1.4 + e.phase, sin(now * 5 + e.phase) * 0.2)
end
function THING.acorn(_, e: any, now: number) -- lies there and rocks: kick me. Kicked, it tumbles
	if e.v > 14 then
		return V(0, 3.2, 0) * A(now * 15, 0, 0) * V(0, -1.6, 0)
	end
	local q = (now + e.phase) % 1.4
	return V(0, q < 0.3 and sin(q / 0.3 * pi) * 0.5 or 0, 0) * A(0.25, now * 0.6, sin(now * 5 + e.phase) * 0.12)
end
function THING.sapling(_, e: any, now: number) -- comes out of the ground, and trembles when it is almost ready
	local u = (e.a or 0) / 100
	return V(0, (u - 1) * 2.7, 0) * A(sin(now * 2 + e.phase) * 0.06, 0, sin(now * (u > 0.75 and 40 or 3)) * (u > 0.75 and 0.09 or 0.05))
end
THING.slime = THING.puddle
function Animate.thing(J: Many, e: any, now: number)
	local fn = THING[e.kind]
	return fn and fn(J, e, now) or CFrame.identity
end
return Animate
