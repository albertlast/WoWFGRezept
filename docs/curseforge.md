# CurseForge project texts (copy and paste)

Not part of the addon zip. Update the file list and the changelog with every upload.

## Project

| Field | Value |
|---|---|
| Game / type | World of Warcraft / Addons |
| Name | Guild Tradebook |
| Author | albertlast |
| Project ID | 1752487 (`## X-Curse-Project-ID` in the TOC) |
| Categories | Professions, Guild, Tooltip (whatever the form offers that fits) |
| Source / issues | https://github.com/albertlast/WoWFGRezept (public) |
| License | your choice; the form requires one ("All Rights Reserved" is allowed) |

### Summary (max. 250 characters)

Guild recipe sharing: every member who runs the addon shares their recipes, so you can search what anyone in the guild can craft, even offline. Gear upgrade finder, wishlist, !craft in guild chat. English and German.

### Description (Markdown)

```markdown
# Guild Tradebook

**Who in the guild can craft this?** Every guild member who runs Guild Tradebook shares their professions and recipes with the guild automatically, and members pass on the recipes of others. You can search everything the guild can craft, **even when the crafter is offline**.

Built for **World of Warcraft: Forever** (interface 16001). Available in English and German.

## Recipes

Every recipe the guild can craft, grouped like the profession window (profession > category). Search by recipe or item name, or filter by profession. Select a recipe to see who can craft it (online first, hover to see where they are, click to whisper) and the reagents with how many you have against how many you need; with Auctionator installed also the material cost, and at the auction house a button that searches the reagents. At a mailbox, **right-click a crafter to mail them the reagents**: the addon splits the stacks and fills in the mail, you click Send. The switch **Unknown in guild** shows the recipes nobody in the guild knows yet.

![Recipes tab](https://raw.githubusercontent.com/albertlast/WoWFGRezept/main/docs/screenshots/recipes.png)

## Upgrades

Pick an item type, a slot and the stats you care about. The addon lists craftable items by guild members that beat what you wear, with the stat gain and how many levels you still need. You can give every stat its own weight in the settings.

![Upgrades tab](https://raw.githubusercontent.com/albertlast/WoWFGRezept/main/docs/screenshots/upgrades.png)

## Wishlist

Mark the recipes you want. When a guild member who can craft one comes online, you get a chat notice and the minimap button starts to glow. Pause single wishes if you do not want to be bothered.

![Wishlist tab](https://raw.githubusercontent.com/albertlast/WoWFGRezept/main/docs/screenshots/wishlist.png)

![Glowing minimap button](https://raw.githubusercontent.com/albertlast/WoWFGRezept/main/docs/screenshots/minimap-glow.png)

## Members

See who shares what and how fresh it is. The **Professions** view shows who is close to the skill cap and which profession your guild still lacks; the **Players** view lists every player with their characters, the zone of those online and their professions in fixed columns, with skill levels, specializations (Dragonscale Leatherworking, Gnomish Engineering, ...) and crafting cooldowns (you can choose not to share yours). Cooldowns are kept up to date without opening the profession window, the Salt Shaker included. Alts are grouped under one player, and members without the addon show up with the professions the server reports.

![Members tab, Professions view](https://raw.githubusercontent.com/albertlast/WoWFGRezept/main/docs/screenshots/members-professions.png)

![Members tab, Players view](https://raw.githubusercontent.com/albertlast/WoWFGRezept/main/docs/screenshots/members-players.png)

## Tooltips

"Craftable by guild: ..." on items (not on bind-on-pickup ones, nobody could hand them over), "Known in your guild by ..." on recipes, and the professions of a guild member when you hover them. A **tooltip filter** in the settings hides basics everyone makes (First Aid and Fishing are off by default).

![Item tooltip with the guild crafters](https://raw.githubusercontent.com/albertlast/WoWFGRezept/main/docs/screenshots/item-tooltip-craftable.png)

![Player tooltip with professions](https://raw.githubusercontent.com/albertlast/WoWFGRezept/main/docs/screenshots/tooltip-player-professions.png)

## More

- **`!craft <item>` in guild chat:** the addon answers by whisper for members without the addon (can be turned off).
- **Export** of the guild data as JSON for Discord bots or spreadsheets (`/gtb export`).

## Getting started

1. Everybody in the guild installs the addon.
2. **Open each of your professions once** and click each profession tab: that is the only time the game exposes your recipe list. The addon scans and shares it. New recipes and skill-ups follow automatically.
3. Open the window with `/gtb` (or the minimap button).

## Good to know

- It only talks to guild members through addon messages; nothing leaves the game. What is shared: your characters' professions, recipes, skill levels and (optionally) cooldowns.
- A new member syncs with one online guildmate at login, not with everyone, so a big guild does not flood the chat.
- Rogue Poisons are not shared (a class skill, everyone makes their own).
- With **EllesmereUI** (Blizzard Skins+ module) the window takes your EllesmereUI theme.
- Settings: Options > AddOns > Guild Tradebook (sub-pages: stat weights, tooltip filter). `/gtb` shows all commands.

Source code and issues: https://github.com/albertlast/WoWFGRezept

Questions or bugs? Use the comments, the GitHub issues or message the author.
```

