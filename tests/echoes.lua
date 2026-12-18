local c = dofile("tests/client.lua")
local filters, calls, timers, replies = {}, {}, {}, {}
ChatFrameUtil = {
    AddMessageEventFilter=function(event, cb) filters[event] = cb end,
    SetLastTellTarget=function(name, kind) replies[#replies+1] = {name, kind} end,
}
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
assert(ui.delivery:IsVisible() and ui.delivery:GetText()=="Send failed")
s:Set("retention", 0)
send("private")
assert(ui:Delivery(t)=="Awaiting echo" and #t.lines==0)
assert(ui.delivery:GetText()=="Private", "a new send clears the failure and keeps the privacy label")
timers[#timers]()
assert(ui:Delivery(t)=="No echo yet" and #calls==2)
assert(ui.delivery:IsVisible() and ui.delivery:GetText():match("^Private%s+No echo yet$"))
s:Set("retention", 30)
echo("private")
assert(ui:Delivery(t)=="Echo received" and t.lines[1].private and #calls==2)
assert(ui.delivery:GetText()=="", "a late confirmation clears the warning")
send("public")
assert(ui.delivery:GetText()=="", "ordinary sends stay quiet while awaiting confirmation")
send("same")
s:SetPrivate(true)
send("same")
s:SetPrivate(false)
echo("public")
echo("same")
assert(ui:Delivery(t)=="Awaiting echo")
echo("same")
assert(not t.lines[3].private and t.lines[4].private and ui:Delivery(t)=="Echo received")
assert(ui.delivery:GetText()=="", "successful sends stay quiet")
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
assert(capture(12) and capture(12), "hide captured whispers in each chat window by default")
deliver(12)
deliver(13)
assert(capture(13))
t = s.threads[t.key]
assert(#t.lines==2 and t.unread==2 and s.lastSender==t)
assert(#replies==2 and replies[2][1]==peer and replies[2][2]=="WHISPER",
    "update WoW's reply target once for each hidden whisper, in either event order")
s:Set("hideWhispers", false)
assert(not capture(14) and #t.lines==2, "the opt-out leaves the native chat event alone")
s:Set("hideWhispers", true)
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

-- Replying through WoW opens the recipient, even with incoming popups disabled.
c.click(ui.minimize)
s:Set("popup", "never")
echo("From chat")
assert(ui.chat:IsVisible() and s.active==t, "a normal chat send should open the recipient's conversation")
assert(not t.request and t.unread==0 and not ui.input:HasFocus())
assert(ui.bubbles[#t.lines].body:GetText()=="From chat" and t.lines[#t.lines].out)

-- Return to the sent line rather than the old scroll position or another draft.
for i=1,12 do deliver(20+i) end
ui:Scroll(0)
assert(not ui:AtEnd())
send("Delayed")
ui.input:SetText("Lark draft")
ui:Start("Fen Grey")
local fen = s.active
ui.input:SetText("Fen draft")
echo("Delayed")
assert(s.active==fen and ui.input:HasFocus() and ui.input:GetText()=="Fen draft")
local outgoing = "CHAT_MSG_WHISPER_INFORM"
local args = {"Another reply", peer, "", "", "", "", "", 0, 0, "", 40}
assert(filters[outgoing](nil, outgoing, unpack(args)))
assert(s.active==t and ui:AtEnd() and ui.input:GetText()=="Lark draft")
assert(s.drafts[fen.key]=="Fen draft")
local lines = #t.lines
c.click(ui.minimize)
c.event(outgoing, unpack(args))
assert(not ui.frame:IsShown() and #t.lines==lines, "duplicate confirmation must not reopen iTell")
s:Set("streamer", true)
echo("Hidden")
assert(not ui.frame:IsShown() and #t.lines==lines+1)
assert(#replies==2, "requests, skipped lines and outgoing echoes must not replace the reply target")

s:Set("streamer", false)
s:Set("strangers", "normal")
C_BattleNet = {GetAccountInfoByID=function(id)
    if id==7 then return {battleTag="Robin#1278", bnetAccountID=id} end
end}
local bn = "CHAT_MSG_BN_WHISPER"
local function battle(eventName, id, line)
    return filters[eventName](nil,eventName,"Hello","Robin","","","","","",0,0,"",line,"",id)
end
assert(not battle(bn,8,51) and #replies==2)
assert(battle(bn,7,52) and battle(bn.."_INFORM",7,53))
assert(#replies==3 and replies[3][1]=="Robin" and replies[3][2]=="BN_WHISPER")
assert(#s.threads["bn:robin#1278"].lines==2)
print("echoes: native chat, status, privacy, late echoes, duplicate IDs and optional chat filtering passed")
