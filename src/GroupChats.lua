local _, ns = ...
local G = {invites={}}
ns.groupChats = G
local counters = ns.battleInvites

-- Permanent rooms are independent of a party, a contact folder and the
-- sender's open tabs. Only the current owner can add members or rename a room.
local function count(map)
    local n = 0
    for _ in pairs(map) do n = n + 1 end
    return n
end

function G:Me(battle)
    if battle then return ns.GroupPeer(ns.PlayerBattleTag(), true) end
    if ns.Locked() then return end
    return ns.Character(ns.UnitName("player") or ns.Read(UnitName, "player"))
end

local function availablePlayer(battle)
    if ns.store.options.streamer then return end
    local me = G:Me(battle)
    if me and ns.PeerChannel(me) then return me end
end

function G:Available(battle)
    return availablePlayer(battle) ~= nil
end

function G:IsOwner(t)
    local me = t and t.room and self:Me(t.room.battle)
    return me and t.room.members[me.key] == t.room.owner
end

-- Return the verified local participant so a send can use the same identity.
function G:Current(t)
    if not t or not t.room or ns.store.threads[t.key] ~= t then return end
    local me = availablePlayer(t.room.battle)
    if me and t.room.members[me.key] then return me end
end

-- A changed BattleTag cannot speak for the old identity. Allow a confirmed
-- local removal only when the signed-in tag is known and absent from the room.
function G:LocalOnly(t)
    if not t or not t.room or not t.room.battle or ns.store.threads[t.key] ~= t then return end
    local me = availablePlayer(true)
    return me and not t.room.members[me.key]
end

local function departureKey(key, battle)
    return battle and "battle:"..key:sub(7) or key
end

function G:Token()
    return (ns.Read(GetServerTime) or time()) .. "-" .. math.random(100000,999999) .. math.random(100000,999999)
end

local function ignored(peer)
    local t = ns.store.threads[peer.key]
    return t and t.ignored
end

