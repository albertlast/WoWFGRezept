# Guild Tradebook

Guild recipe sharing for **World of Warcraft: Forever** (interface 16001).

Every guild member running the addon shares their recipes automatically, and members relay the recipes of others. You can search all guild recipes, even when the crafter is offline. You can also find **gear upgrades** that guild members can craft for you.

## Screenshots

**Recipes:** every recipe the guild can craft, grouped like the profession window (profession > category, with the recipe count). Search by recipe or item name, or filter by profession. Select a recipe to see who can craft it (online first, then the most recently confirmed; click to whisper) and the reagents with how many you have against how many you need (red = missing). **Add to wishlist** puts it on your wishlist.

![Recipes tab: Camp Chair with its reagents and the guild members who craft it](docs/screenshots/recipes.png)

**Upgrades:** pick an item type, a slot and the stats you care about. The list shows craftable items that beat what you wear, with the gain (`+9`) and, for items you cannot wear yet, how many levels you still need (`in 9 levels`). The crafters are listed on the right. Bind-on-pickup items and non-upgrades can be shown, and the level range is adjustable.

![Upgrades tab: craftable leather items for Strength, with the stat gain and the crafters](docs/screenshots/upgrades.png)

**Wishlist:** the recipes you want, with the guild members who can craft each one on the right (a green marker means online). Click a wish to open the recipe. **Pause** keeps a wish on the list without notices, sound or glow; **Remove** deletes it.

![Wishlist tab: one wish with Pause and Remove buttons and its crafters](docs/screenshots/wishlist.png)

**Minimap button:** it glows when a guild member who can craft something on your wishlist comes online. Hovering shows what and who, and a click opens the Wishlist.

![Minimap button glowing yellow because a crafter of a wishlist recipe is online](docs/screenshots/minimap-glow.png)

**Members, Professions view:** one group per profession with the number of members and the highest skill in it: who is close to the cap, and which profession the guild still lacks. Secondary professions (Cooking, First Aid, Fishing) are dimmed.

![Members tab, Professions view: professions with member count and highest skill](docs/screenshots/members-professions.png)

**Members, Players view:** each player with their characters, the zone of those online (from the guild roster) and the professions in fixed columns: skill level and name, or the specialization in place of the name. A button above the list switches to the secondary professions. Recipe counts, cooldowns and `not scanned yet` are in the row's tooltip; a profession that has not been opened yet is marked with an orange `!`. Guild members without the addon are listed greyed out with the professions the server reports for them.

![Members tab, Players view: players with professions, skill levels and data age](docs/screenshots/members-players.png)

**Item tooltip:** items a guild member can craft show "Craftable by guild" with the number of crafters and who is online. Patterns and recipes show who in the guild already knows them.

![Item tooltip: Roasted Boar Meat, craftable by 6 guild members](docs/screenshots/item-tooltip-craftable.png)

**Player tooltip:** hovering a guild member, in the world or on a unit frame, adds their professions with skill levels (`Herbalism 28/75`) to the tooltip, one line per primary profession.

![Player tooltip with a profession line: Herbalism 28/75](docs/screenshots/tooltip-player-professions.png)

## Install

Copy (or link) the `GuildTradebook` folder into the game's `Interface/AddOns/` folder. During the beta, Forever installs as `World of Warcraft/_classic_beta_/` (product `wow_classic_beta`, build 1.60.x); the folder name for the live release is not known yet.

For development, link the repository folder instead of copying it (PowerShell):

```powershell
New-Item -ItemType Junction `
  -Path "<WoW folder>\_classic_beta_\Interface\AddOns\GuildTradebook" `
  -Target "<repository>\GuildTradebook"
```

Each crafter has to open the professions window once and click each profession tab. That is the only time the game exposes the recipe list.

## Usage

