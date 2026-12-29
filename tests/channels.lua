local c = dofile("tests/client.lua")
local filters, sent = {}, {}
local secret = {}
local party, raid, guild, group, size = true, false, "Moon Grove", 2, 4
local locked, failure = false, nil
LE_PARTY_CATEGORY_HOME, LE_PARTY_CATEGORY_INSTANCE = 1, 2
function issecretvalue(value) return value == secret end
function IsInGroup(category) return category == LE_PARTY_CATEGORY_HOME and party end
function IsInRaid(category) return category == LE_PARTY_CATEGORY_HOME and raid end
function IsInGuild() return guild ~= nil end
function GetGuildInfo() return guild end
function GetNumGroupMembers() return size end
function UnitInRaid(unit) if raid and unit == "player" then return 6 end end
function GetRaidRosterInfo(index) if index == 6 then return "Rook Vale", 0, group end end
function UnitGUID(unit) if unit == "player" then return "Player-1" end end
function UnitName(unit) if unit == "player" then return "Rook Vale" end end
RAID_CLASS_COLORS = {DRUID={r=1,g=.4,b=.1}}
function GetPlayerInfoByGUID(id) if id == "Player-2" then return "Druid", "DRUID" end end
ChatFrameUtil = {AddMessageEventFilter=function(event, fn) filters[event] = fn end}
C_ChatInfo = {
    InChatMessagingLockdown=function() return locked end,
    IsChatLineCensored=function(id) return id == 99 end,
    SendChatMessage=function(text, kind, language, target)
        assert(language == nil and target == nil)
        sent[#sent+1] = {text,kind}
        if failure == "error" then error("unavailable") end
        return failure
    end
}
local ns = c.load()
c.event("ADDON_LOADED","iTell")
c.event("PLAYER_LOGIN")
local ui = ns.ui
local channels = assert(ui.channels)
local p, r, g = channels.PARTY, channels.RAID, channels.GUILD
local changes = {}
local changed = ui.ChannelsChanged
function ui:ChannelsChanged(id, line)
    changes[#changes+1] = {id,line}
    changed(self,id,line)
end
local function message(kind, text, id, sender, guid)
    c.event("CHAT_MSG_"..kind, text, sender or "Mira Vale", "", "", "", "", "", 0, 0, "", id, guid)
end
local function rejected(id, text)
    local calls = #sent
    local ok, reason = channels:Send(id,text)
    assert(not ok and type(reason)=="string" and calls==#sent)
end
assert(p.available and not r.available and g.available and g.detail == guild)
assert(not filters.CHAT_MSG_GUILD and not filters.CHAT_MSG_PARTY and not filters.CHAT_MSG_RAID)
message("PARTY_LEADER", "Ready?", 1, "Mira Vale", "Player-2")
message("PARTY", "Ready?", 1)
message("PARTY", "Ready?", 2)
message("GUILD", "Welcome!", 3)
assert(#p.lines==2 and p.unread==2 and #g.lines==1 and g.unread==1)
assert(p.lines[1].leader and p.lines[1].name=="Mira Vale" and p.lines[1].class=="DRUID")
assert(p.lines[1].time and not p.lines[2].leader and changes[1][1]=="PARTY" and changes[1][2]==p.lines[1])
assert(not ui.frame:IsShown() and not ns.store.active and not next(ns.store.threads))
assert(ns.stats.events==0 and ns.store:Unread()==0)

-- Native sends are explicit and wait for the client's own chat event.
assert(channels:Send("PARTY","  Yes!  ") and #p.lines==2)
assert(#sent==1 and sent[1][1]=="  Yes!  " and sent[1][2]=="PARTY")
message("PARTY", "  Yes!  ", 4, "Rook Vale", "Player-1")
message("GUILD", "Hi", 5, "Rook Vale")
assert(p.lines[3].out and p.unread==2 and g.lines[2].out and g.unread==1)
rejected("RAID", "wrong audience")
rejected("WHISPER", "wrong audience")
rejected("OFFICER", "wrong audience")
rejected("Send", "not a channel")
rejected(secret, "hidden route")
for _, text in ipairs({"", " ", "line\nbreak", string.rep("é",128), secret, 23, "|Hcensoredmessage:1|h"}) do
    rejected("GUILD",text)
end
local legacy = 0
function SendChatMessage(text, kind) legacy=legacy+1 assert(kind=="GUILD") end
for _, result in ipairs({false, "error", secret}) do
    failure=result
    assert(not channels:Send("GUILD","Only once"))
end
assert(legacy==0 and #sent==4)
failure=nil
local send=C_ChatInfo.SendChatMessage
C_ChatInfo.SendChatMessage=nil
assert(channels:Send("GUILD",string.rep("a",255)) and legacy==1)
C_ChatInfo.SendChatMessage=send

message("GUILD", secret, 7)
message("GUILD", "hidden", 8, secret)
message("GUILD", "hidden", secret)
message("GUILD", "hidden", 99)
message("GUILD", "|Hcensoredmessage:101|h", 101)
message("OFFICER", "private", 102)
message("GUILD", "hidden", 103, "Mira Vale", secret)
locked=true
message("GUILD", "locked", 104)
rejected("GUILD","locked")
locked=false
ns.store:Set("streamer",true)
message("GUILD","masked",105)
rejected("GUILD","masked")
ns.store:Set("streamer",false)
assert(#g.lines==2 and g.unread==1)

-- Group size changes preserve a draft, a new intended audience invalidates it.
p.draft="party draft"
size=5
c.event("GROUP_ROSTER_UPDATE")
assert(p.draft=="party draft" and #p.lines==3)
raid, size=true, 20
c.event("GROUP_ROSTER_UPDATE")
assert(p.available and r.available and p.detail=="Group 2" and p.draft=="" and #p.lines==0 and p.unread==0)
assert(channels:Send("RAID","Pull") and sent[#sent][2]=="RAID")
message("RAID_LEADER","Pull",106,"Rook Vale","Player-1")
message("RAID","Ready",107)
message("PARTY","Group two",108)
assert(r.lines[1].out and r.lines[1].leader and r.unread==1 and p.unread==1)
ui:ShowChannel("PARTY")
local pane, calls = ui.channelPane, #sent
pane.input:SetFocus()
pane.input:SetText("Group two")
group=3
c.click(pane.send)
assert(#sent==calls and pane.input:GetText()=="" and not pane.input:HasFocus())
assert(p.detail=="Group 3" and p.draft=="" and #p.lines==0 and #r.lines==2)
pane.input:SetText("Group three")
failure=false
c.click(pane.send)
assert(p.draft=="Group three" and pane.input:GetText()==p.draft)
failure=nil
c.click(pane.send)
assert(#sent==calls+2 and sent[#sent][2]=="PARTY" and pane.input:GetText()=="" and #p.lines==0)
message("PARTY", "Group three", 109, "Rook Vale", "Player-1")
assert(pane.rows[1].line==p.lines[1] and p.lines[1].out)
ui:SetOption(ns.fields.clock,"off")
assert(not pane.rows[1].stamp:IsVisible(),"live channel timestamps must follow game settings")
locked=true
c.event("ADDON_RESTRICTION_STATE_CHANGED")
assert(not pane.input:IsVisible() and pane.rows[1].body:GetText()=="")
locked=false
c.event("ADDON_RESTRICTION_STATE_CHANGED")
assert(pane.input:IsVisible() and pane.rows[1].line==p.lines[1])
ui.frame:Hide()
g.draft="guild draft"
guild="Silver Leaf"
rejected("GUILD",g.draft)
assert(g.draft=="" and #g.lines==0 and g.detail==guild)
guild=nil
c.event("PLAYER_GUILD_UPDATE","player")
assert(not g.available)
rejected("GUILD","left guild")
r.draft="raid draft"
c.event("GROUP_LEFT",LE_PARTY_CATEGORY_INSTANCE)
assert(r.draft=="raid draft")
party, raid, size=false, false, 0
c.event("GROUP_LEFT",LE_PARTY_CATEGORY_HOME)
assert(r.draft=="" and #r.lines==0 and not p.available and not r.available)
rejected("PARTY","left party")
rejected("RAID","left raid")
party, size=true, 5
c.event("GROUP_JOINED",LE_PARTY_CATEGORY_HOME)
assert(p.available)
for i=1,170 do message("PARTY","line "..i,i+300) end
assert(#p.lines==150 and p.lines[1].text=="line 21" and p.unread==150)
message("PARTY","my reply",500,"Rook Vale","Player-1")
assert(#p.lines==150 and p.unread==149)
c.event("PLAYER_LOGOUT")
assert(not next(ns.store.threads) and not iTellDB.channels and #iTellDB.history==0)
print("channels: explicit routes, self echoes, restrictions, membership boundaries and session-only lines passed")