-- G1 uses character whispers and B1 uses verified Battle.net sessions. Only
-- explicit group drafts may carry text. Never forward captured whispers.
-- A 255-byte draft or a long roster may need more than one direct packet.
local chunk = 172
function G:Packet(key, peer, op, id, body)
    if not peer or ignored(peer) then return end
    local battle = peer.tag and true or nil
    local t = ns.store.threads[key]
    if t and (not t.room or t.room.battle ~= battle) then return end
    if not self:Available(battle) then return end
    body = body or ""
    local header = (battle and "B1:" or "G1:") .. key:sub(7) .. ":" .. op .. ":" .. id .. ":"
    local parts = math.max(1, math.ceil(#body/chunk))
    if parts > 5 then return end
    local preferred = t and t.room.sessions and t.room.sessions[peer.key]
    local session = peer.session
    for i=1,parts do
        local data = header .. i .. parts .. ":" .. body:sub((i-1)*chunk+1,i*chunk)
        local sent, route = ns.SendPeerPacket(peer, data, session, preferred)
        if not sent then return end
        session = route
    end
    if battle and op=="I" then counters.queued = counters.queued + 1 end
    if battle and op=="N" then counters.receipts = counters.receipts + 1 end
    return true, session
end

function G:Others(t, fn)
    local me = self:Current(t)
    if not me then return end
    for key, name in pairs(t.room.members) do
        if key ~= me.key then
            local peer = ns.GroupPeer(name, t.room.battle)
            if peer and peer.key == key then fn(peer) end
        end
    end
end

local function refresh(t, invitation)
    local ui = ns.ui
    if t then
        if ns.store.active == t then ui:UpdateRecipient(t) end
        ui:UpdateTabs()
        if ui.history:IsVisible() then ui:Results() end
    end
    ui:RefreshGroupChats(invitation)
end

local function roster(t, peer, id, joining)
    local room, names = t.room, {}
    for _, name in pairs(room.members) do
        if name ~= room.owner then names[#names+1] = name end
    end
    if joining then names[#names+1] = peer.name end
    table.sort(names)
    table.insert(names,1,room.owner)
    local data = room.revision .. ":" .. table.concat(names,",") .. ":" .. t.name
    return G:Packet(t.key, peer, "S", id or G:Token(), data)
end

local function publish(t)
    t.room.revision = t.room.revision + 1
    G:Others(t, function(peer) roster(t,peer) end)
    refresh(t)
end

local unavailable = "Group chat is unavailable right now."
local invalid = "Enter a group name of up to 48 bytes."
local failed = "Couldn't send the group update."

function G:Create(name, battle)
    local me = availablePlayer(battle)
    if not me then return nil, battle and "Battle.net group chat is unavailable right now." or unavailable end
    name = ns.ValidGroupName(name)
    if not name then return nil, invalid end
    local key = "group:" .. self:Token()
    if #me.name > 64 or ns.store.threads[key] or self.invites[key] then return nil, unavailable end
    local t = ns.store:OpenGroup(key,name,{owner=me.name, members={[me.key]=me.name}, revision=1, battle=battle})
    if not t then return nil, unavailable end
    refresh(t)
    return t
end

function G:Rename(t, name)
    if not self:Current(t) or not self:IsOwner(t) then return nil, unavailable end
    name = ns.ValidGroupName(name)
    if not name then return nil, invalid end
    t.name = name
    publish(t)
    return true
end

local inviteLifetime = 120
local function sendInvitation(t, peer, previous)
    local room = t.room
    peer.session = previous and previous.session
    if room.battle and not ns.BattleGroupOnline(peer.tag,peer.session) then
        return nil, "Choose a Battle.net friend playing WoW Forever."
    end
    -- A recipient who already has the invitation recognizes its token and
    -- original title. Replace the local timers only after a successful send.
    local offer = {token=previous and previous.token or G:Token(), title=previous and previous.title or t.name}
    local sent = time()
    local ok, session = G:Packet(t.key,peer,"I",offer.token,offer.title)
    if not ok then return nil, failed end
    offer.session, peer.session = session, session
    room.offers = room.offers or {}
    room.offers[peer.key], room.pending[peer.key] = offer, peer.name
    -- A queued whisper is not a receipt. Retry just the original invitation,
    -- and keep the seat available for older clients that never send N.
    local function waiting()
        return ns.store.threads[t.key] == t and t.room == room and room.offers[peer.key] == offer and not offer.received
    end
    C_Timer.After(3,function()
        if waiting() and time()-sent < 10 and G:Current(t) and G:IsOwner(t) then
            G:Packet(t.key,peer,"I",offer.token,offer.title)
        end
    end)
    C_Timer.After(10,function()
        if waiting() then
            offer.unconfirmed = true
            refresh()
        end
    end)
    C_Timer.After(inviteLifetime,function()
        if room.offers[peer.key] == offer then
            room.offers[peer.key],room.pending[peer.key] = nil,nil
            if ns.store.threads[t.key] == t then refresh() end
        end
    end)
    refresh()
    return true
end

function G:Invite(t, name)
    if not self:Current(t) or not self:IsOwner(t) then return nil, unavailable end
    local room = t.room
    local peer = ns.GroupPeer(name, room.battle)
    if not peer then return nil, room.battle and "Enter a full BattleTag." or "Enter a character name." end
    if room.members[peer.key] or room.pending[peer.key] then return nil, "Already a member or invited." end
    if count(room.members) + count(room.pending) >= 10 then return nil, "Group chats hold up to 10 players." end
    return sendInvitation(t,peer)
end

local function unconfirmedPeer(t, key, offer)
    if not G:Current(t) or not G:IsOwner(t) then return end
    local room = t.room
    if not offer or not offer.unconfirmed or not room.offers or room.offers[key] ~= offer
        or room.members[key] then return end
    local peer = ns.GroupPeer(room.pending[key], room.battle)
    if peer and peer.key == key then return peer end
end

function G:RetryInvite(t, key, offer)
    local peer = unconfirmedPeer(t,key,offer)
    if not peer then return nil, unavailable end
    return sendInvitation(t,peer,offer)
end

function G:CancelInvite(t, key, offer)
    local peer = unconfirmedPeer(t,key,offer)
    if not peer then return nil, unavailable end
    -- Free the seat even if the peer is offline. Late replies have no offer.
    t.room.offers[key], t.room.pending[key] = nil, nil
    peer.session = offer.session
    self:Packet(t.key,peer,"X",offer.token)
    refresh()
    return true
end

local function respond(invite, accept)
    if not invite or G.invites[invite.key] ~= invite or invite.accepting or not G:Available(invite.battle) then
        return nil, unavailable
    end
    local peer = ns.GroupPeer(invite.owner, invite.battle)
    peer.session = invite.session
    local ok = G:Packet(invite.key, peer, accept and "A" or "D", invite.token)
    if accept then
        if not ok then return nil, failed end
        invite.accepting = true
        -- The room only opens once the inviter confirms that we are on the roster.
        C_Timer.After(3, function()
            if G.invites[invite.key] == invite and invite.accepting then
                G:Packet(invite.key, peer, "A", invite.token)
            end
        end)
        C_Timer.After(10, function()
            if G.invites[invite.key] == invite then invite.accepting=nil refresh() end
        end)
    else
        G.invites[invite.key] = nil
    end
    refresh()
    return true
end

function G:Accept(invite) return respond(invite,true) end
function G:Decline(invite) return respond(invite,false) end

-- A delayed copy after decline or cancellation must not reopen an invite.
local recentInvites = {}
local function rememberInvitation(key, peer, id)
    local identity = key..":"..peer.key..":"..id..":"..(peer.session or "")
    for _, seen in ipairs(recentInvites) do if seen == identity then return false end end
    if #recentInvites == 64 then table.remove(recentInvites,1) end
    recentInvites[#recentInvites+1] = identity
    return true
end

local function invitation(key, peer, id, name)
    name = ns.ValidGroupName(name)
    if not name then return end
    local current = G.invites[key]
    if current then
        if current.ownerKey ~= peer.key then return end
        if current.token == id then
            if current.name ~= name or current.session ~= peer.session then return end
            -- Extend the same prompt without another notification or timer.
            current.extendedUntil = time() + inviteLifetime
            G:Packet(key,peer,"N",id)
            return
        end
        -- Switching characters discards the owner's pending offers. A fresh
        -- token replaces the prompt and requires a new explicit acceptance.
        if not current.battle or tonumber(id:match("^%d+")) < tonumber(current.token:match("^%d+")) then return end
    elseif count(G.invites) >= 20 then return end
    if not rememberInvitation(key,peer,id) then return end
    local invite = {key=key, owner=peer.name, ownerKey=peer.key, name=name, token=id,
        battle=peer.tag and true or nil, session=peer.session}
    G.invites[key] = invite
    if invite.battle then counters.stored = counters.stored + 1 end
    local function expire()
        if G.invites[key] ~= invite then return end
        local remaining = (invite.extendedUntil or 0) - time()
        if remaining > 0 then return C_Timer.After(remaining,expire) end
        G.invites[key] = nil
        refresh()
    end
    C_Timer.After(inviteLifetime,expire)
    G:Packet(key,peer,"N",id)
    refresh(nil,invite)
end

-- Keep routing hints on the live room only. They are never part of its
-- saved roster and the transport rechecks the friend and session every time.
local function rememberSession(t, peer)
    if not peer.session then return end
    t.room.sessions = t.room.sessions or {}
    t.room.sessions[peer.key] = peer.session
end

-- Accepting asks the owner for a proposed roster. Commit the new member
-- only on J, after that roster reached the intended player. An unanswered
-- or interrupted invitation never permanently consumes a seat.
local function response(t, peer, id, op)
    local room = t.room
    local offer = room.offers and room.offers[peer.key]
    if not offer or offer.token ~= id or offer.session ~= peer.session or not G:IsOwner(t) then return end
    -- N confirms storage only. A is also proof of receipt on older clients.
    if room.battle and not offer.received and (op=="N" or op=="A") then
        counters.confirmed = counters.confirmed + 1
    end
    if op=="N" then
        if not offer.received then
            offer.received, offer.unconfirmed = true, nil
            refresh()
        end
        return
    end
    if op=="A" then
        offer.received, offer.unconfirmed, offer.joining = true, nil, true
        roster(t,peer,id,true)
        refresh()
        return
    end
    if op=="J" and not offer.joining then return end
    room.offers[peer.key], room.pending[peer.key] = nil, nil
    if op=="J" and count(room.members) < 10 then
        room.members[peer.key], room.departed[peer.key] = peer.name, nil
        rememberSession(t,peer)
        publish(t)
    else
        refresh()
    end
end

-- A snapshot is only authoritative from the owner. It cannot create a room
-- without an outstanding acceptance for that specific owner and invitation.
local function applyRoster(t, key, peer, id, data, me)
    local invite = G.invites[key]
    local battle = peer.tag and true or nil
    if t then
        if t.room.members[peer.key] ~= t.room.owner then return end
    elseif not invite or not invite.accepting or invite.token ~= id
        or invite.ownerKey ~= peer.key then return end
    local rev, names, title = data:match("^(%d+):([^:]+):(.+)$")
    rev = tonumber(rev)
    if not rev or rev < 1 or rev >= 1e9 or t and rev <= t.room.revision or not ns.ValidGroupName(title) then return end
    local members, departed = {}, t and t.room.departed or {}
    for name in (names..","):gmatch("(.-),") do
        local member = ns.GroupPeer(name, battle)
        if not member or member.name~=name or members[member.key] or count(members)>=10 then return end
        if not next(members) and member.key~=peer.key then return end
        members[member.key] = name
    end
    if not members[me.key] then return end
    if t then
        for k in pairs(t.room.members) do
            if not members[k] then
                departed[k]=rev
                if t.room.sessions then t.room.sessions[k]=nil end
            end
        end
        for k in pairs(members) do departed[k]=nil end
        t.room.owner, t.room.members, t.room.revision, t.name = members[peer.key], members, rev, ns.ValidGroupName(title)
    else
        if not G:Packet(key,peer,"J",id) then return end
        t = ns.store:OpenGroup(key,title,{members=members,owner=peer.name,revision=rev,battle=battle})
        if not t then return end
        rememberSession(t,peer)
        G.invites[key] = nil
        ns.store:Departures(battle)[departureKey(key,battle)] = nil
        C_Timer.After(3,function()
            if G:Current(t) and t.room.revision==rev then G:Packet(key,peer,"J",id) end
        end)
    end
    refresh(t)
end

-- All members remove a leaver immediately. The owner republishes the list.
-- On an owner departure, the first remaining character in key order takes over.
local function remove(t, peer)
    local r = t.room
    local ownerLeft = r.members[peer.key] == r.owner
    r.departed[peer.key], r.members[peer.key] = r.revision, nil
    if r.sessions then r.sessions[peer.key]=nil end
    for _,line in ipairs(t.lines) do
        if line.waiting then line.waiting[peer.key]=nil end
    end
    if r.offers then r.offers[peer.key] = nil end
    if ownerLeft then
        local first
        for key in pairs(r.members) do if not first or key<first then first=key end end
        r.owner = r.members[first]
    end
    if G:IsOwner(t) then publish(t) else refresh(t) end
end

function G:Leave(t)
    if self:Current(t) then
        local id = self:Token()
        self:Others(t,function(peer) self:Packet(t.key,peer,"L",id,tostring(t.room.revision)) end)
        -- Only a check on the original network can discover this departure.
        ns.store:Departures(t.room.battle)[departureKey(t.key,t.room.battle)] = time()
    elseif not self:LocalOnly(t) then return nil, unavailable end
    ns.store:Delete(t)
    refresh(t)
    return true
end

function G:Login(battleOnly)
    for _,t in pairs(ns.store.threads) do
        if t.room and (not battleOnly or t.room.battle) and self:Current(t) then
            self:Others(t,function(peer)
                self:Packet(t.key,peer,"Q",self:Token(),tostring(t.room.revision))
            end)
        end
    end
end

-- Reassemble only known senders' bounded, short-lived fragments. Never
-- interpret a partial message, even when a roster or UTF-8 draft is reordered.
local partial = {}
local function assemble(key, peer, op, id, i, n, data)
    if n==1 then return data end
    local index = key..":"..peer.key..":"..op..":"..id
    local entry = partial[index]
    if not entry then
        if count(partial)>=64 then return end
        entry = {n=n}
        partial[index] = entry
        C_Timer.After(10,function() if partial[index]==entry then partial[index]=nil end end)
    end
    if entry.n~=n or entry[i] then return end
    entry[i] = data
    for j=1,n do if not entry[j] then return end end
    partial[index] = nil
    return table.concat(entry)
end

function G:Receive(peer, packet, session)
    local battle = peer.tag and true or nil
    if packet:sub(1,3) ~= (battle and "B1:" or "G1:") then return end
    -- PeerPacket has verified the sender. Use the full BattleTag for group
    -- identity, never the possibly shared display name of a whisper thread.
    local me, sender = availablePlayer(battle), ns.GroupPeer(peer.tag or peer.name, battle)
    if not me or not sender or sender.key ~= peer.key or ignored(sender) or sender.key==me.key then return end
    peer = sender
    peer.session = session
    local group, op, id, i, n, data = packet:match("^[BG]1:([%d%-]+):(%u):([%d%-]+):([1-5])([1-5]):(.*)$")
    if not ns.ValidGroupID(group) or not ns.ValidGroupID(id) or i>n or #data>chunk then return end
    local key = "group:"..group
    local t, invite = ns.store.threads[key], self.invites[key]
    if t and (not t.room or t.room.battle ~= battle) then return end
    if invite and invite.battle ~= battle then return end
    if not t then
        if op=="I" and n=="1" then return invitation(key,peer,id,data) end
        if op=="X" and n=="1" and data=="" then
            -- Cancellation can arrive before the original invitation.
            rememberInvitation(key,peer,id)
            if invite and invite.ownerKey==peer.key and invite.token==id and invite.session==session then
                self.invites[key] = nil
                refresh()
            end
            return
        end
        if (op=="Q" or op=="P") and ns.store:Departures(battle)[departureKey(key,battle)] then
            return self:Packet(key,peer,"L",id,data)
        end
        if not (op=="S" and invite and invite.accepting and invite.token==id
            and invite.ownerKey==peer.key and invite.session==session) then return end
    elseif not t.room.members[me.key] then return
    elseif op=="N" or op=="A" or op=="D" or op=="J" then
        if n=="1" and data=="" then return response(t,peer,id,op) end
        return
    elseif not t.room.members[peer.key] then return end

    if op=="M" or op=="S" then
        data = assemble(key,peer,op,id,tonumber(i),tonumber(n),data)
        if not data then return end
    elseif n~="1" then return end
    if op=="S" then return applyRoster(t,key,peer,id,data,me) end
    if op=="L" then
        -- A delayed departure may refer to an earlier membership. Ask
        -- again against the current revision before removing a rejoiner.
        if tonumber(data)~=t.room.revision then
            return self:Packet(key,peer,"Q",id,tostring(t.room.revision))
        end
        return remove(t,peer)
    end
    if op=="Q" or op=="P" then
        local rev = tonumber(data)
        if not rev or rev < 1 or rev >= 1e9 or rev % 1 ~= 0 then return end
        rememberSession(t,peer)
        if self:IsOwner(t) and rev<t.room.revision then roster(t,peer)
        elseif t.room.members[peer.key]==t.room.owner and rev>t.room.revision then
            self:Packet(key,peer,"Q",id,tostring(t.room.revision))
        end
        if op=="Q" then return end
    end
    self:ReceiveMessage(t,peer,op,id,data,me)
end
