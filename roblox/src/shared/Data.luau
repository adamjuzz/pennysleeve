-- Every number you may want to tune lives here. Distances are in studs, times in seconds.
-- Arrays read left to right, level 1 to 5. `evo` holds the two final forms of a weapon.
local Data = {}

Data.TEAM = 6 -- most players in one team
Data.HALF = 104 -- the street is a square, this far from the middle to each side
Data.TICK = 1 / 20
Data.SLOTS = 4 -- how many weapons, and how many items, one player can carry
Data.HOLD = 0.35 -- how long to stand on a grocery bag to take it
Data.WALK = 21
Data.TILE = 12 -- one square of the last boss's dance floor

-- Order matters: the server sends the number, the client looks up the name
Data.KINDS = {
	"walker", "runner", "brute", "spitter", "bomber", "foreman", "tyreking",
	"mower", "robot", "ball", "boombox", "pigeon", "gull", "banana", "glob", "tyre",
	"coin", "meal", "toolbox", "crate",
	"lid", "mole", "coach", "frost", "ringmaster", "snowball", "star", "rocket", "dog", "van",
	"gnome", "duck", "cat", "hedgehog", "raccoon", "tortoise", "parcel",
	"trench", "nurse", "dj", "record",
	"gran", "cook", "frog", "sheet", "captain", "queen", "professor", "mayor", "bee", "spark", "medal",
	"tramp", "kite", "vacuum", "lantern", "stand",
	"courier", "trolley", "paster", "washer", "ladder", "hush", "gong", "purl", "suds",
	"ticker", "puddle", "yarn", "bubble", "brolly", "cheese",
	"mutt", "gobbler", "lamppost", "angler", "heap", "floaty",
	"oak", "slobber", "acorn", "sapling", "slime",
}
Data.KIND_ID = {}
for i, k in Data.KINDS do
	Data.KIND_ID[k] = i
end

-- `at`: the level that opens it. The others are there from the start
Data.WEAPONS = {
	nail = {
		name = "Nail gun", weight = 1.2,
		dmg = { 13, 13, 15, 17, 20 }, n = { 1, 2, 2, 3, 4 }, cd = { 0.42, 0.46, 0.44, 0.42, 0.4 }, pierce = { 1, 1, 2, 2, 3 },
		text = { "Every fourth nail stuck in a zombie makes them all fly out again", "Two nails per shot", "More damage, nails go through one more", "Three nails per shot", "Four nails, more piercing" },
		evo = {
			{ name = "Nail storm", text = "Never stops firing", dmg = 21, n = 3, cd = 0.13, pierce = 3 },
			{ name = "Pin cushion", text = "Stuck zombies burst into a huge ring of nails", dmg = 30, n = 4, cd = 0.34, pierce = 3 },
		},
	},
	saw = {
		name = "Lawnmower", weight = 1,
		dmg = { 24, 28, 33, 38, 46 }, n = { 1, 1, 2, 2, 3 }, r = { 3.2, 3.7, 3.7, 4.2, 4.2 },
		text = { "Drives circles around you and mows down whatever comes close", "Wider and sharper", "A second mower", "Wider and sharper", "A third mower" },
		evo = {
			{ name = "Ride-on mower", text = "Two enormous mowers that throw zombies aside", dmg = 100, n = 2, r = 7 },
			{ name = "Robot mowers", text = "Seven small ones that go looking for zombies", dmg = 56, n = 7, r = 3.2 },
		},
	},
	boom = {
		name = "Boombox", weight = 1,
		dmg = { 10, 12, 15, 18, 23 }, n = { 1, 1, 1, 1, 2 }, cd = { 7, 6.8, 6.5, 6.2, 6 }, r = { 9, 10, 11, 12, 12.5 },
		text = { "Zombies near it have to dance. Dancers cannot bite", "Louder", "Louder and stronger", "Louder and stronger", "A second boombox" },
		evo = {
			{ name = "Street party", text = "Three boomboxes, and the music never stops", dmg = 34, n = 3, cd = 4.6, r = 13.5 },
			{ name = "Bass drop", text = "The last beat throws every dancer across the street", dmg = 38, n = 1, cd = 4.6, r = 18 },
		},
	},
	mine = {
		name = "Banana skins", weight = 1,
		dmg = { 26, 30, 34, 40, 48 }, n = { 1, 1, 2, 2, 3 }, cd = { 1.3, 1.1, 1.3, 1.1, 1.2 },
		text = { "Dropped where you walk. Zombies slip and skid into each other", "Dropped more often", "Two at a time", "Dropped more often", "Three at a time" },
		evo = {
			{ name = "The whole bunch", text = "Five at a time, and they trip bigger groups", dmg = 72, n = 5, cd = 1 },
			{ name = "Banana split", text = "Every slip ends in a big, sticky splash", dmg = 85, n = 3, cd = 1, r = 8.5 },
		},
	},
	bowl = {
		name = "Bowling ball", weight = 1,
		dmg = { 24, 28, 31, 36, 44 }, n = { 1, 1, 2, 2, 3 }, cd = { 3.2, 3, 3, 2.8, 2.7 },
		text = { "Zombies are the pins. Everyone it hits flies into the ones behind", "Hits harder", "Two balls", "Hits harder", "Three balls" },
		evo = {
			{ name = "Perfect strike", text = "A huge ball that flattens everything", dmg = 120, n = 1, cd = 1.9 },
			{ name = "League night", text = "Eight balls, one down every lane", dmg = 62, n = 8, cd = 2.7 },
		},
	},
	bird = {
		name = "Pigeons", weight = 1,
		dmg = { 12, 12, 13, 14, 16 }, n = { 2, 3, 4, 5, 6 }, cd = { 0.3, 0.3, 0.28, 0.27, 0.25 },
		text = { "Land on zombies and peck until they drop", "Three pigeons", "Four pigeons", "Five pigeons", "Six pigeons" },
		evo = {
			{ name = "Seagulls", text = "Seven big, bad-tempered ones", dmg = 38, n = 7, cd = 0.24 },
			{ name = "The whole flock", text = "Fourteen pigeons", dmg = 18, n = 14, cd = 0.24 },
		},
	},
	rocket = {
		name = "Fireworks", weight = 1,
		dmg = { 44, 46, 54, 58, 66 }, n = { 1, 2, 2, 3, 4 }, cd = { 2.4, 2.6, 2.5, 2.5, 2.4 }, r = { 7, 7, 7.8, 7.8, 8.4 },
		text = { "Rockets fly over the crowd and burst where it is thickest", "Two rockets", "Bigger bursts", "Three rockets", "Four rockets, bigger bursts" },
		evo = {
			{ name = "Grand finale", text = "Twelve rockets, all over the street", dmg = 72, n = 12, cd = 2.9, r = 8.4 },
			{ name = "The big one", text = "One rocket the size of a car", dmg = 330, n = 1, cd = 2.6, r = 18 },
		},
	},
	dog = {
		name = "Good dog", weight = 1,
		dmg = { 36, 42, 50, 54, 62 }, n = { 1, 1, 1, 2, 2 }, cd = { 0.62, 0.54, 0.5, 0.5, 0.44 }, r = { 4, 4.3, 4.6, 4.6, 5 },
		text = { "Bowls zombies over, and fetches coins and toolboxes for you", "Bites faster", "Bites harder", "A second dog", "Both bite faster and harder" },
		evo = {
			{ name = "Very big dog", text = "As big as a car. Zombies fly when it lands", dmg = 200, n = 1, cd = 0.5, r = 9 },
			{ name = "The whole litter", text = "Seven puppies that never get tired", dmg = 52, n = 7, cd = 0.45, r = 3.6 },
		},
	},
	hose = {
		name = "Garden hose", weight = 1, at = 4,
		dmg = { 8, 10, 12, 13, 16 }, n = { 1, 1, 1, 2, 2 }, cd = { 0.3, 0.3, 0.28, 0.28, 0.26 }, r = { 14, 15.5, 17, 17, 19 },
		text = { "Pushes a whole line of zombies back. Wet zombies are slow", "Stronger, and reaches further", "Stronger, and reaches further", "A second hose, the other way", "Stronger, and reaches further" },
		evo = {
			{ name = "Fire hydrant", text = "Six jets that turn around you", dmg = 24, n = 6, cd = 0.28, r = 18 },
			{ name = "Pressure washer", text = "One jet that reaches across the whole street", dmg = 62, n = 1, cd = 0.22, r = 44 },
		},
	},
	tramp = {
		name = "Trampoline", weight = 1, at = 8,
		dmg = { 18, 21, 24, 27, 31 }, n = { 1, 1, 2, 2, 3 }, cd = { 5, 4.6, 4.8, 4.5, 4.4 }, r = { 4.5, 5, 5, 5.5, 5.5 },
		text = { "Zombies step on it, fly up, and land on their friends", "Harder landings", "A second trampoline", "Harder landings", "A third trampoline" },
		evo = {
			{ name = "Bouncy castle", text = "Enormous. Every landing shakes the street", dmg = 55, n = 1, cd = 4.6, r = 9 },
			{ name = "Popcorn", text = "Five of them, and every zombie bounces three times", dmg = 38, n = 5, cd = 4.4, r = 5 },
		},
	},
	kite = {
		name = "Storm kite", weight = 1, at = 12,
		dmg = { 38, 41, 45, 49, 54 }, n = { 1, 1, 1, 1, 2 }, cd = { 1.5, 1.4, 1.3, 1.2, 1.2 }, jump = { 4, 5, 6, 7, 7 },
		text = { "Lightning jumps from zombie to zombie", "One more jump", "One more jump, more damage", "One more jump, more damage", "A second kite" },
		evo = {
			{ name = "Thunderstorm", text = "One bolt runs through sixteen zombies", dmg = 95, n = 1, cd = 0.8, jump = 16 },
			{ name = "Kite festival", text = "Six kites, all over the sky", dmg = 62, n = 6, cd = 1.2, jump = 5 },
		},
	},
	vacuum = {
		name = "Vacuum cleaner", weight = 1, at = 17,
		dmg = { 6, 7, 9, 10, 12 }, n = { 1, 1, 1, 1, 2 }, cd = { 7, 6.6, 6.2, 5.8, 5.8 }, r = { 10, 11, 12, 13, 13 },
		text = { "Pulls zombies into a heap. Then the bag bursts", "Pulls from further away", "Pulls from further away", "Pulls from further away", "A second vacuum cleaner" },
		evo = {
			{ name = "Spring cleaning", text = "Pulls in half the street, with a very big burst", dmg = 25, n = 1, cd = 5, r = 23 },
			{ name = "Cleaning crew", text = "Four that drive around looking for zombies", dmg = 18, n = 4, cd = 5.6, r = 10 },
		},
	},
}
Data.WEAPON_ORDER = { "nail", "saw", "boom", "mine", "bowl", "bird", "rocket", "dog", "hose", "tramp", "kite", "vacuum" }
function Data.weaponOpen(k, level) -- level: the highest one this player may play
	local at = Data.WEAPONS[k].at
	return not at or level == nil or level >= at
