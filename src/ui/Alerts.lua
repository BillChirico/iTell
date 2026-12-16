local _, ns = ...
local UI = ns.UI

function UI:Sound(key)
    local sound = ns.sounds[key or self.opts.sound]
    if not sound or not PlaySound then return end
    local id = (SOUNDKIT and SOUNDKIT[sound.kit]) or sound.id
    pcall(PlaySound, id, "Master")
end

local function preview(ui, t)
    local line = t.lines[#t.lines]
    if not line or line.private or ui.store:IsPrivate(t) or t.hidePreviews or t.request
        or ui.opts.streamer or not ui.opts.toastPreview then return "" end
    return ns.PlainText(line.text)
end

function UI:DismissAlerts(t)
    if self.toast and (not t or self.toast.thread == t or self.toast.combined) then
        self.toast:Hide()
        self.toast.thread, self.toast.count, self.toast.combined = nil, 0, nil
        self.toast.heading:SetText("")
        self.toast.detail:SetText("")
    end
    if t then
        self.deferred[t.key] = nil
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
    if not self.toast then return end
    self:DismissAlerts()
    local corner = self.opts.toastCorner
    local x = corner:find("LEFT") and 30 or corner:find("RIGHT") and -30 or 0
    self.toast:ClearAllPoints()
    self.toast:SetPoint(corner, UIParent, corner, x, corner:find("TOP") and -74 or 120)
    self.toast:SetScale(self.opts.toastScale / 100)
    if self.notifications:IsVisible() then self:RefreshNotifications() end
    if self.compose:IsVisible() then self:ContactResults() end
end

function UI:ShowToast(thread, summary)
    local toast = self.toast
    local count = toast:IsShown() and thread and (toast.thread or toast.combined) and toast.count+1 or 1
    if count > 1 and thread ~= toast.thread then
        summary = ns.L("New whispers")
        thread = nil
    end
    toast.thread, toast.count, toast.combined = thread, count, count > 1 and not thread
    local title = summary or (self.opts.streamer and ns.L("New whisper") or self:Label(thread))
    if count > 1 then title = title .. "  (" .. count .. ")" end
    toast.heading:SetText(title)
    local text = thread and preview(self, thread) or ""
    toast.detail:SetText(text ~= "" and text or ns.L(thread and "Open conversation" or "Open notifications"))
    toast.remaining = self.opts.toastSeconds
    toast:Show()
end

function UI:CombatSummary()
    local total = 0
    for key, count in pairs(self.deferred) do
        local t = self.store.threads[key]
        if t and not self.store:IsMuted(t) then total = total + math.min(count, t.unread) end
    end
    self.deferred = {}
    if total > 0 and self.opts.combatAlerts == "summary" and not self.opts.doNotDisturb then
        self:ShowToast(nil, ns.L("Unread during combat • %d"):format(total))
    end
end

function UI:IsUnknown(t)
    return self.opts.strangers ~= "normal"
        and not (t.favorite or t.accepted or t.acceptedByUser or self:Directory()[t.key])
end

function UI:Notify(t, first, reading)
    local opts, combat = self.opts, InCombatLockdown()
    local priority = opts.priority and t.favorite
    local unknown = self:IsUnknown(t)
    t.request = unknown and opts.strangers == "requests" or nil
    if self.store:IsMuted(t) or unknown
        or (reading and not opts.alertActive) or (opts.doNotDisturb and not priority) then return end
    if combat and opts.combatAlerts ~= "normal" then
        if opts.combatAlerts == "summary" then self.deferred[t.key] = (self.deferred[t.key] or 0)+1 end
        return
    end
    local now = GetTime and GetTime() or time()
    if not priority and ((opts.frequency == -1 and not first)
        or (opts.frequency > 0 and t.lastAlert and now - t.lastAlert < opts.frequency)) then return end
    t.lastAlert = now
    if not (combat and opts.quiet) then self:Sound(t.favorite and t.sound) end
    if opts.flash and FlashClientIcon then pcall(FlashClientIcon) end
    if opts.toasts then
        if not (combat and opts.toastQuiet) then self:ShowToast(t) end
    elseif not self.frame:IsShown() and not opts.streamer
        and (opts.popup == "always" or opts.popup == "safe" and not combat) then
        self:ShowThread(t)
        return true
    end
end

function UI:AcceptRequest(t)
    t.accepted, t.acceptedByUser, t.request = true, true, nil
    self.store:Open(t)
    if self.notifications:IsVisible() then self:RefreshNotifications() end
    self:UpdateTabs()
end

function UI:RefreshNotifications(page)
    local list = {}
    for _, t in pairs(self.store.threads) do
        if t.unread > 0 or t.request then list[#list+1] = t end
    end
    table.sort(list, function(a,b) return a.serial > b.serial end)
    local last = math.max(0, math.ceil(#list/5)-1)
    self.noticePage = math.max(0, math.min(last, page or self.noticePage or 0))
    self.prevNotice:SetShown(self.noticePage > 0)
    self.nextNotice:SetShown(self.noticePage < last)
    self.noticeCount:SetText(#list == 0 and ns.L("No unread messages or requests") or
        ns.L("Page %d of %d"):format(self.noticePage+1, last+1))
    for i, row in ipairs(self.notices) do
        local t = list[self.noticePage*5+i]
        row.thread = t
        row:SetShown(t ~= nil)
        row.action:SetShown(t ~= nil)
        row.caption:SetText(t and self:Label(t) .. "   (" .. t.unread .. ")" or "")
        row.detail:SetText(t and (t.request and ns.L("Message request") or preview(self, t)) or "")
        row.action.caption:SetText(ns.L(t and t.request and "Accept" or "Mark read"))
    end
end

function UI:ShowNotifications()
    self:Panel(self.notifications)
    self:RefreshNotifications(0)
end

function UI:BuildAlerts()
    local toast = self:Button(UIParent, 0, 0, 300, 63, "", function(b)
        local t = b.thread
        self:DismissAlerts()
        if t and self.store.threads[t.key] == t then self:ShowThread(t) else self:ShowNotifications() end
    end)
    toast:SetFrameStrata("DIALOG")
    toast.heading = self:Text(toast, 14, 8, 271, 22, "", 14, "ink", "LEFT", true)
    toast.detail = self:Text(toast, 14, 32, 271, 21, "", 13, "text")
    toast:SetScript("OnUpdate", function(b, elapsed)
        b.remaining = b.remaining - elapsed
        if b.remaining <= 0 then self:DismissAlerts() end
    end)
    self.toast, self.deferred, self.notices = toast, {}, {}
    local p = self:Frame(self.frame, 0, 44, 520, 354)
    self.notifications = p
    p:Hide()
    self:Text(p, 16, 6, 275, 34, "Notifications", 17, "text", "LEFT", true)
    self:Button(p, 365, 9, 139, 28, "Mark all read", function()
        for _, t in pairs(self.store.threads) do t.unread = 0 end
        self:RefreshNotifications(0)
        self:UpdateTabs()
    end)
    for i=1,5 do
        local y = 47+(i-1)*52
        local row = self:Button(p, 16, y, 386, 47, "", function(button)
            if button.thread then self:ShowThread(button.thread) end
        end)
        row.caption:ClearAllPoints()
        row.caption:SetPoint("TOPLEFT", row, "TOPLEFT", 12, -4)
        row.caption:SetSize(362, 20)
        row.caption:SetJustifyH("LEFT")
        row.detail = self:Text(row, 12, 24, 362, 19, "", 12, "soft")
        row.action = self:Button(p, 410, y, 94, 47, "", function()
            local t = row.thread
            if not t then return end
            if t.request then self:AcceptRequest(t) else
                t.unread = 0
                self:UpdateTabs()
                self:RefreshNotifications()
            end
        end)
        self.notices[i] = row
    end
    self.noticeCount = self:Text(p, 100, 309, 320, 30, "", 12, "soft", "CENTER")
    local function turn(d) self:RefreshNotifications(self.noticePage+d) end
    self.prevNotice = self:Button(p, 16, 309, 34, 30, "", function() turn(-1) end, "Previous", "Left")
    self.nextNotice = self:Button(p, 470, 309, 34, 30, "", function() turn(1) end, "Next", "Right")
    p:SetScript("OnHide", function()
        for _, row in ipairs(self.notices) do
            row.thread = nil
            row.caption:SetText("")
            row.detail:SetText("")
        end
    end)
    self:ApplyAlerts()
end
