-- Which texts have no translation yet? Run ./build.sh first, then: lune run tools/words
-- lune run tools/words de      only German, ready to paste into src/shared/Words/de.luau
-- lune run tools/words all     every English text the game has
-- lune run tools/words old     keys in the dictionaries that nothing seems to use any more
local process = require("@lune/process")
local want = process.args[1]
local all, F = require("../test/collect")()
local W = F.client(F.place:GetService("ReplicatedStorage").Shared.Words)
local texts = {}
for s in all do table.insert(texts, s) end
table.sort(texts)
local function show(s) return (string.format("%q", s):gsub("\\\n", "\\n"):gsub("\\?\1", "{?}"):gsub("\\001", "{?}")) end
if want == "all" then
	for _, s in texts do print(show(s), all[s]) end
	return
end
local total = 0
for _, lang in { "de", "es", "fr", "id", "pt" } do
	if want and want ~= "old" and want ~= lang then continue end
	W.set(lang)
	W.missing = {}
	W.used = want == "old" and {} or nil
	for _, s in texts do W.say(s) end
	if want == "old" then
		for k in W.used and require(`../src/shared/Words/{lang}`) or {} do if not W.used[k] then print(lang, show(k)) end end
		continue
	end
	local n = 0
	for _, s in texts do
		if W.missing[s] then
			n += 1
			if want or n <= 40 then print(`\t[{show(s)}] = "",{want and "" or " -- " .. lang}`) end
		end
	end
	print(`{lang}: {#texts - n} of {#texts} texts, {n} missing`)
	total += n
end
print(want == "old" and "that is all" or total == 0 and "ALL GOOD" or "MISSING " .. total)
