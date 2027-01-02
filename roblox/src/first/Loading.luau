-- The loading screen. Loading.client.luau shows it as soon as somebody joins; Main.client says how far it is (step) and
-- when the menu is ready (done). The bar only moves when something really happened. If nothing does, the screen goes by itself.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Logo = require(script.Parent:WaitForChild("Logo"))

local Loading = {}
local QUIET, LONGEST = 20, 60 -- seconds: without any news after Roblox has everything, and in all. Then you get in, whatever is missing
local gui, page, fill, number, over
local far, news = 0, 0

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local function disc(parent, props)
	props.BorderSizePixel, props.AnchorPoint = 0, Vector2.new(0.5, 0.5)
	local f = make("Frame", props, parent)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, f)
	return f
end

function Loading.show()
	if gui or over then
		return
	end
	gui = make("ScreenGui", { Name = "Loading", ScreenInsets = Enum.ScreenInsets.None, DisplayOrder = 50, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, nil)
	page = make("Frame", { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, Active = true }, gui)
	Logo.sky(page)
	local size = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(900, 500)
	if size.X < 50 or size.Y < 50 then -- Roblox does not know yet
		size = Vector2.new(900, 500)
	end
	local k = math.min(size.X / 480, size.Y / 400)
	-- everything stands in one frame that is made for 480 x 400
	local stage = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(480, 400), BackgroundTransparency = 1, ZIndex = 2 }, page)
	local zoom = make("UIScale", { Scale = k }, stage)
	for i, c in { "ff7a5e", "ff9a4d", "ffd45e" } do -- a sun with two rings
		disc(stage, { Position = UDim2.fromOffset(240, 300), Size = UDim2.fromOffset(470 - i * 80, 470 - i * 80), BackgroundColor3 = Color3.fromHex(c), BackgroundTransparency = ({ 0.55, 0.35, 0.1 })[i] })
	end
	-- the horde at the bottom of the screen: dark heads with eyes, as many as fit
	local turned = size.Y / math.min(size.Y / 480, size.X / 400) -- when somebody turns the phone
	local many = math.min(31, math.ceil(math.max(size.X / k, turned) / 62 / 2) * 2 + 1)
	local floor = make("Frame", { Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, ZIndex = 3 }, page)
	make("UIScale", { Scale = k }, floor)
	for row = 1, 2 do
		for i = 1, many - row + 1 do
			local n = i * 7 + row * 3
			local w, h = 62 + n % 5 * 5, 84 + n % 4 * 11 - row * 26
			local x = (i - (many - row + 2) / 2) * 62
			local head = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(x, 24), Size = UDim2.fromOffset(w, h + 24), Rotation = n % 7 * 2 - 6, BackgroundColor3 = Color3.fromHex(row == 1 and "4a1a5e" or "2b1338"), BorderSizePixel = 0, ZIndex = row }, floor)
			make("UICorner", { CornerRadius = UDim.new(0.42, 0) }, head)
			for side = -1, 1, 2 do
				local e = disc(head, { Position = UDim2.new(0.5, side * w * 0.2, 0, 25), Size = UDim2.fromOffset(17 - (side * n) % 3 * 2, 17 - (side * n) % 3 * 2), BackgroundColor3 = Color3.fromHex(row == 1 and "d98a4e" or "ffe07a") })
				disc(e, { Position = UDim2.fromScale(0.5 - x / 2600, 0.36), Size = UDim2.fromScale(0.42, 0.42), BackgroundColor3 = Logo.INK })
			end
		end
	end
	local logo, w, h = Logo.new(stage, { "HORDE", "STREET" }, 100, true)
	logo.AnchorPoint, logo.Position, logo.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromOffset(240, 150), 5
	local _ = w, h
	local bar = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(240, 282), Size = UDim2.fromOffset(300, 26), BackgroundColor3 = Logo.INK, BorderSizePixel = 0, ZIndex = 5 }, stage)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, bar)
	make("UIStroke", { Thickness = 4, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, bar)
	fill = make("Frame", { Position = UDim2.fromOffset(4, 4), Size = UDim2.new(far, -8 * far, 1, -8), BackgroundColor3 = Color3.fromHex("ffc22e"), BorderSizePixel = 0 }, bar)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, fill)
	number = make("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextSize = 17, Text = "", TextColor3 = Color3.new(1, 1, 1), TextStrokeColor3 = Logo.INK, TextStrokeTransparency = 0, ZIndex = 2 }, bar)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local t0 = os.clock()
	news = t0
	task.spawn(function()
		local seen = size
		while gui do
			task.wait(0.25)
			local cam, now = workspace.CurrentCamera, os.clock()
			if gui and cam and cam.ViewportSize ~= seen and cam.ViewportSize.X > 50 then -- turned the phone, or Roblox knows the size now
				seen = cam.ViewportSize
				k = math.min(seen.X / 480, seen.Y / 400)
				zoom.Scale, (floor:FindFirstChildOfClass("UIScale") :: any).Scale = k, k
			end
			if now - news > QUIET and game:IsLoaded() or now - t0 > LONGEST then
				Loading.done()
			end
		end
	end)
end

function Loading.step(u: number) -- 0 to 1
	if not gui or u <= far then
		return
	end
	far, news = math.min(u, 1), os.clock()
	fill.Size, number.Text = UDim2.new(far, -8 * far, 1, -8), `{math.floor(far * 100)}%`
end

function Loading.done()
	over = true
	if not gui then
		return
	end
	local old = gui
	gui = nil
	page.Active = false
	TweenService:Create(page, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromScale(0, -1.05) }):Play()
	task.delay(0.4, function()
		old:Destroy()
	end)
end

return Loading
