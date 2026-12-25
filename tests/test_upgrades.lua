local H = ...
local test, eq, truthy = H.test, H.eq, H.truthy

local ns = H.LoadPure()
local U = ns.Upgrades

local items = {
	[1] = { name = "Robe A", link = "l1", itemLevel = 30, minLevel = 25, equipLoc = "INVTYPE_ROBE", classID = 4, subclassID = 1, bindType = 2 },
	[2] = { name = "Robe B", link = "l2", itemLevel = 40, minLevel = 35, equipLoc = "INVTYPE_CHEST", classID = 4, subclassID = 1, bindType = 2 },
	[3] = { name = "Leather Vest", link = "l3", itemLevel = 40, minLevel = 30, equipLoc = "INVTYPE_CHEST", classID = 4, subclassID = 2, bindType = 2 },
	[4] = { name = "BoP Robe", link = "l4", itemLevel = 45, minLevel = 30, equipLoc = "INVTYPE_CHEST", classID = 4, subclassID = 1, bindType = 1 },
	[5] = { name = "Ring", link = "l5", itemLevel = 30, minLevel = 20, equipLoc = "INVTYPE_FINGER", classID = 4, subclassID = 0, bindType = 2 },
	[6] = { name = "Bag", link = "l6", itemLevel = 30, minLevel = 0, equipLoc = "INVTYPE_BAG", classID = 1, subclassID = 0, bindType = 0 },
}
local stats = {
	l1 = { ITEM_MOD_INTELLECT_SHORT = 8 },
	l2 = { ITEM_MOD_INTELLECT_SHORT = 14, ITEM_MOD_STAMINA_SHORT = 5 },
	l3 = { ITEM_MOD_AGILITY_SHORT = 12 },
	l4 = { ITEM_MOD_INTELLECT_SHORT = 20 },
	l5 = { ITEM_MOD_INTELLECT_SHORT = 4 },
	eqChest = { ITEM_MOD_INTELLECT_SHORT = 10 },
	eqRing1 = { ITEM_MOD_INTELLECT_SHORT = 6 },
	eqRing2 = { ITEM_MOD_INTELLECT_SHORT = 2 },
}

local function api(pendingIDs)
	return {
		itemIDs = function() return { 1, 2, 3, 4, 5, 6 } end,
		info = function(id) if pendingIDs and pendingIDs[id] then return nil end return items[id] end,
		stats = function(link) return stats[link] or {} end,
		equipped = function(slot)
			if slot == 5 then return "eqChest" elseif slot == 11 then return "eqRing1" elseif slot == 12 then return "eqRing2" end
		end,
		itemLevel = function() return 20 end,
	}
end

local function opts(o)
	o.favStats = o.favStats or { "ITEM_MOD_INTELLECT_SHORT" }
	o.level = o.level or 40
	o.slot = o.slot or 0
	return o
end

print("Upgrades")

