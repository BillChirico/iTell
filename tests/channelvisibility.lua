local c = dofile("tests/client.lua")
local party, raid, instance, guild, locked = false, false, false, false, false
local menu, sends = nil, 0
LE_PARTY_CATEGORY_HOME, LE_PARTY_CATEGORY_INSTANCE = 1, 2
function IsInGroup(category) return category==1 and party or category==2 and instance end
function IsInRaid(category) return category==1 and raid end
function IsInGuild() return guild end
function GetGuildInfo() if guild then return "Silver Leaf" end end
function UnitInRaid() if raid then return 6 end end
function GetRaidRosterInfo() return "Mira Vale",0,2 end
C_ChatInfo = {
    InChatMessagingLockdown=function() return locked end,
    SendChatMessage=function() sends=sends+1 end,
}
MenuUtil = {CreateContextMenu=function(owner,build)
    menu={}
    function menu:CreateTitle() end
    function menu:CreateDivider() end
    function menu:CreateButton(label,action) self[label]=action end
    build(owner,menu)
end}
local ns = c.load()
local event,click = c.event,c.click
event("ADDON_LOADED","iTell")
event("PLAYER_LOGIN")
local ui,store = ns.ui,ns.store
local side,pane = ui.side,ui.channelPane
local mira = store:Add(ns.Character("Mira Vale"),"Hello",false)
ui:ShowThread(mira,true)
ui.input:SetText("Whisper draft")
local function x(w) return select(4,w:GetPoint()) end
local function y(w) return -select(5,w:GetPoint()) end
local function draft()
    assert(store.active==mira and store.drafts[mira.key]=="Whisper draft")
    assert(ui.input:GetText()=="Whisper draft" and sends==0)
end
local function available(id)
    return id=="PARTY" and (party or raid) or id=="RAID" and raid
        or id=="INSTANCE_CHAT" and instance or id=="GUILD" and guild
end
local function checkMenu(button)
    click(button)
    for _,id in ipairs(ns.channelIDs) do
        assert((menu[ui:ChannelLabel(id)]~=nil)==available(id),id.." menu visibility")
    end
end

-- All unused channel rows must be returned to the whisper list.
local top = y(side.headings[2])
local function checkRows()
    assert(side:IsVisible() and not side.rail and not side.channelsMenu:IsVisible())
    local edge=top
    for _,id in ipairs(ns.channelIDs) do
        local b=side.channels[id]
        assert(b:IsVisible()==available(id),id.." sidebar visibility")
        if b:IsVisible() then
            assert(y(b)>=edge and y(b)-edge<=6,"gap in channel rows")
            edge=y(b)+b:GetHeight()
        end
    end
    assert(y(side.headings[2])>=edge and y(side.headings[2])-edge<=8,"gap before whispers")
    checkMenu(ui.all)
end

-- Compact tabs and the split pane both divide the width among visible
-- channels. The separate Whispers tab belongs only to the compact view.
local function checkTabs()
    assert(pane:IsVisible() and not side:IsVisible())
    local edge,width=0,nil
    local function tab(b)
        assert(x(b)>=edge and x(b)-edge<=12,"gap in channel tabs")
        if width then assert(math.abs(width-b:GetWidth())<1) end
        width,edge=b:GetWidth(),x(b)+b:GetWidth()
    end
    for _,id in ipairs(ns.channelIDs) do
        local b=ui.channelTabs[id]
        assert(b:IsVisible()==available(id),id.." tab visibility")
        if b:IsVisible() then tab(b) end
    end
    assert(ui.channelWhispers:IsVisible()==(not ui.splitVisible))
    if not ui.splitVisible then tab(ui.channelWhispers) end
    assert(edge<=pane:GetWidth() and pane:GetWidth()-edge<=12,"unused tab space")
end

