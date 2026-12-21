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
--   S:Keybinding(layout, "XPIEFFF_TOGGLE_JOURNAL")        -- v2: Blizzard's own binding row for a
--                                                         -- Bindings.xml action (saved like any binding)
--   S:KeyButton(layout, L["Fishing key"], getKey, setKey, tooltip)
--                                                         -- v2: a key the addon binds itself (override
--                                                         -- bindings): click, then press a key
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

-- Keys ------------------------------------------------------------------------------------------

-- Blizzard's key binding row (the one the Key Bindings page and Action Bars use) for a Bindings.xml
-- action: two binding buttons; click one and press a key, right-click to unbind. The settings panel
-- saves bindings when it closes (SettingsPanelMixin, Blizzard_Settings_Shared 12.1.7). Returns nil
-- when the action isn't known (its addon's Bindings.xml didn't load).
function S:Keybinding(layout, action)
	local index = CreateKeybindingEntryInitializer and C_KeyBindings and C_KeyBindings.GetBindingIndex(action)
	if not index then
		return nil
	end
	local initializer = CreateKeybindingEntryInitializer(index, true)
	initializer:AddSearchTags(GetBindingName(action))
	layout:AddInitializer(initializer)
	return initializer
end

-- Key capture for S:KeyButton, like Blizzard's KeybindListener (Blizzard_Keybindings.lua 12.1.7):
-- a keyboard-enabled button over the clicked settings button. Escape or a left click cancels, a
-- right click clears, any other key or mouse button (with Shift/Ctrl/Alt held) is the new key.
local capture, target -- target: { button, getKey, setKey } while waiting for a key

local function KeyText(key)
	return key and GetBindingText(key) or (NOT_BOUND or "Not Bound")
end

local function StopCapture()
	if target then
		local done = target
		target = nil
		capture:Hide()
		done.button:SetText(KeyText(done.getKey()))
	end
end

local function Chord(input)
	local key = GetConvertedKeyOrButton and GetConvertedKeyOrButton(input) or input:upper()
	if IsKeyPressIgnoredForBinding and IsKeyPressIgnoredForBinding(key) then
		return nil -- a modifier on its own: keep waiting
	end
	return CreateKeyChordStringUsingMetaKeyState and CreateKeyChordStringUsingMetaKeyState(key) or key
end

local function CaptureInput(input)
	if not target then
		return
	end
	if input == "ESCAPE" or input == "LeftButton" then
		StopCapture()
		return
	end
	if input == "RightButton" then
		target.setKey(nil)
		StopCapture()
		return
	end
	local chord = Chord(input)
	if chord then
		target.setKey(chord)
		StopCapture()
	end
end

local function StartCapture(button, getKey, setKey)
	-- SetPropagateKeyboardInput is restricted in combat: no key capture until it ends.
	if InCombatLockdown() then
		return
	end
	if not capture then
		capture = CreateFrame("Button", nil, UIParent)
		capture:RegisterForClicks("AnyUp")
		capture:EnableKeyboard(true)
		capture:SetPropagateKeyboardInput(false)
		capture:SetScript("OnKeyDown", function(_, key) CaptureInput(key) end)
		capture:SetScript("OnClick", function(_, mouseButton) CaptureInput(mouseButton) end)
		capture:SetScript("OnHide", StopCapture)
	end
	StopCapture()
	target = { button = button, getKey = getKey, setKey = setKey }
	capture:SetParent(button) -- closes with the settings panel
	capture:ClearAllPoints()
	capture:SetAllPoints(button)
	capture:SetFrameLevel(button:GetFrameLevel() + 5)
	capture:Show()
	button:SetText(L["Press a key"])
end
S.CaptureInput = function(input) if capture then CaptureInput(input) end end -- for tests

-- A key the addon binds itself (override bindings, say only while a mode is on), on a Blizzard
-- settings button that shows it. getKey() returns the key or nil; setKey(key) gets the new chord
-- ("SHIFT-F", "BUTTON4") or nil to clear it.
function S:KeyButton(layout, name, getKey, setKey, tooltip)
	return self:Button(layout, name, function() return KeyText(getKey()) end, function(button)
		StartCapture(button, getKey, setKey)
	end, tooltip)
end

XpieUI:RegisterLib("Settings", 2, S)
XpieUI.Settings = S
