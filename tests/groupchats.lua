-- Each client has its own store, session, UI, transport and clock. Simulate
-- direct add-on whispers only. No party, raid or normal chat API is present.
local now, network, online = 1790000000, {}, {}
local function player(name, db)
    local p = setmetatable({name=name, timers={}, iTellDB=db}, {__index=_G})
    p._G = p
    function p.loadfile(path) return setfenv(assert(loadfile(path)), p) end
    p.c = p.loadfile("tests/client.lua")()
    p.print = function() end
    p.time = function() return now end
    p.GetServerTime, p.GetTime = p.time, p.time
    p.UnitIsPlayer = function(unit) return unit=="player" end
    p.NameUtil = {FormatUnitNameForDisplay=function() return name end}
    p.C_Timer = {After=function(seconds, cb) table.insert(p.timers,{at=now+seconds, cb=cb}) end}
    p.C_ChatInfo = {
        RegisterAddonMessagePrefix=function(prefix) p.prefix=prefix return 0 end,
        InChatMessagingLockdown=function() return p.locked == true end,
        SendChatMessage=function() error("group chat must never fall back to ordinary whispers") end,
        SendAddonMessage=function(prefix, data, channel, who)
            assert(channel=="WHISPER" and #data<=255 and who~=name and data:sub(1,3)=="G1:", data)
            if p.failed then return 3 end
            table.insert(network,{from=name,to=who,prefix=prefix,data=data})
            return 0
        end,
    }
    p.ns = p.c.load()
    p.c.event("ADDON_LOADED", "iTell")
    p.ui, p.store, p.g = p.ns.ui, p.ns.store, assert(p.ns.groupChats, "group chat service")
    p.store:Set("popup","never")
    p.c.event("PLAYER_LOGIN")
    p.c.event("PLAYER_ENTERING_WORLD")
    online[name] = p
    return p
end
local function logout(p)
    online[p.name] = nil
    p.c.event("PLAYER_LOGOUT")
    return p.iTellDB
end
local function advance(seconds)
    now=now+seconds
    for _,p in pairs(online) do
        local timers=p.timers
        p.timers={}
        for _,timer in ipairs(timers) do
            if timer.at<=now then timer.cb() else table.insert(p.timers,timer) end
        end
    end
end
local function deliver(item, sender)
    local p=online[item.to]
    if p then p.c.event("CHAT_MSG_ADDON",item.prefix,item.data,"WHISPER",sender or item.from) end
end
local function flush(reverse)
    local sent={}
    while #network>0 do
        local item=table.remove(network,reverse and #network or 1)
        assert(#sent<400, "packet cycle")
        sent[#sent+1]=item
        deliver(item)
    end
    return sent
end

-- Delivery of the invitation and accepting it are separate. The queue can
-- lose the first invitation or its receipt before either player clicks.
do
    local owner, guest = player("Aspen Lake"), player("Piper West")
    local t = assert(owner.g:Create("The watch"))
    local key, who = t.key, "wow:piper west"
    local notices, render = {}, guest.ui.RefreshGroupChats
    function guest.ui:RefreshGroupChats(invite)
        if invite then notices[#notices+1] = invite end
        return render(self,invite)
    end
    local function take(op)
        local packet = assert(table.remove(network,1),"missing "..op)
        assert(packet.data:find(":"..op..":",1,true) and #network==0)
        return packet
    end
    assert(owner.g:Invite(t,guest.name))
    local first = take("I")
    advance(3)
    local retry = take("I")
    assert(retry.to==first.to and retry.data==first.data)
    deliver(retry)
    local receipt = take("N")
    local invite = assert(guest.g.invites[key])
    assert(notices[1]==invite and not guest.store.threads[key])
    local offer = t.room.offers[who]
    assert(offer.token==invite.token and not offer.received)
    deliver(receipt,"Other Player")
    for _,bad in ipairs({"1-2:N:"..invite.token..":11:", key:sub(7)..":N:1-2:11:",
            key:sub(7)..":N:"..invite.token..":12:", key:sub(7)..":N:"..invite.token..":11:body"}) do
        owner.c.event("CHAT_MSG_ADDON",owner.prefix,"G1:"..bad,"WHISPER",guest.name)
    end
    assert(not offer.received and not offer.joining and not t.room.members[who])
    advance(7)
    assert(#network==0 and offer.unconfirmed and t.room.pending[who]==guest.name)
    deliver(receipt)
    assert(offer.received and not offer.unconfirmed and not offer.joining and not t.room.members[who])
    assert(guest.g:Decline(invite))
    deliver(take("D"))
    deliver(first)
    assert(not guest.g.invites[key] and #notices==1 and not t.room.pending[who])

    -- A lost receipt prompts one duplicate packet, never another notice.
    assert(owner.g:Invite(t,guest.name))
    deliver(take("I"))
    take("N")
    offer = t.room.offers[who]
    deliver(receipt)
    assert(not offer.received, "a stale receipt must not confirm a new offer")
    advance(3)
    deliver(take("I"))
    deliver(take("N"))
    assert(offer.received and #notices==2 and guest.g.invites[key]==notices[2])
    advance(7)
    assert(not offer.unconfirmed and #network==0)
    assert(guest.g:Decline(notices[2]))
    deliver(take("D"))

    -- Recover a dropped receipt after a rename. Retry uses the same wire
    -- invitation, but the first send's timers must not expire the new attempt.
    assert(owner.g:Invite(t,guest.name))
    first = take("I")
    deliver(first)
    take("N")
    offer = t.room.offers[who]
    advance(3)
    take("I")
    owner.locked = true
    advance(7)
    owner.locked = false
    assert(offer.unconfirmed, "a temporary chat restriction must not leave delivery waiting forever")
    assert(owner.g:Rename(t,"The late watch"))
    owner.failed = true
    assert(not owner.g:RetryInvite(t,who,offer))
    assert(t.room.offers[who]==offer and offer.unconfirmed and #network==0)
    owner.failed = false
    assert(owner.g:RetryInvite(t,who,offer))
    retry = take("I")
    assert(retry.data==first.data and retry.to==first.to)
    assert(not owner.g:CancelInvite(t,who,offer) and not owner.g:RetryInvite(t,who,offer))
    deliver(retry)
    deliver(take("N"))
    assert(#notices==3 and guest.g.invites[key]==notices[3] and t.room.offers[who].received)
    advance(110)
    assert(t.room.pending[who] and guest.g.invites[key]==notices[3] and #network==0,
        "the recipient must still be able to accept after the first attempt's timeout")
    advance(10)
    assert(not t.room.pending[who] and not guest.g.invites[key])

    -- Lost receipts can leave a real invitation on the other client.
    -- Only the owner can withdraw that exact invitation. Late responses
    -- cannot join the group or consume a fresh invitation for the same peer.
    assert(owner.g:Invite(t,guest.name))
    first = take("I")
    deliver(first)
    receipt = take("N")
    invite = guest.g.invites[key]
    advance(10)
    offer = t.room.offers[who]
    assert(owner.g:CancelInvite(t,who,offer))
    assert(not t.room.pending[who] and not t.room.offers[who])
    local cancel = take("X")
    deliver(cancel,"Other Player")
    guest.c.event("CHAT_MSG_ADDON",owner.prefix,cancel.data.."body","WHISPER",owner.name)
    assert(guest.g.invites[key]==invite)
    assert(guest.g:Accept(invite))
    local late = take("A")
    deliver(cancel)
    deliver(first)
    assert(not guest.g.invites[key] and guest.ui:GroupInvitationCount()==0)
    assert(owner.g:Invite(t,guest.name))
    deliver(take("I"))
    take("N")
    deliver(cancel)
    deliver(receipt)
    deliver(late)
    local fresh = t.room.offers[who]
    assert(guest.g.invites[key].token==fresh.token and not fresh.received and #network==0)
    advance(10)
    assert(not owner.g:CancelInvite(t,who,offer) and not owner.g:RetryInvite(t,who,offer))
    owner.failed = true
    assert(owner.g:CancelInvite(t,who,fresh) and not t.room.pending[who])
    owner.failed = false
    assert(guest.g:Decline(guest.g.invites[key]))
    deliver(take("D"))

    -- A delayed invitation cannot reopen a prompt after cancellation.
    assert(owner.g:Invite(t,guest.name))
    first = take("I")
    advance(10)
    assert(owner.g:CancelInvite(t,who,t.room.offers[who]))
    deliver(take("X"))
    deliver(first)
    assert(not guest.g.invites[key] and #network==0)

    -- A 1.20 client can accept even without sending the new receipt.
    assert(owner.g:Invite(t,guest.name))
    deliver(take("I"))
    take("N")
    offer = t.room.offers[who]
    assert(guest.g:Accept(guest.g.invites[key]))
    deliver(take("A"))
    assert(offer.joining and not t.room.members[who])
    flush()
    advance(3)
    assert(t.room.members[who] and not t.room.offers[who] and #network==0)
    assert(guest.g:Leave(guest.store.threads[key]))
    flush()

    -- A receipt stops the retry without adding a member. No late receipt can
    -- restore an expired offer, and privacy changes cancel scheduled retries.
    assert(owner.g:Invite(t,guest.name))
    deliver(take("I"))
    receipt = take("N")
    deliver(receipt)
    advance(3)
    assert(#network==0 and t.room.offers[who].received)
    advance(117)
    deliver(receipt)
    assert(not t.room.pending[who] and not t.room.offers[who] and not guest.g.invites[key])
    local contact = owner.store:Open(owner.ns.Character(guest.name))
    for _,mode in ipairs({"ignored","streamer","left"}) do
        assert(owner.g:Invite(t,guest.name))
        take("I")
        if mode=="ignored" then contact.ignored=true
        elseif mode=="streamer" then owner.store:Set("streamer",true)
        else assert(owner.g:Leave(t)) end
        advance(3)
        assert(#network==0, mode)
        contact.ignored=nil
        owner.store:Set("streamer",false)
        advance(117)
    end
    logout(owner)
    logout(guest)
end
print("group chats: invitation retry, receipt validation, duplicate suppression and expiry passed")

local a,b,c,d=player("Finn Fire-Stone"),player("Mira Moon"),player("Elara"),player("Reed")
assert(not a.g:Create(" ") and not a.g:Create("|c12345678") and not a.g:Create(string.rep("A",49)))
local t=assert(a.g:Create("Dungeon Delvers"))
local key=t.key
assert(t.room and a.g:IsOwner(t) and not a.g:Invite(t,a.name) and not a.g:Invite(t,"Tag#123"))
a.ui:ShowThread(t,true)
a.ui.input:SetText("draft")
a.ui:Submit()
assert(a.ui.input:GetText()=="draft" and #t.lines==0)
local function invite(p)
    assert(a.g:Invite(t,p.name))
    flush()
    assert(not p.store.threads[key], "invitation doesn't open a group")
    return assert(p.g.invites[key])
end
local decline=invite(d)
assert(d.g:Decline(decline))
flush()
assert(not d.g:Accept(decline) and not next(t.room.pending))
assert(b.g:Accept(invite(b)))
flush()
local u=assert(b.store.threads[key])
assert(not b.g:Invite(u,d.name) and not b.g:Rename(u,"Oops"))
assert(c.g:Accept(invite(c)))
flush()
local v=assert(c.store.threads[key])
assert(u.room.members["wow:elara"] and v.room.members["wow:mira moon"])
assert(a.g:Rename(t,"Late: Night, Crew"))
flush()
assert(u.name==t.name and v.name==t.name)
a.c.event("GROUP_ROSTER_UPDATE")
assert(a.store.threads[key]==t and u.room.members["wow:elara"])

local direct=b.store:Add(b.ns.Character("Reed"),"secret whisper",false)
b.ui:ShowThread(direct,true)
b.ui.input:SetText("private draft")
local text=string.rep("x",168).."é"..string.rep("!",85)
a.ui.input:SetText(text)
a.ui:Submit()
assert(a.ui.input:GetText()=="" and #t.lines==1)
local packets=flush(true)
assert(#u.lines==1 and u.lines[1].text==text and u.lines[1].author==a.name and #v.lines==1)
assert(b.ui.input:HasFocus() and b.ui.input:GetText()=="private draft" and b.store.active==direct)
assert(u.unread==1 and not b.store.threads["wow:finn fire-stone"])
for _,packet in ipairs(packets) do
    assert(not packet.data:find("secret whisper",1,true))
    deliver(packet,d.name)
    deliver(packet)
end
flush()
assert(#u.lines==1 and #v.lines==1 and not d.store.threads[key])
a.ui.input:SetText(text)
a.ui:Submit()
flush()
assert(#u.lines==2 and #v.lines==2 and t.lines[1].messageID~=t.lines[2].messageID)
assert(not a.ui:Delivery(t))
b.ui:ShowThread(u,true)
c.ui:ShowThread(v,true)
assert(b.ns.React(u,u.lines[2],1))
assert(c.ns.React(v,v.lines[2],1))
flush()
for _,thread in ipairs({t,u,v}) do
    local votes=thread.lines[2].votes
    assert(votes["wow:elara"].value==1 and votes["wow:mira moon"].value==1)
    assert(not next(thread.lines[1].votes or {}))
end
assert(b.ns.React(u,u.lines[2],5))
assert(b.ns.React(u,u.lines[2],5))
flush(true)
assert(t.lines[2].votes["wow:mira moon"].value==0 and v.lines[2].votes["wow:mira moon"].value==0)
b.store:Set("reactions",false)
assert(not b.ns.CanReact(u,u.lines[2]) and not b.ns.React(u,u.lines[2],1))
b.store:Set("reactions",true)
b.locked=true
assert(not b.ui:SendDraft(u,"locked") and not b.g:Leave(u))
b.locked=false
b.store:Set("streamer",true)
assert(not b.ui:SendDraft(u,"hidden") and not b.ns.CanReact(u,u.lines[1]))
b.store:Set("streamer",false)
assert(#network==0)

local db=logout(a)
assert(b.ui:SendDraft(u,"owner away"))
flush()
advance(12)
assert(v.lines[3].text=="owner away" and b.ui:Delivery(u)=="Unconfirmed")
assert(c.ns.React(v,v.lines[1],8))
for _,item in ipairs(network) do
    if item.to==b.name then
        local invalid = item.data:gsub(":8$",":9")
        b.c.event("CHAT_MSG_ADDON",item.prefix,invalid,"WHISPER",item.from)
        assert(not u.lines[1].votes, "ignore an unknown reaction before the real vote arrives")
    end
end
flush()
assert(u.lines[1].votes and u.lines[1].votes["wow:elara"].value==8, "deliver Eggplant without the owner")
c.ui:CloseThread(v)
assert(not v.tab and c.store.threads[key]==v)
assert(b.ui:SendDraft(u,"still a member"))
flush()
assert(v.tab and v.unread>0)
a=player(a.name,db)
flush()
t=assert(a.store.threads[key])
assert(#t.lines==2 and t.lines[2].votes["wow:elara"].value==1)
assert(a.g:IsOwner(t) and t.room.members["wow:mira moon"])
b.failed=true
assert(not b.ui:SendDraft(u,"failed"))
b.failed=false
assert(c.g:Leave(v))
flush()
assert(not c.store.threads[key] and not u.room.members["wow:elara"] and not t.room.members["wow:elara"])
assert(not c.ui:SendDraft(v,"left"))
for _,packet in ipairs(packets) do deliver(packet) end
flush()
assert(not c.store.threads[key], "delayed packets cannot reopen a left group")
assert(a.g:Leave(t))
flush()
assert(b.g:IsOwner(u) and not a.store.threads[key])
assert(b.g:Leave(u))
flush()
assert(not b.store.threads[key])
print("group chats: invitations, delivery, reactions, reload and leave passed")

-- The invitation and reaction must converge even if one update is dropped.
t=assert(a.g:Create("Recovery"))
key=t.key
assert(b.g:Accept(invite(b)))
deliver(table.remove(network,1))
assert(#network>0)
network={}
advance(3)
flush()
u=assert(b.store.threads[key], "retry a lost invitation confirmation")
assert(c.g:Accept(invite(c)))
flush()
v=c.store.threads[key]
a.ui:ShowThread(t,true)
assert(a.ui:SendDraft(t,"Catch this"))
local delivered=flush()
b.ui:ShowThread(u,true)
assert(b.ns.React(u,u.lines[1],2))
for i,item in ipairs(network) do
    if item.to==c.name then table.remove(network,i) break end
end
flush()
assert(not v.lines[1].votes)
advance(3)
flush()
assert(v.lines[1].votes and v.lines[1].votes["wow:mira moon"].value==2,"repair a missed group reaction")
local won = v.lines[1]
c.store:Clear(v)
for _,item in ipairs(delivered) do if item.to==c.name then deliver(item) end end
flush()
assert(#v.lines==0, "delayed fragments cannot undo a clear")
assert(not a.ui:SendDraft(t,"|TInterface/Icons/QuestionMark:1000|t"))
assert(not a.ui:SendDraft(t,"|Hcensoredmessage:12|h[hidden]|h"))
assert(not a.ui:SendDraft(t,string.rep("a",256)))
assert(a.ui:SendDraft(t,"|cffa335ee|Hitem:123:0:0|h[Oak Staff]|h|r"))
flush()
assert(#v.lines==1 and v.lines[1]~=won)
local closeDB=logout(c)
assert(a.g:Rename(t,"After hours"))
flush()
c=player(c.name,closeDB)
flush()
v=c.store.threads[key]
assert(v.name=="After hours", "check roster revision after login")
local leftDB=logout(b)
assert(c.g:Leave(v))
flush()
b=player(b.name,leftDB)
flush()
u=b.store.threads[key]
assert(not u.room.members["wow:elara"])
assert(c.g:Accept(invite(c)))
flush()
v=assert(c.store.threads[key])
assert(#v.lines==0, "a fresh invitation never shares old history")
assert(a.g:Leave(t))
flush(true)
assert(c.g:IsOwner(v) and u.room.owner==v.room.owner)
print("group chats: dropped packets, delayed fragments, rejoin and roster refresh passed")

-- Deleting and undoing an outgoing line must not revive a timed-out send.
assert(c.ui:SendDraft(v,"Expired"))
deliver(table.remove(network,1))
local answer=table.remove(network,1)
assert(answer.data:find(":Y:",1,true))
assert(c.store:DeleteLine(v,v.lines[#v.lines]))
advance(12)
assert(c.store:Undelete())
deliver(answer)
assert(#network==0,"undo can't release an expired group draft")

-- Losing both roster replies must not leave an unreachable permanent member.
assert(c.g:Invite(v,d.name))
flush()
assert(d.g:Accept(d.g.invites[key]))
deliver(table.remove(network,1))
network={}
advance(3)
deliver(table.remove(network,1))
network={}
advance(125)
flush()
assert(not v.room.members["wow:reed"] and not v.room.pending["wow:reed"],"release an unconfirmed invitation")

-- Ten players with long surnames force multi-packet rosters. Fragments from
-- the owner may arrive in reverse order. An eleventh person cannot join.
local team = {c,b}
for _,prefix in ipairs({"Alan","Bee","Cleo","Dew","Eve","Fox","Glen","Hope"}) do
    local member=player(prefix.." Evergreen-Silverstone")
    assert(c.g:Invite(v,member.name))
    flush()
    assert(member.g:Accept(member.g.invites[key]))
    flush(true)
    team[#team+1]=member
end
assert(not c.g:Invite(v,d.name))
assert(c.ui:SendDraft(v,"Everyone here?"))
flush()
for _,member in ipairs(team) do
    local chat=member.store.threads[key]
    local count=0
    for _ in pairs(chat.room.members) do count=count+1 end
    assert(count==10 and chat.lines[#chat.lines].text=="Everyone here?")
    member.ui:ShowThread(chat,true)
    assert(member.ns.React(chat,chat.lines[#chat.lines],1))
end
flush(true)
for _,member in ipairs(team) do
    local lines=member.store.threads[key].lines
    local votes=0
    for _,vote in pairs(lines[#lines].votes) do if vote.value==1 then votes=votes+1 end end
    assert(votes==10,"every member sees all ten reactions")
end
print("group chats: expiring sends, invitation cleanup and ten participants passed")

-- An old leave packet must not remove someone who joined again. A client
-- that missed a rename can also recover it while exchanging new messages.
local last=team[#team]
local oldChat=last.store.threads[key]
assert(last.g:Leave(oldChat))
local departed=flush()
assert(c.g:Invite(v,last.name))
flush()
assert(last.g:Accept(last.g.invites[key]))
flush()
for _,p in ipairs(departed) do if p.from==last.name then deliver(p) end end
flush()
assert(v.room.members[last.ns.Character(last.name).key],"ignore a delayed duplicate leave after rejoining")
assert(c.g:Rename(v,"New title"))
for i=#network,1,-1 do if network[i].to==last.name then table.remove(network,i) end end
flush()
local latest=last.store.threads[key]
assert(latest.name~=v.name)
assert(last.ui:SendDraft(latest,"After rename"))
flush()
assert(latest.name==v.name,"repair missed roster updates during a live exchange")

-- A member can't send an owner's roster or change the origin of a message.
local impostor=team[3]
local stolen="G1:"..key:sub(7)..":S:3-4:11:10000:"..impostor.name..","..last.name..":Stolen"
last.c.event("CHAT_MSG_ADDON",last.prefix,stolen,"WHISPER",impostor.name)
assert(latest.name==v.name and latest.room.owner==c.name)
local before=#latest.lines
last.c.event("CHAT_MSG_ADDON",last.prefix,"G1:"..key:sub(7)..":M:3-4:11:Injected","WHISPER",d.name)
assert(#latest.lines==before)

-- The conversation-level action in History clears messages without leaving.
last.ui:FilteredHistory({thread=latest})
local row=last.ui.rows[1]
assert(row.thread==latest and row.forget.caption:GetText()=="Clear")
last.c.click(row.forget)
last.c.click(row.forget)
assert(last.store.threads[key]==latest and #latest.lines==0)
assert(last.ui:SendDraft(latest,"Cancelled"))
local line=latest.lines[1]
assert(last.store:DeleteLine(latest,line))
assert(last.store:Undelete())
for _,packet in ipairs(flush()) do
    assert(not packet.data:find(":M:",1,true),"undo never resubmits a deleted line")
end
print("group chats: stale membership, authorization and History clear passed")
