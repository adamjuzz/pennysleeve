-- The name of the game as in the store pictures: thick hopping letters with a side, a dark edge, a light line, and an eye
-- in the O that looks around and blinks. Only text and frames, so nothing has to be uploaded.
-- It sits in ReplicatedFirst because the loading screen needs it before anything else has arrived.
local TweenService = game:GetService("TweenService")
local Logo = {}

local INK = Color3.fromHex("2b1338")
local WIDTH = { H = 0.699, O = 0.775, R = 0.631, D = 0.704, E = 0.638, S = 0.583, T = 0.731, [" "] = 0.3 } -- of a letter, as a part of the font's size
local EM = 0.826 -- the font's size as a part of TextSize, which is the height of a line
local GAP = 0.05
local TILT = { -3, 2, -2, 3, -4, 0, 3, -2, 2, -3, 2, -2 }
local RIPPLE = 0.045 -- seconds between two letters

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local function disc(parent, x, y, size, color)
	local f = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(size, size), BackgroundColor3 = Color3.fromHex(color), BorderSizePixel = 0 }, parent)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, f)
	return f
end
local function wide(word)
	local w = 0
	for c in string.gmatch(word, ".") do
		w += WIDTH[c] + GAP
	end
	return (w - GAP) * EM
end

-- lines: { "HORDE STREET" } or { "HORDE", "STREET" }. size: TextSize of the letters.
-- hop: the letters jump in, once. Returns the frame, and how wide and high it is (also without Roblox having drawn it)
function Logo.new(parent: Instance, lines: { string }, size: number, hop: boolean?): (Frame, number, number)
	size = math.min(size, 100) -- Roblox draws no bigger letters
	local w, row = 0, size * 0.86
	for _, s in lines do
		w = math.max(w, wide(s) * size)
	end
	local pad = size * 0.2
	local W, H = math.ceil(w + pad * 2), math.ceil(row * #lines + size * 0.16)
	local root = make("Frame", { Name = "Logo", Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1 }, parent)
	-- One sheet on top of the other, so that the edges of all letters lie under the faces of all letters
	local SHEETS = {
		{ y = 0, color = "ffffff", line = 0.155 }, { y = 0.075, color = "ffffff", line = 0.155 },
		{ y = 0, color = "2b1338", line = 0.11 }, { y = 0.075, color = "2b1338", line = 0.11 },
		{ y = 0.075, color = "c2461e" }, { y = 0.04, color = "c2461e" },
		{ y = 0, color = "ffffff" }, { y = 0.018, color = "ffffff", face = true },
	}
	local letters = {} -- { x, y, tilt, all copies of it }
	local n = 0
	for l, s in lines do
		local x = (W - wide(s) * size) / 2
		for i = 1, #s do
			local c = string.sub(s, i, i)
			local adv = WIDTH[c] * EM * size
			if c ~= " " then
				n += 1
				table.insert(letters, { c = c, x = x + adv / 2, y = size * 0.03 + row * (l - 0.5) + (n % 2 == 0 and 1 or -1) * size * 0.022, tilt = TILT[(n - 1) % #TILT + 1], copies = {} })
			end
			x += adv + GAP * EM * size
		end
	end
	for z, S in SHEETS do
		local sheet = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = z }, root)
		for _, q in letters do
			local t = make("TextLabel", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(q.x, q.y + S.y * size), Size = UDim2.fromOffset(size * 1.1, size), Rotation = q.tilt,
				BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, Text = q.c, TextSize = size, TextColor3 = Color3.fromHex(S.color),
			}, sheet)
			if S.line then
				make("UIStroke", { Thickness = S.line * size, Color = Color3.fromHex(S.color), LineJoinMode = Enum.LineJoinMode.Round, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, t)
			elseif S.face then
				make("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromHex("fff6c8")), ColorSequenceKeypoint.new(0.22, Color3.fromHex("fff6c8")), ColorSequenceKeypoint.new(0.84, Color3.fromHex("ffb81e")), ColorSequenceKeypoint.new(1, Color3.fromHex("ffb81e")) }) }, t)
			end
			table.insert(q.copies, { o = t, y = S.y * size })
		end
	end

	-- The eye in the first O: a dark ring, a lid, and the white with the iris in it
	local eye, iris
	for _, q in letters do
		if q.c == "O" then
			local e = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(q.x, q.y + size * 0.035), Size = UDim2.fromOffset(size * 0.45, size * 0.45), BackgroundTransparency = 1, ZIndex = #SHEETS + 1 }, root)
			disc(e, 0.5, 0.5, 1, "2b1338")
			disc(e, 0.5, 0.5, 0.86, "ff9f1e")
			eye = disc(e, 0.5, 0.5, 0.86, "fff3c4")
			iris = disc(eye, 0.54, 0.54, 0.64, "ff7a1e")
			disc(iris, 0.53, 0.53, 0.56, "1c0f22")
			disc(iris, 0.34, 0.3, 0.26, "ffffff")
			table.insert(q.copies, { o = e, y = size * 0.035 })
			break
		end
	end

	local function put(t) -- where every letter is, t seconds after the start
		for i, q in letters do
			local u = math.clamp((t - (i - 1) * RIPPLE) / 0.42, 0, 1)
			local up = (1 - u) ^ 2 * 2.2 - math.sin(u * math.pi) * (1 - u) * 1.5 -- falls in, goes a little too far and comes back
			for _, e in q.copies do
				e.o.Position, e.o.Visible = UDim2.fromOffset(q.x, q.y + e.y - up * size), u > 0
			end
		end
	end
	if hop then
		put(0)
		task.spawn(function()
			local t = 0
			while t < #letters * RIPPLE + 0.45 do
				t += math.min(task.wait() or 0.03, 0.1)
				if not root.Parent then -- the loading was quicker
					return
				end
				put(t)
			end
		end)
	end
	task.spawn(function() -- now and then it looks somewhere else, or blinks. In between nothing happens
		local rng = Random.new(os.clock() * 1000)
		local function seen()
			local o = root
			while o and o:IsA("GuiObject") do
				if not o.Visible then
					return false
				end
				o = o.Parent
			end
			return o ~= nil
		end
		task.wait(1.2)
		while eye and root.Parent do
			if seen() then
				if rng:NextNumber() < 0.55 then
					local a, r = rng:NextNumber() * math.pi * 2, rng:NextNumber() * 0.11
					TweenService:Create(iris, TweenInfo.new(0.18), { Position = UDim2.fromScale(0.5 + math.cos(a) * r * 1.3, 0.5 + math.sin(a) * r) }):Play()
				else
					TweenService:Create(eye, TweenInfo.new(0.07), { Size = UDim2.fromScale(0.86, 0.06) }):Play()
					task.wait(0.13)
					TweenService:Create(eye, TweenInfo.new(0.1), { Size = UDim2.fromScale(0.86, 0.86) }):Play()
				end
			end
			task.wait(1.4 + rng:NextNumber() * 3)
		end
	end)
	return root, W, H
end

-- The evening sky of the store pictures, for behind the logo
function Logo.sky(f: Frame, clear: number?)
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromHex("3b1577")), ColorSequenceKeypoint.new(0.34, Color3.fromHex("8a2391")), ColorSequenceKeypoint.new(0.62, Color3.fromHex("ee4a86")), ColorSequenceKeypoint.new(0.85, Color3.fromHex("ff9a4d")), ColorSequenceKeypoint.new(1, Color3.fromHex("ffc15e")) }),
		Transparency = clear and NumberSequence.new({ NumberSequenceKeypoint.new(0, clear), NumberSequenceKeypoint.new(0.45, clear + (1 - clear) * 0.35), NumberSequenceKeypoint.new(1, clear + (1 - clear) * 0.75) }) or NumberSequence.new(0),
	}, f)
end
Logo.INK = INK
return Logo
