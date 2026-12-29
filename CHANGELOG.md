# Changelog

## 0.27.0 (2026-12-29)

- "Unknown in guild": after a game update the recipe lists of professions you do not have stay visible until the new ones have arrived. Before, every update emptied them, and they were only loaded once you opened the list.
- "Unknown in guild": a line above the list now says that recipe lists are being loaded from the guild and how many are left, or that nobody online can send them right now.

## 0.26.0 (2026-12-25)

- Fix: whoever logged out or reloaded within about the first 100 seconds after installing the addon could stay without shared recipes, even in later sessions, until something changed (a level, a new recipe). The next login publishes them now. After a deleted settings folder the same gap could wipe the character's recipes from the guild's data.
- Fix: a player outside the guild could pose as a member with a crafted addon whisper, so that whispers and reagent mails for that member were addressed to them. A whisper from a name the guild roster does not know no longer counts as a message from a member.
- Fix: umlauts and accents match in either case in the recipe search, "Unknown in guild", `!craft` and `/gtb export` too, not only in the Members tab ("öl" finds "Öl ...").
- Fix: long `!craft` answers are no longer cut in the middle of an umlaut.
- Fix: the wishlist notice (chat and sound) also comes when a guild member who is already online learns a wished recipe. Before, only the minimap button glowed.
- Fix: the Upgrades tab compares a two-handed weapon with your main hand and off hand together, not with the main hand alone.
- Fix: the Upgrades tab offers one-handed weapons for the off hand too if your character can dual wield.

## 0.25.0 (2026-12-16)

- Members tab: the search also finds the zone an online member is in, in all three views. In the Professions and Cooldowns views the tooltip of a member now shows the zone too. Umlauts and accents match in either case ("östliche" finds "Östliche Pestländer").

## 0.24.0 (2026-12-15)

- Fix: material costs counted the price of a whole stack for a single item when a vendor sells it only in stacks of 5. This affected all vials (a Crystal Vial counts 5 silver now, not 25), Mild Spices, Holiday Spices, Refreshing Spring Water, Ice Cold Milk and Melon Juice.

## 0.23.0 (2026-12-13)

- Fix: reagent amounts changed by a server-side update (no new game version) stayed on the old values. Opening the profession window now reads every recipe again, learned or not; looking at a recipe reads your own client's data once per session; reagents from other guild members are asked for again from an online crafter after 6 hours. Before, the first copy from the guild stayed forever.

## 0.22.0 (2026-12-11)

- Recipes tab: hovering over a crafter shows where they are (the zone from the guild roster), also for the same player's online character, plus what a click does.
- Members tab, Players view: the column next to the name shows the zone of online members instead of the data age; the tooltip no longer shows "confirmed ... ago" either.

## 0.21.0 (2026-11-28)

- **Unknown in guild:** a new switch in the Recipes tab lists the recipes nobody in the guild knows yet, with the skill at which each turns grey. The game lists every recipe of a profession in its profession window, learned or not; open each of your professions there once. The lists are kept for your whole account, so your alts' professions count too.
- Lists of professions you do not have come from guild members: while the switch is on, one online member with that profession is asked by whisper, once per game version. Only members running 0.21.0 or later can answer, older versions are never asked and notice nothing; the count of professions still without a list stands next to the switch.

## 0.20.0 (2026-11-24)

- Fix: material costs with Auctionator now take the cheaper of the vendor price Auctionator saw and the auction house price. Before, any merchant Auctionator had seen won, even one asking 50 gold for a reagent that sells for 28 silver in the auction house. Vendor goods like thread, vials or dye still count with the full vendor price.
- Right-click menus: the member list offers whisper too, and for an offline member whisper and invite show greyed out with "(offline)" instead of missing.

## 0.19.0 (2026-11-21)

- Much less memory churn in big guilds: the addon's memory no longer climbs to 100 MB and more between garbage collections. Measured in a guild of about 1000 members: from 42 MB to 2.3 MB of garbage per minute, peak from 110 MB to 24 MB. The roster is read at most every 30 seconds (logins and logouts still show at once), the server's profession data every 10 minutes, and the recipe search no longer rebuilds itself when someone comes online or goes offline. A member who left the guild disappears within 10 minutes.
- New debug command `/gtb mem`: measures what the addon allocates and where; the report also goes to the SavedVariables.

