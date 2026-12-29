local addon, ns = ...
local events = CreateFrame("Frame")
-- Aggregate counters only. No names, routes, message text or raw API errors.
local stats = {events=0, skipped=0, ignored=0, repeats=0, received=0, echoes=0,
    submitted=0, failed=0, delayed=0, filterErrors=0, alerts=0, reminders=0}
ns.stats = stats
local errors = {}
local function recordError(category)
    if #errors == 5 then table.remove(errors, 1) end
    errors[#errors+1] = date("%H:%M:%S") .. " " .. ns.L(category)
end
function ns.StatsText()
    local totals = ns.L("events %d • skipped %d • ignored %d • duplicates %d • incoming %d • echoes %d • submitted %d • failed %d • delayed %d • filter errors %d • alerts %d • reminders %d"):format(
        stats.events, stats.skipped, stats.ignored, stats.repeats, stats.received, stats.echoes,
        stats.submitted, stats.failed, stats.delayed, stats.filterErrors, stats.alerts, stats.reminders)
    local invites = ns.battleInvites
    local groups = ns.L("Battle.net invites • queued %d • seen %d • verified %d • stored %d • receipts sent %d • confirmed %d"):format(
        invites.queued, invites.seen, invites.verified, invites.stored, invites.receipts, invites.confirmed)
    return totals .. "\n" .. groups .. (#errors > 0 and "\n" .. table.concat(errors, " • ") or "")
end

-- Echo bookkeeping stays local to this login. Match exact text and identity
-- in submission order. Unknown delivery is never a reason to retry.
local pending, status, overflow = {}, {}, {}
local fingerprint = ns.Fingerprint
local function report(ui, key, item, state)
    item.state = state
    ui:SyncPopouts()
    ui:RefreshFollowups()
    if status[key] == item and ui.store.active and ui.store.active.key == key then
        ui:UpdateComposer()
    end
end

function ns.UI:Delivery(t)
    if t and t.room then return t.groupDelivery end
    local item = t and status[t.key]
    return item and item.state
end

-- Recovery uses the pending queue, even when a newer send already succeeded.
-- Dismissing an entry must not invalidate matching or privacy for a late echo.
local function delayed(item)
    return item.state=="No echo yet" and item.text and not item.dismissed
end

function ns.UI:Unconfirmed()
    local list={}
    for key,queue in pairs(pending) do
        local t=self.store.threads[key]
        for i,item in ipairs(queue) do
            if t and delayed(item) then
                list[#list+1]={thread=t,item=item,at=item.at,order=i}
            end
        end
    end
    table.sort(list,function(a,b)
        if a.at~=b.at then return a.at<b.at end
        if a.thread~=b.thread then return a.thread.key<b.thread.key end
        return a.order<b.order
    end)
    return list
end

local function recoverable(t, selected)
    local queue=pending[t.key] or {}
    for i=#queue,1,-1 do
        local item=queue[i]
        if (not selected or item==selected) and delayed(item) then return item end
    end
end

function ns.UI:DismissSend(t,item)
    if not recoverable(t,item) then return end
    item.dismissed=true
    if status[t.key]==item then status[t.key]=nil self:UpdateComposer() end
    self:RefreshFollowups()
end

function ns.UI:CanRecover(t, item)
    return self.store.threads[t.key]==t and self:Reveal(t) and not ns.Locked()
        and not self.store:HasDraft(t) and (self.store.active~=t or self.input:GetText()=="")
        and recoverable(t,item)~=nil
end

function ns.UI:RecoverSend(t, item)
    item = recoverable(t,item)
    if not item or not self:CanRecover(t,item) then return false end
    self:ShowThread(t, true)
    if not self:CanRecover(t,item) then return false end
    if not self:InsertDraft(item.text) then return false end
    if item.private then
        t.draftPrivate = true
        self:UpdateComposer()
    end
    return true
end

function ns.UI:SendDraft(t, text, private)
    local now = GetTime and GetTime() or time()
    if self.opts.duplicateGuard and t.lastSubmission and now-t.lastSubmission<2
        and t.lastFingerprint==fingerprint(text) then
        t.lastSubmission=nil
        return nil, "Duplicate whisper. Send again to confirm."
    end
    private = self.store:IsPrivate(t) or private
    if t.room then
        local sent, reason = ns.groupChats:Send(t, text, private)
        if sent then t.lastSubmission, t.lastFingerprint = now, fingerprint(text) end
        return sent, reason
    end
    local ok, reason = ns.Send(t, text)
    if not ok then
        stats.failed = stats.failed + 1
        recordError("Send failed")
        status[t.key] = {state="Send failed"}
        self:UpdateComposer()
        return nil, reason
    end
    t.lastSubmission, t.lastFingerprint = now, fingerprint(text)
    stats.submitted = stats.submitted + 1
    ns.StopTyping(t)
    local item = {text=text, private=private, at=time(), submittedThrough=self.store.serial,
        followRevision=t.followRevision}
    local queue = pending[t.key] or {}
    pending[t.key], status[t.key] = queue, item
    -- Bound unacknowledged sends even if the game never returns an event.
    -- After overflow, protect unmatched echoes for this peer until logout.
    if #queue == 64 then
        local stale = table.remove(queue, 1)
        overflow[t.key] = stale.discard and "discard" or overflow[t.key] or "private"
    end
    table.insert(queue, item)
    report(self, t.key, item, "Awaiting echo")
    if C_Timer and C_Timer.After then
        C_Timer.After(10, function()
            if item.text then
                stats.delayed = stats.delayed + 1
                recordError("No echo yet")
                report(self, t.key, item, "No echo yet")
            end
        end)
    end
    return true
end

local function clearPending(_, t)
    ns.ClearTyping(t)
    ns.ClearReactionOffers(t)
    status[t.key] = nil
    t.lastSubmission, t.lastFingerprint = nil,nil
    t.groupDelivery, t.latestSend, t.earlyVotes = nil,nil,nil
    t.flagged, t.dismissed = nil,nil
    if overflow[t.key] then overflow[t.key] = "discard" end
    for _, item in ipairs(pending[t.key] or {}) do
        if item.text then item.discard, item.text = fingerprint(item.text), nil end
    end
    ns.ui:ClearLauncherHint()
    ns.ui:DismissAlerts(t)
    ns.ui:CancelReminder(t)
    ns.ui:ReleaseTranscript(t)
end

local function matchEcho(ui, key, text)
    local queue, hash = pending[key]
    for i, item in ipairs(queue or {}) do
        if item.discard then hash = hash or fingerprint(text) end
        if item.text == text or item.discard and item.discard == hash then
            table.remove(queue, i)
            if #queue == 0 then pending[key] = nil end
            item.text = nil
            if not item.discard then
                local current = ui.store.threads[key]
                item.keepClosed = current and not current.tab
                report(ui, key, item, "Echo received")
            end
            return item
        end
    end
    if overflow[key] then
        return {discard=overflow[key] == "discard", private=true, keepClosed=true}
    end
end

local function received(peer, text, sent, senderGUID)
    local ui, store = ns.ui, ns.store
    local item = sent and matchEcho(ui, peer.key, text) or nil
    if item and item.discard then return false end
    local previous = store.threads[peer.key]
    if not sent and previous and previous.ignored then
        stats.ignored = stats.ignored + 1
        return false
    end
    local first = not previous or previous.unread == 0
    if peer.tag and previous and peer.tag ~= previous.tag then ui.contacts = nil end
    -- A new request belongs in Notifications until opened or accepted.
    if not sent and ui.opts.strangers=="requests" and ui:IsUnknown(previous or peer) then
        item = {keepClosed=true}
    end
    local thread = store:Add(peer, text, sent, item)
    if not sent then ns.TypingMessage(thread) end
    local reading = ui.chat:IsVisible() and store.active == thread
    local detached = (sent or not item) and ui:ReadingPopout(thread)
    if detached then thread.unread = 0 end
    local gameCue
    if sent then
        ui:FollowupMessage(thread, true, item)
        stats.echoes = stats.echoes + 1
        thread.request, thread.accepted = nil, true
        ns.ReactionLine(thread, thread.lines[#thread.lines])
        -- Follow sends from normal chat. A delayed iTell echo must leave the user's view alone.
        local follow = ui.opts.followChat or "always"
        if not item and not ui.opts.streamer and (follow == "always" or follow == "open" and ui.frame:IsShown()) then
            ui:ShowThread(thread, false, nil, nil, true)
            return true
        end
    else
        stats.received = stats.received + 1
        -- An incoming character whisper can identify a sender outside the roster.
        -- Keep only the public class token on the in-memory thread.
        if not thread.tag and not thread.whisperClass then thread.whisperClass = ns.PlayerClass(senderGUID) end
        local opened
        opened, gameCue = ui:Notify(thread, first, detached or reading and ui:AtEnd())
        local line = thread.lines[#thread.lines]
        if thread.request and not line.private then line.request, thread.retainedRequest = true, true end
        ns.ReactionLine(thread, line)
        if not thread.request then store.lastSender = thread end
        ui:FollowupMessage(thread, false)
        if opened then return true, gameCue end
    end
    if reading then
        ui:UpdateRecipient(thread)
        ui:RenderMessages(not ui:AtEnd())
    end
    if ui.history:IsVisible() then ui:Results() end
    if ui.notifications:IsVisible() then ui:RefreshNotifications() end
    ui:UpdateTabs()
    return not thread.request, gameCue
end

-- The native filter may run before or after our event frame, once per chat
-- window. Only intercept decoded lines which we can identify unambiguously.
local seen, recent, cursor = {}, {}, 1
local function capture(filter, event, ...)
    if not filter then stats.events = stats.events + 1 end
    local peer, text, sent, line = ns.Decode(event, ...)
    if not peer then
        if not filter then stats.skipped = stats.skipped + 1 end
        return false
    end
    local senderGUID = select(12, ...)
    if type(line) ~= "number" or line <= 0 or line % 1 ~= 0 then
        if not filter then received(peer, text, sent, senderGUID) end
        return false
    end
    local id = event .. ":" .. line .. ":" .. peer.key
    local item = seen[id]
    if not item then
        item = {}
        item.captured, item.gameCue = received(peer, text, sent, senderGUID)
        if recent[cursor] then seen[recent[cursor]] = nil end
        recent[cursor], seen[id] = id, item
        cursor = cursor % 256 + 1
    end
    if not filter then
        if item.event then stats.repeats = stats.repeats + 1 end
        item.event = true
    elseif item.captured and not sent and not item.filtered then
        -- Filtering skips WoW's normal reply-target update. Use the same
        -- public, unmodified target once even with multiple chat windows.
        item.filtered = true
        local _, sender = ...
        if type(sender) == "string" and sender ~= "" and ChatFrameUtil and ChatFrameUtil.SetLastTellTarget then
            pcall(ChatFrameUtil.SetLastTellTarget, sender, peer.tag and "BN_WHISPER" or "WHISPER")
        end
        if item.gameCue then ns.ui:WhisperCue() end
    end
    return item.captured
end

local function filterWhisper(_, event, ...)
    if not ns.ui or not ns.ui.opts.hideWhispers or ns.ui.opts.streamer then return false end
    local ok, captured = pcall(capture, true, event, ...)
    if not ok then
        stats.filterErrors = stats.filterErrors + 1
        recordError("Chat filter error")
    end
    return ok and captured or false
end

local function registerChat(frame)
    local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    for _, event in ipairs({"CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
            "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM"}) do
        frame:RegisterEvent(event)
        if add then pcall(add, event, filterWhisper) end
    end
end

local function toggle()
    if not ns.ui then return end
    if ns.ui.frame:IsShown() then ns.ui.frame:Hide() else ns.ui:Open() end
end

function ns.UI:UpdateMinimapIcon()
    local menu = AddonCompartmentFrame
    if not menu or not menu.RegisterAddon then return end
    if self.opts.showMinimapIcon then
        if self.minimapEntry then return end
        self.minimapEntry = {text=addon, icon=C_AddOns.GetAddOnMetadata(addon, "IconTexture"), func=toggle}
        menu:RegisterAddon(self.minimapEntry)
    elseif self.minimapEntry then
        -- Forever has no unregister method. Only remove the entry we registered.
        for i, entry in ipairs(menu.registeredAddons) do
            if entry == self.minimapEntry then
                table.remove(menu.registeredAddons, i)
                menu:UpdateDisplay()
                break
            end
        end
        self.minimapEntry = nil
    end
end

SLASH_ITELL1, SLASH_ITELL2 = "/itell", "/it"
SlashCmdList.ITELL = function(input)
    local command = input:match("^%s*(.-)%s*$")
    local ui = ns.ui
    if not ui then return end
    local key = command:lower()
    if key == "" then toggle()
    elseif key == "options" or key == "settings" then ui:ShowOptions()
    elseif key == "changelog" then ui:ShowChangelog()
    elseif key == "history" then ui:ShowHistory()
    elseif key == "groups" then ui:GroupChats()
    elseif key == "new" then ui:NewChat(true)
    elseif key == "reset" then
        ui:ResetAppearance()
        ui:Open()
    elseif not ns.Command(key, ui) then ui:Start(command) end
end

events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(frame, event, ...)
    if event == "ADDON_LOADED" then
        if ... == "Blizzard_Settings" and ns.ui then
            frame:UnregisterEvent(event)
            ns.ui:RegisterSettings()
            return
        end
        if ... ~= addon then return end
        iTellDB = type(iTellDB) == "table" and iTellDB or {}
        if ns.PrepareFonts then ns.PrepareFonts(iTellDB.options) end
        ns.store = ns.NewStore(iTellDB, iTellBattleGroups)
        iTellBattleGroups = ns.store.account
        ns.store.onClear = clearPending
        ns.store.onDeleteLine = function(_, t)
            ns.ui:ClearLauncherHint()
            ns.ui:DismissAlerts(t, true)
            if ns.store.active == t then ns.ui:UpdateComposer() end
            if not ns.ui.chat:IsVisible() then ns.ui:ReleaseTranscript(t) end
        end
        frame:RegisterEvent("PLAYER_LOGOUT")
        ns.ui = ns.CreateWindow(ns.store)
        if AddonCompartmentFrame then ns.ui:UpdateMinimapIcon() end
        frame:RegisterEvent("PLAYER_LOGIN")
        registerChat(frame)
        if ns.ui.channels then ns.ui.channels:Register(frame) end
        ns.RegisterPeerMessages(frame)
        frame:RegisterEvent("PLAYER_REGEN_ENABLED")
        frame:RegisterEvent("PLAYER_REGEN_DISABLED")
        frame:RegisterEvent("PLAYER_ENTERING_WORLD")
        frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
        for _, change in ipairs({"FRIENDLIST_UPDATE", "BN_FRIEND_INFO_CHANGED", "BN_FRIEND_LIST_SIZE_CHANGED",
                "BN_CONNECTED", "BN_DISCONNECTED", "BN_FRIEND_ACCOUNT_ONLINE", "BN_FRIEND_ACCOUNT_OFFLINE",
                "GROUP_ROSTER_UPDATE", "GUILD_ROSTER_UPDATE"}) do
            pcall(frame.RegisterEvent, frame, change)
        end
        if ns.ui:RegisterSettings() then frame:UnregisterEvent(event) end
    elseif ns.ui and ns.ui.channels and ns.ui.channels:OnEvent(ns.ui, event, ...) then
        return
    elseif event == "PLAYER_LOGIN" then
        frame:UnregisterEvent(event)
        if ns.RestoreFonts then ns.RestoreFonts(ns.ui) end
        ns.ui:UpdateMinimapIcon()
        ns.ui:RefreshContacts(event)
        ns.groupChats:Login()
    elseif event == "PLAYER_LOGOUT" then
        ns.StopTyping()
        ns.store:Save()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if ns.ui.changelogPending then ns.ui.changelogPending:Show() end
        ns.ui:CheckNotifications(true)
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        if event == "PLAYER_ENTERING_WORLD" then ns.ui:QueueChangelog() end
        ns.ui:CheckNotifications()
    elseif event == "PLAYER_REGEN_DISABLED" then
        ns.ui:ApplyAlerts()
    elseif event == "CHAT_MSG_ADDON" or event == "BN_CHAT_MSG_ADDON" then
        local peer, data, session = ns.PeerPacket(event, ...)
        if not peer then return end
        local kind = data:sub(1,3)
        if kind == "G1:" or kind == "B1:" then ns.groupChats:Receive(peer, data, session)
        elseif kind == "T1:" then ns.ReceiveTyping(peer, data)
        else ns.ReceiveReaction(peer, data) end
    elseif event:find("^CHAT_MSG_") then
        capture(false, event, ...)
    else
        if event == "GROUP_ROSTER_UPDATE" then ns.ui:CheckNotifications() end
        ns.ui:RefreshContacts(event)
        if event == "BN_CONNECTED" then ns.groupChats:Login(true) end
        local panel = ns.ui.groupPanel
        if event:sub(1,3)=="BN_" and panel:IsVisible() and panel.battle then
            ns.ui:RefreshGroupChats()
        end
    end
end)
