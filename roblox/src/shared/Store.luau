-- What players can buy with Robux.
-- 1. Make each item in the Creator Dashboard (Monetization > Developer Products, or Passes for the two passes).
-- 2. Paste its number into `id` below. Real prices are set there; `robux` here is only a suggestion and is shown while id is 0.
-- While an id is 0 the item is free in Studio (to test it) and hidden in the published game.
-- Nothing random is sold, not even indirectly: no keys, no spins, and no more of them with VIP. Players see exactly what they get.
-- The price on the buttons always comes from Roblox, never from `robux`.
local Store = {}

Store.PRODUCTS = {
	revive = { id = 0, robux = 25, name = "Get back up", text = "Continue this run with full health", icon = "kit", revives = 1, hidden = true },
	starter = { id = 0, robux = 99, name = "Starter pack", text = "Super tool belt, 1000 coins, 40 bolts, 2 revives. Once only", icon = "toolbelt", coins = 1000, bolts = 40, revives = 2, gear = { "toolbelt", 4 }, once = true },
	revives = { id = 0, robux = 59, name = "3 revives", text = "Kept until you need them", icon = "kit", revives = 3 },
	coins1 = { id = 0, robux = 49, name = "1000 coins", text = "For talents and upgrades", icon = "coin", coins = 1000 },
	coins2 = { id = 0, robux = 199, name = "5000 coins", text = "For talents and upgrades", icon = "coin", coins = 5000 },
	bolts1 = { id = 0, robux = 49, name = "80 bolts", text = "For upgrading gear", icon = "bolt", bolts = 80 },
	bolts2 = { id = 0, robux = 199, name = "400 bolts", text = "For upgrading gear", icon = "bolt", bolts = 400 },
}
Store.PASSES = {
	double = { id = 0, robux = 249, name = "Double coins", text = "Every run pays twice the coins, forever", icon = "lunchbox" },
	vip = { id = 0, robux = 149, name = "Street VIP", text = "Double coin and bolt gifts, double patrol, gold name tag", icon = "hardhat" },
}
-- One of each size together. Costs less than the same things one by one, and can be bought again. No "was" price: the list is there to compare
Store.PRODUCTS.bundle = { id = 0, robux = 199, name = "Street bundle", text = "2500 coins, 150 bolts, 3 revives", icon = "lunchbox", coins = 2500, bolts = 150, revives = 3 }
-- The season pass is bought anew every season, so it is a Developer Product, not a Pass (a Pass can be bought once, for ever).
-- What is in it is fixed and shown on its own page (`page`) before Roblox's window opens: see Season.luau. Keep it out of Roblox's own Store tab, where nobody sees that page
Store.PRODUCTS.season = { id = 0, robux = 399, name = "Season pass", text = "Looks, coins and bolts for this season. Nothing random", icon = "medal", season = true, page = "SeasonPass" }
Store.ORDER = { "starter", "double", "vip", "bundle", "revives", "coins1", "coins2", "bolts1", "bolts2", "season" }
Store.MAX_REVIVES = 3 -- in one run
Store.OFFER = 10 -- seconds to decide when you go down

function Store.get(key)
	return Store.PRODUCTS[key] or Store.PASSES[key]
end
function Store.byId(id)
	for k, q in Store.PRODUCTS do
		if q.id == id and id ~= 0 then
			return k, q
		end
	end
	return nil
end

return Store
