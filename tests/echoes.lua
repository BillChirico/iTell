local c = dofile("tests/client.lua")
local filters, calls, timers = {}, {}, {}
ChatFrameUtil = { AddMessageEventFilter=function(event, cb) filters[event] = cb end }
C_ChatInfo = { SendChatMessage=function(text, channel, language, who)
    calls[#calls+1] = {text, who}
    return text ~= "no"
end }
C_Timer = {After=function(seconds, cb) if seconds==10 then table.insert(timers, cb) end end}
local ns = c.load()
c.event("ADDON_LOADED", "iTell")
local ui, s = ns.ui, ns.store
local peer = "Lark Vale"
ui:Start(peer)
local t = s.active
local function send(text)
    ui.input:SetText(text)
    c.click(ui.send)
end
local function echo(text)
    c.event("CHAT_MSG_WHISPER_INFORM", text, peer)
end
send("no")
assert(ui:Delivery(t)=="Send failed" and ui.input:GetText()=="no" and #calls==1)
s:Set("retention", 0)
send("private")
assert(ui:Delivery(t)=="Awaiting echo" and #t.lines==0)
timers[#timers]()
assert(ui:Delivery(t)=="No echo yet" and #calls==2)
s:Set("retention", 30)
echo("private")
assert(ui:Delivery(t)=="Echo received" and t.lines[1].private and #calls==2)
send("public")
send("same")
s:SetPrivate(true)
send("same")
s:SetPrivate(false)
echo("public")
echo("same")
assert(ui:Delivery(t)=="Awaiting echo")
echo("same")
assert(not t.lines[3].private and t.lines[4].private and ui:Delivery(t)=="Echo received")
send("late")
s:SetPrivacy(t, "day")
s:SetPrivate(true)
echo("late")
s:SetPrivate(false)
s:Save()
assert(#iTellDB.history==1 and #iTellDB.history[1].lines==2)
send("closed")
c.click(ui.closeTab)
echo("closed")
assert(not t.tab and not s.active and t.lines[#t.lines].text=="closed")
ui:Start(peer)
send("cleared")
s:Clear(t)
echo("cleared")
assert(#t.lines==0 and not ui:Delivery(t))
send("deleted")
s:Delete(t)
echo("deleted")
assert(not s.threads[t.key] and not s.active)
ui:NewChat(false)

-- A native chat filter may precede or follow the normal event frame.
local event = "CHAT_MSG_WHISPER"
local filter = assert(filters[event])
local function capture(line)
    return filter(nil, event, "Hello", peer, "", "", "", "", "", 0, 0, "", line)
end
local function deliver(line)
    c.event(event, "Hello", peer, "", "", "", "", "", 0, 0, "", line)
end
assert(not capture(12) and not s.threads[t.key])
s:Set("hideWhispers", true)
assert(capture(12) and capture(12))
deliver(12)
deliver(13)
assert(capture(13))
t = s.threads[t.key]
assert(#t.lines==2 and t.unread==2 and s.lastSender==t)
assert(not capture(nil) and not capture(0))
deliver(nil)
deliver(nil)
assert(#t.lines==4, "same text without a usable ID must not be deduplicated")
C_ChatInfo.IsChatLineCensored = function() return true end
assert(not capture(14))
deliver(14)
C_ChatInfo.IsChatLineCensored = nil
C_ChatInfo.InChatMessagingLockdown = function() return true end
assert(not capture(15))
deliver(15)
assert(#t.lines==4)
C_ChatInfo.InChatMessagingLockdown = nil
s:Set("streamer", true)
assert(not capture(16))
s:Set("streamer", false)
s:Set("strangers", "requests")
assert(not capture(17) and t.request)
print("echoes: status, privacy, late echoes, duplicate IDs and optional chat filtering passed")
