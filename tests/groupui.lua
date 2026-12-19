local c = dofile("tests/client.lua")
local owner, invited = "Finn Ash-Stone", "Mira Bell"
local timers, sent, locked = {}, {}, false
function UnitIsPlayer(unit) return unit=="player" end
NameUtil = {FormatUnitNameForDisplay=function() return owner end}
C_Timer = {After=function(seconds,callback) timers[seconds]=callback end}
C_ChatInfo = {
    RegisterAddonMessagePrefix=function() return 0 end,
    InChatMessagingLockdown=function() return locked end,
    SendAddonMessage=function(_,data,channel,name)
        assert(channel=="WHISPER")
        sent[#sent+1] = {to=name,packet=data}
        return 0
    end,
}
local ns = c.load()
c.event("ADDON_LOADED","iTell")
local ui, store, g = ns.ui, ns.store, ns.groupChats
local actions
MenuUtil = {CreateContextMenu=function(_,build)
    actions = {}
    build(nil,{CreateButton=function(_, label, callback) actions[label]=callback end,
        CreateTitle=function() end, CreateDivider=function() end})
end}

ui:Start(invited)
local whisper = store.active
ui.input:SetText("unfinished")
ui:SetOption(ns.fields.toasts,true)
ui.input:SetFocus()
g:Receive(ns.Character("Aya Song"),"G1:1-2:I:3-4:11:Raiders")
local invite = assert(g.invites["group:1-2"])
assert(ui.groupBadge:IsVisible() and ui.toast:IsVisible() and ui.toast.kind=="groups")
assert(ui.input:HasFocus() and store.active==whisper and whisper.unread==0)
c.click(ui.toast)
local p = ui.groupPanel
local row = p.rows[1]
assert(p:IsVisible() and row.name:GetText()==invite.name and row.detail:GetText():find(invite.owner))
c.click(row.primary)
assert(invite.accepting and not row.primary:IsEnabled() and not store.threads[invite.key])
timers[10]()
assert(row.primary:IsEnabled() and p.status:GetText()=="Invitation unconfirmed.")
c.click(row.secondary)
assert(not next(g.invites) and not ui.groupBadge:IsShown() and not row:IsShown())

c.click(ui.newButton)
c.click(ui.groupButton)
assert(p:IsVisible() and p.box:IsVisible())
c.click(p.submit)
assert(p.status:GetText()=="Enter a group name of up to 48 bytes.")
p.box:SetText("Dungeon Delvers")
c.fire(p.box,"OnEnterPressed")
local room = assert(p.thread)
assert(p.thread==room and p.title:GetText()==room.name and row.name:GetText()==owner)
assert(p.rename:IsVisible() and p.box:IsVisible())
p.box:SetText("wrong#1")
c.click(p.submit)
assert(p.box:GetText()=="wrong#1" and p.status:GetText()=="Enter a character name.")
p.box:SetText("")
c.click(p.contacts)
assert(actions[invited] and not actions[room.name])
actions[invited]()
assert(p.box:GetText()==invited and not next(room.room.pending))
c.click(p.submit)
assert(sent[#sent].to==invited and sent[#sent].packet:find(":I:"))
assert(p.rows[2].name:GetText()==invited and p.box:GetText()=="")
local token = assert(sent[#sent].packet:match("^G1:[%d%-]+:I:([%d%-]+):"))
assert(p.rows[2].detail:GetText()=="Waiting for delivery…")
timers[10]()
assert(p.rows[2].detail:GetText()=="Invitation unconfirmed.")
local peer = ns.Character(invited)
g:Receive(peer,"G1:"..room.key:sub(7)..":N:"..token..":11:")
assert(p.rows[2].detail:GetText()=="Invitation received")
assert(room.room.pending[peer.key] and not room.room.members[peer.key])
c.click(p.rename)
ui.editor.box:SetText("Dungeon nights")
c.click(ui.editor.save)
assert(room.name=="Dungeon nights" and p.title:GetText()==room.name)
c.click(p.open)
assert(store.active==room and ui.chat:IsVisible() and ui.input:GetText()=="")
assert(ui.recipient:GetText()=="Group • "..room.name and ui.input.prompt:GetText()=="Group message")
ui:OpenAlertReply(room)
assert(ui.alertReply.title:GetText()==ui.recipient:GetText() and ui.alertReply.input.prompt:GetText()=="Group message")
ui:CloseAlertReply()
assert(store.drafts[whisper.key]=="unfinished")

C_PartyInfo = {InviteUnit=function() error("unexpected party invite") end}
ui:TabMenu({thread=room})
assert(actions["Group info"] and not actions["Invite to group"] and not actions["View contact"])
assert(ui:ContactHint(room)~="" and ui.recipientHint.hint:find("Group chat"))
ui:NewChat()
assert(ui.contactRows[1].peer==whisper and not ui.contactRows[2].peer)
ui:SwitchChat()
ui.nameBox:SetText("Dungeon")
assert(ui.contactRows[1].peer==room and not ui.contactRows[2].peer)
c.click(ui.contactRows[1])
c.click(ui.recipientHint)
assert(p:IsVisible() and p.thread==room)
c.click(p.open)
ui:CloseThread(room)
SlashCmdList.ITELL("groups")
assert(not room.tab and row.name:GetText()==room.name)
c.fire(row.primary,"OnMouseDown","LeftButton")
g:Receive(ns.Character("Aya Song"),"G1:5-6:I:7-8:11:Hunters")
c.click(row.primary)
assert(not g.invites["group:5-6"].accepting, "a new invitation must not turn an Open chat click into Accept")
c.click(row.secondary)
c.click(row.primary)
assert(store.active==room and room.tab)
actions["Group info"]()
assert(p:IsVisible() and p.thread==room)
room.room.owner=invited
room.room.members["wow:mira bell"]=invited
room.room.pending={}
for _,name in ipairs({"Ana","May","June","Summer"}) do room.room.members["wow:"..name:lower()]=name end
ui:RefreshGroupChats()
assert(not p.rename:IsShown() and not p.box:IsShown() and p.next:IsShown())
c.click(p.next)
assert(p.prev:IsVisible())
c.click(p.all)
assert(not p.thread and row.name:GetText()==room.name)
c.click(row.secondary)
c.click(p.leave)
assert(p.confirm:IsVisible() and store.threads[room.key])
c.click(p.cancel)
assert(not p.confirm:IsVisible() and store.threads[room.key])

ui:SetOption(ns.fields.streamer,true)
assert(not p:IsVisible() and not ui.groupButton:IsShown())
ui:GroupChats(room)
assert(not p:IsVisible())
ui:SetOption(ns.fields.streamer,false)
ui:GroupChats(room)
c.click(p.leave)
locked=true
c.click(p.confirmLeave)
assert(store.threads[room.key])
locked=false
ui:GroupChats(room)
c.click(p.leave)
c.click(p.confirmLeave)
assert(not store.threads[room.key] and p:IsVisible() and not p.thread and not row:IsShown())
assert(store.drafts[whisper.key]=="unfinished")
print("groupui: group hub, invitations, private drafts, roster, rename and confirmed leave passed")
