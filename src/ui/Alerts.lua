local _, ns = ...
local UI = ns.UI

function UI:Sound(key)
    local sound = ns.sounds[key or self.opts.sound]
    if not sound or not PlaySound then return end
    local id = (SOUNDKIT and SOUNDKIT[sound.kit]) or sound.id
    pcall(PlaySound, id, "Master")
end

-- A hidden line never reaches WoW's own sound handler. Use the game
-- channel and cooldown for "Game sound only", once per filtered line.
function UI:WhisperCue()
    if not PlaySound or not SOUNDKIT or not SOUNDKIT.TELL_MESSAGE then return end
    local now = GetTime and GetTime() or time()
    if not self.nextCue or now > self.nextCue then pcall(PlaySound, SOUNDKIT.TELL_MESSAGE) end
    self.nextCue = now + (ChatFrameConstants and ChatFrameConstants.WhisperSoundAlertCooldown or 300)
end

-- Previews always use the latest incoming line, never an outgoing draft or echo.
local function latest(t)
    for i = #t.lines, 1, -1 do
        if not t.lines[i].out then return t.lines[i] end
    end
end

local function preview(ui, t)
    local line = latest(t)
    if not line or line.private or ui.store:IsPrivate(t) or t.hidePreviews or t.request
        or ui.opts.streamer or not ui.opts.toastPreview then return "" end
    return (line.author and line.author..": " or "") .. ns.PlainText(line.text)
end

local function dismiss(b)
    b:Hide()
    b.thread, b.members, b.count, b.combined, b.kind, b.summary = nil, nil, 0, nil, nil, nil
    b.heading:SetText("")
    b.detail:SetText("")
end

function UI:ExpireAlert(b)
    dismiss(b)
    self:PlaceAlerts()
end

local anchors = {TOP=true, TOPLEFT=true, TOPRIGHT=true, LEFT=true, RIGHT=true, CENTER=true,
    BOTTOM=true, BOTTOMLEFT=true, BOTTOMRIGHT=true}
local function origin(ui)
    local saved, corner = ui.store.db.toastPosition, ui.opts.toastCorner
    if type(saved) == "table" and saved.corner == corner and anchors[saved.point] and anchors[saved.relative]
        and type(saved.x) == "number" and math.abs(saved.x) < 1e6 and type(saved.y) == "number" and math.abs(saved.y) < 1e6 then
        return saved.point, saved.relative, saved.x, saved.y
    end
    local x = corner:find("LEFT") and 30 or corner:find("RIGHT") and -30 or 0
    return corner, corner, x, corner:find("TOP") and -74 or 120
end

function UI:PlaceAlerts()
    local point, relative, x, y = origin(self)
    local offset = relative:find("TOP") and -104 or 104
    local shown = 0
    for _, b in ipairs(self.toasts) do
        if not b.dragging then
            b.offset = shown * offset
            b:SetScale(self.opts.toastScale / 100)
            b:ClearAllPoints()
            b:SetPoint(point, UIParent, relative, x, y + b.offset)
        end
        if b:IsShown() then shown = shown + 1 end
    end
end

-- Reconcile unread state after a tab, launcher, or notification action. Keep
-- the existing timer running when a cooldown only suppresses the next sound.
local function refresh(ui, b)
    local title, detail, t = b.summary, "", b.thread
    if b.members then
        local count, senders = 0, 0
        for member, n in pairs(b.members) do
            if member.unread == 0 or ui.store.threads[member.key] ~= member or member.ignored
                or member.notify == "silent" or ui.store:IsMuted(member) or ui:FolderMuted(member) then
                b.members[member] = nil
            else
                t = member
                senders, count = senders + 1, count + math.min(member.unread, n)
            end
        end
        if count == 0 then dismiss(b) return end
        if senders > 1 then t = nil end
        b.thread, b.count, b.combined = t, count, senders > 1
        title = t and (ui.opts.streamer and ns.L("New whisper") or ui:Label(t)) or ns.L("New whispers")
        if count > 1 then title = title .. "  (" .. count .. ")" end
        if t then detail = preview(ui, t) end
    elseif t and not ui.opts.streamer then
        detail = ui:Label(t)
    end
    local online = b.kind == "online"
    b.close:SetShown(online)
    b.heading:SetWidth(online and 246 or 271)
    b.heading:SetText(title)
    b.detail:SetText(detail ~= "" and detail or ns.L(t and "Open conversation" or
        b.kind=="reminders" and "Review follow-ups" or b.kind=="groups" and "Review invitations" or "Open notifications"))
    b.reply:SetShown(t ~= nil and not ui.opts.streamer)
    b.mark:SetShown(t ~= nil and b.members ~= nil)
    b.mute:SetShown(t ~= nil)
    b.dismiss:SetShown(not t)
