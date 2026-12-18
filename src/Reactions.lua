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

local function enabled()
    return ns.store.options.reactions and not ns.store.options.streamer and not ns.Locked()
end

local function allowed(t)
    return t and not t.request and not t.ignored and ns.store.threads[t.key] == t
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
    return enabled() and allowed(t) and line and line.reactionID and ns.ReactionChannel(t)
        and findLine(t, line.reactionID) == line
end

local function refresh(t)
    if ns.store.active == t then ns.ui:ReflowMessages() end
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
    local ui = ns.ui
    if not ns.reactions[index] or not ns.CanReact(t, line) or ns.store.active ~= t
        or not ui.chat:IsVisible() then return end
    local current = line.pendingReaction or line.mine
    local value = current == index and 0 or index
    local revision = (line.myRevision or 0) + 1
    if revision >= 1e9 or not ns.SendReactionPacket(t, "R:"..line.reactionID..":"..revision..":"..value) then
        failure(t, "Couldn't send reaction.")
        return
    end
    line.myRevision, line.pendingReaction = revision, value
    ui.error:Hide()
    if C_Timer and C_Timer.After then
        local key, id = t.key, line.reactionID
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
local function clock()
    return ns.Read(GetServerTime) or time()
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
    for i = #early, 1, -1 do
        if early[i].key == t.key then table.remove(early, i) end
    end
end

local function pair(t, line, match, id)
    if ns.SendReactionPacket(t, "A:"..id) then
        line.reactionID, match.id = id, id
    end
end

function ns.ReactionLine(t, line)
    local now, hash, n = clock(), ns.Fingerprint(line.text), 1
    for i = #recent, 1, -1 do
        local prev = recent[i]
        if now - prev.at > 30 then break end
        if prev.key == t.key and prev.out == line.out and prev.hash == hash then
            n = prev.n + 1
            break
        end
    end
    -- Count even skipped copies locally. A deletion, pending request or
    -- opt-out between identical whispers must not shift the next match.
    local match = {key=t.key, at=now, hash=hash, out=line.out, n=n}
    remember(recent, match)
    if not enabled() or not allowed(t) then return end
    if line.out then
        local id = now .. "-" .. math.random(100000,999999) .. math.random(100000,999999)
        if not findLine(t, id) and ns.SendReactionPacket(t, "M:"..id..":"..n..":"..hash) then
            line.offer = id
        end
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
    if not fresh(id) or not n or n < 1 or n > 1e9 or (t and findLine(t, id)) then return end
    for _, m in ipairs(early) do
        if m.key == key and m.id == id then return end
    end
    local match
    for i = #recent, 1, -1 do
        local m = recent[i]
        if m.key == key and m.serial then
            if m.id == id then return end
            if m.hash == hash and m.n == n and math.abs(clock() - m.at) <= 15 then match = m end
        end
    end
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

function ns.ReceiveReaction(event, ...)
    if not ns.store.options.reactions or ns.store.options.streamer then return end
    local peer, data = ns.ReactionPacket(event, ...)
    if not peer or #data > 80 then return end
    local t = ns.store.threads[peer.key]
    if t and not allowed(t) then return end
    local id, n, hash = data:match("^M:(%d+%-%d+):(%d+):(%d+%-%d+%-%d+)$")
    if id then return offered(peer.key, t, id, tonumber(n), hash) end
    if not t then return end
    id = data:match("^A:(%d+%-%d+)$")
    if id then
        local line = findLine(t, id)
        if line and line.out and line.offer == id and fresh(id) then
            line.reactionID, line.offer = id, nil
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
            line.reactionID, line.offer = token, nil
        end
        if not line.reactionID then return end
        if revision <= (line.theirRevision or 0) then return end
        if not ns.SendReactionPacket(t, "K:"..token..":"..revision..":"..value) then return end
        line.theirRevision, line.theirs = revision, value > 0 and value or nil
    else
        if revision ~= line.myRevision or value ~= line.pendingReaction then return end
        line.pendingReaction, line.mine = nil, value > 0 and value or nil
    end
    refresh(t)
end
