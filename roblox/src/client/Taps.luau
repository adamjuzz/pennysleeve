-- The sounds of buttons and menus. You should know what happened with your eyes closed:
-- hover: a small tick. press: a knock on wood. open: two notes up. close: two notes down.
-- set: the server said yes to something small. good: you got something. bad: that did not work.
-- One voice for all of them, so they never sound through each other. good, set and bad only follow an answer.
local SoundService = game:GetService("SoundService")
local Input = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Audio = require(Shared.Audio)

local Taps = {}
local TICK, LAND = "rbxasset://sounds/volume_slider.ogg", "rbxasset://sounds/action_jump_land.mp3"
-- rank: which one wins. gap: seconds between two notes. Then the notes, as speeds. For as long as your own file (Shared/Audio) is not uploaded
local KINDS = {
	hover = { rank = 1, file = TICK, volume = 0.13, gap = 0, 2.6 },
	press = { rank = 2, file = LAND, volume = 0.3, gap = 0, 2.3 },
	close = { rank = 3, file = TICK, volume = 0.4, gap = 0.07, 1.8, 1.2 },
	open = { rank = 3, file = TICK, volume = 0.4, gap = 0.07, 1.2, 1.8 },
	set = { rank = 4, file = TICK, volume = 0.5, gap = 0.06, 1.5, 1.5, 2.25 },
	bad = { rank = 5, file = LAND, volume = 0.5, gap = 0.14, 0.8, 0.6 },
	good = { rank = 6, file = TICK, volume = 0.6, gap = 0.09, 1.2, 1.5, 1.8, 2.4 },
}
Taps.KINDS = KINDS
local RING = 0.12 -- how long a note is heard

local voices = {} -- [kind] = { sounds }
local on = false
local asked = nil :: string? -- the best one of this frame
local playing, since, till = nil :: string?, 0, 0 -- the one you hear now
local at = 0 -- its next note
local hushed = 0

function Taps.start(group: SoundGroup)
	for k, q in KINDS do
		local own, list = Audio.SFX[k], {}
		for n = 1, own.id ~= 0 and 1 or #q do
			local s = Instance.new("Sound")
			s.Name, s.SoundGroup = "Tap " .. k, group
			s.SoundId = own.id ~= 0 and "rbxassetid://" .. own.id or q.file
			s.Volume = own.id ~= 0 and own.volume or q.volume
			s.PlaybackSpeed = own.id ~= 0 and 1 or q[n]
			s.Parent = SoundService
			list[n] = s
		end
		voices[k] = { list = list, gap = q.gap, secs = own.id ~= 0 and own.secs or (#q - 1) * q.gap + RING }
	end
end

local function stop()
	if playing then
		for _, s in voices[playing].list do
			s:Stop()
		end
	end
	playing = nil
end
function Taps.on(yes: boolean) -- the Sound switch
	on = yes
	if not yes then
		stop()
		asked = nil
	end
end
function Taps.hush(secs: number) -- something bigger is heard now, like the tune after a run. Presses still sound
	hushed, asked = os.clock() + secs, nil
end
function Taps.play(k: string) -- asks for a sound. The strongest one of a frame is heard
	local q = KINDS[k]
	if not q or not on or q.rank > 2 and os.clock() < hushed then
		return
	end
	if not asked or q.rank > KINDS[asked].rank then
		asked = k
	end
end

function Taps.step() -- every frame
	local now = os.clock()
	if playing and now >= till then
		playing = nil
	end
	local k = asked
	asked = nil
	if k then
		local old = playing and KINDS[playing].rank or 0
		local free = old == 0 or KINDS[k].rank > old or k == playing and k ~= "hover" and now - since > 0.1
			or KINDS[k].rank == old and k ~= playing or k == "press" and now - since > 0.25
		if free then
			stop()
			playing, since, till, at = k, now, now + voices[k].secs, 1
		end
	end
	local v = playing and voices[playing]
	if v and v.list[at] and now >= since + (at - 1) * v.gap then
		v.list[at]:Play()
		at += 1
	end
end

-- Every button in here, also the ones that are made later. Quiet: a button that is not part of a menu, like the kick
function Taps.watch(root: Instance)
	local known = setmetatable({}, { __mode = "k" })
	local function add(b)
		if known[b] or not b:IsA("GuiButton") or not b.AutoButtonColor or b:GetAttribute("Quiet") then
			return
		end
		known[b] = true
		b.Activated:Connect(function()
			Taps.play("press")
		end)
		b.MouseEnter:Connect(function()
			if Input:GetLastInputType().Name ~= "Touch" then -- a finger does not hover
				Taps.play("hover")
			end
		end)
		b.SelectionGained:Connect(function() -- the same with a controller
			Taps.play("hover")
		end)
	end
	root.DescendantAdded:Connect(add)
	for _, b in root:GetDescendants() do
		add(b)
	end
end

return Taps