end

function UI:UpdateAlertCounts()
    if not self.toasts then return end
    local changed = false
    for _, b in ipairs(self.toasts) do
        if b:IsShown() and b.members then
            refresh(self, b)
            if not b:IsShown() then changed = true end
        end
    end
    if changed then self:PlaceAlerts() end
end

function UI:DismissAlerts(t, keepReply)
    if not self.toasts then return end
    for _, b in ipairs(self.toasts) do
        if not t or b.thread == t then dismiss(b)
        elseif b.members and b.members[t] then
            b.members[t] = nil
            refresh(self, b)
        end
    end
    self:PlaceAlerts()
    if t then
        self.deferred[t.key], self.missed[t.key] = nil, nil
        if not keepReply and self.alertReply.thread == t then self:CloseAlertReply() end
        for _, row in ipairs(self.notices) do
            if row.thread == t then
                row.thread = nil
                row:Hide()
                row.action:Hide()
                row.detail:SetText("")
                row.caption:SetText("")
            end
        end
    end
end

function UI:ApplyAlerts()
    if not self.toasts then return end
    self:ClearLauncherHint()
    self:DismissAlerts()
    if self.opts.streamer then self:CloseAlertReply() end
    self:CheckNotifications()
    if self.notifications:IsVisible() then self:RefreshNotifications() end
    if self.compose:IsVisible() then self:ContactResults() end
end

function UI:ShowToast(thread, summary, silent, kind)
    local limit = self.opts.toastStack
    local existing, empty, oldest
    for i = 1, limit do
        local b = self.toasts[i]
        if not b:IsShown() then
            empty = empty or b
        else
            if not summary and b.members and b.members[thread] then existing = b end
            if kind=="groups" and b.kind==kind then existing = b end
            if not oldest or b.serial < oldest.serial then oldest = b end
        end
    end
    if silent and not existing then return end
    -- Leave existing alerts in place. Pending invitations can wait for a slot.
    if kind=="groups" and not existing and not empty then return end
    local b = existing or empty or oldest
    if not existing and (summary or limit > 1 or not b.members) then dismiss(b) end
    if summary then
        b.thread, b.kind, b.summary = thread, kind or "summary", summary
    else
        b.members = b.members or {}
        b.members[thread] = (b.members[thread] or 0) + 1
    end
    if not silent then
        self.toastSerial = self.toastSerial + 1
        b.serial, b.remaining = self.toastSerial, self.opts.toastSeconds
        if not b:IsShown() then
            b.age = 0
            b:SetAlpha(self.opts.motion and .1 or 1)
        end
    end
    b:Show()
    refresh(self, b)
    self:PlaceAlerts()
    return true
end

function UI:MissedCount(map)
    local total = 0
    for key, count in pairs(map) do
        local t = self.store.threads[key]
        if t and not t.ignored and t.notify ~= "silent" and not self.store:IsMuted(t) and not self:FolderMuted(t) then
            total = total + math.min(count, t.unread)
        end
    end
    return total
end

function UI:CombatSummary()
    local total = self:MissedCount(self.deferred)
    self.deferred = {}
    if total > 0 and self.opts.combatAlerts == "summary" and not self:DndLabel() then
        self:ShowToast(nil, ns.L("Unread during combat • %d"):format(total))
    end
