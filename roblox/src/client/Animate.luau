-- How everything moves. Each function fills J (joint name -> CFrame) and returns how the whole model is moved.
-- Limbs hang straight down at rest: a negative angle swings them forward. Models face +Z.
local Animate = {}
local sin, cos, min, max, abs, clamp, floor, pi = math.sin, math.cos, math.min, math.max, math.abs, math.clamp, math.floor, math.pi
local A, V = CFrame.Angles, CFrame.new

-- leg: length in studs. amp: size of a step. arms: how high they are held. wild: how much they swing about
local GAIT = {
	walker = { leg = 1.62, amp = 0.5, knee = 0.75, lean = 0.16, sway = 0.1, arm = -1.15, arm2 = -0.75, fore = -0.35, wild = 0.16, limp = 0.35, head = 0.16 },
	runner = { leg = 1.9, amp = 0.85, knee = 1.35, lean = 0.42, sway = 0.05, arm = -0.2, arm2 = -0.2, fore = -1.35, wild = 1.05, limp = 0, head = 0.05, hop = 0.35 },
	brute = { leg = 1.45, amp = 0.5, knee = 0.55, lean = 0.2, sway = 0.17, arm = -0.3, arm2 = -0.3, fore = -0.55, wild = 0.42, limp = 0, head = 0.08, wide = 0.22 },
	spitter = { leg = 1.62, amp = 0.42, knee = 0.6, lean = 0.05, sway = 0.13, arm = -0.45, arm2 = -0.45, fore = -1.5, wild = 0.12, limp = 0.1, head = 0.12, wide = 0.3 },
	bomber = { leg = 1.33, amp = 0.75, knee = 1.0, lean = 0.12, sway = 0.12, arm = -2.75, arm2 = -2.75, fore = -0.35, wild = 0.3, limp = 0, head = 0.18, wide = 0.35, hop = 0.3 },
	foreman = { leg = 1.57, amp = 0.5, knee = 0.55, lean = 0.12, sway = 0.12, arm = -0.35, arm2 = -0.7, fore = -0.7, wild = 0.35, limp = 0, head = 0.07, wide = 0.16 },
	tyreking = { leg = 1.5, amp = 0.45, knee = 0.5, lean = 0.1, sway = 0.2, arm = -0.3, arm2 = -0.3, fore = -0.9, wild = 0.4, limp = 0, head = 0.07, wide = 0.4 },
	lid = { leg = 1.62, amp = 0.42, knee = 0.6, lean = 0.22, sway = 0.08, arm = -0.55, arm2 = -0.2, fore = -1.0, wild = 0.05, limp = 0, head = 0.06, wide = 0.05 },
	mole = { leg = 1.16, amp = 0.6, knee = 0.7, lean = 0.3, sway = 0.16, arm = -1.0, arm2 = -1.0, fore = -0.5, wild = 0.4, limp = 0, head = 0.14, wide = 0.25 },
	coach = { leg = 1.62, amp = 0.6, knee = 0.9, lean = 0.08, sway = 0.07, arm = -0.3, arm2 = -0.5, fore = -0.9, wild = 0.4, limp = 0, head = 0.1, hop = 0.15 },
	frost = { leg = 1.33, amp = 0.45, knee = 0.45, lean = 0.08, sway = 0.24, arm = -0.45, arm2 = -0.45, fore = -0.6, wild = 0.35, limp = 0, head = 0.1, wide = 0.45 },
	gran = { leg = 1.4, amp = 0.34, knee = 0.4, lean = 0.36, sway = 0.12, arm = -0.7, arm2 = -1.2, fore = -0.9, wild = 0.25, limp = 0.1, head = 0.1 },
	cook = { leg = 1.45, amp = 0.45, knee = 0.6, lean = 0, sway = 0.17, arm = -0.4, arm2 = -1.4, fore = -1.1, wild = 0.12, limp = 0, head = 0.1, wide = 0.2 },
	frog = { leg = 1.33, amp = 0.5, knee = 1, lean = 0.2, sway = 0.1, arm = -0.5, arm2 = -0.5, fore = -0.8, wild = 0.4, limp = 0, head = 0.12, wide = 0.4, hop = 0.7 },
	sheet = { leg = 1.5, amp = 0.35, knee = 0.4, lean = 0.05, sway = 0.2, arm = -1.5, arm2 = -1.5, fore = -0.3, wild = 0.2, limp = 0, head = 0.14, wide = 0.25, hop = 0.35 },
	captain = { leg = 1.74, amp = 0.48, knee = 0.55, lean = 0.04, sway = 0.22, arm = -0.4, arm2 = -0.7, fore = -0.8, wild = 0.35, limp = 0.25, head = 0.1, wide = 0.2 },
	queen = { leg = 1.8, amp = 0.5, knee = 0.7, lean = 0.06, sway = 0.18, arm = -0.6, arm2 = -0.6, fore = -1.2, wild = 0.3, limp = 0, head = 0.12, wide = 0.3, hop = 0.5 },
	professor = { leg = 1.97, amp = 0.55, knee = 0.8, lean = 0.22, sway = 0.1, arm = -0.9, arm2 = -0.9, fore = -1.0, wild = 0.45, limp = 0, head = 0.2, wide = 0.15 },
	mayor = { leg = 1.62, amp = 0.38, knee = 0.4, lean = -0.05, sway = 0.2, arm = -0.3, arm2 = -0.6, fore = -0.6, wild = 0.25, limp = 0, head = 0.06, wide = 0.3 },
	trench = { leg = 1.8, amp = 0.32, knee = 0.45, lean = 0.02, sway = 0.24, arm = -0.6, arm2 = -0.4, fore = -0.9, wild = 0.2, limp = 0, head = 0.22, wide = 0.12 },
	nurse = { leg = 1.62, amp = 0.55, knee = 0.8, lean = 0.12, sway = 0.08, arm = -0.6, arm2 = -0.3, fore = -0.8, wild = 0.3, limp = 0, head = 0.12, hop = 0.12 },
	dj = { leg = 1.74, amp = 0.5, knee = 0.6, lean = -0.04, sway = 0.16, arm = -0.6, arm2 = -0.6, fore = -1.1, wild = 0.4, limp = 0, head = 0.16, wide = 0.3, hop = 0.35 },
	ringmaster = { leg = 2.1, amp = 0.6, knee = 0.8, lean = -0.06, sway = 0.1, arm = -0.5, arm2 = -0.6, fore = -0.8, wild = 0.5, limp = 0, head = 0.12, wide = 0.12, hop = 0.12 },
	courier = { leg = 1.8, amp = 0.75, knee = 1.2, lean = 0.3, sway = 0.06, arm = -0.3, arm2 = -0.9, fore = -1.1, wild = 0.35, limp = 0, head = 0.12, hop = 0.3 },
	trolley = { leg = 1.68, amp = 0.55, knee = 0.8, lean = 0.3, sway = 0.05, arm = -1.15, arm2 = -1.15, fore = -0.25, wild = 0.03, limp = 0, head = 0.1 },
	paster = { leg = 1.68, amp = 0.45, knee = 0.6, lean = 0.05, sway = 0.13, arm = -0.15, arm2 = -0.9, fore = -0.5, wild = 0.2, limp = 0, head = 0.14, wide = 0.1 },
	washer = { leg = 1.6, amp = 0.5, knee = 0.6, lean = 0.08, sway = 0.12, arm = -1.5, arm2 = -1.5, fore = -0.5, wild = 0.08, limp = 0, head = 0.12, wide = 0.75, hop = 0.12 },
	ladder = { leg = 1.74, amp = 0.42, knee = 0.6, lean = 0.12, sway = 0.15, arm = -0.3, arm2 = -0.8, fore = -0.6, wild = 0.3, limp = 0.15, head = 0.1 },
	hush = { leg = 1.97, amp = 0.28, knee = 0.35, lean = -0.04, sway = 0.04, arm = -0.15, arm2 = -0.5, fore = -1.1, wild = 0.06, limp = 0, head = 0.16 },
	gong = { leg = 1.74, amp = 0.34, knee = 0.4, lean = 0.04, sway = 0.2, arm = -0.35, arm2 = -0.6, fore = -0.7, wild = 0.25, limp = 0, head = 0.08, wide = 0.2 },
	purl = { leg = 1.5, amp = 0.42, knee = 0.5, lean = 0.02, sway = 0.24, arm = -0.55, arm2 = -0.55, fore = -0.9, wild = 0.3, limp = 0, head = 0.12, wide = 0.35 },
	suds = { leg = 1.45, amp = 0.4, knee = 0.5, lean = -0.03, sway = 0.18, arm = -0.45, arm2 = -0.45, fore = -0.9, wild = 0.35, limp = 0, head = 0.1, wide = 0.4, hop = 0.2 },
}
Animate.GAIT = GAIT

