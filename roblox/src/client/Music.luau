-- Music. One song for each mood, and a soft change from one to the next.
-- A song that is not uploaded yet (id 0 in Shared/Audio) is played as a small tune on the sounds that come with Roblox.
local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Audio = require(Shared.Audio)
local Data = require(Shared.Data)
local min, max, floor = math.min, math.max, math.floor

local Music = {}
local FADE = 1 -- seconds from one song to the next
local TICK, LAND = "rbxasset://sounds/volume_slider.ogg", "rbxasset://sounds/action_jump_land.mp3"

-- ---------- The small tunes ----------
-- "A4.4" is an A for four steps, "-.2" is quiet for two. 16 steps to a bar, bars split by |. The same tunes as in tools/make-audio.py
local TUNES = {
	menu = {
		bpm = 100,
		lead = "A4.4 C5.2 F5.4 E5.2 C5.4|D5.6 A4.2 -.8|Bb4.4 D5.2 G5.4 F5.2 D5.4|E5.6 C5.2 -.8|C5.2 F5.2 A5.4 G5.2 F5.2 C5.4|Eb5.4 C5.2 A4.10|D5.4 F5.4 E5.2 G5.6|F5.6 -.10",
		bass = "F3.8 C4.8|D4.8 A3.8|G3.8 D4.8|C4.8 G3.8|F3.8 C4.8|F3.8 A3.8|Bb3.8 C4.8|F3.8 C4.8",
		tap = "............x...",
	},
	street = {
		bpm = 112,
		lead = "D5.3 B4.3 D5.2 E5.2 D5.6|-.4 B4.2 D5.2 G5.3 D5.5|E5.3 C5.3 E5.2 G5.2 E5.6|D5.4 B4.6 D5.2 B4.2 G4.2|E5.3 G5.3 F#5.2 E5.2 B4.6|C#5.3 E5.3 D5.2 C#5.2 A4.6|C5.2 E5.2 G5.2 E5.2 F#5.4 D5.4|G5.6 -.10",
		bass = "G3.6 D4.2 G3.8|G3.6 D4.2 G3.8|C4.6 G3.2 C4.8|G3.6 D4.2 G3.8|E4.6 B3.2 E4.8|A3.6 E4.2 A3.8|C4.8 D4.8|G3.6 D4.2 G3.8",
		tap = "....x.......x...",
	},
	night = {
		bpm = 116,
		lead = "D5.3 D5.1 F5.2 E5.2 C#5.2 D5.6|A4.3 A4.1 D5.2 C5.2 G#4.2 A4.6|D5.3 D5.1 F5.2 D5.2 Bb4.8|C#5.2 E5.2 G5.2 E5.2 C#5.8|F5.3 F5.1 A5.2 G5.2 E5.2 F5.6|D5.3 D5.1 G5.2 F5.2 D5.2 Bb4.6|Bb4.2 D5.2 F5.4 E5.4 C#5.4|D5.6 -.10",
		bass = "D4.8 A3.8|D4.8 A3.8|Bb3.8 F3.8|A3.8 E4.8|D4.8 A3.8|G3.8 D4.8|Bb3.8 A3.8|D4.8 A3.8",
		tap = "......x.......x.",
	},
	boss = {
		bpm = 132,
		lead = "C5.3 C5.1 G5.4 F#5.2 G5.2 Eb5.4|C5.3 C5.1 G5.4 Ab5.2 G5.6|C5.3 C5.1 Ab5.4 G5.2 Ab5.2 Eb5.4|D5.4 F5.4 D5.2 B4.2 G4.4|C5.3 C5.1 G5.4 F#5.2 G5.2 Eb5.4|C5.2 Eb5.2 G5.4 Bb5.2 G5.6|Ab5.2 F5.2 C5.4 G5.2 F5.2 D5.4|C5.6 -.10",
		bass = "C4.4 G3.4 C4.4 G3.4|C4.4 G3.4 C4.4 G3.4|Ab3.4 Eb4.4 Ab3.4 Eb4.4|G3.4 D4.4 G3.4 D4.4|C4.4 G3.4 C4.4 G3.4|C4.4 G3.4 C4.4 G3.4|F3.4 C4.4 G3.4 D4.4|C4.4 G3.4 C4.8",
		tap = "x.......x.......",
	},
}
local HALF = { C = 0, D = 2, E = 4, F = 5, G = 7, A = 9, B = 11 }
local function read(text) -- to a list with a speed on every step where a note starts, and false on the others
	local list = {}
	for note, steps in string.gmatch(text, "([^%s|]+)%.(%d+)") do
		local speed: any = false
		if note ~= "-" then
			local letter, sign, octave = string.match(note, "^(%u)([#b]?)(%d)$")
			local n = HALF[letter :: string] + (sign == "#" and 1 or sign == "b" and -1 or 0) + 12 * tonumber(octave) :: number
			speed = 1.2 * 2 ^ ((n - 60) / 12) -- the C of octave 5 is speed 1.2
		end
		table.insert(list, speed)
		for _ = 2, tonumber(steps) :: number do
			table.insert(list, false)
		end
	end
	return list
end