## File upload (0.27.0)

Done by the release workflow (tag `v0.27.0`); for a manual upload:

- File: `dist/GuildTradebook-0.27.0.zip` (one root folder `GuildTradebook`, matching `GuildTradebook.toc`)
- Release type: Release
- Display name: `0.27.0`
- Game version: World of Warcraft: Forever; the TOC says `## Interface: 16001`

### Changelog (Markdown)

```markdown
## 0.27.0

- "Unknown in guild": after a game update the recipe lists stay visible until the new ones have arrived from the guild. Before, every update emptied the lists of professions you do not have.
- "Unknown in guild": a line above the list says that recipe lists are being loaded and how many are left, or that nobody online can send them right now.

## 0.26.0

- Fix: whoever logged out or reloaded within about 100 seconds after installing the addon could stay without shared recipes. The next login publishes them now.
- Fix: a player outside the guild could pose as a member with a crafted addon whisper. Everyone should update for this.
- Fix: the wishlist notice also comes when a guild member who is already online learns a wished recipe.
- Upgrades tab: two-handed weapons are compared with your main hand and off hand together, and one-handed weapons are offered for the off hand if you can dual wield.
- Fix: the recipe search, "Unknown in guild" and `!craft` find umlauts and accents in either case; long `!craft` answers are not cut inside a letter.

## 0.25.0

- Members tab: the search also finds the zone an online member is in, in all three views. The tooltip in the Professions and Cooldowns views shows the zone too.

## 0.24.0

- Fix: material costs counted vials and other vendor goods sold only in stacks of 5 five times too high. A Crystal Vial now counts 5 silver, not 25.

## 0.23.0

- Fix: reagent amounts changed in game by a server update stayed on the old values. Opening the profession window or looking at a recipe now reads them again, and amounts from other guild members are refreshed from an online crafter after 6 hours.

## 0.22.0

- Recipes tab: hover over a crafter to see where they are (their zone from the guild roster).
- Members tab, Players view: the column next to the name shows the zone of online members instead of the data age.

## 0.21.0

- **Unknown in guild:** a new switch in the Recipes tab lists the recipes nobody in the guild knows yet. Open each of your professions once in the profession window; lists of other professions come from guild members running 0.21.0 or later.

## 0.20.0

- Fix: material costs use the cheaper of the vendor price Auctionator saw and the auction house price; an expensive merchant no longer inflates the cost.
- Right-click menus: whisper in the member list too; for offline members whisper and invite are greyed out.

## 0.19.0

- Much less memory churn in big guilds: in a guild of about 1000 members the addon peaked at 110 MB, now at about 24 MB. The roster is read less often and the recipe search no longer rebuilds itself on every login or logout.
- Debug command `/gtb mem`: what the addon allocates and where.

## 0.18.0

- Fix: the Salt Shaker cooldown shows only from Leatherworking 250 on.
- Cooldowns of a member online with the addon turned off show "unknown (addon off)" instead of "ready". Every addon sends a small "still here" message to the guild channel every 15 minutes for this.

## 0.17.0

- Fix: after the WoW update the guild's data seemed gone (the game no longer has realms). The data saved before is taken over; records, player ID and account links stay.

## 0.16.0

- **Search the reagents in the auction house:** with Auctionator installed and the auction house open, the "Search AH" button lets Auctionator search the recipe's reagents, with the amount you are missing. Vendor goods are left out.

## 0.15.0

- Fix: no more "No player named ..." messages when a member logs out during a larger transfer; what still waits for them is dropped.

## 0.14.0

- **Material cost with Auctionator:** with Auctionator installed, the recipe detail shows the price of each reagent, the material cost and the auction house price of the crafted item. Vendor reagents count with the full vendor price.

## 0.13.0

- Fix: crafting cooldowns no longer show about 50 days too long; values from 0.11.0 and 0.12.0 are corrected.

## 0.12.0

- Fix: "No player named ... is currently playing." no longer shows up several times in the chat after a sync partner logged out.

## 0.11.0

- **Members tab:** professions in fixed columns (skill level, then the name or specialization); details in the tooltip; a button switches to the secondary professions.
- The windows close in combat and come back after it.

## 0.10.0

- **EllesmereUI:** the window takes your EllesmereUI theme (needs its Blizzard Skins+ module; can be turned off there per addon).
- Fix: long (German) texts no longer run out of the window; checkbox labels no longer touch their box.
- The close button fits into the title bar.

## 0.9.0

- Fix: recipe items (patterns, plans, ...) no longer claim "Not known in your guild yet" when someone does know the recipe.
- Members tab: click the line of a profession not read yet to open and read it.
- Members tab: transmutes share one cooldown and are one row now.
- Safer handling of values the game hides from addons.

## 0.8.0

- Fix: a profession without a learned recipe (Fishing at skill 1) no longer stays "not scanned yet" after you open its window; it shows 0 recipes.

## 0.7.0

- Fix for the Forever launch: the Lua error "bad argument #1 to 'ipairs' (table expected, got secret)" in Roster.lua on every guild roster update. It stopped the guild sync from starting. **Please update.**

## 0.6.0

- **Reagents by mail:** at a mailbox, right-click a crafter and choose "Mail reagents": the addon splits the stacks and fills in the mail, you click Send. Nothing is attached if a reagent is missing; chat names it.
- **Specializations** (Dragonscale Leatherworking, Weaponsmith, Gnomish Engineering, ...) in the Members tab and on player tooltips.
- **Cooldowns** stay current without opening the profession window; the **Salt Shaker** is shared too.
- No "Craftable by guild" line for bind-on-pickup items.
- Right-click menus: Whisper, Invite to party, Mail reagents.
- For other addons: `GuildTradebook_BuildExport()` returns the export JSON.
```

