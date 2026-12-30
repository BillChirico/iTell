local c = dofile("tests/client.lua")
local locked, guild, censored = false, "Silver Leaf", nil
local sends, serial = {}, 0
LE_PARTY_CATEGORY_HOME, LE_PARTY_CATEGORY_INSTANCE = 1,2
function IsInGroup(category) return category==1 or category==2 end
function IsInRaid(category) return category==1 end
function IsInGuild() return true end
function GetGuildInfo() return guild end
function UnitGUID(unit) if unit=="player" then return "Player-1" end end
C_ChatInfo = {
    InChatMessagingLockdown=function() return locked end,
    IsChatLineCensored=function(id) return id==censored end,
    SendChatMessage=function(text,kind,_,target) sends[#sends+1]={text,kind,target} end,
}
local ns = c.load()
local click, fire, event = c.click, c.fire, c.event
event("ADDON_LOADED","iTell")
event("PLAYER_LOGIN")
local ui,store = ns.ui,ns.store
local pane = ui.channelPane
local function message(kind,name,guid)
    serial=serial+1
    event("CHAT_MSG_"..kind,"Public line "..serial,name,"","","","","",0,0,"",serial,guid or "Player-2")
end
local function sender(index)
    local row=assert(pane.rows[index or 1])
    assert(row.name._kind=="FontString" and row.name:IsVisible())
    assert(row.sender._kind=="Button" and row.sender:IsVisible() and row.sender:IsEnabled())
    local width=math.min(row.name:GetWidth(),row.name:GetUnboundedStringWidth())
    assert(row.sender:GetWidth()>=width and row.sender:GetWidth()<=width+6 and row.sender:GetHeight()>0)
    return row.sender
end
local function whisper(name)
    local thread=assert(store.active)
    assert(ui.chat:IsVisible() and ui.input:HasFocus() and not pane.input:HasFocus())
    assert(thread.key=="wow:"..name:lower() and thread.name==name and #thread.lines==0)
    assert(#sends==0)
    return thread
end

-- The leader star is decoration. A numbered layer suffix comes off while
-- the surname stays intact. Neither the bubble nor our own name opens a tab.
ui:SetOption(ns.fields.senderNames,true)
ui:ShowChannel("PARTY")
message("PARTY_LEADER","Mira Vale-Stone-CAMWOWUS1Realm2")
message("PARTY","Rook Vale","Player-1")
local first,own=pane.rows[1],pane.rows[2]
assert(first.name:GetText()=="★ Mira Vale-Stone" and own.name:GetText()=="You")
assert(not own.sender:IsVisible() or not own.sender:IsEnabled())
fire(own.sender,"OnClick","LeftButton")
fire(first.sender,"OnClick","RightButton")
click(first)
local item
function SetItemRef(link) item=link end
fire(first,"OnHyperlinkClick","item:42","[Ring]","LeftButton")
assert(item=="item:42")
assert(not next(store.threads))
pane.input:SetFocus()
pane.input:SetText("Party draft")
click(sender())
local mira=whisper("Mira Vale-Stone")
assert(not pane:IsVisible() and ui.channels.PARTY.draft=="Party draft")
ui.input:SetText("Private draft")
ui:CloseThread(mira)
ui:ShowChannel("RAID")
message("RAID_LEADER","Mira Vale-Stone")
local button=sender()
fire(button,"OnMouseDown","LeftButton")
click(button)
assert(whisper("Mira Vale-Stone")==mira and ui.input:GetText()=="Private draft" and #store.tabs==1)
ui:ShowChannel("PARTY")
assert(pane.input:GetText()=="Party draft")
ui:ShowChannel("GUILD")
message("GUILD","Finn Hollow")
click(sender())
local finn=whisper("Finn Hollow")
ui.input:SetText("Only for Finn")

-- In Split, the right composer switches recipients without disturbing
-- the selected channel, its draft, or the previous whisper.
ui:SetOption(ns.fields.layout,"split")
ui.frame:SetSize(820,398)
ui:ShowChannel("INSTANCE_CHAT")
message("INSTANCE_CHAT_LEADER","Mira Vale-Stone")
pane.input:SetFocus()
pane.input:SetText("Dungeon draft")
click(sender())
assert(whisper("Mira Vale-Stone")==mira and ui.input:GetText()=="Private draft")
assert(ui.channelID=="INSTANCE_CHAT" and pane:IsVisible() and pane.input:GetText()=="Dungeon draft")
assert(store.drafts[finn.key]=="Only for Finn")
fire(ui.input,"OnEnterPressed")
assert(#sends==1 and sends[1][1]=="Private draft" and sends[1][2]=="WHISPER" and sends[1][3]==mira.name)

-- Revalidate the sender and privacy state on release, even before repaint.
ui:ShowChannel("GUILD")
local guildRow,guildButton=pane.rows[1],sender()
local function blocked(b)
    fire(b,"OnClick","LeftButton")
    assert(store.active==mira and #store.tabs==2 and #sends==1)
end
finn.ignored=true
blocked(guildButton)
finn.ignored=nil
censored=guildRow.line.id
blocked(guildButton)
censored=nil
store:Set("strangers","requests")
message("GUILD","Finch Grey")
local pending=sender(2)
event("CHAT_MSG_WHISPER","Request","Finch Grey")
local request=assert(store.threads["wow:finch grey"])
blocked(pending)
assert(request.request and not request.tab and request.unread==1)
locked=true
blocked(guildButton)
event("ADDON_RESTRICTION_STATE_CHANGED")
assert(not guildButton:IsVisible() and guildRow.name:GetText()=="")
blocked(guildButton)
locked=false
event("ADDON_RESTRICTION_STATE_CHANGED")
ui:SetOption(ns.fields.streamer,true)
assert(not guildButton:IsVisible() and guildRow.name:GetText()=="")
blocked(guildButton)
ui:SetOption(ns.fields.streamer,false)
click(ui.minimize)
blocked(guildButton)
assert(not ui.frame:IsShown())
ui:ShowChannel("GUILD")

-- Recycled rows must not act on the name that replaced a pressed button.
for i=1,20 do message("GUILD","Scout "..string.char(64+i)) end
local row=pane.rows[2]
local pressed=sender(2)
local old=row.line
GameTooltip=CreateFrame("Frame")
function GameTooltip:SetOwner(owner) self.owner=owner end
function GameTooltip:IsOwned(owner) return self.owner==owner end
fire(pressed,"OnEnter")
assert(GameTooltip:GetText():find(old.name,1,true))
fire(pressed,"OnMouseDown","LeftButton")
fire(pane.log,"OnMouseWheel",3)
assert(row.line~=old and row.sender==pressed and pressed:IsVisible() and not GameTooltip:IsShown())
GameTooltip=nil
blocked(pressed)
local replacement=row.line.name
local offset=pane.log:GetVerticalScroll()
fire(pressed,"OnMouseDown","LeftButton")
click(pressed)
assert(store.active.name==replacement and ui.input:HasFocus() and #sends==1)
assert(pane.log:GetVerticalScroll()==offset and row.line.name==replacement)
local active=store.active
local stale=sender(1)
guild="Moon Grove"
click(stale)
assert(store.active==active and #store.tabs==3 and #sends==1)
print("channel whispers: public names, drafts, split recipients, stale clicks and privacy passed")