| Command | |
|---|---|
| `/gtb` or `/tradebook` | open the window (Recipes, Upgrades, Members) |
| `/gtb search <text>` | search recipes and items |
| `/gtb wishlist` | open your wishlist |
| `/gtb options` | open the settings (also under Options → AddOns → Guild Tradebook) |
| `/gtb minimap` | show/hide the minimap button |
| `/gtb chatbot` | toggle answering `!craft <item>` (asked in guild chat or whispered; answered by whisper) |
| `/gtb link [name]`, `/gtb unlink` | show, offer or end a link with your other license (also by right-click in the Members tab) |
| `/gtb versions` | ask the guild which addon version everyone runs; builds that can not exchange data with yours are named |
| `/gtb resync` | sync with a guild member now |
| `/gtb diag [name]` | test whether addon messages reach the guild (the server echoes them back to you); with a name, test addon whispers to that member in both name forms |
| `/gtb dump <name>` | show what is known about a character |
| `/gtb export [zip] [name]` | the guild data as JSON (for Discord bots, spreadsheets, debugging); see [Export](#export) |
| `/gtb log` | open the log (debug lines and addon messages, with times) as copyable text |
| `/gtb stats`, `/gtb debug` | diagnostics |

- **Recipes:** free-text search plus a profession filter. The list is grouped like the profession window: with "All professions" one collapsible group per profession, inside it the game's categories ("Cloaks", "Reagents", "Bags", …), each with its recipe count; with one profession just the categories. While searching every group is open; otherwise the open groups are remembered per character, and opening a recipe from another tab opens its groups. Recipes whose category is not known yet are under "Other" (data shared by 0.1.0 clients, until the crafter opens their profession window with a newer version). Category names are shown in your client's language; until someone of your language has shared it, the English or German name is used. Selecting a recipe shows the crafters (online first, then the most recently confirmed; hover for the zone an online crafter is in, click to whisper, right-click for whisper, invite and mail reagents) and the reagents. The switch **Unknown in guild** lists the recipes nobody in the guild knows yet instead, with the skill at which each turns grey. The game lists every recipe of a profession in its profession window, so open each of your professions once; lists of other professions come from guild members running 0.21 or later (a line above the list says how many are still loading, or that nobody online can send them). After a game update the previous lists stay visible until the new ones arrive.
- **Upgrades:** pick an item type (Cloth, Leather, …), a slot and your favorite stats. You get items guild members can craft that beat what you have equipped. Rings and trinkets are compared with your weaker one, and so are one-handed weapons if you can dual wield; a two-handed weapon is compared with your main hand and off hand together. Bind-on-pickup items are hidden by default, because a crafter cannot hand them over. With "levels above me", items you cannot wear yet show how far away they are ("in 4 levels"). By default every point of a favorite stat counts 1; under Options → AddOns → Guild Tradebook → Stat weights you can give each stat its own weight (0–5, per character), e.g. Agility 1.5 and Stamina 0.5. There are no built-in class values: good weights depend on class, spec and level.
- **Members:** who shares what and how fresh it is. It also lists members whose professions the server knows but who share no addon data. Specializations (Dragonscale/Elemental/Tribal Leatherworking, Armorsmith/Weaponsmith and the weapon masters, Gnomish/Goblin Engineering) are read from the spellbook, shown next to the profession and found by the search. Three views (dropdown at the top right): **Players** (each player with their characters), **Professions** (one collapsible group per profession, members by skill level: who is close to the cap, which profession is missing) and **Cooldowns** (one group per cooldown recipe: who is ready now, who is next). "Only reachable now" hides characters nobody can ask right now. The search box (top left) finds characters by name, profession or, while online, the zone they are in: in the Players view the whole player stays, in the group views a matching profession or cooldown name keeps the whole group, and a matching name opens the groups with just that character. Name click whispers, row click opens the member's recipes (filtered to the profession) or the cooldown recipe; right-click on a cooldown crafter can mail them the reagents. The view, open groups and filter are remembered per character.
- **Tooltips:** items guild members can craft show "Craftable by guild: Anna*, Bert". With more than 4 crafters it shows the count and who is online: "23 members (online: Anna, Bert, Cleo +2)". Items that bind on pickup get no such line: no crafter could hand them over. Patterns, recipes, formulas and plans show "Known in your guild by 3: …" or "Not known in your guild yet", which helps decide whether to learn one or pass it on. The match is by name. Hovering a guild member (in the world, on unit frames) shows their professions with skill levels (and specialization), one line per primary profession; the secondary ones (Cooking, First Aid, Fishing) dimmed below if turned on in the settings (off by default).
- **Minimap button:** left-click opens the window, right-click opens the settings, drag to move. It **glows** when a guild member who can craft something on your wishlist comes online; hovering shows what and who, and a click then opens the Wishlist. Once you have looked at the Wishlist tab, the glow stays off for the crafters you saw (this session) and comes back only for a new one, or one who went offline and returned; the tooltip keeps listing everyone.
- **Tooltip filter:** a sub-page under the settings lists every profession in the guild pool with its groups (the game's categories, like "Bandages" or "Cloaks"); mark what should not show "who can craft this" in item tooltips, e.g. bandages everyone makes. First Aid and Fishing are marked by default (also on a fresh install that knows no professions yet); unmark them there to see them again. A marked profession hides all its groups; clicking its check mark (marking or unmarking) clears the marks of its groups, so unmarking shows everything of it again. Applies to "Craftable by guild" and "Known in your guild" (not to the Recipes tab, `!craft` or the wishlist).
- **Settings:** under Options → AddOns. Turn the tooltip types (and secondary professions on player tooltips), `!craft` answers, wishlist notices and sound, and debug output on or off.
- **Wishlist:** add a recipe from the Recipes tab, or right-click an upgrade. When a guild member who can craft it comes online, or one who is online learns it, you get a chat notice. Each wish has a Pause button (kept on the list, greyed, no notice, sound or glow until resumed) and a Remove button.
- **Reagent check:** the recipe detail shows how many of each reagent you own (bags and bank; the bank counts after you've opened it) against what you need for 1–50 crafts, plus what's missing.
- **Recipe cost (with Auctionator):** if [Auctionator](https://www.curseforge.com/wow/addons/auctionator) is installed, each reagent shows what the needed amount costs, and below the reagents the material cost for the chosen number of crafts plus the auction house price of one crafted item. Reagents vendors sell (thread, dye, flux, vials, spices, …) count with the full vendor price, without reputation discount, so everyone sees the same cost; other items Auctionator saw at a vendor count with that price, anything else with the price of your last Auctionator scan. Optional reagents do not count. Reagents without a price are marked `?` and counted ("1 without a price"). While the auction house is open, the **Search AH** button next to the cost lets Auctionator search the reagents in its Shopping tab, with the amount you are missing; vendor goods are left out. Only Auctionator's public API is used; without Auctionator nothing changes.
- **Reagents by mail:** at an open mailbox, right-click a crafter (Recipes tab, or a cooldown in the Members tab) → "Mail reagents". The reagents for the number of crafts set in the reagent check go into a mail to them: whole stacks where they fit, the rest is split off a bigger stack into a free bag slot first; recipient, subject and text are filled in, and you send it with the mailbox's Send button (the addon never sends mail itself). All or nothing: if your bags are short of a reagent, nothing is attached and chat says what is missing. Optional reagents stay home, soulbound ones can not be mailed, one mail takes up to 12 stacks. Crafters you mailed show "reagents mailed 2h ago" for three days.
- **Reagents are clickable:** hover for the item tooltip (price addons included), shift-click to link. A reagent a guild member can craft is marked `»`; clicking it opens that recipe, and **Back** returns.
- **Cooldowns:** for recipes with a cooldown (transmutes, Mooncloth, …), crafter lists show who is ready now or when they will be. Ready crafters are listed first. Your own cooldowns stay current without the profession window: they are read at login, after a craft and after combat (the game hides them in combat), once the recipe has been seen in the window; a reading that sees no cooldown never resets a running one. The Salt Shaker's cooldown is shared too (under Leatherworking), as soon as the character owns one. Don't want to be asked? The setting "Share my cooldowns" (on by default) turned off keeps you listed as a crafter, but shown as "not shared" and never as ready, on all characters of your account.
- **Alts are grouped automatically:** the addon knows which characters you play on your account, so nobody sets a main. If a crafter is offline but the same player is online on another character, lists show "Crafty (online as Mainy)", whispers go to Mainy, the wishlist notice and the minimap glow count them as online, and the Members tab lists each player's characters together.
- **Two licenses, one player:** characters on a second WoW license (another account) can be linked. In the Members tab, right-click one of your characters on the other license → "Link with my account…"; then log in on that license and confirm the question. Both licenses then share one player ID, so the whole guild (0.1.0 clients included) groups all characters as one player. Either license can unlink alone (right-click your own characters → "Unlink other license…"), and the guild sees two players again. The offer waits in your record until the other license logs in; if only 0.1.0 clients relay it in the meantime, it arrives once both licenses are online at the same time. The guild is not told in chat; it simply sees one player. A linked character that leaves the guild drops out of the group like any former member; if it comes back, the link still holds. Links are per guild: in a new guild, link again.
- **`!craft <item>`:** members without the addon can ask who crafts something (`!herstellen` works too), in guild chat or by whispering an addon user. The answer comes as a whisper, so guild chat only shows the question. For a guild chat question exactly one addon user answers: they elect themselves with the same deterministic ranking as the sync partner. Names are searched in each client's language, so clients that find something answer first; "nobody" comes only after all of them had their turn, and names the language that was searched. Linked items (`!craft [Brown Linen Vest]`) are looked up by item ID, so they work in every language; a client of the asker's language (it calls the item by the linked name) answers first. The answering player does not see their own answer whisper (it is in `/gtb log`). Turn it off with `/gtb chatbot`.

## Export

`/gtb export` writes everything your client knows about the guild as JSON: members with professions, ranks, recipe IDs and cooldowns, members without the addon, and one table with each recipe's name, crafted item and category (names in your client's language). `/gtb export <name>` limits it to matching characters; if none matches, the previous export is kept.

- The JSON opens in the copy window (Ctrl+A, Ctrl+C) unless it is larger than 200 KB.
- `/gtb export zip [name]` shows it compressed instead: `GTB1:` followed by Base64 of the Deflate-compressed JSON, about 4× smaller (a guild with 70 members: 50 KB → 12.5 KB). The game writes raw Deflate (no zlib header), so in Python: `json.loads(zlib.decompress(base64.b64decode(text[5:]), -15))`; `tools/read_export.py` accepts a text file with it, or `-` for stdin.
- It is also kept as `GuildTradebookExport` in the SavedVariables. The game writes the file on `/reload` or logout: `WTF/Account/<ACCOUNT>/SavedVariables/GuildTradebook.lua`. `python tools/read_export.py <that file> [out.json]` takes the JSON out of it (the SavedVariables always keep the plain JSON).
- The format is described at the top of `GuildTradebook/Features/Export.lua` (`format` = 1). Only what your client has synced is in it; exporting sends nothing.
- Other addons can call `GuildTradebook_BuildExport()`: it returns the same JSON (or nil before the guild data is loaded) and leaves `GuildTradebookExport` alone. RaidTinder Companion uses it to hand the recipes to the RaidTinder bot at logout.

## How the data stays correct

Each character's data is a **record**: a full snapshot of its professions and recipes. Only the character itself (or its account, for alts) ever writes it; everyone else forwards it unchanged.

- **Versions use server time** (`GetServerTime()`, the same clock on every client), plus a sequence number and a content hash. The owner's latest change always beats an older copy, even if the owner lost their SavedVariables.
- **Profession switch:** a dropped profession is simply missing from the next snapshot, so the newer snapshot replaces every old copy. A lower rank than before means the profession was unlearned and relearned, so its recipes are reset and stale copies cannot bring them back.
- **Lost SavedVariables / new PC:** a brand-new own record is held back for up to 90 s. During that time the owner pulls its old copy from the guild and adopts the recipes for professions it still has, marked *unverified* until the next profession-window scan.
- **Owner reclaim:** if someone holds a copy of you that claims to be newer (forged, or from another PC), you re-publish with a version above it.
- **Guild membership:** records of characters not in the roster are hidden, not relayed, and deleted after 14 days. Nothing is pruned until the roster has fully loaded. Characters are keyed by GUID, so renames are handled. Data of a guild none of your characters has been in for 60 days is deleted too, except your own characters' records.
- **Player ID:** all characters of one account in the guild carry the same random ID (stored in the guild's partition of the SavedVariables, so it never links characters across guilds). A second PC starts with its own ID; as soon as a character is played on both, the smaller ID wins everywhere and the account re-publishes its alts with it.
- **Server cross-check:** the guild roster data names each member's two primary professions (the rank is always reported as 1, so it is not used). If it positively lists two other professions, a relayed profession is hidden from search; the record itself is left alone.

## Network traffic

Built for about 100 members online at once:

- An owner's change is broadcast once to the guild: recipe changes in the two primary professions within 5 s. Secondary professions (Cooking, First Aid, …) and rank-ups are batched: one message per 60 s in a small guild, longer in a busy one. The interval grows with the number of members broadcasting (up to 15 min), so the whole guild sends about 40 of these per minute however many level their professions at the same time.
- When you log in, you sync with **one** partner by whisper. You compare 16 bucket hashes and then exchange only the records that differ. If you are already up to date, that costs two small messages. A second check with another partner follows about a minute later.
- A fresh install with no known partner broadcasts one request. Peers elect a single responder by a deterministic ranking. With many records missing, half of the buckets come from that partner and the other half from a second one at the same time; records already requested are not requested again while their partner is still sending.
- Records sent in answer to a sync go out up to 16 per message, sorted by profession: Deflate then compresses the recipe lists they share (members of one profession know mostly the same recipes).
- Every 20 minutes each client re-syncs with one random partner.
- Reagents are not part of the records. They are fetched on demand from an online crafter of that recipe and cached. Recipes can change with a server-side update (no new game version), so your own client's data is read once per session where it has the recipe, and cached reagents from others are asked for again from an online crafter after 6 hours (one small whisper when you look at the recipe).
- Recipe lists for "Unknown in guild" (Recipes tab): the profession window lists every recipe of a profession, learned or not, and the account keeps that list per profession. Lists of professions you do not have are asked by whisper only while the switch is on: one profession list per answer (about 7.5 KB for 590 recipes, sent as bulk), from one online member with the profession running 0.21 or later, once per game build. Older versions ignore the two message types and are never asked; a member without the list does not answer, and the next one is asked after a minute.
- Recipe categories: the crafter's record says which category each recipe is in (an extra not counted in the hash, so 0.1.0 clients stay compatible; they drop it when relaying). Category names are game data, not part of the records: the game names a category only in the client's language and only for your own professions, so a missing name is asked once by whisper, from an online crafter of your language who has that category, or (while no name is known at all) from any crafter who has it. Names are kept account-wide. Only while the Recipes tab shows recipes without a category (copies relayed by 0.1.0) is a member running a newer version asked for them.

Messages are CBOR, compressed with Deflate and Base64-encoded (native `C_EncodingUtil`). They go through AceComm and ChatThrottleLib. The minimap button uses LibDataBroker-1.1, LibDBIcon-1.0 and LibCustomGlow-1.0, the same versions as Gargul. All libraries are included under `Libs/`.

## Development

```
lua tests/run.lua
```

This runs unit tests for the merge rules, upgrade finder tests, a UI smoke test, and a multi-client network simulation. The simulation covers split brain, partitions, lost SavedVariables, forged copies, members leaving, alts, and 100-member traffic. Any Lua 5.1–5.4 works; the addon code itself stays Lua 5.1 compatible.

```
lua tests/load.lua [addon users ...] [--minutes N] [--crafters 0.5] [--off A,B,D]
```

A load simulation of a busy launch phase (not part of the test run; 200 users take a few minutes). It plays logins, profession scans, a crafting window (skill-ups and newly learned recipes, while members without the addon ask `!craft`) and a fresh install with the real addon code, and measures guild-wide messages, the volume each client receives, answers per `!craft` question and their delay, and how long a fresh install takes. Messages queue per sender at 800 bytes/s like ChatThrottleLib (ALERT, NORMAL and BULK share the bandwidth, in 255-byte pieces) and are sized by their real encoding (CBOR, Deflate, Base64): the tests use a copy of LibDeflate (zlib license, `tests/vendor/`, not part of the addon). `--off` turns fixes off for comparison: A (rank-up interval), B (no double requests, split), D (batches).

### Sharing a build

```
python tools/package.py
```

This writes `dist/GuildTradebook-<version>.zip`.

- **Release:** set `## Version:` in the TOC to e.g. `0.1.0` (no `-dev`), commit, tag `v0.1.0`, then package. The zip carries exactly that version. After the release, set the TOC to the next `-dev` version. What changed goes into `CHANGELOG.md`.
- **Test build:** with a `-dev` version in the TOC, the zip's version names the commit (`0.2.0-d8dcb0e`); uncommitted changes are included and marked `-dirty`.

The commit time becomes the build number, so `/gtb versions` notices newer builds. The copy in the repo reports its TOC version with build 0.

Update notice: when a guildmate runs a newer release, one chat line ("Version 0.4.0 is out (you have 0.3.0).") at most once a day per account until you update; a newer release is announced right away. Only releases count; test builds and `-dev` copies are never announced, and a test build or `-dev` copy of your own counts as older than its release.

Every addon message carries the sender's version. A guildmate whose build can not exchange data with yours (another protocol, or a build from before the sender GUID) is reported once in chat instead of being silently ignored.

### To verify in game

The following were built from the `forever` API source but are not yet confirmed on a live client:

- `C_TradeSkillUI.GetAllRecipeIDs` exists; otherwise scans fall back to the filtered list and count as partial.
- It lists every recipe of the profession, not only trainer recipes (an Alchemy window listed 196, 129 of them not learned), and `GetRecipeInfo` describes unlearned ones with grey skill and category; the "Unknown in guild" lists rely on it.
- `GetRecipeSchematic(id).outputItemID` and reagents for recipes the player does not know (only used as a fallback).
- `C_Club` member `profession1ID`/`profession2ID` are skill line IDs.
- Real addon-message throughput. A fresh install pulls the whole pool from one partner, which can take a few minutes on a large guild.
