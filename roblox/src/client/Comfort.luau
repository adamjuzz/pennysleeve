-- The "Settings" panel, opened from the Street page: how much is drawn, sound, and whether the picture may shake and the phone may buzz. What was chosen is saved by the
-- server (Progress.ACT.comfort). Also the buzzing itself.
local Players = game:GetService("Players")
local Words = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Words)
local Comfort = {}
local INK, PAPER, SAND, SUN = Color3.fromHex("2c1a33"), Color3.fromHex("fff8ec"), Color3.fromHex("f3dfc4"), Color3.fromHex("ffc62e")

-- c: { Q, make, button, send, ui }
function Comfort.new(c)
	local Q, make, button = c.Q, c.make, c.button
	local self = {}
	local gui = make("ScreenGui", { Name = "HordeStreetSettings", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 30 }, Players.LocalPlayer:WaitForChild("PlayerGui"))
	self.gui = gui
	Words.watch(gui)
	local all = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
	local scale = make("UIScale", { Scale = 1 }, all)
	local panel = make("Frame", { Name = "Panel", Active = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(330, 298), BackgroundColor3 = PAPER, BorderSizePixel = 0, Visible = false }, all)
	make("UICorner", { CornerRadius = UDim.new(0, 16) }, panel)
	make("UIStroke", { Thickness = 3, Color = INK }, panel)
	local function label(y, s)
		make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(16, y), Size = UDim2.fromOffset(298, 22), Font = Enum.Font.GothamBold, TextSize = 16, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left, Text = s }, panel)
	end
	label(10, "Picture")
	local picks = {}
	for i, s in { "By itself", "Fast", "Medium", "Pretty" } do
		picks[i] = button(panel, { Position = UDim2.fromOffset(14 + (i - 1) * 78, 34), Size = UDim2.fromOffset(69, 46), Text = s, TextSize = 14 }, function()
			c.send("comfort", "pick" .. i - 1)
		end)
	end
	label(92, "Shaking and buzzing")
	local shake = button(panel, { Position = UDim2.fromOffset(14, 116), Size = UDim2.fromOffset(147, 46), TextSize = 15, Text = "" }, function()
		c.send("comfort", "shake")
	end)
	local buzz = button(panel, { Position = UDim2.fromOffset(170, 116), Size = UDim2.fromOffset(147, 46), TextSize = 15, Text = "" }, function()
		c.send("comfort", "buzz")
	end)
	local sound = button(panel, { Position = UDim2.fromOffset(14, 171), Size = UDim2.fromOffset(303, 46), TextSize = 15, Text = "" }, function()
		c.send("sound")
	end)
	local close = button(panel, { Position = UDim2.fromOffset(14, 236), Size = UDim2.fromOffset(303, 46), Text = "Close", TextSize = 18, BackgroundColor3 = SAND }, function()
		self.show(false)
	end)
	function self.first() -- the button a controller starts on, nil when the panel is closed
		return panel.Visible and close or nil
	end
	function self.show(on)
		if on == panel.Visible then
			return
		end
		panel.Visible = on
		c.ui(on and "open" or "close")
	end
	function self.set(P) -- the saved choices, with every profile
		local C = P.cfg
		if not C then
			return
		end
		Q.set(C)
		for i, b in picks do
			b.BackgroundColor3 = C.pick == i - 1 and SUN or SAND
		end
		sound.Text, sound.BackgroundColor3 = P.mute and "Sound off" or "Sound on", P.mute and SAND or SUN
		shake.Text, shake.BackgroundColor3 = C.shake and "Shaking on" or "Shaking off", C.shake and SUN or SAND
		buzz.Text, buzz.BackgroundColor3 = C.buzz and "Buzzing on" or "Buzzing off", C.buzz and SUN or SAND
	end
	function self.fit(size)
		scale.Scale = math.clamp(math.min(size.X, size.Y) / 400, 0.95, 1.7) -- a finger needs about 44 points
		all.Size = UDim2.fromScale(1 / scale.Scale, 1 / scale.Scale)
	end
	-- ---------- Buzzing ----------
	-- On phones and controllers that can. Devices that cannot just do nothing
	local made, last = {}, {}
	function self.buzz(kind) -- "GameplayCollision" when you are hit, "GameplayExplosion" for something big
		if not Q.buzz or os.clock() - (last[kind] or -9) < 0.35 then
			return
		end
		last[kind] = os.clock()
		if made[kind] == nil then
			local ok, o = pcall(function()
				local h = Instance.new("HapticEffect")
				h.Type = Enum.HapticEffectType[kind]
				h.Parent = workspace
				return h
			end)
			made[kind] = ok and o or false
		end
		if made[kind] then
			made[kind]:Play()
		end
	end
	return self
end
return Comfort
