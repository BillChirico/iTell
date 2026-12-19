local _, ns = ...
local G = {invites={}}
ns.groupChats = G

-- Permanent rooms are independent of a party, a contact folder and the
-- sender's open tabs. Only the current owner can add members or rename a room.
local function count(map)
    local n = 0
    for _ in pairs(map) do n = n + 1 end
    return n
end

function G:Me()
    if ns.Locked() then return end
    return ns.Character(ns.UnitName("player") or ns.Read(UnitName, "player"))
end

function G:Available()
    return not ns.store.options.streamer and self:Me() and ns.PeerChannel({}) ~= nil
end

function G:IsOwner(t)
    local me = self:Me()
    return me and t and t.room and ns.Character(t.room.owner).key == me.key
end

function G:Current(t)
    local me = self:Me()
    return me and t and t.room and t.room.members[me.key] and ns.store.threads[t.key] == t and self:Available()
end

function G:Token()
    return (ns.Read(GetServerTime) or time()) .. "-" .. math.random(100000,999999) .. math.random(100000,999999)
end

local function ignored(peer)
    local t = ns.store.threads[peer.key]
    return t and t.ignored
end

-- G1 is independent of the two-player reaction and typing protocols. Only
-- explicit group drafts may carry text. Never forward captured whispers.
-- A 255-byte draft or a long roster may need more than one direct packet.
local chunk = 172
function G:Packet(key, peer, op, id, body)
    if not peer or peer.tag or ignored(peer) or not self:Available() then return end
    body = body or ""
    local header = "G1:" .. key:sub(7) .. ":" .. op .. ":" .. id .. ":"
    local parts = math.max(1, math.ceil(#body/chunk))
    if parts > 5 then return end
    for i=1,parts do
        local data = header .. i .. parts .. ":" .. body:sub((i-1)*chunk+1,i*chunk)
        if not ns.SendPeerPacket(peer, data) then return end
    end
    return true
end

function G:Others(t, fn)
    local me = self:Me()
    if not me then return end
    for key, name in pairs(t.room.members) do
        if key ~= me.key then fn({key=key,name=name}) end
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

function G:Create(name)
    if not self:Available() then return nil, unavailable end
    name = ns.ValidGroupName(name)
    if not name then return nil, invalid end
    local me = self:Me()
    local key = "group:" .. self:Token()
    if #me.name > 64 or ns.store.threads[key] then return nil, unavailable end
    local t = ns.store:OpenGroup(key,name,{owner=me.name, members={[me.key]=me.name}, revision=1})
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

function G:Invite(t, name)
    if not self:Current(t) or not self:IsOwner(t) then return nil, unavailable end
    local peer = ns.Character(name)
    if not peer or #peer.name > 64 then return nil, "Enter a character name." end
    local room = t.room
    if room.members[peer.key] or room.pending[peer.key] then return nil, "Already a member or invited." end
    if count(room.members) + count(room.pending) >= 10 then return nil, "Group chats hold up to 10 players." end
    local offer, title, sent = {token=self:Token()}, t.name, time()
    if not self:Packet(t.key,peer,"I",offer.token,title) then return nil, failed end
    room.offers = room.offers or {}
    room.offers[peer.key], room.pending[peer.key] = offer, peer.name
    -- A queued whisper is not a receipt. Retry just the original invitation,
    -- and keep the seat available for older clients that never send N.
    local function waiting()
        return t.room == room and room.offers[peer.key] == offer and not offer.received
            and self:Current(t) and self:IsOwner(t) and not ignored(peer)
    end
    C_Timer.After(3,function()
        if waiting() and time()-sent < 10 then self:Packet(t.key,peer,"I",offer.token,title) end
    end)
    C_Timer.After(10,function()
        if waiting() then
            offer.unconfirmed = true
            refresh()
        end
    end)
    C_Timer.After(120,function()
        if room.offers[peer.key] == offer then
            room.offers[peer.key],room.pending[peer.key] = nil,nil
            if ns.store.threads[t.key] == t then refresh() end
        end
    end)
    refresh()
    return true
end

local function respond(invite, accept)
    if not invite or G.invites[invite.key] ~= invite or invite.accepting or not G:Available() then
        return nil, unavailable
    end
    local peer = ns.Character(invite.owner)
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

-- Re-acknowledge the same offer without restarting its timer or raising a
-- second notification. A delayed copy after decline must not reopen it.
local recentInvites = {}
local function invitation(key, peer, id, name)
    name = ns.ValidGroupName(name)
    if not name then return end
    local current = G.invites[key]
    if current then
        if current.token == id and current.name == name and ns.Character(current.owner).key == peer.key then
            G:Packet(key,peer,"N",id)
        end
        return
    end
    if count(G.invites) >= 20 then return end
    local identity = key..":"..peer.key..":"..id
    for _, seen in ipairs(recentInvites) do if seen == identity then return end end
    if #recentInvites == 64 then table.remove(recentInvites,1) end
    recentInvites[#recentInvites+1] = identity
    local invite = {key=key, owner=peer.name, name=name, token=id}
    G.invites[key] = invite
    C_Timer.After(120,function()
        if G.invites[key] == invite then G.invites[key]=nil refresh() end
    end)
    G:Packet(key,peer,"N",id)
    refresh(nil,invite)
end

-- Accepting asks the owner for a proposed roster. Commit the new member
-- only on J, after that roster reached the intended player. An unanswered
-- or interrupted invitation never permanently consumes a seat.
local function response(t, peer, id, op)
    local room = t.room
    local offer = room.offers and room.offers[peer.key]
    if not offer or offer.token ~= id or not G:IsOwner(t) then return end
    -- N confirms storage only. A is also proof of receipt on older clients.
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
        publish(t)
    else
        refresh()
    end
end

-- A snapshot is only authoritative from the owner. It cannot create a room
-- without an outstanding acceptance for that specific owner and invitation.
local function applyRoster(t, key, peer, id, data)
    local invite = G.invites[key]
    local me = G:Me()
    if t then
        if ns.Character(t.room.owner).key ~= peer.key then return end
    elseif not invite or not invite.accepting or invite.token ~= id
        or ns.Character(invite.owner).key ~= peer.key then return end
    local rev, names, title = data:match("^(%d+):([^:]+):(.+)$")
    rev = tonumber(rev)
    if not rev or rev < 1 or rev >= 1e9 or t and rev <= t.room.revision or not ns.ValidGroupName(title) then return end
    local members, departed = {}, t and t.room.departed or {}
    for name in (names..","):gmatch("(.-),") do
        local member = ns.Character(name)
        if not member or #name>64 or member.name~=name or members[member.key] or count(members)>=10 then return end
        if not next(members) and member.key~=peer.key then return end
        members[member.key] = name
    end
    if not members[me.key] then return end
    if t then
        for k in pairs(t.room.members) do
            if not members[k] then departed[k]=rev end
        end
        for k in pairs(members) do departed[k]=nil end
        t.room.members, t.room.revision, t.name = members, rev, ns.ValidGroupName(title)
    else
        if not G:Packet(key,peer,"J",id) then return end
        t = ns.store:OpenGroup(key,title,{members=members,owner=peer.name,revision=rev})
        if not t then return end
        G.invites[key] = nil
        ns.store.db.groupDepartures[key] = nil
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
    r.departed[peer.key], r.members[peer.key] = r.revision, nil
    for _,line in ipairs(t.lines) do
        if line.waiting then line.waiting[peer.key]=nil end
    end
    if r.offers then r.offers[peer.key] = nil end
    if ns.Character(r.owner).key == peer.key then
        local first
        for key in pairs(r.members) do if not first or key<first then first=key end end
        r.owner = r.members[first]
    end
    if G:IsOwner(t) then publish(t) else refresh(t) end
end

function G:Leave(t)
    if not self:Current(t) then return nil, unavailable end
    local id = self:Token()
    self:Others(t,function(peer) self:Packet(t.key,peer,"L",id,tostring(t.room.revision)) end)
    -- No transcript or roster survives leaving. A former member who was
    -- offline can still discover the departure on their next membership check.
    ns.store.db.groupDepartures[t.key] = time()
    ns.store:Delete(t)
    refresh(t)
    return true
end

function G:Login()
    if not self:Available() then return end
    for _,t in pairs(ns.store.threads) do
        if self:Current(t) then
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

function G:Receive(peer, packet)
    if peer.tag or #peer.name>64 or ignored(peer) or not self:Available() or peer.key==self:Me().key then return end
    local group, op, id, i, n, data = packet:match("^G1:([%d%-]+):(%u):([%d%-]+):([1-5])([1-5]):(.*)$")
    if not ns.ValidGroupID(group) or not ns.ValidGroupID(id) or i>n or #data>chunk then return end
    local key = "group:"..group
    local t, invite = ns.store.threads[key], self.invites[key]
    if not t then
        if op=="I" and n=="1" then return invitation(key,peer,id,data) end
        if (op=="Q" or op=="P") and ns.store.db.groupDepartures[key] then
            return self:Packet(key,peer,"L",id,data)
        end
        if not (op=="S" and invite and invite.accepting and invite.token==id
            and ns.Character(invite.owner).key==peer.key) then return end
    elseif not self:Current(t) then return
    elseif op=="N" or op=="A" or op=="D" or op=="J" then
        if n=="1" and data=="" then return response(t,peer,id,op) end
        return
    elseif not t.room.members[peer.key] then return end

    if op=="M" or op=="S" then
        data = assemble(key,peer,op,id,tonumber(i),tonumber(n),data)
        if not data then return end
    elseif n~="1" then return end
    if op=="S" then return applyRoster(t,key,peer,id,data) end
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
        if not rev then return end
        if self:IsOwner(t) and rev<t.room.revision then roster(t,peer)
        elseif peer.key==ns.Character(t.room.owner).key and rev>t.room.revision then
            self:Packet(key,peer,"Q",id,tostring(t.room.revision))
        end
        if op=="Q" then return end
    end
    self:ReceiveMessage(t,peer,op,id,data)
end
