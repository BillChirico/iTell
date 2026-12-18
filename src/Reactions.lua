local _, ns = ...

-- Compare captured chat without copying message text into add-on packets.
-- Core also uses this when discarding a cleared whisper's late echo.
function ns.Fingerprint(text)
    local a, b = 1, 7
    for i = 1, #text do
        a = (a * 131 + text:byte(i)) % 2147483647
        b = (b * 257 + text:byte(i)) % 2147483629
    end
    return #text .. "-" .. a .. "-" .. b
end

local function clock()
    return ns.Read(GetServerTime) or time()
end

local function enabled()
    return ns.store.options.reactions and not ns.store.options.streamer and not ns.Locked()
end

local function allowed(t)
    return t and not t.room and not t.request and not t.ignored and ns.store.threads[t.key] == t
end

-- Look up only live lines for this verified peer. A replay must never
-- recreate cleared history, create a tab, or change conversation order.
local function findLine(t, id)
    for i = #t.lines, 1, -1 do
        local line = t.lines[i]
        if line.reactionID == id or line.offer == id then return line end
    end
end

function ns.CanReact(t, line)
    if t and t.room then return ns.groupChats:CanReact(t,line) end
    return enabled() and allowed(t) and line and line.reactionID and ns.PeerChannel(t)
        and findLine(t, line.reactionID) == line
end

local function refresh(t)
    if ns.store.active == t then ns.ui:ReflowMessages() end
    if ns.ui:HasPopout(t) then ns.ui:RefreshPopouts() end
end

local function failure(t, reason)
    local ui = ns.ui
    if ns.store.active == t and ui.chat:IsVisible() then
        ui.error.label:SetText(ns.L(reason))
        ui.error:Show()
    end
end

-- R carries the new state (zero removes it), never a relative toggle.
-- K confirms the exact revision. A locally queued packet alone proves nothing.
function ns.React(t, line, index)
    if t and t.room then return ns.groupChats:React(t,line,index) end
    local ui = ns.ui
    if not ns.reactions[index] or ns.store.active ~= t or not ui.chat:IsVisible()
        or not ns.PrepareReaction(t, line) then return end
    if not line.reactionID then
        if not line.sync then return failure(t, "Couldn't send reaction.") end
        if line.sync.choice == index then line.sync.choice = nil
        else line.sync.choice = index end
        ui.error:Hide()
        return true
    end
    local current = line.pendingReaction or line.mine
    local value = current == index and 0 or index
    local revision = (line.myRevision or 0) + 1
    local packet = "R:"..line.reactionID..":"..revision..":"..value
    if revision >= 1e9 or not ns.SendPeerPacket(t, packet) then
        failure(t, "Couldn't send reaction.")
        return
    end
    line.myRevision, line.pendingReaction = revision, value
    ui.error:Hide()
    if C_Timer and C_Timer.After then
        local key, id, sent = t.key, line.reactionID, clock()
        -- A reaction can overtake the history match on Battle.net. Repeat
        -- the same revision once so a delayed match or lost K can recover.
        C_Timer.After(2, function()
            local thread = ns.store.threads[key]
            local item = thread and findLine(thread, id)
            if item and item.myRevision == revision and item.pendingReaction == value
                and clock()-sent < 6 and ns.CanReact(thread, item) then ns.SendPeerPacket(thread, packet) end
        end)
        C_Timer.After(6, function()
            local thread = ns.store.threads[key]
            local item = thread and findLine(thread, id)
            if not item or item.myRevision ~= revision or not item.pendingReaction then return end
            item.pendingReaction = nil
            if ns.CanReact(thread, item) then failure(thread, "Reaction unconfirmed.") end
        end)
    end
    return true
end

-- M follows the normal outgoing whisper echo. Match it to an actual incoming
-- whisper by fingerprint and occurrence within a burst, even if the add-on
-- channel overtakes chat or reorders packets. A is the recipient's acceptance.
local early, recent = {}, {}
local function token()
    return clock() .. "-" .. math.random(100000,999999) .. math.random(100000,999999)
end

local function fresh(id)
    local stamp = tonumber(id:match("^(%d+)%-"))
    return #id <= 24 and stamp and math.abs(clock() - stamp) <= 15
end

