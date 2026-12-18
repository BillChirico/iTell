local c = dofile("tests/client.lua")
local ns = c.load()
local menu, sent, locked
C_ChatInfo = {
    InChatMessagingLockdown=function() return locked or false end,
    RegisterAddonMessagePrefix=function() return 0 end,
    SendAddonMessage=function(_, data, channel, recipient)
        sent = {data=data, channel=channel, recipient=recipient}
        return 0
    end,
}
MenuUtil = {CreateContextMenu=function(_, build)
    menu = {}
    function menu:CreateButton(label, callback)
        local child = {CreateButton=self.CreateButton}
        self[#self+1], self[label] = callback, callback or child
        return child
    end
    build(nil,menu)
end}
c.event("ADDON_LOADED", "iTell")
local ui, s, click, fire = ns.ui, ns.store, c.click, c.fire
local t = s:Open(ns.Character("Mira Vale"))
s:Add(t, "Meeting at noon?", false)
s:Add(t, "OK", true)
ui:ShowThread(t)
ui.input:SetText("An unsent reply")
local function first(b)
    fire(b,"OnMouseDown","LeftButton")
    fire(b,"OnMouseUp","LeftButton")
    click(b)
end
local function second(b)
    fire(b,"OnMouseDown","LeftButton")
    fire(b,"OnDoubleClick","LeftButton")
    fire(b,"OnMouseUp","LeftButton")
end
local function double(index)
    local b = ui.drawn[index]
    first(b)
    second(b)
end
local a,b = t.lines[1], t.lines[2]
first(ui.drawn[1])
assert(not t.replyLine)
second(ui.drawn[1])
assert(t.replyLine == a and ui.input:HasFocus() and ui.input:GetText()=="An unsent reply",
    "a double click on the message must attach its quote without replacing the draft")
click(ui.composer.cancel)
local function pick(value) ui:SetOption(ns.fields.doubleClick,value) end
pick("off")
double(1)
assert(not t.replyLine and not a.star)
pick("star")
double(2)
assert(b.star and not a.star)
double(2)
assert(not b.star)
pick("quote")
a.private=true
double(1)
assert(t.draftPrivate and ui.input:GetText()=="An unsent reply“Meeting at noon?” ")
ui.input:SetText("")
pick("copy")
double(2)
assert(ui.lineTools.copy:GetText()=="OK" and ui.lineTools.copy:HasFocus())
click(ui.lineTools.close)
pick("unread")
double(2)
assert(t.unread == 0)
double(1)
assert(t.unread == 1)
pick("select")
double(2)
assert(ui.lineTools.mode == "select" and ui.lineTools.selected[b])
pick("star")
first(ui.drawn[1])
assert(not a.star and ui.lineTools.selected[a], "selection mode still owns left clicks")
click(ui.lineTools.close)

pick("react")
double(1)
assert(not sent and not menu, "no picker for an unmatched message")
b.reactionID = "1780000000-123456789012"
double(2)
assert(menu and menu[4] and not sent, "React first asks for the desired reaction")
menu[4]()
assert(sent.recipient == t.name and sent.data=="R:1780000000-123456789012:1:4")
menu, sent = nil,nil
ui:SetOption(ns.fields.reactions,false)
double(2)
assert(not sent and not menu)
ui:SetOption(ns.fields.reactions,true)

-- Historical whispers can match on demand with a known peer. Both paths
-- use the same pending choice without submitting a second match request.
C_Timer={After=function() end}
s:Add(t,"On our way",false)
ui:RenderMessages()
double(3)
assert(menu and menu[4] and sent and sent.data:match("^S2:"),"match a historical whisper on double-click")
menu[4]()
assert(t.lines[3].sync.choice==4)
sent=nil
fire(ui.drawn[3],"OnMouseUp","RightButton")
assert(menu["React"] and menu["React"][4] and not sent)
s:DeleteLine(t,t.lines[3])
C_Timer=nil

pick("star")
locked=true
double(1)
assert(not a.star)
locked=false
local item = "|Hitem:48:2|h[Helmet]|h"
s:Add(t, item, false)
ui:RenderMessages()
local row = ui.drawn[3]
local native
SetItemRef = function(link) native = link end
fire(row,"OnHyperlinkEnter","item:48:2")
first(row)
fire(row,"OnHyperlinkClick","item:48:2",item,"LeftButton")
second(row)
assert(native == "item:48:2" and not row.line.star, "native links suppress the bubble action")
fire(row,"OnHyperlinkLeave")
double(3)
assert(row.line.star)
first(row)
local other=s:Open(ns.Character("Fern Ray"))
for i=1,3 do s:Add(other, "Line "..i, false) end
ui:ShowThread(other)
assert(ui.drawn[3] == row)
second(row)
assert(not other.lines[3].star, "a recycled button cannot double-click a new line")
first(row)
ui:SetOption(ns.fields.streamer,true)
second(row)
assert(not other.lines[3].star, "a concealed message ignores stale clicks")
ui:SetOption(ns.fields.streamer,false)
ui:ShowThread(t)
fire(ui.drawn[2],"OnMouseUp","RightButton")
assert(menu["Save as quick reply"], "offer outgoing text as a quick reply")
b.private=true
fire(ui.drawn[2],"OnMouseUp","RightButton")
assert(not menu["Save as quick reply"], "keep private content out of saved quick replies")

-- Detached buttons must resolve their own recipient. An unavailable action
-- must leave the main conversation and its draft alone.
local win = ui:PopOut(other)
ui.input:SetText("Still here")
pick("react")
first(win.rows[1])
second(win.rows[1])
assert(s.active == t and ui.input:GetText() == "Still here", "ignore unavailable detached reactions")
pick("reply")
ui:LineTool("select")
first(win.rows[2])
second(win.rows[2])
assert(s.active == other and other.replyLine == other.lines[2] and s.drafts[t.key] == "Still here")
click(ui.composer.cancel)
s:Add(other,"example.org/news",false)
ui:ShowThread(t)
ui:LineTool("select")
fire(win.rows[4],"OnHyperlinkClick","itellurl:1","example.org/news","LeftButton")
assert(s.active == other and ui.lineTools.copy:GetText() == "example.org/news")
print("doubleclick: quoted replies, reaction picker, optional actions, native links and recycled rows passed")
ui:SetOption(ns.fields.streamer,false)
ui:SetOption(ns.fields.doubleClick,"unread")
ui.frame:SetSize(520,398)
SlashCmdList.ITELL("options")
ui.settings.lookup:SetText("doubleClick")
local value=ui.settings.controls[1].value
assert(value:GetUnboundedStringWidth()<=value:GetWidth(),"double-click action must fit at minimum width")