## Deutsch

Für die Gilde und deutschsprachige Besucher; die Beschreibung kann unter den englischen Text gesetzt werden.

### Zusammenfassung (max. 250 Zeichen)

Gildenrezepte automatisch teilen: Such nach, was jeder in der Gilde herstellen kann, auch wenn er offline ist. Mit Upgrade-Finder, Wunschliste und !craft im Gildenchat. Auf Englisch und Deutsch.

### Beschreibung (Markdown)

```markdown
# Guild Tradebook

**Wer in der Gilde kann das herstellen?** Jedes Gildenmitglied mit Guild Tradebook teilt seine Berufe und Rezepte automatisch mit der Gilde, und die Mitglieder geben die Rezepte der anderen weiter. So kannst du alles durchsuchen, was die Gilde herstellen kann, **auch wenn der Hersteller offline ist**.

Gebaut für **World of Warcraft: Forever** (Interface 16001). Auf Englisch und Deutsch.

## Rezepte

Alle Rezepte, die die Gilde herstellen kann, gruppiert wie im Berufsfenster (Beruf > Kategorie). Suche nach Rezept- oder Gegenstandsnamen oder filtere nach Beruf. Ein Klick auf ein Rezept zeigt, wer es herstellt (online zuerst, mit der Maus darüber siehst du, wo sie sind, Klick zum Anflüstern) und die Materialien mit dem, was du hast, und dem, was du brauchst; mit Auctionator auch die Materialkosten und im Auktionshaus einen Button, der die Materialien sucht. Am Briefkasten **schickt ein Rechtsklick auf einen Hersteller ihm die Materialien per Post**: Das Addon teilt die Stapel und füllt den Brief aus, du klickst auf Senden. Der Schalter **In der Gilde unbekannt** zeigt die Rezepte, die in der Gilde noch niemand kennt.

![Reiter Rezepte](https://raw.githubusercontent.com/albertlast/WoWFGRezept/main/docs/screenshots/recipes.png)

## Verbesserungen

Wähle Gegenstandsart, Platz und die Werte, die dir wichtig sind. Das Addon listet herstellbare Gegenstände von Gildenmitgliedern, die besser sind als dein angelegter, mit dem Wertegewinn und den Stufen, die dir noch fehlen. In den Einstellungen bekommt jeder Wert sein eigenes Gewicht.

![Reiter Verbesserungen](https://raw.githubusercontent.com/albertlast/WoWFGRezept/main/docs/screenshots/upgrades.png)

## Wunschliste

Markiere die Rezepte, die du haben willst. Sobald ein Gildenmitglied online kommt, das eines herstellen kann, bekommst du einen Chat-Hinweis und der Minimap-Knopf beginnt zu leuchten. Einzelne Wünsche lassen sich pausieren.

![Reiter Wunschliste](https://raw.githubusercontent.com/albertlast/WoWFGRezept/main/docs/screenshots/wishlist.png)

![Leuchtender Minimap-Knopf](https://raw.githubusercontent.com/albertlast/WoWFGRezept/main/docs/screenshots/minimap-glow.png)

## Mitglieder

Wer teilt was, und wie aktuell sind die Daten? Die Ansicht **Berufe** zeigt, wer kurz vor der Maximalstufe steht und welcher Beruf in der Gilde noch fehlt; die Ansicht **Spieler** listet jeden Spieler mit seinen Charakteren, der Zone der gerade eingeloggten und den Berufen in festen Spalten, mit Skillstufen, Spezialisierungen (etwa in Lederverarbeitung, Schmiedekunst oder Ingenieurskunst) und Abklingzeiten (deine eigenen kannst du für dich behalten). Die Abklingzeiten bleiben aktuell, ohne dass du das Berufsfenster öffnest, auch die des Salzstreuers. Twinks sind unter einem Spieler zusammengefasst, und Mitglieder ohne das Addon erscheinen mit den Berufen, die der Server meldet.

![Reiter Mitglieder, Ansicht Berufe](https://raw.githubusercontent.com/albertlast/WoWFGRezept/main/docs/screenshots/members-professions.png)

![Reiter Mitglieder, Ansicht Spieler](https://raw.githubusercontent.com/albertlast/WoWFGRezept/main/docs/screenshots/members-players.png)

## Tooltips

„Herstellbar in der Gilde: …“ bei Gegenständen (nicht bei beim Aufheben gebundenen, die könnte niemand weitergeben), „In deiner Gilde bekannt bei …“ bei Rezepten und die Berufe eines Gildenmitglieds, wenn du die Maus darauf hältst. Ein **Tooltip-Filter** in den Einstellungen blendet Alltägliches aus, das jeder kann (Erste Hilfe und Angeln sind standardmäßig aus).

![Item-Tooltip mit den Herstellern der Gilde](https://raw.githubusercontent.com/albertlast/WoWFGRezept/main/docs/screenshots/item-tooltip-craftable.png)

![Spieler-Tooltip mit Berufen](https://raw.githubusercontent.com/albertlast/WoWFGRezept/main/docs/screenshots/tooltip-player-professions.png)

## Mehr

- **`!craft <Gegenstand>` im Gildenchat:** Das Addon antwortet per Flüstern für Mitglieder ohne das Addon (abschaltbar).
- **Export** der Gildendaten als JSON für Discord-Bots oder Tabellen (`/gtb export`).

## Erste Schritte

1. Alle in der Gilde installieren das Addon.
2. **Öffne jeden deiner Berufe einmal** und klicke jeden Berufsreiter an: Nur dann gibt das Spiel deine Rezeptliste frei. Das Addon liest sie und teilt sie. Neue Rezepte und Skill-ups folgen automatisch.
3. Das Fenster öffnest du mit `/gtb` (oder dem Minimap-Knopf).

## Gut zu wissen

- Das Addon spricht nur über Addon-Nachrichten mit Gildenmitgliedern; nichts verlässt das Spiel. Geteilt werden Berufe, Rezepte, Skillstufen und (optional) Abklingzeiten deiner Charaktere.
- Ein neues Mitglied gleicht sich beim Login mit einem Online-Gildenmitglied ab, nicht mit allen. Auch eine große Gilde wird nicht zugespammt.
- Schurken-Gifte werden nicht geteilt (Klassenfertigkeit, jeder macht seine eigenen).
- Mit **EllesmereUI** (Modul Blizzard Skins+) übernimmt das Fenster dein EllesmereUI-Theme.
- Einstellungen: Optionen > AddOns > Guild Tradebook (Unterseiten: Wertegewichtung, Tooltip-Filter). `/gtb` zeigt alle Befehle.

Quellcode und Fehlermeldungen: https://github.com/albertlast/WoWFGRezept

Fragen oder Fehler? Schreib einen Kommentar, ein GitHub-Issue oder melde dich beim Autor.
```

