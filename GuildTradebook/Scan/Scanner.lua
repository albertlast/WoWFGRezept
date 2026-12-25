--[[
Reads the logged-in character's professions and recipes and keeps its own
record (the only record this client may author) up to date.
]]
local _, ns = ...

local Store, Util = ns.Store, ns.Util
local Scanner = {}
ns.Scanner = Scanner

local REMOVAL_CONFIRM_DELAY = 5

local function collect(...)
	return select("#", ...), { ... }
end

function Scanner.BuildKey()
	local version = GetBuildInfo()
	return (version and version:match("^(%d+%.%d+)")) or "0"
end

-- Same rule as the tabs of Blizzard's professions window: a profession has
-- recipes to share if the game can show a crafting window for it. Returns
-- true / false, or nil when the spell data is not available yet.
local function hasCraftingUI(spellOffset)
	if not (C_SpellBook and C_SpellBook.GetSpellBookItemInfo and C_TradeSkillUI.CanTradeSkillShowCraftingUI) then
		return nil
	end
	local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
	local info = spellOffset and C_SpellBook.GetSpellBookItemInfo(spellOffset + 1, bank)
	if not info or not info.spellID then return nil end
	return C_TradeSkillUI.CanTradeSkillShowCraftingUI(info.spellID) and true or false
end

-- Live profession list: [skillLine] = { rank, maxRank, name, primary }
-- GetProfessions() returns the two primary slots first, then the secondary ones.
function Scanner.Snapshot()
	local snapshot = {}
	local n, indices = collect(GetProfessions())
	for i = 1, n do
		local index = indices[i]
		if index then
			local name, _, rank, maxRank, _, spellOffset, skillLine = GetProfessionInfo(index)
			if skillLine and skillLine > 0 and not Store.IsClassSkill(skillLine) then
				local craftable = hasCraftingUI(spellOffset)
				if craftable == nil then
					craftable = not Store.NO_RECIPE_SKILLLINES[skillLine]
				end
				if craftable then
					snapshot[skillLine] = { rank = rank or 0, maxRank = maxRank or 0, name = name, primary = i <= 2 }
				end
			end
		end
	end
	return snapshot
end

function Scanner.GetOwn()
	local gd = ns.GetGuildData()
	local guid = UnitGUID("player")
	if not gd or not guid then return nil end
	local fresh = gd.chars[guid] == nil
	local own = Store.EnsureOwn(gd, guid)
	if own.ver == 0 and not Scanner.adopting and not Scanner.adoptionDone then
		-- Not fresh: the last session ended (logout, /reload) inside its
		-- window. What it read is saved but was never published.
		if not fresh and next(own.profs) then Scanner.pendingKind = "major" end
		Scanner.BeginAdoption()
	end
	-- Account bookkeeping: the account's characters share one player ID
	-- (Scanner.UpdatePlayerId) and are marked as alts in the UI.
	local acc = ns.db.account.chars[guid] or {}
	acc.guildKey = ns.Roster.guildKey
	acc.name = own.name
	acc.class = own.class
	ns.db.account.chars[guid] = acc
	return own
end

--[[
Adoption window: a brand-new own record (version 0, e.g. after the WTF folder
was deleted) must not be published right away. Its fresh version would beat
the pool's copy and wipe the recipes we could adopt from it. While the window
is open, version 0 loses every comparison, so peers push their copy to us
(Protocol -> OnSelfCopy -> MergeIncomingSelf). Pending changes are committed
when a copy arrives or the window ends. A session that ends before that leaves
version 0 in the SavedVariables: the next one opens the window again (GetOwn).
]]
Scanner.ADOPT_WINDOW = 90
Scanner.adopting = false
Scanner.adoptionDone = false -- the window of this guild and session has ended

function Scanner.BeginAdoption()
	Scanner.adopting = true
	ns.Debounce("adopt", Scanner.ADOPT_WINDOW, Scanner.FinishAdoption)
end

