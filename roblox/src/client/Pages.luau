-- The pages for coming back: weekly event, mastery goals and titles, and the encore switch on the Street page.
-- Hud.luau makes one of these and hands over its own building blocks (`h`).
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Data = require(Shared.Data)
local Extra = require(Shared.Extra)
local Progress = require(Shared.Progress)
local SeasonView = require(script.Parent:WaitForChild("SeasonView")) -- the season, its pass and the looks

local Pages = {}
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local HEAD, BODY = Enum.Font.FredokaOne, Enum.Font.GothamBold
local TAN, LIME = Color3.fromHex("cdb594"), Color3.fromHex("a8dc86")

-- Titles float over everybody's head. The server says who wears which one
local function heads()
	for _, player in Players:GetPlayers() do
		local head = player.Character and player.Character:FindFirstChild("Head")
		local k = player:GetAttribute("Title")
		local T = k and Extra.TITLE[k]
		local tag = head and head:FindFirstChild("Title")
		if tag and tag:GetAttribute("k") ~= k then
			tag:Destroy()
			tag = nil
		end
		if head and T and not tag then
			local g = Instance.new("BillboardGui")
			g.Name, g.Size, g.StudsOffset, g.MaxDistance = "Title", UDim2.fromScale(8, 0.9), Vector3.new(0, 3.7, 0), 140 -- above the VIP tag and any hat
			g:SetAttribute("k", k)
			local t = Instance.new("TextLabel")
			t.Size, t.BackgroundTransparency, t.Text, t.TextScaled = UDim2.fromScale(1, 1), 1, T.name, true
			t.Font, t.TextColor3, t.TextStrokeTransparency, t.TextStrokeColor3 = HEAD, Color3.fromHex(T.color), 0, Color3.fromHex("2c1a33")
			t.Parent = g
			g.Parent = head
		end
	end
end

function Pages.new(h)
	local self = { encore = 0 }
	local label, box, button, icon = h.label, h.box, h.button, h.icon
	local INK, PAPER, SUN, GREEN, SAND, PLUM, BROWN, DULL = h.INK, h.PAPER, h.SUN, h.GREEN, h.SAND, h.PLUM, h.BROWN, h.DULL
	local function page(name)
		local f = h.make("Frame", { Name = name, Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(402, 350), BackgroundTransparency = 1, Visible = false }, h.panel)
		h.pages[name] = f
		return f
	end
	local function back(f, to, words)
		button(f, { Position = UDim2.fromOffset(0, 304), Size = UDim2.fromOffset(100, 48), Text = "Back", TextSize = 18, BackgroundColor3 = SAND }, function()
			h.open(to)
		end)
		return label(f, 112, 304, 290, 46, words, 12, PLUM, { Font = BODY, TextWrapped = true, TextXAlignment = LEFT })
	end
	local function prize(k, n)
		return `{n} {Progress.NAMES[k]}` .. ((k == "wood" or k == "gold") and n > 1 and "s" or "")
	end

