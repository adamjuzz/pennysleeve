-- Only in Studio: looks at what still has to be done before the game can go live. The list is shown on screen
-- (the "Before you publish" button) and in the Output window. Players never see it.
local Players = game:GetService("Players")
local Market = game:GetService("MarketplaceService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Store = require(Shared.Store)
local Audio = require(Shared.Audio)
local Doctor = {}

-- Every line: { ok = true | false | nil (only good to know), what, how }
function Doctor.look()
	local out = {}
	local function line(ok, what, how)
		table.insert(out, { ok = ok, what = what, how = how })
	end
	local live = game.PlaceId ~= 0
	line(live, live and "The place is on Roblox" or "The place is not on Roblox yet", "File > Publish to Roblox. Keep it private until this list is green")
	local saves, why = pcall(function()
		game:GetService("DataStoreService"):GetDataStore("HordeStreet-check"):GetAsync("check")
	end)
	line(saves, saves and "Saving works" or "Saving does not work here", "Publish first, then Game Settings > Security > Enable Studio Access to API Services" .. (saves and "" or `. Roblox says: {string.sub(tostring(why), 1, 90)}`))
	local empty, wrong, seen = {}, {}, {}
	for kind, list in { Product = Store.PRODUCTS, GamePass = Store.PASSES } do
		for key, Q in list do
			if Q.id == 0 then
				table.insert(empty, Q.name)
			elseif seen[Q.id] then
				table.insert(wrong, `{Q.name} (same number as {seen[Q.id]})`)
			else
				seen[Q.id] = Q.name
				local ok, info = pcall(function()
					return Market:GetProductInfoAsync(Q.id, Enum.InfoType[kind])
				end)
				if not ok or not info then
					table.insert(wrong, `{Q.name} (number not found)`)
				elseif not info.PriceInRobux then
					table.insert(wrong, `{Q.name} (not for sale)`)
				end
			end
		end
	end
	table.sort(empty)
	table.sort(wrong)
	line(#empty == 0, #empty == 0 and "All shop items have a number" or `{#empty} shop items have no number: {table.concat(empty, ", ")}`, "Make them in the Creator Dashboard and paste the numbers into ReplicatedStorage > Shared > Store. Until then they stay hidden for players")
	if #wrong > 0 then
		line(false, `Wrong shop numbers: {table.concat(wrong, ", ")}`, "Check these numbers in the Creator Dashboard")
	end
	local bare = 0
	for _, B in require(script.Parent.Badges).LIST do
		bare += B.id == 0 and 1 or 0
	end
	if bare > 0 then
		line(nil, `{bare} badges have no number`, "Creator Dashboard > your game > Engagement > Badges. Five a day are free. Paste the numbers into ServerScriptService > Badges")
	end
	local songs, sounds, silent = 0, 0, {}
	for part, list in { MUSIC = Audio.MUSIC, JINGLES = Audio.JINGLES, SFX = Audio.SFX } do
		for key, a in list do
			if a.id == 0 then
				songs += part == "MUSIC" and 1 or 0
				sounds += part ~= "MUSIC" and 1 or 0
			elseif not pcall(function()
				return Market:GetProductInfoAsync(a.id, Enum.InfoType.Asset)
			end) then
				table.insert(silent, key)
			end
		end
	end
	line(songs == 0, songs == 0 and "All songs are in" or `{songs} of 4 songs are not uploaded: simple built-in tunes play instead`, "Upload the files from the audio folder and paste the numbers into ReplicatedStorage > Shared > Audio")
	if sounds > 0 then
		line(nil, `{sounds} sound effects still use Roblox's built-in sounds`, "Good enough to start. Upload them later, the same way as the songs")
	end
	if #silent > 0 then
		table.sort(silent)
		line(false, `These sounds have a wrong number: {table.concat(silent, ", ")}`, "Check them in ReplicatedStorage > Shared > Audio")
	end
	line(Players.MaxPlayers <= 12, `Up to {Players.MaxPlayers} players on one server`, "12 or fewer keeps phones and the server quick: Creator Dashboard > your place > Access")
	line(nil, "Try it on a real phone", "Roblox app > your game. Studio's phone view does not show how fast it runs")
	line(nil, "Try it with two players", "Test tab > Clients and Servers > 2 players > Start. Make a team, then play apart")
	line(nil, "Fill in the age questions", "Creator Dashboard > your game > Questionnaire. It has cartoon fighting without blood. No paid random items: crates and spins cannot be bought")
	return out
end
function Doctor.print(list)
	print("Horde Street: before you publish")
	for _, l in list do
		print(`  [{l.ok == true and "OK" or l.ok == false and "TO DO" or "TRY"}] {l.what}` .. (l.ok ~= true and `  ->  {l.how}` or ""))
	end
end
return Doctor
