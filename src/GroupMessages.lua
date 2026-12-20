local _, ns = ...
local G = ns.groupChats

local function find(t, author, id)
    for _, line in ipairs(t.lines) do
        if line.messageID==id and line.author:lower()==author:lower() then return line end
    end
end

local function update(t, sent, first)
    local ui = ns.ui
    local reading = ui.chat:IsVisible() and ui.store.active==t
    local detached = ui:ReadingPopout(t)
    if detached then t.unread=0 end
    ui:FollowupMessage(t,sent)
    if not sent and ui:Notify(t,first,detached or reading and ui:AtEnd()) then return end
    if reading then ui:RenderMessages(not ui:AtEnd()) end
    if ui.history:IsVisible() then ui:Results() end
    if ui.notifications:IsVisible() then ui:RefreshNotifications() end
    ui:UpdateTabs()
end

local function delivery(t, state)
    t.groupDelivery = state
    if ns.store.active==t then ns.ui:UpdateComposer() else ns.ui:SyncPopouts() end
end

-- Check live membership before releasing any draft text. A previously
-- offline player may have left, disabled iTell or enabled streamer mode.
-- P -> Y -> M -> K. A Y releases one message once, a K confirms receipt.
function G:Send(t, text, private)
    local me = self:Current(t)
    if not me then return nil, "Group chat is unavailable right now." end
    if not ns.ValidGroupText(text) then return nil, "Send plain text or item links up to 255 bytes." end
    local id, waiting, queued = self:Token(), {}, false
    local author = me.name
    if find(t,author,id) then return nil, "Send failed" end
    self:Others(t,function(peer)
        waiting[peer.key] = "probe"
        if self:Packet(t.key,peer,"P",id,tostring(t.room.revision)) then queued=true end
    end)
    if not queued then
        delivery(t,"Send failed")
        return nil, next(waiting) and "Couldn't send the group update." or "Invite another member before sending."
    end
    local details = {author=author, messageID=id, private=private}
    if not ns.store:Add(t,text,true,details) then return nil, "Send failed" end
    local line = t.lines[#t.lines]
    line.waiting, t.latestSend = waiting, id
    delivery(t,nil)
    update(t,true)
    C_Timer.After(10,function()
        if line.waiting then
            line.waiting = nil
            if self:Current(t) and t.latestSend==id and find(t,author,id)==line then delivery(t,"Unconfirmed") end
        end
    end)
    return true
end

local function refresh(t)
    local ui = ns.ui
    if ns.store.active==t then ui:ReflowMessages() end
    if ui:HasPopout(t) then ui:RefreshPopouts() end
end

function G:CanReact(t,line)
    if not ns.store.options.reactions or not self:Current(t) or not line or not line.messageID then return end
    -- The vote carries the author's identity. Don't disclose a former
    -- member's BattleTag to players who joined after their departure.
    if t.room.battle then
        local author = ns.GroupPeer(line.author,true)
        if not author or not t.room.members[author.key] then return end
    end
    return find(t,line.author,line.messageID)==line
end

-- Each voter owns exactly one monotonically versioned value per message.
-- Zero is a removal, retained to reject delayed copies of the old vote.
local function record(line, voter, revision, value)
    local votes = line.votes or {}
    if votes[voter.key] and votes[voter.key].revision>=revision then return end
    votes[voter.key] = {name=voter.name,revision=revision,value=value}
    line.votes = votes
    return true
end

function G:React(t, line, index)
    if not ns.reactions[index] or not self:CanReact(t,line) then return end
    local ui, me = ns.ui, self:Me(t.room.battle)
    if not me then return end
    if not (ui.chat:IsVisible() and ns.store.active==t or ui:HasPopout(t)) then return end
    local old = line.votes and line.votes[me.key]
    local revision = old and old.revision+1 or 1
    local value = old and old.value==index and 0 or index
    local data = line.author..":"..revision..":"..value
    local queued, waiting = false, {}
    self:Others(t,function(peer)
        waiting[peer.key] = true
        if self:Packet(t.key,peer,"R",line.messageID,data) then queued=true end
    end)
    if not queued then return nil, "Couldn't send reaction." end
    record(line,me,revision,value)
    -- Retry the same absolute revision once, only for missing confirmations.
    if C_Timer and C_Timer.After then
        line.votePending = {data=data, waiting=waiting}
        C_Timer.After(2,function()
            if not line.votePending or line.votePending.data~=data then return end
            line.votePending = nil
            if not self:CanReact(t,line) then return end
            self:Others(t,function(peer)
                if waiting[peer.key] then self:Packet(t.key,peer,"R",line.messageID,data) end
            end)
        end)
    end
    refresh(t)
    return true
end

-- A third player's reaction can arrive before the original author's M.
-- Keep only a small number of metadata records briefly, never chat text.
local function reaction(t, peer, id, data)
    if not ns.store.options.reactions then return end
    local author, rev, value = data:match("^([^:]+):(%d+):(%d)$")
    local member = ns.GroupPeer(author, t.room.battle)
    rev, value = tonumber(rev), tonumber(value)
    if not member or rev<1 or rev>=1e9 or value>#ns.reactions then return end
    local line = find(t,member.name,id)
    if line then
        G:Packet(t.key,peer,"V",id,data)
        if record(line,peer,rev,value) then refresh(t) end
    elseif t.room.members[member.key] then
        local early = t.earlyVotes or {}
        t.earlyVotes = early
        if #early==64 then table.remove(early,1) end
        early[#early+1] = {author=member.key, peer=peer, id=id, rev=rev, value=value, at=time()}
    end
end

function G:ReceiveMessage(t, peer, op, id, data, me)
    if op=="P" then
        -- Keep recent IDs separate from history so clearing or evicting a
        -- line cannot allow delayed duplicate fragments to restore it.
        local recent = t.groupReceipts or {}
        t.groupReceipts = recent
        local key = peer.key..":"..id
        if recent[key] then return end
        if #recent==256 then recent[table.remove(recent,1)] = nil end
        recent[#recent+1], recent[key] = key, time()
        self:Packet(t.key,peer,"Y",id)
    elseif op=="Y" or op=="K" then
        local line = find(t,me.name,id)
        local waiting = line and line.waiting
        if not waiting then return end
        if op=="Y" and waiting[peer.key]=="probe" then
            waiting[peer.key] = "sent"
            self:Packet(t.key,peer,"M",id,line.text)
        elseif op=="K" and waiting[peer.key]=="sent" then
            waiting[peer.key] = nil
            if not next(waiting) then line.waiting = nil end
        end
    elseif op=="M" and ns.ValidGroupText(data) then
        local key = peer.key..":"..id
        local at = t.groupReceipts and t.groupReceipts[key]
        if type(at)~="number" or time()-at>15 then return end
        t.groupReceipts[key] = true
        local first = t.unread==0
        if not ns.store:Add(t,data,false,{author=peer.name,messageID=id}) then return end
        local line, early = t.lines[#t.lines], t.earlyVotes or {}
        for i=#early,1,-1 do
            local r = early[i]
            if time()-r.at>10 then table.remove(early,i)
            elseif r.author==peer.key and r.id==id then
                if t.room.members[r.peer.key] and ns.store.options.reactions then record(line,r.peer,r.rev,r.value) end
                table.remove(early,i)
            end
        end
        self:Packet(t.key,peer,"K",id)
        update(t,false,first)
    elseif op=="R" then
        reaction(t,peer,id,data)
    elseif op=="V" then
        local author = data:match("^([^:]+):")
        local line = author and find(t,author,id)
        if line and line.votePending and line.votePending.data==data then
            line.votePending.waiting[peer.key] = nil
        end
    end
end
