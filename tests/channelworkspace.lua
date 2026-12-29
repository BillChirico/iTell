local c = dofile("tests/client.lua")
local ns = c.load()
local click, event = c.click, c.event
local function x(object) return select(4,object:GetPoint()) end
local function y(object) return -select(5,object:GetPoint()) end
local function right(object) return x(object)+object:GetWidth() end
local function bottom(object) return y(object)+object:GetHeight() end
local menu
MenuUtil = {CreateContextMenu=function(_,build)
    menu = {}
    function menu:CreateTitle() end
    function menu:CreateButton(label, action) self[label]=action end
    function menu:CreateDivider() end
    build(nil,menu)
end}
event("ADDON_LOADED","iTell")
local ui,store = ns.ui,ns.store
local side, pane = ui.side,ui.channelPane
local function ready()
    for _,id in ipairs(ns.channelIDs) do ui.channels[id].available=true end
end
-- Isolate layout and focus from native roster changes, tested in channels.lua.
ui.channels.Refresh=ready
ready()
click(ui.launcher)
assert(side:IsVisible() and ui.compose:IsVisible() and right(side)<=x(ui.compose))
side.search:SetFocus()
click(side.channels.PARTY)
assert(not side.search:HasFocus())
assert(pane:IsVisible() and side:IsVisible() and not ui.chat:IsVisible() and not ui.compose:IsVisible())
assert(not next(store.threads) and ui.channelID=="PARTY")
pane.input:SetFocus()
pane.input:SetText("Only in party")
event("CHAT_MSG_WHISPER","hello","Mira Vale")
local mira=store.tabs[1]
assert(mira.unread==1 and pane.input:HasFocus() and side.rows[1].thread==mira)
click(side.rows[1])
assert(not pane:IsVisible() and ui.chat:IsVisible() and mira.unread==0)
ui.input:SetFocus()
ui.input:SetText("Only for Mira")
click(side.channels.RAID)
assert(pane.input:GetText()=="" and not ui.input:IsVisible() and not ui.input:HasFocus())
event("CHAT_MSG_WHISPER","ready","Mira Vale")
assert(mira.unread==1 and store.drafts[mira.key]=="Only for Mira")
ui.channels.GUILD.unread=9
ui:ChannelsChanged("GUILD")
assert(side.channels.GUILD.badge.caption:GetText()=="9" and ui.channelID=="RAID")
click(side.channels.PARTY)
assert(pane.input:GetText()=="Only in party")
click(ui.optionsButton)
assert(not pane:IsVisible() and not side:IsVisible())
click(ui.back)
assert(pane:IsVisible() and ui.channelID=="PARTY" and mira.unread==1)
click(pane.back)
assert(ui.chat:IsVisible() and ui.input:GetText()=="Only for Mira")
click(ui.all)
menu["Show split view"]()
assert(ui.opts.layout=="split" and ui.splitVisible and pane:IsVisible() and ui.chat:IsVisible())
assert(right(pane)<=x(ui.chat) and right(ui.chat)<=ui.frame:GetWidth())
assert(pane:GetWidth()>=300 and ui.chat:GetWidth()>=520)
assert(ui.channelTabs.PARTY:IsVisible() and not side:IsVisible())
assert(ui.composer.destination:IsVisible() and ui.composer.destination:GetText():find("Mira Vale"))
click(ui.newButton)
assert(ui.compose:IsVisible() and ui.back:IsVisible() and pane:IsVisible())
click(ui.back)
assert(ui.chat:IsVisible() and pane:IsVisible())
ui.input:SetFocus()
click(ui.channelTabs.GUILD)
assert(ui.channelID=="GUILD" and ui.channels.GUILD.unread==0 and ui.input:GetText()=="Only for Mira")
pane.input:SetFocus()
pane.input:SetText("Only in guild")
ui.frame:SetSize(740,398)
assert(pane.input:HasFocus() and pane:IsVisible() and not ui.chat:IsVisible())
ui.frame:SetSize(920,398)
assert(pane.input:HasFocus() and pane.input:GetText()=="Only in guild" and ui.chat:IsVisible())
event("CHAT_MSG_WHISPER","ready","Finn Hollow")
assert(pane.input:HasFocus() and store.active==mira and ui.input:GetText()=="Only for Mira")
click(ui.tabs[2])
assert(not pane.input:HasFocus(),"choosing a whisper cannot leave Enter bound to Guild")
assert(pane.input:GetText()=="Only in guild" and ui.input:GetText()=="" and store.active.name=="Finn Hollow")
ui.frame:SetSize(740,398)
assert(not ui.splitVisible and side:IsVisible() and ui.chat:IsVisible() and ui.opts.layout=="split")
click(side.channels.GUILD)
ui.frame:SetSize(520,398)
assert(pane:IsVisible() and not side:IsVisible() and ui.channelTabs.RAID:IsVisible())
click(ui.channelTabs.RAID)
assert(ui.channelID=="RAID")
ui.frame:SetSize(820,398)
assert(ui.splitVisible and ui.chat:IsVisible() and pane:IsVisible() and ui.channelID=="RAID")
click(ui.all)
menu["Show sidebar"]()
assert(not ui.splitVisible and side:IsVisible())
click(side.channels.GUILD)
assert(pane.input:GetText()=="Only in guild")
pane.input:SetFocus()
event("CHAT_MSG_WHISPER","keep unread","Mira Vale")
local finn=store.active
assert(side.rows[2].thread==finn)
click(side.rows[2],"MiddleButton")
assert(pane.input:HasFocus() and mira.unread==1 and pane:IsVisible() and not ui.chat:IsVisible())
store:Open(finn)
click(ui.sidebarToggle)
assert(side.rail and side.channelsMenu:IsVisible())
click(side.channelsMenu)
menu.Party()
assert(ui.channelID=="PARTY")
click(ui.sidebarToggle)
for _,t in ipairs(store.tabs) do store:Pin(t,true) end
for _,w in ipairs({700,740,1040}) do
    for _,h in ipairs({398,500,860}) do
        ui.frame:SetSize(w,h)
        local edge=0
        for _,id in ipairs(ns.channelIDs) do
            local button=side.channels[id]
            assert(button:IsVisible() and right(button)<=side:GetWidth())
            edge=math.max(edge,bottom(button))
        end
        assert(edge<=y(side.headings[1]) and bottom(side.rows[1])<=y(side.up))
        assert(y(side.shelfNext)==y(side.headings[1]))
    end
end
ui:SetOption(ns.fields.layout,"tabs")
click(ui.all)
menu.Guild()
assert(ui.channelID=="GUILD" and pane:IsVisible() and ui.channelTabs.GUILD:IsVisible())
click(ui.channelWhispers)
assert(not pane:IsVisible() and ui.chat:IsVisible())
ui:SetOption(ns.fields.layout,"split")
ui:SetOption(ns.fields.streamer,true)
assert(not pane.input:IsVisible())
click(ui.minimize)
assert(not c.focus and not pane:IsVisible())
event("PLAYER_LOGOUT")
assert(not iTellDB.channels and not store.threads.PARTY and #store.tabs==2)
print("channel workspace: sidebar, compact navigation, split, focus, drafts, unread and layout changes passed")