## 0.18.0 (2026-11-21)

- Fix: a Leatherworker below skill 250 who carries a Salt Shaker no longer shows a "ready" Salt Shaker cooldown; the item can only be used from 250 on.
- Cooldowns of a member who is online with the addon turned off show "unknown (addon off)" instead of "ready": without the addon, using the Salt Shaker or a transmute goes unnoticed. For this every addon sends a small "still here" message to the guild channel every 15 minutes (skipped when it sent something to the guild anyway); a member silent for 21 minutes counts as addon off. Nobody is whispered for it.

## 0.17.0 (2026-11-21)

- Fix: after the WoW update of 2026-11-20 most of the guild's data seemed gone. The game no longer has realms, so the addon saw a new guild and started from scratch. The data saved before moves over once: records, your player ID and account links stay. One updated member is enough to bring the old records back to everyone through the normal sync.

## 0.16.0 (2026-11-20)

- **Search the reagents in the auction house:** with Auctionator installed and the auction house open, a "Search AH" button next to the material cost lets Auctionator search the recipe's reagents in its Shopping tab: by exact name, with the amount you are missing. Reagents vendors sell and optional reagents are left out.

## 0.15.0 (2026-11-18)

- Fix: "No player named '...' is currently playing." could still show up many times when a member logged out while a larger transfer to them was waiting to be sent. All addon messages share one send queue, so a transfer can take minutes; the error check now goes by when each part really left, not when it was queued.
- Whispers to a member now leave one message at a time. When the first one fails because the member logged out, what still waits for them is dropped instead of being sent part by part into the void, which leaves more bandwidth for everyone else. Small messages still go before waiting bulk transfers.

## 0.14.0 (2026-11-16)

- **Material cost with Auctionator:** if Auctionator is installed, the recipe detail shows what each reagent costs for the chosen number of crafts, the material cost in total and the auction house price of one crafted item. Reagents vendors sell (thread, dye, flux, vials, spices, ...) count with the full vendor price, without reputation discount; everything else with Auctionator's last scan. Reagents without a price are marked "?". Without Auctionator nothing changes.

## 0.13.0 (2026-11-15)

- Fix: crafting cooldowns no longer show about 50 days too long (a transmute 15 hours away showed "50d"). The game reports the start of a cooldown that began before your computer was last started 49.7 days too late; the addon takes that back out. Your own wrong values are repaired with the next cooldown read, and wrong values from members on 0.11.0 or 0.12.0 are shown right.

## 0.12.0 (2026-11-14)

- Fix: "No player named '...' is currently playing." no longer shows up several times in the chat when a sync partner has just logged out. Every such error from the addon's own whispers is hidden now, not only the first. Your own whispers to other players still show it.

## 0.11.0 (2026-11-12)

- Members tab, Players view: the professions are in fixed columns now, one below the other: skill level, then the profession's name, or its specialization in its place (so two specialized professions fit). The line no longer runs out of the window. Recipe counts, specialization, "unverified", the server's "no longer learned" and the cooldowns are in the row's tooltip. A profession not scanned yet has an orange level and a "!", an unverified one a "?".
- Members tab, Players view: a button above the list switches the columns to the secondary professions (Cooking, First Aid, Fishing; one column each). The choice is remembered per character.
- Members tab: the data age is short ("9h"); "confirmed 9h ago" is in the tooltip.
- Combat: the Guild Tradebook windows close when a fight starts and come back when it ends. Opening them in a fight (minimap button, `/gtb`, the settings) waits for its end; pressing again cancels that. The game blocks some of their actions in combat.

## 0.10.0 (2026-11-10)

