local c = dofile("tests/client.lua")
local account = {bnetAccountID=11, battleTag="Finch#2345", accountName="Hidden Name",
    gameAccountInfo={clientProgram="WoW", isOnline=true, isGameBusy=true}}
local secret = {}
function issecretvalue(v) return v==secret end
function BNGetNumFriends() return 2 end
local sends, actions, menus, hooks = {}, {}, {}, {}
C_BattleNet = {
    GetAccountInfoByID=function(id) if id==account.bnetAccountID then return account end end,
    GetFriendAccountInfo=function(i)
        if i==1 then return account end
        return {battleTag=secret, bnetAccountID=2}
    end,
    SendWhisper=function(id,text) table.insert(sends,{id,text}) end,
}
C_FriendList = {
    GetNumFriends=function() return 3 end,
    GetFriendInfoByIndex=function(i)
        if i==1 then return {connected=true, name="Wren Ash-Stone", classTag="MAGE", className="Mage",
            level=40, area="Fair Hills", afk=true} end
        if i==2 then return {connected=false, name="Dove Grey"} end
        return {name=secret}
    end,
    AddFriend=function(who) actions.friend=who end,
    AddIgnore=function(who) actions.ignore=who end,
}
C_PartyInfo = {InviteUnit=function(who) actions.invite=who end}
RAID_CLASS_COLORS = {MAGE={r=.3,g=.6,b=.9}}
CLASS_ICON_TCOORDS = {MAGE={0,.25,0,.25}}
function GetNumGuildMembers() return 1 end
function GetGuildRosterInfo() return "Mira Vale",nil,nil,43,"Priest","Bright Wood",nil,nil,true end
function GetGuildInfo(unit) if unit=="player" then return "Fictional Guild" end end
function GetNumGroupMembers() return 1 end
function IsInRaid() return true end
function UnitIsPlayer(unit) return unit=="raid1" end
NameUtil = {FormatUnitNameForDisplay=function() return "Rook Green" end}
function UnitClass() error("unavailable class") end
function UnitLevel() return 41 end
function IsAltKeyDown() return true end
local shift = false
function IsShiftKeyDown() return shift end
function SetItemRef() end
ChatFrameUtil = {InsertLink=function() end}
function hooksecurefunc(target, name, cb)
    if type(target)=="string" then hooks[target]=name else hooks[name]=cb end
