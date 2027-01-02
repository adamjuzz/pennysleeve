-- The game in other languages. The rest of the code writes English; this file swaps it on the way to the screen.
-- One dictionary per language sits next to this file: es, pt, fr, de, id. `lune run tools/words` lists what they miss.
--
-- A key is the English text. {1}, {2} are holes: a number, or something else that is in the dictionary.
--   ["Guard the stand for {1} seconds"], ["{1} is angry!"]
-- Keys that are only a hole, a sign and a hole ("{1}, {2}") cut longer texts into pieces that are looked up one by one.
-- Text that is not in the dictionary stays English. Player names must stay as they are: set the attribute `Raw` on the label.
local Words = {}
local find, sub = string.find, string.sub

Words.LANGS = { es = true, pt = true, fr = true, de = true, id = true }
-- Here a hole is a player's name: anything fits, and it stays as it is
Words.PEOPLE = { ["{1} joined your team"] = true, ["You are in the team of {1}"] = true, ["{1} starts the game"] = true, ["{1} wants to play"] = true, ["{1} (level {2}) wants to play with you"] = true, ["Invite sent to {1}"] = true }
Words.lang = nil :: string? -- nil: English, and then nothing here does any work
Words.missing = nil :: { [string]: boolean }? -- put a table here and everything without a translation is written down in it
Words.used = nil :: { [string]: boolean }? -- the same for every key that was of use
Words.trace = nil :: ((any, string) -> ())? -- for tests: hears the English text of every label

local exact, heads, tails, loose, cache, cached = {}, {}, {}, {}, {}, 0

-- "Beat {1} and {2}" becomes the plain parts around the holes, and the numbers of the holes
local function cut(s)
	local lits, holes, at = {}, {}, 1
	while true do
		local a, b, n = find(s, "{(%d)}", at)
		if not a then
			break
		end
		table.insert(lits, sub(s, at, a - 1))
		table.insert(holes, tonumber(n))
		at = b + 1
	end
	table.insert(lits, sub(s, at))
	return lits, holes
end

