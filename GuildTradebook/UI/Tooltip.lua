--[[
Tooltip lines:
  crafted items  -> "Craftable by guild: Anna*, Bert" or, with many crafters,
                    "Craftable by guild: 23 members (online: Anna, Bert, Cleo +2)";
                    nothing for items that bind on pickup
  recipe items   -> "Known in your guild by 3: A, B, C" or "Not known in your guild yet"
                    (Data/RecipeItems.lua says which recipe the item teaches)
  guild members  -> "Tailoring 225/300" / "Enchanting 180/300" (a line each;
                    option tooltipProfessions) and, dimmed, "Cooking 150/225,
                    First Aid 225/225" (option tooltipSecondary, default off)
]]
local _, ns = ...

local L, Index, W, Store, Roster, Util = ns.L, ns.Index, ns.Widgets, ns.Store, ns.Roster, ns.Util
local Tooltip = {}
ns.Tooltip = Tooltip

local ITEM_CLASS_RECIPE = 9
local RECIPE_SUBCLASS_BOOK = 0  -- class skill books, not profession recipes
local MAX_NAMES = 4

local MAX_ONLINE_NAMES = 3

--[[
Text for a list of crafters (Index.Crafters order: you, online, ...).
  few (<= MAX_NAMES):  "Anna*, Bert, Bobalt (Bob*)"   (* = online)
  many:                "online: Anna, Bert, Bobalt (Bob) +2"   or   "none online"
Crafters whose owner is online on another character count as online.
The caller puts the total in front for the "many" case. Common items (every
tailor makes Bolt of Linen Cloth) then stay one short line.
]]
function Tooltip.CrafterText(crafters)
	if #crafters <= MAX_NAMES then
		local names = {}
		for _, c in ipairs(crafters) do
			names[#names + 1] = W.CrafterShort(c, true)
		end
		return table.concat(names, ", ")
	end
	local online = {}
	for _, c in ipairs(crafters) do
		if c.reachable and not c.isSelf then online[#online + 1] = c end
	end
	if #online == 0 then
		return L.TOOLTIP_NONE_ONLINE
	end
	local names = {}
	for i = 1, math.min(#online, MAX_ONLINE_NAMES) do
		names[i] = W.CrafterShort(online[i], false)
	end
	local text = L.TOOLTIP_ONLINE:format(table.concat(names, ", "))
	if #online > MAX_ONLINE_NAMES then
		text = text .. " +" .. (#online - MAX_ONLINE_NAMES)
	end
	return text
end

--[[
One entry per person: characters of the same player (shared player ID) are
listed once, as the one you can reach best: you, else online, else reachable
through another online character, else the first. Keeps the order of the
list. playerOf(guid) -> key of the person.
]]
function Tooltip.OnePerPlayer(crafters, playerOf)
	local function rank(c)
		return c.isSelf and 3 or c.online and 2 or c.reachable and 1 or 0
	end
	local best = {}
	for _, c in ipairs(crafters) do
		local key = playerOf(c.guid)
		if not best[key] or rank(c) > rank(best[key]) then best[key] = c end
	end
	local out = {}
	for _, c in ipairs(crafters) do
		if best[playerOf(c.guid)] == c then out[#out + 1] = c end
	end
	return out
end

-- Unique crafters of several recipes (the same item can have more than one),
-- one per person.
local function craftersOf(recipeIDs)
	local list, seen = {}, {}
	for _, rid in ipairs(recipeIDs) do
		for _, c in ipairs(Index.Crafters(rid)) do
			if not seen[c.guid] then
				seen[c.guid] = true
				list[#list + 1] = c
			end
		end
	end
	return Tooltip.OnePerPlayer(list, Index.PlayerKey)
end

-- name (lowercase) -> recipeIDs, rebuilt with the index.
local nameMap, nameMapFor
local function recipesByName(name)
	Index.Ensure()
	if nameMapFor ~= Index.byRecipe then
		nameMap, nameMapFor = {}, Index.byRecipe
		for rid in pairs(Index.byRecipe) do
			local names = { Index.RecipeName(rid) }
			local item = Index.OutputItem(rid)
			if item > 0 then names[#names + 1] = C_Item.GetItemNameByID(item) end
			for _, n in pairs(names) do
				n = Util.Lower(n)
				nameMap[n] = nameMap[n] or {}
				table.insert(nameMap[n], rid)
			end
		end
	end
	return nameMap[Util.Lower(name)]
end

-- The recipes a recipe item teaches, or nil if that can not be told. An item
-- newer than the table is looked up by its name ("Pattern: <recipe>"), which
-- finds only recipes that are worded like the item.
local function taughtBy(itemID, name)
	local taught = ns.RecipeItems[itemID]
	if taught then
		return type(taught) == "table" and taught or { taught }
	end
	local recipe = name:match("^[^:]+:%s*(.+)$")
	return recipe and recipesByName(recipe) or nil
end

-- Recipe items: who in the guild already knows the recipe. "Not known" is
-- only claimed when the item's recipe is certain and the pool has data, so
-- neither an unknown item nor a fresh install gets a wrong answer.
local function onRecipeItem(tooltip, itemID, name, subclassID)
	if subclassID == RECIPE_SUBCLASS_BOOK then return end
	local known = taughtBy(itemID, name)
	if not known then return end
	known = ns.Categories.Visible(known)
	if #known == 0 then return end -- hidden by the tooltip filter
	local crafters = craftersOf(known)
	if #crafters > 0 then
		tooltip:AddLine(L.TOOLTIP_KNOWN_BY:format(#crafters) .. " " .. Tooltip.CrafterText(crafters), 0.4, 0.8, 1, true)
	elseif next(Index.byRecipe) then
		tooltip:AddLine(L.TOOLTIP_NOT_KNOWN, 0.3, 1, 0.3, true)
	end
end

local function onItem(tooltip, itemID)
	if not ns.db or not itemID or ns.Util.IsSecret(itemID) or not ns.GetGuildData() then return end
	local options = ns.db.options

	local rids = Index.RecipesForItem(itemID)
	if rids then
		-- Bind on pickup: a crafter can never hand it over, so who crafts it
		-- does not help (items still loading get the line).
		if Index.IsBindOnPickup(itemID) then return end
		rids = ns.Categories.Visible(rids) -- tooltip filter (settings)
		local crafters = options.tooltip and #rids > 0 and craftersOf(rids) or {}
		if #crafters > MAX_NAMES then
			tooltip:AddLine(L.TOOLTIP_CRAFTABLE .. " " .. L.TOOLTIP_MEMBERS:format(#crafters)
				.. " (" .. Tooltip.CrafterText(crafters) .. ")", 0.4, 0.8, 1, true)
		elseif #crafters > 0 then
			tooltip:AddLine(L.TOOLTIP_CRAFTABLE .. " " .. Tooltip.CrafterText(crafters), 0.4, 0.8, 1, true)
		end
		return
	end

	if options.tooltipRecipes then
		local name, _, _, _, _, _, _, _, _, _, _, classID, subclassID = C_Item.GetItemInfo(itemID)
		if classID == ITEM_CLASS_RECIPE and name then
			onRecipeItem(tooltip, itemID, name, subclassID)
		end
	end
end

--[[
Pure: a member's professions for the tooltip:
  { primary = { "Tailoring 225/300", ... }, secondary = "Cooking 150/225, ..." | nil }
Primary professions get a line each: German names are long ("Lederverarbeitung
225/300"), two on one line would wrap in the middle on a narrow unit tooltip.
The secondary ones share one dimmed line. Primary professions the server says
the member no longer has are left out (stale relayed data).
]]
function Tooltip.ProfessionLines(rec, contradicted)
	local primary, secondary = {}, {}
	local skillLines = ns.Store.ProfessionSkillLines(rec)
	Index.SortSkillLines(skillLines, function(sl) return rec.profs[sl].primary end)
	for _, sl in ipairs(skillLines) do
		local p = rec.profs[sl]
		if not (contradicted and contradicted(rec.guid, sl)) then
			local text = ("%s %d/%d"):format(Index.SkillLineName(sl), p.rank, p.maxRank)
			local spec = Index.SpecName(p.spec)
			if spec then text = text .. " (" .. spec .. ")" end
			table.insert(p.primary and primary or secondary, text)
		end
	end
	return { primary = primary, secondary = #secondary > 0 and table.concat(secondary, ", ") or nil }
end

local function isMember(guid)
	return Roster.IsMember(guid)
end

-- Secret values are checked before any other use (even a nil test): the
-- game marks UnitGUID and the tooltip's unit as possibly secret.
local function onUnit(tooltip, guid)
	if ns.Util.IsSecret(guid) or not guid or not ns.db or not ns.db.options.tooltipProfessions then return end
	local gd = ns.GetGuildData()
	local rec = gd and gd.chars[guid]
	if not rec or not Store.IsShareable(rec, isMember) then return end
	local lines = Tooltip.ProfessionLines(rec, Roster.IsProfessionContradicted)
	for _, line in ipairs(lines.primary) do
		tooltip:AddLine(line, 0.4, 0.8, 1, true)
	end
	if lines.secondary and ns.db.options.tooltipSecondary then
		tooltip:AddLine(lines.secondary, 0.6, 0.6, 0.6, true)
	end
end

local function tooltipUnitGUID(tooltip)
	local _, unit = tooltip:GetUnit()
	if ns.Util.IsSecret(unit) or not unit then return nil end
	return UnitGUID(unit)
end

function Tooltip.Start()
	if TooltipDataProcessor and Enum.TooltipDataType then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
			if tooltip == GameTooltip or tooltip == ItemRefTooltip then
				onItem(tooltip, data and data.id)
			end
		end)
	else
		GameTooltip:HookScript("OnTooltipSetItem", function(tooltip)
			local _, link = tooltip:GetItem()
			onItem(tooltip, link and C_Item.GetItemInfoInstant(link))
		end)
	end
	if TooltipDataProcessor and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip, data)
			if tooltip == GameTooltip then
				local guid = data and data.guid
				if not ns.Util.IsSecret(guid) and not guid and tooltip.GetUnit then
					guid = tooltipUnitGUID(tooltip)
				end
				onUnit(tooltip, guid)
			end
		end)
	elseif GameTooltip.HookScript then
		GameTooltip:HookScript("OnTooltipSetUnit", function(tooltip)
			onUnit(tooltip, tooltipUnitGUID(tooltip))
		end)
	end
end
