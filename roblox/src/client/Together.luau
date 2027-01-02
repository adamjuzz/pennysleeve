-- Playing with friends, on the screen: the page of the giant boss, the list that compares you with your friends, inviting,
-- and what the results say about it. Hud.luau hands over its building blocks (`h`) through `take`. The server side is Friends.luau.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Data = require(Shared.Data)
local Progress = require(Shared.Progress)
local Giant = require(Shared.Giant)

local Together = {}
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local BODY = Enum.Font.GothamBold
local GOOD = Color3.fromHex("2f8f4a")

-- Roblox's own window for inviting. Whoever comes with this invite lands in your team: `host` tells the server whom they came for.
-- There is no prize for sending one. id: one friend, or nil to choose there
function Together.invite(id)
	pcall(function()
		local Social = game:GetService("SocialService")
		local o = Instance.new("ExperienceInviteOptions")
		o.LaunchData = game:GetService("HttpService"):JSONEncode({ host = Players.LocalPlayer.UserId })
		if id then
			o.InviteUser = id
		end
		Social:PromptGameInvite(Players.LocalPlayer, o)
	end)
end

-- hud: what Hud.new returns. Gives `h` back, so it fits into the line that makes the other pages
function Together.take(h, hud)
	local self = {}
	hud.mates = self
	local label, box, button, icon = h.label, h.box, h.button, h.icon
	local INK, PAPER, SUN, SAND, PLUM, BROWN, DULL = h.INK, h.PAPER, h.SUN, h.SAND, h.PLUM, h.BROWN, h.DULL
	local function page(name)
		local f = h.make("Frame", { Name = name, Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(402, 350), BackgroundTransparency = 1, Visible = false }, h.panel)
		h.pages[name] = f
		return f
	end

	-- ---------- The giant boss ----------
	button(h.pages.Team, { Position = UDim2.fromOffset(0, 126), Size = UDim2.fromOffset(197, 48), Text = "Giant boss", TextSize = 19, BackgroundColor3 = Color3.fromHex("ff9a3d") }, function()
		h.open("Giant")
	end)
	local giant = page("Giant")
	label(giant, 0, 0, 402, 32, "Giant boss", 28, PLUM)
	local gToday = label(giant, 0, 32, 402, 20, "", 14, PLUM, { Font = BODY })
	local how = box(giant, { Position = UDim2.fromOffset(0, 58), Size = UDim2.fromOffset(402, 122), BackgroundColor3 = SAND }, 14)
	for i, s in {
		"For a team of up to six, or for you alone. It is as strong as your team",
		"It runs after one of you. Its front is hard, so the others hit its back",
		"When it closes up, get on all the plates at once. Alone they stay down for a while",
		"Stand next to a fallen friend to help them up. Alone you get a second wind",
	} do
		label(how, 12, 5 + (i - 1) * 28, 378, 27, s, 12, INK, { Font = BODY, TextWrapped = true, TextXAlignment = LEFT })
	end
	local prize = box(giant, { Position = UDim2.fromOffset(0, 188), Size = UDim2.fromOffset(402, 92), BackgroundColor3 = PLUM }, 14)
	local gPrize = label(prize, 10, 4, 382, 22, "", 14, PAPER)
	for i, Q in Giant.PRIZE do
		local f = box(prize, { Position = UDim2.fromOffset(14 + (i - 1) * 127, 30), Size = UDim2.fromOffset(120, 54), BackgroundColor3 = PAPER }, 10)
		icon(Progress.ICONS[Q.k], f, { Position = UDim2.fromOffset(6, 7), Size = UDim2.fromOffset(40, 40), BackgroundTransparency = 1 })
		label(f, 48, 6, 68, 24, `x{Q.n}`, 18, INK, { TextXAlignment = LEFT })
		label(f, 48, 29, 68, 18, Progress.NAMES[Q.k], 11, BROWN, { Font = BODY, TextXAlignment = LEFT })
	end
	button(giant, { Position = UDim2.fromOffset(0, 288), Size = UDim2.fromOffset(100, 58), Text = "Back", TextSize = 20, BackgroundColor3 = SAND }, function()
		h.open("Team")
	end)
	local gPlay = button(giant, { Position = UDim2.fromOffset(110, 288), Size = UDim2.fromOffset(292, 58), Text = "", TextSize = 24 }, function()
		if hud.profile and Giant.may(hud.profile, Giant.CODE) then
			h.send("play", Giant.CODE)
		else
			hud.ui("bad")
		end
	end)
	local function showGiant(P, now)
		local yes, ready = P.level >= Giant.FROM, Giant.ready(P, now)
		gToday.Text = `Today: {Data.FOES[Giant.today(now).k].boss}, as big as a house`
		gPrize.Text = ready and "First win of the day, always exactly this" or yes and `Won today! The next prize is tomorrow. Prizes won: {P.giants}` or "First win of the day, always exactly this"
		gPlay.Text = not yes and `Opens at level {Giant.FROM}` or ready and "Start" or "Play again"
		gPlay.BackgroundColor3 = yes and SUN or DULL
	end

	-- ---------- Friends ----------
	button(h.pages.Team, { Position = UDim2.fromOffset(205, 126), Size = UDim2.fromOffset(197, 48), Text = "Friends", TextSize = 19, BackgroundColor3 = Color3.fromHex("bfe3f0") }, function()
		h.open("Friends")
	end)
	local pals = page("Friends")
	label(pals, 0, 0, 402, 26, "You and your friends", 22, PLUM)
	local BY = { { k = "far", name = "Furthest" }, { k = "night", name = "Best night" }, { k = "week", name = "This week" } }
	local by, list, waiting, drawn, askedAt = 1, nil, false, false, -1e9
	local online = {} -- [user id] = true: in this game on another server, as far as Roblox tells us
	local showPals
	local tabs = {}
	for i, B in BY do
		tabs[i] = button(pals, { Position = UDim2.fromOffset((i - 1) * 135.5, 29), Size = UDim2.fromOffset(131, 46), Text = B.name, TextSize = 15 }, function()
			by = i
			showPals()
		end)
	end
	local rowsBox = h.make("ScrollingFrame", { Position = UDim2.fromOffset(0, 80), Size = UDim2.fromOffset(402, 217), BackgroundColor3 = SAND, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = PLUM, CanvasSize = UDim2.new() }, pals)
	h.round(rowsBox, 12)
	button(pals, { Position = UDim2.fromOffset(0, 302), Size = UDim2.fromOffset(100, 48), Text = "Back", TextSize = 18, BackgroundColor3 = SAND }, function()
		h.open("Team")
	end)
	local note = label(pals, 112, 302, 290, 48, "", 12, PLUM, { Font = BODY, TextWrapped = true, TextXAlignment = LEFT })
	local function words(q) -- the number of this list
		if by == 1 then
			return q.far >= 100 and `Encore {q.far // 100}, level {q.far % 100}` or `Level {q.far}`
		elseif by == 2 then
			return q.night > 0 and Data.clock(q.night) or "Not tried yet"
		end
		return q.week == 1 and "1 stamp" or `{q.week} stamps`
	end
	local pressed = {} -- [user id] = when
	function showPals()
		for i, b in tabs do
			b.BackgroundColor3 = i == by and SUN or SAND
		end
		for _, q in rowsBox:GetChildren() do
			if q:IsA("GuiObject") then
				q:Destroy()
			end
		end
		note.Text = not list and "Asking Roblox for your friends" or list.off and "Roblox did not answer. Try again later" or not list.done and "Looking up more friends" or "Only friends who have played are here, and only you see this list"
		if not list then
			return
		end
		local k, me = BY[by].k, Players.LocalPlayer.UserId
		local rows = table.clone(list.rows)
		table.sort(rows, function(a, b)
			return if a[k] ~= b[k] then a[k] > b[k] else a.id < b.id
		end)
		for i, q in rows do
			local f = box(rowsBox, { Position = UDim2.fromOffset(6, 6 + (i - 1) * 54), Size = UDim2.fromOffset(382, 50), BackgroundColor3 = q.id == me and SUN or PAPER }, 10)
			label(f, 6, 0, 30, 50, tostring(i), 15, BROWN)
			local n = label(f, 40, 0, 128, 50, "", 15, INK, { TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd })
			n:SetAttribute("Raw", q.id ~= me) -- a name is never translated
			n.Text = q.id == me and "You" or q.name
			label(f, 170, 0, 110, 50, words(q), 13, INK, { Font = BODY, TextXAlignment = RIGHT })
			if q.id ~= me then
				local crew = hud.crew
				local mine = false
				for _, c in crew and crew.crew or {} do
					mine = mine or c.id == q.id
				end
				local what = mine and "In your team" or q.here and (q.busy and "Playing" or "Ask") or online[q.id] and "Join" or hud.invite.Visible and "Invite" or nil
				if what then
					local off = mine or q.busy or os.clock() - (pressed[q.id] or -99) < 10
					button(f, { Position = UDim2.fromOffset(286, 1), Size = UDim2.fromOffset(93, 48), Text = what, TextSize = 13, BackgroundColor3 = off and DULL or what == "Invite" and SAND or SUN }, function()
						if off then
							hud.ui("bad")
							return
						end
						pressed[q.id] = os.clock()
						if what == "Ask" then
							h.send("ask", q.id)
						elseif what == "Join" then
							h.send("follow", q.id)
						else
							Together.invite(q.id)
						end
						showPals()
					end)
				end
			end
		end
		if #rows < 2 and list.done then
			label(rowsBox, 10, 60, 378, 60, "None of your friends has played yet. Press Ask friends on the team page to play together", 14, BROWN, { Font = BODY, TextWrapped = true })
		end
		rowsBox.CanvasSize = UDim2.fromOffset(0, 10 + #rows * 54)
	end
	function self.set(q) -- from the server
		list, waiting = q, not q.done
		if h.pages.Friends.Visible then
			showPals()
		end
	end
	local function ask()
		if waiting and os.clock() - askedAt < 100 or os.clock() - askedAt < 20 then
			return
		end
		askedAt, waiting = os.clock(), true
		h.send("pals")
		task.spawn(function() -- who is playing right now, on another server
			local ok, got = pcall(function()
				return (Players.LocalPlayer :: any):GetFriendsOnlineAsync(200)
			end)
			if ok and type(got) == "table" then
				online = {}
				for _, q in got do
					if q.PlaceId == game.PlaceId and q.PlaceId ~= 0 and q.GameId and q.GameId ~= game.JobId then
						online[q.VisitorId] = true
					end
				end
				if h.pages.Friends.Visible then
					showPals()
				end
			end
		end)
	end

	-- ---------- For Hud ----------
	function self.show(P, current, now)
		if current == "Giant" then
			showGiant(P, now)
		elseif current == "Friends" then
			ask()
			showPals()
		end
	end
	function self.next(P, now) -- for the "Next" line on the Street page
		return Giant.ready(P, now) and "Fight the giant boss" or nil
	end
	function self.teamText(C) -- what the team brings, in one line
		local P = hud.profile
		local all = P and math.floor(Progress.together(P, #C.crew) * 100 - 99.5) or 0
		return #C.crew > 1 and `Playing together gives you {all}% more coins. The leader picks the level` or C.looking and "Looking for someone. You can play while you wait" or "Play together: more coins, and a key for the first win of the day"
	end
	function self.over(r, title, s) -- the results: what it says now, and what it should say
		if r.level == Giant.CODE then
			title = r.won and "Giant boss beaten" or (r.done or 0) >= 0.8 and "So close!" or "Overrun"
			s = `You cleared {r.kills} zombies.` .. (r.ups > 0 and ` You are now rank {r.rank}.` or "") .. (r.first and " Here is your prize for today!" or r.won and "" or ` It lost {math.floor((r.done or 0) * 100)}% of its health. You can try again as often as you like.`)
		end
		if r.brief then
			title, s = "Your team won", "You came in for the last moments, so you are paid for those. Play the next one from the start!"
		elseif (r.plus or 0) > 0 then
			s ..= ` Playing together: +{r.plus}% coins.`
		end
		return title, s
	end
	return h
end

return Together