end
Menu = {ModifyMenu=function(tag, cb) menus[tag]=cb end}
local ns = c.load()
c.event("ADDON_LOADED","iTell")
local ui, s = ns.ui, ns.store
s:Set("classColor", true)
s:Set("classIcon", true)
ui:NewChat(true)
local row = ui.contactRows[1]
c.click(ui.sources.Friends)
assert(row.peer.name=="Wren Ash-Stone" and not ui.contactRows[2].peer)
assert(row.hint:match("Away") and row.hint:match("Mage") and row.hint:match("Fair Hills"))
assert(row.caption._textColor[2]==.6 and row.caption:GetText():find("UI%-Classes"))
for _, field in ipairs({"showLevel", "showClass", "showZone"}) do s:Set(field, false) end
assert(ui:ContactHint(row.peer)=="Away")
s:Set("showZone", true)
assert(ui:ContactHint(row.peer)=="Away • Fair Hills")
c.click(ui.sources.Guild)
assert(row.hint:find("Fictional Guild"))
s:Set("showGuild", false)
assert(not ui:ContactHint(row.peer):find("Fictional Guild"))
s:Set("showClass", true)
c.click(ui.sources.Group)
assert(ui:ContactUnit(row.peer)=="raid1")
assert(not row.hint:find("unavailable class"))
c.click(ui.sources["Battle.net"])
assert(row.hint:find("Busy") and row.hint:find("WoW") and not row.hint:find("Hidden"))
assert(row.peer.tag=="Finch#2345" and not ui.contactRows[2].peer)
c.click(row)
assert(s.active.tag=="Finch#2345" and #sends==0)
local battleFriend = s.active
account.gameAccountInfo.isGameBusy=false
c.event("PLAYER_LOGIN")
assert(ui.recipientHint.hint:find("Online") and ui.recipientHint.hint:find("WoW"))
s:Set("showGame", false)
account.gameAccountInfo.isGameAFK=true
c.event("BN_FRIEND_INFO_CHANGED")
assert(ui.recipientHint.hint:find("Away") and not ui.recipientHint.hint:find("WoW"))
local function receive(i)
    c.event("CHAT_MSG_BN_WHISPER","hello","Hidden Name","","","","","",0,0,"",i,"",account.bnetAccountID)
end
account.battleTag="FINCH#2345"
receive(101)
assert(s.active.tag=="FINCH#2345" and ui.recipient:GetText()=="FINCH#2345")
local blade = "|cffa335ee|Hitem:42001:1900:0:0:0:0:0:0:60|h[Starfall Blade]|h|r"
ui.input:SetText("Try ")
ui.input:SetFocus()
shift=true
hooks.InsertLink(blade)
assert(ui.input:GetText()=="Try "..blade and #sends==0, "new characters can Shift-click gear into a draft")
c.click(ui.send)
assert(#sends==1 and sends[1][1]==11 and sends[1][2]=="Try "..blade)
shift=false
account.battleTag="Another#2345"
ui.input:SetText("keep")
c.click(ui.send)
assert(#sends==1 and ui.input:GetText()=="keep")
ui:NewChat(true)
ui.nameBox:SetText("Wren")
c.fire(ui.nameBox,"OnTabPressed")
local t = s.active
assert(t.name=="Wren Ash-Stone" and ui.input:HasFocus())
local link = "|Hitem:1|h[Map]|h"
s:Set("insertLinks",false)
shift=true
hooks.InsertLink(link)
assert(ui.input:GetText()=="")
s:Set("insertLinks",true)
shift=false
hooks.InsertLink(link)
assert(ui.input:GetText()=="")
shift=true
function IsModifiedClick(binding) return false end
hooks.InsertLink(blade)
assert(ui.input:GetText()=="", "respect a remapped chat link modifier")
shift=false
function IsModifiedClick(binding) return binding=="CHATLINK" end
ChatFrameUtil.GetActiveWindow=function() return {} end
hooks.InsertLink(blade)
ChatFrameUtil.GetActiveWindow=nil
hooks.InsertLink(secret)
hooks.InsertLink("|Hcensoredmessage:1|h[hidden]|h")
assert(ui.input:GetText()=="")
hooks.InsertLink(link)
assert(ui.input:GetText()==link)
ui.input:ClearFocus()
hooks.InsertLink(link)
assert(ui.input:GetText()==link)
local function contactMenu(thread)
    local root = {CreateButton=function(self, label, cb)
        assert(not self[label], "duplicate menu entry: "..label)
        self[label]=cb
    end}
    ui:ContactMenu(thread,root)
    return root
end
t.alias="Healer"
local invite=assert(contactMenu(t)["Invite to group"],"allow invites independently of friend and ignore actions")
invite()
assert(actions.invite=="Wren Ash-Stone", "invite the full character name, including a hyphenated surname")
actions.invite=nil
s:Set("socialActions",true)
assert(not contactMenu(battleFriend)["Invite to group"])
ui:SetOption(ns.fields.showGroupInvite,false)
local root=contactMenu(t)
assert(not root["Invite to group"])
invite()
root["Ignore player"]()
root["Add friend"]()
assert(not actions.invite and actions.ignore==t.name and actions.friend==t.name)
ui:SetOption(ns.fields.showGroupInvite,true)
s:Set("streamer",true)
assert(not contactMenu(t)["Invite to group"])
invite()
s:Set("streamer",false)
C_ChatInfo = {InChatMessagingLockdown=function() return true end}
assert(not contactMenu(t)["Invite to group"])
invite()
C_ChatInfo.InChatMessagingLockdown=nil
assert(not actions.invite, "recheck privacy and restrictions when an open menu is clicked")
C_PartyInfo=nil
assert(not contactMenu(t)["Invite to group"])
function InviteUnit(who) actions.invite=who end
contactMenu(t)["Invite to group"]()
assert(actions.invite=="Wren Ash-Stone")
t.alias=nil
s:Set("socialMenus",true)
menus.MENU_UNIT_BN_FRIEND(nil,root,{name="Hidden Name"})
assert(not root["Open in iTell"])
menus.MENU_UNIT_FRIEND(nil,root,{name="Dove Grey"})
root["Open in iTell"]()
assert(s.active.name=="Dove Grey" and ui:ContactHint(s.active)=="Offline")
hooks.SetItemRef("player:Rook Green:42", nil, "LeftButton")
assert(s.active.name=="Dove Grey")
s:Set("nameClick","alt")
hooks.SetItemRef("player:Rook Green:42", nil, "LeftButton")
assert(s.active.name=="Rook Green")
s:Favorite(t,true)
ui:NewChat(true)
c.click(ui.sources.Favorites)
assert(row.peer==t)
s:Set("streamer",true)
ui:ApplyAlerts()
assert(not row.caption:GetText():find("Wren") and row.hint=="")
C_ChatInfo = {InChatMessagingLockdown=function() return true end}
c.event("FRIENDLIST_UPDATE")
c.click(ui.sources["Battle.net"])
assert(not row.peer)
print("contacts: rosters, BattleTags, privacy, completion, social actions and link hooks passed")
