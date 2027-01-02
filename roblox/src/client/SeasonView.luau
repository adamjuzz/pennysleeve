-- Three pages of the menu: the season with its two rows of prizes, what is inside the season pass, and the looks you can wear.
-- Pages.luau makes one of these and hands over its building blocks (`h`).
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Extra = require(Shared.Extra)
local Looks = require(Shared.Looks)
local Progress = require(Shared.Progress)
local Season = require(Shared.Season)
local Store = require(Shared.Store)
local LooksView = require(script.Parent:WaitForChild("LooksView"))
local STUDIO = game:GetService("RunService"):IsStudio()

local SeasonView = {}
local LEFT, BODY = Enum.TextXAlignment.Left, Enum.Font.GothamBold
local LIME, GRAPE = Color3.fromHex("a8dc86"), Color3.fromHex("d9ccf5")
local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }
SeasonView.MONTHS = MONTHS
local WIDE = 66 -- one step

local function comma(n)
	local s = tostring(n)
	return n >= 1000 and `{s:sub(1, -4)},{s:sub(-3)}` or s
end
local function day(t) -- the date on this player's own calendar
	local d = os.date("*t", t)
	return `{d.day} {MONTHS[d.month]}`
end

function SeasonView.new(h)
	local self = {}
	local label, box, button, page = h.label, h.box, h.button, h.page
	local INK, PAPER, SUN, GREEN, SAND, PLUM, BROWN, DULL = h.INK, h.PAPER, h.SUN, h.GREEN, h.SAND, h.PLUM, h.BROWN, h.DULL
	local profile = nil
	local function onSale() -- without a number from the Creator Dashboard the pass is only there in Studio
		return Store.PRODUCTS.season.id ~= 0 or STUDIO
	end
	local seasonDot, looksDot = h.door(0, 90, "Season", "Season"), h.door(96, 80, "Looks", "Looks")
	-- One prize, drawn flat: sixty little 3D pictures would be too much for a phone
	local function prize(f, Q, x, y, size)
		if Q.k == "look" then
			LooksView.picture(h, f, Q.id, x, y, size)
		elseif Q.k == "hat" then
			h.icon("hat" .. Q.id, f, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Active = false })
		else
			local coin = Q.k == "coins"
			box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x + size // 2, y + size // 2 - 4), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = coin and Color3.fromHex("e8960f") or Color3.fromHex("9fb0c4"), Rotation = coin and 0 or 45 }, coin and 10 or 5)
			box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x + size // 2, y + size // 2 - 4), Size = UDim2.fromOffset(9, 9), BackgroundColor3 = coin and Color3.fromHex("ffe27a") or Color3.fromHex("6d7f95") }, 5)
		end
	end

	-- ---------- The season ----------
	local f = page("Season")
	local sName = label(f, 0, 0, 268, 28, "", 24, PLUM, { TextXAlignment = LEFT })
	local sLeft = label(box(f, { Position = UDim2.fromOffset(276, 2), Size = UDim2.fromOffset(126, 24), BackgroundColor3 = INK }, 9), 0, 0, 126, 24, "", 14, SUN)
	local sDate = label(f, 0, 28, 402, 17, "", 12, PLUM, { Font = BODY, TextXAlignment = LEFT })
	local bar = box(f, { Position = UDim2.fromOffset(0, 46), Size = UDim2.fromOffset(402, 18), BackgroundColor3 = PLUM }, 9)
	local fill = box(bar, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN }, 9)
	local count = label(bar, 0, 0, 402, 18, "", 13, PAPER, { ZIndex = 3, TextStrokeTransparency = 0.3, TextStrokeColor3 = INK })
	local names = {
		free = label(f, 0, 85, 44, 58, "Free", 14, PLUM),
		pass = label(f, 0, 147, 44, 58, "Pass", 14, PLUM),
	}
	local road = h.make("ScrollingFrame", { Name = "Road", Position = UDim2.fromOffset(46, 67), Size = UDim2.fromOffset(356, 148), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = PLUM, ScrollingDirection = Enum.ScrollingDirection.X, CanvasSize = UDim2.fromOffset(Season.STEPS * WIDE, 0) }, f)
	local ways = box(f, { Position = UDim2.fromOffset(0, 218), Size = UDim2.fromOffset(402, 64), BackgroundColor3 = SAND }, 12)
	for i, q in { { "win", "Win a run" }, { "try", "Get a good bit of the way" }, { "night", "A minute of All night" }, { "daily", "First challenge win today" }, { "quest", "Finish a daily job" }, { "stamp", "Each event stamp" } } do
		local x, y = i % 2 == 1 and 8 or 196, 3 + (i - 1) // 2 * 20
		label(box(ways, { Position = UDim2.fromOffset(x, y + 1), Size = UDim2.fromOffset(28, 17), BackgroundColor3 = SUN }, 6), 0, 0, 28, 17, `+{Season.POINTS[q[1]]}`, 12)
		label(ways, x + 33, y, 152, 19, q[2], 11, INK, { Font = BODY, TextXAlignment = LEFT })
	end
	local note = label(f, 0, 284, 402, 17, "", 11, PLUM, { Font = BODY })
	h.button(f, { Position = UDim2.fromOffset(0, 304), Size = UDim2.fromOffset(74, 48), Text = "Back", TextSize = 17, BackgroundColor3 = SAND }, function()
		h.open("Daily")
	end)
	local takeBtn = button(f, { Position = UDim2.fromOffset(82, 304), Size = UDim2.fromOffset(150, 48), Text = "", TextSize = 16 }, function()
		h.send("season")
	end)
	local passBtn = button(f, { Position = UDim2.fromOffset(240, 304), Size = UDim2.fromOffset(162, 48), Text = "", TextSize = 15, BackgroundColor3 = GRAPE }, function()
		h.open("SeasonPass")
	end)
	local tiles, built = nil, nil
	local function build(P, T) -- once for each season
		built = P.season.n
		for _, c in road:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		tiles = { free = {}, pass = {}, head = {} }
		for i = 1, Season.STEPS do
			local x = (i - 1) * WIDE
			tiles.head[i] = label(box(road, { Position = UDim2.fromOffset(x + 16, 0), Size = UDim2.fromOffset(30, 15), BackgroundColor3 = DULL }, 7), 0, 0, 30, 15, tostring(i), 12)
			for r, row in { "free", "pass" } do
				-- what was taken stays what it was; what is still to come knows what you already have
				local Q = i <= P.season[row] and Season.prize(T, row, i) or Season.forYou(P, T, row, i)
				local t = box(road, { Name = row, Position = UDim2.fromOffset(x, 18 + (r - 1) * 62), Size = UDim2.fromOffset(WIDE - 4, 58), BackgroundColor3 = SAND }, 10)
				prize(t, Q, 11, 1, 40)
				local plain = Q.k == "coins" or Q.k == "bolts"
				tiles[row][i] = { t = t, n = label(t, 1, 41, WIDE - 6, 15, plain and `{Q.n} {Q.k}` or Q.k == "hat" and "Hat" or ({ trail = "Trail", paint = "Paint", pop = "Pop" })[Looks.GET[Q.id].kind], 10, INK, { Font = BODY }), words = nil }
				tiles[row][i].words = tiles[row][i].n.Text
			end
		end
	end
	local at = nil -- the step that was in view last
	local function showSeason(P, now)
		local n, T, ends = Season.at(now)
		local S = P.season
		if S.n ~= n then -- it changed a moment ago and the server has not said so yet
			sLeft.Text = "Just ended"
			takeBtn.Text, takeBtn.TextSize, takeBtn.BackgroundColor3 = "See the new season", 13, SUN -- asking makes the server look at its clock
			passBtn.Visible = false
			return
		end
		if built ~= n then
			build(P, T)
			at = nil
		end
		local step = Season.step(S.pts)
		local done = S.pts >= Season.FULL
		sName.Text, sLeft.Text = T.name, Extra.leftText(ends - now)
		sDate.Text = `Ends on {day(ends)}. It comes round again in some months`
		fill.Size, fill.Visible = UDim2.fromScale(math.clamp(S.pts / Season.FULL, 0, 1), 1), S.pts > 0
		count.Text = done and "All 30 steps done!" or `Step {step} of {Season.STEPS}. {Season.STEP - S.pts % Season.STEP} points to the next`
		local both = onSale() or S.paid
		names.pass.Visible = both
		for i = 1, Season.STEPS do
			tiles.head[i].Parent.BackgroundColor3 = i <= step and SUN or DULL
			for _, row in { "free", "pass" } do
				local q = tiles[row][i]
				local had = i <= S[row]
				local can = not had and i <= step and (row == "free" or S.paid)
				q.t.Visible = row == "free" or both
				q.t.BackgroundColor3 = had and LIME or can and SUN or row == "pass" and GRAPE or SAND
				q.n.Text = had and "Done" or q.words
			end
		end
		if at ~= step then
			at = step
			road.CanvasPosition = Vector2.new(math.max(0, (step - 2) * WIDE), 0)
		end
		note.Text = done and "You did it. The rest is just for fun" or Season.behind(S.pts, now) and "Runs count double for you now, so you can catch up" or "No need to come every day. If you are behind, runs count double"
		local wait_ = Season.waiting(P)
		takeBtn.Text = wait_ > 1 and `Take {wait_} prizes` or wait_ == 1 and "Take 1 prize" or "Nothing to take yet"
		takeBtn.TextSize = wait_ > 0 and 18 or 13
		takeBtn.BackgroundColor3 = wait_ > 0 and SUN or DULL
		passBtn.Visible = both
		passBtn.Text = S.paid and "You have the pass" or "See the season pass"
	end

	-- ---------- What is inside the pass ----------
	local g = page("SeasonPass")
	local pName = label(g, 0, 0, 402, 28, "", 24, PLUM)
	local pDate = label(g, 0, 28, 402, 17, "", 12, PLUM, { Font = BODY })
	local shelf = h.make("Frame", { Position = UDim2.fromOffset(0, 50), Size = UDim2.fromOffset(402, 112), BackgroundTransparency = 1 }, g)
	local sheet = box(g, { Position = UDim2.fromOffset(0, 168), Size = UDim2.fromOffset(402, 128), BackgroundColor3 = SAND }, 12)
	local lines = {}
	for i = 1, 6 do
		lines[i] = label(sheet, 12, 4 + (i - 1) * 20, 380, 20, "", 12, INK, { Font = BODY, TextXAlignment = LEFT })
	end
	button(g, { Position = UDim2.fromOffset(0, 304), Size = UDim2.fromOffset(100, 48), Text = "Back", TextSize = 18, BackgroundColor3 = SAND }, function()
		h.open("Season")
	end)
	local buyBtn = button(g, { Position = UDim2.fromOffset(110, 304), Size = UDim2.fromOffset(292, 48), Text = "", TextSize = 20 }, function()
		if profile and not profile.season.paid and h.price("season") ~= "Not for sale now" then
			h.send("buy", "season")
		end
	end)
	local shelfFor = nil
	local function showPass(P, now)
		local _, T, ends = Season.at(now)
		local S = P.season
		local looks, coins, bolts, steps = Season.inside(P, T, S.pass + 1)
		local key = T.k .. S.pass
		if shelfFor ~= key then
			shelfFor = key
			for _, c in shelf:GetChildren() do
				c:Destroy()
			end
			local cells = {}
			for _, q in looks do
				table.insert(cells, { Q = { k = "look", id = q.id }, name = Looks.GET[q.id].name, text = `{({ trail = "Trail", paint = "Paint", pop = "Pop" })[Looks.GET[q.id].kind]}, step {q.step}` })
			end
			table.insert(cells, { Q = { k = "coins" }, name = `{comma(coins)} coins`, text = `On {steps.coins} steps` })
			table.insert(cells, { Q = { k = "bolts" }, name = `{bolts} bolts`, text = `On {steps.bolts} steps` })
			local w = (402 + 6) / #cells - 6
			for i, c in cells do
				local t = box(shelf, { Position = UDim2.fromOffset((i - 1) * (w + 6), 0), Size = UDim2.fromOffset(w, 112), BackgroundColor3 = GRAPE }, 12)
				prize(t, c.Q, (w - 62) / 2, 6, 62)
				label(t, 2, 72, w - 4, 18, c.name, 13)
				label(t, 2, 91, w - 4, 15, c.text, 10, PLUM, { Font = BODY })
			end
		end
		local step = Season.step(S.pts)
		pName.Text = `Season pass: {T.name}`
		pDate.Text = `For this season only. It ends on {day(ends)} ({Extra.leftText(ends - now)})`
		local has = S.paid
		lines[1].Text = has and "You have this pass. Thank you!" or "This is everything in it. Nothing is random"
		lines[2].Text = has and "Each step you reach gives you both prizes" or step > 1 and `Right away you get what is on steps 1 to {step}` or "Right away you get what is on step 1"
		lines[3].Text = has and "" or step < Season.STEPS and "Every other step: only when you reach it, before the season ends" or ""
		lines[4].Text = "The looks stay yours after the season"
		lines[5].Text = "Looks make nobody stronger. You can finish every level without the pass"
		lines[6].Text = S.spare > 0 and "You have paid for the next season too" or #looks < 2 and S.pass == 0 and "You already have one of the looks, so there are coins instead" or "Hats are never sold. The hat of the season is in the free row"
		local late = ends - now <= Season.LAST_SALE
		local cost = h.price("season") -- Roblox's own price, or why there is none
		local off = cost == "Not for sale now"
		buyBtn.Text = has and "You have the pass" or late and "Not sold in the last hour" or (off or cost == "See the price") and cost or `Buy for this season: {cost}`
		buyBtn.TextSize = 17
		buyBtn.BackgroundColor3 = has and LIME or (late or off) and DULL or SUN
		buyBtn.Visible = has or onSale()
	end

	-- ---------- Looks ----------
	local l = page("Looks")
	local kind, kinds = "trail", {}
	local list = h.make("ScrollingFrame", { Position = UDim2.fromOffset(0, 68), Size = UDim2.fromOffset(406, 232), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = PLUM, CanvasSize = UDim2.new() }, l)
	local about = label(l, 0, 49, 402, 17, "", 12, PLUM, { Font = BODY })
	local ABOUT = { trail = "Follows you when you run. Everybody sees it", paint = "New colours for your weapons. Everybody sees them", pop = "What zombies burst into on your screen" }
	for i, k in Looks.KINDS do
		kinds[k] = button(l, { Position = UDim2.fromOffset((i - 1) * 136, 0), Size = UDim2.fromOffset(130, 46), Text = ({ trail = "Trails", paint = "Paints", pop = "Pops" })[k], TextSize = 18 }, function()
			kind = k
			list.CanvasPosition = Vector2.zero
			h.open("Looks")
		end)
	end
	h.back(l, "Daily", "Only for the eyes: looks make nobody stronger")
	local cells, sure = {}, { k = "", t = 0 }
	local function buildLooks(k) -- the pictures are only made when somebody looks
		local n = 0
		cells[k] = {}
		for _, L in Looks.LIST do
			local T = Season.FROM[L.k]
			if L.kind == k and (onSale() or not T or T.free == L.k or profile.looks[L.k]) then -- nothing that nobody can get
				local c = h.make("TextButton", { Position = UDim2.fromOffset(n % 5 * 79, n // 5 * 122), Size = UDim2.fromOffset(75, 118), BackgroundColor3 = SAND, BorderSizePixel = 0, Text = "", AutoButtonColor = true }, list)
				h.round(c, 12)
				LooksView.picture(h, c, L.k, 13, 3, 49)
				label(c, 1, 53, 73, 16, L.name, 11)
				cells[k][L.k] = { f = c, L = L, n = label(c, 3, 70, 69, 44, "", 10, PLUM, { Font = BODY, TextWrapped = true }) }
				c.Activated:Connect(function()
					local P = profile
					if P and L.cost and not P.looks[L.k] and P.coins >= L.cost then
						if sure.k == L.k and os.clock() - sure.t < 4 then
							sure.k = ""
							h.send("buylook", L.k)
						else -- asks once, so that a slip of the finger costs nothing
							sure.k, sure.t = L.k, os.clock()
							self.looks(P)
							task.delay(4, function()
								if profile then
									self.looks(profile)
								end
							end)
						end
					else
						h.send("wearlook", L.k)
					end
				end)
				n += 1
			end
		end
	end
	function self.looks(P)
		if not cells[kind] then
			buildLooks(kind)
		end
		about.Text = ABOUT[kind]
		local n = 0
		for k, b in kinds do
			b.BackgroundColor3 = k == kind and SUN or SAND
			for _, c in cells[k] or {} do
				c.f.Visible = k == kind
			end
		end
		for k, c in cells[kind] do
			n += 1
			local L, has, on = c.L, Looks.has(P, k), P.look[kind] == k
			local T = Season.FROM[k]
			local words
			if on then
				words = "Wearing it"
			elseif P.looks[k] then
				words = "Tap to wear"
			elseif has then
				words = "Yours! Tap to wear"
			elseif L.cost then
				words = sure.k == k and os.clock() - sure.t < 4 and "Sure? Tap again" or `{comma(L.cost)} coins`
			elseif L.need then
				words = select(3, Progress.need(P, L.need))
			else
				words = T.free == k and `Season: {T.name}` or `Season pass: {T.name}`
			end
			c.n.Text = words
			c.f.BackgroundColor3 = on and LIME or (has or sure.k == k) and SUN or L.cost and P.coins >= L.cost and PAPER or SAND
		end
		list.CanvasSize = UDim2.fromOffset(0, math.ceil(n / 5) * 122)
	end

	-- ---------- For Pages ----------
	function self.show(P, name, now)
		profile = P
		if name == "Season" then
			showSeason(P, now)
		elseif name == "SeasonPass" then
			showPass(P, now)
		elseif name == "Looks" then
			self.looks(P)
		end
	end
	local function newLook(P) -- earned, and not put on yet
		for _, L in Looks.LIST do
			if L.need and not P.looks[L.k] and Looks.has(P, L.k) then
				return L
			end
		end
		return nil
	end
	function self.ready(P) -- with every new profile: the red dots, and the pop you wear
		LooksView.worn = Looks.GET[P.look.pop]
		seasonDot.Visible, looksDot.Visible = Season.waiting(P) > 0, newLook(P) ~= nil
		return seasonDot.Visible or looksDot.Visible
	end
	function self.next(P)
		local L = newLook(P)
		if L then
			kind = L.kind
			return `New look: {L.name}`, "Looks"
		elseif Season.waiting(P) > 0 then
			return "Take a season prize", "Season"
		end
		return nil
	end
	function self.words(note2) -- what to say with a prize
		if note2.did ~= "season" and note2.did ~= "buy" then
			return nil
		end
		local out = {}
		for _, e in note2.got do
			if e.k == "look" and Looks.GET[e.id] then
				table.insert(out, `New look: {Looks.GET[e.id].name}`)
			elseif e.k == "hat" then
				table.insert(out, "A new hat! It is under Skills, Hats")
			end
		end
		return #out > 0 and table.concat(out, ". ") or nil
	end
	local line = nil
	function self.line(r, over) -- one small line under the results of a run. r: nil when the sheet shows something else
		line = line or label(over, 24, 441, 382, 16, "", 12, PLUM, { Name = "SeasonLine", Font = BODY })
		local s = r and r.season
		if not s or s.add < 1 then
			line.Text = ""
		elseif s.pts >= Season.FULL then
			line.Text = "Season: all 30 steps done"
		else
			line.Text = (s.double and `Season: +{s.add} points, runs count double. ` or `Season: +{s.add} points. `) .. `Step {Season.step(s.pts)} of {Season.STEPS}`
		end
	end
	return self
end

return SeasonView