- EllesmereUI: with its Blizzard Skins+ module, the Guild Tradebook window takes your EllesmereUI theme (window, tabs, buttons, search boxes, dropdowns, checkboxes, scroll bars), through EllesmereUI's skinning API for other addons. It can be turned off there per addon (Blizzard Skins+ > Window Skins > Third-Party Addons). Without EllesmereUI nothing changes.
- Fix: long texts ran out of the window, mostly in German: the wishlist hint now wraps, "nothing found" messages wrap within the list, and the Upgrades status line and the crafters header are cut at the window edge.
- Fix: checkbox labels touched their box; the label of "Only reachable now" (Members tab) could run into the view dropdown.
- The close button (X) fits into the title bar instead of sticking out of the window's corner.

## 0.9.0 (2026-11-09)

- Fix: the tooltip of a recipe item (pattern, plans, schematic, ...) could say "Not known in your guild yet" although someone knows the recipe, because it compared names and the item and recipe names often differ, more so in German. A generated table (`Data/RecipeItems.lua`, `tools/recipe_items.py`) now names the exact recipe of each item. An item newer than the table still gets "Known in your guild by ..." through its name, and no claim otherwise.
- Members tab: a profession not read yet appears as a line at the top. Click it to open the profession window and read it, without looking for the profession in your spellbook.
- Members tab: transmutes share one cooldown, so they are one row now instead of one row per transmute. The mail menu still lists each of them.
- The check for values the game hides from addons (secret values) can no longer raise an error itself, and uses the game's other check if the first one is not usable.

## 0.8.0 (2026-11-07)

- Fix: a profession without a learned recipe (Fishing at skill 1: the game lists only recipes you learn later) stayed "not scanned yet" in the Members tab, also after opening its window. It now counts as scanned, with 0 recipes. Two reads a second apart in the same window must agree, and an empty read never replaces recipes already known.

## 0.7.0 (2026-11-05)

- Fix: Lua error "bad argument #1 to 'ipairs' (table expected, got secret)" in Roster.lua, on every guild roster update since the Forever launch. The game sometimes hides the guild's club member list from addons (a secret value). The error stopped the roster update, so the sync could not start. Now the addon keeps the last list it could read, and a hidden entry counts as unknown. If that check fails anyway, the roster update still finishes.

## 0.6.0 (2026-11-01)