local function ease(u)
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end
local function mix(a, b, u)
	return a + (b - a) * u
end
local function arms(J, l, r, fl, fr, out, twist) -- upper arms, elbows, how far out to the sides
	J.armL, J.armR = A(l, twist or 0, out), A(r, twist or 0, -out)
	J.foreL, J.foreR = A(fl, 0, 0), A(fr, 0, 0)
end
local function legs(J, l, r, kl, kr, wide)
	J.legL, J.legR = A(l, 0, wide or 0), A(r, 0, -(wide or 0))
	J.shinL, J.shinR = A(kl, 0, -(wide or 0)), A(kr, 0, wide or 0)
end

-- What a boss (or a bomber, or a spitter) is winding up for. u goes from 0 to 1, and past 1 when it lets go
local ACTS = {}
function ACTS.charge(J, t, len, s, p, w)
	if t < len then -- paws the ground, leaning back like a spring
		local u, paw = ease(t / 0.25), max(0, sin(t * 16))
		legs(J, 0.35 * u, -0.5 * paw - 0.15, 0.5 * u, 0.5 + 0.7 * paw, p.wide)
		arms(J, 0.95 * u, 0.95 * u, -1.6 * u, -1.6 * u, 0.4)
		J.body, J.head = A(0.55 * u, sin(t * 16) * 0.08, 0), A(-0.55 * u, 0, sin(t * 40) * 0.05)
		J.jaw = A(0.5 * u, 0, 0)
		return V(0, -0.35 * s * u, -0.5 * s * u)
	end
	local f = sin(w) -- flat out, head first
	legs(J, -f * 0.95, f * 0.95, max(0, cos(w)) * 1.3, max(0, -cos(w)) * 1.3, 0.1)
	arms(J, 0.9 + f * 0.3, 0.9 - f * 0.3, -0.6, -0.6, 0.5)
	J.body, J.head, J.jaw = A(0.85, f * 0.12, 0), A(-0.75, 0, 0), A(0.6, 0, 0)
	return V(0, abs(cos(w)) * 0.4 * s, 0)
end
function ACTS.girders(J, t, len, s, p) -- both fists up, then into the road
	local up, down = ease(t / (len * 0.6)), ease((t - len * 0.7) / 0.12)
	local back = ease((t - len) / 0.35)
	local a = mix(mix(0, -2.9, up), -0.55, down)
	arms(J, a, a, mix(-0.5 * up, 0, down), mix(-0.5 * up, 0, down), 0.15)
	J.body, J.head, J.jaw = A(mix(-0.3 * up, 0.85, down) * (1 - back), 0, 0), A(mix(-0.35 * up, -0.5, down) * (1 - back), 0, 0), A(0.55 * up * (1 - back), 0, 0)
	local dip = down * (1 - back)
	legs(J, -0.5 * dip, -0.5 * dip, 0.95 * dip, 0.95 * dip, p.wide)
	return V(0, -0.3 * dip * s, 0)
end
function ACTS.tyres(J, t, len, s, p) -- a big bowling throw
	local wind, go = ease(t / (len * 0.75)), ease((t - len * 0.8) / 0.14)
	local back = ease((t - len - 0.1) / 0.3)
	local a = mix(1.5 * wind, -2.1, go) * (1 - back)
	arms(J, mix(-0.9 * wind, 0.6, go) * (1 - back), a, -0.5, -0.2, 0.35)
	J.body, J.head = A(mix(0.2 * wind, 0.5, go) * (1 - back), mix(-0.75 * wind, 0.7, go) * (1 - back), 0), A(0, mix(0.7 * wind, -0.6, go) * (1 - back), 0)
	legs(J, -0.55 * wind * (1 - back), 0.4 * wind * (1 - back), 0.35, 0.25, p.wide)
	return V(0, -0.15 * s * wind * (1 - back), go * 0.5 * s * (1 - back))
end
function ACTS.burst(J, t, len, s, p) -- curls up tight, shakes, then throws everything outwards
	local curl, open = ease(t / (len * 0.8)), ease((t - len * 0.9) / 0.12)
	local back = ease((t - len - 0.15) / 0.3)
	local k, o = curl * (1 - open), open * (1 - back)
	arms(J, -1.1 * k - 1.4 * o, -1.1 * k - 1.4 * o, -1.9 * k, -1.9 * k, -0.25 * k + 1.3 * o)
	J.body, J.head, J.jaw = A(0.6 * k - 0.35 * o, sin(t * 45) * 0.1 * k, 0), A(0.4 * k - 0.6 * o, 0, 0), A(0.7 * o, 0, 0)
	legs(J, -0.7 * k, -0.7 * k, 1.35 * k, 1.35 * k, p.wide)
	return V(0, (-0.4 * k + 0.5 * o) * s, 0)
end
function ACTS.fuse(J, t, len, s, p) -- a bomber that knows what comes next
	local q = t * (22 + t * 30)
	arms(J, -2.9 + sin(q) * 0.35, -2.9 - sin(q) * 0.35, -0.3, -0.3, 0.45)
	J.body, J.head = A(-0.12, sin(q * 0.5) * 0.35, cos(q) * 0.1), A(-0.3, sin(q) * 0.3, 0)
	legs(J, sin(q) * 0.5, -sin(q) * 0.5, max(0, cos(q)) * 0.8, max(0, -cos(q)) * 0.8, 0.25)
	return V(0, abs(sin(q)) * 0.5 * s, 0)
