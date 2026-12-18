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
    p.C_Timer = {After=function(seconds, callback) p.timers[#p.timers+1] = callback end}
    p.ns = p.client.load()
    p.client.event("ADDON_LOADED", "iTell")
    p.ui, p.store = p.ns.ui, p.ns.store
    p.store:Set("popup","never")
    return p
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
b.ns.React(y,right,7)
deliver(b,a)
deliver(a,b)
assert(right.mine == 7 and left.theirs == 7, "replace an existing reaction")
b.ns.React(y,right,7)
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
for _, timer in ipairs(b.timers) do timer() end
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
        line.mine, line.theirs, line.reactionID = "3", 8, "|Hbad:1|h"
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