checkRows()
click(ui.sidebarToggle)
assert(side.rail and not side.channelsMenu:IsVisible())
local railTop=y(side.rows[1])
instance=true
event("GROUP_JOINED",LE_PARTY_CATEGORY_INSTANCE)
checkMenu(side.channelsMenu)
menu.Instance()
assert(ui.channelID=="INSTANCE_CHAT" and pane.destination:GetText()=="Instance")
instance=false
event("GROUP_LEFT",LE_PARTY_CATEGORY_INSTANCE)
assert(not side.channelsMenu:IsVisible() and y(side.rows[1])==railTop and ui.chat:IsVisible())
draft()
guild=true
event("PLAYER_GUILD_UPDATE","player")
checkMenu(side.channelsMenu)
assert(y(side.rows[1])>railTop and y(side.rows[1])>=y(side.channelsMenu)+side.channelsMenu:GetHeight())
local staleGuild=menu.Guild
click(ui.sidebarToggle)
checkRows()
party=true
event("GROUP_JOINED",LE_PARTY_CATEGORY_HOME)
checkRows()
click(side.channels.PARTY)
ui.frame:SetSize(520,398)
checkTabs()
pane.input:SetText("Home party")
instance=true
event("GROUP_JOINED",LE_PARTY_CATEGORY_INSTANCE)
checkTabs()
click(ui.channelTabs.INSTANCE_CHAT)
assert(pane.input:GetText()=="")
pane.input:SetText("Instance only")
click(ui.channelTabs.PARTY)
assert(pane.input:GetText()=="Home party")
party,raid=false,true
event("GROUP_ROSTER_UPDATE")
assert(ui.channels.PARTY.detail=="Group 2" and ui.channelID=="PARTY")
checkTabs()
locked=true
event("ADDON_RESTRICTION_STATE_CHANGED")
assert(pane.live:IsVisible())
checkTabs()
click(ui.channelTabs.INSTANCE_CHAT)
assert(pane.live:IsVisible() and ui.channelID=="INSTANCE_CHAT")
locked=false
event("ADDON_RESTRICTION_STATE_CHANGED")
ui.frame:SetSize(920,500)
checkRows()
instance=false
event("GROUP_LEFT",LE_PARTY_CATEGORY_INSTANCE)
checkRows()
assert(ui.channels.INSTANCE_CHAT.draft=="" and ui.channels.RAID.available)
click(side.channels.GUILD)
pane.input:SetFocus()
pane.input:SetText("Guild draft")
guild=false
event("PLAYER_GUILD_UPDATE","player")
assert(not pane.input:HasFocus() and ui.channels.GUILD.draft=="")
checkRows()
staleGuild()
c.fire(side.channels.GUILD,"OnClick")
assert(not pane:IsVisible() or ui.channelID~="GUILD")
draft()
click(side.channels.RAID)
pane.input:SetFocus()
pane.input:SetText("Raid draft")
raid=false
event("GROUP_LEFT",LE_PARTY_CATEGORY_HOME)
assert(ui.chat:IsVisible() and not pane:IsVisible() and not pane.input:HasFocus())
checkRows()
draft()

-- A menu may stay open while membership changes, before the roster event.
guild=true
event("PLAYER_GUILD_UPDATE","player")
checkMenu(ui.all)
ui.input:SetFocus()
guild=false
menu.Guild()
assert(ui.chat:IsVisible() and ui.input:HasFocus() and not pane:IsVisible())
event("PLAYER_GUILD_UPDATE","player")
draft()

-- Losing the selected room must not reopen a minimized window, interrupt
-- settings, or leave either return action pointing at a departed room.
for _,minimized in ipairs({true,false}) do
    guild=true
    event("PLAYER_GUILD_UPDATE","player")
    click(side.channels.GUILD)
    click(minimized and ui.minimize or ui.optionsButton)
    guild=false
    event("PLAYER_GUILD_UPDATE","player")
    if minimized then
        assert(not ui.frame:IsShown())
        click(ui.launcher)
    else
        assert(ui.settings:IsVisible())
        click(ui.back)
    end
    assert(ui.chat:IsVisible() and not pane:IsVisible())
    checkRows()
    draft()