end
function ACTS.spit(J, t, len, s, p) -- the slime leaves at 0, so this is the lunge and the recovery
	local k = 1 - ease(t / len)
	arms(J, 0.9 * k - 0.3, 0.9 * k - 0.3, -0.9, -0.9, 0.5 * k + 0.2)
	J.body, J.head, J.jaw = A(0.55 * k, 0, 0), A(-0.55 * k, 0, 0), A(0.45 * k, 0, 0)
	legs(J, -0.45 * k, 0.35 * k, 0.4 * k, 0, p.wide)
	return V(0, -0.1 * s * k, 0.6 * s * k)
end
function ACTS.snowballs(J, t, len, s, p, w) -- scoops up the snow and flings it, low to high
	return ACTS.girders(J, len * 1.4 - t * 0.9, len, s, p)
end
function ACTS.spikes(J, t, len, s, p)
	return ACTS.girders(J, t, len, s, p)
end
function ACTS.juggle(J, t, len, s, p) -- arms circle, faster and faster
	local u, q = ease(t / 0.25) * (1 - ease((t - len - 0.8) / 0.3)), t * (9 + t * 5)
	arms(J, (-1.9 + sin(q) * 0.6) * u, (-1.9 + sin(q + pi) * 0.6) * u, (-0.9 + cos(q) * 0.5) * u, (-0.9 - cos(q) * 0.5) * u, 0.35 * u)
	J.body, J.head = A(-0.15 * u, sin(q * 0.5) * 0.25 * u, 0), A(-0.3 * u, 0, sin(q) * 0.15 * u)
	legs(J, max(0, sin(q)) * -0.5 * u, max(0, -sin(q)) * -0.5 * u, max(0, sin(q)) * 0.9 * u, max(0, -sin(q)) * 0.9 * u, p.wide)
	return V(0, abs(sin(q)) * 0.3 * s * u, 0)
end
function ACTS.vanish(J, t, len, s, p) -- a deep bow and a twirl
	local u = ease(t / len)
	arms(J, 0.5 * u, -1.7 * u, 0, -1.2 * u, 0.7 * u)
	J.body, J.head = A(0.9 * u, 0, 0), A(-0.4 * u, 0, 0)
	legs(J, -0.35 * u, 0.45 * u, 0.1, 0.3 * u, 0)
	return A(0, u * u * 9, 0)
end
function ACTS.hat(J, t, len, s, p) -- taps the hat with the cane, then throws both arms open
	local tap, open = ease(t / (len * 0.5)), ease((t - len * 0.85) / 0.14)
	local back = 1 - ease((t - len - 0.2) / 0.3)
	arms(J, mix(-0.5, -1.6, open) * back, mix(-2.6 * tap + abs(sin(t * 14)) * 0.3 * tap, -1.6, open) * back, mix(-0.9, 0, open), mix(-1.1 * tap, 0, open), (0.1 + 1.1 * open) * back)
	J.body, J.head, J.jaw = A((0.15 * tap - 0.45 * open) * back, 0, 0), A(-0.4 * open * back, 0, sin(t * 14) * 0.08 * tap), A(0.6 * open * back, 0, 0)
	legs(J, 0, 0, 0.05, 0.05, p.wide + 0.1)
	return V(0, sin(open * pi) * 0.9 * s, 0)
end
function ACTS.shout(J, t, len, s, p) -- megaphone up
	local u = ease(t / 0.14) * (1 - ease((t - len + 0.12) / 0.15))
	arms(J, (-2.4 + sin(t * 30) * 0.25) * u, -1.75 * u - 0.5 * (1 - u), -0.3, -0.25 * u - 0.9 * (1 - u), 0.12)
	J.body, J.head = A(-0.25 * u, 0, sin(t * 34) * 0.05), A(-0.12 * u, 0, sin(t * 38) * 0.09 * u)
	legs(J, -0.15, 0.25 * u, 0.1, 0.1, 0.12)
	return V(0, abs(sin(t * 15)) * 0.4 * s * u, 0)
end
function ACTS.heal(J, t, len, s) -- both arms up, a quick hop
	local u = ease(t / 0.16) * (1 - ease((t - len + 0.15) / 0.15))
	arms(J, (-2.7 + sin(t * 22) * 0.2) * u, (-2.7 - sin(t * 22) * 0.2) * u, -0.3, -0.3, 0.35 * u)
	J.body, J.head = A(-0.18 * u, 0, sin(t * 22) * 0.06), A(-0.2 * u, 0, 0)
	legs(J, -0.15 * u, 0.2 * u, 0.15, 0.15, 0.12)
	return V(0, abs(sin(t * 11)) * 0.7 * s * u, 0)
end
function ACTS.scratch(J, t, len, s, p) -- one hand on the headphones, the other scratches the record
	local u = ease(t / 0.2) * (1 - ease((t - len - 1.5) / 0.3))
	local q = t * 17
	arms(J, -2.5 * u, (-0.95 + sin(q) * 0.3) * u, -1.5 * u, (-0.75 - sin(q) * 0.35) * u, 0.35 * u)
	J.body, J.head = A(0.16 * u, sin(q) * 0.14 * u, 0), A(0.1 + abs(sin(q * 0.5)) * 0.3 * u, 0, 0.3 * u)
	legs(J, -abs(sin(q * 0.5)) * 0.3 * u, 0, abs(sin(q * 0.5)) * 0.6 * u, 0.1, p.wide)
	return V(0, abs(sin(q * 0.5)) * 0.25 * s * u, 0)
end
function ACTS.floor(J, t, len, s, p) -- points at the sky and at the ground, once for each beat
	local u = ease(t / 0.2) * (1 - ease((t - len - 3.2) / 0.3))
	local beat = t / 1.1
	local g, k = floor(beat) % 2 == 0 and 1 or -1, ease((beat % 1) / 0.25)
	local a = mix(-g, g, k)
	arms(J, mix(-0.6, -2.8, (a + 1) / 2) * u, mix(-0.6, -2.8, (1 - a) / 2) * u, -0.1, -0.1, 0.7 * u)
	J.body, J.head = A(-0.05, a * 0.5 * u, a * 0.16 * u), A(-0.1, -a * 0.3 * u, 0)
	legs(J, a * 0.25 * u, -a * 0.25 * u, 0.25, 0.25, p.wide)
	return V(0, sin(min(1, k) * pi) * 0.8 * s * u, 0)
end
function ACTS.crowd(J, t, len, s, p)
	return ACTS.burst(J, t, len, s, p)
end
function ACTS.toss(J, t, len, s, p) -- the pie goes up and over
	local wind, go = ease(t / (len * 0.55)), ease((t - len * 0.55) / 0.12)
	local back = 1 - ease((t - len) / 0.3)
	arms(J, -0.4, mix(-1.4 + wind * 1.9, -2.5, go) * back - 1.4 * (1 - back), -1.1, mix(-1.6, -0.2, go), 0.2)
	J.body, J.head = A(mix(-0.3 * wind, 0.35, go) * back, 0, 0), A(-0.2, 0, 0)
	legs(J, -0.3 * wind * back, 0.3 * wind * back, 0.3, 0.1, p.wide)
	return V(0, go * back * 0.3 * s, 0)
