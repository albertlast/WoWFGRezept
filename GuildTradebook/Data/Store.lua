--[[
Record store and merge rules. Everything in here is pure (no WoW API calls),
so the split-brain rules can be unit tested and simulated outside the game.

A record is a full snapshot of one character's professions, authored only by
that character (or by the same account while playing an alt). Relayers forward
records unchanged. Records are ordered by (ver, seq, h):
  ver = server time of the owner's last change (shared clock for all clients)
  seq = tie-breaker for changes within the same second / owner reclaim
  h   = content hash, total order for the (theoretical) equal ver+seq case

Internal record:
  { guid, name, class, level, ver, seq, player?, loc?, offer?,
    profs = { [skillLineID] = { rank, maxRank, primary?, scannedAt?, unverified?,
                                recipes = { [recipeID] = outputItemID or 0 } | nil,
                                cds = { [recipeID] = readyAt (server time, 0 = ready) } | nil,
                                cats = { [recipeID] = categoryID } | nil,      -- not hashed
                                trivial = { [recipeID] = skill } | nil,        -- not hashed
                                spec = spellID | nil } },                      -- not hashed
    h,                                     -- content hash
    recvAt?, recvFrom?, goneSince? }       -- local metadata, never sent
]]
local _, ns = ...

local Util = ns.Util
local Store = {}
ns.Store = Store

Store.SCHEMA = 1
Store.FUTURE_TOLERANCE = 300        -- seconds a version may be ahead of our clock
Store.GONE_GRACE = 14 * 86400       -- keep records of ex-members this long (hidden)
Store.GUILD_RETENTION = 60 * 86400  -- keep data of a guild none of your characters is seen in this long
Store.MAX_RECORDS = 2000            -- per guild
Store.MAX_PROFS = 12
Store.MAX_RECIPES = 1500            -- per profession
Store.MAX_COOLDOWNS = 50            -- per profession
Store.COOLDOWN_TOLERANCE = 120      -- seconds of drift ignored when re-reading a cooldown
-- readyAt of a cooldown the owner does not share (option shareCooldowns off):
-- the crafter is listed, but never as ready. Far in the future, so 0.1.0
-- clients (which accept up to 2^40) also never show it as ready.
Store.CD_HIDDEN = 2 ^ 38
-- Item cooldowns whose item needs a profession rank, by the spell they are
-- stored under: the Salt Shaker can be in the bags long before Leatherworking
-- 250, but not used.
Store.COOLDOWN_MIN_RANK = { [19566] = 250 }

function Store.CooldownUsable(rid, rank)
	local min = Store.COOLDOWN_MIN_RANK[rid]
	return not min or (tonumber(rank) or 0) >= min
end