### Changelog (Markdown)

```markdown
## 0.27.0

- „In der Gilde unbekannt“: Nach einem Spielupdate bleiben die Rezeptlisten sichtbar, bis die neuen aus der Gilde da sind. Bisher leerte jedes Update die Listen der Berufe, die du nicht hast.
- „In der Gilde unbekannt“: Eine Zeile über der Liste zeigt, dass Rezeptlisten geladen werden und wie viele noch fehlen, oder dass sie gerade niemand schicken kann, der online ist.

## 0.26.0

- Fix: Wer sich innerhalb von etwa 100 Sekunden nach der Installation ausgeloggt oder neu geladen hat, konnte ohne geteilte Rezepte bleiben. Der nächste Login teilt sie jetzt.
- Fix: Ein Spieler außerhalb der Gilde konnte sich mit einer präparierten Addon-Nachricht als Mitglied ausgeben. Deshalb sollten alle aktualisieren.
- Fix: Der Wunschlisten-Hinweis kommt auch, wenn ein Gildenmitglied, das schon online ist, ein gewünschtes Rezept lernt.
- Reiter Verbesserungen: Zweihandwaffen werden mit Haupt- und Nebenhand zusammen verglichen, und Einhandwaffen werden auch für die Nebenhand angeboten, wenn du zwei Waffen tragen kannst.
- Fix: Die Rezeptsuche, „In der Gilde unbekannt“ und `!craft` unterscheiden bei Umlauten nicht mehr zwischen Groß- und Kleinschreibung; lange `!craft`-Antworten werden nicht mehr mitten im Buchstaben abgeschnitten.

## 0.25.0

- Reiter Mitglieder: Die Suche findet auch die Zone, in der ein Mitglied gerade online ist, in allen drei Ansichten. Der Tooltip in den Ansichten Berufe und Abklingzeiten zeigt die Zone jetzt auch.

## 0.24.0

- Fix: Phiolen und andere Händlerware, die es nur im 5er-Stapel gibt, zählten in den Materialkosten fünfmal zu viel. Eine Kristallphiole zählt jetzt 5 Silber statt 25.

## 0.23.0

- Fix: Reagenzmengen, die das Spiel per Server-Update geändert hat, blieben auf den alten Werten. Das Berufsfenster und das Ansehen eines Rezepts lesen sie jetzt neu ein, und Mengen von anderen Gildenmitgliedern werden nach 6 Stunden bei einem Hersteller, der online ist, aufgefrischt.

## 0.22.0

- Reiter Rezepte: Mit der Maus über einem Hersteller siehst du, wo er gerade ist (die Zone aus der Gildenliste).
- Reiter Mitglieder, Ansicht Spieler: Die Spalte neben dem Namen zeigt bei Mitgliedern, die online sind, die Zone statt des Alters der Daten.

## 0.21.0

- **In der Gilde unbekannt:** Ein neuer Schalter im Reiter Rezepte listet die Rezepte, die in der Gilde noch niemand kennt. Öffne jeden deiner Berufe einmal im Berufsfenster; die Listen anderer Berufe kommen von Gildenmitgliedern mit Version 0.21.0 oder neuer.

## 0.20.0

- Fix: Die Materialkosten nehmen den günstigeren Preis aus dem von Auctionator gesehenen Händlerpreis und dem Auktionshauspreis; ein teurer Händler treibt die Kosten nicht mehr hoch.
- Rechtsklick-Menüs: Flüstern jetzt auch in der Mitgliederliste; bei Mitgliedern, die offline sind, sind Flüstern und Einladen ausgegraut.

## 0.19.0

- Deutlich weniger Speicherverbrauch in großen Gilden: In einer Gilde mit etwa 1000 Mitgliedern lag das Addon in der Spitze bei 110 MB, jetzt bei etwa 24 MB. Das Roster wird seltener gelesen, und die Rezeptsuche baut sich nicht mehr bei jedem Ein- und Ausloggen neu auf.
- Debug-Befehl `/gtb mem`: zeigt, was das Addon wo an Speicher anlegt.

## 0.18.0

- Fix: Die Abklingzeit des Salzstreuers erscheint erst ab Lederverarbeitung 250.
- Abklingzeiten eines Mitglieds, das online ist, aber das Addon ausgeschaltet hat, zeigen „unbekannt (Addon aus)“ statt „bereit“. Dafür schickt jedes Addon alle 15 Minuten eine kleine „noch da“-Nachricht in den Gildenkanal.

## 0.17.0

- Fix: Nach dem WoW-Update schienen die Gildendaten weg (das Spiel kennt keine Realms mehr). Die zuvor gespeicherten Daten werden übernommen; Datensätze, Spieler-ID und Account-Verknüpfungen bleiben.

## 0.16.0

- **Materialien im Auktionshaus suchen:** Mit Auctionator und offenem Auktionshaus sucht der Button „Im AH suchen“ die Materialien des Rezepts in Auctionator, mit der Menge, die dir fehlt. Händlerware wird ausgelassen.

## 0.15.0

- Fix: keine „No player named ...“-Meldungen mehr, wenn sich ein Mitglied während einer größeren Übertragung ausloggt; was noch für es wartet, wird verworfen.

## 0.14.0

- **Materialkosten mit Auctionator:** Ist Auctionator installiert, zeigt das Rezept den Preis jedes Materials, die Materialkosten und den Auktionshauspreis des hergestellten Gegenstands. Händlerware zählt mit dem vollen Händlerpreis.

## 0.11.0

- **Reiter Mitglieder:** Berufe in festen Spalten (Stufe, dann Name oder Spezialisierung); Details im Tooltip; ein Knopf schaltet auf die Nebenberufe um.
- Die Fenster schließen sich im Kampf und kommen danach wieder.

## 0.10.0

- **EllesmereUI:** Das Fenster übernimmt dein EllesmereUI-Theme (braucht dessen Modul Blizzard Skins+; dort pro Addon abschaltbar).
- Korrektur: Lange (deutsche) Texte laufen nicht mehr aus dem Fenster; die Beschriftungen der Häkchen kleben nicht mehr am Kasten.
- Der Schließen-Knopf sitzt in der Titelleiste.

## 0.9.0

- Korrektur: Rezeptgegenstände (Muster, Pläne, ...) behaupten nicht mehr „In deiner Gilde noch unbekannt“, wenn jemand das Rezept kennt.
- Reiter Mitglieder: Ein Klick auf die Zeile eines noch nicht eingelesenen Berufs öffnet und liest ihn.
- Reiter Mitglieder: Transmutationen teilen sich eine Abklingzeit und sind jetzt eine Zeile.
- Sicherer Umgang mit Werten, die das Spiel vor Addons verbirgt.

## 0.8.0

- Korrektur: Ein Beruf ohne erlerntes Rezept (Angeln auf Stufe 1) bleibt nach dem Öffnen seines Fensters nicht mehr „noch nicht eingelesen“; er zeigt 0 Rezepte.

## 0.7.0

- Korrektur zum Forever-Start: Lua-Fehler „bad argument #1 to 'ipairs' (table expected, got secret)“ in Roster.lua bei jeder Aktualisierung der Gildenliste. Dadurch startete der Abgleich mit der Gilde nicht. **Bitte aktualisieren.**

## 0.6.0

- **Materialien per Post:** Am Briefkasten Rechtsklick auf einen Hersteller, „Reagenzien per Post“: Das Addon teilt die Stapel und füllt den Brief aus, du klickst auf Senden. Fehlt ein Material, wird nichts angehängt, und der Chat nennt es.
- **Spezialisierungen** (etwa in Lederverarbeitung, Schmiedekunst oder Ingenieurskunst) im Reiter Mitglieder und im Spieler-Tooltip.
- **Abklingzeiten** bleiben aktuell, ohne dass du das Berufsfenster öffnest; auch der **Salzstreuer** wird geteilt.
- Keine Zeile „Herstellbar in der Gilde“ mehr bei beim Aufheben gebundenen Gegenständen.
- Rechtsklick-Menüs: Flüstern, In Gruppe einladen, Reagenzien per Post.
- Für andere Addons: `GuildTradebook_BuildExport()` liefert das Export-JSON.
```