-- The first sync round starts after the roster is ready: give it a full window.
local function extendAdoption()
	if Scanner.adopting then
		Scanner.BeginAdoption()
	end
end

function Scanner.FinishAdoption()
	ns.Cancel("adopt")
	if not Scanner.adopting then return end
	Scanner.adopting, Scanner.adoptionDone = false, true
	local kind = Scanner.pendingKind
	Scanner.pendingKind = nil
	local own = Scanner.GetOwn()
	if own and kind then
		Scanner.Commit(own, kind)
	end
end

-- Bumps the version after a change and lets the protocol publish it.
function Scanner.Commit(own, kind)
	if Scanner.adopting and own.ver == 0 then
		if kind == "major" or not Scanner.pendingKind then
			Scanner.pendingKind = kind
		end
		return
	end
	Store.Bump(own, ns.Now())
	ns.Debug("own record changed", kind, own.ver, own.seq)
	ns.Emit("OwnChanged", kind)
	ns.Emit("RecordsChanged", own.guid)
end

local function updateIdentity(own)
	local name = Util.PlayerName()
	local _, classFile = UnitClass("player")
	local level = UnitLevel("player")
	local kind
	if own.name ~= name or own.class ~= classFile then
		own.name, own.class = name, classFile
		kind = "major"
	end
	if own.level ~= level then
		own.level = level
		kind = kind or "minor"
	end
	-- Client language: !craft answers come from a client that knows the
	-- names in the asker's language (ChatResponder).
	local loc = GetLocale and GetLocale()
	if loc and own.loc ~= loc then
		own.loc = loc
		kind = kind or "minor"
	end
	-- A pending link offer travels in the own record (Features/Link.lua).
	local gd = ns.GetGuildData()
	local offer = gd and gd.link and gd.link.offerTo or nil
	if own.offer ~= offer then
		own.offer = offer
		kind = "major"
	end
	return kind
end

-- One reminder per session, naming an unscanned primary profession first.
local function remindUnscanned(own, snapshot)
	if Scanner.reminded then return end
	local pick
	for sl, p in pairs(own.profs) do
		if p.recipes == nil and snapshot[sl] and (not pick or (p.primary and not own.profs[pick].primary)) then
			pick = sl
		end
	end
	if pick then
		Scanner.reminded = true
		ns.Print(ns.L.REMIND_SCAN:format(snapshot[pick].name or "?"))
	end
end

--[[
Specializations (Dragonscale Leatherworking, Gnomish Engineering, ...) are
spells of their own, so the spellbook tells which one a character has. The
spell IDs of the classic game, as TOGProfessionMaster lists them (MIT). The
Weaponsmith sub-specs come before Weaponsmith itself: a swordsmith knows
both. A profession without a list, or a client where an ID means nothing,
simply has no specialization.
]]
Scanner.SPECS = {
	[165] = { 10656, 10658, 10660 },             -- Leatherworking: Dragonscale, Elemental, Tribal
	[164] = { 17039, 17040, 17041, 9788, 9787 }, -- Blacksmithing: Swordsmith, Hammersmith, Axesmith, Armorsmith, Weaponsmith
	[202] = { 20219, 20222 },                    -- Engineering: Gnomish, Goblin
	[171] = { 28672, 28675, 28677 },             -- Alchemy: Transmutation, Potion, Elixir Master
	[197] = { 26797, 26798, 26801 },             -- Tailoring: Spellfire, Mooncloth, Shadoweave
}

local function isSpellKnown(spellID)
	if C_SpellBook and C_SpellBook.IsSpellKnown then
		return C_SpellBook.IsSpellKnown(spellID) == true
	end
	return IsSpellKnown ~= nil and IsSpellKnown(spellID) == true
end

-- The specialization spell this character knows for a profession, or nil.
function Scanner.ReadSpec(skillLine)
	for _, spellID in ipairs(Scanner.SPECS[skillLine] or {}) do
		if isSpellKnown(spellID) then return spellID end
	end
	return nil
end

