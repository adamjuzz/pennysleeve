# Card value app

Take a photo of a Pokemon card, or search for it, and see what it is worth. Track the ones you own in Collection.

**Updating from an older copy?** Unzip this one to a new folder and copy your old `.env` file into it. The card list downloads once more.

## Start it

1. **Install Node.js** (the LTS version) from https://nodejs.org. You only do this once.
2. **Open `start.bat`.** Leave the black window open while you use the app.
3. In your browser, go to **http://localhost:3000**

The first time, the app downloads every English and Japanese Pokemon card TCGplayer lists, English and newest sets first. It takes a few minutes. You can search right away while it finishes. After that it updates itself once a day.

These work with no keys: search, sets, card pictures, TCGplayer market price, and graded eBay sales.

## Add two free keys

Close the window first. Open the file called `.env` with Notepad (`start.bat` makes it the first time) and paste each key after its name:

- https://justtcg.com gives the price for each condition. `JUSTTCG_API_KEY=`
- https://compsapi.com gives live eBay auctions and Buy It Now. `COMPSAPI_KEY=`

Then open `check-prices.bat`. Each source prints PASS, FAIL or SKIP. Never share `.env` or post it online.

## The phone version (no computer needed)

`.github/workflows/site.yml` builds a website from this code every day, with that day's cards and prices, and puts it on GitHub Pages. To turn it on, the repository must be public, and Settings > Pages > Source must be "GitHub Actions".

1. Open the site in Safari on the iPhone. Tap Share, then "Add to Home Screen".
2. Open it from the new icon, go to Collection, then Settings (top right), and paste a free PokeInvest key. That turns on graded prices and real prices by condition.

The key and the collection stay on the phone. Never put a key in this repository.

To build it by hand: `node phone/build.js`, then serve the `phone/site` folder. `node data/make-prints.js` adds new Japanese card pictures to `data/prints-jp.bin`; without it the daily build learns them by itself.

## Where the numbers come from

| What | Source | Free limit |
|---|---|---|
| Every card, pictures, market price | TCGplayer, through TCGCSV | Updates once a day |
| Sold prices by condition (LP, MP, HP) | PokeInvest | Same key and limit as below. Rough guesses where there are too few sales |
| TCGplayer price by condition (computer version) | JustTCG | About 100 a day, 1,000 a month |
| Graded: last eBay sales | PokeInvest | 50 a day with no key, 1,000 a month with a free key |
| Graded only: live auctions, Buy It Now | CompsAPI | 100 a month. Each graded card and grade you open uses 2, so about 50 |

Answers are saved for a while, so looking at the same card again is free. For far more live eBay lookups, add your own eBay keys from https://developer.ebay.com (5,000 a day, but eBay may need to approve you).

## Good to know

- The graded value is an estimate. Newer sales count more, sales far from the ones around them are left out (marked "left out"), and it says how sure it is: high, medium or low.
- Raw (ungraded) prices are all TCGplayer. eBay is only used for graded cards.
- If a card has more than one printing, eBay results follow the one you pick. Listings that do not say "1st Edition" or "reverse holo" in the title are not counted as one.
- eBay results leave out lots, fakes and other languages.
- The scanner compares your photo with the picture of every card, then reads the number to tell reprints apart. New sets are learned by themselves after the daily update.
- It finds the 1st Edition stamp on old cards by itself, and only asks when the photo isn't clear enough. Tap "Change" if it got it wrong.
- If the same art is in more than one set and the number can't be read, it says so. Check the number, because the price can be very different.
- Your collection is saved in the browser you use. Your phone and your computer each have their own, and clearing the browser's data erases it.
- The free plans are for personal use. Check each site's terms before you publish the app or charge for it.
- "Prices by PokeInvest" must stay visible next to sold prices.

## Horde Street (a separate game)

The `game` folder holds a 3D horde survival game. It has nothing to do with the card app. Open `game/index.html` in a browser to play; it needs no install or build.

It has 50 levels on 5 streets, 18 weapons that each split into one of two final forms, 16 weapon combos, 12 passive items, 10 abilities, 6 heroes who level up, 12 kinds of zombie, bosses with their own moves, 5 pets, 10 hats, a monster truck, survivors to rescue, level twists, dares, grocery drops (upgrades that neighbours parachute into the street), a long run with overtime, a boss rush, clothes to find, wear and merge, missions, 31 trophies, records, a zombie book, a daily challenge and a Nightmare mode after level 50. Progress is saved in the browser.

- `data.js`: every number to tune (levels, unlocks, heroes, streets, twists, missions, weapons, abilities, enemies, bosses, prices).
- `models.js`: the 3D models, made in code.
- `game.js`: the game itself. `audio.js`: sound and music.

The `roblox` folder holds a separate version of Horde Street, rebuilt for Roblox. See `roblox/README.md`.
