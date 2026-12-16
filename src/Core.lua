local addon, ns = ...
local events = CreateFrame("Frame")

-- Echo bookkeeping stays local to this login. Match exact text and identity
-- in submission order. Unknown delivery is never a reason to retry.
local pending, status, overflow = {}, {}, {}
-- A cleared conversation must not keep pending message text. A short
-- fingerprint suffices to suppress an eventual echo, never to route a send.
local function fingerprint(text)
    local a, b = 1, 7
    for i = 1, #text do
        a = (a * 131 + text:byte(i)) % 2147483647
        b = (b * 257 + text:byte(i)) % 2147483629
    end
    return #text .. "-" .. a .. "-" .. b
end
local function report(ui, key, item, state)
    item.state = state
    if status[key] == item and ui.store.active and ui.store.active.key == key then
        ui:UpdateComposer()
    end
end

function ns.UI:Delivery(t)
    local item = t and status[t.key]
    return item and ns.L(item.state)
end

function ns.UI:SendDraft(t, text)
    local private = self.store:IsPrivate(t)
    local ok, reason = ns.Send(t, text)
    if not ok then
        status[t.key] = {state="Send failed"}
        self:UpdateComposer()
        return nil, reason
    end
    local item = {text=text, private=private, at=time()}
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
            if status[t.key] == item and item.text then report(self, t.key, item, "No echo yet") end
        end)
    end
    return true
end

local function clearPending(_, t)
    status[t.key] = nil
    if overflow[t.key] then overflow[t.key] = "discard" end
    for _, item in ipairs(pending[t.key] or {}) do
        if item.text then item.discard, item.text = fingerprint(item.text), nil end
    end
    ns.ui:DismissAlerts(t)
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

local function received(peer, text, sent)
    local ui, store = ns.ui, ns.store
    local item = sent and matchEcho(ui, peer.key, text) or nil
    if item and item.discard then return false end
    local previous = store.threads[peer.key]
    local first = not previous or previous.unread == 0
    if peer.tag and previous and peer.tag ~= previous.tag then ui.contacts = nil end
    -- A new request belongs in Notifications until opened or accepted.
    if not sent and ui.opts.strangers=="requests" and ui:IsUnknown(previous or peer) then
        item = {keepClosed=true}
    end
    local thread = store:Add(peer, text, sent, item)
    local reading = ui.chat:IsVisible() and store.active == thread
    if sent then
        thread.request, thread.accepted = nil, true
        -- Follow sends from normal chat. A delayed iTell echo must leave the user's view alone.
        if not item and not ui.opts.streamer then
            ui:ShowThread(thread, false, nil, nil, true)
            return true
        end
    else
        store.lastSender = thread
        local opened = ui:Notify(thread, first, reading and ui:AtEnd())
        local line = thread.lines[#thread.lines]
        if thread.request and not line.private then line.request = true end
        if opened then return true end
    end
    if reading then
        ui:UpdateRecipient(thread)
        ui:RenderMessages(not ui:AtEnd())
    end
    if ui.history:IsVisible() then ui:Results() end
    if ui.notifications:IsVisible() then ui:RefreshNotifications() end
    ui:UpdateTabs()
    return not thread.request
end

-- The native filter may run before or after our event frame, once per chat
-- window. Only intercept decoded lines which we can identify unambiguously.
local seen, recent, cursor = {}, {}, 1
local function capture(filter, event, ...)
    local peer, text, sent, line = ns.Decode(event, ...)
    if not peer then return false end
    if type(line) ~= "number" or line <= 0 or line % 1 ~= 0 then
        if not filter then received(peer, text, sent) end
        return false
    end
    local id = event .. ":" .. line .. ":" .. peer.key
    if seen[id] ~= nil then return seen[id] end
    local captured = received(peer, text, sent)
    if recent[cursor] then seen[recent[cursor]] = nil end
    recent[cursor], seen[id] = id, captured
    cursor = cursor % 256 + 1
    return captured
end

local function filterWhisper(_, event, ...)
    if not ns.ui or not ns.ui.opts.hideWhispers or ns.ui.opts.streamer then return false end
    local ok, captured = pcall(capture, true, event, ...)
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
    elseif key == "history" then ui:ShowHistory()
    elseif key == "new" then ui:NewChat(true)
    elseif key == "reset" then
        ui:ResetAppearance()
        ui:Open()
    elseif not ns.Command(key, ui) then ui:Start(command) end
end

local pendingFont
local function restoreFont()
    local field = ns.fields.typeface
    if ns.ui.opts.typeface == field.default then
        ns.RefreshFonts()
        if ns.Choice(field, pendingFont) then ns.ui:SetOption(field, pendingFont) end
    end
    pendingFont = nil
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
        local saved = type(iTellDB.options) == "table" and iTellDB.options.typeface
        if type(saved) == "string" and saved:match("^file:") then
            ns.RefreshFonts()
            -- A font pack may load after iTell. Retry at login if validation
            -- would otherwise drop the saved file before its registration.
            if not ns.Choice(ns.fields.typeface, saved) then pendingFont = saved end
        end
        ns.store = ns.NewStore(iTellDB)
        ns.store.onClear = clearPending
        ns.store.onDeleteLine = function(_, t)
            ns.ui:DismissAlerts(t)
            if not ns.ui.chat:IsVisible() then ns.ui:ReleaseTranscript(t) end
        end
        frame:RegisterEvent("PLAYER_LOGOUT")
        ns.ui = ns.CreateWindow(ns.store)
        if AddonCompartmentFrame then ns.ui:UpdateMinimapIcon() end
        frame:RegisterEvent("PLAYER_LOGIN")
        registerChat(frame)
        frame:RegisterEvent("PLAYER_REGEN_ENABLED")
        frame:RegisterEvent("PLAYER_REGEN_DISABLED")
        for _, change in ipairs({"FRIENDLIST_UPDATE", "BN_FRIEND_INFO_CHANGED", "BN_FRIEND_LIST_SIZE_CHANGED",
                "BN_CONNECTED", "BN_DISCONNECTED", "BN_FRIEND_ACCOUNT_ONLINE", "BN_FRIEND_ACCOUNT_OFFLINE",
                "GROUP_ROSTER_UPDATE", "GUILD_ROSTER_UPDATE"}) do
            pcall(frame.RegisterEvent, frame, change)
        end
        if ns.ui:RegisterSettings() then frame:UnregisterEvent(event) end
    elseif event == "PLAYER_LOGIN" then
        frame:UnregisterEvent(event)
        -- Let the other add-ons finish their own PLAYER_LOGIN handlers first.
        if pendingFont then
            if C_Timer and C_Timer.After then C_Timer.After(0, restoreFont) else restoreFont() end
        end
        ns.ui:UpdateMinimapIcon()
        ns.ui:RefreshContacts()
    elseif event == "PLAYER_LOGOUT" then
        ns.store:Save()
    elseif event == "PLAYER_REGEN_ENABLED" then
        ns.ui:CombatSummary()
    elseif event == "PLAYER_REGEN_DISABLED" then
        ns.ui:ApplyAlerts()
    elseif event:find("^CHAT_MSG_") then
        capture(false, event, ...)
    else
        ns.ui:RefreshContacts()
    end
end)
