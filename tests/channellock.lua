local c = dofile("tests/client.lua")
local locked, party, raid, guild = true, true, true, "Silver Leaf"
local instance = true
local opens, sends, active, nativeText = {}, 0, nil, ""
local secret = {}
LE_PARTY_CATEGORY_HOME, LE_PARTY_CATEGORY_INSTANCE = 1, 2
function issecretvalue(value) return value == secret end
function IsInGroup(category)
    if category == LE_PARTY_CATEGORY_INSTANCE then return instance end
    return category == LE_PARTY_CATEGORY_HOME and party
end
function IsInRaid(category) return category == 1 and raid end
function IsInGuild() return guild ~= nil end
function GetGuildInfo() return guild end
C_ChatInfo = {
    InChatMessagingLockdown=function() return locked end,
    SendChatMessage=function() sends=sends+1 end,
}
DEFAULT_CHAT_FRAME = {}
local box = {GetText=function() return nativeText end}
ChatFrameUtil = {
    GetActiveWindow=function() return active end,
    ChooseBoxForSend=function(frame) assert(frame==DEFAULT_CHAT_FRAME) return box end,
    OpenChat=function(text,frame)
        assert(frame==DEFAULT_CHAT_FRAME)
        opens[#opens+1]=text
        return box
    end,
}
local ns = c.load()
c.event("ADDON_LOADED","iTell")
c.event("PLAYER_LOGIN")
local ui = ns.ui
local pane,channels = ui.channelPane,ui.channels
local function message(text)
    c.event("CHAT_MSG_GUILD",text,"Mira Vale")
end

-- Entering an instance before the add-on loads must still offer native chat.
-- Nothing opens until clicked, and only the selected command is handed over.
for id,cmd in pairs({PARTY="/p",RAID="/raid",GUILD="/g"}) do
    ui:ShowChannel(id)
    assert(pane.native:IsVisible() and not pane.input:IsVisible() and not pane.log:IsVisible())
    assert(pane.native.caption:GetText():find(cmd,1,true))
    local count = #opens
    c.click(pane.native)
    assert(#opens==count+1 and opens[#opens]==cmd.." " and sends==0)
end
assert(#opens==3)
ui:ShowChannel("RAID")
raid=false
c.click(pane.native)
assert(#opens==3 and not pane.native:IsVisible(),"never fall through to another audience")
party=false
c.event("GROUP_ROSTER_UPDATE")
-- A separate instance group does not make the regular party available.
ui:ShowChannel("PARTY")
assert(not ui.side.channels.PARTY:IsVisible() and not pane:IsVisible())
assert(ui.side.channels.GUILD:IsVisible() and #opens==3 and sends==0)
assert(ui.side.channels.INSTANCE_CHAT:IsVisible())
ui:ShowChannel("INSTANCE_CHAT")
assert(pane.native:IsVisible() and pane.native.caption:GetText():find("/i",1,true))
instance=false
c.click(pane.native)
assert(not ui.side.channels.INSTANCE_CHAT:IsVisible() and not pane:IsVisible() and #opens==3 and sends==0)
ui:ShowChannel("GUILD")
message(secret)
message("restricted")
assert(#channels.GUILD.lines==0)

-- A native draft or deferred command must survive even after losing focus.
active=box
c.click(pane.native)
active=nil
nativeText="Other conversation"
c.click(pane.native)
nativeText=secret
c.click(pane.native)
nativeText=""
box.setText=1
c.click(pane.native)
box.setText=0
assert(#opens==3 and sends==0)
local open = ChatFrameUtil.OpenChat
ChatFrameUtil.OpenChat=function() error("unavailable") end
c.click(pane.native)
assert(pane.nativeHint:GetText():find("/g",1,true))
ChatFrameUtil.OpenChat=open
ui:SetOption(ns.fields.streamer,true)
c.fire(pane.native,"OnClick")
assert(not pane.native:IsVisible() and #opens==3)
ui:SetOption(ns.fields.streamer,false)
ui:ShowChannel("GUILD")

-- Lock or unlock without the restriction event, including an audience
-- change. Old drafts are only restored for the same guild.
locked=false
c.update(.3)
assert(not channels.locked and pane.log:IsVisible() and pane.input:IsVisible() and pane.detail:GetText()==guild)
c.fire(pane.native,"OnClick")
assert(#opens==3)
pane.input:SetText("Keep this draft")
message("Before zoning")
locked=true
c.update(.3)
assert(channels.locked and pane.input:GetText()=="" and pane.native:IsVisible())
ui:SetOption(ns.fields.layout,"split")
ui.frame:SetSize(820,398)
SlashCmdList.ITELL("Mira Vale")
ui.input:SetText("Private")
ui:ShowChannel("GUILD")
c.click(pane.native)
assert(#opens==4 and opens[4]=="/g " and sends==0 and ui.input:GetText()=="Private")
ChatFrameUtil.OpenChat=nil
ui:RefreshChannelPane()
assert(not pane.native:IsVisible() and pane.nativeHint:GetText():find("/g",1,true))
ChatFrameUtil.OpenChat=open
SLASH_GUILD1="/hermandad"
ui:RefreshChannelPane()
assert(pane.native.caption:GetUnboundedStringWidth()<=pane.native.caption:GetWidth())
c.click(pane.native)
assert(opens[5]=="/hermandad " and sends==0)
locked=false
c.update(.3)
assert(pane.input:GetText()=="Keep this draft" and #channels.GUILD.lines==1)
locked=true
c.event("ADDON_RESTRICTION_STATE_CHANGED")
guild="Willow Guard"
locked=false
c.update(.3)
assert(pane.detail:GetText()==guild and pane.input:GetText()=="" and #channels.GUILD.lines==0)
assert(not pane.input:HasFocus() and sends==0)
locked=true
c.event("ZONE_CHANGED_NEW_AREA")
assert(channels.locked and pane.native:IsVisible())
guild="River Guard"
locked=false
message("First line after lockdown")
assert(channels.GUILD.detail==guild and #channels.GUILD.lines==1 and pane.input:IsVisible())
-- Polling can also discover membership loss before the roster event.
guild=nil
locked=true
c.update(.3)
assert(not pane:IsVisible() and not ui.splitVisible and ui.compose:IsVisible())
assert(ui.input:GetText()=="Private" and ui.chat:GetWidth()==ui.frame:GetWidth())

-- An instance alone restores Split view. Only a click can open /i, and
-- neither the neighboring whisper nor a previous instance draft goes to WoW.
instance=secret
c.event("GROUP_ROSTER_UPDATE")
assert(not channels.INSTANCE_CHAT.available and not ui.splitVisible)
instance=true
c.event("GROUP_JOINED",LE_PARTY_CATEGORY_INSTANCE)
assert(ui.splitVisible and ui.channelID=="INSTANCE_CHAT" and pane.native:IsVisible())
assert(not channels.PARTY.available and not channels.RAID.available and not pane.input:IsVisible())
assert(#opens==5 and not channels:Send("INSTANCE_CHAT","Never queue"))
c.click(pane.native)
assert(#opens==6 and opens[6]=="/i " and ui.input:GetText()=="Private" and sends==0)
locked=false
c.event("ADDON_RESTRICTION_STATE_CHANGED")
pane.input:SetText("First instance")
assert(channels.INSTANCE_CHAT.draft=="First instance")
locked=true
c.event("ADDON_RESTRICTION_STATE_CHANGED")
instance=false
-- The roster can report the loss before an explicit GROUP_LEFT.
c.event("GROUP_ROSTER_UPDATE")
assert(not ui.splitVisible and not pane:IsVisible() and channels.INSTANCE_CHAT.draft=="")
instance=true
c.event("GROUP_JOINED",LE_PARTY_CATEGORY_INSTANCE)
locked=false
c.update(.3)
assert(pane.input:IsVisible() and pane.input:GetText()=="" and ui.input:GetText()=="Private")
assert(#opens==6 and sends==0)
print("channel lockdown: native commands, protected drafts, zone transitions and automatic recovery passed")