end
function ACTS.leap(J, t, len, s) -- up like a real one, legs behind, and down flat
	local u = clamp(t / len, 0, 1)
	local up = sin(u * pi)
	arms(J, mix(0.6, -2.4, u), mix(0.6, -2.4, u), -0.3, -0.3, 0.5)
	J.body, J.head = A(mix(-0.35, 0.75, u), 0, 0), A(mix(0.2, -0.6, u), 0, 0)
	legs(J, 0.9 * up, 0.9 * up, 0.3 + 0.9 * (1 - up), 0.3 + 0.9 * (1 - up), 0.4)
	return V(0, up * 4.4 * s, 0)
end
function ACTS.arms(J, t, len, s, p) -- both arms out, and round and round
	local u = ease(t / 0.3) * (1 - ease((t - len - 2.3) / 0.3))
	arms(J, -1.55 * u, -1.55 * u, -0.1, -0.1, 1.2 * u)
	J.body, J.head, J.jaw = A(-0.15 * u, 0, sin(t * 40) * 0.05 * u), A(-0.35 * u, 0, sin(t * 34) * 0.08), A(0.6 * u, 0, 0)
	legs(J, 0.15 * u, -0.15 * u, 0.1, 0.1, p.wide)
	return A(0, max(0, t - 0.3) * 6 * u, 0)
end
Animate.LINGER = { toss = 0.3, leap = 0, arms = 2.6, heal = 0, scratch = 1.8, floor = 3.5, crowd = 0.45, snowballs = 0.35, spikes = 0.45, juggle = 1.1, vanish = 0, hat = 0.5, shout = 0, charge = 0.85, girders = 0.35, tyres = 0.4, burst = 0.45, fuse = 0.6, spit = 0 }

-- Late arrivals. Joints that only one of them has, moving whatever the rest does
local ALSO = {}
function ALSO.trolley(J, e, now, s)
	local fast = clamp(e.v / 30, 0, 1)
	J.cart = V(0, abs(sin(now * 31)) * 0.09 * fast * s, 0) * A(sin(now * 27) * 0.02 * fast - (e.act == "trolley" and now - e.actAt < e.actLen and 0.12 or 0), sin(now * 9) * 0.03 * fast, 0)
	J.tail = A(-0.9 + fast * 0.9 + sin(now * 13) * 0.14, sin(now * 8 + e.phase) * 0.25, 0)
end
function ALSO.ladder(J, e, now)
	J.steps = A(-0.06 + sin(now * 5 + e.phase) * 0.025, 0, 0.1 + sin(now * 3.4 + e.phase) * 0.05)
end
function ALSO.gong(J, e, now)
	J.pend = A(0, 0, sin(now * pi * 2) * 0.42) -- once a second, there and back
	J.bigHand = A(0, 0, -floor(now * 2) * pi / 6 - (e.act == "hands" and now * 5 or 0))
end
function ALSO.purl(J, e, now, s)
	J.scarf = A(-0.12 - clamp(e.v / 40, 0, 0.8) + sin(now * 4) * 0.1, sin(now * 2.6) * 0.3, 0)
	J.wool = V(0, abs(sin(now * 5)) * 0.06 * s, 0) * A(0, 0, sin(now * 2.5) * 0.06)
end
function ALSO.suds(J, e, now, s)
	local quick = e.act == "spin" and 26 or 3.2
	e.drum = ((e.drum or 0) + quick / 60) % (2 * pi)
	J.drum = A(0, 0, e.drum)
	J.foam = V(0, sin(now * 6.1) * 0.05 * s, 0) * A(sin(now * 3.3) * 0.05, 0, sin(now * 4.7) * 0.06)
end
function ACTS.deliver(J, t, len, s, p) -- bends down, puts the box on the ground and pats it
	local down, back = ease(t / (len * 0.4)), ease((t - len * 0.75) / (len * 0.3))
	local k = down * (1 - back)
	arms(J, -1.5 * k, -1.5 * k - 0.3 + abs(sin(t * 18)) * 0.25 * k, -0.2, -0.3, 0.05)
	J.body, J.head = A(1.0 * k, 0, 0), A(-0.6 * k, 0, 0)
	legs(J, -0.7 * k, -0.5 * k, 1.1 * k, 0.9 * k, 0.1)
	return V(0, -0.35 * s * k, 0)
end
function ACTS.trolley(J, t, len, s, p, w) -- rocks the trolley back and forth, then jumps on
	if t < len then
		local u = ease(t / 0.2)
		local rock = sin(t * 13)
		arms(J, (-1.15 + rock * 0.12) * u, (-1.15 + rock * 0.12) * u, -0.35 - rock * 0.2, -0.35 - rock * 0.2, 0.05)
		J.body, J.head = A(0.3 + rock * 0.1, 0, 0), A(-0.35, 0, sin(t * 30) * 0.06)
		legs(J, 0.5 + rock * 0.2, -0.3, 0.3, 0.4 + max(0, rock) * 0.5, 0)
		return V(0, -0.15 * s, rock * 0.35 * s - 0.3 * s * u)
	end
	local f = sin(t * 9)
	arms(J, -1.35, -1.35, -0.2, -0.2, 0.08)
	J.body, J.head = A(0.45, 0, f * 0.06), A(-0.6, 0, f * 0.1)
	legs(J, 1.15 + f * 0.12, 1.0 - f * 0.12, 0.25, 0.35, 0.12)
	return V(0, 0.55 * s, 0.1 * s)
end
function ACTS.dizzy(J, t, len, s, p) -- one hand on the head, knees like jelly
	local u = ease(t / 0.12) * (1 - ease((t - len + 0.25) / 0.25))
	local q = t * 6
	arms(J, -2.3 * u, (0.3 + sin(q) * 0.4) * u, -1.7 * u, -0.5 * u, 0.45 * u)
	J.body, J.head = A((0.12 + cos(q) * 0.16) * u, 0, sin(q) * 0.24 * u), A((0.2 + sin(q) * 0.25) * u, 0, cos(q) * 0.4 * u)
	legs(J, sin(q) * 0.25 * u, -sin(q) * 0.25 * u, 0.3 * u, 0.3 * u, 0.2 * u)
	return V(sin(q) * 0.25 * s * u, -0.12 * s * u, 0)
end
function ACTS.hush(J, t, len, s) -- a finger to the lips, very tall, and then she looks round
	local u = ease(t / 0.18) * (1 - ease((t - len + 0.15) / 0.15))
	arms(J, -0.35 * u, -1.25 * u, -1.2 * u, -2.25 * u, 0.1)
	J.armR = A(-1.25 * u, 0.55 * u, 0.12 * u)
	J.body, J.head = A(-0.1 * u + (t < 0.4 and sin(t * 8) * 0.25 or 0), 0, 0), A(0.12 * u, sin(t * 2.6) * 0.65 * u, 0)
	legs(J, 0, 0, 0.03, 0.03, 0.03)
	return V(0, 0.12 * s * u, 0)
