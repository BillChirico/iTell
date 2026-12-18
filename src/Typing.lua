local _, ns = ...

-- Only a focused reply box can be composing. Several conversations can
-- have a live incoming indicator. All of this state expires in memory.
local idle, interval = 4, 2
local outgoing, incoming, timer = nil, {}, nil
local function clock()
    return GetTime and GetTime() or time()
end

local function allowed(t)
    return t and not t.room and t.tab and not t.request and not t.ignored and ns.store.threads[t.key] == t
        and not ns.store.options.streamer and not ns.Locked()
end

local function sharing(t)
    local ui = ns.ui
    local detached = ui:FocusedPopout()
    return ui.opts.shareTyping and allowed(t)
        and (ui.store.active == t and ui.input:HasFocus() and ui.input:IsVisible() or detached and detached.thread == t)
        and not ui.store:IsPrivate(t)
        and not t.draftPrivate and not (t.replyLine and t.replyLine.private)
        and not (t.split and t.split.private)
end

function ns.IsTyping(t)
    local session = incoming[t]
    return session and session.visibleUntil and clock() < session.visibleUntil
        and ns.store.options.showTyping and allowed(t) or false
end

-- Q asks whether this peer can display typing, A acknowledges the request.
-- S starts or refreshes an indicator and E ends it. Sequence numbers
-- count signals, never edits, and protect against reordered delivery.
local function signal(session, kind)
    session.seq = session.seq + 1
    return ns.SendPeerPacket(session.thread, "T1:"..kind..":"..session.id..":"..session.seq)
end

function ns.StopTyping(t)
    local session = outgoing
    if not session or (t and session.thread ~= t) then return end
    outgoing = nil
    -- Closing a tab or switching privacy on has already changed the UI.
    -- Retire a previously sent status on its original, verified route.
    local thread = session.thread
    if session.sent and ns.store.threads[thread.key] == thread and not thread.request and not thread.ignored then
        signal(session, "E")
    end
end

function ns.TypingMessage(t)
    local session = incoming[t]
    t.typingProbe = nil
    if not session then return end
    -- Chat and add-on messages can cross in flight. Ignore a late start,
    -- while allowing fresh activity if the next draft is already underway.
    session.seq = math.max(session.seq, 1)
    if session.visibleUntil then
        session.visibleUntil = nil
        ns.ui:RefreshTyping()
    end
end

function ns.ClearTyping(t)
    ns.StopTyping(t)
    ns.TypingMessage(t)
    incoming[t] = nil
end

local function refresh(session, now)
    if signal(session, "S") then
        session.sent, session.dirty = now, false
    else
        outgoing = nil
    end
end

function ns.CheckTyping()
    local now, updated = clock(), false
    local session = outgoing
    if session then
        if now - session.edited >= idle or not sharing(session.thread) then
            ns.StopTyping()
        elseif session.sent and session.dirty and now - session.sent >= interval then
            refresh(session, now)
        end
    end
    for t, state in pairs(incoming) do
        if now >= state.expires or not ns.store.options.showTyping or not allowed(t) then
            incoming[t] = nil
            updated = updated or state.visibleUntil ~= nil
        elseif state.visibleUntil and now >= state.visibleUntil then
            state.visibleUntil, updated = nil, true
        end
    end
    if updated then ns.ui:RefreshTyping() end
    if timer and not outgoing and not next(incoming) then timer:Hide() end
end

-- Run while needed, even when the messenger is minimized. A lost stop or
-- disconnect must not leave an indicator behind.
local function watch()
    if not timer then
        timer = CreateFrame("Frame")
        local elapsed = 0
        timer:SetScript("OnUpdate",function(_,dt)
            elapsed = elapsed + dt
            if elapsed < .1 then return end
            elapsed = 0
            ns.CheckTyping()
        end)
    end
    timer:Show()
end

function ns.TypingEdit(t)
    -- Do not contact a manually entered name before the first whisper.
    if not sharing(t) or #t.lines == 0 then ns.StopTyping() return end
    local now = clock()
    if outgoing and outgoing.thread ~= t then ns.StopTyping() end
    if outgoing then
        outgoing.edited, outgoing.dirty = now, true
        return
    end
    if t.typingProbe and now < t.typingProbe.retry then return end
    -- Avoid repeated probes when someone lacks support or has opted out.
    local id = math.random(100000,999999) .. math.random(100000,999999)
    t.typingProbe = {id=id, retry=now+30}
    if ns.SendPeerPacket(t, "T1:Q:"..id..":0") then
        outgoing = {thread=t, id=id, seq=0, edited=now}
        watch()
    end
end

function ns.ReceiveTyping(peer, data)
    local t = ns.store.threads[peer.key]
    if not allowed(t) or #data > 28 then return end
    local kind, id, seq = data:match("^T1:([QASE]):(%d+):(%d+)$")
    if not kind or #id ~= 12 or #seq > 8 then return end
    local now = clock()
    seq = tonumber(seq)
    if kind == "A" then
        if seq ~= 0 then return end
        -- A quick send can finish before its probe is answered.
        if t.typingProbe and t.typingProbe.id == id then t.typingProbe = nil end
        local session = outgoing
        if session and session.thread == t and session.id == id and not session.sent
            and now - session.edited < idle and sharing(t) then
            refresh(session, now)
        end
        return
    end
    if not ns.store.options.showTyping then return end
    local session = incoming[t]
    if kind == "Q" then
        if seq ~= 0 or session and session.id == id then return end
        if ns.SendPeerPacket(t, "T1:A:"..id..":0") then
            incoming[t] = {id=id, seq=0, expires=now+idle}
            if session and session.visibleUntil then ns.ui:RefreshTyping() end
            watch()
        end
    elseif session and session.id == id and now < session.expires and seq > session.seq then
        if kind == "E" then
            incoming[t] = nil
            if session.visibleUntil then ns.ui:RefreshTyping() end
        else
            -- Keep the sequence briefly after hiding so a dropped refresh
            -- doesn't suppress the rest of a long draft.
            local hidden = not session.visibleUntil
            session.seq, session.visibleUntil, session.expires = seq, now+idle, now+2*idle
            if hidden then ns.ui:RefreshTyping() end
        end
    end
end
