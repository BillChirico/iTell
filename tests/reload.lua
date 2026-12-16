-- Use separate event registries to model the client unloading and loading the add-on.
local function login()
    local c = dofile("tests/client.lua")
    local ns = c.load()
    c.event("ADDON_LOADED", "iTell")
    return c, ns.ui, ns.store
end

local account = {battleTag="Rook#1073", accountName="Private ID", bnetAccountID=12}
local sent = {}
C_BattleNet = {
    GetAccountInfoByID = function(id) if id == account.bnetAccountID then return account end end,
    GetFriendAccountInfo = function() return account end,
    SendWhisper = function(id, text) sent[#sent+1] = { id, text } return true end,
}
function BNGetNumFriends() return 1 end
C_ChatInfo = { SendChatMessage = function() error("wrong transport") end }
local c, ui, s = login()
local function receive()
    c.event("CHAT_MSG_BN_WHISPER", "Hello", "Private ID", "", "", "", "", "", 0, 0, "", 81, "", 12)
end
receive()
assert(ui.frame:IsShown() and ui.recipient:GetText() == "Rook#1073")
ui.input:SetText("private draft")
c.event("CHAT_MSG_WHISPER", "hello again", "Rook")
assert(s:Unread() == 1 and #s.tabs == 2)
s:Set("launcher", "unread")
s:Set("font", 18)
c.event("PLAYER_LOGOUT")
assert(iTellDB.options.font == 18 and #iTellDB.history == 2)
local function forbidden(value)
    if type(value) == "table" then
        for _, item in pairs(value) do forbidden(item) end
    else
        assert(value ~= "Private ID" and value ~= "private draft" and value ~= 12)
    end
end
forbidden(iTellDB)

c, ui, s = login()
assert(#s.tabs == 2 and s:Unread() == 1 and ui.launcher:IsVisible())
assert(ui.input._font[2] == 18)
c.click(ui.launcher)
assert(s.active.name == "Rook" and not s.active.tag)
assert(ui.side:IsVisible() and ui.side.rows[2].thread.tag=="Rook#1073")
c.click(ui.side.rows[2])
assert(s.active.tag == "Rook#1073" and ui.input:GetText() == "")
account.bnetAccountID = 888
ui.input:SetText("hey")
c.click(ui.send)
assert(#sent == 1 and sent[1][1] == 888 and sent[1][2] == "hey")
c.event("CHAT_MSG_BN_WHISPER_INFORM", "hey", "Private ID", "", "", "", "", "", 0, 0, "", 99, "", 888)
assert(#s.active.lines == 2 and s.active.lines[2].out)
c.click(ui.minimize)
assert(not ui.launcher:IsVisible())
s:Set("restore", false)
c.event("PLAYER_LOGOUT")

c, ui, s = login()
assert(#s.tabs == 0 and #s:Find("") == 2 and not ui.launcher:IsVisible())
SlashCmdList.ITELL("history")
c.click(ui.rows[1].open)
assert(s.active.tag == "Rook#1073" and #s.tabs == 1)
assert(ui.side.rows[1].thread == s.active and not ui.side.rows[2]:IsVisible(),
    "only the conversation reopened from history belongs in the sidebar")
local link
function SetItemRef(value) link = value end
c.fire(ui.bubbles[1], "OnHyperlinkClick", "item:42", "[Test]", "LeftButton")
assert(link == "item:42")
-- A failed desktop notification API must not block display of a whisper.
s:Set("flash", true)
function FlashClientIcon() error("not available") end
c.click(ui.minimize)
c.event("CHAT_MSG_WHISPER", "Hi", "Wren Ash")
assert(ui.frame:IsVisible() and ui.recipient:GetText() == "Wren Ash")
-- Sending through Blizzard chat must select the verified BattleTag, even
-- when a character with the same display name has a separate conversation.
ui:Start("Rook")
c.event("CHAT_MSG_BN_WHISPER_INFORM", "From chat", "Private ID", "", "", "", "", "", 0, 0, "", 100, "", 888)
assert(s.active.key == "bn:rook#1073" and ui.recipient:GetText() == "Rook#1073")
assert(ui.bubbles[3].body:GetText() == "From chat" and #sent == 1)
print("reload: Battle.net ID changes, separated tabs, persistence, links and launcher passed")

s:Set("unreadStrip", true)
c.event("CHAT_MSG_WHISPER", "Read later", "Rook")
c.event("PLAYER_LOGOUT")
c, ui, s = login()
assert(#s.tabs == 0 and ui.strip:IsVisible() and ui.strip.rows[1].thread.key == "wow:rook",
    "the minimized strip must still show unread history with tab restoration disabled")
c.click(ui.strip.rows[1])
assert(ui.side.rows[1].thread == s.active and s.active.key == "wow:rook" and not ui.side.rows[2]:IsVisible())
print("reload: unread strip opens a saved conversation without restoring other sidebar rows")