test("cloth chest with intellect beats equipped", function()
	local results = U.Find(opts({ itemType = "ARMOR:1", slot = 5 }), api())
	eq(#results, 1)
	eq(results[1].itemID, 2)
	eq(results[1].delta, 4)
end)

test("type filter excludes other armor types", function()
	local results = U.Find(opts({ itemType = "ARMOR:1", slot = 5, favStats = { "ITEM_MOD_AGILITY_SHORT" } }), api())
	eq(#results, 0)
	results = U.Find(opts({ itemType = "ARMOR:2", slot = 5, favStats = { "ITEM_MOD_AGILITY_SHORT" } }), api())
	eq(results[1].itemID, 3)
end)

test("stat weights multiply the favorite stats", function()
	local stats = { ITEM_MOD_AGILITY_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 4 }
	local fav = { "ITEM_MOD_AGILITY_SHORT", "ITEM_MOD_STAMINA_SHORT" }
	eq(U.Score(stats, fav), 14, "no weights: every point counts 1")
	eq(U.Score(stats, fav, { ITEM_MOD_AGILITY_SHORT = 1.5, ITEM_MOD_STAMINA_SHORT = 0.3 }), 16.2)
	eq(U.Score(stats, fav, { ITEM_MOD_AGILITY_SHORT = 0, ITEM_MOD_STAMINA_SHORT = 1 }), 4, "0 = ignored")
	eq(U.Score(stats, { "ITEM_MOD_STAMINA_SHORT" }, { ITEM_MOD_AGILITY_SHORT = 5 }), 4, "only favorites count")
end)

test("level filter and look-ahead", function()
	local results = U.Find(opts({ itemType = "ARMOR:1", slot = 5, level = 30 }), api())
	eq(#results, 0, "robe B needs 35")
	results = U.Find(opts({ itemType = "ARMOR:1", slot = 5, level = 30, levelAhead = 5 }), api())
	eq(results[1].itemID, 2)
	eq(results[1].levelsToGo, 5, "wearable in 5 levels")
	for _, r in ipairs(results) do
		if r.itemID == 1 then eq(r.levelsToGo, 0, "robe A: wearable now") end
	end
end)

test("bind on pickup is hidden unless requested", function()
	local results = U.Find(opts({ itemType = "ARMOR:1", slot = 5 }), api())
	for _, r in ipairs(results) do truthy(r.itemID ~= 4) end
	results = U.Find(opts({ itemType = "ARMOR:1", slot = 5, showBoP = true }), api())
	eq(results[1].itemID, 4)
	truthy(results[1].bop)
end)

test("rings compare against the weaker equipped ring", function()
	local results = U.Find(opts({ itemType = "ARMOR:0", slot = 0 }), api())
	eq(#results, 1)
	eq(results[1].slot, 12)
	eq(results[1].delta, 2)
end)

-- Weapons: worn = { [slot] = { loc, strength } }; the guild crafts a
-- two-hander (25), a one-hander (12) and a shield (10).
local function weaponApi(worn, dual)
	local crafted = { { "INVTYPE_2HWEAPON", 25, 2, 8 }, { "INVTYPE_WEAPON", 12, 2, 7 }, { "INVTYPE_SHIELD", 10, 4, 6 } }
	return {
		itemIDs = function() return { 1, 2, 3 } end,
		info = function(id)
			local c = crafted[id]
			return { name = "W" .. id, link = c, itemLevel = 30, minLevel = 1, equipLoc = c[1], classID = c[3], subclassID = c[4], bindType = 2 }
		end,
		stats = function(link) return { ITEM_MOD_STRENGTH_SHORT = link[2] } end,
		equipped = function(slot) return worn[slot] end,
		equipLoc = function(link) return link[1] end,
		canDualWield = function() return dual end,
		itemLevel = function() return 20 end,
	}
end

-- "id:delta@slot ..." of all results, by item ID.
local function weapons(worn, dual, slot)
	local results = U.Find(opts({ itemType = "WEAPON", slot = slot, showAll = true, favStats = { "ITEM_MOD_STRENGTH_SHORT" } }),
		weaponApi(worn, dual))
	table.sort(results, function(a, b) return a.itemID < b.itemID end)
	local out = {}
	for _, r in ipairs(results) do out[#out + 1] = ("%d:%.0f@%d"):format(r.itemID, r.delta, r.slot) end
	return table.concat(out, " ")
end

test("a two-hander is compared with main hand and off hand together", function()
	local one, shield, two = { "INVTYPE_WEAPON", 20 }, { "INVTYPE_SHIELD", 8 }, { "INVTYPE_2HWEAPON", 22 }
	eq(weapons({ [16] = one, [17] = shield }, false), "1:-3@16 2:-8@16", "25 against 20 + 8")
	eq(weapons({ [16] = one }, false), "1:5@16 2:-8@16", "off hand empty")
	eq(weapons({ [16] = two }, false), "1:3@16 2:-10@16", "two-hander against two-hander")
	eq(weapons({}, false), "1:25@16 2:12@16", "nothing worn")
end)

test("one-handed weapons go into the off hand with Dual Wield", function()
	local main, off = { "INVTYPE_WEAPON", 20 }, { "INVTYPE_WEAPON", 8 }
	local worn = { [16] = main, [17] = off }
	eq(weapons(worn, true), "1:-3@16 2:4@17", "the weaker hand")
	eq(weapons(worn, true, 17), "2:4@17", "off hand chosen")
	eq(weapons(worn, true, 16), "1:-3@16 2:-8@16", "main hand chosen: only that one")
	eq(weapons({ [16] = off, [17] = main }, true, 17), "2:-8@17", "off hand chosen, although the main hand is weaker")
	eq(weapons(worn, false, 17), "", "no Dual Wield")
	eq(weapons({ [16] = main }, true), "1:5@16 2:12@17", "empty off hand")
	-- Not next to a two-hander, and a shield only when asked for.
	eq(weapons({ [16] = { "INVTYPE_2HWEAPON", 22 } }, true, 17), "")
	local shield = { [16] = main, [17] = { "INVTYPE_SHIELD", 8 } }
	eq(weapons(shield, true), "1:-3@16 2:-8@16")
	eq(weapons(shield, true, 17), "2:4@17")
end)

test("items still loading are counted, non-equipment ignored", function()
	local results, pending = U.Find(opts({ itemType = "ANY" }), api({ [2] = true }))
	eq(pending, 1)
	for _, r in ipairs(results) do truthy(r.itemID ~= 6 and r.itemID ~= 2) end
end)

test("best armor type by class and level", function()
	eq(U.BestArmorType("WARRIOR", 39), "ARMOR:3")
	eq(U.BestArmorType("WARRIOR", 40), "ARMOR:4")
	eq(U.BestArmorType("MAGE", 10), "ARMOR:1")
end)
