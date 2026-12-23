local c = dofile("tests/client.lua")
local hidden, locked = {}, false
function issecretvalue(v) return v == hidden end
C_ChatInfo = {InChatMessagingLockdown=function() return locked end}
RAID_CLASS_COLORS = {
    MAGE={r=.25,g=.7,b=1}, DRUID={r=1,g=.45,b=.1}, DEATHKNIGHT={r=.8,g=.1,b=.2},
}
LOCALIZED_CLASS_NAMES_FEMALE = {DRUID="Druidesse"}
local friend = {connected=true, name="Finch", className="Mage"}
C_FriendList = {GetNumFriends=function() return 1 end, GetFriendInfoByIndex=function() return friend end}
local game = {isOnline=true, clientProgram="WoW", className="Druidesse"}
local account = {battleTag="Finch#2345", bnetAccountID=15, gameAccountInfo=game}
function BNGetNumFriends() return 1 end
C_BattleNet = {
    GetAccountInfoByID=function(id) if id == 15 then return account end end,
    GetFriendAccountInfo=function() return account end,
}
local lookups = 0
function GetPlayerInfoByGUID(guid)
    lookups = lookups+1
    if guid == "Player-1-ABCD" then return "Mage", "MAGE" end
    if guid == "Player-1-BCDE" then return hidden, hidden end
    error("unknown player")
end

local ns = c.load()
c.event("ADDON_LOADED", "iTell")
local ui, store = ns.ui, ns.store
local function set(key,value) ui:SetOption(ns.fields[key],value) end
local function row(key)
    for _, b in ipairs(ui.side.rows) do
        if b:IsVisible() and b.thread.key == key then return b end
    end
    error("missing sidebar row " .. key)
end
local function check(key, class)
    local b = row(key)
    local rgb = b.caption._textColor
    local color = RAID_CLASS_COLORS[class]
    if color then
        assert(rgb[1]==color.r and rgb[2]==color.g and rgb[3]==color.b, key .. " should use " .. class)
    else
        local role = b.thread == store.active and "ink" or "text"
        local hex = ui:Hex(role)
        assert(rgb[1]==tonumber(hex:sub(1,2),16)/255 and rgb[2]==tonumber(hex:sub(3,4),16)/255
            and rgb[3]==tonumber(hex:sub(5,6),16)/255, key .. " should use the theme")
    end
end

local char, bn = "wow:finch", "bn:finch#2345"
ui:Start("Finch")
c.event("CHAT_MSG_BN_WHISPER","hello","Friend","","","","","",0,0,"",57,"Player-1-ABCD",15)
check(char)
check(bn)
set("classColor",true)
check(char,"MAGE")
check(bn,"DRUID")
assert(row(bn).avatar.presence:IsVisible() and not row(bn).caption:GetText():find("•",1,true))
assert(row(bn).badge.caption:GetText()=="1" and row(bn).badge:IsVisible())
c.click(row(bn))
check(char,"MAGE")
check(bn,"DRUID")
game.className = "Death Knight"
c.event("BN_FRIEND_INFO_CHANGED")
check(bn,"DEATHKNIGHT")
game.clientProgram = "App"
c.event("BN_FRIEND_INFO_CHANGED")
check(bn)
game.clientProgram, game.className, game.classToken = "WoW", nil, "druid"
c.event("BN_FRIEND_INFO_CHANGED")
check(bn,"DRUID")
game.classToken, game.classID = nil, 11
C_CreatureInfo = {GetClassInfo=function(id) if id==11 then return {classFile="DRUID"} end end}
c.event("BN_FRIEND_INFO_CHANGED")
check(bn,"DRUID")
assert(lookups==0, "never use a Battle.net chat GUID to infer a character class")

local colors = RAID_CLASS_COLORS
RAID_CLASS_COLORS = nil
C_ClassColor = {GetClassColor=function(token) return colors[token] end}
c.event("FRIENDLIST_UPDATE")
assert(row(char).caption._textColor[1]==colors.MAGE.r, "use the client class palette when the global table is absent")
RAID_CLASS_COLORS = colors
C_ClassColor = nil
set("classColor",false)
check(char)
check(bn)
set("classAccent",true)
check(char,"MAGE")
check(bn,"DRUID")
store.threads[char].color="00FF00"
ui:RefreshSidebar()
assert(row(char).caption._textColor[2]==1, "custom contact color takes precedence")
set("classColor",true)
set("highContrast",true)
check(char)
check(bn)
set("highContrast",false)
set("streamer",true)
check(char)
check(bn)
assert(not row(bn).caption:GetText():find("Finch"))
set("streamer",false)
set("classAccent",false)
game.isOnline=false
c.event("BN_FRIEND_INFO_CHANGED")
check(bn)

-- Non-friends can have a public sender class for this session only.
local function whisper(kind, who, id, guid)
    c.event("CHAT_MSG_"..kind,"Hi",who,"","","","","",0,0,"",id,guid)
end
whisper("WHISPER_INFORM", "Sage", 58, "Player-1-ABCD")
whisper("WHISPER", "Sage", 59, hidden)
assert(lookups==0)
check("wow:sage")
whisper("WHISPER", "Sage", 60, "Player-1-BCDE")
whisper("WHISPER", "Sage", 61, "Player-1-CDEF")
check("wow:sage")
whisper("WHISPER", "Sage", 62, "Player-1-ABCD")
check("wow:sage","MAGE")
ui.side.search:SetText("Sage")
check("wow:sage","MAGE")
locked=true
ui:RefreshSidebar()
check("wow:sage")
locked=false
ui.side.search:SetText("")
check("wow:sage","MAGE")
check(bn)
c.event("PLAYER_LOGOUT")
local function verify(value)
    assert(value~="MAGE" and value~="Player-1-ABCD","do not save class data or GUIDs")
    if type(value)=="table" then for _, item in pairs(value) do verify(item) end end
end
verify(iTellDB)
print("class colors: sidebar names, roster updates, sender fallback, privacy and overrides passed")