end

Data.ITEMS = {
	coffee = { name = "Espresso", text = "Weapons reload 8% faster", stat = "haste", v = 0.08 },
	battery = { name = "Spare battery", text = "Effects last 12% longer", stat = "dur", v = 0.12 },
	fuel = { name = "Fuel can", text = "Areas are 9% bigger", stat = "area", v = 0.09 },
	powder = { name = "Gunpowder", text = "10% more damage", stat = "atk", v = 0.1 },
	shoes = { name = "Running shoes", text = "Move 6% faster", stat = "speed", v = 0.06 },
	vest = { name = "Padded vest", text = "Take 9% less damage", stat = "armor", v = 0.09 },
	kit = { name = "First aid kit", text = "Heal 0.6% of health every second", stat = "regen", v = 0.006 },
	clover = { name = "Lucky clover", text = "6% more chance of a double hit", stat = "crit", v = 0.06 },
}

-- Team-ups: two weapons that are both level 3 or higher help each other. Every weapon has two partners
Data.TEAM_AT = 3
Data.TEAMS = {
	{ k = "poppers", a = "nail", b = "rocket", name = "Party poppers", text = "Every firework bursts into nails" },
	{ k = "fetch", a = "rocket", b = "dog", name = "Fetch!", text = "Every third bite sets off a firework" },
	{ k = "friends", a = "dog", b = "bird", name = "Best friends", text = "Dogs and birds bite and peck a third faster" },
	{ k = "disco", a = "bird", b = "boom", name = "Disco pigeons", text = "Whoever they land on starts to dance" },
	{ k = "beat", a = "boom", b = "nail", name = "On the beat", text = "Nails do much more damage to dancers" },
	{ k = "salad", a = "saw", b = "mine", name = "Fruit salad", text = "Mowers drop banana skins as they drive" },
	{ k = "lane", a = "mine", b = "bowl", name = "Slippery lane", text = "Bowling balls leave banana skins behind" },
	{ k = "back", a = "bowl", b = "saw", name = "Second go", text = "Bowling balls turn round and roll back" },
	{ k = "wires", a = "hose", b = "kite", name = "Wet wires", text = "Lightning hits wet zombies twice as hard" },
	{ k = "static", a = "kite", b = "vacuum", name = "Static", text = "Vacuum cleaners give off lightning" },
	{ k = "blow", a = "vacuum", b = "tramp", name = "Blow out", text = "The bursting bag throws everyone up in the air" },
	{ k = "park", a = "tramp", b = "hose", name = "Water park", text = "Every landing is a big wet splash" },
}
function Data.teams(inv) -- the ones you have right now
	local out = {}
	for _, T in Data.TEAMS do
		if (inv[T.a] or 0) >= Data.TEAM_AT and (inv[T.b] or 0) >= Data.TEAM_AT then
			out[T.k] = T
		end
	end
	return out
end
function Data.teamHint(inv, o) -- what taking this weapon would lead to: words, and whether it happens right away
	if o.type ~= "weapon" then
		return nil
	end
	local best
	for _, T in Data.TEAMS do
		local other = T.a == o.k and T.b or T.b == o.k and T.a
		if other and inv[other] and not ((inv[o.k] or 0) >= Data.TEAM_AT and inv[other] >= Data.TEAM_AT) then
			if o.to >= Data.TEAM_AT and inv[other] >= Data.TEAM_AT then
				return `Team-up: {T.name}! {T.text}`, true
			end
			best = best or `Teams up with {Data.WEAPONS[other].name} when both are level {Data.TEAM_AT}`
		end
	end
	return best, false
end
-- Special moves: one button, and you choose which one you bring. `at` is the level that opens it
Data.MOVES = {
	kick = { at = 1, cd = 11, name = "Big kick", short = "Kick", icon = "wellies", text = "Kicks everyone around you away" },
	dash = { at = 3, cd = 7, name = "Skateboard", short = "Skate", icon = "board", text = "Shoot forward through the crowd. Nothing can hurt you on the way" },
	gnome = { at = 6, cd = 15, name = "Singing gnome", short = "Gnome", icon = "gnome", text = "Zombies run to its song. Then it goes off" },
	soda = { at = 9, cd = 14, name = "Shaken soda", short = "Soda", icon = "soda", text = "Freezes everyone near you. Frozen zombies take triple damage" },
	pots = { at = 13, cd = 13, name = "Flower pots", short = "Pots", icon = "pot", text = "The neighbours drop flower pots on the crowd" },
	brolly = { at = 24, cd = 14, name = "Big umbrella", short = "Umbrella", icon = "brolly", text = "Nothing can hurt you for 3 seconds, and whatever they throw flies back" },
	cheese = { at = 38, cd = 13, name = "Cheese wheel", short = "Cheese", icon = "cheese", text = "Rolls through the biggest crowd, and comes back" },
}
Data.MOVE_ORDER = { "kick", "dash", "gnome", "soda", "pots", "brolly", "cheese" }
-- Buddies follow you and help. You earn each one by playing; coins make them better, up to level 10.
-- need: what opens it. cd and dmg: at level 1 and at level 10
Data.BUDDIES = {
	duck = { name = "Duckling", need = { "level", 2 }, cd = { 11, 5 }, text = "Finds coins on the street" },
	cat = { name = "Alley cat", need = { "level", 7 }, cd = { 1.3, 0.8 }, dmg = { 16, 60 }, text = "Pounces on the nearest zombie" },
	hedgehog = { name = "Hedgehog", need = { "stamps", 6 }, cd = { 3.4, 2 }, dmg = { 16, 52 }, text = "Rolls up and bumps zombies away" },
	raccoon = { name = "Raccoon", need = { "favs", 15 }, cd = { 40, 22 }, text = "Brings a hot meal when you need one" },
	tortoise = { name = "Tortoise", need = { "night", 300 }, cd = { 24, 11 }, text = "Blocks a hit for you, again and again" },
}
Data.BUDDY_ORDER = { "duck", "cat", "hedgehog", "raccoon", "tortoise" }
Data.BUDDY_MAX = 10
function Data.buddy(k, stat, lv) -- a number between level 1 and level 10
	local a = Data.BUDDIES[k][stat]
	return a[1] + (a[2] - a[1]) * (lv - 1) / (Data.BUDDY_MAX - 1)