end
function ACTS.hands(J, t, len, s, p) -- points like the two hands of a clock, tick, tick, tick
	local u = ease(t / 0.25) * (1 - ease((t - len - 3.9) / 0.3))
	local n = floor(t / 0.5)
	local k = (n + ease((t % 0.5) / 0.14)) * pi / 6
	J.armL, J.armR = A(0, 0, (pi * 0.5 + sin(k) * 1.2) * u), A(0, 0, -(pi * 0.5 + cos(k * 0.5) * 1.2) * u)
	J.foreL, J.foreR = A(-0.05, 0, 0), A(-0.05, 0, 0)
	J.body, J.head = A(0, 0, (n % 2 == 0 and 0.1 or -0.1) * u), A(-0.1, (n % 2 == 0 and 0.25 or -0.25) * u, 0)
	legs(J, 0, 0, 0.05, 0.05, p.wide)
	return V(0, abs(sin(t / 0.5 * pi)) * 0.12 * s * u, 0)
end
function ACTS.chime(J, t, len, s, p) -- hits the bells on his own shoulders: left, right, left, right
	local u = ease(t / 0.2) * (1 - ease((t - len - 1.3) / 0.3))
	local q = sin(t * 12)
	arms(J, (-2.5 + q * 0.3) * u, (-2.5 - q * 0.3) * u, (-1.3 + q * 0.4) * u, (-1.3 - q * 0.4) * u, -0.15 * u)
	J.body, J.head, J.jaw = A(-0.08 * u, 0, q * 0.13 * u), A(0, 0, -q * 0.22 * u), A(0.5 * u, 0, 0)
	legs(J, 0, 0, 0.15 * u, 0.15 * u, p.wide)
	return V(0, abs(q) * 0.2 * s * u, 0)
end
function ACTS.stitch(J, t, len, s, p) -- the needles go so fast that you hardly see them
	local u = ease(t / 0.2) * (1 - ease((t - len - 1.0) / 0.3))
	local q = t * 23
	arms(J, (-1.25 + sin(q) * 0.28) * u, (-1.25 - sin(q) * 0.28) * u, (-0.55 - cos(q) * 0.3) * u, (-0.55 + cos(q) * 0.3) * u, -0.3 * u)
	J.body, J.head = A(0.22 * u, sin(q * 0.25) * 0.16 * u, 0), A(0.18 * u, 0, sin(q * 0.5) * 0.08 * u)
	legs(J, -0.2 * u, 0.15 * u, 0.35 * u, 0.2 * u, p.wide)
	return V(0, abs(sin(q * 0.5)) * 0.12 * s * u, 0)
end
function ACTS.spin(J, t, len, s, p) -- the last minute of the washing: everything rattles
	local u = ease(t / 0.3) * (1 - ease((t - len - 1.6) / 0.3))
	arms(J, -0.5 * u, -0.5 * u, -1.6 * u, -1.6 * u, (0.85 + sin(t * 41) * 0.1) * u)
	J.body, J.head, J.jaw = A(sin(t * 47) * 0.05 * u, sin(t * 11) * 0.3 * u, sin(t * 39) * 0.07 * u), A(sin(t * 43) * 0.1 * u, 0, sin(t * 37) * 0.12 * u), A(0.4 * u, 0, 0)
	legs(J, sin(t * 22) * 0.2 * u, -sin(t * 22) * 0.2 * u, 0.2 * u, 0.2 * u, p.wide)
	return V(sin(t * 33) * 0.14 * s * u, abs(sin(t * 22)) * 0.3 * s * u, 0)
end
function ACTS.socks(J, t, len, s, p) -- marches on the spot
	local u = ease(t / 0.15) * (1 - ease((t - len - 1.1) / 0.3))
	local f = sin(t / 0.15 * pi / 2)
	arms(J, f * 0.9 * u, -f * 0.9 * u, -1.1 * u, -1.1 * u, 0.2)
	J.body, J.head = A(-0.12 * u, -f * 0.15 * u, f * 0.1 * u), A(-0.1 * u, f * 0.1 * u, 0)
	legs(J, -max(0, f) * 1.1 * u, -max(0, -f) * 1.1 * u, max(0, f) * 1.4 * u, max(0, -f) * 1.4 * u, p.wide * 0.6)
	return V(0, abs(f) * 0.3 * s * u, 0)
end
for k, secs in { deliver = 0, trolley = 1.4, dizzy = 0, hush = 0, hands = 4.2, chime = 1.6, stitch = 1.3, spin = 1.9, socks = 1.4 } do
	Animate.LINGER[k] = secs
end
for new, old in { gong = "girders", yarn = "tyres", cage = "stitch", bubbles = "burst" } do
	ACTS[new], Animate.LINGER[new] = ACTS[old], Animate.LINGER[old]
end

for new, old in { anchor = "tyres", cannons = "girders", tide = "girders", swarm = "burst", comb = "hat", zap = "spikes", decree = "hat", stamps = "girders", medals = "tyres" } do -- same movement, other trouble
	ACTS[new], Animate.LINGER[new] = ACTS[old], Animate.LINGER[old]
end
local function dance(J, e, now, s)
	local style, b = e.id % 3, now * 7.4 + e.phase * 0.05
	local f, g = sin(b), abs(sin(b))
	if style == 0 then -- both hands in the air
		arms(J, -2.8 + f * 0.25, -2.8 - f * 0.25, -0.35 + f * 0.3, -0.35 - f * 0.3, 0.3)
		J.body, J.head = A(0, f * 0.25, f * 0.16), A(0.12 + g * 0.2, 0, -f * 0.25)
		legs(J, -g * 0.3, -g * 0.3, g * 0.6, g * 0.6, 0.18)
	elseif style == 1 then -- the point
		arms(J, f > 0 and -2.6 or -0.5, f > 0 and -0.5 or -2.6, -0.2, -0.2, 0.55)
		J.body, J.head = A(0.05, f * 0.55, f * 0.1), A(0, -f * 0.4, 0)
		legs(J, f * 0.35, -f * 0.35, max(0, f) * 0.6, max(0, -f) * 0.6, 0.15)
	else -- the running man, on the spot
		arms(J, f * 1.1, -f * 1.1, -1.5, -1.5, 0.15)
		J.body, J.head = A(0.2, -f * 0.3, 0), A(-0.1 + g * 0.25, f * 0.2, 0)
		legs(J, -f * 0.75, f * 0.75, max(0, f) * 1.4, max(0, -f) * 1.4, 0)
	end
	return V(0, g * 0.65 * s, 0)
end

-- Out of the ground: one hand, the other hand, then the rest
local function rise(J, e, u, s)
	local a, q = ease(u / 0.8), u * 11 + e.phase
	arms(J, mix(-3.0, -1.1, a) + sin(q) * 0.35 * (1 - a), mix(-3.0, -0.8, a) - sin(q) * 0.35 * (1 - a), -0.45 - sin(q) * 0.3, -0.45 + sin(q) * 0.3, 0.2)
	J.body, J.head, J.jaw = A(0.35 * (1 - a), 0, sin(q) * 0.14), A(-0.5 * (1 - a), 0, sin(q * 0.7) * 0.25), A(0.4, 0, 0)
	return V(0, -6 * s * (1 - ease(u)), 0) * A(0, (1 - a) * 0.5, 0)
end