<<<<<<< HEAD
	-- ---------- The way in: buttons on the Daily page ----------
	local function door(x, wide, words, to)
		local b = button(h.pages.Daily, { Position = UDim2.fromOffset(x, 290), Size = UDim2.fromOffset(wide, 36), Text = words, TextSize = 15, BackgroundColor3 = PLUM, TextColor3 = PAPER }, function()
=======
	-- ---------- The way in: two buttons on the Daily page ----------
	local function door(x, words, to)
		local b = button(h.pages.Daily, { Position = UDim2.fromOffset(x, 304), Size = UDim2.fromOffset(197, 48), Text = words, TextSize = 17, BackgroundColor3 = PLUM, TextColor3 = PAPER }, function()
>>>>>>> claude/tender-einstein-gimdrb
			h.open(to)
		end)
		return h.dot(b)
	end
	local weekDot, masterDot = door(182, 118, "Weekly event", "Week"), door(306, 96, "Mastery", "Mastery")
	h.door, h.page, h.back = door, page, back
	local season = SeasonView.new(h)
	self.line = season.line

	-- ---------- Weekly event ----------
	local week = page("Week")
	local wName = label(week, 0, 0, 268, 30, "", 24, PLUM, { TextXAlignment = LEFT })
	local wLeft = label(box(week, { Position = UDim2.fromOffset(276, 2), Size = UDim2.fromOffset(126, 26), BackgroundColor3 = INK }, 9), 0, 0, 126, 26, "", 14, SUN)
	label(week, 0, 31, 402, 18, "Play whatever you like. Every run earns event stamps", 13, PLUM, { Font = BODY, TextXAlignment = LEFT })
	local ways = box(week, { Position = UDim2.fromOffset(0, 53), Size = UDim2.fromOffset(402, 80), BackgroundColor3 = SAND }, 12)
	local way = {}
	for i = 1, 6 do
		local x, y = i <= 3 and 10 or 176, 5 + (i - 1) % 3 * 24
		local badge = box(ways, { Position = UDim2.fromOffset(x, y + 1), Size = UDim2.fromOffset(26, 20), BackgroundColor3 = SUN }, 7)
		way[i] = { n = label(badge, 0, 0, 26, 20, "", 13), t = label(ways, x + 32, y, i <= 3 and 128 or 192, 22, "", 12, INK, { Font = BODY, TextXAlignment = LEFT }) }
	end
	local wBar = box(week, { Position = UDim2.fromOffset(0, 140), Size = UDim2.fromOffset(402, 20), BackgroundColor3 = PLUM }, 10)
	local wFill = box(wBar, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN }, 10)
	local wCount = label(wBar, 0, 0, 402, 20, "", 14, PAPER, { ZIndex = 3, TextStrokeTransparency = 0.3, TextStrokeColor3 = INK })
	local prizes = {}
	for i, Q in Extra.TRACK do
		local f = h.make("TextButton", { Position = UDim2.fromOffset((i - 1) % 5 * 81.5, 165 + (i - 1) // 5 * 68), Size = UDim2.fromOffset(76, 64), BackgroundColor3 = SAND, BorderSizePixel = 0, Text = "", AutoButtonColor = true }, week)
		h.round(f, 10)
		icon(Progress.ICONS[Q.k], f, { Position = UDim2.fromOffset(Q.title and 4 or 8, 3), Size = UDim2.fromOffset(32, 32), BackgroundTransparency = 1, Active = false })
		label(f, 38, 8, 36, 22, Q.title and "+ title" or `x{Q.n}`, Q.title and 10 or Q.n > 99 and 13 or 16, INK)
		prizes[i] = { f = f, t = label(f, 0, 37, 76, 24, "", 12, BROWN) }
		f.Activated:Connect(function()
			h.send("week", i)
		end)
	end
	local wNote = back(week, "Daily", "")
	local function showWeek(P, now)
		local _, T, left = Extra.week(now)
		wName.Text, wLeft.Text = T.name, Extra.leftText(left)
		local foe = ""
		for _, e in Data.ALBUM do
			foe = e[1] == T.foe and e[2] or foe
		end
		local list = {
			{ "1", "Play a run" }, { `+{Extra.STAMP_WIN}`, "Win it" }, { "+1", "2 min. of All night" },
			{ "+1", `Clear {T.per} of these: {foe}` }, { "+1", `Play on {Data.LOOKS[T.street].name}` }, { "+1", `Meet the twist {Data.twist(T.twist).name}` },
		}
		for i, q in list do
			way[i].n.Text, way[i].t.Text = q[1], q[2]
		end
		local last = Extra.TRACK[#Extra.TRACK].at
		wFill.Size = UDim2.fromScale(math.clamp(P.event / last, 0, 1), 1)
		wFill.Visible = P.event > 0
		wCount.Text = `{P.event} of {last} stamps`
		for i, q in prizes do
			local Q, had = Extra.TRACK[i], P.eventGot[i]
			local can = not had and P.event >= Q.at
			q.t.Text = had and "Done" or can and "Take" or `At {Q.at}`
			q.t.TextSize, q.t.TextColor3 = can and 17 or 13, can and INK or Color3.fromHex("7a4a10")
			q.f.BackgroundColor3 = had and LIME or can and SUN or SAND
		end
		wNote.Text = `The last prize also gives the title "{T.title}". Prizes you forget are yours when the week ends`
	end

	-- ---------- Mastery ----------
	local mastery = page("Mastery")
	label(mastery, 0, 8, 120, 30, "Mastery", 26, PLUM, { TextXAlignment = LEFT })
	local mCount = label(mastery, 124, 10, 146, 28, "", 14, PLUM, { Font = BODY })
	button(mastery, { Position = UDim2.fromOffset(280, 0), Size = UDim2.fromOffset(122, 48), Text = "Your titles", TextSize = 16 }, function()
		h.open("Titles")
	end)
	local mList = h.make("ScrollingFrame", { Position = UDim2.fromOffset(0, 54), Size = UDim2.fromOffset(406, 243), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = PLUM, CanvasSize = UDim2.fromOffset(0, #Extra.MASTERY * 57) }, mastery)
	back(mastery, "Daily", "Long goals, no time limit. A win counts in every mode")
	local rows = nil
	local function build() -- the pictures are only made when somebody looks
		rows = {}
		for i, G in Extra.MASTERY do
			local f = box(mList, { Position = UDim2.fromOffset(0, (i - 1) * 57), Size = UDim2.fromOffset(394, 52), BackgroundColor3 = SAND }, 12)
			icon(G.icon, f, { Position = UDim2.fromOffset(4, 5), Size = UDim2.fromOffset(42, 42), BackgroundTransparency = 1 })
			label(f, 52, 3, 246, 18, G.text, 12, INK, { Font = BODY, TextXAlignment = LEFT })
			local bar = box(f, { Position = UDim2.fromOffset(52, 24), Size = UDim2.fromOffset(236, 9), BackgroundColor3 = TAN }, 5)
			rows[G.k] = {
				f = f, i = i,
				fill = box(bar, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN }, 5),
				n = label(f, 52, 34, 120, 16, "", 12, PLUM, { Font = BODY, TextXAlignment = LEFT }),
				b = button(f, { Position = UDim2.fromOffset(302, 2), Size = UDim2.fromOffset(86, 48), Text = "", TextSize = 16 }, function()
					h.send("mastery", G.k)
				end),
			}
			label(f, 168, 34, 120, 16, prize(G.prize, G.n), 12, BROWN, { Font = BODY, TextXAlignment = RIGHT })
		end
	end
	local function comma(n)
		local s = tostring(n)
		return n >= 1000 and `{s:sub(1, -4)},{s:sub(-3)}` or s
	end
	local function showMastery(P)
		if not rows then
			build()
		end
		local order = {}
		mCount.Text = `{P.masters} of {#Extra.MASTERY} done`
		for _, G in Extra.MASTERY do
			local q, have, had = rows[G.k], math.min(G.have(P), G.need), P.mastery[G.k]
			local can = not had and have >= G.need
			q.fill.Size, q.fill.Visible = UDim2.fromScale(have / G.need, 1), have > 0
			q.n.Text = `{comma(have)} of {comma(G.need)}`
			q.b.Text = had and "Done" or can and "Take" or "Not yet"
			q.b.BackgroundColor3 = had and LIME or can and SUN or DULL
			q.at = (can and 2 or had and -1 or have / G.need) - q.i / 1000
			table.insert(order, q)
		end
		table.sort(order, function(a, b) -- prizes to take first, then the nearest goals, finished ones last
			return a.at > b.at
		end)
		for i, q in order do
			q.f.Position = UDim2.fromOffset(0, (i - 1) * 57)
		end
	end

	-- ---------- Titles ----------
	local titles = page("Titles")
	label(titles, 0, 0, 402, 30, "Your titles", 26, PLUM)
	label(titles, 0, 29, 402, 16, "Everybody sees it over your head. Tap to wear it, tap again to take it off", 11, PLUM, { Font = BODY })
	back(titles, "Mastery", "")
	local names = {}
	local tList = h.make("ScrollingFrame", { Position = UDim2.fromOffset(0, 50), Size = UDim2.fromOffset(408, 247), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = PLUM, CanvasSize = UDim2.fromOffset(0, math.ceil(#Extra.TITLES / 3) * 57) }, titles)
	for i, T in Extra.TITLES do
		local f = h.make("TextButton", { Position = UDim2.fromOffset((i - 1) % 3 * 133, (i - 1) // 3 * 57), Size = UDim2.fromOffset(129, 53), BackgroundColor3 = SAND, BorderSizePixel = 0, Text = "", AutoButtonColor = true }, tList)
		h.round(f, 9)
		label(f, 0, 6, 129, 18, T.name, 14)
		names[T.k] = { f = f, T = T, n = label(f, 2, 23, 125, 27, "", 11, PLUM, { Font = BODY, TextWrapped = true }) }
		f.Activated:Connect(function()
			h.send("title", T.k)
		end)
	end
	local function showTitles(P)
		for k, q in names do
			q.n.Text = P.title == k and "Wearing it" or P.titles[k] and "Tap to wear" or q.T.how
			q.f.BackgroundColor3 = P.title == k and LIME or P.titles[k] and SUN or SAND
		end
	end

	-- ---------- Encores: the row on top of the Street page ----------
	local switch = h.make("Frame", { Name = "Encores", Size = UDim2.fromOffset(402, 54), BackgroundColor3 = PAPER, BorderSizePixel = 0, Visible = false }, h.pages.Street)
	h.round(switch, 16)
	local picks = {}
	local function pick(n)
		return function()
			self.encore = n
			h.newLevel()
		end
	end
	picks[0] = button(switch, { Size = UDim2.fromOffset(84, 48), Text = "Story", TextSize = 18 }, pick(0))
	local word = label(switch, 0, 0, 66, 46, "Encore", 18, PLUM)
	for n = 1, Extra.ENCORES do
		picks[n] = button(switch, { Size = UDim2.fromOffset(45, 48), Text = tostring(n), TextSize = 20 }, pick(n))
	end
	function self.top(P) -- the highest level you may pick
		return self.encore > 0 and math.min(Extra.LAST, P.enc[self.encore] + 1) or P.level
	end
	local was = nil -- how far each encore was, to notice a new level
	function self.moved(P) -- true if there is a new encore level to show
		local new = false
		if not was and P.enc[1] > 0 then -- go on where you were
			for n = 1, Extra.ENCORES do
				self.encore = Extra.encoreOpen(P, n) and n or self.encore
			end
			new = true
		elseif was and self.encore > 0 then
			new = P.enc[self.encore] > was[self.encore]
		end
		was = table.clone(P.enc)
		return new
	end
	-- What the level card says. q: the labels of the Street page
	function self.card(P, lv, q)
		local on = Extra.encoreOpen(P, 1)
		switch.Visible, q.logo.Visible = on, not on
		self.encore = on and self.encore or 0
		local n = 0
		while Extra.encoreOpen(P, n + 1) do
			n += 1
		end
		local x = (402 - (84 + 70 + n * 50)) / 2
		picks[0].Position, word.Position = UDim2.fromOffset(x, 3), UDim2.fromOffset(x + 88, 4)
		for i, b in picks do
			b.Visible = i <= n
			b.BackgroundColor3 = i == self.encore and SUN or SAND
			if i > 0 then
				b.Position = UDim2.fromOffset(x + 158 + (i - 1) * 50, 3)
			end
		end
		for i, s in q.cells do
			s.name.Text = q.words[i]
			s.gain.TextSize = 15
		end
		if self.encore == 0 then
			return
		end
		local L, e = Data.LEVELS[lv], self.encore
		local coins, first = Extra.encorePay(lv, e)
		local had = P.enc[e] >= lv
		local rules = Extra.rule(lv, e).name
		q.street.Text, q.goal.Text = `{Data.look(lv).name}, Encore {e}. Your strength: {Progress.score(P)}`, Data.goalText(lv, e)
		local cells = { { "First win", had and "Done" or `{first} coins,\n{L.goal == "boss" and "golden" or "wooden"} key` }, { "Every win", `{coins} coins` }, { L.twist and "Two twists" or "Twist", L.twist and `{Data.twist(L.twist).name},\n{rules}` or rules } }
		for i, s in q.cells do
			s.name.Text, s.gain.Text = cells[i][1], cells[i][2]
			s.gain.TextSize = i ~= 2 and 12 or 15
			s.f.BackgroundColor3 = i == 1 and had and SUN or SAND
		end
	end

	-- ---------- For Hud ----------
	function self.show(P, name, now)
		if name == "Week" then
			showWeek(P, now)
		elseif name == "Mastery" then
			showMastery(P)
		elseif name == "Titles" then
			showTitles(P)
		else
			season.show(P, name, now)
		end
	end
	function self.ready(P) -- is there a prize to take? Also moves the red dots
		weekDot.Visible, masterDot.Visible = Extra.weekReady(P) > 0, Extra.masterReady(P) > 0
		return season.ready(P) or weekDot.Visible or masterDot.Visible
	end
	function self.next(P)
		if Extra.weekReady(P) > 0 then
			return "Take an event prize", "Week"
		elseif Extra.masterReady(P) > 0 then
			return "Take a mastery prize", "Mastery"
		end
		return season.next(P)
	end
	function self.words(note) -- what to say with a prize
		if season.words(note) then
			return season.words(note)
		end
		local T = (note.did == "week" or note.did == "mastery") and Extra.TITLE[note.stop]
		return T and `New title: {T.name}. Wear it under Daily, Mastery, Your titles` or ""
	end
	function self.over(r, P) -- the results of an encore run, or nil
		if (r.encore or 0) > 0 then
			local more = r.opened and (r.level < Extra.LAST and ` Level {r.level + 1} is open.` or ` Encore {r.encore + 1} is open!`) or r.won and r.level == Extra.LAST and " What a show!" or ""
			return r.won and `Encore {r.encore}, level {r.level}` or "Overrun", (r.won and "Clear! " or "") .. `You cleared {r.kills} zombies.` .. more .. (r.ups > 0 and ` You are now rank {r.rank}.` or "") .. (r.won and "" or " Better gear makes the next try easier.")
		elseif r.level == Extra.LAST and r.won and P and P.enc[1] == 0 then
			return `Level {r.level} clear`, "You beat the whole game! Encore 1 is open: every level again, tougher and with a twist. Pick it on top of the Street page."
		end
		return nil
	end
	task.spawn(function()
		while h.panel.Parent do
			heads()
			task.wait(1)
		end
	end)
	return self
end

return Pages
