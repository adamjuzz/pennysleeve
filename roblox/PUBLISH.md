# Putting Horde Street on Roblox

Do these in order. In Studio, the button **Before you publish** (bottom left, only you see it) shows what is still open.

## 1. Upload it, private
1. Open `HordeStreet.rbxl` in Roblox Studio.
2. File > Publish to Roblox > make a new game. Leave it **private**.
3. Game Settings > Security: turn on **Enable Studio Access to API Services**. Now saving works in Studio too.
4. Creator Dashboard > your game > your place > Access: **12 players** or fewer on one server.

## 2. The smooth models
1. Verify your ID on roblox.com: Settings > Account Info > Verify My Age / ID.
2. In Studio: Game Settings > Security > turn on **Allow Mesh / Image APIs**.
3. Publish again, open the game in the Roblox app and look: round zombies are good, blocky ones mean this step is not done.
4. After every update: Creator Dashboard > your game > shut down the old servers, so nobody keeps playing the old version.

## 3. The shop
Creator Dashboard > your game > Monetization. Make these, set the price, copy the number (the "Asset ID"), and paste it
into `ReplicatedStorage > Shared > Store` in Studio, in place of `id = 0`. Then publish again.

| Kind | Name in the game | Key in Store | Suggested price |
|---|---|---|---|
| Developer Product | Get back up | `revive` | 25 |
| Developer Product | Starter pack | `starter` | 99 |
| Developer Product | 3 revives | `revives` | 59 |
| Developer Product | 1000 coins | `coins1` | 49 |
| Developer Product | 5000 coins | `coins2` | 199 |
| Developer Product | 80 bolts | `bolts1` | 49 |
| Developer Product | 400 bolts | `bolts2` | 199 |
| Pass | Double coins | `double` | 249 |
| Developer Product | Street bundle | `bundle` | 199 |
| Developer Product | Season pass | `season` | 399 |
| Pass | Street VIP | `vip` | 149 |

Pictures for all of them are in `store/shop`, named after the key. An item without a number is free in Studio, so you can try it, and hidden for players.

The season pass must be a Developer Product, not a Pass: it is bought anew for each season of 28 days. Everything in it is shown before buying, and nothing is random.

**Badges:** Creator Dashboard > your game > Engagement > Badges. Five a day are free. Names, texts and the best order are at the top of
`ServerScriptService > Badges`, the pictures in `store/badges`. Paste each number into `id` there. Players get badges they earned earlier on their next visit.

## 4. The music
The songs and sounds in the `audio` folder were made for this game, so they are yours to use. Listen to them first.
1. Creator Dashboard > Creations > Development Items > Audio > Upload Asset. Start with `menu`, `street`, `night` and `boss`.
2. Wait until Roblox has checked them, copy each number and paste it into `ReplicatedStorage > Shared > Audio`.
3. The other files can follow later. Until then the game uses sounds that come with Roblox.

## 5. Try it for real
- **Your phone.** Play levels 1 to 5. Is it smooth? Can you reach every button?
- **Two players.** In Studio: Test > Clients and Servers > 2 players. Make a team and play. Then leave the team and play at the same time: you must not see each other's zombies.
- **Leave and come back.** Your coins and level must still be there.
- **Buy one thing** in the published game with your own account.

## 6. Before you make it public
- Fill in the questionnaire: cartoon fighting, no blood, and "no" to paid random items (nothing random is sold, and nothing paid changes the odds).
- **Icon:** Creator Dashboard > your game > upload `store/icon.png`.
- **Pictures:** same place, under thumbnails. Upload in this order: `store/horde.png`, `bosses.png`, `moving.png`, `things.png`, `friends.png`.
  Roblox checks every picture first; that can take a while. `store/plain` has the same pictures without words.
- **Other languages:** the same pictures with translated words are in `store/de`, `es`, `fr`, `pt` and `id`.
- **Description:** copy it from `store/description.md`, in six languages.
- Switch the game to public. New games are first open to players of 16 and older. `store/launch.md` says what you need to open it
  for children, how the game can earn, and what to do in the first weeks.

## 7. Afterwards: where do players stop?
Creator Dashboard > your game > Analytics. It takes about a day before numbers show.
- **Funnels**: how many new players press Play, take a first bag, finish level 1, 3 and 5. The biggest drop is what to fix first.
- **Custom events**: "Lost a level", split by CustomField01 (the level), says how far people got, in percent. Many players stuck near 90 means almost right; near 20 means too hard.
- **Economy**: coins earned and spent.

Players who lose a level twice in a row get a little help (more damage and health, up to five steps). Change it in
`Progress.helped` and in `join` in `Main.server.luau`.