-- One zombie, one frame. e.v is its speed in studs a second; near is the gap to the nearest player
function Animate.foe(J, e, now, dt, near)
	local p, s, age = GAIT[e.kind], e.m.scale, now - e.born
	if e.kind == "mole" then
		J.mound = V(0, -4 * s, 0)
	end
	if ALSO[e.kind] then
		ALSO[e.kind](J, e, now, s)
	end
	if e.under and e.kind ~= "sheet" then -- only the soil shows, and only for the mole
		J.mound = V(sin(now * 31) * 0.12, 5.9 * s + abs(sin(now * 17)) * 0.25, 0) * A(sin(now * 23) * 0.1, now * 2, 0)
		return V(0, -6 * s, 0)
	end
	if age < 0.65 then
		return rise(J, e, age / 0.65, s)
	end
	if e.dance then
		return dance(J, e, now, s)
	end
	-- The feet go exactly as fast as the ground, so nobody skates
	local go = clamp(e.v / 3, 0, 1)
	local amp = p.amp * go
	local running = e.act == "charge"
	e.w = (e.w or e.phase) + clamp(e.v / (p.leg * s * 2 * sin(running and 0.95 or p.amp)) * pi, 0, 19) * dt
	local w = e.w
	if e.act then
		local t = now - e.actAt
		if t < e.actLen + Animate.LINGER[e.act] then
			return ACTS[e.act](J, t, e.actLen, s, p, w)
		end
		e.act = nil
	end
	local f, c = sin(w), cos(w)
	local l, r = -f * amp, f * amp * (1 - p.limp)
	legs(J, l, r, max(0, c) * p.knee * go + 0.08, max(0, -c) * p.knee * go * (1 - p.limp) + 0.08, p.wide and p.wide * 0.35)
	local idle = now * 1.7 + e.phase
	local up, up2 = p.arm + f * p.wild + sin(idle) * 0.05, p.arm2 - f * p.wild + sin(idle + 1) * 0.05
	local fore, fore2, body, twist = p.fore, p.fore - (p.wild > 0.6 and 0 or sin(idle) * 0.08), p.lean, f * 0.16 * go
	local headUp, jaw = -p.lean * 0.7, 0.12 + abs(sin(idle * 1.3)) * 0.14
	-- Close to somebody: claw at them, one arm after the other. Brutes and bosses use both
	e.reach = mix(e.reach or 0, near < 3.2 + s and e.kind ~= "bomber" and 1 or 0, 1 - math.exp(-9 * dt))
	if e.reach > 0.02 then
		local both = s > 1.2
		local function claw(u)
			u %= 1
			return u < 0.5 and mix(-0.9, -2.5, ease(u * 2)) or u < 0.64 and mix(-2.5, -0.55, ease((u - 0.5) / 0.14)) or mix(-0.55, -0.9, ease((u - 0.64) / 0.36))
		end
		local u = now * 1.25 + e.phase
		local a, b = claw(u), claw(both and u or u + 0.5)
		local hit = max(0, 1 - abs(u % (both and 1 or 0.5) - (both and 0.64 or 0.14)) * 7)
		up, up2, fore, fore2 = mix(up, a, e.reach), mix(up2, b, e.reach), mix(fore, -0.35, e.reach), mix(fore2, -0.35, e.reach)
		body += hit * 0.3 * e.reach
		headUp -= hit * 0.25 * e.reach
		jaw += hit * 0.45 * e.reach
	end
	arms(J, up, up2, fore, fore2, p.wide or 0.06)
	-- Hit: snaps back, arms fly up
	local h = e.hitAt and max(0, 1 - (now - e.hitAt) / 0.26) or 0
	if h > 0 then
		h *= h / (s > 1.2 and s * 1.4 or 1)
		body -= h * 0.6
		headUp -= h * 0.5
		J.armL, J.armR = J.armL * A(-h * 0.7, 0, h * 0.6), J.armR * A(-h * 0.7, 0, -h * 0.6)
	end
	J.body = A(body, twist, -f * p.sway * go + sin(idle) * 0.02)
	J.head = A(headUp + sin(idle * 0.8) * 0.05, -twist * 0.8 + sin(idle * 0.45) * p.head, f * p.sway * go * 0.7 + sin(idle * 0.6) * p.head * 0.7)
	J.jaw = A(jaw, 0, 0)
	if e.kind == "lid" then -- the lid stays up in front, whatever the rest is doing
		J.armL, J.foreL = A(-0.6 - body + h * 0.8, 0, -0.18), A(-1.0 + sin(idle * 2) * 0.05, 0, -0.35)
	end
	local drop = p.leg * s * (1 - cos(amp * f)) -- the hips sink when the legs are apart
	return V(f * p.sway * 0.8 * s * go, -drop + (p.hop or 0) * abs(c) * s * go, -h * 0.5 * s)
end

-- Falling over. Returns the move and true while there is something to see. d: style 0-2, big for bosses
function Animate.fall(J, d, t)
	local s, len = d.m.scale, d.big and 1.7 or 0.72
	if t >= len then
		return nil
	end
	local hang = d.big and 0.55 or 0
	local u = ease((t - hang) / (d.big and 0.4 or 0.27))
	local over = u + (u >= 1 and sin(min(1, (t - hang) * 3 - 0.9) * pi) * -0.05 or 0) -- a small bounce
	local wob = hang > 0 and t < hang and sin(t * 30) * 0.12 or 0
	arms(J, -2.6 * u + wob * 3, -2.2 * u - wob * 3, -0.5 * (1 - u), -0.3, 0.25 + 0.9 * u)
	legs(J, d.style == 1 and 0.9 * u or -0.45 * u, d.style == 1 and 0.7 * u or -0.12 * u, d.style == 1 and 1.2 * u or 0.7 * u, 0.25 * u, 0.2 * u)
	J.body, J.head, J.jaw = A(wob, wob, d.style == 1 and 0.12 or 0), A(-0.35 * u, d.style * 0.3 - 0.3, 0), A(0.6, 0, 0)
	local sink = ease((t - len + 0.24) / 0.24) * 2.6 * s
	local tip = d.style == 1 and A(over * 1.45, 0, 0) or A(over * -1.5, 0, over * (d.style - 1) * 0.25)
	return V(0, 0.45 * s * u + sin(min(1, t * 4) * pi) * (d.big and 0 or 1.1) * s - sink, 0) * tip
end

-- Weapons, birds and pickups
local THING = {}
function THING.mower(J, e, now)
	J.front, J.back = A((e.gone / 0.61) % (2 * pi), 0, 0), A((e.gone / 0.83) % (2 * pi), 0, 0)
	J.fan, J.blade = A(0, now * 31 % (2 * pi), 0), A(0, -now * 43 % (2 * pi), 0)
	J.body = V(0, abs(sin(now * 47)) * 0.07, 0) * A(sin(now * 39) * 0.018 - 0.02, 0, sin(now * 53) * 0.018 - clamp(e.bank, -1, 1) * 0.08)
	return CFrame.identity