end

-- Split stays selected while whispers temporarily use the full window.
ui:SetOption(ns.fields.layout,"split")
local function whispersOnly()
    assert(ui.opts.layout=="split" and ui.chat:IsVisible() and not pane:IsVisible())
    assert(x(ui.chat)==0 and ui.chat:GetWidth()==ui.frame:GetWidth())
    draft()
end
whispersOnly()
ui.input:SetFocus()
guild=true
event("PLAYER_GUILD_UPDATE","player")
assert(ui.splitVisible and ui.channelID=="GUILD" and ui.chat:IsVisible() and ui.input:HasFocus())
assert(x(ui.chat)==pane:GetWidth() and ui.chat:GetWidth()+x(ui.chat)==ui.frame:GetWidth())
checkTabs()
party=true
event("GROUP_JOINED",LE_PARTY_CATEGORY_HOME)
checkTabs()
assert(ui.input:HasFocus() and ui.channelID=="GUILD")
party=false
event("GROUP_LEFT",LE_PARTY_CATEGORY_HOME)
checkTabs()
assert(ui.input:HasFocus() and ui.channelID=="GUILD")
draft()
party=true
event("GROUP_JOINED",LE_PARTY_CATEGORY_HOME)
click(ui.channelTabs.PARTY)
pane.input:SetFocus()
pane.input:SetText("Party draft")
party=false
event("GROUP_LEFT",LE_PARTY_CATEGORY_HOME)
checkTabs()
assert(ui.channelID=="GUILD" and not pane.input:HasFocus() and pane.input:GetText()=="")
c.fire(ui.channelTabs.PARTY,"OnClick")
assert(ui.channelID=="GUILD")
draft()

-- Even if the number of channels stays the same, a send that discovers
-- lost membership must change tabs without sending to the replacement.
pane.input:SetFocus()
pane.input:SetText("Only for Guild")
guild,party=false,true
click(pane.send)
checkTabs()
assert(ui.channelID=="PARTY" and not pane.input:HasFocus() and pane.input:GetText()=="")
draft()
ui.input:SetFocus()
party=false
event("GROUP_LEFT",LE_PARTY_CATEGORY_HOME)
whispersOnly()
assert(ui.input:HasFocus())
staleGuild()
whispersOnly()

-- A matched group alone restores split view. Leaving that group cannot
-- clear a home party draft or redirect a pending Instance send to Party.
instance=true
event("GROUP_JOINED",LE_PARTY_CATEGORY_INSTANCE)
assert(ui.splitVisible and ui.channelID=="INSTANCE_CHAT" and ui.chat:IsVisible())
checkTabs()
checkMenu(ui.all)
local staleInstance=menu.Instance
party=true
event("GROUP_JOINED",LE_PARTY_CATEGORY_HOME)
checkTabs()
click(ui.channelTabs.PARTY)
pane.input:SetText("Home only")
click(ui.channelTabs.INSTANCE_CHAT)
pane.input:SetFocus()
pane.input:SetText("Dungeon only")
instance=false
click(pane.send)
checkTabs()
assert(ui.channelID=="PARTY" and not pane.input:HasFocus() and pane.input:GetText()=="Home only")
event("GROUP_LEFT",LE_PARTY_CATEGORY_INSTANCE)
staleInstance()
assert(ui.channelID=="PARTY" and pane.input:GetText()=="Home only")
party=false
event("GROUP_LEFT",LE_PARTY_CATEGORY_HOME)
whispersOnly()
instance=true
event("GROUP_JOINED",LE_PARTY_CATEGORY_INSTANCE)
checkTabs()
assert(ui.channelID=="INSTANCE_CHAT" and pane.input:GetText()=="")
instance=false
event("GROUP_LEFT",LE_PARTY_CATEGORY_INSTANCE)
whispersOnly()
print("channel visibility: membership, compact rows and tabs, stale clicks, focus and split recovery passed")
