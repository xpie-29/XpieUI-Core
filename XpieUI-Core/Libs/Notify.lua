-- Notify: messages for the player, worded and shown the way the game shows its own. The family rule:
-- nothing in game names XpieUI or an addon, so no chat prefix and no addon title.
--   local Notify = XpieUI:Lib("Notify", 1)
--   Notify.Alert(L["Fishing mode on."])   -- yellow text in the middle of the screen, like the game's
--                                          -- own notices (UIErrorsFrame)
--   Notify.System(L["You stopped fishing. ..."])  -- a line in chat in the system message color,
--                                          -- like "You are now Away" (ChatTypeInfo.SYSTEM)
-- Replies to a slash command go through addon:Print, which is Notify.System too (no prefix, Addon v3).
-- Debug output (addon:Debug, XpieUI.Warn) is the only chat that may name an addon: the player turns it on.
local Notify = {}

function Notify.Alert(text)
	local color = YELLOW_FONT_COLOR
	if UIErrorsFrame then
		UIErrorsFrame:AddMessage(text, color and color.r or 1, color and color.g or 1, color and color.b or 0)
	else
		Notify.System(text)
	end
end

function Notify.System(text)
	local info = ChatTypeInfo and ChatTypeInfo.SYSTEM
	local frame = DEFAULT_CHAT_FRAME
	if frame then
		frame:AddMessage(text, info and info.r or 1, info and info.g or 1, info and info.b or 0)
	else
		print(text)
	end
end

XpieUI:RegisterLib("Notify", 1, Notify)
