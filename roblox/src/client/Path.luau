-- The talent path under Skills: stepping stones down a winding path, and now and then a fork with two big buttons.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Talents = require(Shared.Talents)
local Path = {}

local BODY, LEFT, TOP = Enum.Font.GothamBold, Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
local GREEN, GOLD, STONE = Color3.fromHex("a8dc86"), Color3.fromHex("ffd765"), Color3.fromHex("e9dcc8")
local WIDE, GAP = 388, 18 -- of the path, and between two steps

-- u: the building blocks of Hud.luau
function Path.new(u, page)
	local self, rows, last = {}, {}, nil
	local scroll = u.make("ScrollingFrame", { ClipsDescendants = true, Size = UDim2.fromOffset(402, 242), BackgroundColor3 = u.SAND, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = u.PLUM, CanvasSize = UDim2.new() }, page)
	u.round(scroll, 12)
	u.label(scroll, 8, 6, WIDE - 8, 18, "Switch your choices any time, for free", 13, u.PLUM, { Font = BODY })
	local y, was = 30, nil
	local function dots(x) -- stones between the step before and this one
		if was then
			for i = 1, 3 do
				u.box(scroll, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(was + (x - was) * i / 4, y - GAP * (1 - i / 4)), Size = UDim2.fromOffset(8, 6), BackgroundColor3 = u.BROWN, BackgroundTransparency = 0.45 }, 3)
			end
		end
		was = x
	end
	local function card(x, wide, high, icon, fn)
		local f = u.make("TextButton", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(wide, high), BackgroundColor3 = STONE, BorderSizePixel = 0, Text = "", AutoButtonColor = fn ~= nil }, scroll)
		u.edge(u.round(f, 14), 2)
		u.icon(icon, f, { Position = UDim2.fromOffset(6, 5), Size = UDim2.fromOffset(42, 42), Active = false, BackgroundTransparency = 1 })
		if fn then
			f.Activated:Connect(fn)
		end
		return f
	end
	for i, T in Talents.LIST do
		local row = { y = y, cards = {} }
		rows[i] = row
		if T.pick then
			dots(8 + WIDE / 2)
			row.head = u.label(scroll, 8, y - 2, WIDE - 8, 18, "", 14, u.PLUM)
			y += 19
			for s, e in T.pick do
				local f = card(8 + (s - 1) * 193, 187, 126, e.icon, function()
					if self.profile then
						u.send(self.profile.talents >= i and "pick" or "talent", e.k)
					end
				end)
				u.label(f, 50, 5, 132, 22, e.name, 15, u.INK, { TextXAlignment = LEFT })
				row.cards[s] = { f = f, line = f:FindFirstChildOfClass("UIStroke"), note = u.label(f, 50, 26, 132, 18, "", 12, u.BROWN, { Font = BODY, TextXAlignment = LEFT }) }
				u.label(f, s == 1 and 9 or 13, 50, 166, 72, e.text, 13, u.INK, { Font = BODY, TextWrapped = true, TextXAlignment = LEFT, TextYAlignment = TOP })
			end
			local mid = u.box(scroll, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(8 + 190, y + 63), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = u.PLUM, ZIndex = 3 }, 13)
			u.label(mid, 0, 0, 26, 26, "or", 13, u.PAPER, { ZIndex = 4 })
			y += 126 + GAP
		else
			local x = 8 + (i % 4 < 2 and 0 or 80)
			dots(x + 150)
			local f = card(x, 300, 54, T.icon)
			u.label(f, 56, 4, 160, 18, T.name, 15, u.INK, { TextXAlignment = LEFT })
			u.label(f, 56, 21, 238, 32, T.text, 12, u.INK, { Font = BODY, TextXAlignment = LEFT, TextYAlignment = TOP })
			row.cards[1] = { f = f, line = f:FindFirstChildOfClass("UIStroke"), note = u.label(f, 216, 4, 76, 18, "", 13, Color3.fromHex("5e3b0c"), { Font = BODY, TextXAlignment = Enum.TextXAlignment.Right }) }
			y += 54 + GAP
		end
	end
	scroll.CanvasSize = UDim2.fromOffset(0, y)
	local learn = u.button(page, { Position = UDim2.fromOffset(60, 249), Size = UDim2.fromOffset(282, 48), Text = "", TextSize = 20 }, function()
		if self.profile then
			u.send("talent", self.profile.talents + 1)
		end
	end)
	local say = u.label(page, 0, 249, 402, 46, "", 18, u.PLUM, { TextWrapped = true })

	function self.show(P)
		self.profile = P
		local open = Talents.waiting(P)
		for i, row in rows do
			local T = Talents.LIST[i]
			local done, now_ = i <= P.talents, i == P.talents + 1
			local free = done and T.pick and P.picks and P.picks[T.n] == 0 -- learned, but nothing chosen yet
			for s, c in row.cards do
				local mine = done and T.pick and not free and Talents.side(P, T.n) == s
				c.f.BackgroundColor3 = mine and GOLD or T.pick and done and u.PAPER or done and GREEN or now_ and u.PAPER or STONE
				c.line.Thickness = (now_ or free or mine) and 4 or 1
				c.line.Color = (now_ or free) and Color3.fromHex("f08a24") or u.INK
				if T.pick then
					c.note.Text = mine and "Chosen" or free and "Choose" or done and "Switch" or ""
				else
					c.note.Text = done and "Done" or `Rank {T.rank}`
				end
			end
			if row.head then
				row.head.Text = (now_ or free) and "Choose one" or done and "" or `Rank {T.rank}`
			end
		end
		local key = P.talents * 100 + (open or 0)
		if last ~= key then -- the next one comes into view
			last = key
			scroll.CanvasPosition = Vector2.new(0, math.max(0, rows[math.min(open or P.talents + 1, #rows)].y - 62))
		end
		local T = Talents.LIST[P.talents + 1]
		local ok = T and P.rank >= T.rank
		learn.Visible = T ~= nil and not open and (not T.pick or not ok)
		say.Visible = not learn.Visible
		if open then
			say.Text = "Tap the one you like. It is already paid for"
		elseif not T then
			say.Text = "All talents learned. The whole street looks up to you"
		elseif T.pick then
			say.Text = P.coins >= T.cost and `Tap the one you like: {T.cost} coins` or `Save up {T.cost} coins, then choose one`
		end
		if T then
			learn.Text = ok and `Learn for {T.cost} coins` or `Needs rank {T.rank}`
			learn.BackgroundColor3 = ok and P.coins >= T.cost and u.SUN or u.DULL
		end
	end
	return self
end

return Path
