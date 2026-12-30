local c = dofile("tests/client.lua")
local locked, member, sends = true, true, 0
local instance = true
local formatted, raw = newproxy(true), newproxy(true)
local inspected, leaked = false, false
for _,value in ipairs({formatted,raw}) do
    getmetatable(value).__tostring = function()
        inspected = true
        error("protected text")
    end
end
function issecretvalue(value) return rawequal(value,formatted) or rawequal(value,raw) end

-- The game can display an opaque value without exposing it to Lua. The
-- ordinary test client converts all text to strings, so model that sink here.
local widget = getmetatable(CreateFrame("Frame")).__index
local setText = widget.SetText
function widget:SetText(text)
    if rawequal(text,raw) or text=="raw event" then leaked=true end
    if rawequal(text,formatted) then
        assert(self._kind=="FontString")
        self._text=text
        return
    end
    return setText(self,text)
end

LE_PARTY_CATEGORY_HOME, LE_PARTY_CATEGORY_INSTANCE = 1, 2
function IsInGroup(category)
    return category==LE_PARTY_CATEGORY_HOME or category==LE_PARTY_CATEGORY_INSTANCE and instance
end
function IsInRaid(category) return category==1 end
function IsInGuild() return member end
function GetGuildInfo() if member then return "Silver Leaf" end end
local censored = {}
C_ChatInfo = {
    InChatMessagingLockdown=function() return locked end,
    SendChatMessage=function() sends=sends+1 end,
    IsChatLineCensored=function(id)
        if id==21 then return nil end
        if id==22 then return raw end
        if id==23 then error("unavailable") end
        return censored[id]==true
    end,
}
local tells,active,draft = {},nil,""
local box = {GetText=function() return draft end}
ChatFrameUtil = {
    GetActiveWindow=function() return active end,
    ChooseBoxForSend=function() return box end,
    SendTell=function(name,frame) tells[#tells+1]={name,frame} end,
    OpenChat=function() error("no automatic chat handoff") end,
}
local function window(name)
    local frame = CreateFrame("ScrollingMessageFrame",name,UIParent)
    local lines = {}
    function frame:add(kind,id,text)
        lines[#lines+1]={text=text,event="CHAT_MSG_"..kind,args={[1]=raw,[11]=id}}
    end
    function frame:GetNumMessages() return #lines end
    function frame:GetMessageInfo(index)
        local line=assert(lines[index])
        return line.text,.3,.7,1,4,0,0,line.event,line.args
    end
    return frame
end
local general, other = window("ChatFrame1"),window("ChatFrame3")
DEFAULT_CHAT_FRAME, CHAT_FRAMES = general,{"ChatFrame1","ChatFrame3"}
local function event(kind,id,text)
    c.event("CHAT_MSG_"..kind,text or "raw event","Mira Vale","","","","","",0,0,"",id,"Player-2")
end
local ns = c.load()
c.event("ADDON_LOADED","iTell")
c.event("PLAYER_LOGIN")
local ui = ns.ui
local pane,channels = ui.channelPane,ui.channels
local function expect(...)
    c.update(.3)
    assert(pane.live:IsVisible() and pane.native:IsVisible())
    assert(not pane.log:IsVisible() and not pane.input:IsVisible())
    local count = 0
    for i,row in pairs(pane.live.rows) do
        if row:IsVisible() then
            count=count+1
            assert(row._kind=="FontString" and rawequal(row._text,(select(i,...))),"wrong native line at "..i)
        else
            assert(row._text=="")
        end
    end
    assert(count==select("#",...),"missing or duplicate native lines")
    assert(not inspected and not leaked)
end
local function cleared()
    assert(not pane.live:IsVisible() and not pane.native:IsVisible())
    for _,row in pairs(pane.live.rows) do assert(row._text=="") end
end

-- A native window can process the event before or after iTell. No backfill
-- from earlier sessions, and duplicates in two windows appear only once.
general:add("PARTY",1,"Earlier party")
ui:ShowChannel("PARTY")
expect()
local link = "player:Mira Vale:2:PARTY:0"
local first = "|cffaaaaff[Party]|r |H"..link.."|h[Mira]|h: Ready?"
general:add("PARTY",2,first)
other:add("PARTY",2,first)
event("PARTY",2)
event("PARTY_LEADER",3,raw)
other:add("PARTY_LEADER",3,formatted)
general:add("GUILD",3,"Wrong audience")
event("RAID",4)
general:add("RAID",4,"[Raid] Prepare")
event("RAID_LEADER",5)
other:add("RAID_LEADER",5,"[Raid Leader] Pull")
event("GUILD",6)
other:add("GUILD",6,"[Guild] Welcome!")
event("PARTY",2)
expect(formatted,first)

-- Only a public player link from a visible row can open WoW's whisper
-- editor. The client can still protect the displayed text of that link.
c.fire(pane.live,"OnHyperlinkClick",link,formatted,"LeftButton")
assert(#tells==1 and tells[1][1]=="Mira Vale" and tells[1][2]==DEFAULT_CHAT_FRAME)
local function blocked(target,button)
    c.fire(pane.live,"OnHyperlinkClick",target,formatted,button or "LeftButton")
    assert(#tells==1 and sends==0 and not next(ns.store.threads) and not inspected and not leaked)
end
blocked(raw)
blocked("item:2")
blocked(link,"RightButton")
blocked("player:Mira Vale:2:GUILD:0")
blocked("player:Mira Vale")
blocked("player:Mira Vale:1:PARTY:0")
active=box
blocked(link)
active=nil
draft="Native draft"
blocked(link)
assert(pane.nativeHint:GetText()=="Finish your current WoW message first." and draft=="Native draft")
draft=raw
blocked(link)
draft=""
box.setText=1
blocked(link)
box.setText=0
local log,original = nil,print
print=function(text) log=text end
SlashCmdList.ITELL("debug")
print=original
assert(log:find("2 tracked, 2 matched",1,true) and not log:find("Mira",1,true))
ui:ShowChannel("RAID")
expect("[Raid Leader] Pull","[Raid] Prepare")
c.fire(pane.live,"OnMouseWheel",1)
expect("[Raid] Prepare")
blocked("player:Mira Vale:5:RAID_LEADER:0")
assert(pane.latest:IsVisible())
event("RAID",7)
general:add("RAID",7,"[Raid] Moving")
expect("[Raid] Prepare")
c.fire(pane.live,"OnMouseWheel",-1)
expect("[Raid Leader] Pull","[Raid] Prepare")
c.click(pane.latest)
expect("[Raid] Moving","[Raid Leader] Pull","[Raid] Prepare")
assert(not pane.latest:IsVisible())
ui:ShowChannel("GUILD")
expect("[Guild] Welcome!")
event("INSTANCE_CHAT",8,raw)
other:add("INSTANCE_CHAT",8,"[Instance] Ready")
general:add("PARTY",8,"Wrong audience")
event("INSTANCE_CHAT_LEADER",9,raw)
general:add("INSTANCE_CHAT_LEADER",9,formatted)
ui:ShowChannel("INSTANCE_CHAT")
expect(formatted,"[Instance] Ready")
ui:ShowChannel("PARTY")
expect(formatted,first)

-- Only public positive line numbers with an explicit uncensored result
-- qualify. A subsequent render must check the game's decision again.
censored[20]=true
for _,id in ipairs({0,-1,1.5,"7",raw,20,21,22,23}) do
    event("PARTY",id)
    general:add("PARTY",id,"Must stay hidden")
end
event("PARTY",nil)
general:add("PARTY",nil,"No number")
expect(formatted,first)
censored[2]=true
blocked(link)
ui:RefreshChannelPane()
expect(formatted)
assert(not channels:Send("PARTY","Do not queue"))
for _,id in ipairs(ns.channelIDs) do
    local room=channels[id]
    assert(#room.lines==0 and room.unread==0 and room.incoming==0 and room.draft=="")
end

-- Concealing the pane must scrub the widgets. Streamer events cannot be
-- recovered by toggling back, and a new guild must not see its predecessor.
ui.frame:Hide()
cleared()
ui:ShowChannel("PARTY")
expect(formatted)
ui:SetOption(ns.fields.streamer,true)
cleared()
event("GUILD",24)
general:add("GUILD",24,"Concealed")
ui:SetOption(ns.fields.streamer,false)
ui:ShowChannel("GUILD")
expect("[Guild] Welcome!")
member=false
blocked("player:Mira Vale:6:GUILD:0")
c.event("PLAYER_GUILD_UPDATE","player")
cleared()
member=true
c.event("PLAYER_GUILD_UPDATE","player")
assert(not pane:IsVisible() and ui.side.channels.GUILD:IsVisible())
c.click(ui.side.channels.GUILD)
expect()
ui:ShowChannel("PARTY")
expect(formatted)
locked=false
c.update(.3)
cleared()
assert(pane.log:IsVisible() and pane.input:IsVisible() and #channels.PARTY.lines==0)
locked=true
c.event("ADDON_RESTRICTION_STATE_CHANGED")
expect()
-- Keep a bounded index of public IDs. Do not display a prior party's
-- lines after a home group reset even if the window still contains them.
for id=100,260 do
    event("PARTY",id,raw)
    general:add("PARTY",id,formatted)
end
c.update(.3)
assert(#channels.PARTY.liveIDs==150 and channels.PARTY.liveIDs[1]==111)
assert(pane.live.rows[1]:IsVisible() and #channels.PARTY.lines==0)
event("INSTANCE_CHAT",262,raw)
general:add("INSTANCE_CHAT",262,"[Instance] Inside")
c.event("GROUP_JOINED",LE_PARTY_CATEGORY_HOME)
expect()
event("PARTY",261,raw)
c.update(.01)
assert(pane.empty:IsVisible())
other:add("PARTY",261,formatted)
expect(formatted)
-- The home reset left the instance intact. A new instance must retire
-- its own live rows even if membership stayed true between reports.
ui:ShowChannel("INSTANCE_CHAT")
expect("[Instance] Inside")
c.event("GROUP_JOINED",LE_PARTY_CATEGORY_INSTANCE)
expect()
event("INSTANCE_CHAT_LEADER",263,raw)
other:add("INSTANCE_CHAT_LEADER",263,formatted)
expect(formatted)
instance=false
c.event("GROUP_LEFT",LE_PARTY_CATEGORY_INSTANCE)
cleared()
assert(not ui.side.channels.INSTANCE_CHAT:IsVisible() and not channels.INSTANCE_CHAT.liveIDs)
event("INSTANCE_CHAT",264,raw)
general:add("INSTANCE_CHAT",264,"Not a member")
instance=true
c.event("GROUP_JOINED",LE_PARTY_CATEGORY_INSTANCE)
ui:ShowChannel("INSTANCE_CHAT")
expect()
ui:ShowChannel("PARTY")
expect(formatted)
c.event("PLAYER_LOGOUT")
assert(sends==0 and not next(ns.store.threads) and not iTellDB.channels and #iTellDB.history==0)
print("channel mirror: opaque native rows, channel isolation, censorship and cleanup passed")