- Reagents by mail: at an open mailbox, right-click a crafter (Recipes tab, or a cooldown in the Members tab) → "Mail reagents". The addon puts the reagents for the number of crafts set in the reagent check into a mail to them: whole stacks where they fit, the rest split off a bigger stack into a free bag slot first; recipient, subject and text are filled in. You send it with the mailbox's Send button. All or nothing: if your bags are short of any reagent, nothing is attached and chat names what is missing (optional reagents stay home; more than 12 stacks do not fit one mail). Crafters you mailed show "reagents mailed 2h ago" for three days.
- Specializations (Dragonscale/Elemental/Tribal Leatherworking, Armorsmith/Weaponsmith and the weapon masters, Gnomish/Goblin Engineering) are read from the spellbook and shared: in the Members tab (both views, and its search), on player tooltips and in the export (`spec`, `specName`). Older versions pass records on without it; the next copy from a newer client brings it back.
- Cooldowns stay up to date without the profession window: the cooldowns of your own cooldown recipes are read at login, after a craft and after combat (the game hides them in combat). A reading that sees no cooldown never resets a running one. Each cooldown recipe has to have been seen once in the profession window.
- Salt Shaker: its cooldown is shared like a profession cooldown (Leatherworking), as soon as the character owns one. It shows in the Members tab's Cooldowns view.
- Item tooltips no longer show "Craftable by guild" for items that bind on pickup: no crafter could hand them over.
- Right-click menus: a crafter in the Recipes tab offers Whisper, Invite to party and Mail reagents; a member in the Members tab offers Invite to party (the online character, or the same player's online one).
- For other addons: `GuildTradebook_BuildExport()` returns the export JSON (as `/gtb export`, without the window and without overwriting `GuildTradebookExport`). RaidTinder Companion uses it to bring the guild's recipes to the RaidTinder bot at logout.

- The TOC carries the CurseForge project ID (`X-Curse-Project-ID`), so the CurseForge app recognizes the addon.
- Release pipeline: pushing a tag `vX.Y.Z` runs the tests, builds the zip with `tools/package.py`, creates the GitHub release and uploads to CurseForge (`.github/workflows/release.yml`).

## 0.5.0 (2026-10-18)

- Tooltip filter: a new settings sub-page ("Tooltip filter") lists all professions of the guild pool with their groups (categories) as an open/close tree. Mark a profession or a group and item tooltips no longer show who can craft it ("Craftable by guild", "Known in your guild"), e.g. First Aid bandages that everyone makes. First Aid and Fishing are hidden by default (from the first start, before any profession is known); unmark them to see them again. A marked profession hides all its groups; clicking its check mark (marking or unmarking) clears the marks of its groups, so unmarking shows everything of it again. "Show everything" resets all. The Recipes tab, `!craft` and the wishlist are not affected.
- Item tooltips ("Craftable by guild", "Known in your guild by"): every person is listed once. Before, two characters of the same player (you and your alt, or an online character and its offline alt shown as "Alt (Main)") were two entries and counted as two members. Now the one you can reach best is shown: you, else the online one, else the one reachable through another online character.

- Minimap glow means "something new": opening the Wishlist tab counts the crafters online now as seen, and the glow comes back only for a crafter you have not seen yet this session (or one who went offline and returned). The tooltip still lists everyone online for your wishes.
- Wishlist: each wish has Pause and Remove buttons between the name and the crafters. A paused wish stays on the list (greyed) but gives no chat notice, sound or glow until you resume it; right-click no longer removes a wish.

## 0.4.0 (2026-10-12)

- Update notice: when a guild member runs a newer release, one quiet chat line ("Version 0.4.0 is out (you have 0.3.0).") at most once a day per account until you update (a newer release is announced right away), instead of "X uses a newer Guild Tradebook" in every session. Only releases count: test builds (`0.4.0-d8dcb0e`) and development copies (`-dev`) are never announced.
- Recipes tab: inside each category the recipes are in the order of the profession window, highest first, instead of A-Z. The game gives addons the skill at which a recipe turns grey (the window sorts by it), not the skill needed to learn it; crafters share it with their record once they open the profession window with 0.4.0. Recipes whose value is not known yet follow A-Z; search results stay A-Z. The export lists it as `greyAt`.
- Fix: Lua error "attempted to index a table that cannot be indexed with secret keys" on player tooltips. The client hides some values from addons in certain situations ("secret values", here the player GUID of a world tooltip); the tooltips, chat, system and addon message handlers now skip them. The player tooltip checks the unit token as well, and checks before any other use of the value.

## 0.3.0 (2026-10-11)

- The settings window is opened with the game's own C_SettingsUtil.OpenSettingsPanel (/gtb options, minimap button). Opened with Settings.OpenToCategory, it could block protected settings later in the session (reported: choosing the voice chat service showed "GuildTradebook was blocked").
- Fix: right after crafting, every recipe in the window reports the global cooldown (1-2 s), and the addon took that for a recipe cooldown: whole professions then showed "ready" for recipes without any cooldown. A recipe now counts as a cooldown recipe only with at least 60 s remaining (or charges); the false entries disappear the next time the owner opens that profession window.
- Less traffic in big, busy guilds (measured with a new load simulation): rank-ups are batched longer the more members broadcast (the guild sends about 40 per minute however many craft); a fresh install takes half the records from a second partner at the same time and never requests a record twice; records sent in a sync go up to 16 per message, sorted by profession, so they compress far better.
- Rogue Poisons are no longer shared: they are a class skill the game lists among the professions, only rogues use poisons and every rogue makes their own. A rogue's record drops them at the next profession check; records from older versions that still carry them are not shown (search, tooltips, Members tab, export).
- Fix: the server check of primary professions could hide a profession the owner marks as not primary (it hit Poisons). Only professions marked primary are compared with the server now.
- `/gtb export [name]`: the guild data as JSON (copy window, and `GuildTradebookExport` in the SavedVariables; `tools/read_export.py` reads it from the file), e.g. for a Discord bot. `/gtb export zip` shows it compressed (`GTB1:` + Base64 of Deflate, about 4× smaller).

## 0.2.0 (2026-10-10)

- Stat weights for the Upgrades tab (settings sub-page, per character, default 1 for every stat): the gain is the weighted sum of the favorite stats.
- Upgrades list: the item level difference is no longer shown (fewer numbers); items above your level show how far away they are ("in 4 levels").
- Recipes tab grouped like the profession window: collapsible profession groups with the game's categories inside ("Cloaks", "Reagents", …) and recipe counts; open groups remembered per character, all open while searching. Crafters share which category each recipe is in; category names come in your language once a guild member of your language has shared them, the English or German name until then.
- `!craft` in mixed-language guilds: item names are searched in each client's own language. Clients that find something answer first (in the order of clients with the same language); "nobody" is only answered once no client found anything, and names the language that was searched. A whispered question that finds nothing suggests asking in guild chat.
- `!craft` understands linked items and recipes (up to three per question): looked up by ID, so they work in every client language. A client that calls the item by the linked name (the asker's language) answers first; otherwise one client of another language answers after a short wait. The answer uses the linked name.
- Minimap button glow works on Forever: it was never shown (the embedded glow library was looked up by the wrong name, and the Forever client lacks a function its animation uses).
- Wishlist notice and minimap glow react within seconds: guild members logging in or out are taken from the "has come online" / "has gone offline" messages instead of waiting for the next roster refresh (up to two minutes), and the notice also follows synced data (it could lag the glow).
- Wishlist sound plays on the master channel, also for the summary after login; a sound that does not play is logged.
- Members who went offline while the guild roster still shows them online: one failed whisper marks them offline for 10 minutes (or until the roster shows a relog), the sync moves on to the next partner at once instead of waiting 10 seconds, and further whispers to them are skipped. A message from a member counts as proof they are online. Elections keep using the online state every client sees alike.
- Data of guilds none of your characters has been seen in for 60 days is removed (your own characters' records stay).
- Link two WoW licenses of one person: right-click a character in the Members tab ("Link with my account…"), confirm on the other license. The guild then sees one player (0.1.0 clients too); either side can unlink alone. A declined offer is not asked again. A linked character that leaves the guild drops out of the group; coming back, it is linked again. `/gtb link [name]`, `/gtb unlink`.
- Setting "Share my cooldowns" (default on): off, guild members still see that you have a cooldown recipe, but never as ready ("not shared"; 0.1.0 clients see a time far in the future). Turned on again, the real times return with the next look at the profession window.
- Members tab views: Players (as before), Professions (collapsible groups by profession, members by skill level) and Cooldowns (collapsible groups by cooldown recipe, ready crafters first, next one with time), plus an "Only reachable now" filter; remembered per character. A search box finds characters by name or profession in every view; the stats line above the list is shorter.
- Player tooltips show a guild member's professions and skill levels (one line per primary profession). Can be turned off in the settings ("Professions on player tooltips"); secondary professions are a separate setting, off by default.
- Records carry the owner's client language (not part of the content hash, so 0.1.0 clients stay compatible).

## 0.1.0 (2026-10-09)

First release for the guild.

**Sharing**
- Recipes of every profession with a crafting window (primary and secondary) are shared automatically inside the guild, including the recipes of offline members, relayed by others.
- Each crafter opens the professions window once and clicks each profession tab; new recipes are picked up when learned.
- Cooldowns (transmutes, Mooncloth, …) are shared too: crafter lists show who is ready.
- Characters of one account are grouped automatically. An offline crafter whose player is online on another character is shown as "online as …", and whispers go to the online character.

**Finding**
- Recipes tab: search by name, filter by profession or crafter, reagents with what you own and what is missing, crafters with online state.
- Upgrades tab: craftable items that beat your equipped gear in your favorite stats.
- Wishlist with a notice and a glowing minimap button when someone who can craft it comes online.
- Tooltips: "Craftable by guild" on items, "Known in your guild by …" on recipes and patterns.
- `!craft <item>` for members without the addon, asked in guild chat or by whisper; exactly one addon user answers, by whisper.

**Tools**
- `/gtb versions` shows which version each guild member runs; outdated builds are named.
- `/gtb diag` tests whether addon messages reach the guild; `/gtb log` shows a copyable log.

**Forever specifics**
- Character names with a surname ("First Last") are handled everywhere; whispers go to the name without the own realm.
