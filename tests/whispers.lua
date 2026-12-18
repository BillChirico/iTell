local c = dofile("tests/client.lua")
local active, timers, sends = nil, {}, {}
local secret = {}
function issecretvalue(value) return value == secret end
function hooksecurefunc(object, method, after)
    local original = assert(object[method])
    object[method] = function(...)
        original(...)
        after(...)
    end
end
C_Timer = {After=function(delay, callback)
    if delay == 0 then timers[#timers+1] = callback end
end}
local function tick()
    local ready = timers
    timers = {}
    for _, callback in ipairs(ready) do callback() end
end
ChatFrameUtil = {
    GetActiveWindow=function() return active end,
    ActivateChat=function(box)
        active = box
        box:Show()
        box:SetFocus()
        box:UpdateHeader()
    end,
}
C_ChatInfo = {SendChatMessage=function(text, kind, _, recipient)
    sends[#sends+1] = {text, kind, recipient}
end}
function BNet_GetBNetIDAccount(target)
    if target == "Robin" then return 7 end
end
C_BattleNet = {GetAccountInfoByID=function(id)
    if id == 7 then return {battleTag="Robin#1278", bnetAccountID=id} end
end}

-- WoW resolves the target before updating the header. A menu action can
-- activate the edit box before its slash command has been parsed.
local function chatBox(kind, target)
    local box = CreateFrame("EditBox", nil, UIParent)
    function box:GetChatType() return self.kind end
    function box:GetTellTarget() return self.target end
    function box:UpdateHeader() end
    function box:ClearChat()
        active = nil
        self.kind, self.target = "SAY", nil
        self:SetText("")
        self:Hide()
    end
    box.kind, box.target = kind, target
    ChatFrameUtil.ActivateChat(box)
    return box
end
local ns = c.load()
c.event("ADDON_LOADED", "iTell")
local ui, store = ns.ui, ns.store
local box = chatBox("SAY")
box:SetText("/w Lark ")
box:UpdateHeader()
tick()
assert(box:HasFocus() and not ui.frame:IsShown(), "let WoW finish resolving the recipient")
box.kind, box.target = "WHISPER", "Lark Vale-Stone"
box:SetText("")
box:UpdateHeader()
tick()
assert(ui.chat:IsVisible() and ui.input:HasFocus() and not active, "start the whisper in iTell before sending")
local lark = store.active
assert(lark.key == "wow:lark vale-stone" and #lark.lines == 0 and #sends == 0)
ui.input:SetText("save this draft")

-- A second native window can already have the target when it gets focus.
local second = chatBox("BN_WHISPER", "Robin")
second.setText = 1
tick()
assert(second:HasFocus() and store.active == lark)
second.setText = 0
tick()
assert(not active and ui.input:HasFocus() and store.active.key == "bn:robin#1278")
assert(ui.input:GetText() == "" and store.drafts[lark.key] == "save this draft")

local function start(kind, target, text)
    box.kind, box.target = kind, target
    box:SetText(text or "")
    ChatFrameUtil.ActivateChat(box)
    tick()
end
start("WHISPER", "Lark Vale-Stone")
assert(ui.input:HasFocus() and store.active == lark and ui.input:GetText() == "save this draft")
start("WHISPER", "Robin", "ready to go")
assert(ui.input:HasFocus() and store.active.key == "wow:robin" and ui.input:GetText() == "ready to go")
assert(#sends == 0 and #store.active.lines == 0)
c.fire(ui.input, "OnEnterPressed")
assert(#sends == 1 and sends[1][1] == "ready to go" and sends[1][3] == "Robin")
assert(#store.active.lines == 0)
c.event("CHAT_MSG_WHISPER_INFORM", "ready to go", "Robin")
assert(#store.active.lines == 1)

-- Unresolved identities, a conflicting draft or a canceled start must
-- leave native chat and the current iTell conversation alone.
c.click(ui.minimize)
local function staysNative(kind, target, text)
    start(kind, target, text)
    assert(active == box and box:HasFocus() and box:GetText() == (text or "") and not ui.frame:IsShown())
end
staysNative("WHISPER", "Lark Vale-Stone", "different draft")
assert(store.drafts[lark.key] == "save this draft")
staysNative("WHISPER", "Robin", "/w Lark ")
staysNative("WHISPER", "Robin", "|Hcensoredmessage:1|h[hidden]|h")
staysNative("WHISPER", secret)
staysNative("BN_WHISPER", "Unknown")
staysNative("WHISPER", "")
staysNative("GUILD", "Robin", "ordinary chat")
store:Set("strangers", "requests")
c.event("CHAT_MSG_WHISPER", "a request", "Finch Grey")
local request = store.threads["wow:finch grey"]
staysNative("WHISPER", "Finch Grey")
assert(request.request and request.unread == 1 and not request.tab)
lark.ignored = true
staysNative("WHISPER", "Lark Vale-Stone")
lark.ignored = nil
store:Set("streamer", true)
staysNative("WHISPER", "Robin")
store:Set("streamer", false)
store:Set("startWhispers", false)
staysNative("WHISPER", "Robin")
store:Set("startWhispers", true)
box:UpdateHeader()
box:ClearChat()
tick()
assert(not ui.frame:IsShown() and not active, "Escape cancels a pending start")
box.kind, box.target = "WHISPER", "Robin"
ChatFrameUtil.ActivateChat(box)
C_ChatInfo.InChatMessagingLockdown = function() return true end
tick()
assert(box:HasFocus() and not ui.frame:IsShown() and #sends == 1)
box:ClearChat()
C_ChatInfo.InChatMessagingLockdown = nil

-- The two settings are independent, including after a reload.
ui:ShowOptions()
ui:SettingsTopic(ui.settings, 7, 1)
local hide, redirect = unpack(ui.settings.controls)
assert(hide.field == ns.fields.hideWhispers and redirect.field == ns.fields.startWhispers)
c.click(hide.switch)
assert(not ui.opts.hideWhispers and ui.opts.startWhispers)
c.click(ui.minimize)
start("WHISPER", "Robin")
assert(ui.input:HasFocus() and not active)
ui:ShowOptions()
c.click(redirect.switch)
c.event("PLAYER_LOGOUT")
local saved = ns.NewStore(iTellDB).options
assert(saved.hideWhispers == false and saved.startWhispers == false)
print("whispers: native starts, delayed targets, Battle.net, drafts, opt-out and safe fallbacks passed")
