-- The small "Settings" panel: how much is drawn, and whether the picture may shake and the phone may buzz. What was chosen is saved by the
-- server (Progress.ACT.comfort). Also the buzzing itself.
local Players = game:GetService("Players")
local Words = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Words)
local Comfort = {}
local INK, PAPER, SAND, SUN = Color3.fromHex("2c1a33"), Color3.fromHex("fff8ec"), Color3.fromHex("f3dfc4"), Color3.fromHex("ffc62e")

-- c: { Q, make, button, send, ui }
function Comfort.new(c)
	local Q, make, button = c.Q, c.make, c.button
	local self = {}
	local gui = make("ScreenGui", { Name = "HordeStreetSettings", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 12 }, Players.LocalPlayer:WaitForChild("PlayerGui"))
	self.gui = gui
	Words.watch(gui)
	local all = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
	local scale = make("UIScale", { Scale = 1 }, all)
	local open = button(all, { Name = "Open", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 6), Size = UDim2.fromOffset(92, 44), Text = "Settings", TextSize = 16, BackgroundColor3 = PAPER }, function()
		self.show(not self.on)
	end)
	local panel = make("Frame", { Name = "Panel", Active = true, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 58), Size = UDim2.fromOffset(330, 246), BackgroundColor3 = PAPER, BorderSizePixel = 0, Visible = false }, all)
	make("UICorner", { CornerRadius = UDim.new(0, 16) }, panel)
	make("UIStroke", { Thickness = 3, Color = INK }, panel)
	local function label(y, s)
		make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(16, y), Size = UDim2.fromOffset(298, 22), Font = Enum.Font.GothamBold, TextSize = 16, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left, Text = s }, panel)
	end
	label(10, "Picture")
	local picks = {}
	for i, s in { "By itself", "Fast", "Medium", "Pretty" } do
		picks[i] = button(panel, { Position = UDim2.fromOffset(14 + (i - 1) * 76, 36), Size = UDim2.fromOffset(72, 46), Text = s, TextSize = 14 }, function()
			c.send("comfort", "pick" .. i - 1)
		end)
	end
	label(92, "Shaking and buzzing")
	local shake = button(panel, { Position = UDim2.fromOffset(14, 118), Size = UDim2.fromOffset(148, 46), TextSize = 15, Text = "" }, function()
		c.send("comfort", "shake")
	end)
	local buzz = button(panel, { Position = UDim2.fromOffset(168, 118), Size = UDim2.fromOffset(148, 46), TextSize = 15, Text = "" }, function()
		c.send("comfort", "buzz")
	end)
	button(panel, { Position = UDim2.fromOffset(14, 184), Size = UDim2.fromOffset(302, 46), Text = "Close", TextSize = 18, BackgroundColor3 = SAND }, function()
		self.show(false)
	end)
	function self.show(on)
		self.on = on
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
		shake.Text, shake.BackgroundColor3 = C.shake and "Shaking on" or "Shaking off", C.shake and SUN or SAND
		buzz.Text, buzz.BackgroundColor3 = C.buzz and "Buzzing on" or "Buzzing off", C.buzz and SUN or SAND
	end
	function self.fit(size)
		scale.Scale = math.clamp(math.min(size.X, size.Y) / 470, 0.72, 1.5) -- a finger needs 44 points: never much smaller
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