local on, want, base = false, nil :: string?, "street" -- on: only once your saved Sound switch is known
local tracks, jingles, tunes = {}, {}, {}
local duck, wait = 1, 0 -- duck: 0 while a jingle plays. wait: seconds until the music comes back
local small, smallGain, pos, last = nil :: string?, 0, 0, -1 -- the small tune that is playing, and where it is
local pool = {} -- a few sounds, used over and over
local turn = 0
local group: SoundGroup

local function sound(name, id, volume)
	local s = Instance.new("Sound")
	s.Name, s.SoundId, s.Volume, s.SoundGroup = name, id, volume, group
	s.Parent = SoundService
	return s
end
local function note(s: Sound, speed, volume)
	s.PlaybackSpeed, s.Volume = speed, volume
	s:Play()
end

function Music.start(g: SoundGroup) -- once, before anything else
	group = g
	local needSmall = false
	for name, q in Audio.MUSIC do
		if q.id ~= 0 then
			local s = sound("Music " .. name, "rbxassetid://" .. q.id, 0)
			s.Looped = true
			tracks[name] = { s = s, volume = q.volume, gain = 0, playing = false }
		else
			local T = TUNES[name]
			local t = { lead = read(T.lead), bass = read(T.bass), tap = T.tap, step = 15 / T.bpm }
			assert(#t.lead == #t.bass and #t.lead % 16 == 0, "tune " .. name)
			tunes[name], needSmall = t, true
		end
	end
	if needSmall then
		pool = { sound("Music lead 1", TICK, 0), sound("Music lead 2", TICK, 0), sound("Music bass", TICK, 0), sound("Music tap", LAND, 0) }
	end
	for name, q in Audio.JINGLES do
		if q.id ~= 0 then
			jingles[name] = sound("Music " .. name, "rbxassetid://" .. q.id, q.volume)
		end
	end
end

function Music.mode(name: string?)
	want = name
end
function Music.run(level: number?, boss: boolean?) -- the right song for a run. No level: the same one as before
	if level then
		local L = Data.LEVELS[level]
		base = (level == 0 or L and L.hard) and "night" or "street"
		wait = 0
	end
	want = boss and "boss" or base
end
function Music.on(yes: boolean)
	on = yes
	if not yes then
		for _, s in jingles do
			s:Stop()
		end
	end
end
function Music.jingle(name) -- "win" or "lose". Says false if there is no file for it; the music makes room either way
	local s = jingles["jingle_" .. name]
	wait = s and Audio.JINGLES["jingle_" .. name].secs or 1.4
	if s and on then
		s:Play()
	end
	return s ~= nil
end

local rate = 1 -- a little faster when it gets exciting
function Music.rush(k: number)
	if k ~= rate then
		rate = k
		for _, t in tracks do
			t.s.PlaybackSpeed = k
		end
	end
end
local effects = {}
function Music.effect(k) -- makes your own file for a sound ready. Says false if there is none
	local q = Audio.SFX[k]
	if not q or q.id == 0 then
		return false
	end
	effects[k] = { turn = 1 }
	for n = 1, 2 do -- two, so a new one does not cut off the one before
		effects[k][n] = sound(k, "rbxassetid://" .. q.id, q.volume)
	end
	return true
end
function Music.play(k) -- does nothing for a sound without its own file
	local q = effects[k]
	if q then
		q.turn = 3 - q.turn
		local s = q[q.turn]
		s.PlaybackSpeed = 0.94 + math.random() * 0.12
		s:Play()
	end
end

local function smallStep(dt)
	local name = on and want and tunes[want] and want or nil
	if small ~= name then -- the old tune fades out first, then the new one starts
		smallGain = small and on and max(0, smallGain - dt / FADE * 2) or 0
		if smallGain == 0 then
			small, pos, last = name, 0, -1
		end
	elseif small then
		smallGain = min(1, smallGain + dt / FADE * 2)
	end
	local t = small and tunes[small]
	if not t then
		return
	end
	pos = (pos + dt * rate / t.step) % #t.lead
	local at = floor(pos)
	if at == last then
		return
	end
	last = at -- after a slow frame the missed notes are left out, never played all at once
	local v = smallGain * duck
	if v < 0.05 then
		return
	end
	local lead, bass = t.lead[at + 1], t.bass[at + 1]
	if lead then
		turn = turn % 2 + 1
		note(pool[turn], lead, 0.11 * v)
	end
	if bass then
		note(pool[3], bass, 0.15 * v)
	end
	if string.byte(t.tap, at % 16 + 1) == 120 then -- an x
		note(pool[4], 1.5, 0.05 * v)
	end
end

function Music.step(_now: number, dt: number) -- every frame
	wait = max(0, wait - dt)
	duck = wait > 0 and max(0, duck - dt * 6) or min(1, duck + dt)
	for name, t in tracks do
		local up = on and want == name
		t.gain = up and min(1, t.gain + dt / FADE) or on and max(0, t.gain - dt / FADE) or 0
		if up and not t.playing then
			t.playing = true
			t.s:Play()
		elseif t.playing and t.gain == 0 and not up then
			t.playing = false
			t.s:Stop()
		end
		local v = t.volume * t.gain * duck
		if t.playing and t.s.Volume ~= v then
			t.s.Volume = v
		end
	end
	smallStep(dt)
end

return Music