local function remember(list, entry)
    if #list == 64 then table.remove(list, 1) end
    list[#list+1] = entry
end

function ns.ClearReactionOffers(t)
    t.syncJob, t.reactionProbe = nil, nil
    for _, line in ipairs(t.lines) do
        line.sync, line.offer, line.pendingReaction = nil, nil, nil
    end
    for i = #early, 1, -1 do
        if early[i].key == t.key then table.remove(early, i) end
    end
end

function ns.ReactionSettingsChanged()
    if ns.store.options.streamer or not ns.store.options.reactions then
        early = {}
        for _, t in pairs(ns.store.threads) do ns.ClearReactionOffers(t) end
    elseif ns.ui.chat:IsVisible() then
        ns.SyncReactions(ns.store.active)
    end
end

local function matched(t, line, id)
    local choice = line.sync and line.sync.choice
    line.reactionID, line.offer, line.sync = id, nil, nil
    t.reactionPeer = true
    if choice then ns.React(t, line, choice) end
end

-- A match on any retained line is evidence that this contact uses iTell.
-- Keep the actual send gate stricter than availability of the picker.
local function known(t)
    if t.reactionPeer then return true end
    for _, line in ipairs(t.lines) do
        if line.reactionID then return true end
    end
end

local function fingerprint(line)
    if not line.reactionHash then line.reactionHash = ns.Fingerprint(line.text) end
    return line.reactionHash
end

-- Local serials and absolute positions differ across installations. Use the
-- occurrence among identical whispers in a small time window, counting even
-- already matched copies. A missing copy must not shift later reactions.
local function occurrence(t, out, at, hash, target)
    local total, position, found = 0
    for _, line in ipairs(t.lines) do
        if line.out == out and math.abs(line.at - at) <= 15 and fingerprint(line) == hash then
            total = total + 1
            if target == line or target == total then position, found = total, line end
        end
    end
    return position, total, found
end

local function waiting(t, id)
    for _, line in ipairs(t.lines) do
        if line.sync and line.sync.id == id then return line end
    end
end

local function available(t)
    return enabled() and allowed(t) and ns.PeerChannel(t)
end

local function request(t, line, manual)
    if line.sync then
        if manual then line.sync.manual = true end
        return true
    end
    if not (C_Timer and C_Timer.After) then return end
    local hash = fingerprint(line)
    local n, count = occurrence(t, line.out, line.at, hash, line)
    if not n then return end
    -- The original sender owns the proposed ID, even when both players
    -- open their pickers at once. Keep an outstanding live offer if present.
    if line.out and not line.offer then
        local proposal = token()
        if findLine(t, proposal) then return end
        line.offer = proposal
    end
    local key, id = t.key, token()
    local packet = table.concat({"S2", id, line.out and "O" or "I", line.at,
        n, count, line.reactionOrder or 0, hash, line.offer or "0"}, ":")
    line.sync = {id=id, n=n, count=count, manual=manual}
    line.syncAt = clock()
    ns.SendPeerPacket(t, packet)
    C_Timer.After(3, function()
        local thread = ns.store.threads[key]
        if not available(thread) or not fresh(id) then return end
        local item = waiting(thread, id)
        if not item or clock()-item.syncAt < 3 or clock()-item.syncAt >= 8 then return end
        if not item.sync.manual and (item.private or ns.store:IsPrivate(thread)) then return end
        ns.SendPeerPacket(thread, packet)
    end)
    C_Timer.After(8, function()
        local thread = ns.store.threads[key]
        local item = thread and waiting(thread, id)
        if not item then return end
        local choice = item.sync.choice
        item.sync = nil
        if choice and available(thread) then
            failure(thread, "Couldn't match this whisper. Both players need it in iTell.")
        end
    end)
    return true
end

function ns.PrepareReaction(t, line)
    if t and t.room then return ns.CanReact(t,line) end
    if not line or not available(t) then return end
    if line.reactionID then return ns.CanReact(t, line) end
    if not known(t) then return end
    for _, item in ipairs(t.lines) do
        if item == line then
            request(t, line, true)
            return true
        end
    end
end

-- Ask about support without sharing history with unknown clients. Give
-- live offers time to finish before falling back to a separate probe.
local function backgroundStep(t)
    local now = clock()
    if not known(t) then
        if ns.store.active ~= t or not ns.ui.chat:IsVisible() then return end
        local latest = t.lines[#t.lines]
        if latest.offer and latest.liveAt and now-latest.liveAt < 16 then
            return 16 - (now-latest.liveAt)
        end
        if not t.probeAt or now-t.probeAt >= 60 then
            t.probeAt, t.reactionProbe = now, token()
            ns.SendPeerPacket(t, "P2:"..t.reactionProbe)
        end
        return
    end
    local delay
    for i = #t.lines, math.max(1, #t.lines-19), -1 do
        local line = t.lines[i]
        if not line.reactionID and not line.private and not line.request and not line.sync
            and math.abs(time()-line.at) <= 1800 and (not line.syncAt or now-line.syncAt >= 60) then
            if line.liveAt and now-line.liveAt < 16 then
                delay = 16 - (now-line.liveAt)
            elseif request(t, line) then
                return 1
            end
        end
    end
    return delay
end

-- One short, paced pass per active conversation. Timer closures keep only
-- the key and a cancellation marker, never the thread or whisper text.
function ns.SyncReactions(t)
    if not (C_Timer and C_Timer.After) or not available(t) or #t.lines == 0 or t.syncJob then return end
    local key, job = t.key, {}
    t.syncJob = job
    local function step(remaining)
        local thread = ns.store.threads[key]
        if not thread or thread.syncJob ~= job then return end
        thread.syncJob = nil
        if not available(thread) or #thread.lines == 0 or ns.store:IsPrivate(thread) then return end
        local delay = backgroundStep(thread)
        if delay and remaining > 1 then
            thread.syncJob = job
            C_Timer.After(delay, function() step(remaining-1) end)
        end
    end
    C_Timer.After(2, function() step(8) end)
end

-- P2/H2 discover support. S2/Y2 repair one historical line. Only a fresh
-- request can bind an old message ID, and only for the same verified peer.
local function synchronize(t, data)
    local kind, id = data:match("^([PH])2:(%d+%-%d+)$")
    if kind then
        if not fresh(id) or #t.lines == 0 then return end
        if kind == "P" then
            if t.answeredAt and clock()-t.answeredAt < 2 then return end
            t.answeredAt = clock()
            ns.SendPeerPacket(t, "H2:"..id)
        elseif t.reactionProbe ~= id then return end
        t.reactionPeer, t.reactionProbe = true, nil
        ns.SyncReactions(t)
        return
    end

    local response, shared = data:match("^Y2:(%d+%-%d+):(%d+%-%d+)$")
    if response then
        if not fresh(response) or #shared > 24 then return end
        local line = waiting(t, response)
        if not line then return end
        local existing = findLine(t, shared)
        if existing and existing ~= line then return end
        local n, count = occurrence(t, line.out, line.at, fingerprint(line), line)
        if line.sync.n == n and line.sync.count == count then matched(t, line, shared) end
        return
    end

    local query, direction, at, n, count, order, hash, proposal =
        data:match("^S2:(%d+%-%d+):([IO]):(%d+):(%d+):(%d+):(%d+):(%d+%-%d+%-%d+):([%d%-]+)$")
    if not query or not fresh(query) or #at > 11 or #order > 9 then return end
    local out = direction == "I"
    if out and proposal ~= "0" or not out and (#proposal > 24 or not proposal:match("^%d+%-%d+$")) then return end
    local _, total, line = occurrence(t, out, tonumber(at), hash, tonumber(n))
    if not line or total ~= tonumber(count) then return end
    if line.reactionOrder and order ~= "0" and line.reactionOrder ~= tonumber(order) then return end
    -- A lost acceptance followed by a reload can leave just one player
    -- with the ID. Preserve that ID and all associated revisions.
    local chosen = line.reactionID or line.offer or (out and token() or proposal)
    local existing = findLine(t, chosen)
    if existing and existing ~= line then return end
    if ns.SendPeerPacket(t, "Y2:"..query..":"..chosen) then matched(t, line, chosen) end
end

local function pair(t, line, match, id)
    if ns.SendPeerPacket(t, "A:"..id) then
        match.id, match.ack = id, clock()
        matched(t, line, id)
    end
end

-- Only retry matching metadata. Reuse the original offer so a lost A can
-- be recovered without creating a second ID or resending a whisper.
local function offer(t, line, n, hash)
    local id, key = token(), t.key
    if findLine(t, id) then return end
    local packet = "M:"..id..":"..n..":"..hash
    line.offer = id
    ns.SendPeerPacket(t, packet)
    if not (C_Timer and C_Timer.After) then return end
    local function retry()
        local thread = ns.store.threads[key]
        if not enabled() or not allowed(thread) or not fresh(id) then return end
        local item = findLine(thread, id)
        if item and item.offer == id then ns.SendPeerPacket(thread, packet) end
    end
    C_Timer.After(2, retry)
    C_Timer.After(7, retry)
end

function ns.ReactionLine(t, line)
    local now, hash, n = clock(), ns.Fingerprint(line.text), 1
    local privateBurst = line.private
    for i = #recent, 1, -1 do
        local prev = recent[i]
        if now - prev.at > 30 then break end
        if prev.key == t.key and prev.out == line.out and prev.hash == hash then
            n = prev.n + 1
            privateBurst = privateBurst or prev.privateBurst
            break
        end
    end
    -- Count even skipped copies locally. A deletion, pending request or
    -- opt-out between identical whispers must not shift the next match.
    local match = {key=t.key, at=now, hash=hash, out=line.out, n=n, privateBurst=privateBurst}
    remember(recent, match)
    if not enabled() or not allowed(t) then return end
    -- Keep the original occurrence through selective deletion and reload.
    -- Never persist an ordinal that counts a private copy.
    if not privateBurst then line.reactionOrder = n end
    line.liveAt, line.reactionHash = now, hash
    ns.SyncReactions(t)
    if line.out then
        offer(t, line, n, hash)
    else
        match.serial = line.serial
        for i = #early, 1, -1 do
            local m = early[i]
            if m.key == t.key and m.hash == hash and m.n == n and fresh(m.id) then
                table.remove(early, i)
                pair(t, line, match, m.id)
                return
            end
        end
    end
end

local function offered(key, t, id, n, hash)
    if not fresh(id) or not n or n < 1 or n > 1e9 then return end
    for _, m in ipairs(early) do
        if m.key == key and m.id == id then return end
    end
    local match
    for i = #recent, 1, -1 do
        local m = recent[i]
        if m.key == key and m.serial then
            if m.id == id then
                local line = t and findLine(t, id)
                if line and line.serial == m.serial and m.hash == hash and m.n == n and clock()-m.ack >= 2 then
                    m.ack = clock()
                    ns.SendPeerPacket(t, "A:"..id)
                end
                return
            end
            if m.hash == hash and m.n == n and math.abs(clock() - m.at) <= 15 then match = m end
        end
    end
    if t and findLine(t, id) then return end
    if t and match then
        -- Keep just a serial in the bounded cache. Deletion and expiry
        -- must release the line even when its offer is still in flight.
        for i = #t.lines, 1, -1 do
            local line = t.lines[i]
            if line.serial == match.serial and not line.reactionID then return pair(t, line, match, id) end
        end
        return
    end
    remember(early, {key=key, id=id, hash=hash, n=n})
end

function ns.ReceiveReaction(peer, data)
    if not enabled() or #data > 112 then return end
    local t = ns.store.threads[peer.key]
    if t and not allowed(t) then return end
    local id, n, hash = data:match("^M:(%d+%-%d+):(%d+):(%d+%-%d+%-%d+)$")
    if id then return offered(peer.key, t, id, tonumber(n), hash) end
    if not t then return end
    if data:sub(2,3) == "2:" then return synchronize(t, data) end
    id = data:match("^A:(%d+%-%d+)$")
    if id then
        local line = findLine(t, id)
        if line and line.out and line.offer == id and fresh(id) then
            matched(t, line, id)
        end
        return
    end

    local kind, token, revision, value = data:match("^([RK]):(%d+%-%d+):(%d+):(%d)$")
    if not kind then return end
    revision, value = tonumber(revision), tonumber(value)
    if revision < 1 or revision >= 1e9 or value > #ns.reactions then return end
    local line = findLine(t, token)
    if not line then return end
    if kind == "R" then
        -- Battle.net may deliver the first reaction ahead of A. Only the
        -- verified peer with our current offer can confirm it this way.
        if line.out and line.offer == token and fresh(token) then
            matched(t, line, token)
        end
        if not line.reactionID then return end
        local ack = "K:"..token..":"..revision..":"..value
        if revision <= (line.theirRevision or 0) then
            if revision == line.theirRevision and value == (line.theirs or 0)
                and line.ackUntil and clock() <= line.ackUntil then
                line.ackUntil = nil
                ns.SendPeerPacket(t, ack)
            end
            return
        end
        if not ns.SendPeerPacket(t, ack) then return end
        line.ackUntil = clock()+6
        line.theirRevision, line.theirs = revision, value > 0 and value or nil
    else
        if revision ~= line.myRevision or value ~= line.pendingReaction then return end
        line.pendingReaction, line.mine = nil, value > 0 and value or nil
    end
    refresh(t)
end
