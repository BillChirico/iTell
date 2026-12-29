local client = dofile("tests/client.lua")
local ns = client.load()
local store = ns.NewStore({}, {})
local ui = setmetatable({store=store, opts=store.options, colors={}, channels={}, frame=CreateFrame("Frame",nil,UIParent)}, {__index=ns.UI})
local sends, changes = {}, 0
function ui:ChannelLabel(id) return id end
function ui:ChannelIcon() return "Contacts" end
function ui:ChannelColor() return .7,.8,1 end
function ui:RefreshChannelButtons() changes=changes+1 end
function ui:LeaveChannel() self.channelPane:Hide() end
for _,id in ipairs({"PARTY","RAID","GUILD"}) do
    ui.channels[id]={id=id, lines={}, draft="", unread=0, available=true}
end
function ui.channels:Send(id,text)
    if self.fail then return nil,"Send failed" end
    sends[#sends+1]={id=id,text=text}
    return true
end

ui:BuildChannelPane()
local pane, party, raid = ui.channelPane, ui.channels.PARTY, ui.channels.RAID
assert(not pane:IsShown())
local function show(id)
    ui.channelID=id
    pane:Show()
    ui:RefreshChannelPane()
end
ui:LayoutChannelPane(0,44,300,354,true)
show("PARTY")
assert(pane.input:IsVisible() and pane.destination:GetText()=="PARTY" and pane.bytes:GetText()=="0 / 255")
assert(not pane.back:IsVisible() and -select(5,pane.log:GetPoint())>=38)
pane.input:SetFocus()
pane.input:SetText("Healing")
assert(party.draft=="Healing" and pane.bytes:GetText()=="7 / 255" and changes>0)
show("RAID")
assert(pane.input:GetText()=="" and pane.destination:GetText()=="RAID")
pane.input:SetText("Ready")
ui.channels.fail=true
client.click(pane.send)
assert(#sends==0 and raid.draft=="Ready" and pane.input:GetText()=="Ready" and pane.status:GetText()=="Send failed")
ui.channels.fail=nil
ui.opts.enter=false
client.fire(pane.input,"OnEnterPressed")
assert(#sends==0)
ui.opts.enter=true
client.fire(pane.input,"OnEnterPressed")
assert(#sends==1 and sends[1].id=="RAID" and sends[1].text=="Ready")
assert(raid.draft=="" and pane.input:GetText()=="" and pane.input:HasFocus() and #raid.lines==0)
show("PARTY")
assert(pane.input:GetText()=="Healing")

-- Recheck the bound audience and the precise draft even if the UI has not refreshed.
ui.channelID="RAID"
client.fire(pane.send,"OnClick")
ui.channelID="PARTY"
party.draft="Changed"
client.fire(pane.input,"OnEnterPressed")
assert(#sends==1 and party.draft=="Changed")
ui:RefreshChannelPane()
local link="|cff9988cc|Hitem:14:7|h[Iron Ring]|h|r"
pane.input:SetFocus()
assert(not ui:InsertChannelLink("arbitrary text") and not ui:InsertChannelLink("|Hcensoredmessage:1|h[test]|h"))
assert(ui:InsertChannelLink(link) and party.draft=="Changed"..link)
ui.opts.insertLinks=false
assert(not ui:InsertChannelLink(link))
ui.opts.insertLinks=true
pane.input:SetText(("a"):rep(256))
assert(pane.bytes.iTellRole=="red")
client.fire(pane.input,"OnEnterPressed")
assert(#sends==1)

local function append(i)
    local line={time=time()+i, name="Mira Vale", text="Item "..i, class="DRUID", out=false}
    party.lines[#party.lines+1]=line
    party.unread=party.unread+1
end
for i=1,150 do append(i) end
party.unread=0
ui.opts.avatarMode="initials"
ui:RefreshChannelPane()
client.fire(pane.log,"OnMouseWheel",2)
local first=pane.rows[1].line
local used=#pane.rows
table.remove(party.lines,1)
append(151)
ui:RefreshChannelPane()
assert(party.unread==1 and pane.latest:IsVisible() and pane.rows[1].line==first and used<20)
show("RAID")
show("PARTY")
assert(pane.rows[1].line==first and party.unread==1)
ui:LayoutChannelPane(220,44,520,354,false)
ui:RefreshChannelPane()
assert(pane.back:IsVisible() and pane.rows[1].line==first)
client.click(pane.latest)
assert(party.unread==0 and not pane.latest:IsVisible())
append(152)
ui:RefreshChannelPane()
assert(party.unread==0 and pane.log:GetVerticalScroll()==pane.bottom)

-- An inactive room opens at the first unread. Increasing the window height
-- to fit the entire backlog is not an acknowledgement.
for i=1,8 do raid.lines[i]={time=time(),name="Rowan",text="Pull "..i} end
raid.unread=8
show("RAID")
assert(pane.rows[1].line==raid.lines[1] and raid.unread==8)
ui:LayoutChannelPane(0,44,740,700,false)
ui:RefreshChannelPane()
assert(raid.unread==8 and pane.latest:IsVisible())
client.click(pane.latest)
assert(raid.unread==0 and not pane.latest:IsVisible())
show("PARTY")

-- Streamer mode and chat restrictions must scrub both widgets and the composer.
pane.input:SetText("Unsent")
ui.opts.streamer=true
client.fire(pane.input,"OnEnterPressed")
ui:RefreshChannelPane()
assert(not pane.input:IsVisible() and pane.input:GetText()=="" and pane.rows[1].body:GetText()=="")
ui.opts.streamer=false
ui:RefreshChannelPane()
assert(pane.input:GetText()=="Unsent")
C_ChatInfo={InChatMessagingLockdown=function() return true end}
client.fire(pane.input,"OnEnterPressed")
ui:RefreshChannelPane()
assert(not pane.send:IsVisible() and not pane.input:IsVisible())
C_ChatInfo=nil
ui:RefreshChannelPane()
client.click(pane.back)
client.fire(pane.input,"OnEnterPressed")
assert(not pane:IsVisible() and #sends==1)
show("PARTY")
party.lines,party.draft={}, ""
client.fire(pane.send,"OnClick")
ui:RefreshChannelPane()
assert(#sends==1 and pane.input:GetText()=="")
party.available=false
ui:RefreshChannelPane()
assert(not pane.input:IsVisible() and pane.empty:IsVisible())
print("channel pane: routing, draft isolation, item links, scrolling, unread counts and privacy passed")

-- Exercise the real modified-click hook and native send with a second composer
-- open. A guild change detected only at send time must retire the old draft.
local guild,insert,delivery="Silverpine Guard"
function IsInGuild() return true end
function GetGuildInfo() return guild end
function IsModifiedClick(name) return name=="CHATLINK" end
ChatFrameUtil={InsertLink=function() end}
function hooksecurefunc(_,name,fn) if name=="InsertLink" then insert=fn end end
C_ChatInfo={SendChatMessage=function(...) delivery={...} end}
client.event("ADDON_LOADED","iTell")
local live = ns.ui
live:SetOption(ns.fields.layout,"split")
live.frame:SetSize(820,398)
SlashCmdList.ITELL("Mira Vale")
local view = live.channelPane
live.input:SetText("Private draft")
live:ShowChannel("GUILD")
view.input:SetFocus()
view.input:SetText("Gear ")
insert(link)
assert(view.input:GetText()=="Gear "..link and live.input:GetText()=="Private draft")
client.click(view.send)
assert(delivery[1]=="Gear "..link and delivery[2]=="GUILD" and not delivery[4])
assert(view.input:GetText()=="" and view.input:HasFocus() and live.input:GetText()=="Private draft")
delivery=nil
view.input:SetText("First guild only")
guild="Moon Valley"
client.click(view.send)
assert(not delivery and view.input:GetText()=="" and not view.input:HasFocus())
assert(view.detail:GetText()==guild and live.input:GetText()=="Private draft")
print("channel pane: focused link hook, native guild send and changed audience passed")