end
function THING.robot(J, e, now)
	J.brushL, J.brushR = A(0, -now * 17 % (2 * pi), 0), A(0, now * 17 % (2 * pi), 0)
	local blink = (now * 0.55 + e.phase) % 1 < 0.045 and -0.45 or 0
	J.eyes = V(sin(now * 1.3 + e.phase) * 0.12, blink, 0) * A(0, sin(now * 1.3 + e.phase) * 0.2, 0)
	J.ant = A(sin(now * 9) * 0.22, 0, cos(now * 7.3) * 0.22 - clamp(e.bank, -1, 1) * 0.4)
	J.body = V(0, abs(sin(now * 12)) * 0.1, 0) * A(clamp(e.v / 30, 0, 1) * 0.07, 0, sin(now * 6) * 0.03)
	return CFrame.identity
end
function THING.dog(J, e, now)
	local go = clamp(e.v / 12, 0, 1)
	local q = e.gone / (0.95 * e.m.scale) -- a gallop: front pair, back pair
	local f, b = sin(q), sin(q - 2.2)
	local idle = 1 - go
	J.fl, J.fr = A(-f * 0.95 * go, 0, 0), A(-sin(q - 0.45) * 0.95 * go, 0, 0)
	J.bl, J.br = A(-b * 0.95 * go, 0, 0), A(-sin(q - 2.65) * 0.95 * go, 0, 0)
	local jump = e.a == 1 and 1 or 0
	e.jump = mix(e.jump or 0, jump, 0.2)
	J.body = V(0, abs(sin(q * 0.5 + 0.6)) * 0.5 * go * e.m.scale, 0) * A(sin(q - 0.8) * 0.17 * go - e.jump * 0.28, 0, -clamp(e.bank, -1, 1) * 0.25)
	J.head = A(-sin(q - 0.8) * 0.14 * go + (e.a == 2 and -0.25 or 0) + e.jump * 0.2, sin(now * 1.7 + e.phase) * 0.35 * idle, sin(now * 1.1 + e.phase) * 0.2 * idle)
	J.earL, J.earR = A(0, 0, 0.35 * go + sin(q * 1.0) * 0.4 * go), A(0, 0, -0.35 * go - sin(q * 1.0) * 0.4 * go)
	J.tail = A(-0.2 * go, sin(now * (e.a == 2 and 26 or 17)) * 0.75, 0)
	return V(0, e.jump * 0.5 * e.m.scale, 0)
end
-- Buddies: the cat, hedgehog, raccoon and tortoise trot on four legs, each at its own pace
local function trot(step, high, roll)
	return function(J, e, now)
		local go = clamp(e.v / 10, 0, 1)
		local q = e.gone / (step * e.m.scale)
		local a, b = sin(q) * 0.8 * go, sin(q + pi) * 0.8 * go
		J.fl, J.br, J.fr, J.bl = A(-a, 0, 0), A(-a, 0, 0), A(-b, 0, 0), A(-b, 0, 0)
		e.jump = mix(e.jump or 0, e.a == 1 and 1 or 0, 0.25)
		local idle = 1 - go
		J.body = V(0, abs(sin(q)) * high * go, 0) * A(-e.jump * 0.25, 0, sin(q) * 0.05 * go + sin(now * 2 + e.phase) * 0.015)
		J.head = A(sin(q * 2) * 0.06 * go + (e.a == 2 and 0.15 or 0), sin(now * 1.3 + e.phase) * 0.45 * idle, sin(now * 0.9 + e.phase) * 0.12 * idle)
		J.tail = A(sin(now * 3 + e.phase) * 0.12, sin(now * 4.5 + e.phase) * 0.45, 0)
		J.earL, J.earR = A(0, 0, sin(now * 5) > 0.93 and -0.3 or 0), A(0, 0, sin(now * 4.1 + 1) > 0.93 and 0.3 or 0)
		return V(0, e.jump * high * 5, 0) * (roll and V(0, 1.2, 0) * A(e.jump * now * 22 % (2 * pi), 0, 0) * V(0, -1.2, 0) or CFrame.identity)
	end
end
THING.cat, THING.raccoon, THING.hedgehog, THING.tortoise = trot(0.62, 0.3), trot(0.5, 0.2), trot(0.3, 0.12, true), trot(0.4, 0.08)
function THING.duck(J, e, now)
	local go = clamp(e.v / 10, 0, 1)
	local q = e.gone / (0.32 * e.m.scale)
	J.fl, J.fr = A(-sin(q) * 0.8 * go, 0, 0), A(sin(q) * 0.8 * go, 0, 0)
	e.jump = mix(e.jump or 0, e.a == 1 and 1 or 0, 0.25)
	local flap = e.jump * abs(sin(now * 28)) * 1.4 + abs(sin(q)) * 0.25 * go
	J.wingL, J.wingR = A(0, 0, flap), A(0, 0, -flap)
	J.body = A(0, 0, sin(q) * 0.2 * go)
	J.head = A(0, sin(now * 1.6 + e.phase) * 0.5 * (1 - go), -sin(q) * 0.12 * go)
	J.tail = A(0, sin(now * 11) * 0.35, 0)
	return V(0, e.jump * 1.6, 0)
end
function THING.rocket(_, e, now) -- up, over and down, nose first
	local u = clamp(((e.a or 0) + (now - (e.aAt or now)) * 133) / 100, 0, 1)
	return V(0, sin(u * pi) * 15, 0) * A(0.25 + u * 2.6, 0, 0) * A(0, now * 14, 0) * V(0, -2.2, 0)
end
function THING.gnome(_, e, now) -- sings with its whole body
	local q = now * 12.5
	return V(0, abs(sin(q)) * 0.9, 0) * A(sin(q) * 0.12, 0, sin(q * 0.5) * 0.25)
end
function THING.star(_, e, now)
	return V(0, sin(now * 6 + e.phase) * 0.3, 0) * A(0, now * 7, 0) * V(0, 2.2, 0) * A(0, 0, now * 9) * V(0, -2.2, 0)
end
function THING.bee(_, e, now)
	return V(0, 2.2 + sin(now * 9 + e.phase) * 0.4, 0) * A(0, 0, sin(now * 31 + e.phase) * 0.22) * V(0, -2.2, 0)
end
function THING.spark(_, e, now)
	local k = floor(now * 18 + e.phase)
	return V(sin(k * 7.1) * 0.15, 2.2 + sin(k * 3.7) * 0.15, 0) * A(k * 1.3, now * 9, k * 0.7) * V(0, -2.2, 0)
end
function THING.medal(_, e, now)
	return V(0, 2.2, 0) * A(0, now * 5, 0) * A(now * 13 + e.phase, 0, 0) * V(0, -2.2, 0)
end
function THING.record(_, e, now)
	return V(0, 2.2, 0) * A(sin(now * 8 + e.phase) * 0.14, now * 15, 0) * V(0, -2.2, 0)
end
function THING.lantern(_, e, now)
	local lit = (e.a or 0) >= 100
	return V(0, 0, 0) * A(0, 0, lit and 0 or sin(now * 30) * 0.012 * ((e.a or 0) > 0 and 1 or 0))
end
function THING.stand(_, e, now)
	local t = now - (e.aAt or -9)
	return A(0, 0, (e.a or 100) < 100 and t < 0.25 and sin(now * 45) * 0.04 or 0)
