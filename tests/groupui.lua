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
local pending, original = p.rows[2], sent[#sent].packet
assert(pending.detail:GetText()=="Waiting for delivery…" and not pending.primary:IsShown())
timers[10]()
assert(pending.detail:GetText()=="Invitation unconfirmed.")
assert(pending.primary:IsVisible() and pending.primary.caption:GetText()=="Retry", "missing retry on unconfirmed invite")
assert(pending.secondary:IsVisible() and pending.secondary.caption:GetText()=="Remove")
p.box:SetText("Next Player")
p.box:SetFocus()
local sentBefore = #sent
c.click(pending.primary)
assert(#sent==sentBefore+1 and sent[#sent].to==invited and sent[#sent].packet==original)
assert(pending.detail:GetText()=="Waiting for delivery…" and not pending.primary:IsShown())
assert(p.box:GetText()=="Next Player" and p.box:HasFocus())
timers[10]()

-- A decline can move another unconfirmed invitation under a pressed Remove button.
assert(g:Invite(room,"Ada Leaf"))
local adaToken = assert(sent[#sent].packet:match("^G1:[%d%-]+:I:([%d%-]+):"))
timers[10]()
assert(pending.name:GetText()=="Ada Leaf")
c.fire(pending.secondary,"OnMouseDown","LeftButton")
g:Receive(ns.Character("Ada Leaf"),"G1:"..room.key:sub(7)..":D:"..adaToken..":11:")
c.click(pending.secondary)
assert(pending:IsVisible() and pending.name:GetText()==invited, "a recycled row must not cancel another invitation")
c.click(pending.secondary)
assert(not pending:IsShown() and not next(room.room.pending) and p.box:GetText()=="Next Player")
c.click(p.contacts)
assert(actions[invited],"removed player must be available to invite immediately")()
c.click(p.submit)
local token = assert(sent[#sent].packet:match("^G1:[%d%-]+:I:([%d%-]+):"))
assert(sent[#sent].packet~=original and sent[#sent].to==invited)
timers[10]()
local peer = ns.Character(invited)
g:Receive(peer,"G1:"..room.key:sub(7)..":N:"..token..":11:")
assert(pending.detail:GetText()=="Invitation received" and not pending.primary:IsShown() and not pending.secondary:IsShown())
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
assert(p.leaveNotice:GetText():find("local history"))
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

-- Both networks share one group list. The switch applies only to creation.
assert(p.characters and p.characters:IsVisible() and p.battleNet:IsVisible(), "missing group network choice")
assert(not p.battle and p.characters.check:IsVisible() and not p.disclosure:IsVisible())
p.box:SetText("Friends")
c.click(p.battleNet)
assert(p.battle and p.battleNet.check:IsVisible() and p.box:GetText()=="Friends" and p.disclosure:IsVisible())
assert(p.status:GetText()=="Battle.net group chat is unavailable right now.")
assert(not p.submit:IsEnabled() and p.characters:IsEnabled())
c.fire(p.box,"OnEnterPressed")
assert(not p.thread and p.box:GetText()=="Friends")
assert(p.disclosure:GetText():find("full BattleTag") and p.disclosure:GetText():find("friends"))
for _,label in ipairs({p.characters.caption,p.battleNet.caption,p.disclosure}) do
    assert(label:GetUnboundedStringWidth() <= label:GetWidth(), "clipped label "..label:GetText())
end
for _,button in ipairs({p.characters,p.battleNet}) do
    assert(select(4,button.caption:GetPoint()) >= select(4,button.check:GetPoint()) + button.check:GetWidth())
end
c.click(p.characters)
assert(not p.battle and p.box:GetText()=="Friends" and not p.disclosure:IsVisible())

local tags = {"Leaf#1234","Leaf#9876","Wren#5123"}
local online, connected = true, true
function BNGetInfo() if connected then return 100, "Finch#1111" end end
function BNGetNumFriends() return #tags end
local function account(i)
    if tags[i] then return {battleTag=tags[i], bnetAccountID=i} end
end
C_BattleNet = {
    GetAccountInfoByID=account,
    GetFriendAccountInfo=account,
    GetFriendNumGameAccounts=function() return 1 end,
    GetFriendGameAccountInfo=function(i)
        return {isOnline=online,clientProgram="WoW",wowProjectID=18,gameAccountID=i+10}
    end,
    SendGameData=function(id,_,data)
        sent[#sent+1]={to=id,packet=data}
        return 0
    end,
}
store:Open(ns.BattlePeer(1,tags[1]))
store:Open(ns.BattlePeer(3,tags[3])).ignored=true
c.event("BN_FRIEND_INFO_CHANGED")
c.click(p.battleNet)
assert(p.submit:IsEnabled())
p.box:SetFocus()
connected=false
c.event("BN_DISCONNECTED")
assert(not p.submit:IsEnabled() and p.status:GetText():find("unavailable") and p.box:GetText()=="Friends")
connected=true
c.event("BN_CONNECTED")
assert(p.submit:IsEnabled() and not p.status:GetText():find("unavailable") and p.box:HasFocus())
c.click(p.submit)
local battle = assert(p.thread)
assert(battle.room.battle and battle.room.owner=="Finch#1111")
c.click(p.leave)
assert(p.leaveNotice:GetText():find("all your characters"))
c.click(p.cancel)
assert(not p.characters:IsVisible() and not p.battleNet:IsVisible() and p.disclosure:IsVisible())
assert(p.box.prompt:GetText()=="BattleTag#1234" and row.name:GetText()==battle.room.owner)
p.box:SetText(invited)
c.click(p.submit)
assert(p.status:GetText()=="Enter a full BattleTag." and p.box:GetText()==invited)
c.event("BN_FRIEND_INFO_CHANGED")
assert(p.status:GetText()=="Enter a full BattleTag." and p.box:GetText()==invited)
c.click(p.contacts)
assert(actions[tags[1]] and actions[tags[2]] and not actions.Leaf and not actions[invited] and not actions[tags[3]])
actions[tags[2]]()
assert(p.box:GetText()==tags[2] and not next(battle.room.pending))
c.click(p.submit)
assert(sent[#sent].to==12 and sent[#sent].packet:match("^B1:") and p.rows[2].name:GetText()==tags[2])
c.click(p.contacts)
assert(actions[tags[1]] and not actions[tags[2]])
battle.room.members["bn:leaf#1234"]=tags[1]
ui:RefreshGroupChats()
assert(row.detail:GetText()=="Owner" and p.rows[2].detail:GetText()=="Member")
online = false
ui:RefreshGroupChats()
assert(row.detail:GetText()=="Owner" and p.rows[2].detail:GetText()=="Member • Unavailable")
assert(p.rows[3].detail:GetText()=="Waiting for delivery…")
timers[10]()
local outgoing, count = p.rows[3], #sent
c.click(outgoing.primary)
assert(#sent==count and outgoing.detail:GetText()=="Invitation unconfirmed." and outgoing.secondary:IsVisible())
online = true
ui:RefreshGroupChats()
assert(p.rows[2].detail:GetText()=="Member")
c.click(outgoing.primary)
assert(#sent==count+1 and sent[#sent].to==12 and sent[#sent].packet==sent[count].packet)
timers[10]()
c.click(p.all)
assert(not p.battle and row.name:GetText()==battle.name and row.detail:GetText():find("Battle.net",1,true))
actions[tags[1]]()
assert(p.box:GetText()=="", "an old member picker must not write into the group name")
p.box:SetText("Friends")
c.click(p.submit)
assert(p.thread and not p.thread.room.battle and p.thread~=battle)
c.click(p.contacts)
assert(actions[invited] and not actions[tags[1]])
c.click(p.all)
assert(p.rows[1].detail:GetText()~=p.rows[2].detail:GetText())

-- An incoming Battle.net invitation must disclose tag sharing even while
-- the creation selector still says Characters. Keep the owner's full tag.
p.box:SetText("Later")
p.box:SetFocus()
g:Receive(ns.BattlePeer(1,tags[1]),"B1:88-9:I:7-6:11:Friends")
assert(not p.battle and p.disclosure:IsVisible() and p.box:HasFocus() and p.box:GetText()=="Later")
assert(row.item.invite.battle and row.detail:GetText():find("Battle.net",1,true) and row.detail:GetText():find(tags[1],1,true))
c.click(row.primary)
assert(sent[#sent].to==11 and sent[#sent].packet:match("^B1:.*:A:"))
-- The owner can withdraw a lost-receipt invitation while Accept is in flight.
g:Receive(ns.BattlePeer(2,tags[2]),"B1:88-9:X:7-6:11:")
assert(row.item.invite and not row.primary:IsEnabled())
g:Receive(ns.BattlePeer(1,tags[1]),"B1:88-9:X:7-6:11:")
assert(not ui.groupBadge:IsShown() and not p.waiting and p.status:GetText()=="Invitation removed.")
assert(p.box:GetText()=="Later" and not store.threads["group:88-9"])
ui:SetOption(ns.fields.streamer,true)
assert(not p:IsVisible() and row.detail:GetText()=="" and not row.primary.hint and p.box:GetText()=="")
assert(store.drafts[whisper.key]=="unfinished")

-- A renamed account can remove an obsolete record without impersonating
-- the old tag or sending a leave from a different identity.
ui:SetOption(ns.fields.streamer,false)
function BNGetInfo() return 100, "Renamed#9090" end
ui:GroupChats(battle)
assert(not g:Current(battle) and p.leave:IsEnabled() and not p.submit:IsVisible())
assert(outgoing.name:GetText()==tags[2] and not outgoing.primary:IsShown() and not outgoing.secondary:IsShown())
local before=#sent
c.click(p.leave)
assert(p.transfer:IsVisible() and p.transfer:GetText():find("local"))
c.click(p.confirmLeave)
assert(not store.threads[battle.key] and #sent==before)
print("groupui: network choice, BattleTag disclosure, full-tag picker, invitations and local removal passed")
