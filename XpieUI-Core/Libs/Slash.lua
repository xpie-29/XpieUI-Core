-- Slash: Core owns /xui, the family's one slash command. Each addon registers its short name
-- (NewAddon does it from opts.slash):
--   Slash:Register("fff", "XpieUI: Fishing For Fun", function(msg) ... end)
-- Typing:
--   /xui                   opens the XpieUI settings page
--   /xui list              lists the family addons by name (without "XpieUI: ")
--   /xui debug             turns the family debug switch on or off
--   /xui fff               calls fff's handler with ""
--   /xui fffJournal arg    calls it with "journal arg" (same as /xui fff journal arg)
-- Names match case-insensitively; the longest registered name that starts the word wins.
-- Core's own words (list, debug, help) only match exactly, so they never hide an addon name.
local L = XpieUI.L

local Slash = { modules = {}, commands = {} }

function Slash:Register(name, title, handler)
	name = name:lower()
	self.modules[name] = { name = name, title = title, handler = handler }
end

-- Core's own /xui words: Slash:RegisterCommand("debug", fn).
function Slash:RegisterCommand(word, handler)
	self.commands[word:lower()] = handler
end

-- No "XpieUI" in the list (design doc §1): addon titles lose their "XpieUI: " prefix.
local function ShortTitle(title)
	return (tostring(title):gsub("^XpieUI:%s*", ""))
end

function Slash:List()
	XpieUI.Say(L["/xui opens the settings. Each addon: /xui <addon><command>"])
	local names = {}
	for name in pairs(self.modules) do
		names[#names + 1] = name
	end
	table.sort(names)
	for _, name in ipairs(names) do
		XpieUI.Say(("  /xui %s - %s"):format(name, ShortTitle(self.modules[name].title)))
	end
	XpieUI.Say("  /xui debug - " .. L["Turn debug output on or off"])
end

function Slash:Run(msg)
	local word, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
	local lower = word:lower()
	if lower == "" then
		local command = self.commands[""]
		if command then
			command(rest)
		else
			self:List()
		end
		return
	end
	if self.commands[lower] then
		self.commands[lower](rest)
		return
	end
	local found
	for name, module in pairs(self.modules) do
		if lower:sub(1, #name) == name and (not found or #name > #found.name) then
			found = module
		end
	end
	if not found then
		self:List()
		return
	end
	local command = lower:sub(#found.name + 1)
	found.handler(command ~= "" and (rest ~= "" and command .. " " .. rest or command) or rest)
end

Slash:RegisterCommand("list", function() Slash:List() end)
Slash:RegisterCommand("help", function() Slash:List() end)

SLASH_XPIEUI1 = "/xui"
SlashCmdList.XPIEUI = function(msg)
	Slash:Run(msg)
end

XpieUI:RegisterLib("Slash", 1, Slash)