### Bildunterschriften für Screenshots

Die Bilder liegen in `docs/screenshots/` und sind in der Beschreibung über `raw.githubusercontent.com` eingebunden (erst nach dem Push auf `main`). Für die Galerie des Projekts (Reiter Images) werden dieselben Dateien hochgeladen.

| Datei | Deutsch | English |
|---|---|---|
| `recipes.png` | Alle Gildenrezepte, gruppiert wie im Berufsfenster, mit Herstellern und Materialien | Every guild recipe, grouped like the profession window, with crafters and reagents |
| `upgrades.png` | Herstellbare Verbesserungen für dich, mit den Stufen bis zur Nutzbarkeit | Craftable upgrades for you, with the levels until usable |
| `wishlist.png` | Wunschliste mit Pause und Entfernen | Wishlist with Pause and Remove |
| `minimap-glow.png` | Der Minimap-Knopf leuchtet, wenn ein Hersteller online kommt | The minimap button glows when a crafter comes online |
| `members-professions.png` | Berufe der Gilde mit Mitgliederzahl und höchster Stufe | Guild professions with member count and highest skill |
| `members-players.png` | Spieler mit Charakteren, Berufen und Alter der Daten | Players with characters, professions and age of the data |
| `item-tooltip-craftable.png` | „Herstellbar in der Gilde“ direkt im Item-Tooltip | "Craftable by guild" right in the item tooltip |
| `tooltip-player-professions.png` | Berufe im Spieler-Tooltip | Professions in the player tooltip |
