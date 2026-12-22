-- ProfessionTab: a tab of our own on the game's profession window (ProfessionsFrame), shown only for
-- one profession, next to Blizzard's own tabs, with an "opens to" choice. Moved from Fishing For Fun's
-- journal (its Collection tab on the Fishing window). This took the most debugging of anything in the
-- family; the reasons are in the comments, and the tests cover each case.
--
-- Blizzard pieces (checked against the 12.1.7 UI source, Gethe/wow-ui-source, Blizzard_Professions):
--   ProfessionsFrame: a TabSystemOwner. AddNamedTab(name, page) adds a tab and its page; SetTab(tabID)
--     shows it and sizes the window to page:GetDesiredPageWidth(). UpdateTabs() runs on every
--     profession change; it's hooked (hooksecurefunc) to show our tab only for our profession.
--     GetProfessionInfo(): professionID / parentProfessionID. recipesTabID: Blizzard's Journal tab.
--   The page reports the native Journal page's width (CraftingPage:GetDesiredPageWidth()), so the
--     window never resizes when switching tabs.
--   C_TradeSkillUI.OpenTradeSkill(skillLineID) / CloseTradeSkill() open and close the window. The
--     window's code (Blizzard_Professions) loads on demand: the tab attaches when it does.
--
--   local ProfessionTab = XpieUI:Lib("ProfessionTab", 1)
--   local tab = ProfessionTab:New({
--     profession = 356,                    -- the profession's base skill line (its child lines count too)
--     name = "Collection",                 -- the tab's label
--     createPage = function(professionsFrame) return page end,  -- once, when the window code is there
--     opensTo = function() return "ours" end,  -- "ours" or "native": the page the window opens to
--   })
--   tab:Open()         the window on our tab, opening the window if needed; false if it didn't open
--   tab:OpenNative()   the window on Blizzard's Journal page; false if it didn't open
--   tab:Close()        closes the window if it's open
--   tab:IsShown()      our page is on screen
--   tab.frame, tab.page, tab.tabID    once attached (nil before)
-- Several tabs on one profession work (Fishing For Fun's Collection and Atlas): each answers opensTo for itself,
-- and the window opens to the one that says "ours", or Blizzard's page when none does (tests cover each case).
local ProfessionTab = {}
local TabMixin = {}

local MAX_RETRIES = 30 -- frames to keep retrying a dropped switch to our tab

function TabMixin:IsOurs(professionsFrame)
	local info = professionsFrame.GetProfessionInfo and professionsFrame:GetProfessionInfo()
	local profession = self.opts.profession
	return info ~= nil and (info.professionID == profession or info.parentProfessionID == profession)
end

-- After each UpdateTabs: our tab only for our profession, and open it if Open asked for it, or if the
-- window just opened and our page is the one it opens to.
function TabMixin:AfterUpdateTabs(professionsFrame)
	if not (professionsFrame.TabSystem and professionsFrame:IsVisible()) then
		return
	end
	-- Wait until the window shows our profession: on the first open it shows before its data arrives
	-- (GetProfessionInfo gives professionID 0 then, which Blizzard's own Refresh treats as not ready),
	-- and it can still name the profession opened before. Closing the window stops the wait.
	if self.justOpened and self:IsOurs(professionsFrame) then
		self.justOpened = false
		if self.opts.opensTo() == "ours" then
			self.pending = true
		elseif not self.pending and professionsFrame:GetTab() == self.tabID then
			-- It remembered our tab from last time; the setting says Blizzard's page.
			professionsFrame:SetTab(professionsFrame.recipesTabID)
		end
	end
	if not self:IsOurs(professionsFrame) then
		professionsFrame.TabSystem:SetTabShown(self.tabID, false)
		professionsFrame.TabSystem:Layout()
		if professionsFrame:GetTab() == self.tabID then
			professionsFrame:SetTab(professionsFrame.recipesTabID)
		end
		return
	end
	if self.pending then
		-- Blizzard's SetTab does nothing while the window is mid tab change (ProfessionsMixin:SetTab,
		-- self.changingTabs), which can happen while a fresh client fills in the window: our switch
		-- was dropped and the window stayed on Journal. So check it took, and try again next frame.
		professionsFrame:SetTab(self.tabID)
		if professionsFrame:GetTab() == self.tabID then
			self.pending, self.retries = false, nil
		else
			self.retries = (self.retries or 0) + 1
			if self.retries > MAX_RETRIES then
				self.pending, self.retries = false, nil
				return
			end
			C_Timer.After(0, function()
				if self.pending and professionsFrame:IsVisible() then
					self:AfterUpdateTabs(professionsFrame)
				end
			end)
		end
	end
end

function TabMixin:Attach()
	local pf = ProfessionsFrame
	if self.frame or not (pf and pf.AddNamedTab and pf.CraftingPage) then
		return
	end
	local page = self.opts.createPage(pf)
	page:SetFrameLevel(pf.CraftingPage:GetFrameLevel())
	-- Same width as the native Journal page: switching tabs never resizes the window.
	function page:GetDesiredPageWidth()
		return pf.CraftingPage:GetDesiredPageWidth()
	end
	self.frame, self.page = pf, page
	self.tabID = pf:AddNamedTab(self.opts.name, page)
	hooksecurefunc(pf, "UpdateTabs", function(frame)
		self:AfterUpdateTabs(frame)
	end)
	-- Opened any way (spellbook, profession button, Open): the next UpdateTabs picks the page. OnShow
	-- may come before or after the window's own UpdateTabs, so check once more next frame.
	pf:HookScript("OnHide", function()
		self.justOpened = false
		if self.retries then -- closed while a dropped switch was being retried: forget it
			self.pending, self.retries = false, nil
		end
	end)
	pf:HookScript("OnShow", function(frame)
		self.justOpened = true
		C_Timer.After(0, function()
			if self.justOpened then
				self:AfterUpdateTabs(frame)
			end
		end)
	end)
	if pf:IsVisible() then
		pf:UpdateTabs()
	end
end

function TabMixin:Open()
	local pf = self.frame
	if pf and pf:IsShown() and self:IsOurs(pf) then
		pf:SetTab(self.tabID)
		return true
	end
	-- Open the window; our tab opens when it's ready (AfterUpdateTabs). The window code may not be
	-- loaded yet: the tab attaches on its ADDON_LOADED.
	self.pending = true
	if not C_TradeSkillUI.OpenTradeSkill(self.opts.profession) then
		self.pending = false
		return false
	end
	return true
end

function TabMixin:OpenNative()
	local pf = self.frame
	if pf and pf:IsShown() and self:IsOurs(pf) then
		pf:SetTab(pf.recipesTabID)
		return true
	end
	return C_TradeSkillUI.OpenTradeSkill(self.opts.profession) and true or false
end

function TabMixin:Close()
	if ProfessionsFrame and ProfessionsFrame:IsShown() then
		C_TradeSkillUI.CloseTradeSkill()
	end
end

function TabMixin:IsShown()
	return self.page ~= nil and self.page:IsVisible() == true
end

function ProfessionTab:New(opts)
	assert(opts and opts.profession and opts.name and opts.createPage and opts.opensTo,
		"ProfessionTab:New: opts.profession, name, createPage and opensTo")
	local tab = setmetatable({ opts = opts, pending = false }, { __index = TabMixin })
	tab:Attach()
	if not tab.frame then
		local events = CreateFrame("Frame")
		events:RegisterEvent("ADDON_LOADED")
		events:SetScript("OnEvent", function(frame, _, name)
			if name ~= "Blizzard_Professions" then
				return
			end
			frame:UnregisterEvent("ADDON_LOADED")
			tab:Attach()
			if tab.pending and ProfessionsFrame:IsVisible() then
				tab:AfterUpdateTabs(ProfessionsFrame)
			end
		end)
	end
	return tab
end

XpieUI:RegisterLib("ProfessionTab", 1, ProfessionTab)