end

function UI:IsUnknown(t)
    return self.opts.strangers ~= "normal"
        and not (t.favorite or t.accepted or t.acceptedByUser or t.notify == "always" or self:Directory()[t.key])
end

function UI:Notify(t, first, reading)
    local opts, combat = self.opts, InCombatLockdown()
    local unknown = self:IsUnknown(t)
    t.request = unknown and opts.strangers == "requests" or nil
    if self.store:IsMuted(t) or self:FolderMuted(t) or unknown or t.notify == "silent"
        or (reading and not opts.alertActive and t.notify ~= "always") then return end
    if self:DndLabel() and not self:BypassDnd(t) then
        self.missed[t.key] = (self.missed[t.key] or 0) + 1
        return
    end
    if combat and opts.combatAlerts ~= "normal" then
        if opts.combatAlerts == "summary" then self.deferred[t.key] = (self.deferred[t.key] or 0)+1 end
        return
    end
    local rule = self:KeywordRule(t.lines[#t.lines].text)
    local priority = opts.priority and t.favorite or t.notify == "always" or rule and rule.priority
    local now = GetTime and GetTime() or time()
    local limited = not priority and ((opts.frequency == -1 and not first)
        or (opts.frequency > 0 and t.lastAlert and now - t.lastAlert < opts.frequency))
    local gameCue
    if not limited then
        ns.stats.alerts = ns.stats.alerts + 1
        t.lastAlert = now
        if not (combat and opts.quiet) then
            local key = rule and rule.sound or t.favorite and t.sound or opts.sound
            if key == "off" then gameCue = true else self:Sound(key) end
        end
        if opts.flash and FlashClientIcon then pcall(FlashClientIcon) end
    end
    if opts.toasts then
        if not (combat and opts.toastQuiet) then self:ShowToast(t, nil, limited) end
    elseif not limited and not self.frame:IsShown() and not self:PopoutActive() and not opts.streamer
        and (opts.popup == "always" or opts.popup == "safe" and not combat) then
        self:ShowThread(t)
        return true, gameCue
    end
    return nil, gameCue
end

function UI:AcceptRequest(t)
    t.accepted, t.acceptedByUser, t.request = true, true, nil
    self.store:Open(t)
    self.store.lastSender = t
    if self.notifications:IsVisible() then self:RefreshNotifications() end
    self:UpdateTabs()
end

local invitationRow = {}
function UI:RefreshNotifications(page)
    self.notifications.selectedRow = nil
    local query=self.noticeSearch:GetText():lower()
    local list = {}
    for _, t in pairs(self.store.threads) do
        if (t.unread > 0 or t.request) and self:Label(t):lower():find(query,1,true) then list[#list+1]=t end
    end
    table.sort(list, function(a,b) return a.serial > b.serial end)
    local invitations = self:GroupInvitationCount()
    if invitations>0 and query=="" then table.insert(list,1,invitationRow) end
    local last = math.max(0, math.ceil(#list/5)-1)
    self.noticePage = math.max(0, math.min(last, page or self.noticePage or 0))
    self.prevNotice:SetShown(self.noticePage > 0)
    self.nextNotice:SetShown(self.noticePage < last)
    self.noticeCount:SetText(#list == 0 and ns.L("All caught up") or
        ns.L("Page %d of %d"):format(self.noticePage+1, last+1))
    for i, row in ipairs(self.notices) do
        local t = list[self.noticePage*5+i]
        self:Style(row, "panel", "text")
        row.invitations = t==invitationRow
        row.thread = not row.invitations and t or nil
        row:SetShown(t ~= nil)
        row.action:SetShown(t ~= nil)
        if row.invitations then
            row.caption:SetText(ns.L("Group chats") .. "   (" .. invitations .. ")")
            row.detail:SetText(ns.L("Review invitations"))
            row.action.caption:SetText(ns.L("Review"))
        else
            row.caption:SetText(t and self:Label(t) .. "   (" .. t.unread .. ")" or "")
            row.detail:SetText(t and (t.request and ns.L("Message request") or preview(self, t)) or "")
            row.action.caption:SetText(ns.L(t and t.request and "Accept" or "Mark read"))
        end
    end
end

function UI:ShowNotifications()
    self:Panel(self.notifications)
    self.noticeSearch:SetText("")
    self:RefreshNotifications(0)
    self:CheckNotifications()
end

function UI:BuildAlerts()
    self.toasts, self.deferred, self.notices, self.toastSerial = {}, {}, {}, 0
    self:BuildNotificationTools()
    self:BuildAlertReply()
    for i = 1,4 do self.toasts[i] = self:BuildToast() end
    self.toast = self.toasts[1]
    local p = self:Frame(self.frame, 0, 44, 520, 354)
    self.notifications = p
    p:Hide()
    self:Text(p, 16, 6, 142, 34, "Notifications", 17, "text", "LEFT", true)
    self.dndText = self:Text(p, 162, 7, 145, 32, "", 12, "ink")
    self:Button(p, 312, 9, 47, 28, "...", function(button)
        MenuUtil.CreateContextMenu(button, function(_,root) self:AlertMenu(root) end)
    end, "Notification tools")
    self:Button(p, 365, 9, 139, 28, "Mark all read", function()
        for _, t in pairs(self.store.threads) do t.unread = 0 end
        self:RefreshNotifications(0)
        self:UpdateTabs()
    end)
    for i=1,5 do
        local y = 47+(i-1)*52
        -- Expiry can move an unrelated message request under a Review click.
        local function remember(button)
            button.pressed = button.thread or button.invitations
        end
        local function changed(button)
            local pressed = button.pressed
            button.pressed = nil
            return pressed and pressed ~= (button.thread or button.invitations)
        end
        local row = self:Button(p, 16, y, 386, 47, "", function(button)
            if changed(button) then return end
            if button.invitations then self:GroupChats()
            elseif button.thread then self:ShowThread(button.thread) end
        end)
        row.caption:ClearAllPoints()
        row.caption:SetPoint("TOPLEFT", row, "TOPLEFT", 12, -4)
        row.caption:SetSize(362, 20)
        row.caption:SetJustifyH("LEFT")
        self:Font(row.caption, 13, true, "contact")
        row.detail = self:Text(row, 12, 24, 362, 19, "", 12, "soft")
        row.action = self:Button(p, 410, y, 94, 47, "", function()
            if changed(row) then return end
            if row.invitations then self:GroupChats() return end
            local t = row.thread
            if not t then return end
            if t.request then self:AcceptRequest(t) else
                t.unread = 0
                self:UpdateTabs()
                self:RefreshNotifications()
            end
        end)
        row:SetScript("OnMouseDown",remember)
        row.action:SetScript("OnMouseDown",function() remember(row) end)
        self.notices[i] = row
    end
    self.noticeSearch=self:Edit(p,58,309,148,32,"Find contact",80)
    self.noticeSearch.changed=function() self:RefreshNotifications(0) end
    self.followButton = self:Button(p,211,309,123,32,"Follow-ups",function() self:ShowFollowups() end)
    self.noticeCount = self:Text(p, 338, 309, 128, 30, "", 12, "soft", "CENTER")
    local function turn(d) self:RefreshNotifications(self.noticePage+d) end
    self.prevNotice = self:Button(p, 16, 309, 34, 30, "", function() turn(-1) end, "Previous", "Left")
    self.nextNotice = self:Button(p, 470, 309, 34, 30, "", function() turn(1) end, "Next", "Right")
    p:SetScript("OnHide", function()
        for _, row in ipairs(self.notices) do
            row.thread, row.invitations, row.pressed = nil,nil,nil
            row.caption:SetText("")
            row.detail:SetText("")
        end
    end)
    self:ApplyAlerts()
end
