local c = dofile("tests/client.lua")
local click, fire, attempts, sent = c.click, c.fire, 0, {}
local menu, fail
MenuUtil = {CreateContextMenu = function(_,build)
    menu = {}
    function menu:CreateButton(name,action) self[name] = action end
    build(nil,menu)
end}
C_ChatInfo = {SendChatMessage=function(text,channel,_,who)
    attempts = attempts+1
    assert(channel == "WHISPER" and who == "Mira Vale" and #text <= 255)
    if fail then return false end
    sent[#sent+1] = text
end}
local ns = c.load()
c.event("ADDON_LOADED","iTell")
local ui, store = ns.ui, ns.store
local editor, input = ui.composer, ui.input
local peer = ns.Character("Mira Vale")
local t = store:Open(peer)
local other = store:Open(ns.Character("Wren Cloud"))
local function action(index,label)
    assert(ui.drawn[index],"expected visible message " .. index)
    fire(ui.drawn[index],"OnMouseUp","RightButton")
    assert(menu[label],label)()
end
local function echo(index)
    c.event("CHAT_MSG_WHISPER_INFORM",sent[index],peer.name)
end

-- Splits preserve every byte and keep UTF-8, link labels and formatting together.
local link = "|cff00ff00|Hitem:42|h[Fine Cloth]|h|r"
for _, atom in ipairs({"é","水","🌿","||",link,"|Hitem:42|h[Fine Cloth]|h"}) do
    local original = string.rep("a",254) .. atom .. string.rep("b",300)
    local parts = assert(ns.SplitDraft(original))
    assert(#parts[1] == 254 and parts[2]:sub(1,#atom) == atom)
    assert(table.concat(parts) == original)
    for _, part in ipairs(parts) do assert(#part <= 255) end
end
assert(not ns.SplitDraft("|Hitem:42|h[" .. string.rep("a",256) .. "]|h"))
assert(not ns.SplitDraft("bad |Hitem:42|h[link]"))
assert(not ns.SplitDraft("bad\240\128\128\128"))
assert(not ns.SplitDraft("test\nother"))
local sample = string.rep("hello ",90) .. "end"
local words = assert(ns.SplitDraft(sample,20))
assert(#words[1] <= 235 and words[1]:sub(-1) == " " and table.concat(words) == sample)

ui:ShowThread(t,true)
local normal = ui.log:GetHeight()
store:Set("autoExpand",true)
input:SetText(string.rep("a",91))
assert(editor.expanded and input:GetHeight()>38 and ui.log:GetHeight()<normal)
click(editor.expand)
assert(not editor.expanded and ui.log:GetHeight()==normal and input:HasFocus())
local long = string.rep("a",254) .. link .. "later"
input:SetText(long)
assert(editor.split:IsVisible())
click(ui.send)
assert(ui.error:IsShown() and attempts == 0 and input:GetText()==long)
click(editor.split)
assert(input:GetText() == string.rep("a",254) and editor.expanded)
assert(editor.partSend:IsVisible() and not ui.send:IsVisible() and t.split.index==1)
fire(input,"OnEnterPressed")
assert(ui.error:IsShown() and attempts==0)
click(editor.split)
assert(input:GetText()==long and not t.split and attempts==0)
store:SetPrivate(true)
click(editor.split)
store:SetPrivate(false)
input:SetText("Edited first")
ui:ShowThread(other)
assert(not editor.partSend:IsVisible() and input:GetText()=="")
ui:ShowThread(t)
assert(editor.partSend:IsVisible() and input:GetText()=="Edited first")
fail = true
click(editor.partSend)
assert(attempts==1 and #sent==0 and input:GetText()=="Edited first" and t.split.index==1)
fail = false
click(editor.partSend)
assert(attempts==2 and #sent==1 and sent[1]=="Edited first" and #t.lines==0)
assert(input:GetText()==link.."later" and t.split.index==2 and #t.split.parts==0)
echo(1)
fire(input,"OnEnterPressed")
assert(t.lines[1].private and #sent==1 and input:GetText()==link.."later")
click(editor.partSend)
assert(sent[2]==link.."later" and #sent==2 and not t.split and input:GetText()=="")
assert(input:HasFocus(), "keep typing after the final split part by default")
echo(2)
assert(t.lines[2].private and #t.eligible==0 and ui.send:IsVisible())

-- Open unread at the first incoming line, or explicitly peek at the newest.
for i = 1,20 do store:Add(peer,"Line "..i,false) end
ui:ShowThread(t,false,nil,nil,"unread")
assert(t.unread==20 and not ui:AtEnd() and ui.log:GetVerticalScroll()==ui.unreadY)
ui:ShowThread(t,false,nil,nil,"peek")
assert(t.unread==20 and ui:AtEnd() and ui.peek==t)
c.event("CHAT_MSG_WHISPER","Newest",peer.name)
assert(t.unread==21 and ui:AtEnd() and ui.latest:IsVisible())
click(ui.latest)
assert(t.unread==0 and not ui.peek)
action(#t.lines-1,"Mark unread from here")
assert(t.unread==2 and ui.peek==t)
c.event("CHAT_MSG_WHISPER","One more",peer.name)
assert(t.unread==3 and ui.latest:IsVisible())
fire(ui.log,"OnMouseWheel",-1)
assert(t.unread==0 and not ui.peek)
store:Set("firstUnread",false)
store:MarkUnread(t,t.lines[3])
ui:ShowThread(t,false,nil,nil,"unread")
assert(ui:AtEnd() and t.unread==0)

-- Bookmarks, ordered multi-copy and a deletion scoped to the selected messages.
local n, bar = #t.lines, ui.lineTools
action(n,"Star message")
assert(t.lines[n].star and ui.drawn[n].star:IsVisible())
assert(store:MatchingLines(t,"",{star=true})[1]==n)
action(n,"Remove star")
assert(not t.lines[n].star and not ui.drawn[n].star:IsVisible())
action(n,"Select messages")
fire(ui.drawn[n-1],"OnMouseUp","LeftButton")
assert(bar.count:GetText()=="2 selected")
click(bar.copyMany)
assert(bar.copy:HasFocus() and bar.copy:GetText()=="Newest  •  One more")
click(bar.close)
action(n-1,"Select messages")
fire(ui.drawn[n],"OnMouseUp","LeftButton")
click(bar.deleteMany)
assert(bar.confirmMany and #t.lines==n)
c.event("CHAT_MSG_WHISPER","Keep me",peer.name)
click(bar.deleteMany)
assert(#t.lines==n-1 and t.lines[n-1].text=="Keep me" and not bar.mode)
assert(#store:MatchingLines(t,"Newest")==0 and #store:MatchingLines(t,"One more")==0)

-- Reply with a short text preview. Navigating, canceling and tab switches
-- leave the draft intact. A quote from a private message remains private.
ui:Scroll(0)
action(2,"Reply to message")
local original = t.lines[2]
assert(t.replyLine==original and editor.jump.caption:GetText()=="“[Fine Cloth]later” ")
input:SetText("Got it")
click(ui.latest)
click(editor.jump)
assert(not ui:AtEnd() and ui.drawn[2].line==original)
click(editor.cancel)
assert(not t.replyLine and not editor.jump:IsShown() and input:GetText()=="Got it")
action(2,"Reply to message")
ui:ShowThread(other)
assert(not editor.jump:IsVisible() and editor.jump.caption:GetText()=="")
ui:ShowThread(t)
assert(editor.jump:IsVisible() and t.replyLine==original and input:GetText()=="Got it")
ui:SetOption(ns.fields.streamer,true)
assert(not editor.jump:IsVisible() and editor.jump.caption:GetText()=="" and not editor.expand:IsVisible())
ui:SetOption(ns.fields.streamer,false)
assert(editor.jump:IsVisible())
input:SetText(string.rep("x",250))
assert(editor.split:IsVisible())
click(editor.split)
assert(t.split and #input:GetText()+#ns.Quote(original.text)<=255)
click(editor.split)
input:SetText("Got it")
click(ui.send)
assert(#sent==3 and sent[3]=="“[Fine Cloth]later” Got it")
assert(not t.replyLine and not editor.jump:IsShown() and input:GetText()=="")
echo(3)
assert(t.lines[#t.lines].private and #sent==3)

ui:Scroll(0)
action(1,"Reply to message")
assert(store:DeleteLine(t,t.lines[1]))
assert(not t.replyLine and not editor.jump:IsVisible() and editor.jump.caption:GetText()=="")
ui:RenderMessages(true)
action(1,"Reply to message")
while #t.lines<150 do store:Add(peer,"Backlog",false) end
store:Add(peer,"Roll over",false)
ui:RenderMessages(true)
assert(not t.replyLine and not editor.jump:IsVisible() and editor.jump.caption:GetText()=="")
print("composer: byte-safe manual splits, replies, privacy, bookmarks, multi-select and unread navigation passed")