end
-- Hats: worn on your own character, and everybody sees them. Earned by playing
Data.HATS = {
	{ k = "cone", name = "Traffic cone", need = { "level", 3 } },
	{ k = "party", name = "Party hat", need = { "dailies", 1 } },
	{ k = "pan", name = "Frying pan", need = { "kills", 3000 } },
	{ k = "nightcap", name = "Nightcap", need = { "night", 180 } },
	{ k = "lamp", name = "Lampshade", need = { "favs", 10 } },
	{ k = "propeller", name = "Propeller cap", need = { "level", 15 } },
	{ k = "bananas", name = "Banana crown", need = { "stamps", 12 } },
	{ k = "fish", name = "Goldfish bowl", need = { "dailies", 7 } },
	{ k = "crown", name = "Street crown", need = { "level", 30 } },
	{ k = "detective", name = "Detective hat", need = { "trench", 60 } },
	{ k = "phones", name = "Headphones", need = { "dj", 1 } },
	{ k = "mayor", name = "Golden hat", need = { "mayor", 1 } },
	{ k = "stars", name = "Encore stars", need = { "encores", 1 } },
	{ k = "disco", name = "Mirror ball", need = { "encores", 5 } },
	{ k = "cake", name = "Layer cake", need = { "weeks", 3 } },
	{ k = "trophy", name = "Big trophy", need = { "masters", 12 } },
	-- The last step of each season, free for everybody: see Season.luau
	{ k = "snowman", name = "Little snowman", need = { "season", 1, "snowman", "Snow day" } },
	{ k = "icecream", name = "Dropped ice cream", need = { "season", 1, "icecream", "Sweet shop" } },
	{ k = "flowerpot", name = "Flower pot", need = { "season", 1, "flowerpot", "Garden party" } },
	{ k = "lights", name = "Crown of lights", need = { "season", 1, "lights", "Night lights" } },
	{ k = "sandcastle", name = "Sandcastle", need = { "season", 1, "sandcastle", "Beach street" } },
	{ k = "toadstool", name = "Toadstool", need = { "season", 1, "toadstool", "Golden leaves" } },
}
-- Street favours: small jobs in the middle of a run. Each one pays a toolbox
Data.FAVOURS = {
	parcels = { name = "Lost parcels", text = "Pick up the parcels", secs = 24, need = 5 },
	lamp = { name = "Broken lamp", text = "Stand in the yellow circle", secs = 24, need = 4 },
	clear = { name = "Make some room", text = "Clear zombies, quick", secs = 14 },
	thief = { name = "Stop the thief", text = "Catch the runner with the light", secs = 22, need = 1 },
}
Data.FAVOUR_ORDER = { "parcels", "lamp", "clear", "thief" }
-- The album: who, how many for each of the three stamps
Data.ALBUM = {
	{ "walker", "Walker" }, { "runner", "Runner" }, { "spitter", "Spitter" }, { "brute", "Brute" }, { "bomber", "Bomber" }, { "lid", "Bin man" }, { "mole", "Mole" }, { "coach", "Coach" }, { "trench", "Trench coat" }, { "nurse", "Nurse" },
	{ "gran", "Grumpy gran" }, { "cook", "Cook" }, { "frog", "Frog suit" }, { "sheet", "Bedsheet" },
	{ "courier", "Courier" }, { "trolley", "Trolley racer" }, { "paster", "Poster man" }, { "washer", "Washing line" }, { "ladder", "Window cleaner" }, { "hush", "Librarian" },
	{ "mutt", "Mutt" }, { "gobbler", "Bin Gobbler" }, { "heap", "Compost Heap" }, { "angler", "Angler" }, { "floaty", "Floaty" }, { "lamppost", "Lamp Post" },
	{ "foreman", "Foreman" }, { "tyreking", "Tyre King" }, { "frost", "Mister Frost" }, { "ringmaster", "Ringmaster" }, { "captain", "Capt. Soggy" }, { "queen", "Honeywax" }, { "professor", "Prof. Sparks" }, { "dj", "DJ Moan" }, { "gong", "Grandpa Gong" }, { "purl", "Auntie Purl" }, { "suds", "Duchess Suds" }, { "mayor", "Mayor Mould" },
	{ "oak", "Old Crookwood" }, { "slobber", "Old Slobber" },
}
Data.FOES = {
	walker = { hp = 10, sp = 8, dmg = 6, r = 1.5, xp = 1 },
	runner = { hp = 9, sp = 13.5, dmg = 5, r = 1.4, xp = 1 },
	brute = { hp = 80, sp = 6.4, dmg = 13, r = 2.7, xp = 6, heavy = true },
	spitter = { hp = 22, sp = 7.5, dmg = 8, r = 1.6, xp = 3 },
	bomber = { hp = 14, sp = 13, dmg = 18, r = 1.6, xp = 2 },
	-- Each of these needs its own answer. lid: go around it, or kick it. mole: keep moving. coach: get it first
	lid = { hp = 20, sp = 7.4, dmg = 8, r = 1.8, xp = 4 },
	mole = { hp = 20, sp = 10, dmg = 9, r = 1.6, xp = 4 },
	coach = { hp = 34, sp = 8.5, dmg = 6, r = 1.6, xp = 6 },
	-- Only on the night shift (level 21 and up). trench: two zombies in one coat, so be ready for the second fight. nurse: patches the others up
	trench = { hp = 30, sp = 7.6, dmg = 9, r = 1.8, xp = 3 },
	nurse = { hp = 34, sp = 8.5, dmg = 5, r = 1.6, xp = 6 },
	-- gran: finish her off quickly, half hurt she runs. cook: keep moving, the pie lands where you stand. frog: step out of the circle. sheet: wait until it is solid
	gran = { hp = 26, sp = 5, dmg = 11, r = 1.6, xp = 3 },
	cook = { hp = 32, sp = 7, dmg = 10, r = 1.9, xp = 5 },
	frog = { hp = 20, sp = 7, dmg = 9, r = 1.6, xp = 3 },
	sheet = { hp = 15, sp = 9, dmg = 7, r = 1.6, xp = 3 },
	-- Levels 27 to 57, see Data.DEBUTS. courier: run to the ticking box and stamp on it. trolley: let him crash, then hit him. paster: walk around the glue
	courier = { hp = 30, sp = 9.5, dmg = 6, r = 1.6, xp = 5 },
	trolley = { hp = 44, sp = 7.5, dmg = 11, r = 1.9, xp = 5 },
	paster = { hp = 34, sp = 8, dmg = 6, r = 1.6, xp = 5 },
	-- washer: two of them with a line between, so never go through the middle. ladder: step aside when he is beaten. hush: stand still when she says so
	washer = { hp = 26, sp = 9, dmg = 8, r = 1.5, xp = 3 },
	ladder = { hp = 40, sp = 7.2, dmg = 12, r = 1.7, xp = 5 },
	hush = { hp = 46, sp = 7.5, dmg = 11, r = 1.6, xp = 6 },
	-- Levels 11 to 44, see Data.DEBUTS. mutt: comes in threes, so step off the line and hit the one that missed. gobbler: hit it while the lid is open. heap: three small ones come out
	mutt = { hp = 13, sp = 15, dmg = 9, r = 1.5, xp = 1 },
	gobbler = { hp = 36, sp = 7, dmg = 14, r = 1.8, xp = 5 },
	heap = { hp = 85, sp = 5.2, dmg = 12, r = 2.5, xp = 4, heavy = true },
	-- angler: step off the line, then he is busy with his reel. floaty: half hurt it falls out of the air. lamppost: put the light out first
	angler = { hp = 36, sp = 8, dmg = 8, r = 1.9, xp = 5 },
	floaty = { hp = 26, sp = 7.5, dmg = 9, r = 1.6, xp = 4 },
	lamppost = { hp = 75, sp = 5, dmg = 11, r = 1.8, xp = 6 },
	foreman = { hp = 3200, sp = 10, dmg = 18, r = 4, xp = 0, heavy = true, boss = "The Foreman", moves = { "charge", "girders" } },
	tyreking = { hp = 6500, sp = 9.5, dmg = 20, r = 4.4, xp = 0, heavy = true, boss = "Tyre King", moves = { "tyres", "burst", "charge" } },
	frost = { hp = 8000, sp = 9, dmg = 20, r = 4.4, xp = 0, heavy = true, boss = "Mister Frost", moves = { "snowballs", "spikes", "charge" } },
	ringmaster = { hp = 10000, sp = 10, dmg = 20, r = 3.8, xp = 0, heavy = true, boss = "The Ringmaster", moves = { "juggle", "vanish", "hat" } },
	dj = { hp = 12000, sp = 9, dmg = 20, r = 4.2, xp = 0, heavy = true, boss = "DJ Moan", moves = { "scratch", "floor", "crowd" } },
	captain = { hp = 10000, sp = 8.5, dmg = 12.5, r = 4.2, xp = 0, heavy = true, boss = "Captain Soggy", moves = { "anchor", "cannons", "tide" } },
	queen = { hp = 10000, sp = 10, dmg = 15, r = 3.8, xp = 0, heavy = true, boss = "Madame Honeywax", moves = { "swarm", "comb", "charge" } },
	professor = { hp = 11000, sp = 8, dmg = 11, r = 3.8, xp = 0, heavy = true, boss = "Professor Sparks", moves = { "zap", "arms", "vanish" } },
	gong = { hp = 12000, sp = 7.5, dmg = 24, r = 4.2, xp = 0, heavy = true, boss = "Grandpa Gong", moves = { "hands", "chime", "gong" } },
	purl = { hp = 12000, sp = 8, dmg = 24, r = 4.2, xp = 0, heavy = true, boss = "Auntie Purl", moves = { "yarn", "stitch", "cage" } },
	suds = { hp = 12000, sp = 8.5, dmg = 24, r = 4.4, xp = 0, heavy = true, boss = "Duchess Suds", moves = { "bubbles", "spin", "socks" } },
	mayor = { hp = 14000, sp = 8.5, dmg = 20, r = 4.8, xp = 0, heavy = true, boss = "Mayor Mould", moves = { "decree", "stamps", "medals", "crowd" } },
	-- Early in All night, and in the later encores (Data.ENCORE_BOSS). oak: kick the acorns back, stamp on the saplings. slobber: step out of the line, then hit it while its tongue is stuck
	oak = { hp = 9000, sp = 7.5, dmg = 20, r = 4.4, xp = 0, heavy = true, boss = "Old Crookwood", moves = { "roots", "acorns", "saplings" } },
	slobber = { hp = 9500, sp = 9, dmg = 23, r = 4.6, xp = 0, heavy = true, boss = "Old Slobber", moves = { "tongue", "flop", "spew" } },
}