end
function THING.van(_, e, now)
	if e.v < 20 then -- broken down: it rolls, or it coughs
		return A(0, -pi / 2, 0) * A(0, 0, e.a == 1 and sin(now * 14) * 0.025 or max(0, sin(now * 2.2) - 0.9) * sin(now * 50) * 0.15)
	end
	return V(0, abs(sin(now * 21)) * 0.3, 0) * A(0, -pi / 2, 0) * A(sin(now * 13) * 0.03, 0, sin(now * 9) * 0.02 + 0.02)
end
function THING.boombox(J, e, now)
	local b = now * 2.1 % 1
	local hit = max(0, 1 - b * 3.4)
	J.cones = V(0, 0, hit * 0.3)
	J.body = V(0, sin(min(1, b * 1.7) * pi) * 0.75, 0) * A(-hit * 0.1, 0, (now * 2.1 // 1 % 2 == 0 and 1 or -1) * sin(min(1, b * 1.7) * pi) * 0.13)
	return CFrame.identity
end
function THING.tramp(J, e, now)
	if e.a ~= e.hopped then -- somebody just bounced
		e.hopped, e.hopAt = e.a, now
	end
	local t = now - (e.hopAt or -9)
	J.mat = V(0, t < 0.7 and -cos(t * 26) * (0.7 - t) * 0.9 or 0, 0)
	local u = clamp((now - e.born) / 0.35, 0, 1)
	return V(0, sin(u * pi) * 3.5, 0) * A((1 - u) * -3, 0, 0)
end
function THING.kite(J, e, now)
	J.tail, J.tip = A(sin(now * 3.1 + e.phase) * 0.22, sin(now * 2.3 + e.phase) * 0.4, 0), A(sin(now * 3.1 + e.phase - 1) * 0.3, sin(now * 2.3 + e.phase - 1) * 0.6, 0)
	return V(0, 10 + sin(now * 1.7 + e.phase) * 0.8, 0) * A(-0.12 + sin(now * 2.2 + e.phase) * 0.1, 0, sin(now * 1.4 + e.phase) * 0.22 - clamp(e.bank, -1, 1) * 0.3)
end
function THING.vacuum(J, e, now)
	local full = (e.a or 0) / 100
	J.mouth = V(0, 0, sin(now * 37) * 0.1) * A(0, sin(now * 7) * 0.25, 0)
	J.bag = V(0, full * 0.6 + abs(sin(now * (14 + full * 22))) * (0.1 + full * 0.35), 0) * A(0, 0, sin(now * 23) * full * 0.16)
	J.body = A(sin(now * 41) * 0.02, 0, sin(now * 33) * (0.02 + full * 0.05))
	return CFrame.identity
end
function THING.pigeon(J, e, now)
	local big = e.kind == "gull"
	local q = now * (big and 13 or 23) + e.phase
	if e.a == 1 then -- on top of a zombie: pecks, wings out for balance
		local peck = max(0, sin(now * 15 + e.phase))
		J.head, J.tail = V(0, -peck * 0.25, peck * 0.2) * A(peck * 0.95, 0, 0), A(-peck * 0.35, 0, 0)
		local up = 0.75 + sin(q * 1.4) * 0.35
		J.wingL, J.wingR, J.tipL, J.tipR = A(0, 0, up), A(0, 0, -up), A(0, 0, -0.7), A(0, 0, 0.7)
		J.body = A(0.3 + peck * 0.15, 0, sin(q) * 0.06)
		return V(0, 1.5 + peck * 0.2, 0)
	end
	local flap = (sin(now * 0.9 + e.phase) > (big and 0.1 or 0.75)) and 0.18 or 1 -- glides now and then
	e.flap = mix(e.flap or 1, flap, 0.15)
	local a, b = sin(q) * 0.72 * e.flap + 0.1, sin(q - 1.1) * 0.62 * e.flap
	J.wingL, J.wingR, J.tipL, J.tipR = A(0, 0, a), A(0, 0, -a), A(0, 0, b), A(0, 0, -b)
	J.body = V(0, -cos(q) * 0.16 * e.flap, 0) * A(-0.1, 0, -clamp(e.bank, -1.2, 1.2) * 0.55)
	J.head, J.tail = A(0.1, clamp(e.bank, -1, 1) * 0.35, clamp(e.bank, -1, 1) * 0.4), A(sin(q) * 0.12, 0, clamp(e.bank, -1, 1) * 0.3)
	return V(0, 2.5 + sin(now * 2 + e.phase) * 0.35, 0)
end
THING.gull = THING.pigeon
local function hop(e, now, high, len) -- pops out and lands
	local u = clamp((now - e.born) / len, 0, 1)
	return sin(u * pi) * high, u
end
function THING.coin(_, e, now)
	local y, u = hop(e, now, 3.2, 0.4)
	return V(0, y + 0.4 + sin(now * 3 + e.phase) * 0.3 * u, 0) * A(0, now * 3 + e.phase + (1 - u) * 9, 0)
end
function THING.meal(_, e, now)
	local y, u = hop(e, now, 3, 0.45)
	return V(0, y + 0.7 + sin(now * 2.6 + e.phase) * 0.3 * u, 0) * A(0.16, now * 1.3 + e.phase, 0)
end
function THING.toolbox(_, e, now)
	local y = hop(e, now, 5, 0.6)
	local q = now % 1.6
	local up = q < 0.45 and sin(q / 0.45 * pi) or 0 -- hops: pick me up
	return V(0, y + up * 1.3, 0) * A(0, now * 0.8, up * sin(now * 34) * 0.12)
end
THING.parcel = THING.toolbox
function THING.crate(_, e, now)
	local u = clamp((now - e.born) / 0.5, 0, 1)
	return V(0, (1 - u * u) * 14, 0) * A(0, 0, sin(u * pi * 5) * (1 - u) * 0.12)
end
function THING.banana(_, e, now)
	local y, u = hop(e, now, 4.5, 0.42)
	return V(0, y, 0) * A((1 - u) * 6.28, u * 2, 0)
end
function THING.glob(_, e, now)
	local q = now * 13 + e.phase
	return V(0, 2.2 + sin(q) * 0.25, 0) * A(q * 0.6, 0, sin(q * 0.8) * 0.5) * V(0, -2.2, 0)
end
function THING.ticker(J, e, now) -- shakes more and more, the closer it gets
	local left = (e.a or 100) / 100
	local q, wild = now * (9 + (1 - left) * 34), 0.03 + (1 - left) ^ 2 * 0.16
	local y, u = hop(e, now, 1.6, 0.35)
	J.hand = A(0, -(1 - left) * 2 * pi, 0)
	return V(0, y + abs(sin(q)) * wild * 3, 0) * A(0, (1 - u) * 3, sin(q) * wild)
end
function THING.puddle(_, e, now) -- spreads out, and dries up at the end
	local u = clamp((now - e.born) / 0.3, 0, 1)
	return V(0, (u - 1) * 0.25, 0)
end
function THING.bubble(_, e, now)
	return V(0, sin(now * 3 + e.phase) * 0.35, 0) * A(0, now * 1.4 + e.phase, sin(now * 5 + e.phase) * 0.2)
end
function Animate.thing(J, e, now)
	local fn = THING[e.kind]
	return fn and fn(J, e, now) or CFrame.identity
end
return Animate
