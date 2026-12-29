--[[
Smoke test for the UI files: loads them into a simulated client with mock
frames, opens every tab, renders list rows and runs the tooltip hook. It does
not check layout (that needs the game), only that the code paths run.
]]
local H = ...
local test, eq, truthy, falsy = H.test, H.eq, H.truthy, H.falsy

-- Callable, indexable placeholder for any widget API we do not model.
local mockMeta = {}
local function mock()
	return setmetatable({}, mockMeta)
end
mockMeta.__index = function() return mock() end
mockMeta.__call = function() return mock() end

local function uiEnv(client)
	local env = client.env
	local frames = {}
	local tooltipHooks, unitHooks = {}, {}
	local lists = {}

	env.UIParent = mock()
	env.UISpecialFrames = {}
	env.tinsert = table.insert
	env.GameTooltip = mock()
	env.ItemRefTooltip = mock()
	env.GameTooltip_Hide = function() end
	env.ScrollBoxConstants = { RetainScrollPosition = 1 }
	env.CreateDataProvider = function(items) return items end
	env.CreateScrollBoxListLinearView = function()
		local view = mock()
		rawset(view, "SetElementInitializer", function(self, _, fn) rawset(self, "init", fn) end)
		return view
	end
	env.ScrollUtil = {
		InitScrollBoxListWithScrollBar = function(box, _, view) rawset(box, "view", view) end,
	}
	env.CreateFrame = function(frameType, name, _, template)
		local f = mock()
		if template == "WowScrollBoxList" then
			rawset(f, "SetDataProvider", function(self, items)
				rawset(self, "items", items)
				for _, item in ipairs(items) do
					local row = mock()
					rawget(self, "view").init(row, item)
				end
			end)
			table.insert(lists, f)
		elseif frameType == "DropdownButton" then
			rawset(f, "SetupMenu", function(self, gen)
				rawset(self, "gen", gen)
				local root = mock()
				rawset(root, "CreateRadio", function(_, _, isSelected) isSelected() end)
				rawset(root, "CreateCheckbox", function(_, _, isChecked) isChecked() end)
				gen(self, root)
			end)
		elseif template == "SearchBoxTemplate" then
			local text = ""
			rawset(f, "SetText", function(_, t) text = t end)
			rawset(f, "GetText", function() return text end)
			rawset(f, "HookScript", function(self, _, fn) rawset(self, "onTextChanged", fn) end)
			-- Recipes tab first, then the Members tab.
			env.searchBoxes = env.searchBoxes or {}
			env.searchBoxes[#env.searchBoxes + 1] = f
			env.searchBox = env.searchBox or f
		elseif frameType == "CheckButton" then
			rawset(f, "GetChecked", function() return false end)
		end
		rawset(f, "IsShown", function() return true end)
		rawset(f, "IsVisible", function() return true end)
		if name then env[name] = f end
		table.insert(frames, f)
		return f
	end
	env.TooltipDataProcessor = {
		AddTooltipPostCall = function(kind, fn)
			table.insert(kind == 2 and unitHooks or tooltipHooks, fn)
		end,
	}
	env.Enum.TooltipDataType = { Item = 0, Unit = 2 }
	env.C_Spell = { GetSpellName = function(id) return "Recipe " .. id end }
	env.C_Item = {
		GetItemInfo = function(id)
			if type(id) ~= "number" then return nil end
			-- Recipe items (class 9): known pattern, unknown pattern, class book.
			local recipes = { [9001] = { "Pattern: Recipe 3914", 2 }, [9002] = { "Pattern: Unknown Robe", 2 }, [9003] = { "Book: Frostbolt", 0 },
				[9004] = { "Recipe: Worded Differently", 2 }, [9005] = { "Recipe: Recipe 3914", 2 } }
			if recipes[id] then
				return recipes[id][1], "|Hitem:" .. id .. "|h[x]|h", 2, 25, 20, "Recipe", "Tailoring", 1, "", 1, 0, 9, recipes[id][2], 1
			end
			return "Item " .. id, "|Hitem:" .. id .. "|h[Item " .. id .. "]|h", 2, 25, 20, "Armor", "Cloth", 1,
				"INVTYPE_CHEST", 1, 0, 4, 1, 2
		end,
		GetItemStats = function() return { ITEM_MOD_INTELLECT_SHORT = 7 } end,
		GetItemIconByID = function() return 1 end,
		GetItemNameByID = function(id) return "Item " .. id end,
		RequestLoadItemDataByID = function() end,
		GetDetailedItemLevelInfo = function() return 25 end,
		GetItemCount = function() return 1 end,
	}
	env.GetInventoryItemLink = function() return nil end
	env.Minimap = setmetatable({
		GetWidth = function() return 140 end,
		GetHeight = function() return 140 end,
		GetCenter = function() return 500, 500 end,
		GetEffectiveScale = function() return 1 end,
	}, mockMeta)
	local registered = {}
	env.Settings = {
		RegisterVerticalLayoutCategory = function(name)
			return { name = name, GetID = function() return 42 end }
		end,
		RegisterAddOnSetting = function(_, variable, key, tbl, varType, name, default)
			local setting = { variable = variable, key = key, tbl = tbl, varType = varType, name = name, default = default }
			function setting:SetValueChangedCallback(fn) self.onChange = fn end
			table.insert(registered, setting)
			return setting
		end,
		CreateCheckbox = function() end,
		RegisterVerticalLayoutSubcategory = function(parent, name)
			registered.sub = { name = name, parent = parent }
			return registered.sub
		end,
		CreateSliderOptions = function(min, max, step) return { min = min, max = max, step = step } end,
		CreateSlider = function(_, setting, options) setting.slider = options end,
		RegisterCanvasLayoutSubcategory = function(parent, frame, name)
			registered.canvas = { parent = parent, frame = frame, name = name }
			return registered.canvas
		end,
		RegisterAddOnCategory = function(category) registered.category = category end,
		OpenToCategory = function(id) registered.opened = id end,
	}
	env.ITEM_MOD_INTELLECT_SHORT = "Intellect"
	env.CHESTSLOT = "Chest"
	for _, file in ipairs({ "UI/Skin.lua", "UI/Widgets.lua", "UI/Main.lua", "UI/SearchTab.lua", "UI/UpgradeTab.lua", "UI/WishlistTab.lua", "UI/MembersTab.lua", "UI/Tooltip.lua", "UI/FilterPage.lua", "UI/Settings.lua", "UI/MinimapButton.lua" }) do
		local chunk = assert(loadfile(H.ADDON_DIR .. file, "t", env))
		chunk("GuildTradebook", client.ns)
	end
	return { lists = lists, tooltipHooks = tooltipHooks, unitHooks = unitHooks, settings = registered }
end

print("UI smoke")

test("tabs, rows and tooltip run against real pool data", function()
	math.randomseed(1)
	local world = H.NewWorld()
	local a = world:AddChar({ guid = "Player-1-00000001", name = "Anna",
		profs = { [197] = { rank = 150, maxRank = 300, name = "Tailoring", recipes = { [3914] = 2568, [3915] = 2569 } } } })
	local b = world:AddChar({ guid = "Player-1-00000002", name = "Bert" })
	world:Login(b.guid)
	local ca = world:Login(a.guid)
	world:Run(60)
	ca:OpenTradeSkill(197)
	world:Run(120)

	local cb = world.online[b.guid]
	local ui = uiEnv(cb)
	local UI = cb.ns.UI

	-- Recipe rows of the Recipes tab list (without group rows).
	local function recipeRows()
		local n = 0
		for _, item in ipairs(ui.lists[1].items) do
			if item.kind ~= "group" then n = n + 1 end
		end
		return n
	end
	UI.Show("search", "recipe")
	eq(recipeRows(), 2, "search found both recipes")
	eq(ui.lists[1].items[1].kind, "group", "under their profession")
	-- Reagents known (as after a FACT answer): rows render with tooltips.
	cb.env.GuildTradebookDB.recipeFacts[3914].reagents = { { 2589, 2, 0 }, { 2320, 1, 1 } }
	cb.ns.UI.ShowRecipe(3914)
	-- With Auctionator: prices per reagent and the cost lines.
	cb.env.Auctionator = { API = { v1 = {
		GetVendorPriceByItemID = function(_, id) return id == 2320 and 10 or nil end,
		GetAuctionPriceByItemID = function(_, id) return id == 2589 and 1500 or nil end,
	} } }
	truthy(cb.ns.Prices.Available())
	cb.ns.UI.ShowRecipe(3914)
	-- Auction house open: the search button with the reagent that is no
	-- vendor good.
	local searched
	cb.env.Auctionator.API.v1.MultiSearchAdvanced = function(_, terms) searched = terms end
	cb.env.AuctionFrame = { IsShown = function() return true end }
	cb.ns.UI.ShowRecipe(3914)
	local button = cb.ns.UI.RecipeSearchButton()
	eq(#button.terms, 1)
	eq(button.terms[1].searchString, "Item 2589")
	truthy(cb.ns.Prices.Search(button.terms))
	eq(searched[1].searchString, "Item 2589")
	cb.env.AuctionFrame = nil
	cb.ns.UI.ShowRecipe(3914)
	eq(#button.terms, 0, "auction house closed: no button")
	cb.env.Auctionator.API.v1.GetVendorPriceByItemID = function() return nil end
	cb.env.Auctionator.API.v1.GetAuctionPriceByItemID = function() return nil end
	cb.ns.UI.ShowRecipe(3914) -- no prices yet
	cb.env.Auctionator = nil
	cb.ns.UI.ShowRecipe(3914)
	cb.ns.Wishlist.Toggle(3914)
	UI.Show("wishlist")
	cb.ns.Wishlist.SetPaused(3914, true) -- greyed row
	UI.Show("wishlist")
	cb.ns.Wishlist.SetPaused(3914, false)
	UI.Show("upgrades")
	UI.Show("members")
	UI.Toggle()
	UI.Toggle()
	eq(#cb.ns.Skin.queue, 0, "no EllesmereUI: nothing queued")
	falsy(cb.ns.Skin.Active())

	local rendered = 0
	for _, list in ipairs(ui.lists) do
		rendered = rendered + #(rawget(list, "items") or {})
	end
	truthy(rendered >= 4, "rows rendered: " .. rendered)

	-- Copyable log window (twice: created once, then reused).
	cb.ns.Widgets.ShowText("log", "a |cffff0000red|r line")
	cb.ns.Widgets.ShowText("log", "again")
	truthy(cb.ns.Widgets.textFrame, "log window created")
	local registered = 0
	for _, name in ipairs(cb.env.UISpecialFrames) do
		if name == "GuildTradebookTextFrame" then registered = registered + 1 end
	end
	eq(registered, 1, "Esc closes it, registered once")

	cb.ns.Tooltip.Start()
	local lines = {}
	local tooltip = setmetatable({ AddLine = function(_, text) table.insert(lines, text) end }, mockMeta)
	cb.env.GameTooltip = tooltip
	for _, hook in ipairs(ui.tooltipHooks) do
		hook(tooltip, { id = 2568 })
	end
	truthy(lines[1] and lines[1]:find("Anna"), "tooltip names the crafter: " .. tostring(lines[1]))

	local function linesFor(itemID)
		lines = {}
		for _, hook in ipairs(ui.tooltipHooks) do hook(tooltip, { id = itemID }) end
		return lines
	end
	local known = linesFor(9001)
	truthy(known[1] and known[1]:find("Known in your guild by 1:", 1, true) and known[1]:find("Anna"), "known pattern: " .. tostring(known[1]))
	eq(#linesFor(9002), 0, "not in the table, name finds nothing: no claim either way")
	cb.ns.RecipeItems[9002] = 99999
	eq(linesFor(9002)[1], "Not known in your guild yet")
	cb.ns.RecipeItems[9004] = 3914
	truthy((linesFor(9004)[1] or ""):find("Known in your guild by 1:", 1, true), "the table, whatever the item is called")
	cb.ns.RecipeItems[9005] = 99999
	eq(linesFor(9005)[1], "Not known in your guild yet", "the table beats a recipe that has the same name")
	eq(#linesFor(9003), 0, "class books are not profession recipes")
	-- Bind on pickup: no "Craftable by guild" line (no crafter can hand it over).
	local getInfo = cb.env.C_Item.GetItemInfo
	cb.env.C_Item.GetItemInfo = function(id)
		if id == 2568 then
			return "Item 2568", "|Hitem:2568|h[Item 2568]|h", 2, 25, 20, "Armor", "Cloth", 1, "INVTYPE_CHEST", 1, 0, 4, 1, 1
		end
		return getInfo(id)
	end
	eq(#linesFor(2568), 0, "bind on pickup: no crafters line")
	cb.env.C_Item.GetItemInfo = getInfo
	truthy(#linesFor(2568) > 0, "bind on equip: the line is back")

	-- Specialization: in the Members tab (and its search) and on player tooltips.
	local annaRec = cb.ns.GetGuildData().chars["Player-1-00000001"]
	annaRec.profs[197].spec = 26797
	local annaRow = cb.ns.MembersView.Rows("players", false, {}, "recipe 26797")
	eq(#annaRow, 1, "found by the specialization's name")
	-- The specialization replaces the profession's name in its column.
	local annaCells = annaRow[1].cells
	local specCell
	for _, cell in ipairs(annaCells.primary) do
		if cell.name:find("Recipe 26797", 1, true) then specCell = cell end
	end
	truthy(specCell and specCell.rank == "150/300", "specialization column")
	truthy(table.concat(annaRow[1].details, "\n"):find("150/300 - |cff66ccffRecipe 26797", 1, true), "tooltip: profession and specialization")
	-- Worst case: two specialized primary professions, both in their own column.
	annaRec.profs[164] = { rank = 300, maxRank = 300, primary = true, spec = 9787, recipes = {} }
	annaCells = cb.ns.MembersView.ProfessionCells(annaRec)
	local specs = 0
	for i = 1, 2 do
		local name = annaCells.primary[i] and annaCells.primary[i].name or ""
		if name:find("Recipe 26797", 1, true) or name:find("Recipe 9787", 1, true) then specs = specs + 1 end
	end
	eq(specs, 2, "both specializations shown")
	-- Secondary professions: fixed columns by skill line; not scanned gets the marker.
	annaRec.profs[185] = { rank = 288, maxRank = 300, primary = false }
	annaCells = cb.ns.MembersView.ProfessionCells(annaRec)
	truthy(annaCells.secondary[185] and annaCells.secondary[185].rank:find("288/300", 1, true), "cooking column")
	truthy(annaCells.secondary[185].mark:find("!", 1, true), "not scanned: marker")
	for _, cell in ipairs(annaCells.primary) do
		falsy(cell.rank:find("288", 1, true), "cooking is not a primary column")
	end
	-- The switch renders the secondary columns.
	local MS = cb.ns.MembersView.Settings()
	MS.secondary = true
	cb.ns.MembersView.Toggle("none")
	MS.secondary, MS.open.none = false, nil
	annaRec.profs[164], annaRec.profs[185] = nil, nil
	lines = {}
	for _, hook in ipairs(ui.unitHooks) do hook(tooltip, { guid = "Player-1-00000001" }) end
	truthy(lines[1] and lines[1]:find("150/300 (Recipe 26797)", 1, true), "player tooltip: " .. tostring(lines[1]))
	annaRec.profs[197].spec = nil

	-- Right-click menus: a disabled entry stays visible but can not be clicked.
	local made = {}
	cb.env.MenuUtil = { CreateContextMenu = function(_, generate)
		local root = { CreateTitle = function(_, text) made.title = text end }
		function root:CreateButton(label)
			local button = { label = label }
			function button:SetEnabled(on) self.enabled = on end
			made[#made + 1] = button
			return button
		end
		generate(nil, root)
	end }
	cb.ns.Widgets.OpenMenu({}, "Anna", { { "Whisper", function() end }, cb.ns.Mail.MenuItem(cb.ns.Index.Crafters(3914)[1], 3914, 2) })
	eq(made.title, "Anna")
	eq(#made, 2)
	eq(made[1].enabled, nil)
	eq(made[2].enabled, false, "mail entry disabled without a mailbox")
	truthy(made[2].label:find("2 craft", 1, true), made[2].label)
	cb.env.MenuUtil = nil
	cb.env.GuildTradebookDB.options.tooltipRecipes = false
	eq(#linesFor(9002), 0, "option off")
	cb.env.GuildTradebookDB.options.tooltipRecipes = true

	-- Player tooltips: a guild member's professions, primary first.
	local function unitLines(guid)
		lines = {}
		for _, hook in ipairs(ui.unitHooks) do hook(tooltip, { guid = guid }) end
		return lines
	end
	local anna = unitLines("Player-1-00000001")
	truthy(anna[1] and anna[1]:find(" 150/300", 1, true), "primary line with skill level: " .. tostring(anna[1]))
	eq(#anna, 1, "one profession, one line")
	-- Secondary professions only with their own option (default off).
	local bertRec = cb.ns.GetGuildData().chars["Player-1-00000002"]
	bertRec.profs[185] = { rank = 150, maxRank = 225 }
	eq(#unitLines("Player-1-00000002"), 0, "secondary only: nothing by default")
	cb.env.GuildTradebookDB.options.tooltipSecondary = true
	local withSecondary = unitLines("Player-1-00000002")
	eq(#withSecondary, 1)
	truthy(withSecondary[1]:find("150/225", 1, true))
	cb.env.GuildTradebookDB.options.tooltipSecondary = false
	bertRec.profs[185] = nil
	local P = cb.ns.Tooltip.ProfessionLines({ guid = "g", profs = {
		[165] = { rank = 225, maxRank = 300, primary = true },
		[202] = { rank = 180, maxRank = 300, primary = true },
		[185] = { rank = 150, maxRank = 225 },
		[129] = { rank = 225, maxRank = 225 },
	} }, function(_, sl) return sl == 202 end)
	eq(#P.primary, 1, "a primary the server contradicts is left out")
	truthy(P.primary[1]:find("225/300", 1, true))
	truthy(P.secondary:find(", ", 1, true), "secondary ones share a line")
	eq(#unitLines("Player-1-00000999"), 0, "not a guild member with data")
	eq(#unitLines(nil), 0)
	-- A "secret" GUID (the client hides it, e.g. world tooltips in combat):
	-- using it as a table key raises an error in the game; it is skipped.
	local SECRET = "Player-1-00000001-secret"
	cb.env.issecretvalue = function(v) return v == SECRET end
	local chars = cb.ns.GetGuildData().chars
	setmetatable(chars, { __index = function(_, k)
		if k == SECRET then error("attempted to index a table that cannot be indexed with secret keys") end
	end })
	eq(#unitLines(SECRET), 0, "secret GUID: no lines, no error")
	setmetatable(chars, nil)
	cb.env.issecretvalue = nil
	cb.env.GuildTradebookDB.options.tooltipProfessions = false
	eq(#unitLines("Player-1-00000001"), 0, "option off")
	cb.env.GuildTradebookDB.options.tooltipProfessions = true

	-- Settings panel: one checkbox per option, bound to the saved options.
	cb.ns.Settings.Register()
	local checks, sliders = {}, {}
	for _, s in ipairs(ui.settings) do
		table.insert(s.varType == "boolean" and checks or sliders, s)
	end
	eq(#checks, #cb.ns.Settings.CHECKBOXES)
	for _, s in ipairs(checks) do
		eq(s.tbl, cb.env.GuildTradebookDB.options, "bound to saved options")
		truthy(s.name and not s.name:find("^SETTINGS_"), "localized label for " .. s.key)
	end
	-- Sub-page with one weight slider per stat, per character, default 1.
	eq(ui.settings.sub.name, "Stat weights")
	eq(#sliders, #cb.ns.Upgrades.STATS)
	for _, s in ipairs(sliders) do
		eq(s.varType, "number")
		eq(s.tbl, cb.env.GuildTradebookCharDB.statWeights, "per character")
		eq(s.tbl[s.key], 1)
		eq(s.slider.max, 5)
	end
	eq(ui.settings.canvas.name, "Tooltip filter", "sub-page for the tooltip filter")
	eq(ui.settings.canvas.parent, ui.settings.category or ui.settings.canvas.parent)
	cb.ns.FilterPage.Refresh() -- renders (mock rows) without error
	eq(ui.settings.category.name, "Guild Tradebook")
	cb.ns.Settings.Open()
	eq(ui.settings.opened, 42, "fallback without C_SettingsUtil")
	-- With the game's own opener, Settings.OpenToCategory (taints) is not used.
	ui.settings.opened = nil
	local panel
	cb.env.C_SettingsUtil = { OpenSettingsPanel = function(id) panel = id end }
	cb.ns.Settings.Open()
	eq(panel, 42)
	eq(ui.settings.opened, nil, "OpenToCategory not called")
	cb.env.C_SettingsUtil = nil

	-- Item rows: game tooltip on hover (price addons hook it), shift-click links.
	local scripts, shown, linked = {}, {}, {}
	local fake = { itemID = 2589, SetScript = function(_, name, fn) scripts[name] = fn end }
	cb.env.GameTooltip = setmetatable({ SetItemByID = function(_, id) shown[#shown + 1] = id end }, mockMeta)
	cb.env.IsModifiedClick = function(what) return what == "CHATLINK" end
	cb.env.ChatFrameUtil = { InsertLink = function(link) linked[#linked + 1] = link end }
	cb.ns.Widgets.AttachItem(fake)
	scripts.OnEnter(fake)
	scripts.OnClick(fake)
	eq(shown[1], 2589, "tooltip shows the reagent item")
	truthy(linked[1] and linked[1]:find("item:2589", 1, true), "shift-click links the item")

	-- Reagent that a guild member crafts: hint in the tooltip, click opens its recipe.
	local opened, hints = {}, {}
	cb.env.IsModifiedClick = function() return false end
	cb.env.GameTooltip = setmetatable({ AddLine = function(_, text) hints[#hints + 1] = text end }, mockMeta)
	local craftable = { itemID = 2568, SetScript = function(_, name, fn) scripts[name] = fn end }
	cb.ns.Widgets.AttachItem(craftable, function(rid) opened[#opened + 1] = rid end)
	scripts.OnEnter(craftable)
	scripts.OnClick(craftable)
	eq(hints[1], "Click: open the guild recipe")
	eq(opened[1], 3914, "click opens the recipe that crafts the item")

	-- Opening a recipe keeps the search; the clear button resets the filter.
	UI.Show("search", "recipe 3914")
	eq(recipeRows(), 1, "search filters")
	cb.ns.UI.ShowRecipe(3915, true)
	eq(cb.env.searchBox:GetText(), "recipe 3914", "jump does not overwrite the search")
	cb.env.searchBox:SetText("")
	cb.env.searchBox.onTextChanged(cb.env.searchBox, false) -- clear button: not user input
	world:Run(1)
	eq(recipeRows(), 2, "cleared search shows everything again")

	-- Groups: profession > category > recipes; "Other" for recipes without
	-- a named category, last; nothing but "Other": recipes follow directly.
	local RL = cb.ns.RecipeList
	local all = cb.ns.Index.Search("", 0)
	local function shape(rows)
		local out = {}
		for _, r in ipairs(rows) do out[#out + 1] = r.kind == "group" and (r.label .. "/" .. r.count) or tostring(r.recipeID) end
		return table.concat(out, ",")
	end
	local always = function() return true end
	eq(shape(RL.Rows(all, true, always)), "#197/2,3914,3915", "no categories yet")
	local dbB = cb.env.GuildTradebookDB
	dbB.recipeFacts[3915].cat = 10
	dbB.recipeFacts[3914].cat = 11
	eq(shape(RL.Rows(all, true, always)), "#197/2,3914,3915", "categories without names: like none")
	dbB.categories[10] = { order = 1, names = { deDE = "Umhänge" } }
	eq(shape(RL.Rows(all, true, always)), "#197/2,Umhänge/1,3915,Other/1,3914", "Other last")
	dbB.categories[11] = { order = 2, names = { enUS = "Cloaks" } }
	eq(shape(RL.Rows(all, true, always)), "#197/2,Umhänge/1,3915,Cloaks/1,3914", "by the game's order")

	-- Tooltip filter page: professions with their groups; marks hide recipes.
	local FP, Cats = cb.ns.FilterPage, cb.ns.Categories
	local function tree()
		local out = {}
		for _, r in ipairs(FP.Rows()) do
			out[#out + 1] = (r.kind == "profession" and "P:" or "g:") .. r.label .. "/" .. r.count
				.. (r.hidden and "!" or "") .. (r.locked and "L" or "")
		end
		return table.concat(out, ",")
	end
	-- Default: First Aid and Fishing are hidden; nothing else is.
	eq(dbB.tooltipHidden["p:129"], true)
	eq(dbB.tooltipHidden["p:356"], true)
	eq(Cats.IsHidden(3914), false, "Tailoring is not hidden by default")
	-- By profession, so a recipe of a profession that shows up later is hidden
	-- at once (a fresh install knows no professions yet).
	cb.ns.Index.recipeSkill[99999] = 129
	eq(Cats.IsHidden(99999), true, "a First Aid recipe")
	cb.ns.Index.recipeSkill[99999] = nil
	dbB.tooltipHidden = {} -- a user who cleared everything
	cb.ns.db.tooltipHidden = dbB.tooltipHidden
	local savedTooltip = cb.env.GameTooltip
	cb.env.GameTooltip = tooltip -- the hooks act on the game tooltip only
	eq(tree(), "P:#197/2", "closed profession")
	FP.open["p:197"] = true
	eq(tree(), "P:#197/2,g:Umhänge/1,g:Cloaks/1")
	eq(FP.Rows()[1].groups, 2)
	eq(Cats.IsHidden(3914), false)
	eq(#linesFor(2568) > 0, true, "crafters shown")
	dbB.tooltipHidden["c:11"] = true -- Cloaks
	eq(tree(), "P:#197/2,g:Umhänge/1,g:Cloaks/1!")
	eq(FP.Rows()[1].hiddenGroups, 1)
	eq(Cats.IsHidden(3914), true, "the hidden group")
	eq(Cats.IsHidden(3915), false, "the other group stays")
	eq(#linesFor(2568), 0, "no crafters line for a hidden group")
	eq(#linesFor(2569) > 0, true, "other group still shown")
	dbB.tooltipHidden["p:197"] = true
	eq(tree(), "P:#197/2!,g:Umhänge/1!L,g:Cloaks/1!L", "a profession hides and locks its groups")
	eq(#linesFor(2569), 0, "the whole profession hidden")
	eq(#linesFor(9001), 0, "no 'known in your guild' for its recipes either")
	eq(#Cats.Visible({ 3914, 3915 }), 0)
	-- Unmarking the profession shows everything of it again, also groups
	-- marked on their own before.
	FP.SetHidden(FP.Rows()[2], false) -- locked group: no change
	eq(Cats.IsHidden(3914), true)
	FP.SetHidden(FP.Rows()[1], false)
	eq(next(dbB.tooltipHidden), nil, "all marks of the profession are gone")
	eq(Cats.IsHidden(3914) or Cats.IsHidden(3915), false)
	-- Marking a profession replaces the marks of its groups.
	FP.SetHidden(FP.Rows()[2], true)
	eq(dbB.tooltipHidden["c:10"], true)
	FP.SetHidden(FP.Rows()[1], true)
	eq(dbB.tooltipHidden["c:10"], nil, "the profession covers its groups")
	eq(dbB.tooltipHidden["p:197"], true)
	FP.SetHidden(FP.Rows()[1], false)
	eq(next(dbB.tooltipHidden), nil)
	-- Recipes without a named category: the group "Other" of the profession.
	dbB.recipeFacts[3915].cat, dbB.recipeFacts[3914].cat = nil, nil
	FP.open["p:197"] = true
	eq(tree(), "P:#197/2,g:Other/2")
	dbB.tooltipHidden["o:197"] = true
	eq(Cats.IsHidden(3914) and Cats.IsHidden(3915), true, "Other hidden")
	dbB.tooltipHidden["o:197"] = nil
	dbB.recipeFacts[3915].cat = 10
	dbB.recipeFacts[3914].cat = 11
	FP.open["p:197"] = nil
	cb.env.GameTooltip = savedTooltip
	eq(shape(RL.Rows(all, false, always)), "Umhänge/1,3915,Cloaks/1,3914", "one profession: categories only")
	eq(shape(RL.Rows(all, true, function(key) return key == "p:197" end)), "#197/2,Umhänge/1,Cloaks/1", "closed categories")
	eq(shape(RL.Rows(all, true, function() return false end)), "#197/2", "closed profession")
	-- A jump to a recipe opens its groups.
	cb.ns.UI.ShowRecipe(3914)
	truthy(RL.Open()["c:197:11"] and RL.Open()["p:197"], "groups of the opened recipe")
	eq(cb.env.GuildTradebookCharDB.recipes.open["c:197:11"], true, "remembered per character")
	UI.Show("search")
	dbB.recipeFacts[3915].cat, dbB.recipeFacts[3914].cat = nil, nil
	dbB.categories[10], dbB.categories[11] = nil, nil
	-- Profession window order: greys last first, unknown ones after, by
	-- name; search results stay by name.
	dbB.recipeFacts[3915].trivial = 75
	eq(shape(RL.Rows(all, true, always, true)), "#197/2,3915,3914", "known grey skill before unknown")
	dbB.recipeFacts[3914].trivial = 90
	eq(shape(RL.Rows(all, true, always, true)), "#197/2,3914,3915", "highest first")
	dbB.recipeFacts[3914].trivial = 60
	eq(shape(RL.Rows(all, true, always, true)), "#197/2,3915,3914")
	eq(shape(RL.Rows(all, true, always)), "#197/2,3914,3915", "searching: by name")
	dbB.recipeFacts[3915].trivial, dbB.recipeFacts[3914].trivial = nil, nil

	-- Members tab -> Recipes tab filtered to one member.
	cb.env.searchBox:SetText("recipe 3914")
	cb.env.searchBox.onTextChanged(cb.env.searchBox)
	world:Run(1)
	cb.ns.UI.ShowCrafter(a.guid)
	eq(recipeRows(), 2, "all of Anna's recipes, search cleared")
	eq(cb.env.searchBox:GetText(), "")
	cb.ns.UI.ShowCrafter(b.guid)
	eq(recipeRows(), 0, "Bert knows no recipes")
	-- From the profession view: filtered to that profession.
	cb.ns.UI.ShowCrafter(a.guid, 197)
	eq(recipeRows(), 2, "Anna's tailoring recipes")
	cb.ns.UI.ShowCrafter(a.guid, 171)
	eq(recipeRows(), 0, "no alchemy")
	cb.ns.UI.ShowCrafter(a.guid)

	-- Members tab views: players, professions, cooldowns.
	local MV = cb.ns.MembersView
	local function kinds(rows)
		local out = {}
		for _, r in ipairs(rows) do out[#out + 1] = r.kind end
		return table.concat(out, ",")
	end
	local playersRows = MV.Rows("players", false, {})
	truthy(#playersRows >= 2 and playersRows[1].kind == "member", "players view: " .. kinds(playersRows))
	local profRows = MV.Rows("professions", false, {})
	eq(kinds(profRows), "group", "one profession, closed")
	eq(profRows[1].key, "p:197")
	eq(profRows[1].summary, "1 members, highest 150")
	profRows = MV.Rows("professions", false, { ["p:197"] = true })
	eq(kinds(profRows), "group,entry")
	eq(profRows[2].guid, a.guid)
	eq(profRows[2].right, "150/300")
	eq(profRows[2].skillLine, 197)
	-- Offline and not online elsewhere: hidden by the filter.
	local annaMember = cb.ns.Roster.members[a.guid]
	annaMember.online = false
	eq(#MV.Rows("professions", true, { ["p:197"] = true }), 0, "only reachable: Anna is offline")
	annaMember.online = true
	eq(#MV.Rows("professions", true, { ["p:197"] = true }), 2)

	local cdRows = MV.Rows("cooldowns", false, {})
	eq(kinds(cdRows), "info", "no cooldowns known yet")
	local gdB = cb.ns.GetGuildData()
	local now = cb.ns.Now()
	gdB.chars[a.guid].profs[197].cds = { [3914] = now - 10 }
	gdB.chars[b.guid].profs[197] = { rank = 100, maxRank = 150, primary = true, recipes = {}, cds = { [3914] = now + 3600, [3915] = now + 7200 } }
	cdRows = MV.Rows("cooldowns", false, { ["c:3914"] = true })
	eq(kinds(cdRows), "group,entry,entry,group")
	eq(cdRows[1].key, "c:3914", "the cooldown with someone ready comes first")
	truthy(cdRows[1].summary:find("Anna", 1, true) and cdRows[1].summary:find("next: Bert in 1h", 1, true), cdRows[1].summary)
	eq(cdRows[2].guid, a.guid, "ready first")
	eq(cdRows[2].recipeID, 3914)
	truthy(cdRows[3].isSelf, "you are listed too")
	truthy(cdRows[4].summary:find("none ready", 1, true), cdRows[4].summary)
	-- A time the owner does not share: "not shared", never ready, never "next".
	gdB.chars[b.guid].profs[197].cds[3915] = cb.ns.Store.CD_HIDDEN
	cdRows = MV.Rows("cooldowns", false, { ["c:3915"] = true })
	local hiddenGroup = cdRows[#cdRows - 1]
	eq(hiddenGroup.key, "c:3915")
	falsy(hiddenGroup.summary:find("next", 1, true), hiddenGroup.summary)
	truthy(cdRows[#cdRows].right:find("not shared", 1, true), cdRows[#cdRows].right)

	-- Transmutes share one cooldown: one group, one row per alchemist, the
	-- latest time. Iron to Gold (11479) has its own cooldown.
	gdB.chars[a.guid].profs[171] = { rank = 300, maxRank = 300, primary = true, recipes = {}, cds = {
		[17187] = now + 7200, [17559] = now + 3600, [11479] = now + 60 } }
	gdB.chars[b.guid].profs[171] = { rank = 300, maxRank = 300, primary = true, recipes = {}, cds = { [17559] = 0, [17560] = 0 } }
	rows = MV.Rows("cooldowns", false, { ["c:transmute"] = true })
	local transmute, annaEntry, bertEntry, ownGroups = nil, nil, nil, 0
	for _, r in ipairs(rows) do
		if r.key == "c:transmute" then transmute, ownGroups = r, ownGroups + 1 end
		if r.key == "c:17187" or r.key == "c:17559" or r.key == "c:17560" then ownGroups = ownGroups + 1 end
		if r.kind == "entry" and r.recipes then
			if r.guid == a.guid then annaEntry = r else bertEntry = r end
		end
	end
	eq(ownGroups, 1, "no group per transmute")
	truthy(transmute.label:find("Transmutes", 1, true), transmute.label)
	truthy(transmute.summary:find("Bert", 1, true), "Bert is ready")
	truthy(annaEntry.readyAt == now + 7200 and not annaEntry.ready, "the latest of Anna's times")
	eq(annaEntry.skillLine, 171)
	eq(annaEntry.recipeID, nil)
	eq(#annaEntry.recipes, 2)
	truthy(bertEntry.ready, "both ready")
	eq(MV.Rows("cooldowns", false, {}, "recipe 17560")[1].key, "c:transmute", "found by a transmute's name")
	gdB.chars[a.guid].profs[171].cds[17559] = cb.ns.Store.CD_HIDDEN
	rows = MV.Rows("cooldowns", false, { ["c:transmute"] = true })
	for _, r in ipairs(rows) do
		if r.kind == "entry" and r.guid == a.guid and r.recipes then
			truthy(r.hidden, "one hidden time hides the shared cooldown")
		end
	end
	local annaPlayer
	for _, r in ipairs(MV.Rows("players", false, {})) do
		if r.guid == a.guid then annaPlayer = r end
	end
	local annaDetails = table.concat(annaPlayer.details, "\n")
	truthy(annaDetails:find("Transmutes", 1, true) and annaDetails:find("Recipe 11479", 1, true), annaDetails)
	falsy(annaDetails:find("Recipe 17187", 1, true), annaDetails)
	gdB.chars[a.guid].profs[171] = nil
	gdB.chars[b.guid].profs[171] = nil

	-- A profession of this character that was never read: a row on top of
	-- every view; the click opens the window, the window reads it.
	local ownRec = gdB.chars[b.guid]
	b.profs[202] = { rank = 50, maxRank = 75, recipes = { [12584] = 4404 } }
	ownRec.profs[202] = { rank = 50, maxRank = 75, primary = true }
	rows = MV.Rows("cooldowns", false, {})
	eq(rows[1].kind, "scan", "first row")
	eq(rows[1].skillLine, 202)
	eq(rows[2].kind, "group", "the view follows")
	eq(MV.Rows("players", false, {})[1].kind, "scan")
	eq(MV.Rows("players", false, {}, "bert")[1].kind, "member", "not while searching")
	b.refuseOpen = true
	MV.OpenProfession(202)
	eq(ownRec.profs[202].recipes, nil, "the game refused: nothing read")
	b.refuseOpen = nil
	MV.OpenProfession(202)
	world:Run(3)
	truthy(ownRec.profs[202].recipes and ownRec.profs[202].recipes[12584], "read from the opened window")
	truthy(MV.Rows("players", false, {})[1].kind ~= "scan", "the row is gone")
	cb:CloseTradeSkill()
	b.profs[202], ownRec.profs[202] = nil, nil

	-- Search: names and profession names; stats stay guild totals.
	local _, statsText = MV.Rows("players", false, {}, "anna")
	local rows = MV.Rows("players", false, {}, " ANNA ")
	eq(#rows, 1, "only Anna")
	eq(rows[1].guid, a.guid)
	eq(statsText, select(2, MV.Rows("players", false, {})), "stats are not filtered")
	eq(MV.Rows("players", false, {}, "#197")[1].kind, "member", "profession name matches")
	eq(MV.Rows("players", false, {}, "nobody here")[1].kind, "info", "no match")
	-- Groups: a matching label keeps the group as it is (closed); a name
	-- match shows only that character, opened.
	eq(kinds(MV.Rows("professions", false, {}, "#197")), "group")
	rows = MV.Rows("cooldowns", false, {}, "bert")
	eq(kinds(rows), "group,entry,group,entry", "Bert's cooldowns, opened")
	eq(rows[2].guid, b.guid)
	-- The zone of an online member, in every view; umlauts in either case.
	annaMember.zone = "Östliche Pestländer"
	truthy(annaMember.online and annaMember.rosterOnline, "Anna is online")
	for _, text in ipairs({ "pestl", "östliche", "ÖSTLICHE PESTLÄNDER" }) do
		rows = MV.Rows("players", false, {}, text)
		eq(#rows, 1, "players view: " .. text)
		eq(rows[1].guid, a.guid, text)
	end
	rows = MV.Rows("professions", false, {}, "pestl")
	eq(kinds(rows), "group,entry", "shown open")
	eq(rows[2].guid, a.guid)
	rows = MV.Rows("cooldowns", false, {}, "pestl")
	eq(kinds(rows), "group,entry")
	eq(rows[2].guid, a.guid)
	annaMember.online = false
	eq(MV.Rows("players", false, {}, "pestl")[1].kind, "info", "the zone of an offline member is not known")
	annaMember.online = true
	annaMember.zone = "Durotar"
	-- The recipe search ignores the case of umlauts too.
	local recipeName = cb.ns.Index.RecipeName
	cb.ns.Index.RecipeName = function(rid) return rid == 3914 and "Öl der Übung" or recipeName(rid) end
	for _, text in ipairs({ "öl", "ÖL DER üBUNG" }) do
		local found = cb.ns.Index.Search(text, 0)
		eq(#found, 1, text)
		eq(found[1].recipeID, 3914)
	end
	cb.ns.Index.RecipeName = recipeName
	local membersBox = cb.env.searchBoxes[2]
	membersBox:SetText("bert")
	membersBox.onTextChanged(membersBox)
	world:Run(1)
	membersBox:SetText("")
	membersBox.onTextChanged(membersBox)
	world:Run(1)

	-- Every view renders, groups open and closed; the choice is remembered.
	for _, view in ipairs(MV.VIEWS) do
		MV.Settings().view = view
		MV.Settings().open = { ["p:197"] = true, ["c:3914"] = true }
		UI.Show("members")
	end
	MV.Toggle("c:3914")
	eq(MV.Settings().open["c:3914"], nil, "toggled closed")
	eq(cb.env.GuildTradebookCharDB.members.view, "cooldowns", "per character")
	gdB.chars[a.guid].profs[197].cds = nil
	gdB.chars[b.guid].profs[197] = nil
	MV.Settings().view = "players"

	-- Back history: reagent jumps stack up, a jump from another tab starts over.
	cb.ns.UI.ShowRecipe(3915)
	cb.ns.UI.ShowRecipe(3914, true)
	eq(cb.ns.UI.RecipeHistoryDepth(), 1)
	cb.ns.UI.ShowRecipe(3915)
	eq(cb.ns.UI.RecipeHistoryDepth(), 0)

	-- Tooltip summary: names for few crafters, count + online names for many.
	local Tooltip = cb.ns.Tooltip
	local function crafters(n, online)
		local list = {}
		for i = 1, n do list[i] = { name = "M" .. i .. "-Realm", online = i <= online, reachable = i <= online } end
		return list
	end
	eq(Tooltip.CrafterText(crafters(2, 1)), "M1|cff20ff20*|r, M2")
	eq(Tooltip.CrafterText(crafters(23, 5)), "online: M1, M2, M3 +2")
	eq(Tooltip.CrafterText(crafters(23, 0)), "none online")
	-- Offline alt whose owner is online on another character counts as online.
	local viaAlt = { name = "Alty-Realm", online = false, reachable = true, via = { name = "Mainy-Realm" } }
	eq(Tooltip.CrafterText({ viaAlt }), "Alty (Mainy|cff20ff20*|r)")
	local many = crafters(23, 0)
	many[6] = viaAlt
	eq(Tooltip.CrafterText(many), "online: Alty (Mainy)")

	-- One entry per person: you and your alt, or an online character and its
	-- offline alt, are one crafter.
	local function who(list)
		local names = {}
		for _, c in ipairs(list) do names[#names + 1] = c.guid end
		return table.concat(names, ",")
	end
	local owner = { me = "P1", alt = "P1", bobby = "P2", bob = "P2", cleo = "P3" }
	local function playerOf(guid) return owner[guid] or guid end
	local pool = {
		{ guid = "alt", online = false },
		{ guid = "me", isSelf = true, online = true },
		{ guid = "bob", online = true },
		{ guid = "bobby", online = false, reachable = true, via = {} },
		{ guid = "cleo", online = false },
		{ guid = "solo", online = false },
	}
	eq(who(Tooltip.OnePerPlayer(pool, playerOf)), "me,bob,cleo,solo", "you instead of your alt; the online one instead of its alt")
	eq(who(Tooltip.OnePerPlayer({ pool[4], pool[3] }, playerOf)), "bob", "online before reachable through another")
	eq(who(Tooltip.OnePerPlayer({ { guid = "alt" }, { guid = "me", online = false } }, playerOf)), "alt", "equal: the first one")

	-- Minimap button (LibDataBroker + LibDBIcon + LibCustomGlow, like Gargul).
	local calls = { shown = nil, glowStarted = 0, glowStopped = 0 }
	local fakeButton = {}
	local stubs = {
		["LibDataBroker-1.1"] = { NewDataObject = function(_, name, obj) calls.object = obj return obj end },
		["LibDBIcon-1.0"] = {
			Register = function(_, name, obj, db) calls.registered, calls.db = name, db end,
			Show = function() calls.shown = true end,
			Hide = function() calls.shown = false end,
			GetMinimapButton = function() return fakeButton end,
		},
		["LibCustomGlowGargul-1.0"] = {
			ButtonGlow_Start = function(b) if b == fakeButton then calls.glowStarted = calls.glowStarted + 1 end end,
			ButtonGlow_Stop = function(b) if b == fakeButton then calls.glowStopped = calls.glowStopped + 1 end end,
		},
	}
	-- The stubbed names must be the ones the embedded copies register.
	for name, file in pairs({
		["LibDataBroker-1.1"] = "LibDataBroker-1.1/LibDataBroker-1.1.lua",
		["LibDBIcon-1.0"] = "LibDBIcon-1.0/LibDBIcon-1.0.lua",
		["LibCustomGlowGargul-1.0"] = "LibCustomGlow-1.0/LibCustomGlow-1.0.lua",
	}) do
		local f = assert(io.open(H.ADDON_DIR .. "Libs/" .. file, "rb"))
		local src = f:read("*a")
		f:close()
		truthy(src:find('"' .. name:gsub("%p", "%%%0") .. '"'), name .. " is registered by " .. file)
	end
	cb.env.LibStub = function(name) return stubs[name] end
	local MB = cb.ns.MinimapButton
	MB.Start()
	eq(calls.registered, "GuildTradebook", "registered with LibDBIcon under the addon name")
	eq(calls.shown, true, "shown (option on by default)")
	eq(calls.db, cb.env.GuildTradebookDB.minimap, "position saved in our DB")

	cb.ns.Wishlist.Toggle(3915) -- crafted by Anna, who is online; Bert is viewing
	MB.Update()
	truthy(MB.glowing, "glows: a wished recipe has an online crafter")
	truthy(calls.glowStarted > 0, "LibCustomGlow glow started")
	local opened
	local show = cb.ns.UI.Show
	cb.ns.UI.Show = function(tab) opened = tab end
	calls.object.OnClick(nil, "LeftButton")
	cb.ns.UI.Show = show
	eq(opened, "wishlist", "click while glowing opens the wishlist")
	local lines = {}
	calls.object.OnTooltipShow({ AddLine = function(_, t) lines[#lines + 1] = t end,
		AddDoubleLine = function(_, l, r) lines[#lines + 1] = l .. " = " .. r end })
	truthy(table.concat(lines, "|"):find("Recipe 3915 = ", 1, true), "tooltip lists the wished recipe and who is online")
	-- Opening the Wishlist tab: seen, the glow stops; the tooltip still lists it.
	cb.ns.UI.Show("wishlist")
	eq(MB.glowing, false, "seen in the Wishlist tab: no glow")
	lines = {}
	calls.object.OnTooltipShow({ AddLine = function(_, t) lines[#lines + 1] = t end,
		AddDoubleLine = function(_, l, r) lines[#lines + 1] = l .. " = " .. r end })
	truthy(table.concat(lines, "|"):find("Recipe 3915 = ", 1, true), "still in the tooltip")
	eq(MB.glowing, false, "the tooltip does not turn it back on")

	cb.ns.Wishlist.Toggle(3914)
	cb.ns.Wishlist.Toggle(3915)
	MB.Update()
	eq(MB.glowing, false, "no wishes, no glow")
	truthy(calls.glowStopped > 0, "glow stopped")

	for _, s in ipairs(ui.settings) do
		if s.key == "minimapButton" then s.onChange(s, false) end
	end
	eq(calls.shown, false, "settings checkbox hides the button at once")
	eq(cb.env.GuildTradebookDB.minimap.hide, true)

	-- Whispers use the plain name for your own realm.
	local told = {}
	cb.env.ChatFrameUtil = { SendTell = function(name) table.insert(told, name) end }
	cb.ns.Widgets.SendTell("Anna-Realm")
	cb.ns.Widgets.SendTell("Otto-OtherRealm")
	eq(told[1], "Anna")
	eq(told[2], "Otto-OtherRealm")
end)

test("Recipes tab: the unknown-in-guild switch lists listed recipes nobody in the guild knows", function()
	local world = H.NewWorld()
	local a = world:AddChar({ guid = "Player-1-00000001", name = "Anna",
		profs = { [197] = { rank = 150, maxRank = 300, name = "Tailoring", recipes = { [3914] = 2568 } } } })
	-- Bert knows 3916; his window also lists three recipes he has not learned.
	local b = world:AddChar({ guid = "Player-1-00000002", name = "Bert", recipeTrivial = { [3917] = 110 },
		profs = { [197] = { rank = 100, maxRank = 300, name = "Tailoring", recipes = { [3916] = 2570 },
			unlearned = { [3914] = true, [3917] = true, [3918] = true } } } })
	local cb = world:Login(b.guid)
	local ca = world:Login(a.guid)
	world:Run(60)
	ca:OpenTradeSkill(197)
	cb:OpenTradeSkill(197)
	world:Run(120)

	local ui = uiEnv(cb)
	local ns = cb.ns
	eq(table.concat(ns.Catalog.Recipes(197), ","), "3914,3916,3917,3918", "the whole list, learned or not")
	local asked = 0
	ns.Protocol.RequestFacts = function() asked = asked + 1 end

	local function recipeIDs()
		local ids = {}
		for _, item in ipairs(ui.lists[1].items) do
			if item.kind ~= "group" then ids[#ids + 1] = item.recipeID end
		end
		table.sort(ids)
		return table.concat(ids, ",")
	end
	ns.UI.Show("search", "recipe") -- searching: every group open
	eq(recipeIDs(), "3914,3916", "switch off: the guild's recipes")
	ns.UI.ShowUnknownRecipes(true)
	eq(recipeIDs(), "3917,3918", "switch on: listed, nobody knows them")
	eq(ns.UI.RecipeListStatus(), nil, "no list is missing")
	-- After a game update: the same list, and a line that it is being loaded.
	local buildInfo = cb.env.GetBuildInfo
	cb.env.GetBuildInfo = function() return "1.60.2", "71000" end
	ns.UI.Refresh()
	eq(recipeIDs(), "3917,3918", "the previous list stays")
	truthy(ns.UI.RecipeListStatus():find("Loading recipe lists from the guild: 1 left", 1, true), ns.UI.RecipeListStatus())
	ns.Catalog.noSource[197] = true
	ns.UI.Refresh()
	truthy(ns.UI.RecipeListStatus():find("without a current recipe list: 1", 1, true), ns.UI.RecipeListStatus())
	ns.Catalog.noSource[197] = nil
	cb.env.GetBuildInfo = buildInfo
	ns.UI.Refresh()
	eq(ns.UI.RecipeListStatus(), nil)
	truthy(ns.Unknown.Is(3917))
	falsy(ns.Unknown.Is(3914), "Anna knows it")
	falsy(ns.Unknown.Is(123456), "in no list")
	local row
	for _, item in ipairs(ui.lists[1].items) do
		if item.recipeID == 3917 then row = item end
	end
	truthy(row.count:find("110", 1, true), "grey skill on the right: " .. row.count)

	ns.UI.ShowRecipe(3917)
	local line
	for _, list in ipairs(ui.lists) do
		local items = rawget(list, "items") or {}
		if items[1] and items[1].text then line = items[1].text end
	end
	truthy(line and line:find("Nobody in your guild knows this recipe yet.", 1, true), tostring(line))
	eq(asked, 0, "nobody is asked about reagents of unknown recipes")

	-- Anna learns 3917: it leaves the list.
	a.profs[197].recipes[3917] = 2571
	ca:Fire("NEW_RECIPE_LEARNED", 3917)
	world:Run(120)
	ns.UI.Show("search", "recipe")
	eq(recipeIDs(), "3918")

	ns.UI.ShowUnknownRecipes(false)
	eq(recipeIDs(), "3914,3916,3917")
	ns.UI.ShowUnknownRecipes(true)
	ns.UI.ShowCrafter(a.guid)
	ns.UI.Show("search", "recipe")
	eq(recipeIDs(), "3914,3917", "the Members tab's crafter view turns the switch off")
end)

test("EllesmereUI skin: our frames are handed over, queued until the skin arrives", function()
	local world = H.NewWorld()
	local a = world:AddChar({ guid = "Player-1-00000001", name = "Anna" })
	local ca = world:Login(a.guid)
	world:Run(60)
	local registered = {}
	ca.env.EllesmereUI = {
		RegisterSkin = function(name, fn)
			registered[name] = fn
			return true
		end,
	}
	uiEnv(ca)
	truthy(registered.GuildTradebook, "registered under the folder name")

	local painted, selection = {}, {}
	local S = {}
	for _, kind in ipairs({ "Shell", "CloseButton", "Tab", "Button", "EditBox", "Checkbox", "Dropdown", "ScrollBar" }) do
		S[kind] = function() painted[kind] = (painted[kind] or 0) + 1 end
	end
	S.SetTabSelection = function(tab, selected) selection[tab] = selected end

	local UI = ca.ns.UI
	UI.Show("search") -- the window exists before EllesmereUI's login dispatch
	eq(painted.Shell, nil, "nothing painted before the skin arrives")
	truthy(#ca.ns.Skin.queue > 0, "frames wait in the queue")

	registered.GuildTradebook(S)
	truthy(ca.ns.Skin.Active())
	eq(#ca.ns.Skin.queue, 0, "queue drained")
	eq(painted.Shell, 1, "main window")
	eq(painted.CloseButton, 1)
	eq(painted.Tab, 4, "the four tabs")
	eq(painted.EditBox, 2, "search boxes of the Recipes and Members tabs")
	truthy((painted.Dropdown or 0) >= 3, "dropdowns")
	truthy((painted.Checkbox or 0) >= 2, "checkboxes")
	truthy((painted.ScrollBar or 0) >= 4, "list scroll bars")
	truthy((painted.Button or 0) >= 3, "buttons")
	eq(selection[UI.tabs.search.button], true, "selection set once the skin arrived")

	UI.Select("members")
	local selected = 0
	for _, isSelected in pairs(selection) do
		if isSelected then selected = selected + 1 end
	end
	eq(selected, 1, "one tab looks selected")
	eq(selection[UI.tabs.members.button], true)

	-- Made after the skin arrived: painted at once.
	ca.ns.Widgets.ShowText("Log", "line")
	eq(painted.Shell, 2, "text window")

	-- A failing primitive (or an older EllesmereUI without one) never stops our UI.
	S.Button = function() error("broken skin") end
	S.EditBox = nil
	ca.ns.Skin.Button({})
	ca.ns.Skin.EditBox({})
end)

test("combat: windows close when a fight starts and come back after it", function()
	local world = H.NewWorld()
	local a = world:AddChar({ guid = "Player-1-00000001", name = "Anna" })
	local ca = world:Login(a.guid)
	world:Run(30)
	uiEnv(ca)
	local UI, env = ca.ns.UI, ca.env
	local combat = false
	env.InCombatLockdown = function() return combat end
	-- Mock frames say "shown" always; these two keep a real state.
	local function stateful(f)
		local shown = false
		rawset(f, "Show", function() shown = true end)
		rawset(f, "Hide", function() shown = false end)
		rawset(f, "IsShown", function() return shown end)
	end
	local opened
	env.C_SettingsUtil = { OpenSettingsPanel = function(id) opened = id end }
	ca.ns.Settings.Register()

	UI.Show("wishlist")
	stateful(UI.frame)
	UI.frame:Show()
	ca.ns.Widgets.ShowText("Log", "line")
	stateful(ca.ns.Widgets.textFrame)
	ca.ns.Widgets.textFrame:Show()

	combat = true
	ca:Fire("PLAYER_REGEN_DISABLED")
	falsy(UI.frame:IsShown(), "main window closed")
	falsy(ca.ns.Widgets.textFrame:IsShown(), "text window closed")
	-- Settings (protected in combat) and the window wait for the end.
	ca.ns.Settings.Open()
	eq(opened, nil, "settings not opened in combat")
	UI.Show("members")
	falsy(UI.frame:IsShown(), "not opened in combat")
	combat = false
	ca:Fire("PLAYER_REGEN_ENABLED")
	truthy(UI.frame:IsShown(), "window back")
	truthy(ca.ns.Widgets.textFrame:IsShown(), "text window back")
	eq(UI.current, "members", "last request wins")
	eq(UI.pending, nil)

	-- Settings asked for in combat: opened after it.
	combat = true
	ca:Fire("PLAYER_REGEN_DISABLED")
	ca.ns.Settings.Open()
	combat = false
	ca:Fire("PLAYER_REGEN_ENABLED")
	eq(opened, 42, "settings opened after the fight")

	-- Toggle during the fight: the window stays closed.
	combat = true
	ca:Fire("PLAYER_REGEN_DISABLED")
	UI.Toggle()
	combat = false
	ca:Fire("PLAYER_REGEN_ENABLED")
	falsy(UI.frame:IsShown(), "stays closed")
	-- Not open at the start: a fight opens nothing.
	combat = true
	ca:Fire("PLAYER_REGEN_DISABLED")
	combat = false
	ca:Fire("PLAYER_REGEN_ENABLED")
	falsy(UI.frame:IsShown())
	env.C_SettingsUtil = nil
end)
