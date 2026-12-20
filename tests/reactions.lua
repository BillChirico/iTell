-- Each player runs the actual TOC with a separate environment and chat history.
-- Deliver normal chat and add-on messages independently, including out of order.
local now = 1780000000
local function player(name, db, registration)
    local p = {name=name, packets={}, timers={}, iTellDB=db}
    setmetatable(p, {__index=_G})
    p._G = p
    function p.loadfile(path) return setfenv(assert(loadfile(path)), p) end
    p.client = p.loadfile("tests/client.lua")()
    p.time = function() return now end
    p.GetServerTime = p.time
    p.C_ChatInfo = {
        RegisterAddonMessagePrefix=function(prefix) p.prefix=prefix return registration or 0 end,
        InChatMessagingLockdown=function() return p.locked == true end,
        SendAddonMessage=function(prefix, data, channel, who)
            if p.failed then return 3 end
            p.packets[#p.packets+1] = {prefix, data, channel, who}
            return 0
        end,
        SendChatMessage=function() error("reactions cannot send normal chat") end,
    }
    p.C_Timer = {After=function(seconds, callback)
        p.timers[#p.timers+1] = {due=now+seconds, run=callback}
    end}
    p.ns = p.client.load()
    p.client.event("ADDON_LOADED", "iTell")
    p.ui, p.store = p.ns.ui, p.ns.store
    p.store:Set("popup","never")
    return p
end

local function advance(p, seconds)
    now = now + seconds
    local timers = p.timers
    p.timers = {}
    for _, timer in ipairs(timers) do
        if timer.due <= now then timer.run()
        else p.timers[#p.timers+1] = timer end
    end
end

local function chat(p, peer, text, out, id)
    p.client.event(out and "CHAT_MSG_WHISPER_INFORM" or "CHAT_MSG_WHISPER", text, peer.name,
        "", "", "", "", 0, 0, "", 0, id)
    return p.store.threads["wow:"..peer.name:lower()]
end
local function receive(p, from, packet)
    p.client.event("CHAT_MSG_ADDON", packet[1], packet[2], packet[3], from.name)
end
local function deliver(from, to, index)
    local packet = assert(table.remove(from.packets, index or 1), "missing direct packet")
    assert(packet[4] == to.name and packet[3] == "WHISPER" and packet[1] == to.prefix)
    receive(to, from, packet)
    return packet
end
local a, b = player("Lark Vale-Stone"), player("Fin Wren")
assert(a.ui.opts.reactions and a.prefix, "enable reaction discovery for new characters")
local function matched(text)
    local x = chat(a,b,text,true)
    local y = chat(b,a,text,false)
    deliver(a,b)
    deliver(b,a)
    return x.lines[#x.lines], y.lines[#y.lines]
end

-- A chat echo alone doesn't prove that a compatible client is there.
local x = chat(a,b,"On the way",true,17)
chat(a,b,"On the way",true,17)
assert(#a.packets == 1 and not a.ns.CanReact(x,x.lines[1]))
local offer = deliver(a,b)
assert(not offer[2]:find("On the way",1,true) and not next(b.store.threads) and #b.packets == 0)
local y = chat(b,a,"On the way",false,37)
deliver(b,a)
assert(a.ns.CanReact(x,x.lines[1]) and b.ns.CanReact(y,y.lines[1]), "match metadata arriving before chat")
receive(b,a,offer)
assert(#b.packets == 0, "duplicate offers do not cause more sends")

-- Reversed metadata, identical whispers and unrelated local serial numbers.
chat(a, {name="Zinn"}, "other", false)
for i=1,3 do
    chat(a,b,"OK",true,20+i)
    chat(b,a,"OK",false,60+i)
end
for i=3,1,-1 do deliver(a,b,i) end
for i=1,3 do deliver(b,a) end
local left, right = x.lines[3], y.lines[3]
assert(a.ns.CanReact(x,left) and b.ns.CanReact(y,right))
b.ui:ShowThread(y,true)
b.ui.input:SetText("draft")
a.ui:ShowThread(x,true)
a.ui.input:SetText("another draft")
a.client.click(a.ui.minimize)
local sounds, unread = #a.client.sounds, x.unread
b.ns.React(y,right,1)
local first = deliver(b,a)
assert(not right.mine, "wait for confirmation before recording my choice")
deliver(a,b)
assert(right.mine == 1 and left.theirs == 1 and not left.mine)
assert(not x.lines[2].theirs and not x.lines[4].theirs and #x.lines == 4)
assert(not a.ui.frame:IsShown() and #a.client.sounds == sounds and x.unread == unread)
assert(b.ui.input:HasFocus() and b.ui.input:GetText()=="draft")
assert(#a.packets==0 and #b.packets==0)
a.ui:ShowThread(x,true)
a.ns.React(x,left,3)
deliver(a,b)
deliver(b,a)
assert(left.mine == 3 and right.theirs == 3 and left.theirs == 1 and right.mine == 1)
b.ns.React(y,right,8)
deliver(b,a)
deliver(a,b)
assert(right.mine == 8 and left.theirs == 8, "replace an existing reaction with Eggplant")
b.ns.React(y,right,8)
deliver(b,a)
deliver(a,b)
assert(not right.mine and not left.theirs and right.theirs==3 and left.mine==3, "toggle just mine off")
receive(a,b,first)
assert(not left.theirs and #a.packets==0, "late reaction cannot undo a removal")
assert(b.ui.input:GetText()=="draft" and a.ui.input:GetText()=="another draft")

-- Rapid changes and reordered confirmations converge on the newest choice.
b.ns.React(y,right,4)
deliver(b,a)
b.ns.React(y,right,5)
deliver(b,a)
deliver(a,b,2)
deliver(a,b)
assert(right.mine==5 and left.theirs==5)
b.ns.React(y,right,6)
local newer = table.remove(b.packets)
receive(a,{name="Zinn"},newer)
receive(a,{name="Unknown"},newer)
assert(not a.store.threads["wow:unknown"] and #a.packets==0 and left.theirs==5)
for _, junk in ipairs({"", "?", "M:1:1:1", newer[2].."!", newer[2]:sub(1,-2).."9"}) do
    receive(a,b,{a.prefix,junk,"WHISPER"})
end
assert(#a.packets==0 and left.theirs==5)
a.locked = true
receive(a,b,newer)
a.locked = false
a.ui:SetOption(a.ns.fields.reactions,false)
receive(a,b,newer)
a.ns.React(x,left,1)
chat(a,b,"off",true)
assert(#a.packets==0 and left.theirs==5 and not a.ns.CanReact(x,left))
a.ui:SetOption(a.ns.fields.reactions,true)
a.store:Set("streamer",true)
receive(a,b,newer)
a.ns.React(x,left,1)
a.store:Set("streamer",false)
x.ignored=true
receive(a,b,newer)
x.ignored=nil
assert(#a.packets==0 and left.theirs==5)
advance(b,6)
assert(right.mine==5 and b.ui.error:IsShown(), "no acknowledgement must not claim success")
b.failed=true
b.ns.React(y,right,2)
assert(#b.packets==0 and right.mine==5 and b.ui.error:IsShown())
b.failed=false

-- No pairing with withheld or stale chat, unaccepted requests, or a deleted line.
local delayed = chat(a,b,"old",true)
now=now+90
deliver(a,b)
chat(b,a,"old",false)
assert(#b.packets==0 and not a.ns.CanReact(x, delayed.lines[#delayed.lines]))
local stranger=player("Reed")
stranger.store:Set("strangers","requests")
chat(b,stranger,"request",true)
local request=chat(stranger,b,"request",false)
deliver(b,stranger)
assert(request.request and #stranger.packets==0 and not stranger.ns.CanReact(request,request.lines[1]))
local old, deleted = matched("discard")
b.ui:ShowThread(y,true)
b.ns.React(y,deleted,1)
a.store:DeleteLine(x,old)
deliver(b,a)
assert(not a.ns.CanReact(x,old) and #a.packets==0 and not old.theirs)

-- The first identical line was sent while one side was opted out.
-- Turning it back on must never pair the second send with the first line.
for _, p in ipairs({a,b}) do
    p.store:Set("reactions", false)
    chat(a,b,"again",true)
    chat(b,a,"again",false)
    if p==b then deliver(a,b) end
    assert(#a.packets==0 and #b.packets==0)
    p.store:Set("reactions", true)
    local l,r = matched("again")
    assert(a.ns.CanReact(x,l) and b.ns.CanReact(y,r) and not b.ns.CanReact(y,y.lines[#y.lines-1]))
end

-- Save only confirmed metadata on retained lines, including a removal's revision.
a.store:SetPrivate(true)
b.store:SetPrivate(true)
local hidden, private = matched("session")
b.ns.React(y,private,4)
deliver(b,a)
deliver(a,b)
assert(hidden.theirs==4 and private.mine==4)
a.client.event("PLAYER_LOGOUT")
b.client.event("PLAYER_LOGOUT")
local restored = player(a.name,a.iTellDB)
local thread = restored.store.threads[x.key]
local saved = thread.lines[3]
assert(saved.mine==3 and saved.theirs==5 and restored.ns.CanReact(thread,saved))
for _, line in ipairs(thread.lines) do assert(line.text~="session" and not line.offer) end
receive(restored,b,first)
assert(saved.theirs==5 and #restored.packets==0)
restored.client.event("PLAYER_LOGOUT")
local unavailable = player(a.name,restored.iTellDB,3)
local remembered = unavailable.store.threads[x.key]
assert(remembered.lines[3].mine==3 and not unavailable.ns.CanReact(remembered,remembered.lines[3]),
    "saved badges survive a prefix registration failure without offering a broken action")
unavailable.client.event("PLAYER_LOGOUT")
for _, entry in ipairs(restored.iTellDB.history) do
    for _, line in ipairs(entry.lines) do
        line.mine, line.theirs, line.reactionID = "3", 9, "|Hbad:1|h"
    end
end
local corrupted = player(a.name,restored.iTellDB)
local bad = corrupted.store.threads[x.key].lines[3]
assert(not bad.mine and not bad.theirs and not bad.reactionID)

-- A Battle.net whisper identifies the friend account. Only the game account
-- can exchange add-on packets, sometimes in a different order than sent.
local function friend(p, tag, account, game)
    local info = {battleTag=tag, bnetAccountID=account}
    p.BNGetNumFriends = function() return 1 end
    p.C_BattleNet = {
        GetAccountInfoByID=function(id) if id == account then return info end end,
        GetFriendAccountInfo=function(i) if i == 1 then return info end end,
        GetFriendNumGameAccounts=function() return 1 end,
        GetFriendGameAccountInfo=function()
            return {isOnline=true, clientProgram="WoW", gameAccountID=game, wowProjectID=18}
        end,
        SendGameData=function(id, prefix, data)
            p.packets[#p.packets+1] = {prefix, data, "WHISPER", id}
            return 0
        end,
    }
    p.game, p.account, p.tag = game, account, tag
end
local function battleChat(p, out)
    p.client.event(out and "CHAT_MSG_BN_WHISPER_INFORM" or "CHAT_MSG_BN_WHISPER",
        "Moonbrook", "Hawk", "", "", "", "", 0, 0, "", 0, 101, "", p.account)
    return p.store.threads["bn:" .. p.tag:lower()]
end
local function battlePacket(from, to, index)
    local packet = assert(table.remove(from.packets, index or 1))
    assert(packet[4] == from.game and packet[1] == to.prefix)
    to.client.event("BN_CHAT_MSG_ADDON", packet[1], packet[2], packet[3], to.game)
end
local c,d = player("Fenn"),player("Ivy")
friend(c,"Hawk#1234",10,100)
friend(d,"Hawk#2345",20,200)
local cx,dy = battleChat(c,true),battleChat(d,false)
battlePacket(c,d)
d.ui:ShowThread(dy,true)
d.ns.React(dy,dy.lines[1],2)
battlePacket(d,c,2)
battlePacket(d,c,1)
assert(cx.lines[1].theirs==2, "the first reaction can arrive before acceptance over Battle.net")
battlePacket(c,d)
assert(dy.lines[1].mine==2 and #d.packets==0 and #c.packets==0)
-- Both features share the verified game account, even with different
-- account IDs on the two clients.
c.ui:ShowThread(cx,true)
d.ui.input._text = "On my way"
d.client.fire(d.ui.input,"OnTextChanged",true)
battlePacket(d,c)
battlePacket(c,d)
battlePacket(d,c)
assert(c.ns.IsTyping(cx) and c.ui.typingIndicator:IsVisible())
d.ui.input:ClearFocus()
battlePacket(d,c)
assert(not c.ns.IsTyping(cx) and cx.lines[1].theirs==2 and #c.packets==0)
print("reactions: two clients, identity, repeated whispers, ordering, opt-out, delivery and retention passed")

-- Drop first the offer, then its acceptance. Retry the same ID and stop once
-- matched. No new chat events, repeated choices or extra alerts are needed.
local sender, reader = player("Aspen Lake"), player("Birch Field")
local sent = chat(sender,reader,"Harbor",true)
local seen = chat(reader,sender,"Harbor",false)
local lost = table.remove(sender.packets)
advance(sender,3)
assert(#sender.packets == 1, "retry a lost matching offer")
assert(deliver(sender,reader)[2] == lost[2])
local accepted = table.remove(reader.packets)
advance(sender,5)
assert(deliver(sender,reader)[2] == lost[2])
assert(deliver(reader,sender)[2] == accepted[2], "recover a lost acceptance")
advance(sender,10)
assert(#sender.packets==0 and #sent.lines==1 and #seen.lines==1 and seen.unread==1)
assert(sender.ns.CanReact(sent,sent.lines[1]) and reader.ns.CanReact(seen,seen.lines[1]))

-- A temporarily throttled initial offer can recover. No further attempts
-- once either the line or permission to share it goes away.
sender.failed=true
chat(sender,reader,"Later",true)
sender.failed=false
chat(reader,sender,"Later",false)
advance(sender,3)
deliver(sender,reader)
deliver(reader,sender)
assert(sent.lines[2].reactionID == seen.lines[2].reactionID and sent.lines[2].reactionID)
chat(sender,reader,"Deleted",true)
sender.store:DeleteLine(sent,sent.lines[3])
table.remove(sender.packets)
advance(sender,4)
assert(#sender.packets==0)
chat(sender,reader,"Stop",true)
table.remove(sender.packets)
sender.store:Set("reactions",false)
advance(sender,10)
assert(#sender.packets==0)
sender.store:Set("reactions",true)
sender.store:DeleteLine(sent,sent.lines[3])

-- Saved history has independent serial numbers on the two clients. An
-- unrelated whisper and an identical reply must not shift the selected copy.
local function addBoth(text, out)
    sender.store:Add(sent,text,out)
    reader.store:Add(seen,text,not out)
end
sender.store:Add(sender.ns.Character("Piper"),"Different conversation",false)
for i=1,3 do addBoth("Bridge",true) end
addBoth("Bridge",false)
now=now+86400
addBoth("Arrival",true)
local function reload(p,key)
    p.client.event("PLAYER_LOGOUT")
    local restored=player(p.name,p.iTellDB)
    return restored, assert(restored.store.threads[key])
end
sender,sent=reload(sender,sent.key)
reader,seen=reload(reader,seen.key)
assert(#reader.packets==0 and #sender.packets==0, "no login sweep")
reader.ui:ShowThread(seen,true)
reader.ui.input:SetText("Draft")
advance(reader,4)
assert(#reader.packets==1, "repair recent unmatched history in the background")
local sync=deliver(reader,sender)
assert(not sync[2]:find("Arrival",1,true))
deliver(sender,reader)
assert(reader.ns.CanReact(seen,seen.lines[7]) and sender.ns.CanReact(sent,sent.lines[7]))
assert(not seen.lines[4].reactionID and not sender.ui.frame:IsShown() and sent.unread==1)
assert(reader.ns.PrepareReaction(seen,seen.lines[4]), "older unmatched incoming messages have a picker")
reader.ns.React(seen,seen.lines[4],3)
reader.ns.React(seen,seen.lines[4],4)
assert(#reader.packets==1 and not seen.lines[4].mine)
local request=deliver(reader,sender)
assert(not request[2]:find("Bridge",1,true) and #sender.packets==1)
local reply=deliver(sender,reader)
assert(#reader.packets==1 and not seen.lines[4].mine, "send only the latest choice after matching")
receive(reader,sender,reply)
assert(#reader.packets==1, "ignore repeated responses")
deliver(reader,sender)
deliver(sender,reader)
assert(sent.lines[4].theirs==4 and seen.lines[4].mine==4)
for _,i in ipairs({3,5,6}) do assert(not sent.lines[i].reactionID and not seen.lines[i].reactionID) end
assert(reader.ui.input:HasFocus() and reader.ui.input:GetText()=="Draft")

-- Both players can request the same old line at once. Ignore an unrelated
-- response, a different peer and a late answer after deletion.
sender.ui:ShowThread(sent,true)
assert(sender.ns.PrepareReaction(sent,sent.lines[5]))
assert(reader.ns.PrepareReaction(seen,seen.lines[5]))
receive(sender,reader,reply)
assert(not sent.lines[5].reactionID)
deliver(reader,sender)
deliver(sender,reader)
deliver(reader,sender)
deliver(sender,reader)
assert(sent.lines[5].reactionID and sent.lines[5].reactionID == seen.lines[5].reactionID)
assert(sender.ns.PrepareReaction(sent,sent.lines[6]))
deliver(sender,reader)
receive(sender,{name="Piper"},reader.packets[1])
assert(not sent.lines[6].reactionID)
sender.store:DeleteLine(sent,sent.lines[6])
deliver(reader,sender)
assert(#sender.packets==0 and #sent.lines==6)

-- After selective deletion, the second of two identical incoming whispers
-- must not silently become the second of three on the other client.
reader.store:DeleteLine(seen,seen.lines[5])
assert(reader.ns.PrepareReaction(seen,seen.lines[3]))
deliver(reader,sender)
assert(#sender.packets==0 and not sent.lines[3].reactionID, "decline ambiguous duplicate histories")
print("reaction recovery: retries, background repair, older choices, simultaneous matching and deletion passed")

-- Discover support on opening a conversation that predates reactions. The
-- initial check is content-free and no line is eligible until actually matched.
local dawn, dusk = player("Willow"),player("Elm")
local early = dawn.store:Add(dawn.ns.Character(dusk.name),"Morning",true)
local late = dusk.store:Add(dusk.ns.Character(dawn.name),"Morning",false)
dawn.ui:ShowThread(early)
advance(dawn,4)
assert(#dawn.packets==1 and not dawn.packets[1][2]:find(dawn.ns.Fingerprint("Morning"),1,true))
deliver(dawn,dusk)
deliver(dusk,dawn)
assert(not dawn.ns.CanReact(early,early.lines[1]))
assert(dawn.ns.PrepareReaction(early,early.lines[1]))
dawn.ns.React(early,early.lines[1],2)
deliver(dawn,dusk)
local missedReply=table.remove(dusk.packets)
advance(dawn,4)
assert(#dawn.packets==1, "retry a lost history response")
deliver(dawn,dusk)
deliver(dusk,dawn)
deliver(dawn,dusk)
deliver(dusk,dawn)
receive(dawn,dusk,missedReply)
assert(early.lines[1].mine==2 and late.lines[1].theirs==2 and #dawn.packets==0)
print("reaction discovery: old conversations and dropped match responses passed")

-- With a first whisper and no prior evidence of support, losing every live
-- offer must still recover without another send or reopening the conversation.
local one,two=player("Fern"),player("Cedar")
local leftThread=chat(one,two,"Lost",true)
local rightThread=chat(two,one,"Lost",false)
one.packets={}
advance(one,3)
advance(one,5)
one.packets={}
advance(one,10)
assert(#one.packets==1, "discover support after the last live attempt expires")
deliver(one,two)
deliver(two,one)
advance(one,3)
deliver(one,two)
deliver(two,one)
assert(one.ns.CanReact(leftThread,leftThread.lines[1]) and two.ns.CanReact(rightThread,rightThread.lines[1]))
-- Disabling reactions cancels an in-flight choice, even after re-enabling.
one.store:Add(leftThread,"Toggle",true)
two.store:Add(rightThread,"Toggle",false)
one.ns.React(leftThread,leftThread.lines[2],4)
deliver(one,two)
one.ui:SetOption(one.ns.fields.reactions,false)
one.ui:SetOption(one.ns.fields.reactions,true)
deliver(two,one)
assert(#one.packets==0 and not leftThread.lines[2].mine, "discard a queued choice on opt-out")
-- A deletion or restriction at receipt cannot establish a match or send
-- information back. A stale reply must not change a different conversation.
one.store:Add(leftThread,"Wait",true)
two.store:Add(rightThread,"Wait",false)
one.ns.React(leftThread,leftThread.lines[3],4)
local pending=one.packets[1]
for _, block in ipairs({"streamer","ignored","request","locked","reactions"}) do
    if block=="streamer" then two.store:Set("streamer",true)
    elseif block=="reactions" then two.store:Set("reactions",false)
    elseif block=="locked" then two.locked=true
    else rightThread[block]=true end
    receive(two,one,pending)
    assert(#two.packets==0 and not rightThread.lines[3].reactionID,block)
    two.store:Set("streamer",false)
    two.store:Set("reactions",true)
    rightThread.ignored,rightThread.request,two.locked=nil,nil,false
end
deliver(one,two)
one.ui:ShowThread(one.store:Open(one.ns.Character("Rain")))
deliver(two,one)
assert(#one.packets==0 and not one.ui.error:IsVisible(),"discard the queued choice after switching")
two.store:Clear(rightThread)
receive(two,one,pending)
assert(#two.packets==0 and #rightThread.lines==0)
print("reaction safeguards: first contact, opt-out, late matches, restrictions and cleared history passed")

-- Different deletions leave one copy on each side. Retain the original
-- order across reload so that equal counts cannot mask a conflicting match.
local red, blue = player("Clover"), player("Sky")
local redThread=chat(red,blue,"Hello",true)
local blueThread=chat(blue,red,"Hello",false)
deliver(red,blue)
deliver(blue,red)
for i=1,2 do
    chat(red,blue,"Repeat",true)
    chat(blue,red,"Repeat",false)
    table.remove(red.packets)
end
red.store:DeleteLine(redThread,redThread.lines[2])
blue.store:DeleteLine(blueThread,blueThread.lines[3])
red,redThread=reload(red,redThread.key)
blue,blueThread=reload(blue,blueThread.key)
red.ui:ShowThread(redThread)
red.ns.React(redThread,redThread.lines[2],7)
deliver(red,blue)
assert(#blue.packets==0 and not blueThread.lines[2].reactionID,
    "never pair different copies after opposite deletions and reload")

-- Battle.net may deliver the first reaction before the new match arrives.
-- Recover the same revision, including when its acknowledgement is lost.
c.store:Add(cx,"Hilltop",true)
d.store:Add(dy,"Hilltop",false)
assert(d.ns.PrepareReaction(dy,dy.lines[2]))
battlePacket(d,c)
c.ns.React(cx,cx.lines[2],2)
battlePacket(c,d,2)
assert(not dy.lines[2].theirs and #d.packets==0)
battlePacket(c,d)
advance(c,3)
assert(#c.packets==1, "recover a reaction that overtook the match response")
battlePacket(c,d)
battlePacket(d,c)
assert(dy.lines[2].theirs==2 and cx.lines[2].mine==2)
c.ns.React(cx,cx.lines[2],2)
battlePacket(c,d)
table.remove(d.packets)
advance(c,3)
battlePacket(c,d)
battlePacket(d,c)
assert(not dy.lines[2].theirs and not cx.lines[2].mine, "retry a removal without toggling twice")
print("reaction history: repeated whispers after reload, Battle.net ordering and dropped confirmation passed")

-- Old private lines can be picked explicitly while present, but automatic
-- history work must not send them or run during a private session.
local fern, pine = player("Owl"),player("Oak")
local ft=chat(fern,pine,"Hello",true)
local pt=chat(pine,fern,"Hello",false)
deliver(fern,pine)
deliver(pine,fern)
fern.store:Add(ft,"Map",true)
fern.store:SetPrivate(true)
fern.store:Add(ft,"Trail",true)
advance(fern,5)
assert(#fern.packets==0, "pause background history exchange during a private session")
fern.store:SetPrivate(false)
fern.ui:ShowThread(ft)
advance(fern,4)
assert(#fern.packets==1 and fern.packets[1][2]:find(fern.ns.Fingerprint("Map"),1,true))
fern.store:Clear(ft)
advance(fern,10)
assert(#fern.packets==1,"clearing stops all scheduled work")
print("reaction privacy: private sessions and clearing scheduled work passed")
