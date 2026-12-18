local c = dofile("tests/client.lua")
local sends = {}
local insert
ChatFrameUtil = {InsertLink=function() end}
function hooksecurefunc(_,name,callback)
    if name == "InsertLink" then insert=callback end
end
function IsModifiedClick(key) return key=="CHATLINK" end
C_ChatInfo = {SendChatMessage=function(text, _, _, name)
    sends[#sends+1] = {text=text, name=name}
    return true
end}
local ns = c.load()
c.event("ADDON_LOADED", "iTell")
local ui, s, command = ns.ui, ns.store, SlashCmdList.ITELL
command("Wren Dell")
local a = s.active
ui.input:SetText("Ready")
command("Finn Vale")
local b = s.active
ui.input:SetText("Main")
assert(ui.PopOut, "Missing separate conversation action")
local win = ui:PopOut(a)
assert(win and win:IsVisible() and win.input:GetText()=="Ready")
assert(ui.chat:IsVisible() and s.active == b and ui.input:GetText()=="Main")
win.input:SetText("Separate")
assert(s.drafts[a.key]=="Separate")
c.click(win.send)
assert(#sends==1 and sends[1].name==a.name and sends[1].text=="Separate")
assert(s.active == b and ui.input:GetText()=="Main" and #a.lines==0)
c.event("CHAT_MSG_WHISPER_INFORM","Separate",a.name)
assert(#a.lines==1 and not s.drafts[a.key] and win.input:GetText()=="")

-- Both edit boxes share the same draft. Incoming messages must not redirect it.
ui:ShowThread(a,true)
ui.input:SetText("edit")
ui.input:SetText("main edit")
assert(win.input:GetText()=="main edit")
win.input:SetFocus()
win.input:SetText("separate edit")
assert(ui.input:GetText()=="separate edit" and win.input:HasFocus())
ui:ShowThread(b)
ui.frame:Hide()
win.input:SetFocus()
c.event("CHAT_MSG_WHISPER","Let's go",a.name)
assert(win.input:HasFocus() and not ui.frame:IsShown() and a.unread==0)
assert(win.rows[#win.rows].body:GetText():find("Let's go",1,true))
c.event("CHAT_MSG_WHISPER","Other conversation",b.name)
assert(b.unread==1 and not ui.frame:IsShown() and win.input:HasFocus())
ui:SetOption(ns.fields.enter,false)
c.fire(win.input,"OnEnterPressed")
assert(#sends==1)
ui:SetOption(ns.fields.enter,true)
C_ChatInfo.InChatMessagingLockdown=function() return true end
c.fire(win.input,"OnEnterPressed")
assert(#sends==1 and win.input:GetText()=="separate edit" and win.hintText:GetText()~="")
C_ChatInfo.InChatMessagingLockdown=nil

-- Only explicit player edits in an eligible focused window start a probe.
local probes = {}
ns.SendPeerPacket = function(t, packet)
    probes[#probes+1] = {t=t, packet=packet}
    return true
end
local link = "|Hitem:14:7|h[Iron Ring]|h"
function win.input:Insert(text)
    self._text=self:GetText()..text
    c.fire(self,"OnTextChanged",true)
end
insert(link)
assert(win.input:GetText()=="separate edit"..link and s.drafts[b.key]=="Main" and #probes==0,
    "Shift-click should insert only in the focused popout without a typing probe")
ui:SetOption(ns.fields.insertLinks,false)
insert(link)
assert(win.input:GetText()=="separate edit"..link)
ui:SetOption(ns.fields.insertLinks,true)
win.input:SetText(string.rep("q",1020))
insert(link)
assert(win.input:GetText()==string.rep("q",1020),"reject a link that would be truncated")
ui:TogglePrivate()
win.input:SetText("private")
c.fire(win.input,"OnTextChanged",true)
assert(#probes==0 and win.hintText:GetText():find("Private"))
ui:TogglePrivate()
win.input:SetText("revised")
assert(#probes==0)
c.fire(win.input,"OnTextChanged",true)
assert(#probes==1 and probes[1].t==a and probes[1].packet:find("^T1:Q:"))
local id=probes[1].packet:match("Q:(%d+):")
ns.ReceiveTyping(a,"T1:A:"..id..":0")
assert(probes[2].packet:find("^T1:S:"))
c.click(win.minimize)
assert(probes[3].packet:find("^T1:E:"))
assert(win:IsVisible() and not win.input:IsVisible() and not win.input:HasFocus())
assert(win.input:GetText()=="" and not win.rows[1].line, "minimized views release hidden text")
c.event("CHAT_MSG_WHISPER","Later",a.name)
assert(a.unread==1 and not ui.frame:IsShown())
c.click(win.minimize)
assert(win.input:IsVisible() and win.input:GetText()=="revised" and a.unread==0)
a.draftPrivate=true
ui:SetOption(ns.fields.focus,false)
c.click(win.send)
assert(not win.input:HasFocus() and #sends==2 and sends[2].text=="revised")
c.event("CHAT_MSG_WHISPER_INFORM","revised",a.name)
assert(a.lines[#a.lines].private and not s.drafts[a.key])

-- Opening a long unread run starts at the oldest unseen whisper.
c.click(win.close)
for i=1,150 do s:Add(a,"Message "..i,false) end
win=ui:PopOut(a)
assert(win.rows[1].line==a.lines[1] and a.unread==150, "open at the first unread whisper")
c.click(win.latest)
assert(a.unread==0)
c.fire(win.log,"OnMouseWheel",4)
local offset=win.log:GetVerticalScroll()
assert(offset>0 and not ui:ReadingPopout(a))
local measure=win.probe.GetStringHeight
local measurements=0
function win.probe:GetStringHeight()
    measurements=measurements+1
    return measure(self)
end
c.event("CHAT_MSG_WHISPER","Next one",a.name)
assert(a.unread==1 and win.log:GetVerticalScroll()<offset and win.latest:IsVisible())
assert(measurements==1, "rolling a full history should only measure the incoming line")
assert(#win.rows<25, "the pool should follow the viewport, not total session history")
c.click(win.latest)
assert(a.unread==0 and ui:ReadingPopout(a))
local function latestText()
    for _,entry in ipairs(win.rows) do
        if entry:IsVisible() and entry.line==a.lines[150] then return entry.body:GetText() end
    end
end
a.lines[150].reactionID="123-456"
ns.ReceiveReaction(a,"R:123-456:1:1")
assert(latestText():find("ReactionLove",1,true) and s.active==b and not ui.frame:IsVisible(),
    "a background reaction updates only the matching detached chat")
ui:SetOption(ns.fields.reactions,false)
assert(not latestText():find("ReactionLove",1,true))
ui:SetOption(ns.fields.reactions,true)
ns.ReceiveReaction(a,"R:123-456:2:0")
assert(not latestText():find("ReactionLove",1,true))
c.fire(win.grip,"OnDragStart")
win:SetSize(492,378)
c.fire(win.grip,"OnDragStop")
assert(ui.frame:GetWidth()==740 and win.log:GetWidth()>450)
c.fire(win.bar,"OnDragStart")
win:ClearAllPoints()
win:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",74,105)
c.fire(win.bar,"OnDragStop")
assert(s.db.popout1.x==74 and s.db.popout1.y==105)
win.input:SetText("Keep this")
c.click(win.dock)
assert(not win:IsVisible() and s.active==a and ui.input:GetText()=="Keep this" and ui.chat:IsVisible())
assert(s.drafts[b.key]=="Main" and b.unread==1)
ui:SetOption(ns.fields.popoutLimit,1)
win=ui:PopOut(a)
assert(ui:PopOut(a)==win and win:GetWidth()==492)
assert(not ui:PopOut(b) and win.thread==a and win.input:GetText()=="Keep this")
ui:SetOption(ns.fields.lock,true)
c.fire(win.bar,"OnDragStart")
assert(not win.moving and not win.grip:IsVisible())
ui:SetOption(ns.fields.lock,false)
c.click(win.close)
assert(not win:IsShown() and win.input:GetText()=="" and not win.thread and not win.title.thread and a.tab)

-- A pending quoted reply or split must go through the full composer.
command("popout")
assert(win:IsShown())
a.replyLine=a.lines[#a.lines]
ui:UpdateComposer()
assert(win.continue:IsVisible() and not win.send:IsVisible())
c.click(win.continue)
assert(ui.chat:IsVisible() and ui.composer.jump:IsVisible() and #sends==2)
c.click(ui.composer.cancel)
local compact=ui:CompactChat(a)
assert(compact:IsVisible() and not ui.frame:IsShown() and compact:GetWidth()<win:GetWidth())
compact.input:SetText("Tiny")
local menu={}
MenuUtil={CreateContextMenu=function(_,build)
    build(nil,{CreateButton=function(_,label,action) menu[label]=action end})
end}
c.click(compact.title)
assert(menu["Finn Vale (1)"])()
assert(s.drafts[a.key]=="Tiny" and compact.input:GetText()=="Main")
assert(compact.thread==b)
c.click(compact.send)
assert(#sends==3 and sends[3].name==b.name and sends[3].text=="Main")
c.click(compact.dock)
assert(s.active==b and ui.frame:IsVisible())
command("compact")
assert(compact:IsVisible())
ui:PopOut(a)
assert(ui:HasPopout(a) and ui:PopoutActive())
ui:SetOption(ns.fields.fade,true)
c.update(6)
assert(win:GetAlpha()<1 and compact:GetAlpha()==1, "only idle windows should dim")
ui:SetOption(ns.fields.fade,false)
assert(win:GetAlpha()==1)
ui:SetOption(ns.fields.streamer,true)
assert(not ui:PopoutActive() and not win:IsShown() and not compact:IsShown())
assert(win.input:GetText()=="" and not win.thread and win.title.caption:GetText()=="")
assert(not ui:PopOut(a))
for _,row in ipairs(win.rows) do assert(not row.line and row.body:GetText()=="") end
ui:SetOption(ns.fields.streamer,false)
win=ui:PopOut(a)
assert(win.input:GetText()=="Tiny")
ui:CloseThread(a)
assert(not win:IsVisible() and s.drafts[a.key]=="Tiny")
s:Open(a)
ui:PopOut(a)
s:Delete(a)
ui:UpdateTabs()
assert(not win:IsVisible() and not win.thread)
c.event("PLAYER_LOGOUT")
local reload=dofile("tests/client.lua")
local loaded=reload.load()
reload.event("ADDON_LOADED","iTell")
local ui2=loaded.ui
SlashCmdList.ITELL("June Dawn")
local fresh=ui2:PopOut()
assert(fresh:GetWidth()==492 and select(4,fresh:GetPoint())==74 and fresh.input:GetText()=="")
function UIParent:GetEffectiveScale() return 1 end
function fresh:GetEffectiveScale() return 1 end
function fresh:GetLeft() return 2000 end
function fresh:GetBottom() return -400 end
reload.event("DISPLAY_SIZE_CHANGED")
assert(iTellDB.popout1.x==1920-492 and iTellDB.popout1.y==0,"recover a detached chat after a display change")
while #loaded.store.tabs>1 do ui2:CloseThread(loaded.store.tabs[1]) end
ui2:CloseThread(fresh.thread)
assert(not fresh:IsShown() and ui2.compose:IsVisible(),"closing the final tab also closes its separate view")
print("popouts: drafts, fixed sends, typing, privacy, anchors, resizing, slots, compact switching and docking passed")
SlashCmdList.ITELL("Owl Bay")
local separate=ui2:PopOut()
ui2.frame:Hide()
ui2:EditValue("Nickname","",function() end)
assert(separate:IsVisible() and ui2.editor:IsVisible() and ui2.editor.box:HasFocus(),"a pop-out action must reveal its editor")
ui2.editor.cancel()
ui2:SetOption(loaded.fields.strangers,"requests")
local stranger=separate.thread
ui2.frame:Hide()
reload.event("CHAT_MSG_WHISPER","A request",stranger.name)
assert(stranger.request and stranger.unread==1 and not separate:IsShown(),"keep requests unread when closing their separate window")
