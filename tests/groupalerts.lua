-- Exercise incoming invitations through the real event route and default
-- settings. The messenger can stay minimized for the entire invitation.
local c = dofile("tests/client.lua")
local timers, locked, flashes = {}, false, 0
function UnitName() return "Ash Oak" end
function FlashClientIcon() flashes = flashes + 1 end
C_Timer = {After=function(delay,fn) timers[delay]=fn end}
C_ChatInfo = {
    RegisterAddonMessagePrefix=function() return 0 end,
    SendAddonMessage=function() return 0 end,
    InChatMessagingLockdown=function() return locked end,
}
local ns = c.load()
c.event("ADDON_LOADED","iTell")
local ui, store, g = ns.ui, ns.store, ns.groupChats
local function invite(n)
    c.event("CHAT_MSG_ADDON","iTellReact1","G1:1-"..n..":I:5-"..n..":11:Dungeon Crew","WHISPER","Ivy Stone")
    return g.invites["group:1-"..n]
end
local function set(k,v) ui:SetOption(ns.fields[k],v) end
local toast = ui.toast
assert(not ui.opts.toasts and not ui.frame:IsVisible())
local first = assert(invite(1))
assert(toast:IsVisible() and toast.kind=="groups","a default invitation should alert a minimized player")
assert(not ui.frame:IsVisible() and store:Unread()==0 and not next(store.threads))
assert(toast.heading:GetText()=="Group chat invitation" and toast.detail:GetText()=="Review invitations")
c.click(toast.dismiss)
invite(1)
assert(not toast:IsVisible(), "duplicate delivery should not alert again")
local second = assert(invite(2))
assert(toast:IsVisible(), "the first pending invitation must not swallow the next")
c.fire(toast, "OnUpdate", 10)
ui:ShowNotifications()
local row = ui.notices[1]
assert(row:IsVisible() and row.caption:GetText():find("2") and not row.thread)
assert(ui.noticeCount:GetText()~="All caught up")
c.click(row.action)
assert(ui.groupPanel:IsVisible() and not first.accepting and not second.accepting)
assert(g:Decline(first))
assert(g:Decline(second))
ui:ShowNotifications()
assert(not row:IsVisible() and ui.noticeCount:GetText()=="All caught up")
local third = assert(invite(3))
assert(row:IsVisible(), "the bell must update while open")
c.click(row)
assert(ui.groupPanel:IsVisible() and not toast:IsShown())
assert(g:Decline(third))

-- The list itself is sufficient when it's visible. A different group's
-- management panel doesn't show incoming invitations, so it needs an alert.
local fourth = assert(invite(4))
assert(not toast:IsShown() and ui.groupPanel.rows[1].item.invite==fourth)
assert(g:Decline(fourth))
local room = assert(g:Create("Other group"))
ui:GroupChats(room)
ui.groupPanel.box:SetText("Pending draft")
ui.groupPanel.box:SetFocus()
local fifth = assert(invite(5))
assert(toast:IsVisible() and ui.groupPanel.thread==room and ui.groupPanel.box:HasFocus())
assert(ui.groupPanel.box:GetText()=="Pending draft")
c.click(toast)
assert(not ui.groupPanel.thread and ui.groupPanel.rows[1].item.invite==fifth)
assert(g:Decline(fifth))

ui:Start("Sage Bay")
ui.input:SetText("Draft")
ui.input:SetFocus()
local t = store.active
store:Set("sound","bell")
store:Set("flash",true)
c.combat = true
local sixth = assert(invite(6))
assert(not toast:IsVisible() and #c.sounds==0 and flashes==0)
c.combat=false
c.event("PLAYER_REGEN_ENABLED")
ui:CheckNotifications()
assert(toast:IsVisible() and #c.sounds==1 and flashes==1)
assert(ui.input:HasFocus() and ui.input:GetText()=="Draft" and store.active==t)
assert(g:Decline(sixth) and not toast:IsVisible())
ui:SetDnd(-1)
local seventh = assert(invite(7))
assert(not toast:IsShown())
ui:SetDnd(0)
assert(toast:IsVisible() and #c.sounds==2)
assert(g:Decline(seventh))
ui:SetDnd(-1)
assert(invite(8))
timers[120]()
ui:SetDnd(0)
assert(not toast:IsShown() and not next(g.invites) and #c.sounds==2)
set("streamer",true)
assert(not invite(9) and not toast:IsShown())
set("streamer",false)
locked=true
assert(not invite(9) and not toast:IsShown())
locked=false
set("combatAlerts","silent")
c.combat=true
local silent = assert(invite(12))
c.combat=false
c.event("PLAYER_REGEN_ENABLED")
assert(not toast:IsVisible() and #c.sounds==2 and ui:GroupInvitationCount()==1)
assert(g:Decline(silent))
set("combatAlerts","normal")
set("toasts",true)
-- A full stack must leave existing whispers intact. Only pending invitations
-- should appear when the slot is free.
c.event("CHAT_MSG_WHISPER","Hello","Briar Fern")
local whisper = assert(toast.thread)
local waiting = assert(invite(13))
assert(toast.thread==whisper and whisper.unread==1)
c.fire(toast,"OnUpdate",10)
ui:CheckNotifications()
assert(toast:IsVisible() and toast.kind=="groups" and whisper.unread==1)
ui:ShowNotifications()
assert(row.invitations and ui.notices[2].thread==whisper)
ui.noticeSearch:SetText("Briar")
assert(row.thread==whisper and not row.invitations)
ui.noticeSearch:SetText("")
c.fire(row.action,"OnMouseDown","LeftButton")
timers[120]()
assert(row.thread==whisper and not g.invites[waiting.key])
c.click(row.action)
assert(whisper.unread==1, "an expired Review click must not act on the next notification")
c.click(row.action)
assert(whisper.unread==0)
set("toastStack",3)
assert(invite(10) and invite(11))
assert(toast:IsVisible() and not ui.toasts[2]:IsShown(), "stack a single invitation summary")
set("streamer",true)
ui:ShowNotifications()
assert(not row:IsVisible() and not toast:IsVisible() and not ui.groupBadge:IsShown())
print("group alerts: minimized defaults, bell, multiple invites, quiet periods and privacy passed")