-- Recipes that share one cooldown (the game's spell category 310): using one
-- starts it for all, so the Members tab shows them as one.
Store.COOLDOWN_GROUPS = {
	[17187] = "transmute", [17559] = "transmute", [17560] = "transmute", [17561] = "transmute",
	[17562] = "transmute", [17563] = "transmute", [17564] = "transmute", [17565] = "transmute",
	[17566] = "transmute", [22430] = "transmute", [25146] = "transmute", [1317279] = "transmute",
}
-- Professions left out of item tooltips until the user marks them again
-- (settings, "Tooltip filter"): everyone makes bandages and fish dishes.
Store.TOOLTIP_HIDDEN_DEFAULT = {
	["p:129"] = true,  -- First Aid
	["p:356"] = true,  -- Fishing
}
Store.NUM_BUCKETS = 16

-- Professions are shared when the game gives them a crafting window (see
-- Scanner.Snapshot). This list is only the fallback for when the game cannot
-- tell yet: known gathering-only professions without recipes.
Store.NO_RECIPE_SKILLLINES = {
	[182] = true, -- Herbalism
	[393] = true, -- Skinning
}

-- Class skills with a crafting window, which the game lists among the
-- professions: not shared, and not shown when a record from an older
-- version still carries them. Poisons serve only rogues, and every rogue
-- makes their own.
Store.CLASS_SKILLLINES = {
	[40] = true, -- Poisons (rogue)
}

function Store.IsClassSkill(skillLine)
	return Store.CLASS_SKILLLINES[skillLine] == true
end

-- Skill lines of a record that count as professions, sorted.
function Store.ProfessionSkillLines(rec)
	local list = {}
	for _, sl in ipairs(Util.SortedKeys(rec.profs)) do
		if not Store.IsClassSkill(sl) then list[#list + 1] = sl end
	end
	return list
end

Store.OPTION_DEFAULTS = {
	debug = false,
	tooltip = true,          -- crafters on craftable items
	tooltipRecipes = true,   -- known / not known on recipe items
	tooltipProfessions = true, -- professions of guild members on player tooltips
	tooltipSecondary = false,  -- ... including Cooking, First Aid, Fishing
	shareCooldowns = true,     -- own cooldown times are shared (off: Store.CD_HIDDEN)
	chatResponder = true,    -- answer "!craft" in guild chat
	wishAlerts = true,       -- notice when a wished crafter comes online
	wishSound = true,
	minimapButton = true,
	hideForeignBoP = true,   -- recipe list: hide BoP items only others can craft
}

-- SavedVariables ---------------------------------------------------------------

function Store.InitDB(saved)
	if type(saved) ~= "table" or saved.schema ~= Store.SCHEMA then
		saved = { schema = Store.SCHEMA }
	end
	saved.guilds = saved.guilds or {}
	saved.recipeFacts = saved.recipeFacts or {}
	saved.categories = saved.categories or {}
	saved.recipeLists = saved.recipeLists or {} -- see Data/Catalog.lua
	if type(saved.tooltipHidden) ~= "table" then
		-- Not set up yet: the default filter. It is by skill line, so it works
		-- before a single profession is known; later marks are the user's.
		saved.tooltipHidden = {}
		for key in pairs(Store.TOOLTIP_HIDDEN_DEFAULT) do saved.tooltipHidden[key] = true end
	end
	saved.account = saved.account or {}
	saved.account.chars = saved.account.chars or {}
	saved.options = saved.options or {}
	for k, v in pairs(Store.OPTION_DEFAULTS) do
		if saved.options[k] == nil then
			saved.options[k] = v
		end
	end
	return saved
end

function Store.GetGuild(db, guildKey)
	local gd = db.guilds[guildKey]
	if not gd then
		gd = { chars = {} }
		db.guilds[guildKey] = gd
	end
	return gd
end

-- Hashing and ordering ---------------------------------------------------------

-- Integers as text. Not "%d": WoW's string.format only accepts 32-bit signed
-- values there, and hashes go up to 2^32. "%.0f" is exact up to 2^53.
local function fmt(n)
	return string.format("%.0f", n or 0)
end
Store.FormatInt = fmt

-- Canonical content string: identical on every client for identical content.
function Store.Canonical(rec)
	local parts = { rec.guid, rec.name or "", rec.class or "", fmt(rec.level), fmt(rec.ver), fmt(rec.seq), rec.player or "" }
	for _, sl in ipairs(Util.SortedKeys(rec.profs)) do
		local p = rec.profs[sl]
		parts[#parts + 1] = fmt(sl) .. ":" .. fmt(p.rank) .. ":" .. fmt(p.maxRank) .. ":" .. fmt(p.scannedAt) .. ":" .. (p.unverified and "u" or "") .. (p.primary and "p" or "")
		if p.recipes then
			local r = {}
			for _, rid in ipairs(Util.SortedKeys(p.recipes)) do
				r[#r + 1] = fmt(rid) .. "=" .. fmt(p.recipes[rid])
			end
			parts[#parts + 1] = "[" .. table.concat(r, ",") .. "]"
		else
			parts[#parts + 1] = "-"
		end
		if p.cds and next(p.cds) then
			local c = {}
			for _, rid in ipairs(Util.SortedKeys(p.cds)) do
				c[#c + 1] = fmt(rid) .. "@" .. fmt(p.cds[rid])
			end
			parts[#parts + 1] = "cd[" .. table.concat(c, ",") .. "]"
		end
	end
	return table.concat(parts, "|")
end

function Store.Hash(rec)
	return Util.Hash(Store.Canonical(rec))
end

function Store.Rehash(rec)
	rec.h = Store.Hash(rec)
	return rec.h
end

-- Works on records and on digest entries ({ver, seq, h}). Returns -1, 0, 1.
function Store.CompareVersion(a, b)
	if a.ver ~= b.ver then return a.ver < b.ver and -1 or 1 end
	if a.seq ~= b.seq then return a.seq < b.seq and -1 or 1 end
	local ha, hb = a.h or 0, b.h or 0
	if ha == hb then return 0 end
	return ha < hb and -1 or 1
end

-- Gives `own` a version that is newer than both its current one and `seen`.
-- Server time normally does this by itself; seq covers same-second changes and
-- reclaiming against a copy whose version is ahead of the current time.
function Store.Bump(own, now, seen)
	local maxVer, maxSeq = own.ver or 0, own.seq or 0
	if seen and (seen.ver > maxVer or (seen.ver == maxVer and seen.seq > maxSeq)) then
		maxVer, maxSeq = seen.ver, seen.seq
	end
	if now > maxVer then
		own.ver, own.seq = now, 0
	else
		own.ver, own.seq = maxVer, maxSeq + 1
	end
	Store.Rehash(own)
end

-- Accepting relayed records ----------------------------------------------------

--[[
ctx = {
  now,
  selfGUID,
  isMember = function(guid) -> true | false | nil (roster not loaded yet)
}
Returns one of:
  "accepted"  stored as the newest known version
  "self"      a copy of the logged-in character; caller runs MergeIncomingSelf
  "older" / "same"
  "notmember", "future", "full"
]]
function Store.Accept(gd, rec, ctx, sender)
	if ctx.isMember(rec.guid) == false then
		return "notmember"
	end
	if rec.ver > ctx.now + Store.FUTURE_TOLERANCE then
		return "future"
	end
	if not rec.h then
		Store.Rehash(rec)
	end
	if rec.guid == ctx.selfGUID then
		return "self"
	end
	local cur = gd.chars[rec.guid]
	if cur then
		local c = Store.CompareVersion(rec, cur)
		if c < 0 then return "older" end
		if c == 0 then
			-- Same version: unhashed slots a 0.1.0 relay dropped from our copy
			-- may come back with this one.
			local filled = false
			if rec.loc and not cur.loc then cur.loc, filled = rec.loc, true end
			if rec.offer and not cur.offer then cur.offer, filled = rec.offer, true end
			for sl, p in pairs(rec.profs) do
				local cp = cur.profs[sl]
				if cp and p.cats and not cp.cats then cp.cats, filled = p.cats, true end
				if cp and p.trivial and not cp.trivial then cp.trivial, filled = p.trivial, true end
				if cp and p.spec and not cp.spec then cp.spec, filled = p.spec, true end
			end
			return filled and "filled" or "same"
		end
	elseif Util.Count(gd.chars) >= Store.MAX_RECORDS then
		return "full"
	end
	rec.recvAt = ctx.now
	rec.recvFrom = sender
	rec.goneSince = nil
	gd.chars[rec.guid] = rec
	return "accepted"
end

-- Owner side rules -------------------------------------------------------------

-- Creates the logged-in character's own record if it does not exist yet.
function Store.EnsureOwn(gd, guid)
	local own = gd.chars[guid]
	if not own then
		own = { guid = guid, ver = 0, seq = 0, profs = {} }
		Store.Rehash(own)
		gd.chars[guid] = own
	end
	return own
end

--[[
Diffs the live profession list (snapshot[skillLine] = {rank, maxRank}) into the
owner's record. Returns nil (no change), "minor" (rank only) or "major".
  - profession gone            -> removed (only if allowRemove; the caller confirms
                                  removals with a second snapshot, because the
                                  profession list can be empty during login)
  - new profession             -> added as "not scanned" (recipes = nil)
  - rank went down             -> unlearned and relearned: recipes reset, so stale
                                  copies in the pool can never bring them back
Returns a second value: list of skill lines that would be removed.
]]
function Store.ReconcileProfessions(own, snapshot, allowRemove)
	local kind
	local function mark(k)
		if k == "major" or kind == nil then kind = k end
	end
	local removals = {}
	for sl in pairs(own.profs) do
		if not snapshot[sl] then
			removals[#removals + 1] = sl
		end
	end
	if allowRemove then
		for _, sl in ipairs(removals) do
			own.profs[sl] = nil
			mark("major")
		end
	end
	for sl, s in pairs(snapshot) do
		local p = own.profs[sl]
		if not p then
			own.profs[sl] = { rank = s.rank, maxRank = s.maxRank, primary = s.primary or nil }
			mark("major")
		else
			if s.rank < p.rank then
				p.recipes, p.scannedAt, p.unverified, p.cds, p.spec = nil, nil, nil, nil, nil
				mark("major")
			end
			if p.rank ~= s.rank or p.maxRank ~= s.maxRank or p.primary ~= (s.primary or nil) then
				p.rank, p.maxRank, p.primary = s.rank, s.maxRank, s.primary or nil
				mark("minor")
			end
		end
	end
	return kind, removals
end

--[[
Applies a scan of the open profession window. Individual recipes are never
unlearned (only whole professions, handled above), so a scan only ever adds -
except that a complete scan replaces recipes adopted from the pool
("unverified"), which may contain stale entries.
Returns true if the record changed.
]]
function Store.ApplyScan(own, skillLine, recipes, complete, now)
	local p = own.profs[skillLine]
	if not p then return false end
	local changed = false
	if not p.recipes or (complete and p.unverified) then
		-- First scan, or a verified list replacing adopted pool data.
		p.recipes = {}
		for rid, item in pairs(recipes) do
			p.recipes[rid] = item
		end
		p.unverified = nil
		changed = true
	else
		for rid, item in pairs(recipes) do
			if p.recipes[rid] ~= item then
				p.recipes[rid] = item
				changed = true
			end
		end
	end
	if changed then
		p.scannedAt = now
	end
	return changed
end

--[[
Cooldowns of one profession, read from the open window:
observed[recipeID] = seconds remaining (0 = ready). Entries are kept once a
recipe is known to have a cooldown, so "ready" can be shown. Re-reading the
same cooldown a little later gives a slightly different readyAt; drift below
COOLDOWN_TOLERANCE is not a change. Returns true if the record changed.
]]
function Store.IsHiddenCooldown(readyAt)
	return readyAt ~= nil and readyAt >= Store.CD_HIDDEN
end

--[[
The game keeps cooldown starts in 32-bit milliseconds: a cooldown that began
before the computer's clock base comes back 2^32 ms (49.7 days) too late
(seen in game: a transmute 15 h away showed "50d"). No profession cooldown
lasts MAX_COOLDOWN, so a readyAt further away is such a value - from 0.12.0
and older, which stored it as read - and is moved back by whole wraps.
]]
Store.TIMER_WRAP = 2 ^ 32 / 1000
Store.MAX_COOLDOWN = 20 * 86400

function Store.UnwrapReadyAt(readyAt, now)
	if not readyAt or readyAt == 0 or Store.IsHiddenCooldown(readyAt) then return readyAt end
	local excess = readyAt - now - Store.MAX_COOLDOWN
	if excess <= 0 then return readyAt end
	return math.floor(readyAt - math.ceil(excess / Store.TIMER_WRAP) * Store.TIMER_WRAP)
end

-- hidden: the owner does not share the times; every observed cooldown is
-- stored as CD_HIDDEN.
function Store.ApplyCooldowns(own, skillLine, observed, now, hidden)
	local p = own.profs[skillLine]
	if not p then return false end
	local changed = false
	for rid, remaining in pairs(observed) do
		local readyAt = remaining > 0 and math.floor(now + remaining) or 0
		if hidden then readyAt = Store.CD_HIDDEN end
		local old = p.cds and p.cds[rid]
		local differs
		if old == nil or hidden or Store.IsHiddenCooldown(old) then
			differs = old ~= readyAt
		elseif readyAt == 0 then
			differs = old > now
		else
			differs = math.abs(readyAt - old) > Store.COOLDOWN_TOLERANCE
		end
		if differs then
			p.cds = p.cds or {}
			p.cds[rid] = readyAt
			changed = true
		end
	end
	return changed
end

-- Removes the cooldown entries of one profession for which
-- shouldRemove(recipeID) is true. Returns true if anything was removed.
function Store.RemoveCooldowns(own, skillLine, shouldRemove)
	local p = own.profs[skillLine]
	if not (p and p.cds) then return false end
	local doomed = {}
	for rid in pairs(p.cds) do
		if shouldRemove(rid) then doomed[#doomed + 1] = rid end
	end
	for _, rid in ipairs(doomed) do p.cds[rid] = nil end
	if not next(p.cds) then p.cds = nil end
	return #doomed > 0
end

-- Replaces every cooldown time of a record with CD_HIDDEN (the owner stopped
-- sharing them). Returns true if anything changed; the caller publishes a
-- new version.
function Store.HideCooldowns(rec)
	local changed = false
	for _, p in pairs(rec.profs) do
		for rid, readyAt in pairs(p.cds or {}) do
			if readyAt ~= Store.CD_HIDDEN then
				p.cds[rid] = Store.CD_HIDDEN
				changed = true
			end
		end
	end
	return changed
end

-- Recipe categories of one profession, read from the open window:
-- cats[recipeID] = categoryID. A complete scan replaces them; a partial one
-- adds. Only recipes of the record are kept. Returns true if anything
-- changed (the caller publishes: the categories are not hashed, but a new
-- version carries them to the guild).
function Store.ApplyCategories(own, skillLine, cats, complete)
	return Store.ApplyRecipeExtra(own, skillLine, "cats", cats, complete)
end

-- The same for any unhashed per-recipe extra of a profession ("cats",
-- "trivial").
function Store.ApplyRecipeExtra(own, skillLine, key, values, complete)
	local p = own.profs[skillLine]
	if not p or not p.recipes then return false end
	local new = {}
	for rid in pairs(p.recipes) do
		new[rid] = values[rid] or (not complete and p[key] and p[key][rid]) or nil
	end
	local old, changed = p[key] or {}, false
	for rid, v in pairs(new) do
		if old[rid] ~= v then changed = true end
	end
	for rid in pairs(old) do
		if new[rid] == nil then changed = true end
	end
	p[key] = next(new) and new or nil
	return changed
end

--[[
The specialization of one profession (spell ID, e.g. Dragonscale
Leatherworking), read from the spellbook. nil = none found: cleared only if
allowClear, because the spellbook can be incomplete while loading (the
caller confirms with a second look, like profession removals). Returns
changed, and true if a clear waits for that confirmation.
]]
function Store.ApplySpec(own, skillLine, spec, allowClear)
	local p = own.profs[skillLine]
	if not p or p.spec == spec then return false, false end
	if spec == nil and not allowClear then return false, true end
	p.spec = spec
	return true, false
end

-- Recipe changes of primary professions are published quickly ("major"),
-- secondary ones (Cooking, First Aid, Fishing, ...) are batched ("minor").
function Store.ChangeKind(prof)
	return (prof and prof.primary) and "major" or "minor"
end

-- Removes the recipes of one profession for which shouldRemove(recipeID) is
-- true. Returns true if anything was removed.
function Store.RemoveRecipes(own, skillLine, shouldRemove)
	local p = own.profs[skillLine]
	if not p or not p.recipes then return false end
	local removed = false
	local doomed = {}
	for rid in pairs(p.recipes) do
		if shouldRemove(rid) then doomed[#doomed + 1] = rid end
	end
	for _, rid in ipairs(doomed) do
		p.recipes[rid] = nil
		if p.cds then p.cds[rid] = nil end
		if p.cats then p.cats[rid] = nil end
		if p.trivial then p.trivial[rid] = nil end
		removed = true
	end
	return removed
end

-- Adds one newly learned recipe. Ignored while the profession is unscanned,
-- because a single recipe would make the profession look fully scanned.
function Store.AddLearned(own, skillLine, recipeID, itemID)
	local p = own.profs[skillLine]
	if not p or not p.recipes or p.recipes[recipeID] == itemID then
		return false
	end
	p.recipes[recipeID] = itemID
	return true
end

--[[
Called when the pool hands us a copy of our own (logged-in) character. Live
data always wins, but we adopt recipes for professions we still have and have
not scanned (lost SavedVariables, new PC). Adopted recipes are "unverified"
until the next complete scan. Copies whose rank is above our live rank are
from before an unlearn/relearn and are ignored.
Returns changed, needBump. needBump means our record must be re-published with
a version newer than the copy (owner reclaim).
]]
function Store.MergeIncomingSelf(own, incoming)
	local changed = false
	for sl, p in pairs(own.profs) do
		local ip = incoming.profs[sl]
		if ip and ip.recipes and ip.rank <= p.rank and (p.recipes == nil or p.unverified) then
			p.recipes = p.recipes or {}
			for rid, item in pairs(ip.recipes) do
				if p.recipes[rid] == nil then
					p.recipes[rid] = item
					changed = true
				end
			end
			if ip.cds and not p.cds then
				p.cds = {}
				for rid, readyAt in pairs(ip.cds) do p.cds[rid] = readyAt end
				changed = true
			end
			for _, key in ipairs({ "cats", "trivial" }) do
				if ip[key] and not p[key] then
					p[key] = {}
					for rid, v in pairs(ip[key]) do p[key][rid] = v end
				end
			end
			if changed then
				p.unverified = true
			end
		end
	end
	local needBump = changed or Store.CompareVersion(incoming, own) >= 0
	return changed, needBump
end

-- Player ID --------------------------------------------------------------------

--[[
All characters of one account in a guild carry the same random player ID, so
others can tell which characters belong to the same person (e.g. reach an
offline crafting alt through its online main). Nobody has to set anything up:
the account-wide SavedVariables know the account's characters.

A second PC (or deleted SavedVariables) starts with its own ID. Whenever a
record of one of the account's characters shows another ID, the smaller one
wins, so all copies end up with the same ID.
]]
function Store.IsValidPlayerId(id)
	return type(id) == "string" and #id == 12 and id:match("^%x+$") ~= nil
end

-- rand(lo, hi) like math.random.
function Store.NewPlayerId(rand)
	return ("%04x%04x%04x"):format(rand(0, 65535), rand(0, 65535), rand(0, 65535))
end

--[[
guids  = the account's characters with a record in this guild
extra  = optional ID seen elsewhere (a copy of the logged-in character)
newId  = function() -> fresh ID, used if nothing is known yet
Sets gd.playerId and stamps it on the records. Returns the ID and the list of
records that changed (the caller publishes them with a new version).
]]
function Store.ReconcilePlayerId(gd, guids, extra, newId)
	local best = Store.IsValidPlayerId(gd.playerId) and gd.playerId or nil
	local function consider(id)
		if Store.IsValidPlayerId(id) and (not best or id < best) then best = id end
	end
	consider(extra)
	for _, guid in ipairs(guids) do
		local rec = gd.chars[guid]
		if rec then consider(rec.player) end
	end
	best = best or newId()
	gd.playerId = best
	local stamped = {}
	for _, guid in ipairs(guids) do
		local rec = gd.chars[guid]
		if rec and rec.player ~= best then
			rec.player = best
			Store.Rehash(rec)
			stamped[#stamped + 1] = guid
		end
	end
	return best, stamped
end

-- Sets a chosen ID (account linking, see Features/Link.lua) instead of the
-- smallest one. Returns the records that changed, like ReconcilePlayerId.
function Store.SetPlayerId(gd, guids, id)
	gd.playerId = id
	local stamped = {}
	for _, guid in ipairs(guids) do
		local rec = gd.chars[guid]
		if rec and rec.player ~= id then
			rec.player = id
			Store.Rehash(rec)
			stamped[#stamped + 1] = guid
		end
	end
	return stamped
end

-- Membership -------------------------------------------------------------------

-- Hides records of characters that left the guild and deletes them after the
-- grace period. Must only run with a fully loaded roster. Returns the number
-- of records removed and the number hidden or shown again.
function Store.Prune(gd, isMember, now)
	local removed, flipped = 0, 0
	for guid, rec in pairs(gd.chars) do
		if isMember(guid) then
			if rec.goneSince then
				rec.goneSince = nil
				flipped = flipped + 1
			end
		else
			if not rec.goneSince then
				rec.goneSince = now
				flipped = flipped + 1
			end
			if now - rec.goneSince > Store.GONE_GRACE then
				gd.chars[guid] = nil
				removed = removed + 1
			end
		end
	end
	return removed, flipped
end

--[[
Data of guilds this account is no longer seen in. Every guild entry carries
seenAt (server time an own character was last in it, set by the caller for
the current guild). After GUILD_RETENTION the guild's data goes, except the
records of account characters still in that guild (accountChars[guid].
guildKey): they are owner data, only the owner can rebuild them. A guild
left with nothing is removed. Entries without seenAt (older versions) start
counting now. Returns the number of records removed.
]]
function Store.PruneGuilds(db, currentKey, now, accountChars)
	local removed = 0
	for key, gd in pairs(db.guilds) do
		if key ~= currentKey then
			if not gd.seenAt then
				gd.seenAt = now
			elseif now - gd.seenAt > Store.GUILD_RETENTION then
				for guid in pairs(gd.chars) do
					local acc = accountChars[guid]
					if not (acc and acc.guildKey == key) then
						gd.chars[guid] = nil
						removed = removed + 1
					end
				end
				if not next(gd.chars) then
					db.guilds[key] = nil
				end
			end
		end
	end
	return removed
end

--[[
Since the WoW Forever update of 2026-11-20 the client knows no realms: names
come without "-Realm" and the guild key lost its realm ("Guild-" instead of
"Guild-Realm"). The data saved under the old key moves into the new one,
once:
  records    the newer version wins; names lose the realm
  player ID  the old one stays: the guild knows the account by it and linked
             licenses share it. The account's records that got a new ID
             since are stamped back with a new version, so the guild
             learns it.
  link       partners, declined offers and a pending offer are kept
Account characters that point at the old key point at the new one. Returns
the number of records taken over.
]]
function Store.MergeRealmGuilds(db, key, now, accountChars)
	local guildName = type(key) == "string" and key:match("^(.+)%-$")
	if not guildName then return 0 end
	local prefix = guildName .. "-"
	local to = Store.GetGuild(db, key)
	local moved = 0
	for oldKey, old in pairs(db.guilds) do
		local realm = oldKey ~= key and oldKey:sub(1, #prefix) == prefix and oldKey:sub(#prefix + 1)
		if realm and realm ~= "" and not realm:find("-", 1, true) then
			for guid, rec in pairs(old.chars or {}) do
				local base = type(rec.name) == "string" and rec.name:match("^(.-)%-[^%-]+$")
				if base and base ~= "" then
					rec.name = base
					Store.Rehash(rec)
				end
				local cur = to.chars[guid]
				if not cur or Store.CompareVersion(cur, rec) < 0 then
					to.chars[guid] = rec
					moved = moved + 1
				end
			end
			local id = old.playerId
			if Store.IsValidPlayerId(id) and to.playerId ~= id then
				to.playerId = id
				for guid in pairs(accountChars) do
					local rec = to.chars[guid]
					if rec and rec.player ~= id then
						rec.player = id
						if (rec.ver or 0) > 0 then Store.Bump(rec, now) else Store.Rehash(rec) end
					end
				end
			end
			if type(old.link) == "table" then
				to.link = to.link or {}
				for _, field in ipairs({ "partners", "declined" }) do
					if type(old.link[field]) == "table" then
						to.link[field] = to.link[field] or {}
						for k, v in pairs(old.link[field]) do to.link[field][k] = v end
					end
				end
				if old.link.offerTo and not to.link.offerTo then
					to.link.offerTo, to.link.offerName = old.link.offerTo, old.link.offerName
				end
			end
			to.seenAt = math.max(to.seenAt or 0, old.seenAt or 0)
			for _, acc in pairs(accountChars) do
				if acc.guildKey == oldKey then acc.guildKey = key end
			end
			db.guilds[oldKey] = nil
		end
	end
	return moved
end

-- Visible to search and relayed to others. Version 0 is an own record still in
-- its adoption window (see Scanner); it has nothing authoritative to share yet.
function Store.IsShareable(rec, isMember)
	return rec.ver > 0 and not rec.goneSince and isMember(rec.guid) ~= false
end

-- Sync digests -----------------------------------------------------------------

function Store.BucketOf(guid)
	return Util.Hash(guid) % Store.NUM_BUCKETS + 1
end

-- Sorted digest entries of one bucket as a flat list {guid, ver, seq, h, ...}.
function Store.BucketEntries(gd, isMember, bucket)
	local guids = {}
	for guid, rec in pairs(gd.chars) do
		if Store.BucketOf(guid) == bucket and Store.IsShareable(rec, isMember) then
			guids[#guids + 1] = guid
		end
	end
	table.sort(guids)
	local flat = {}
	for _, guid in ipairs(guids) do
		local rec = gd.chars[guid]
		if not rec.h then Store.Rehash(rec) end
		flat[#flat + 1] = guid
		flat[#flat + 1] = rec.ver
		flat[#flat + 1] = rec.seq
		flat[#flat + 1] = rec.h
	end
	return flat
end

function Store.BucketHashes(gd, isMember)
	local hashes = {}
	for b = 1, Store.NUM_BUCKETS do
		local flat = Store.BucketEntries(gd, isMember, b)
		local parts = {}
		for i = 1, #flat do
			parts[i] = type(flat[i]) == "number" and fmt(flat[i]) or flat[i]
		end
		hashes[b] = Util.Hash(table.concat(parts, ":"))
	end
	return hashes
end

-- Parses a DIGEST entry list into { [guid] = {ver, seq, h} }. Returns nil if malformed.
function Store.ParseDigest(flat)
	if type(flat) ~= "table" or #flat % 4 ~= 0 or #flat > 4 * Store.MAX_RECORDS then
		return nil
	end
	local out = {}
	for i = 1, #flat, 4 do
		local guid, ver, seq, h = flat[i], flat[i + 1], flat[i + 2], flat[i + 3]
		if not Store.IsValidGUID(guid) or not Util.IsInt(ver, 0, 2 ^ 40) or not Util.IsInt(seq, 0, 2 ^ 31) or not Util.IsInt(h, 0, 2 ^ 32) then
			return nil
		end
		out[guid] = { ver = ver, seq = seq, h = h }
	end
	return out
end

-- Wire format ------------------------------------------------------------------
-- Records travel as compact arrays (CBOR handles arrays more reliably than
-- sparse integer-keyed maps):
--   { guid, name, class, level, ver, seq, player|"", profs, loc|""}
-- loc (client locale, e.g. "deDE") came after 0.1.0: it is not part of the
-- content hash, so 0.1.0 clients (which drop it) compute the same hash and
-- versions stay comparable. It changes only with a new version anyway.
-- The same holds for slot 9 of a profession: the recipe categories,
-- grouped as {categoryID, count, recipeID, ..., categoryID, count, ...},
-- and slot 10: the skill at which each recipe turns grey (sort order of the
-- profession window), one per recipe in recipe ID order, 0 = unknown, and
-- slot 11: the specialization spell (0 = none).
-- Older layout comment:
--   { guid, name, class, level, ver, seq, player|"",
--     { {sl, rank, maxRank, scannedAt, unverified(0/1), {rid, item, ...}|false, primary(0/1),
--        {rid, readyAt, ...}}, ... } }

function Store.IsValidGUID(guid)
	return type(guid) == "string" and #guid <= 40 and guid:match("^Player%-%d+%-%x+$") ~= nil
end

function Store.ToWire(rec)
	local profs = {}
	for _, sl in ipairs(Util.SortedKeys(rec.profs)) do
		local p = rec.profs[sl]
		local flat, trivial = false, {}
		if p.recipes then
			flat = {}
			local known = false
			for _, rid in ipairs(Util.SortedKeys(p.recipes)) do
				flat[#flat + 1] = rid
				flat[#flat + 1] = p.recipes[rid]
				local skill = p.trivial and p.trivial[rid]
				trivial[#trivial + 1] = skill or 0
				known = known or skill ~= nil
			end
			if not known then trivial = {} end
		end
		local cds = {}
		for _, rid in ipairs(Util.SortedKeys(p.cds or {})) do
			cds[#cds + 1] = rid
			cds[#cds + 1] = p.cds[rid]
		end
		local byCat = {}
		for _, rid in ipairs(Util.SortedKeys(p.cats or {})) do
			local cat = p.cats[rid]
			if p.recipes and p.recipes[rid] then
				byCat[cat] = byCat[cat] or {}
				table.insert(byCat[cat], rid)
			end
		end
		local cats = {}
		for _, cat in ipairs(Util.SortedKeys(byCat)) do
			cats[#cats + 1] = cat
			cats[#cats + 1] = #byCat[cat]
			for _, rid in ipairs(byCat[cat]) do cats[#cats + 1] = rid end
		end
		profs[#profs + 1] = { sl, p.rank, p.maxRank, p.scannedAt or 0, p.unverified and 1 or 0, flat, p.primary and 1 or 0, cds, cats, trivial,
			p.spec or 0 }
	end
	return { rec.guid, rec.name or "", rec.class or "", rec.level or 0, rec.ver, rec.seq, rec.player or "", profs, rec.loc or "",
		rec.offer or "" }
end

-- Recipe categories of one profession (slot 9). They are an extra: a
-- malformed list is dropped, not the record. Only recipes of the profession
-- count.
local function categoriesFromWire(flat, recipes)
	if type(flat) ~= "table" or not recipes or #flat > 3 * Store.MAX_RECIPES then return nil end
	local cats, i = {}, 1
	while i <= #flat do
		local cat, n = flat[i], flat[i + 1]
		if not Util.IsInt(cat, 1, 2 ^ 31) or not Util.IsInt(n, 1, Store.MAX_RECIPES) or i + 1 + n > #flat then return nil end
		for j = i + 2, i + 1 + n do
			local rid = flat[j]
			if not Util.IsInt(rid, 1, 2 ^ 31) then return nil end
			if recipes[rid] then cats[rid] = cat end
		end
		i = i + 2 + n
	end
	return next(cats) and cats or nil
end

-- Grey skills of one profession (slot 10), aligned with the recipes in ID
-- order. An extra like the categories: a list that does not fit is dropped.
local function trivialFromWire(flat, recipes)
	if type(flat) ~= "table" or not recipes then return nil end
	local ids = Util.SortedKeys(recipes)
	if #flat ~= #ids then return nil end
	local trivial = {}
	for i, rid in ipairs(ids) do
		local skill = flat[i]
		if not Util.IsInt(skill, 0, 10000) then return nil end
		if skill > 0 then trivial[rid] = skill end
	end
	return next(trivial) and trivial or nil
end

-- Validates untrusted input. Returns record or nil, reason.
function Store.FromWire(w)
	if type(w) ~= "table" then return nil, "not a table" end
	-- Slots 9 (client locale) and 10 (link offer, see Features/Link.lua) are
	-- not hashed: 0.1.0 clients read 8 slots and relay only those.
	local guid, name, class, level, ver, seq, player, profs, loc, offer = w[1], w[2], w[3], w[4], w[5], w[6], w[7], w[8], w[9], w[10]
	if not Store.IsValidGUID(guid) then return nil, "guid" end
	if not Util.IsString(name, 64) or not Util.IsString(class, 20) then return nil, "name/class" end
	if not Util.IsInt(level, 0, 1000) then return nil, "level" end
	if not Util.IsInt(ver, 0, 2 ^ 40) or not Util.IsInt(seq, 0, 2 ^ 31) then return nil, "version" end
	if player ~= "" and not Store.IsValidPlayerId(player) then return nil, "player" end
	if loc ~= nil and loc ~= "" and not (type(loc) == "string" and loc:match("^%a%a%a%a$")) then return nil, "loc" end
	if offer ~= nil and offer ~= "" and not Store.IsValidPlayerId(offer) then return nil, "offer" end
	if type(profs) ~= "table" or #profs > Store.MAX_PROFS then return nil, "profs" end

	local rec = {
		guid = guid, name = name, class = class, level = level, ver = ver, seq = seq,
		player = player ~= "" and player or nil, loc = (loc ~= nil and loc ~= "") and loc or nil,
		offer = (offer ~= nil and offer ~= "") and offer or nil, profs = {},
	}
	for i = 1, #profs do
		local p = profs[i]
		if type(p) ~= "table" then return nil, "prof" end
		local sl, rank, maxRank, scannedAt, unverified, flat, primary, cdFlat, catFlat, trivialFlat, spec = p[1], p[2], p[3], p[4], p[5], p[6], p[7], p[8], p[9], p[10], p[11]
		if not Util.IsInt(sl, 1, 2 ^ 31) or rec.profs[sl] then return nil, "skillLine" end
		if not Util.IsInt(rank, 0, 10000) or not Util.IsInt(maxRank, 0, 10000) then return nil, "rank" end
		if not Util.IsInt(scannedAt, 0, 2 ^ 40) or (unverified ~= 0 and unverified ~= 1) or (primary ~= 0 and primary ~= 1) then
			return nil, "prof meta"
		end
		local recipes
		if flat ~= false then
			if type(flat) ~= "table" or #flat % 2 ~= 0 or #flat > 2 * Store.MAX_RECIPES then return nil, "recipes" end
			recipes = {}
			for j = 1, #flat, 2 do
				local rid, item = flat[j], flat[j + 1]
				if not Util.IsInt(rid, 1, 2 ^ 31) or not Util.IsInt(item, 0, 2 ^ 31) then return nil, "recipe" end
				recipes[rid] = item
			end
		end
		local cds
		if cdFlat ~= nil then
			if type(cdFlat) ~= "table" or #cdFlat % 2 ~= 0 or #cdFlat > 2 * Store.MAX_COOLDOWNS then return nil, "cooldowns" end
			for j = 1, #cdFlat, 2 do
				local rid, readyAt = cdFlat[j], cdFlat[j + 1]
				if not Util.IsInt(rid, 1, 2 ^ 31) or not Util.IsInt(readyAt, 0, 2 ^ 40) then return nil, "cooldown" end
				cds = cds or {}
				cds[rid] = readyAt
			end
		end
		rec.profs[sl] = {
			cds = cds,
			cats = categoriesFromWire(catFlat, recipes),
			trivial = trivialFromWire(trivialFlat, recipes),
			-- An extra like the categories: a malformed value is dropped.
			spec = Util.IsInt(spec, 1, 2 ^ 31) and spec or nil,
			rank = rank, maxRank = maxRank,
			scannedAt = scannedAt ~= 0 and scannedAt or nil,
			unverified = unverified == 1 or nil,
			primary = primary == 1 or nil,
			recipes = recipes,
		}
	end
	Store.Rehash(rec)
	return rec
end

-- Recipe facts -----------------------------------------------------------------
-- recipeFacts[recipeID] = { item = outputItemID (0 = none), enchant = bool,
--                           reagents = { {itemID, qty, optional(0/1)}, ... } | nil, build,
--                           cat = categoryID | nil,
--                           trivial = skill at which the recipe turns grey | nil,
--                           loc = true: the reagents were read from this client,
--                           at = when remote reagents arrived (now passed in) }
-- Facts are static game data, not ownership data, so any source may fill them.
-- A local API result overrides remote values. Reagents can change with a
-- server-side update (no new client build): remote ones are replaced by newer
-- remote ones (Features/Reagents.lua asks again after a while), until this
-- client reads them itself. Facts stored by builds before 0.23 have no `loc`
-- and count as remote.

function Store.SetFact(db, recipeID, fact, isLocal, build, now)
	local cur = db.recipeFacts[recipeID]
	if not cur then
		cur = {}
		db.recipeFacts[recipeID] = cur
	end
	local changed = false
	if fact.item ~= nil and (isLocal or cur.item == nil) then
		if cur.item ~= nil and cur.item ~= fact.item and ns.Debug then
			ns.Debug("fact conflict", recipeID, cur.item, fact.item)
		end
		changed = changed or cur.item ~= fact.item
		cur.item = fact.item
	end
	if fact.enchant ~= nil and (isLocal or cur.enchant == nil) then
		cur.enchant = fact.enchant
	end
	if fact.cat ~= nil and (isLocal or cur.cat == nil) then
		changed = changed or cur.cat ~= fact.cat
		cur.cat = fact.cat
	end
	if fact.trivial ~= nil and (isLocal or cur.trivial == nil) then
		changed = changed or cur.trivial ~= fact.trivial
		cur.trivial = fact.trivial
	end
	if fact.reagents and (isLocal or not cur.loc) then
		cur.reagents = fact.reagents
		changed = true
		if isLocal then
			cur.loc, cur.at = true, nil
		elseif now then
			cur.at = now
		end
	end
	if isLocal or not cur.build then
		cur.build = build
	end
	return changed
end

-- Copies outputItemIDs, categories and grey skills carried by a record into
-- the fact cache. Returns true if a category was new.
function Store.LearnFactsFromRecord(db, rec, build)
	local newCategory = false
	for _, p in pairs(rec.profs) do
		if p.recipes then
			for rid, item in pairs(p.recipes) do
				local cur = db.recipeFacts[rid]
				if not cur or cur.item == nil then
					Store.SetFact(db, rid, { item = item }, false, build)
				end
			end
		end
		for rid, cat in pairs(p.cats or {}) do
			local cur = db.recipeFacts[rid]
			if not cur or cur.cat == nil then
				Store.SetFact(db, rid, { cat = cat }, false, build)
				newCategory = true
			end
		end
		for rid, skill in pairs(p.trivial or {}) do
			local cur = db.recipeFacts[rid]
			if not cur or cur.trivial == nil then
				Store.SetFact(db, rid, { trivial = skill }, false, build)
			end
		end
	end
	return newCategory
end

-- Recipe categories ------------------------------------------------------------
-- categories[categoryID] = { parent = categoryID | nil, order = n | nil,
--                            names = { [locale] = name } }
-- Static game data like the facts, shared separately from the records: a
-- client reads only its own language from the game (and only for its own
-- professions), the other languages come from guild members (CAT_REQ).
-- A local game result overrides; from others, the first name per language
-- counts.

Store.MAX_CATEGORY_LOCALES = 12

function Store.IsValidLocale(loc)
	return type(loc) == "string" and loc:match("^%a%a%a%a$") ~= nil
end

function Store.SetCategory(db, id, info, isLocal)
	local cur = db.categories[id]
	if not cur then
		cur = { names = {} }
		db.categories[id] = cur
	end
	local changed = false
	if info.parent ~= nil and (isLocal or cur.parent == nil) and cur.parent ~= info.parent then
		cur.parent, changed = info.parent, true
	end
	if info.order ~= nil and (isLocal or cur.order == nil) and cur.order ~= info.order then
		cur.order, changed = info.order, true
	end
	for loc, name in pairs(info.names or {}) do
		if (isLocal or cur.names[loc] == nil) and cur.names[loc] ~= name
			and (cur.names[loc] ~= nil or Util.Count(cur.names) < Store.MAX_CATEGORY_LOCALES) then
			cur.names[loc], changed = name, true
		end
	end
	return changed
end

-- Display name: own language, else English, else German, else any known one.
function Store.CategoryName(db, id, locale)
	local cat = db.categories[id]
	if not cat then return nil end
	local names = cat.names
	if names[locale] then return names[locale] end
	if names.enUS then return names.enUS end
	if names.deDE then return names.deDE end
	local locs = Util.SortedKeys(names)
	return locs[1] and names[locs[1]] or nil
end

-- Wire format: { id, parent|0, order|0, {locale, name, ...} }
function Store.CategoryToWire(id, cat)
	local names = {}
	for _, loc in ipairs(Util.SortedKeys(cat.names)) do
		names[#names + 1] = loc
		names[#names + 1] = cat.names[loc]
	end
	return { id, cat.parent or 0, cat.order or 0, names }
end

function Store.CategoryFromWire(w)
	if type(w) ~= "table" then return nil end
	local id, parent, order, flat = w[1], w[2], w[3], w[4]
	if not Util.IsInt(id, 1, 2 ^ 31) or not Util.IsInt(parent, 0, 2 ^ 31) or not Util.IsInt(order, -2 ^ 31, 2 ^ 31) then return nil end
	if type(flat) ~= "table" or #flat % 2 ~= 0 or #flat > 2 * Store.MAX_CATEGORY_LOCALES then return nil end
	local names = {}
	for i = 1, #flat, 2 do
		local loc, name = flat[i], flat[i + 1]
		if not Store.IsValidLocale(loc) or not Util.IsString(name, 80) or name == "" then return nil end
		names[loc] = name
	end
	return id, { parent = parent ~= 0 and parent or nil, order = order ~= 0 and order or nil, names = names }
end

-- Wire format of facts: { rid, item, enchant(0/1), {itemID, qty, optional, ...} }
function Store.FactToWire(rid, fact)
	local flat = {}
	for _, r in ipairs(fact.reagents or {}) do
		flat[#flat + 1] = r[1]
		flat[#flat + 1] = r[2]
		flat[#flat + 1] = r[3]
	end
	return { rid, fact.item or 0, fact.enchant and 1 or 0, flat }
end

function Store.FactFromWire(w)
	if type(w) ~= "table" then return nil end
	local rid, item, enchant, flat = w[1], w[2], w[3], w[4]
	if not Util.IsInt(rid, 1, 2 ^ 31) or not Util.IsInt(item, 0, 2 ^ 31) or (enchant ~= 0 and enchant ~= 1) then return nil end
	if type(flat) ~= "table" or #flat % 3 ~= 0 or #flat > 3 * 16 then return nil end
	local reagents = {}
	for i = 1, #flat, 3 do
		local id, qty, opt = flat[i], flat[i + 1], flat[i + 2]
		if not Util.IsInt(id, 1, 2 ^ 31) or not Util.IsInt(qty, 1, 1000) or (opt ~= 0 and opt ~= 1) then return nil end
		reagents[#reagents + 1] = { id, qty, opt }
	end
	return rid, { item = item, enchant = enchant == 1, reagents = reagents }
end
