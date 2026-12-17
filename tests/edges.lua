local c=dofile("tests/client.lua")
local ns=c.load()
c.event("ADDON_LOADED","iTell")
local ui,s,cmd=ns.ui,ns.store,SlashCmdList.ITELL
cmd("Holly")
local a=s.active
ui.input:SetText("Sensitive")
a.draftPrivate=true
assert(not s:HistoryPreview(a,nil),"private drafts must not appear in history previews")
ui.input:SetText("")
assert(not a.draftPrivate)
s:Set("popup","never")
cmd("Finn")
local b=s.active
for i=1,30 do c.event("CHAT_MSG_WHISPER","line "..i,"Holly") end
assert(ui.side.rows[1].thread==a)
c.click(ui.side.rows[1])
assert(a.unread==30 and not ui:AtEnd(),"open long unread run at the divider")
c.click(ui.latest)
assert(a.unread==0)
assert(ui.chat:GetWidth()>=520)
ui:SetOption(ns.fields.sidebarWidth,280)
assert(ui.side:GetWidth()==280,"widen default window with selected width")
assert(ui.title:GetParent():GetWidth()==800, "the toolbar must span both the sidebar and chat")
ui:SetOption(ns.fields.launchStyle,"Bell")
ui:SetOption(ns.fields.launchRing,true)
assert(ui.launcher.icon._path:match("Bell%.tga") and ui.launchBorder:IsShown())
ui:SetOption(ns.fields.snap,true)
local f=ui.frame
function UIParent:GetEffectiveScale() return 1 end
function f:GetEffectiveScale() return 1 end
function f:GetLeft() return 11 end
function f:GetBottom() return 7 end
c.fire(ui.optionsButton,"OnDragStart")
c.fire(ui.optionsButton,"OnDragStop")
assert(s.db.window and s.db.window.x==0 and s.db.window.y==0, "toolbar buttons should snap and save the window")
local window = s.db.window
c.fire(ui.launcher,"OnDragStart")
assert(ui.launcher.moving and not f.moving)
c.fire(ui.launcher,"OnDragStop")
assert(not ui.launcher.moving and s.db.launcher and s.db.window==window, "save the launcher separately")
function f:GetLeft() return 2000 end
function f:GetBottom() return -40 end
c.event("DISPLAY_SIZE_CHANGED")
assert(s.db.window.x==1920-f:GetWidth() and s.db.window.y==0)
ui:ShowThread(b)
ui.input:SetText(string.rep("x",310))
c.click(ui.composer.split)
ui.input:SetText("")
assert(s:HasDraft(b))
ui:ShowThread(a)
ui:SetOption(ns.fields.autoClose,5)
b.activity=time()-400
ui:CheckIdle()
assert(b.tab)
cmd("drafts")
assert(ui.rows[1].thread==b)
print("edges: private drafts, first unread, sidebar sizing, launcher, screen recovery, split protection passed")

-- A minimized unread strip must follow privacy toggles, even when clicks
-- cause the same recipient to reappear at a different position.
ui:ShowThread(a)
ui:SetOption(ns.fields.unreadStrip,true)
ui.frame:Hide()
c.event("CHAT_MSG_WHISPER","hello","Raven")
assert(ui.strip:IsVisible() and ui.strip.rows[1].caption:GetText():find("Raven"))
ui:SetOption(ns.fields.streamer,true)
assert(not ui.strip.rows[1].caption:GetText():find("Raven"))
ui:SetOption(ns.fields.streamer,false)
ui:ShowThread(a)
ui:SetOption(ns.fields.classAccent,true)
ui:SetOption(ns.fields.border,true)
RAID_CLASS_COLORS={MAGE={r=.3,g=.6,b=.9}}
ui.contacts={[a.key]={token="MAGE"}}
ui:UpdateTabs()
assert(ui.border.parts[1]._color[1]==.3,"apply class color to conversation frame")
ui:ShowHistory()
assert(ui.border.parts[1]._color[1]~=.3,"restore normal frame outside chat")
ui:ShowThread(a)
ui:SetOption(ns.fields.streamer,true)
assert(ui.border.parts[1]._color[1]~=.3,"no class color in streamer mode")
print("edges: contact colors and hidden identities passed")
