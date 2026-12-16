local c = dofile("tests/client.lua")
local click = c.click
-- Only stub the native dropdown. Exercise the real tab click and menu actions.
local menu
MenuUtil = {CreateContextMenu = function(owner, build)
    menu = {owner=owner}
    function menu:CreateTitle(text) self.name = text end
    function menu:CreateButton(label, action) self[label] = action end
    function menu:CreateDivider() end
    build(owner, menu)
end}
local ns = c.load()
c.event("ADDON_LOADED", "Bill's Chat")
local ui, s = ns.ui, ns.store
local function command(alias, args)
    for key, callback in pairs(SlashCmdList) do
        local i = 1
        while _G["SLASH_" .. key .. i] do
            if _G["SLASH_" .. key .. i] == alias then return callback(args) end
            i = i + 1
        end
    end
    error("not registered: " .. alias)
end
command("/bc", "options")
assert(ui.settings:IsVisible())
command("/bchat", "Fen Grey")
local fen = s.active
ui.input:SetText("draft for Fen")
command("/billschat", "Mira Vale")
local mira = s.active
ui.input:SetText("draft for Mira")
c.event("CHAT_MSG_WHISPER", "Hello", fen.name)
click(ui.tabs[1], "MiddleButton")
assert(#s.tabs == 1 and s.active == mira and not fen.tab, "middle-click should close the clicked tab")
assert(ui.input:GetText() == "draft for Mira" and ui.input:HasFocus())
assert(s:Unread() == 0 and #s:Find("hello") == 1, "closed tab must stay in history without reopening itself")
c.event("CHAT_MSG_WHISPER", "Welcome back", fen.name)
click(ui.tabs[2], "RightButton")
assert(menu and menu.owner == ui.tabs[2] and menu.name == "Fen Grey", "right-click must show a menu for its tab")
assert(s.active == mira and fen.unread == 1)
menu["Mute"]()
assert(fen.muted and not mira.muted and fen.unread == 1)
click(ui.tabs[2], "RightButton")
menu["Unmute"]()
assert(not fen.muted)
click(ui.tabs[2], "RightButton")
menu["Mark as read"]()
assert(s:Unread() == 0 and s.active == mira)
click(ui.tabs[2], "RightButton")
assert(not menu["Mark as read"])
menu["Reply"]()
assert(s.active == fen and ui.input:GetText() == "draft for Fen" and ui.input:HasFocus())
click(ui.tabs[2], "RightButton")
menu["Close tab"]()
assert(s.active == mira and ui.input:GetText() == "draft for Mira")
click(ui.tabs[1], "MiddleButton")
assert(#s.tabs == 0 and ui.compose:IsVisible())
-- On a partial second page the clicked thread can be different from the active one.
for _, name in ipairs({"Mira Vale", "Fen Grey", "Rook", "Sky"}) do command("/bc", name) end
assert(ui.tabs[1].thread.name == "Sky")
click(ui.tabs[1], "MiddleButton")
assert(ui.tabs[3].thread == s.active and s.active.name == "Rook")
print("tabs: aliases, active and background clicks, menu actions, overflow and drafts passed")