-- goal: survive (seconds) | kills | hunt (elites) | boss
-- rest: seconds before the next bump can hurt you (0.35 when it is not there). calm, grow: see Data.HARD and Data.hpScale
-- mix: how often each zombie turns up. alive: how many can be on the street at once
Data.LEVELS = {
	{ goal = "survive", need = 60, alive = 42, hp = 1, dmg = 0.15, rest = 2.4, calm = 6, grow = 0.8, mix = { walker = 1 } },
	{ goal = "kills", need = 190, alive = 40, hp = 0.95, dmg = 0.3, rest = 2.2, calm = 6, grow = 0.7, mix = { walker = 4, runner = 1 } },
	{ goal = "survive", need = 80, alive = 38, hp = 1.05, dmg = 0.5, rest = 1.6, calm = 6, grow = 0.7, mix = { walker = 3, runner = 2 } },
	{ goal = "hunt", need = 3, alive = 40, hp = 1.1, dmg = 0.7, rest = 1.2, calm = 6, grow = 0.75, mix = { walker = 4, runner = 1, spitter = 0.4 } },
	{ goal = "boss", boss = "foreman", at = 45, bossHp = 3200, alive = 40, hp = 1.15, dmg = 0.62, rest = 1.1, calm = 5, grow = 0.8, mix = { walker = 3, runner = 1.5 } },
	{ goal = "kills", need = 420, alive = 48, hp = 1.25, dmg = 1.1, mix = { walker = 4, runner = 2, bomber = 0.6 } },
	{ goal = "survive", need = 100, alive = 49, hp = 1.35, dmg = 1, rest = 0.5, calm = 6, grow = 0.7, mix = { walker = 5, runner = 2, spitter = 0.6, brute = 0.4, lid = 0.4 } },
	{ goal = "hunt", need = 5, alive = 54, hp = 1.45, dmg = 1.2, mix = { walker = 4, runner = 3, bomber = 0.6, lid = 0.4, gran = 0.5 } },
	{ goal = "kills", need = 560, alive = 60, hp = 1.55, dmg = 1.25, mix = { walker = 5, runner = 3, spitter = 0.4, brute = 0.4, mole = 0.5 } },
	{ goal = "boss", boss = "tyreking", at = 60, bossHp = 6500, alive = 56, hp = 1.65, dmg = 1.3, mix = { walker = 4, runner = 2, bomber = 0.5, gran = 0.4 } },
	{ goal = "survive", need = 110, alive = 62, hp = 1.85, dmg = 1.4, mix = { walker = 4, runner = 3, brute = 0.4, mole = 0.7 } },
	{ goal = "kills", need = 640, alive = 66, hp = 2, dmg = 1.45, mix = { walker = 4, runner = 4, bomber = 0.7, coach = 0.15 } },
	{ goal = "hunt", need = 6, alive = 66, hp = 2.15, dmg = 1.5, mix = { walker = 5, runner = 2, cook = 0.4, lid = 0.25, coach = 0.08 } },
	{ goal = "survive", need = 125, alive = 70, hp = 2.3, dmg = 1.6, mix = { runner = 5, walker = 3, bomber = 0.7, mole = 0.7 } },
	{ goal = "boss", boss = "frost", at = 60, bossHp = 7000, alive = 60, hp = 2.5, dmg = 1.7, mix = { walker = 4, runner = 2, brute = 0.5, cook = 0.25 } },
	{ goal = "kills", need = 720, alive = 70, hp = 2.6, dmg = 1.65, mix = { walker = 5, runner = 3, frog = 0.8, brute = 0.5, coach = 0.15 } },
	{ goal = "hunt", need = 7, alive = 76, hp = 2.9, dmg = 1.85, mix = { walker = 4, runner = 4, bomber = 0.8, mole = 0.4, lid = 0.25 } },
	{ goal = "survive", need = 140, alive = 80, hp = 3.1, dmg = 1.95, mix = { walker = 5, runner = 4, sheet = 0.8, brute = 0.35, lid = 0.12 } },
	{ goal = "kills", need = 900, alive = 84, hp = 3.3, dmg = 2.05, mix = { runner = 5, walker = 4, bomber = 0.8, brute = 0.5, mole = 0.6, coach = 0.12 } },
	{ goal = "boss", boss = "ringmaster", at = 75, bossHp = 10000, alive = 56, hp = 3.1, dmg = 2, mix = { walker = 4, runner = 3, spitter = 0.6, brute = 0.6, bomber = 0.6 } },
}
-- Levels 21 to 40: the same four streets again at night-shift strength, with tougher crowds
for i = 1, 20 do
	local B = Data.LEVELS[i]
	local L = table.clone(B)
	L.rest, L.calm, L.grow = nil, nil, nil
	L.hard, L.hp, L.dmg, L.alive = true, 3.2 + i * 0.22, 2 + i * 0.1, math.min(84, B.alive + (B.goal == "boss" and 10 or 26))
	L.mix = table.clone(Data.LEVELS[math.max(i, 7)].mix)
	L.mix.brute = (L.mix.brute or 0) + (B.goal == "boss" and 0 or 0.25)
	if B.goal == "boss" then
		L.bossHp = 5500 + i * 1075
	end
	L.mix.trench = i % 2 == 1 and 0.6 or 0.3 -- somebody new on the night shift
	if i >= 3 and i % 5 ~= 0 then
		L.mix.nurse = i % 2 == 0 and 0.2 or 0.1
	end
	L.boss = B.boss and ({ "captain", "queen", "professor", "dj" })[i // 5]
	Data.LEVELS[20 + i] = L
end
-- Levels 41 to 60: overtime. Everybody turns up, three new bosses come, and the mayor waits at the end
Data.DUOS = { { "foreman", "tyreking" }, { "frost", "ringmaster" }, { "captain", "queen" }, { "oak", "slobber" } } -- they come back in pairs, late in All night
for i = 1, 20 do
	local B = Data.LEVELS[20 + i]
	local L = table.clone(B)
	L.late, L.hp, L.dmg, L.alive = true, 7 + i * 0.27, 3.8 + i * 0.1, 80
	L.mix = table.clone(B.mix)
	for k, o in { gran = 0, cook = 1, frog = 2, sheet = 3 } do -- two of the four on every level
		if (i + o) % 4 < 2 then
			L.mix[k] = k == "cook" and 0.35 or 0.7
		end
	end
	if B.goal == "boss" then
		L.alive = 70
		L.boss = ({ "gong", "purl", "suds", "mayor" })[i // 5]
		L.bossHp = (20000 + i * 1200) * (L.boss == "mayor" and 1 or 1.8) -- on their own, so they last a little longer
	elseif B.goal == "survive" then
		L.need = math.min(150, B.need + 25)
	end
	Data.LEVELS[40 + i] = L
end
-- Somebody new every few levels. Each one comes often on the first level, so you learn the trick, and turns up now and then later
Data.DEBUTS = { { 27, "courier", 0.4 }, { 32, "trolley", 0.5 }, { 42, "paster", 0.4 }, { 47, "washer", 0.35 }, { 52, "ladder", 0.55 }, { 57, "hush", 0.3 },
	{ 11, "mutt", 0.35 }, { 14, "gobbler", 0.45 }, { 24, "heap", 0.5 }, { 33, "angler", 0.4 }, { 37, "floaty", 0.45 }, { 44, "lamppost", 0.3 } }
for _, q in Data.DEBUTS do
	for lv = q[1], 60 do
		if Data.LEVELS[lv].goal ~= "boss" and (lv == q[1] or (lv + q[1]) % 3 ~= 1) then
			Data.LEVELS[lv].mix[q[2]] = q[3] * (lv == q[1] and 1 or 0.55)
		end
	end
end
-- Every level has its own job. s: survive, k: clear zombies, h: hunt elites, l: light the lanterns, p: push the van, g: guard the stand, b: boss
local JOBS = "sklhbkghpbskhgbphlkb" .. "klsgbhpksbghlkbsphgb" .. "pgklbshgpblkshbgplkb"
local NAMES = {
	"Wake-up call", "Rush for bread", "Lights on", "Big and ugly", "Hard hats only", "Small fry", "Lemonade stand", "Grumpy grans", "Push the van", "Tyre trouble",
	"Snowed in", "Black ice", "Pie fight", "Hot lemonade", "Cold shoulder", "Engine trouble", "Heavyweights", "Fairy lights", "Short fuses", "Last ticket",
	"Night shift", "The lighthouse", "High tide", "Fish and lemonade", "Abandon ship", "Spring hunt", "Flat battery", "Flower power", "Picnic crashers", "The beehive",
	"Break time", "Overtime pay", "Power cut", "Loose screws", "Blown fuse", "Rush hour", "Tow truck", "Big spenders", "Happy hour", "Last song",
	"The long way home", "Lemon aid", "Full house", "Sunset lights", "Against the clock", "White night", "Giant steps", "Cold drinks", "Winter tyres", "A stitch in time",
	"Harbour lights", "Man overboard", "Storm warning", "Big fish", "Wash day", "Town fair", "Motorcade", "Bright ideas", "Everybody out", "The last vote",
}
local RULES = { [6] = "tiny", [12] = "ice", [16] = "disco", [17] = "big", [19] = "fuses", [21] = "pay", [23] = "vans", [28] = "tiny", [29] = "disco", [32] = "giant", [34] = "fuses", [36] = "rush", [38] = "pay", [41] = "vans", [43] = "tiny", [46] = "ice", [47] = "giant", [52] = "ice", [53] = "vans", [54] = "giant", [57] = "disco", [59] = "rush" }
local GOALS = { s = "survive", k = "kills", h = "hunt", l = "light", p = "push", g = "guard", b = "boss" }
Data.STAND_HP = 390 -- how many bites the lemonade stand can take
Data.LATE = 1.2
Data.PUSH = 150 -- how far the van has to go
for lv, L in ipairs(Data.LEVELS) do
	L.name, L.twist = NAMES[lv], RULES[lv]
	L.goal = GOALS[JOBS:sub(lv, lv)]
	if L.goal == "survive" then
		L.need = lv == 1 and 60 or math.min(125, 68 + lv * 2)
	elseif L.goal == "kills" then
		L.need = math.floor((lv <= 20 and 106 + lv * 42 or 620 + lv * 5) * (L.twist == "tiny" and 1.7 or 1.25) / 10) * 10
	elseif L.goal == "hunt" then
		L.need = lv < 8 and 3 or lv < 13 and 5 or lv < 40 and 6 or 7
	elseif L.goal == "light" then
		L.need = lv < 20 and 3 or 4
	elseif L.goal == "push" then
		L.need = Data.PUSH
	elseif L.goal == "guard" then
		L.need = math.min(80, 60 + lv)
	end
	if L.goal == "hunt" and lv > 20 then
		L.alive = math.floor(L.alive * 0.88)
	end
	if L.goal == "light" or L.goal == "push" or L.goal == "guard" then -- you cannot run wherever you like, so the crowd is thinner
		L.alive = math.floor(L.alive * (L.goal == "guard" and 0.92 or 0.8))
		L.hp *= lv > 20 and 0.95 or 1
	end
	L.dmg *= lv > 20 and 0.88 or 1 -- elites and movers have learnt a lot; this makes up for it
	if lv > 30 then -- and by now you have the strongest talents
		local more = math.min(1, (lv - 30) / 6)
		L.tough = 1 + 0.15 * more -- not part of `hp`, because moves and talents grow with that
		L.dmg *= 1 + 0.1 * more
		L.alive = L.twist == "rush" and math.floor(L.alive * 0.88) or L.alive -- fast ones are worse than many
		L.bossHp = L.bossHp and L.bossHp * (1 + 0.4 * more)
	end
	L.grow = L.grow or 1 + math.max(0, lv - 10) / 50 * Data.LATE -- strong gear makes the bags count for more, and the crowd keeps up
	if lv > 45 then
		L.dmg *= 1 + 0.4 * math.min(1, (lv - 45) / 6)
	end
	if lv >= 8 and lv <= 24 then
		L.alive, L.grow = math.min(100, math.floor(L.alive * (lv > 10 and 1.3 or 1.15))), L.grow * (lv > 10 and 1.5 or 1.2)
	elseif lv > 30 and L.goal == "hunt" then
		L.alive = math.floor(L.alive * 0.9)
	end
	if L.goal == "boss" and lv > 5 then
		L.alive, L.dmg, L.grow = math.min(100, math.floor(L.alive * 1.3)), L.dmg * 1.25, L.grow * 1.8
	end
	L.bossHp = L.bossHp and L.bossHp * (lv <= 5 and 3.5 or lv <= 10 and 7 or 13)
end
function Data.twist(k)
	for _, T in Data.TWISTS do
		if T.k == k then
			return T
		end
	end
	return nil
end
-- What makes an elite special. Each one has a name you can see, and one trick
Data.TRAITS = {
	stomp = { name = "Stomper", color = "ff8a1f", text = "Stompers jump on the spot. Get out of the circle" },
	split = { name = "Splitter", color = "9be05a", text = "A splitter falls apart into four small ones" },
	bubble = { name = "Bubble", color = "4bd5f0", text = "Pop the bubble first. It comes back after a while" },
	caller = { name = "Loudmouth", color = "ff5fb0", text = "The loudmouth keeps calling friends. Get that one first" },
	dash = { name = "Bull", color = "e8432f", text = "The bull lowers his head, then he charges. Step aside" },
}
Data.TRAIT_ORDER = { "stomp", "split", "bubble", "caller", "dash" }
Data.CAN_LEAD = { walker = true, runner = true, brute = true, lid = true, gran = true, cook = true, frog = true } -- who can be an elite
-- Who walks where: the plain zombies dress for the street. One list per look, in the same order as LOOKS
Data.CLOTHES = {
	walker = { { "walker", "walker3", "walker2" }, { "walker2", "walker2", "walker" }, { "walker4", "walker4", "walker" }, { "walker", "walker2", "walker4" }, { "walker", "walker2" }, { "walker2", "walker3", "walker" }, { "walker3", "walker", "walker2" }, { "walker", "walker3" }, { "walker", "walker4", "walker3" } },
	runner = { { "runner", "runner3" }, { "runner", "runner2" }, { "runner3", "runner" }, { "runner2", "runner" }, { "runner2", "runner3" }, { "runner", "runner3" }, { "runner", "runner2" }, { "runner3", "runner2" }, { "runner", "runner2", "runner3" } },
}
-- All night: no end, a twist every minute, a boss every second one. It opens at level 5 and is played as "level 0"
Data.NIGHT_FROM = 5
Data.LEVELS[0] = { goal = "night", alive = 34, hp = 1.15, dmg = 0.95, mix = { walker = 4, runner = 1.5 } }
Data.NIGHT_MIX = { { 1, "bomber", 0.5 }, { 2, "spitter", 0.4 }, { 2, "lid", 0.4 }, { 3, "brute", 0.5 }, { 4, "mole", 0.6 }, { 5, "coach", 0.15 }, { 6, "trench", 0.5 }, { 7, "nurse", 0.12 }, { 3, "gran", 0.4 }, { 4, "cook", 0.2 }, { 5, "frog", 0.5 }, { 6, "sheet", 0.4 }, { 8, "courier", 0.25 }, { 9, "trolley", 0.3 }, { 10, "paster", 0.25 }, { 11, "washer", 0.2 }, { 12, "ladder", 0.35 }, { 13, "hush", 0.15 }, { 4, "mutt", 0.2 }, { 5, "gobbler", 0.3 }, { 7, "heap", 0.3 }, { 9, "angler", 0.25 }, { 10, "floaty", 0.3 }, { 12, "lamppost", 0.15 } } -- after how many minutes, who, how many
Data.NIGHT_BOSSES = { "foreman", "oak", "tyreking", "slobber", "frost", "ringmaster", "captain", "queen", "professor", "dj", "mayor", "gong", "purl", "suds" }
Data.TWISTS = {
	{ k = "pay", name = "Pay day", text = "zombies drop far more coins" },
	{ k = "rush", name = "Rush hour", text = "they run faster, but groceries come sooner" },
	{ k = "fuses", name = "Short fuses", text = "bombers everywhere. Let them blow each other up" },
	{ k = "big", name = "Big ones", text = "elites keep coming, and so do toolboxes" },
	{ k = "vans", name = "Van parade", text = "stay off the yellow lines and enjoy the show" },
	{ k = "ice", name = "Slippery street", text = "everything you hit slides twice as far" },
	{ k = "disco", name = "Street party", text = "the zombies cannot help dancing" },
	{ k = "tiny", name = "Small fry", text = "tiny zombies, and far too many of them" },
	{ k = "giant", name = "Giants", text = "fewer zombies, but every one is huge" },
}
-- The daily challenge: a street and two twists, the same for everyone in the world until midnight UTC. Played as "level -1"
Data.DAILY_FROM = 3
Data.DAILY_SECS = 100
Data.LEVELS[-1] = { goal = "daily" }
function Data.daily(day) -- first twist, second twist, and a level whose street it borrows
	local n = #Data.TWISTS
	local a = day % n
	local b = (a + 1 + day // n % (n - 1)) % n
	return Data.TWISTS[a + 1], Data.TWISTS[b + 1], day % #Data.STREETS * 5 + 1
end
function Data.clock(s)
	return string.format("%d:%02d", s // 60, s % 60)
end
-- From the second encore on, somebody else waits at the end of these levels
Data.ENCORE_BOSS = { [30] = "oak", [50] = "slobber" }
function Data.bossOf(lv, encore)
	return (encore or 0) >= 2 and Data.ENCORE_BOSS[lv] or Data.LEVELS[lv].boss
end
function Data.goalText(lv, encore)
	local L = Data.LEVELS[lv]
	if L.text then -- the giant boss
		return L.text
	elseif L.goal == "survive" then
		return `Survive for {L.need} seconds`
	elseif L.goal == "kills" then
		return `Clear {L.need} zombies`
	elseif L.goal == "hunt" then
		return `Find and beat {L.need} elites`
	elseif L.goal == "light" then
		return `Light {L.need} lanterns`
	elseif L.goal == "push" then
		return "Get the ice cream van moving"
	elseif L.goal == "guard" then
		return `Guard the stand for {L.need} seconds`
	end
	if L.goal == "daily" then
		return `Survive for {Data.DAILY_SECS} seconds`
	end
	if L.goal == "night" then
		return "Hold out as long as you can"
	end
	return `Beat {Data.FOES[Data.bossOf(lv, encore)].boss}` .. (L.duo and ` and {Data.FOES[L.duo].boss}` or "")
end
-- What comes next: { level, kind, name } of the first level from this one on with somebody or something new, or nil when
-- everything has been met. kind: "zombie", "boss", "move" or "buddy". Moves and buddies of this very level are already yours, so those are skipped
function Data.nextNew(level)
	if not Data.FIRST then -- who turns up where for the first time
		local met, first = {}, {}
		for lv, L in ipairs(Data.LEVELS) do
			for _, e in Data.ALBUM do -- in the order of the album, so it is always the same one
				local k = e[1]
				if not met[k] and (L.boss == k or L.goal ~= "boss" and (L.mix[k] or 0) > 0) then
					met[k] = true
					if not first[lv] or L.boss == k then
						first[lv] = { level = lv, kind = L.boss == k and "boss" or "zombie", name = L.boss == k and Data.FOES[k].boss or e[2] }
					end
				end
			end
		end
		Data.FIRST = first
	end
	for lv = math.max(2, level), #Data.LEVELS do
		if Data.FIRST[lv] then
			return table.clone(Data.FIRST[lv])
		end
		for _, k in lv > level and Data.MOVE_ORDER or {} do
			if Data.MOVES[k].at == lv then
				return { level = lv, kind = "move", name = Data.MOVES[k].name }
			end
		end
		for _, k in lv > level and Data.BUDDY_ORDER or {} do
			local B = Data.BUDDIES[k]
			if B.need[1] == "level" and B.need[2] == lv then
				return { level = lv, kind = "buddy", name = B.name }
			end
		end
	end
	return nil
end
function Data.pay(lv)
	return 40 + lv * 14
end

-- One look per five levels
Data.LOOKS = {
	{ name = "Sunset Avenue", clock = 15.8, road = "6d5a72", line = "ffe2a8", walk = "e0a584", lawn = "c9864f", leaf = "ff9a3d", ambient = "8c6f74", outdoor = "c49a94", haze = "ffc79a", bright = 2.6, tint = "fff0e0",
		tree = "tree", bench = "bench", pot = "planter", mark = "mark0", shops = { "shop0", "shop1", "shop1" } },
	{ name = "Palm Boardwalk", clock = 13.2, road = "4e93a0", line = "fff3cf", walk = "f1dcae", lawn = "e9b96c", leaf = "2fa58c", ambient = "8f9490", outdoor = "c4c8c0", haze = "c9ece4", bright = 2.7, tint = "fffaf0",
		tree = "palm", bench = "umbrella", pot = "planter", mark = "mark1", shops = { "shop2", "shop0", "shop1" } },
	{ name = "Whiteout Square", clock = 14.6, road = "7d83ad", line = "ffffff", walk = "e3e4f4", lawn = "e2e6f8", leaf = "dfe8ff", ambient = "8f90b4", outdoor = "b4b8dc", haze = "e2def4", bright = 2, tint = "f4f4ff",
		tree = "pine", bench = "snowman", pot = "planter", mark = "mark2", shops = { "shop5", "shop5", "shop1" }, bulbs = true },
	{ name = "Midnight Fair", clock = 14.4, road = "4a4078", line = "ff9fd0", walk = "957bc0", lawn = "5b55a0", leaf = "ff7fc0", ambient = "7d6cb4", outdoor = "9a86cf", haze = "7a4596", bright = 1.5, tint = "e6dcff",
		tree = "balloons", bench = "bench", pot = "stall", mark = "mark4", shops = { "shop3", "shop2", "shop3" }, bulbs = true, wheel = true },
	{ name = "Neon Row", clock = 14.4, road = "4a4c92", line = "4bf0e0", walk = "7a78c0", lawn = "3f8088", leaf = "ff5fb0", ambient = "6a6cb8", outdoor = "8088cc", haze = "2f4f96", bright = 1.7, tint = "eaf0ff",
		tree = "palm", bench = "bench", pot = "balloons", mark = "mark4", shops = { "shop2", "shop3", "shop0" }, bulbs = true },
	{ name = "Soggy Harbour", clock = 13.6, road = "5a7d8c", line = "fff3cf", walk = "c9a878", lawn = "4a9ab0", leaf = "5fbf8a", ambient = "7f939c", outdoor = "a9c0c8", haze = "a9d6de", bright = 2.3, tint = "eefaff",
		tree = "palm", bench = "umbrella", pot = "planter", mark = "mark1", shops = { "shop2", "shop0", "shop1" } },
	{ name = "Blossom Park", clock = 13.8, road = "9a8a80", line = "fff6e6", walk = "ecccc0", lawn = "7fb85a", leaf = "ff9fc8", ambient = "948c8c", outdoor = "c8bcbc", haze = "ffd9e6", bright = 2.6, tint = "fff6f8",
		tree = "tree", bench = "bench", pot = "planter", mark = "mark0", shops = { "shop1", "shop0", "shop2" } },
	{ name = "Thunder Works", clock = 15.2, road = "5c5f6e", line = "ffe23e", walk = "8f93a3", lawn = "75695e", leaf = "8fd0ff", ambient = "7c7f94", outdoor = "9a9fb8", haze = "8a90ac", bright = 1.8, tint = "eef2ff",
		tree = "pine", bench = "bench", pot = "planter", mark = "mark0", shops = { "shop3", "shop1", "shop0" }, bulbs = true },
	{ name = "City Hall", clock = 15.6, road = "80606a", line = "ffd76a", walk = "f0e2c8", lawn = "5a9a62", leaf = "e35d4a", ambient = "8f7874", outdoor = "c8a898", haze = "ffd29a", bright = 2.4, tint = "fff4e2",
		tree = "tree", bench = "bench", pot = "stall", mark = "mark4", shops = { "shop1", "shop3", "shop1" }, bulbs = true },
}
Data.STREETS = { 1, 2, 3, 4, 6, 7, 8, 5, 1, 3, 6, 9 } -- which look levels 1 to 5 have, 6 to 10, and so on
function Data.look(lv)
	return Data.LOOKS[Data.STREETS[math.clamp(math.ceil(lv / 5), 1, #Data.STREETS)]]
end

Data.THANKS = 1 -- how thankful the neighbours are for one zombie
function Data.xpFor(l)
	return math.floor(3 + l * 2.4 + l ^ 1.9 * 0.44 + 0.5)
end
-- How much tougher the crowd gets during a run: faster than a nail gun nobody improves, slower than one that gets its bags
function Data.hpScale(t, L) -- L: the level
	local m, H = t / 60, Data.HARD
	if L.goal == "night" then -- All night goes on for much longer
		return 1 + m * H.night + m * m * H.night2
	end
	return 1 + (m * H.grow + m * m * H.grow2) * (L.grow or 1)
end
function Data.moveScale(t) -- special moves and what the neighbours throw grow too, but not as fast
	local m = t / 60
	return 1 + m * 0.3 + m * m * 0.1 + m ^ 3 * 0.045
end
-- What makes a run hard. See Camp.luau
Data.HARD = {
	grow = 9, grow2 = 9, night = 1.5, night2 = 0.3, -- see hpScale
	calm = 4, boil = 2, top = 30, -- a zombie is patient for `calm` seconds, then it walks `boil` faster every second, up to `top`
	boss = 2.5, pause = 0.8, -- how much harder bosses hit than the numbers in Data.FOES, and how long they rest between two moves
	meal = 0.2, lunch = 0.3, -- how much a hot meal heals, and how often there is one in a crate
	worst = 0.45, -- the most of your health one hit can take
	bite = 3.2, -- how hard a bump hurts; what bosses do and what they throw is not in this
	stand = 10, -- the most health the lemonade stand can lose in a second
	bag = 0.35, soon = 0.3, -- every thing out of a bag also makes all your weapons this much stronger, the first six by `soon` more
	spot = 7, wait = 3, again = 2.5, forget = 5, -- staying within `spot` for `wait` seconds is standing still; then one every `again` seconds
	area = 28, around = 16, stay = 8, load = 6.5, loads = 7, -- staying in one part of the street (`area` wide to each side, `around` at the lemonade stand) for `stay` seconds: up to `loads` + 1 tyres at once, circles of `load`
	lead = 1.1, front = 0.45, -- how many seconds some zombies look ahead to cut you off, and how many of the new ones come from where you are going
	extra = 4, -- moving around in one part of the street may last so much longer than standing
	long = 11, dull = 1.5, gang = 40, -- after `long` seconds in one place new zombies are `dull` tougher for every second, at most `gang` times
	fall = 1.3, wide = 5.5, -- how long the circle warns you, and how big it is
	first = 0.08, more = 0.05, most = 0.34, one = 0.3, learn = 5, -- the share of your health a tyre takes. `one`: how much of that on level 1; all of it from level 1 + `learn` on
}

-- Things zombies walk around: x, z, radius. The street is built from the same list.
Data.CARS = {
	{ x = -15, z = 40, a = 0.12, c = "7d6aa8" }, { x = 15.5, z = -44, a = 3.05, c = "4e9bb8" }, { x = 48, z = 14.5, a = 1.5, c = "f3c14b" },
	{ x = -52, z = -14.5, a = 4.6, c = "e35d4a" }, { x = 84, z = -13, a = 1.75, c = "63ab86" }, { x = -14, z = -86, a = 0.05, c = "f4ede4" }, { x = -84, z = 13, a = 1.4, c = "4e9bb8" }, { x = 14, z = 88, a = 3.2, c = "e35d4a" },
}
Data.TREES = {
	{ -40, -78 }, { -78, -42 }, { -86, -78 }, { 42, -82 }, { 80, -40 }, { 88, -74 }, { -38, 88 }, { -80, 40 }, { -88, 72 }, { 40, 90 }, { 78, 42 }, { 90, 82 }, { -66, 94 }, { 66, -94 },
}
-- Four shops stand inside the street, one on each corner. Their fronts face the camera
Data.SHOPS = { { -54, -52 }, { 54, -52 }, { -54, 58 }, { 54, 58 } }
Data.BENCHES = { { -34, 42, 1.571 }, { 34, -68, -1.571 }, { -34, -76, 1.571 }, { 34, 80, -1.571 }, { 76, 34, 0 }, { -72, -33, 3.142 } }
Data.POTS = { { -58, 34 }, { 62, -33 }, { -94, 34 }, { 96, 34 }, { 34, 36 }, { -36, -34 } }
Data.LAMPS = { { -24, -24, 0 }, { 24, -24, 3.142 }, { -24, 24, 0 }, { 24, 24, 3.142 }, { -24, 78, 0 }, { 24, -80, 3.142 } }
Data.HYDRANTS = { { 23.5, 50 }, { -23.5, -58 } }
-- One plan for every look, in the same order. Not every plan uses everything. The road from north to south stays free, and so does the middle
-- shut: these arms of the crossing are walking streets, so no cars there. things: model, x, z, turn, colour
local COLORS = { "7d6aa8", "4e9bb8", "f3c14b", "e35d4a", "63ab86", "f4ede4", "4e9bb8", "e35d4a" }
local function cars(list)
	local out = {}
	for i, q in list do
		out[i] = { x = q[1], z = q[2], a = q[3], c = COLORS[i] }
	end
	return out
end
Data.MAPS = {
	{ cars = Data.CARS, trees = Data.TREES, shops = Data.SHOPS, benches = Data.BENCHES, pots = Data.POTS, things = {}, shut = {},
		surprise = "pipes" },
	{ cars = cars({ { -15, 44, 0.12 }, { 15.5, -46, 3.05 }, { 14, 88, 3.2 }, { -14, -86, 0.05 } }), -- the boardwalk
		trees = { { -36, -26 }, { -36, 26 }, { 36, -26 }, { 36, 26 }, { -62, -26 }, { -62, 26 }, { 62, 26 }, { -90, -26 }, { -90, 26 }, { 90, -26 }, { 90, 26 }, { 40, -92 }, { -36, 92 }, { 38, 92 } },
		shops = { { -58, -62 }, { 64, -62 }, { 64, 64 } },
		benches = { { -48, 8, 0 }, { -72, -8, 0 }, { 84, 8, 0 }, { -44, 58, 0 }, { -66, 70, 0 }, { -84, 52, 0 } }, pots = { { -50, -18 }, { 34, 16 }, { -78, 18 }, { 76, -18 }, { 34, -40 }, { -34, 44 } },
		things = { { "boat", 56, 0, 1.3 }, { "boat", -64, 90, 1.8 } }, shut = { e = true, w = true }, surprise = "wave" },
	{ cars = cars({ { -14, 78, 0.2 }, { 15, -80, 3.0 }, { 82, 12, 1.5 }, { -84, -12, 4.6 } }), -- a round square in the snow
		trees = { { -36, -36 }, { 36, 36 }, { -36, 36 }, { -92, -40 }, { 92, -40 }, { -92, 40 }, { 92, 42 }, { -36, -92 }, { 36, -94 }, { -34, 92 }, { 36, 92 }, { -92, 92 }, { 92, 92 }, { 94, -92 } },
		shops = { { -66, -62 }, { 66, -62 }, { -66, 68 }, { 66, 68 } },
		benches = { { -29, 14, 0 }, { 29, -14, 0 }, { 14, 34, 0 }, { -50, 28, 0 }, { 52, 28, 0 }, { -52, -30, 0 } }, pots = { { -58, 40 }, { 58, 42 }, { 44, 26 }, { -44, -26 } },
		things = { { "fountain", 34, -34, 0 } }, shut = {}, surprise = "snow" },
	{ cars = cars({ { -15, 50, 0.1 }, { 15.5, -58, 3.1 }, { -14, -90, 0 }, { 14, 90, 3.2 } }), -- the fair
		trees = { { -34, -36 }, { 34, 38 }, { -34, 38 }, { 34, -36 }, { -92, -36 }, { 92, -36 }, { -90, 36 }, { 92, 38 }, { -36, -90 }, { 38, 92 } },
		shops = { { -62, -66 }, { 62, -62 }, { -62, 66 } },
		benches = { { 74, -4, 0 }, { 60, 8, 0 }, { -84, 6, 0 }, { 34, 60, 1.571 }, { 90, 62, -1.571 }, { 62, 92, 0 } }, pots = { { 40, -20 }, { 56, -20 }, { 72, -20 }, { 40, 20 }, { 56, 20 }, { 72, 20 } },
		things = { { "carousel", -56, 0, 0 }, { "carousel", 62, 64, 1 } }, shut = { e = true, w = true }, surprise = "fireworks" },
	{ cars = cars({ { -15, 40, 0.12 }, { 15.5, -44, 3.05 }, { 48, 14.5, 1.5 }, { 84, -13, 1.75 }, { -14, -86, 0.05 }, { 14, 88, 3.2 }, { 74, 14, 1.6 }, { 14, 56, 3.1 } }), -- a row of shops on one side
		trees = { { -40, -26 }, { -40, 26 }, { -92, -26 }, { -92, 26 }, { 36, -34 }, { 36, 34 }, { 64, -34 }, { 64, 34 }, { 92, -34 }, { 92, 34 }, { -36, 90 }, { -36, -90 } },
		shops = { { -58, -56 }, { 62, -66 }, { -58, 2 }, { -58, 60 } },
		benches = { { 34, 60, 1.571 }, { 34, -60, -1.571 }, { 60, 56, 0 }, { 84, 56, 0 }, { -84, 0, 1.571 }, { -84, 60, 1.571 } }, pots = { { 50, 48 }, { 72, 70 }, { 50, 84 }, { 88, 84 }, { -86, -56 }, { 92, -60 } },
		things = {}, shut = { w = true }, surprise = "surge" },
	{ cars = cars({ { -15, 66, 0.1 }, { 15.5, -44, 3.05 }, { -52, -14.5, 4.6 }, { -14, -86, 0.05 }, { -84, 13, 1.4 } }), -- the quay
		trees = { { -36, -30 }, { -38, 92 }, { 38, 94 }, { -92, 36 }, { -92, -36 }, { 40, -92 }, { 94, 94 } },
		shops = { { -62, -62 }, { 68, -64 } },
		benches = { { 38, 10, 0 }, { 40, -12, 0 }, { 80, -8, 0 }, { -34, 60, 1.571 }, { 34, 80, -1.571 }, { -70, 34, 0 } }, pots = { { -58, 34 }, { 36, 26 }, { 92, -32 }, { -36, -86 } },
		things = { { "boat", 60, 3, 1.45 }, { "boat", 72, 44, 1.9 }, { "container", -48, 54, 0.2, "e35d4a" }, { "container", -62, 78, 1.5, "4e9bb8" }, { "container", -82, 58, 0, "f3c14b" }, { "container", 46, 72, 0.1, "63ab86" }, { "container", 38, -34, 1.5, "f3c14b" } }, shut = { e = true }, surprise = "crane" },
	{ cars = cars({ { -15, 44, 0.12 }, { 15.5, -48, 3.05 }, { 14, 90, 3.2 } }), -- the park
		trees = { { -34, -34 }, { 34, 34 }, { -34, 36 }, { 36, -32 }, { -74, 16 }, { 74, -16 }, { -80, -30 }, { 82, 32 }, { -50, 48 }, { 54, 56 }, { -84, 56 }, { 86, 74 }, { -56, 84 }, { 46, 88 } },
		shops = { { -62, -66 }, { 62, -66 } },
		benches = { { -32, 8, 1.571 }, { 32, -8, -1.571 }, { -66, 34, 0 }, { 66, 34, 0 }, { -34, 66, 1.571 }, { 34, 72, -1.571 } }, pots = { { -30, 20 }, { 30, 20 }, { -30, -20 }, { 30, -20 }, { -68, 64 }, { 72, 88 } },
		things = { { "fountain", -50, -2, 0 }, { "gazebo", 50, 2, 0 }, { "gazebo", -80, 86, 0 } }, shut = { e = true, w = true }, surprise = "blossom" },
	{ cars = cars({ { -15, 40, 0.12 }, { 84, -13, 1.75 }, { -84, 13, 1.4 }, { 14, 88, 3.2 }, { -52, -14, 4.6 } }), -- the works
		trees = { { -92, -92 }, { 92, -92 }, { -92, 92 }, { 94, 94 }, { 36, 36 } },
		shops = { { -62, -56 }, { 66, 62 }, { -66, 70 } },
		benches = { { 34, -76, -1.571 }, { 86, -34, 0 }, { -34, 90, 1.571 } }, pots = { { 34, 60 }, { -36, -80 }, { -60, 34 } },
		things = { { "container", 44, -40, 0, "e35d4a" }, { "container", 60, -56, 1.57, "f3c14b" }, { "container", 66, -78, 0.2, "4e9bb8" }, { "container", 40, -84, 1.4, "63ab86" }, { "container", -38, 42, 0.1, "f3c14b" }, { "container", -88, -60, 0, "4e9bb8" }, { "container", 46, 14, 1.5, "7d6aa8" } }, shut = {}, surprise = "lightning" },
	{ cars = cars({ { -15, 76, 0.1 }, { 15, -78, 3.05 } }), -- everything in pairs, as a town hall likes it
		trees = { { -34, -34 }, { 34, -34 }, { -34, 34 }, { 34, 34 }, { -62, -26 }, { 62, -26 }, { -62, 26 }, { 62, 26 }, { -90, -26 }, { 90, -26 }, { -90, 26 }, { 90, 26 }, { -36, 94 }, { 36, 94 } },
		shops = { { -58, -62 }, { 58, -62 }, { -64, 68 }, { 64, 68 } },
		benches = { { -29, 14, 1.571 }, { 29, 14, -1.571 }, { -29, -14, 1.571 }, { 29, -14, -1.571 }, { -72, 0, 0 }, { 72, 0, 0 } }, pots = { { -48, 18 }, { 48, 18 }, { -48, -18 }, { 48, -18 }, { -90, 0 }, { 90, 0 } },
		things = { { "fountain", -52, 0, 0 }, { "fountain", 52, 0, 0 } }, shut = { e = true, w = true }, surprise = "money" },
}
Data.SIZE = { fountain = 7, carousel = 9, gazebo = 8, boat = 3.9, container = 3.3 } -- how much room the big things take
for _, M in Data.MAPS do
	M.blocks = {}
	local function block(x, z, r)
		table.insert(M.blocks, { x, z, r })
	end
	local function long(x, z, a, half, r)
		for q = -1, 1 do
			block(x + math.sin(a) * q * half, z + math.cos(a) * q * half, r)
		end
	end
	for _, c in M.cars do
		long(c.x, c.z, c.a, 3.8, 3.4)
	end
	for _, t in M.trees do
		block(t[1], t[2], 1.6)
	end
	for _, s in M.shops do
		block(s[1] - 7, s[2] - 1, 11)
		block(s[1] + 7, s[2] - 1, 11)
		block(s[1], s[2] - 1, 11)
	end
	for _, q in M.pots do
		block(q[1], q[2], 2.6)
	end
	for _, q in M.things do
		local r = Data.SIZE[q[1]]
		if q[1] == "boat" or q[1] == "container" then
			long(q[2], q[3], q[4], 3.8, r)
		else
			block(q[2], q[3], r)
		end
	end
end
function Data.map(lv)
	return Data.MAPS[Data.STREETS[math.clamp(math.ceil(lv / 5), 1, #Data.STREETS)]]
end
-- Every street has something of its own that happens now and then
Data.SURPRISES = {
	pipes = "The pipes burst! The water only hits zombies",
	wave = "Big wave! Run to a dry lane",
	snow = "Snow is sliding off the roofs! It freezes zombies",
	fireworks = "Fireworks! Lure them into the circles",
	surge = "Power surge! Stay off the lines",
	crane = "The crane drops its load! Something may be left over",
	blossom = "Blossom! Stand in it to feel better",
	lightning = "Lightning! It likes zombies best",
	money = "The mayor throws money! Grab it",
}

-- What is written on a grocery bag: name, what it does, and a short tag
-- Wild bags: they come when your weapons are finished, and last a few seconds
Data.WILD = {
	giant = { name = "Giant you", text = "Grow huge and stomp everybody flat for 11 seconds", icon = "shoes" },
	party = { name = "Dance party", text = "All zombies dance for 7 seconds", icon = "boombox" },
	risk = { name = "Dare you!", text = "18 seconds with far more zombies. Stay up and your coins count double", icon = "fuel" },
	show = { name = "Big fireworks", text = "Three rounds of fireworks. Stay out of the circles", icon = "star" },
	money = { name = "Money rain", text = "Coins fall from the sky. Go and get them", icon = "coin" },
}
Data.WILD_ORDER = { "giant", "party", "risk", "show", "money" }
-- The silly award after a run. par: what an ordinary run gives; you get the one you are furthest above
Data.AWARDS = {
	{ k = "slip", par = 60, name = "Banana boss", text = "zombies slipped" },
	{ k = "bowl", par = 160, name = "Strike machine", text = "zombies bowled over" },
	{ k = "kick", par = 60, name = "Busy feet", text = "zombies in reach of your moves" },
	{ k = "walk", par = 420, name = "Marathon walker", text = "metres on foot" },
	{ k = "bags", par = 20, name = "Bag collector", text = "bags carried home" },
	{ k = "coins", par = 60, name = "Coin magnet", text = "coins picked up" },
	{ k = "ouch", par = 45, name = "Rubber duck", text = "bumps, and still smiling" },
}
function Data.describe(o)
	if o.type == "wild" then
		local W = Data.WILD[o.k]
		return W.name, W.text, "Wow"
	end
	if o.type == "heal" then
		return "Hot meal", "Heal 40% of your health", ""
	elseif o.type == "cash" then
		return "Loose change", "20 coins", ""
	elseif o.type == "evo" then
		local E = Data.WEAPONS[o.k].evo[o.path]
		return E.name, E.text, "Max"
	end
	local W = Data.WEAPONS[o.k]
	local new = o.to == o.n
	if W then
		return W.name, W.text[new and 1 or o.to], new and "New" or tostring(o.to)
	end
	local I = Data.ITEMS[o.k]
	return I.name, I.text .. (o.n > 1 and `, times {o.n}` or ""), new and "New" or tostring(o.to)
end

return Data
