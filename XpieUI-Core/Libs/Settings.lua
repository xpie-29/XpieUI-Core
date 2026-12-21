-- Settings: the family's pages in Blizzard's Options > AddOns, with Blizzard's own controls only.
--
--   Options > AddOns
--     XpieUI                  Core's page: family settings (Settings:GetRoot())
--       Fishing For Fun       Settings:RegisterAddonPage(FFF)
--         Fishing Log         Settings:RegisterSubpage(FFF, "log", "Fishing Log")
--
-- When it registers (checked against Blizzard_Settings_Shared, 12.1.7 build 71138):
--   * RegisterVerticalLayoutSubcategory only adds to the parent's list; the AddOns sidebar is
--     rebuilt when a top-level category is registered (and on a few clicks), not when a page is
--     added. So Core creates the XpieUI root early, addons add their pages at their ADDON_LOADED
--     (DB_READY), and Core registers the root once at PLAYER_LOGIN, after every addon that loads at
--     login has added its pages. A page added later (a load-on-demand addon) works but may only
--     appear once the sidebar rebuilds.
--   * Pages nest to any depth, but Blizzard's settings search only reads two levels: controls on
--     a third-level page (XpieUI > Fishing For Fun > Fishing Log) don't show up in search.
--   * Settings.OpenToCategory takes any category ID and expands its parents.
--
-- Control helpers take the addon first so setting variables are unique across the family:
--   local S = XpieUI:Lib("Settings", 1)
--   local category, layout = S:RegisterAddonPage(FFF)
--   S:Header(layout, L["Fishing"])
--   S:Checkbox(FFF, category, "AUTO_LURE", L["Apply lures automatically"], true, get, set, tooltip)
--   S:Slider(FFF, category, "LOG_TEXT_SIZE", L["Text font size"], 12, get, set, S:WholeNumbers(8, 20), tooltip)
--   S:Dropdown(FFF, category, "JOURNAL_PAGE", L["Opens to"], "journal", get, set,
--     { { "journal", L["Journal"] }, { "collection", L["Collection"] } }, tooltip)
--   S:Button(layout, L["Window position"], L["Reset"], onClick, tooltip)
--   S:ColorButton(layout, L["Spot title color"], L["Choose..."], getColor, setColor, tooltip)
local L = XpieUI.L

local S = {
	pages = {},       -- addon id -> { category = c, subpages = { key -> category } }
	registered = false,
}

local function Available()
	return Settings ~= nil and Settings.RegisterVerticalLayoutCategory ~= nil
end
S.Available = Available

-- The XpieUI root category and its layout (Core's family page), created on first use.
function S:GetRoot()
	if not self.root and Available() then
		self.root, self.rootLayout = Settings.RegisterVerticalLayoutCategory(L["XpieUI"])
	end
	return self.root, self.rootLayout
end

-- Registers the root with the AddOns list. Core calls this at PLAYER_LOGIN; safe to call twice.
function S:RegisterRoot()
	local root = self:GetRoot()
	if root and not self.registered then
		self.registered = true
		Settings.RegisterAddOnCategory(root)
	end
end

-- The addon's page under XpieUI, named by its title without the "XpieUI: " prefix.
function S:RegisterAddonPage(addon, name)
	local page = self.pages[addon.id]
	if page then
		return page.category, page.layout
	end
	local root = self:GetRoot()
	if not root then
		return nil
	end
	name = name or addon.title:gsub("^XpieUI:%s*", "")
	local category, layout = Settings.RegisterVerticalLayoutSubcategory(root, name)
	self.pages[addon.id] = { category = category, layout = layout, subpages = {} }
	addon.settingsCategory = category
	return category, layout
end

-- A page under the addon's page. key names it for addon:OpenSettings(key) and /xui commands.
function S:RegisterSubpage(addon, key, name)
	local parent = self:RegisterAddonPage(addon)
	if not parent then
		return nil
	end
	local category, layout = Settings.RegisterVerticalLayoutSubcategory(parent, name)
	self.pages[addon.id].subpages[key:lower()] = category
	return category, layout
end

-- Opens the addon's page, one of its subpages (by key), or with no addon the XpieUI page.
function S:Open(addon, page)
	local category
	if addon then
		local entry = self.pages[addon.id]
		if entry then
			category = entry.subpages[(page or ""):lower()] or entry.category
		end
	end
	category = category or self.root
	if category and Settings and Settings.OpenToCategory then
		Settings.OpenToCategory(category:GetID())
	end
end

-- Controls ---------------------------------------------------------------------------------------

function S:Proxy(addon, category, variable, varType, name, default, get, set)
	local unique = ("XPIEUI_%s_%s"):format(addon.id:upper(), variable)
	return Settings.RegisterProxySetting(category, unique, varType, name, default, get, set)
end

function S:Header(layout, text)
	layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(text))
end

function S:Checkbox(addon, category, variable, name, default, get, set, tooltip)
	local setting = self:Proxy(addon, category, variable, Settings.VarType.Boolean, name, default, get, set)
	return Settings.CreateCheckbox(category, setting, tooltip), setting
end

-- Slider options with whole-number steps and the value shown on the right.
function S:WholeNumbers(low, high, format)
	local options = Settings.CreateSliderOptions(low, high, 1)
	options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, format or function(value)
		return tostring(math.floor(value + 0.5))
	end)
	return options
end

function S:Slider(addon, category, variable, name, default, get, set, options, tooltip)
	local setting = self:Proxy(addon, category, variable, Settings.VarType.Number, name, default, get, set)
	return Settings.CreateSlider(category, setting, options, tooltip), setting
end

-- choices: { { value, label }, ... } or a function returning that list (read each time it opens).
-- varType defaults to String; pass Settings.VarType.Number for numeric values.
function S:Dropdown(addon, category, variable, name, default, get, set, choices, tooltip, varType)
	local setting = self:Proxy(addon, category, variable, varType or Settings.VarType.String, name, default, get, set)
	local function Options()
		local container = Settings.CreateControlTextContainer()
		for _, choice in ipairs(type(choices) == "function" and choices() or choices) do
			container:Add(choice[1], choice[2])
		end
		return container:GetData()
	end
	return Settings.CreateDropdown(category, setting, Options, tooltip), setting
end

function S:Button(layout, name, buttonText, onClick, tooltip)
	local initializer = CreateSettingsButtonInitializer(name, buttonText, onClick, tooltip, true)
	layout:AddInitializer(initializer)
	return initializer
end

-- Opens the game's color picker. getColor() returns { r, g, b }; setColor(r, g, b) applies a pick
-- live, and Cancel puts the old color back through setColor.
function S:PickColor(getColor, setColor)
	local old = getColor()
	ColorPickerFrame:SetupColorPickerAndShow({
		r = old.r, g = old.g, b = old.b,
		swatchFunc = function()
			setColor(ColorPickerFrame:GetColorRGB())
		end,
		cancelFunc = function(previous)
			setColor(previous.r, previous.g, previous.b)
		end,
	})
end

function S:ColorButton(layout, name, buttonText, getColor, setColor, tooltip)
	return self:Button(layout, name, buttonText, function()
		S:PickColor(getColor, setColor)
	end, tooltip)
end

XpieUI:RegisterLib("Settings", 1, S)
XpieUI.Settings = S