function Words.load(list) -- a dictionary: English to something else. nil turns translating off
	exact, heads, tails, loose, cache, cached = {}, {}, {}, {}, {}, 0
	for k, v in list or {} do
		local lits, holes = cut(k)
		if #holes == 0 then
			exact[k] = v
			continue
		end
		local size = 0
		for _, l in lits do
			size += #l
		end
		local outLits, outHoles = cut(v)
		local P = { key = k, lits = lits, holes = holes, outLits = outLits, outHoles = outHoles, size = size, free = Words.PEOPLE[k] }
		local first, last = lits[1], lits[#lits]
		-- found by its first letter, or by its last one, so only a few have to be tried
		local where = first ~= "" and heads or last ~= "" and tails or loose
		if where == loose then
			table.insert(loose, P)
		else
			local b = where == heads and string.byte(first) or string.byte(last, -1)
			where[b] = where[b] or {}
			table.insert(where[b], P)
		end
	end
	local function order(a, b) -- the one that says most goes first
		return if a.size ~= b.size then a.size > b.size else a.key < b.key
	end
	table.sort(loose, order)
	for _, group in { heads, tails } do
		for _, l in group do
			table.sort(l, order)
		end
	end
end

function Words.set(locale: string?) -- like "de-de" or "pt_br"
	local l = string.lower(sub(locale or "", 1, 2))
	l = l == "in" and "id" or l -- an old code for Indonesian
	Words.lang = Words.LANGS[l] and l or nil
	Words.load(Words.lang and (require :: any)(script:WaitForChild(l)) or nil)
	return Words.lang
end

local BIG = { ["á"] = "Á", ["à"] = "À", ["â"] = "Â", ["ã"] = "Ã", ["ä"] = "Ä", ["ç"] = "Ç", ["é"] = "É", ["è"] = "È", ["ê"] = "Ê", ["í"] = "Í", ["ñ"] = "Ñ", ["ó"] = "Ó", ["ô"] = "Ô", ["ö"] = "Ö", ["œ"] = "Œ", ["ú"] = "Ú", ["ü"] = "Ü" }
local function capital(s)
	local lead = string.match(s, "^\194[\161\191]") or "" -- ¡ and ¿ come before the first letter
	local c = string.match(s, "^[%z\1-\127\194-\244][\128-\191]*", #lead + 1) or ""
	return lead .. (BIG[c] or string.upper(c)) .. sub(s, #lead + #c + 1)
end

local look: (string) -> string?
local function hole(s: string): string? -- what goes in a hole: a number as it is, or something that has a translation
	if s == "" then
		return nil
	elseif not find(s, "%a") or find(s, "^[%d.]+[smk]$") then
		return find(s, "[%d\1]") and s or nil -- \1: "some number", used by tools/words
	end
	return look(s)
end
local function match(P, s: string, at: number, i: number, got): boolean
	local lit, last = P.lits[i + 1], i == #P.holes
	if last then
		if lit ~= "" and sub(s, -#lit) ~= lit then
			return false
		end
		local rest = sub(s, at, #s - #lit)
		got[P.holes[i]] = if P.free then (rest ~= "" and rest or nil) else hole(rest)
		return got[P.holes[i]] ~= nil
	end
	local from = at + 1
	while true do
		local a, b = find(s, lit, from, true)
		if not a then
			return false
		end
		local t = if P.free then sub(s, at, a - 1) else hole(sub(s, at, a - 1))
		if t and match(P, s, b + 1, i + 1, got) then
			got[P.holes[i]] = t
			return true
		end
		from = a + 1
	end
end
local function try(list, s: string): string?
	for _, P in list or {} do
		local first = P.lits[1]
		if first ~= "" and sub(s, 1, #first) ~= first then
			continue
		end
		local got = {}
		if match(P, s, #first + 1, 1, got) then
			if Words.used then
				Words.used[P.key] = true
			end
			local out = P.outLits[1]
			for i, h in P.outHoles do
				out ..= (got[h] or "") .. P.outLits[i + 1]
			end
			return out
		end
	end
	return nil
end
local function search(s: string): string?
	-- cut into sentences and parts of a list first: "Great {1}" must not swallow the rest of the list
	local t = exact[s]
	if t and Words.used then
		Words.used[s] = true
	end
	return t or try(loose, s) or try(heads[string.byte(s)], s) or try(tails[string.byte(s, -1)], s)
end
function look(s: string): string? -- the translation, or nil when there is none
	local t = cache[s]
	if t == nil then
		t = search(s)
		if not t then -- "Hard hat" also stands for "hard hat", and the other way round
			local c = sub(s, 1, 1)
			if find(c, "%u") then
				t = search(string.lower(c) .. sub(s, 2))
				t = t and capital(t)
			elseif find(c, "%l") then
				t = search(string.upper(c) .. sub(s, 2))
			end
		end
		if cached > 3000 then -- clocks and counters make new texts all the time
			cache, cached = {}, 0
		end
		cache[s] = t or false
		cached += 1
	end
	return t or nil
end

function Words.say(s: string): string
	if not Words.lang or not find(s, "%a%a") then
		return s
	end
	local t = look(s)
	if not t and Words.missing then
		Words.missing[s] = true
	end
	return t or s
end

-- ---------- On the screen ----------
local TextService = game:GetService("TextService")
local ENDLESS = 1e5
-- Rough width and height, for when Roblox cannot say. Tests use it as well
function Words.guess(s, size, _font, frame)
	local em, wide, lines = size * 0.86, 0, 0
	for _, row in string.split(s, "\n") do
		local x = 0
		lines += 1
		for i, word in string.split(row, " ") do
			local w = 0
			for c in string.gmatch(word, "[%z\1-\127\194-\244][\128-\191]*") do
				w += find(c, "[iljI.,'!|:;]") and 0.31 or find(c, "[ftr%-()]") and 0.43 or find(c, "[mwMW%%]") and 0.93 or find(c, "[A-Z]") and 0.73 or 0.61
			end
			local gap = i > 1 and 0.27 or 0
			if x > 0 and (x + gap + w) * em > frame.X then
				lines += 1
				x = w
			else
				x += gap + w
			end
			wide = math.max(wide, x * em)
		end
	end
	return Vector2.new(wide, lines * size)
end
local function measure(o, s, size, wide): Vector2
	local ok, v = pcall(function()
		return TextService:GetTextSize(s, size, o.Font, Vector2.new(wide, ENDLESS))
	end)
	return ok and v or Words.guess(s, size, o.Font, Vector2.new(wide, ENDLESS))
end
-- How much room there is inside something, before any UIScale. Counted from the sizes, so it is right at once
local function room(o): Vector2
	if not o or not o:IsA("GuiObject") then
		local cam = workspace.CurrentCamera
		return cam and cam.ViewportSize or Vector2.new(900, 500)
	end
	local S, out = o.Size, room(o.Parent)
	local pad = o:FindFirstChildOfClass("UIPadding")
	local x, y = out.X * S.X.Scale + S.X.Offset, out.Y * S.Y.Scale + S.Y.Offset
	if pad then
		x -= pad.PaddingLeft.Offset + pad.PaddingRight.Offset
		y -= pad.PaddingTop.Offset + pad.PaddingBottom.Offset
	end
	return Vector2.new(x, y)
end
-- The biggest size at which a translation fits where the English did, and whether it needs more than one line
function Words.fit(o, english, s, size, wraps): (number, boolean)
	local r = room(o)
	local en = measure(o, english, size, wraps and r.X or ENDLESS)
	local w = math.max(r.X * (o:IsA("TextButton") and 0.93 or 0.98), math.min(en.X, wraps and r.X or ENDLESS))
	local h = math.max(r.Y, en.Y)
	local low = math.min(size, math.max(7, size * 0.5))
	local one = measure(o, s, size, ENDLESS)
	if one.X <= w then
		return size, wraps
	end
	local flat = math.max(low, math.floor(size * w / one.X * 2) / 2)
	if not wraps and (flat > size * 0.85 or h < size * 1.6) then
		return flat, false
	end
	local long = "" -- a word that does not fit would be cut in two
	for word in string.gmatch(s, "%S+") do
		long = #word > #long and word or long
	end
	local n = size
	while n > low and (measure(o, s, n, w).Y > h or measure(o, long, n, ENDLESS).X > w) do
		n = math.max(low, n - 0.5)
	end
	if not wraps and flat >= n then
		return flat, false
	end
	return n, true
end

local followed = setmetatable({}, { __mode = "k" }) -- labels that are taken care of. The simple street is put away and comes back: its signs must not be translated twice
local function follow(o)
	if followed[o] then
		return
	end
	followed[o] = true
	local out, size, small, wraps = nil, o.TextSize, nil, o.TextWrapped
	local function turn()
		local s = o.Text
		if s == out then -- this is the translation we put there ourselves
			return
		end
		if Words.trace then
			Words.trace(o, s)
		end
		local t = o:GetAttribute("Raw") and s or Words.say(s)
		if small and o.TextSize == small then
			o.TextSize, o.TextWrapped = size, wraps
		else
			size, small = o.TextSize, nil -- the game chose another size
		end
		out = t
		if t ~= s then
			if not o.TextScaled then
				local n, two = Words.fit(o, s, t, size, wraps)
				small = (n ~= size or two ~= wraps) and n or nil
				if small then
					o.TextSize, o.TextWrapped = n, two
				end
			end
			o.Text = t
		end
	end
	o:GetPropertyChangedSignal("Text"):Connect(turn)
	turn()
end
function Words.watch(root) -- translates every text in here, now and later
	if not Words.lang or not root then
		return
	end
	local function add(o)
		if o:IsA("TextLabel") or o:IsA("TextButton") then
			follow(o)
		elseif o:IsA("LayerCollector") then
			o.AutoLocalize = false
		end
	end
	root.DescendantAdded:Connect(add)
	add(root)
	for _, o in root:GetDescendants() do
		add(o)
	end
end
function Words.locale(): string -- the language this player uses Roblox in
	local ok, l = pcall(function()
		return game:GetService("LocalizationService").RobloxLocaleId
	end)
	if not ok or not l or l == "" then
		ok, l = pcall(function()
			return (game:GetService("Players").LocalPlayer :: any).LocaleId
		end)
	end
	return ok and l or "en-us"
end

return Words
