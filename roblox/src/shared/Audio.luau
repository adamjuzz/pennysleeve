-- The game's own songs and sounds. The files are in the `audio` folder, made by `python3 tools/make-audio.py`.
-- While an id is 0 the game uses the few sounds that come with Roblox, so it is never silent.
--
-- How to put them in:
-- 1. Open create.roblox.com > Creations > Development Items > Audio > Upload Asset, and upload a file from `audio`.
--    (In Studio, the Asset Manager can import many files at once.) Use the account or group that owns the game:
--    other people's audio does not play unless they give your game permission.
-- 2. Roblox checks each file first. That can take a while.
-- 3. Copy the number (Asset ID) of the file and paste it below as `id`. The names here are the file names.
-- 4. Press Play and listen. A song or sound that stays silent has a wrong number or is still being checked.
-- Start with the four songs, they make the biggest difference. `volume` is from 0 to 1.
local Audio = {}

Audio.MUSIC = {
	menu = { id = 0, volume = 0.32 },
	street = { id = 0, volume = 0.3 }, -- levels 1 to 20 and the daily challenge
	night = { id = 0, volume = 0.3 }, -- levels 21 to 60 and All night
	boss = { id = 0, volume = 0.34 },
}
Audio.JINGLES = { -- played once after a run. `secs`: how long the music waits
	jingle_win = { id = 0, volume = 0.5, secs = 3.8 },
	jingle_lose = { id = 0, volume = 0.45, secs = 3.8 },
}
Audio.SFX = {
	shot = { id = 0, volume = 0.14 },
	pop = { id = 0, volume = 0.16 },
	boom = { id = 0, volume = 0.5 },
	star = { id = 0, volume = 0.35 },
	coin = { id = 0, volume = 0.2 },
	take = { id = 0, volume = 0.35 },
	bags = { id = 0, volume = 0.4 },
	hurt = { id = 0, volume = 0.35 },
	slip = { id = 0, volume = 0.16 },
	clang = { id = 0, volume = 0.35 },
	bark = { id = 0, volume = 0.3 },
	launch = { id = 0, volume = 0.35 },
	horn = { id = 0, volume = 0.4 },
	shout = { id = 0, volume = 0.3 },
	spray = { id = 0, volume = 0.08 },
	boing = { id = 0, volume = 0.3 },
	zap = { id = 0, volume = 0.16 },
	suck = { id = 0, volume = 0.35 },
	ice = { id = 0, volume = 0.3 },
	roll = { id = 0, volume = 0.35 },
	beat = { id = 0, volume = 0.4 },
	crack = { id = 0, volume = 0.45 },
	kick = { id = 0, volume = 0.5 },
	win = { id = 0, volume = 0.45 }, -- only heard while jingle_win is 0
	lose = { id = 0, volume = 0.45 }, -- somebody is down, or a boss turns up
	up = { id = 0, volume = 0.4 },
	tune = { id = 0, volume = 0.3 }, -- the music box in your corner
	quack = { id = 0, volume = 0.35 },
	-- Buttons and menus (Client/Taps.luau). `secs`: how long it is heard
	hover = { id = 0, volume = 0.1, secs = 0.06 },
	press = { id = 0, volume = 0.3, secs = 0.12 },
	open = { id = 0, volume = 0.3, secs = 0.42 },
	close = { id = 0, volume = 0.3, secs = 0.4 },
	set = { id = 0, volume = 0.35, secs = 0.5 }, -- worn, upgraded, switched: the server said yes
	good = { id = 0, volume = 0.45, secs = 1.1 }, -- you got something
	bad = { id = 0, volume = 0.4, secs = 0.34 }, -- that did not work
}

return Audio