-- Returns whether a specialization changed, and whether a lost one waits
-- for a second look (see Store.ApplySpec).
local function updateSpecs(own, allowClear)
	local changed, pending = false, false
	for sl in pairs(own.profs) do
		if Scanner.SPECS[sl] then
			local c, p = Store.ApplySpec(own, sl, Scanner.ReadSpec(sl), allowClear)
			changed, pending = changed or c, pending or p
		end
	end
	return changed, pending
end

function Scanner.Reconcile(allowRemove)
	local own = Scanner.GetOwn()
	if not own then return end
	local snapshot = Scanner.Snapshot()
	local kind = updateIdentity(own)
	local profKind, removals = Store.ReconcileProfessions(own, snapshot, allowRemove)
	if profKind == "major" or kind == nil then
		kind = profKind or kind
	end
	local specChanged, specPending = updateSpecs(own, allowRemove)
	if specChanged then
		kind = kind or "minor"
	end
	if (#removals > 0 or specPending) and not allowRemove then
		-- The profession list (and the spellbook) can be empty or partial
		-- during loading screens; only drop a profession or a specialization
		-- if a second look agrees.
		ns.Debounce("reconcileConfirm", REMOVAL_CONFIRM_DELAY, function()
			Scanner.Reconcile(true)
		end)
	end
	if kind then
		Scanner.Commit(own, kind)
	end
	Scanner.UpdatePlayerId()
	remindUnscanned(own, snapshot)
end

local function newPlayerId()
	return Store.NewPlayerId(math.random)
end

-- The account's characters with a record in this guild, sorted.
local function accountGuids(gd)
	local guids = {}
	for guid in pairs(ns.db.account.chars) do
		local rec = gd.chars[guid]
		if rec and not rec.goneSince then
			guids[#guids + 1] = guid
		end
	end
	table.sort(guids)
	return guids
end

-- New versions of the records whose player ID changed, published.
local function publishStamped(gd, own, stamped)
	for _, guid in ipairs(stamped) do
		local rec = gd.chars[guid]
		if guid == own.guid then
			Scanner.Commit(own, "major")
		elseif rec.ver > 0 then
			Store.Bump(rec, ns.Now())
			ns.Protocol.QueuePush(guid)
			ns.Emit("RecordsChanged", guid)
		end
	end
end

--[[
Gives all of the account's characters in this guild the same player ID (see
Store.ReconcilePlayerId). extra: the ID of a copy of the logged-in character
seen in the pool. Alts are not logged in, but their records belong to this
account, so it may publish them with a new version.
]]
function Scanner.UpdatePlayerId(extra)
	local gd = ns.GetGuildData()
	local own = Scanner.GetOwn()
	if not (gd and own) then return end
	local _, stamped = Store.ReconcilePlayerId(gd, accountGuids(gd), extra, newPlayerId)
	publishStamped(gd, own, stamped)
end

-- The option "share my cooldowns" was changed. Off: the account's records
-- in this guild get CD_HIDDEN instead of the times, published as new
-- versions. On: the real times come back with the next scan (the
-- profession window).
function Scanner.ApplyCooldownSharing()
	local gd = ns.GetGuildData()
	local own = Scanner.GetOwn()
	if not (gd and own) or ns.db.options.shareCooldowns then return end
	local changed = {}
	for _, guid in ipairs(accountGuids(gd)) do
		if Store.HideCooldowns(gd.chars[guid]) then changed[#changed + 1] = guid end
	end
	publishStamped(gd, own, changed)
end

-- Gives the account's characters in this guild a chosen player ID (account
-- linking, Features/Link.lua): not the smallest one like UpdatePlayerId.
-- id nil: a fresh one.
function Scanner.SetPlayerId(id)
	local gd = ns.GetGuildData()
	local own = Scanner.GetOwn()
	if not (gd and own) then return end
	publishStamped(gd, own, Store.SetPlayerId(gd, accountGuids(gd), id or newPlayerId()))
end

-- The profession a recipe belongs to, according to the game (or nil).
local function skillLineForRecipe(recipeID)
	local info = C_TradeSkillUI.GetProfessionInfoByRecipeID and C_TradeSkillUI.GetProfessionInfoByRecipeID(recipeID)
	if not info then return nil end
	if info.parentProfessionID and info.parentProfessionID ~= 0 then
		return info.parentProfessionID
	end
	return info.professionID
end

-- True if the game says the recipe belongs to ANOTHER profession this
-- character has. Unknown or unexpected IDs never count as foreign, so a
-- mapping quirk can not wipe a real recipe list.
local function isForeign(own, skillLine, recipeID)
	local owner = skillLineForRecipe(recipeID)
	return owner ~= nil and owner ~= skillLine and own.profs[owner] ~= nil
end

-- Resolves static recipe facts from the local client and caches them.
function Scanner.ResolveFact(recipeID, info)
	local schematic = C_TradeSkillUI.GetRecipeSchematic(recipeID, false)
	if not schematic then return nil end
	local enchant = (info and info.isEnchantingRecipe) or false
	if Enum.TradeskillRecipeType and schematic.recipeType == Enum.TradeskillRecipeType.Enchant then
		enchant = true
	end
	local reagents = {}
	for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
		local r = slot.reagents and slot.reagents[1]
		if r and r.itemID then
			reagents[#reagents + 1] = { r.itemID, slot.quantityRequired or 1, slot.required == false and 1 or 0 }
		end
	end
	local fact = { item = schematic.outputItemID or 0, enchant = enchant, reagents = reagents }
	local cat = info and info.categoryID
	if Util.IsInt(cat, 1, 2 ^ 31) then fact.cat = cat end
	-- Grey from this skill on: the profession window sorts by it (highest
	-- first). The skill needed to learn a recipe is not in the API.
	local trivial = info and info.maxTrivialLevel
	if Util.IsInt(trivial, 1, 10000) then fact.trivial = trivial end
	Store.SetFact(ns.db, recipeID, fact, true, Scanner.BuildKey())
	return fact
end

-- The game's category info (name in the client's language, parent, order),
-- or nil. Known only for the profession in the open window.
local function readCategory(id)
	local ok, info = pcall(C_TradeSkillUI.GetCategoryInfo, id)
	if ok and type(info) ~= "table" then
		-- Older signature: fills a table passed in.
		local t = {}
		ok = pcall(C_TradeSkillUI.GetCategoryInfo, id, t)
		info = t
	end
	if not ok or type(info) ~= "table" or type(info.name) ~= "string" or info.name == "" then return nil end
	return info
end

-- Stores the categories ids = { [categoryID] = true } and their parents.
-- Returns true if anything was new.
function Scanner.ResolveCategories(ids)
	if not C_TradeSkillUI.GetCategoryInfo then return false end
	local changed, done = false, {}
	for id in pairs(ids) do
		local depth = 0
		while Util.IsInt(id, 1, 2 ^ 31) and not done[id] and depth < 4 do
			done[id] = true
			local info = readCategory(id)
			if not info then break end
			local parent = Util.IsInt(info.parentCategoryID, 1, 2 ^ 31) and info.parentCategoryID or nil
			local order = Util.IsInt(info.uiOrder, -2 ^ 31, 2 ^ 31) and info.uiOrder ~= 0 and info.uiOrder or nil
			if Store.SetCategory(ns.db, id, { parent = parent, order = order, names = { [GetLocale()] = Util.Truncate(info.name, 80) } }, true) then
				changed = true
			end
			id, depth = parent, depth + 1
		end
	end
	return changed
end

--[[
Cooldown of one recipe: seconds remaining (0 = ready), or nil if the recipe
has no cooldown. A ready cooldown recipe looks like any other recipe, so a
recipe counts as a cooldown recipe once it was seen with at least
MIN_COOLDOWN remaining, or reports charges (recipeFacts[id].cdSeen).
Shorter ones are the global cooldown after a cast: right after crafting,
every recipe of the window reports it for a second or two (seen in game:
a whole profession showed "ready"). Older versions marked those in
fact.cd; that flag is ignored.
]]
Scanner.MIN_COOLDOWN = 60

function Scanner.ReadCooldown(recipeID)
	if not C_TradeSkillUI.GetRecipeCooldown then return nil end
	local cooldown, _, charges, maxCharges = C_TradeSkillUI.GetRecipeCooldown(recipeID)
	local remaining = (cooldown and cooldown > 0 and not (charges and charges > 0)) and cooldown or 0
	local fact = ns.db.recipeFacts[recipeID]
	if remaining >= Scanner.MIN_COOLDOWN or (maxCharges and maxCharges > 0) then
		if fact then fact.cdSeen = true end
	elseif not (fact and fact.cdSeen) then
		return nil
	end
	-- A known cooldown recipe under the global cooldown is ready.
	return remaining >= Scanner.MIN_COOLDOWN and remaining or 0
end

--[[
Cooldowns without the profession window. A recipe is a spell, and a spell's
cooldown can be read at any time (at login, right after the craft). Only
recipes already known as cooldown recipes are read: the entries of the own
record, which the window scan creates. In combat the game hides cooldowns
from addons (secret values); they are skipped and read again afterwards.
Item cooldowns of a profession (Salt Shaker) are stored like a recipe
cooldown, under the spell the item casts.
]]
Scanner.ITEM_COOLDOWNS = {
	{ item = 15846, skillLine = 165 }, -- Salt Shaker (Leatherworking)
}

-- Seconds remaining (0 = ready) from a cooldown's start and duration, or nil
-- when it can not be read. A duration below MIN_COOLDOWN is the global
-- cooldown: ready. A start that lies ahead of GetTime() is 2^32 ms too late
-- (Store.TIMER_WRAP): no cooldown has more left than its duration.
local function remainingOf(start, duration)
	if Util.IsSecret(start, duration) or type(start) ~= "number" or type(duration) ~= "number" then return nil end
	if start <= 0 or duration < Scanner.MIN_COOLDOWN then return 0 end
	local remaining = start + duration - GetTime()
	if remaining > duration + 1 then remaining = remaining % Store.TIMER_WRAP end
	if remaining > duration + 1 then return nil end
	return math.max(0, remaining)
end

function Scanner.ReadSpellCooldown(spellID)
	if not (C_Spell and C_Spell.GetSpellCooldown) then return nil end
	local info = C_Spell.GetSpellCooldown(spellID)
	-- isEnabled false: on hold until something else ends, not readable.
	if type(info) ~= "table" or info.isEnabled == false then return nil end
	return remainingOf(info.startTime, info.duration)
end

-- spellID and seconds remaining of an item cooldown, or nil while the item
-- is not owned (bags, bank once opened) or not loaded yet.
function Scanner.ReadItemCooldown(itemID)
	if not (C_Container and C_Container.GetItemCooldown and C_Item.GetItemSpell) then return nil end
	local _, spellID = C_Item.GetItemSpell(itemID)
	if not Util.IsInt(spellID, 1, 2 ^ 31) then
		C_Item.RequestLoadItemDataByID(itemID)
		return nil
	end
	local start, duration, enable = C_Container.GetItemCooldown(itemID)
	if enable == 0 or enable == false then return nil end
	local remaining = remainingOf(start, duration)
	if not remaining or (remaining == 0 and (C_Item.GetItemCount(itemID, true) or 0) == 0) then return nil end
	return spellID, remaining
end

function Scanner.ScanCooldowns()
	local own = Scanner.GetOwn()
	if not own then return end
	local now, changed = ns.Now(), false
	for sl, p in pairs(own.profs) do
		-- Cooldowns stored 49.7 days too late by 0.12.0 and older.
		for rid, readyAt in pairs(p.cds or {}) do
			local fixed = Store.UnwrapReadyAt(readyAt, now)
			if fixed ~= readyAt then
				p.cds[rid] = fixed
				changed = true
			end
		end
		local observed = {}
		-- "Ready" never replaces a running cooldown: a cooldown does not end
		-- early, and a reading that can not see it must not reset it.
		local function observe(id, remaining)
			local old = p.cds and p.cds[id]
			if remaining and not (remaining == 0 and old and old > now) then
				observed[id] = remaining
			end
		end
		for rid in pairs(p.cds or {}) do
			-- Recipes only: an item cooldown's spell has no spell cooldown.
			if p.recipes and p.recipes[rid] then
				observe(rid, Scanner.ReadSpellCooldown(rid))
			end
		end
		for _, ic in ipairs(Scanner.ITEM_COOLDOWNS) do
			if ic.skillLine == sl then
				local spellID, remaining = Scanner.ReadItemCooldown(ic.item)
				if spellID and Store.CooldownUsable(spellID, p.rank) then observe(spellID, remaining) end
			end
		end
		-- An item the rank does not allow to use yet (stored by older versions).
		if Store.RemoveCooldowns(own, sl, function(id) return not Store.CooldownUsable(id, p.rank) end) then
			changed = true
		end
		if next(observed) and Store.ApplyCooldowns(own, sl, observed, now, not ns.db.options.shareCooldowns) then
			changed = true
		end
	end
	if changed then
		Scanner.Commit(own, "minor")
	end
end

--[[
Nothing learned yet: Fishing at skill 1 lists no recipe at all, or only
ones that are not learned. That counts as scanned, with no recipes - but
only from the complete list, when the game described every listed recipe
(valid), when two reads at least EMPTY_CONFIRM_DELAY apart agree (the list
can be empty while the window loads), and never over existing data.
]]
Scanner.EMPTY_CONFIRM_DELAY = 1
local EMPTY_CONFIRM_MAX = 10
local emptySince = {}

local function applyEmpty(own, skillLine, valid)
	local prof = own.profs[skillLine]
	if not valid or prof.recipes ~= nil then
		emptySince[skillLine] = nil
		return
	end
	local now, since = GetTime(), emptySince[skillLine]
	if not since or now - since > EMPTY_CONFIRM_MAX then
		emptySince[skillLine] = now
		ns.Debounce("scanEmpty", Scanner.EMPTY_CONFIRM_DELAY + 0.1, Scanner.ScanTradeSkill)
		return
	end
	if now - since < Scanner.EMPTY_CONFIRM_DELAY then return end
	emptySince[skillLine] = nil
	ns.Debug("scanned", skillLine, "no learned recipes")
	if Store.ApplyScan(own, skillLine, {}, true, ns.Now()) then
		Scanner.Commit(own, Store.ChangeKind(prof))
	end
end

-- Reads the open profession window, if it is the player's own.
function Scanner.ScanTradeSkill()
	if not C_TradeSkillUI.IsTradeSkillReady() then return end
	-- While switching tabs the window can briefly return the previous
	-- profession's recipes; the debounced scan runs again afterwards.
	if C_TradeSkillUI.IsDataSourceChanging and C_TradeSkillUI.IsDataSourceChanging() then return end
	if C_TradeSkillUI.IsTradeSkillLinked() or C_TradeSkillUI.IsTradeSkillGuild() then return end
	if C_TradeSkillUI.IsNPCCrafting and C_TradeSkillUI.IsNPCCrafting() then return end

	local base = C_TradeSkillUI.GetBaseProfessionInfo()
	local skillLine = base and base.professionID
	if not skillLine or skillLine == 0 then return end

	local own = Scanner.GetOwn()
	if not own then return end
	if not own.profs[skillLine] then
		Scanner.Reconcile(false)
		if not own.profs[skillLine] then
			ns.Debug("scan", skillLine, "is not a profession of the own record")
			return
		end
	end

	-- GetAllRecipeIDs is not in the generated API docs of the forever branch;
	-- the filtered list is used by Blizzard's UI and depends on its filters,
	-- so it only counts as a partial scan.
	local ids, complete
	if C_TradeSkillUI.GetAllRecipeIDs then
		ids, complete = C_TradeSkillUI.GetAllRecipeIDs(), true
	else
		ids, complete = C_TradeSkillUI.GetFilteredRecipeIDs(), false
	end
	if not ids then return end

	local prof = own.profs[skillLine]
	local recipes, cooldowns, cats, catIDs, trivial, count, seen = {}, {}, {}, {}, {}, 0, 0
	-- Every recipe of the profession, learned or not (Catalog).
	local listed, build = {}, Scanner.BuildKey()
	for _, recipeID in ipairs(ids) do
		local info = C_TradeSkillUI.GetRecipeInfo(recipeID)
		if info then seen = seen + 1 end
		local craftable = info and not info.isDummyRecipe and not info.isGatheringRecipe
			and not info.isSalvageRecipe and not info.isRecraft and not isForeign(own, skillLine, recipeID)
		if craftable then
			listed[#listed + 1] = recipeID
		end
		if craftable and not info.learned then
			-- Item, grey skill and category for the "Unknown in guild" list,
			-- and the reagents. Read every scan like the learned ones: a
			-- server-side update can change recipes within a game version.
			local fact = Scanner.ResolveFact(recipeID, info)
			-- No schematic: grey skill and category from the recipe info.
			if not fact then
				local partial = {}
				if Util.IsInt(info.maxTrivialLevel, 1, 10000) then partial.trivial = info.maxTrivialLevel end
				if Util.IsInt(info.categoryID, 1, 2 ^ 31) then partial.cat = info.categoryID end
				if next(partial) then
					Store.SetFact(ns.db, recipeID, partial, true, build)
					fact = ns.db.recipeFacts[recipeID]
				end
			end
			if fact and fact.cat then catIDs[fact.cat] = true end
		end
		if craftable and info.learned then
			local fact = Scanner.ResolveFact(recipeID, info)
			recipes[recipeID] = fact and fact.item or 0
			cooldowns[recipeID] = Scanner.ReadCooldown(recipeID)
			if fact and fact.cat then
				cats[recipeID] = fact.cat
				catIDs[fact.cat] = true
			end
			trivial[recipeID] = fact and fact.trivial
			count = count + 1
		end
	end
	-- Only the complete list, with every listed recipe described.
	if complete and seen == #ids and #listed > 0 then
		ns.Catalog.Set(skillLine, listed, true)
	end
	if count == 0 then
		if Scanner.ResolveCategories(catIDs) then
			ns.Emit("CategoriesChanged")
		end
		ns.Debug("scan", skillLine, "no learned recipes:", #ids, "listed,", seen, "described,",
			complete and "complete" or "partial", prof.recipes and "has data" or "not scanned")
		applyEmpty(own, skillLine, complete and seen == #ids)
		return
	end
	emptySince[skillLine] = nil
	if Scanner.ResolveCategories(catIDs) then
		ns.Emit("CategoriesChanged")
	end

	ns.Debug("scanned", skillLine, count, "recipes", complete and "complete" or "partial")
	local now = ns.Now()
	local recipesChanged = Store.ApplyScan(own, skillLine, recipes, complete, now)
	-- Clean up recipes stored under the wrong profession by older versions.
	if Store.RemoveRecipes(own, skillLine, function(rid) return isForeign(own, skillLine, rid) end) then
		recipesChanged = true
	end
	-- Not shared (option): the guild sees the cooldown, never as ready.
	local cooldownsChanged = Store.ApplyCooldowns(own, skillLine, cooldowns, now, not ns.db.options.shareCooldowns)
	-- Entries of scanned recipes without a cooldown go (older versions took
	-- the global cooldown for one).
	if Store.RemoveCooldowns(own, skillLine, function(rid) return recipes[rid] ~= nil and cooldowns[rid] == nil end) then
		cooldownsChanged = true
	end
	local categoriesChanged = Store.ApplyCategories(own, skillLine, cats, complete)
	local trivialChanged = Store.ApplyRecipeExtra(own, skillLine, "trivial", trivial, complete)
	if recipesChanged then
		Scanner.Commit(own, Store.ChangeKind(prof))
	elseif cooldownsChanged or categoriesChanged or trivialChanged then
		-- A started cooldown is not urgent: it rides the 60 s batch, and so
		-- do categories and grey skills (first scan after the update that
		-- brought them).
		Scanner.Commit(own, "minor")
	end
end

function Scanner.OnRecipeLearned(_, recipeID)
	local own = Scanner.GetOwn()
	local skillLine = recipeID and skillLineForRecipe(recipeID)
	if not own or not skillLine then return end
	local fact = Scanner.ResolveFact(recipeID, C_TradeSkillUI.GetRecipeInfo(recipeID))
	if Store.AddLearned(own, skillLine, recipeID, fact and fact.item or 0) then
		local p = own.profs[skillLine]
		if fact and fact.cat then
			p.cats = p.cats or {}
			p.cats[recipeID] = fact.cat
		end
		if fact and fact.trivial then
			p.trivial = p.trivial or {}
			p.trivial[recipeID] = fact.trivial
		end
		Scanner.Commit(own, Store.ChangeKind(p))
	end
end

function Scanner.Start()
	-- The professions window has one tab per profession; each tab click loads
	-- another profession into the same window. Scan the current one right away
	-- (fast tab clicking must not skip any), at most every 2 s per profession,
	-- and again shortly after the events settle to catch late-loading data.
	local lastScan = {}
	local function scanSoon()
		if C_TradeSkillUI.IsTradeSkillReady() then
			local base = C_TradeSkillUI.GetBaseProfessionInfo()
			local skillLine = base and base.professionID
			if skillLine and (not lastScan[skillLine] or GetTime() - lastScan[skillLine] > 2) then
				lastScan[skillLine] = GetTime()
				Scanner.ScanTradeSkill()
			end
		end
		ns.Debounce("scan", 1, Scanner.ScanTradeSkill)
	end
	local function reconcileSoon()
		ns.Debounce("reconcile", 2, function() Scanner.Reconcile(false) end)
	end
	ns.RegisterEvent("TRADE_SKILL_SHOW", scanSoon)
	ns.RegisterEvent("TRADE_SKILL_LIST_UPDATE", scanSoon)
	ns.RegisterEvent("TRADE_SKILL_DATA_SOURCE_CHANGED", scanSoon)
	-- Both reads of an empty profession must come from one open window.
	ns.RegisterEvent("TRADE_SKILL_CLOSE", function() emptySince = {} end)
	ns.RegisterEvent("NEW_RECIPE_LEARNED", Scanner.OnRecipeLearned)
	ns.RegisterEvent("SKILL_LINES_CHANGED", reconcileSoon)
	ns.RegisterEvent("PLAYER_LEVEL_UP", reconcileSoon)
	-- A specialization learned (or unlearned) at a trainer or by a quest.
	ns.RegisterEvent("SPELLS_CHANGED", reconcileSoon)
	-- Cooldowns: after a craft or an item use, and after combat (hidden in it).
	local function cooldownsSoon()
		ns.Debounce("cooldowns", 3, Scanner.ScanCooldowns)
	end
	ns.RegisterEvent("SPELL_UPDATE_COOLDOWN", cooldownsSoon)
	ns.RegisterEvent("BAG_UPDATE_COOLDOWN", cooldownsSoon)
	ns.RegisterEvent("PLAYER_REGEN_ENABLED", cooldownsSoon)
	ns.On("RosterReady", function()
		extendAdoption()
		reconcileSoon()
		cooldownsSoon()
	end)
	-- The server told us our exact name (Protocol, own echoed message).
	ns.On("PlayerNameLearned", reconcileSoon)
	ns.On("GuildChanged", function()
		Scanner.reminded = nil
		Scanner.adopting, Scanner.adoptionDone = false, false
		Scanner.pendingKind = nil
		reconcileSoon()
	end)
end
