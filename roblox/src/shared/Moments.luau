-- The words and numbers behind the big moments of a fight: rows without a hit, name cards of bosses, what got you, and
-- what is new on the first levels. server/Feel.luau counts, client/Feel.luau shows.
local Moments = {}

-- A row: zombies you cleared yourself since you were last hurt, with at most `gap` seconds between two.
-- Each step pays its coins once in a run, so the most there is in one run is the sum
Moments.GAP = 1.5
Moments.ROWS = {
	{ at = 25, coins = 1, name = "On a roll!", color = "ffc62e" },
	{ at = 75, coins = 1, name = "Hot streak!", color = "ff9a3d" },
	{ at = 150, coins = 1, name = "Too quick for them!", color = "ff6fae" },
	{ at = 300, coins = 2, name = "Unstoppable!", color = "c98aff" },
	{ at = 600, coins = 2, name = "What a storm!", color = "6fe3ff" },
}
function Moments.row(n) -- which step a row of n has reached. 0: none yet
	local best = 0
	for i, R in Moments.ROWS do
		best = n >= R.at and i or best
	end
	return best
end

-- Under the name when a boss turns up
Moments.BOSSES = {
	foreman = "Hard hat, harder head", tyreking = "He rolls with the crowd", frost = "Bring a warm coat", ringmaster = "The show is you", captain = "He went down with the ship",
	queen = "Sweet, but she stings", professor = "Please do not touch the wires", dj = "Nobody leaves the dance floor", gong = "He has all the time in the world", purl = "She has you on her needles",
	suds = "Nobody stays clean", mayor = "Vote for him, or else", oak = "Older than the street", slobber = "All mouth, no manners",
}

-- After a loss: one line that helps, for who or what took most of your health at the end.
-- The newer zombies already have such a line (TIPS in Main.client and Zoo)
Moments.LINES = {
	tyres = "Tyres fall where you stay. Keep walking to another part of the street",
	stand = "The stand broke. Chase off the ones who bite it, and walk all the way round",
	walker = "They closed in on you. Walk in wide circles, and turn while there is still a gap",
	runner = "Runners are quick. Turn early, and do not let them get behind you",
	elite = "Elites hit harder. Keep away from the one with the name while you clear the others",
	boss = "A boss always shows where it will strike. Leave the red shapes first, then shoot",
	any = "Keep moving, and take every bag you can reach",
}

-- What is new on the first levels: shown when the run starts, and promised on the results before it
Moments.FIRST = {
	{ icon = "bag", name = "Groceries", text = "Stand on a bag to take it. It makes you stronger" },
	{ icon = "runner", name = "Runners", text = "Thin and fast. Turn before they reach you" },
	{ icon = "lantern", name = "Lanterns", text = "Stay in the circle until the lantern burns" },
	{ icon = "toolbox", name = "Elites", text = "Big ones with a name. Beat them for a toolbox" },
	{ icon = "foreman", name = "The first boss", text = "Step out of the red shapes, then shoot" },
}
return Moments
