local _, ns = ...
local UI = ns.UI

-- Session-only timers. Manual DND and quiet-hour preferences are per character.
local function automatic(opts)
    if opts.quietHours then
        local hour = tonumber(date("%H"))
        local a, b = opts.quietStart, opts.quietEnd
        if (a < b and hour >= a and hour < b) or (a >= b and (hour >= a or hour < b)) then
            return ns.L("Quiet hours")
        end
    end
    local kind
    if IsInInstance then
        local ok, _, instanceType = pcall(IsInInstance)
        if ok then kind = ns.Public(instanceType) end
    end
    if kind == "pvp" or kind == "arena" then
        if opts.dndBattleground then return ns.L("Battleground") end
    elseif kind == "party" then
        if opts.dndDungeon then return ns.L("Dungeon") end
    elseif opts.dndRaid and (kind == "raid" or ns.Read(IsInRaid)) then
        return ns.L("Raid")
    end
end

local function countdown(seconds)
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

function UI:DndLabel()
    if self.opts.doNotDisturb then return ns.L("Do Not Disturb") end
    if self.dndUntil and self.dndUntil > time() then
        return ns.L("DND") .. " " .. countdown(self.dndUntil - time())
    end
    local mode = automatic(self.opts)
    return mode and ns.L("DND") .. " • " .. mode or nil
end

function UI:SetDnd(seconds)
    self.dndUntil = seconds > 0 and time()+seconds or nil
    self:SetOption(ns.fields.doNotDisturb, seconds == -1)
    self:CheckNotifications()
end

function UI:BypassDnd(t)
    return t.bypassDnd or (t.favorite and self.opts.priority)
end

function UI:ReminderLabel(t)
    local due = self.reminders[t.key]
    if due == 0 then return ns.L("After combat") end
    if due then return countdown(math.max(0, due-time())) end
end

function UI:Remind(t, seconds)
    if self.store.threads[t.key] ~= t or t.ignored or t.request then return end
    t.followRevision=(t.followRevision or 0)+1
    t.due,self.autoReminders[t.key]=nil,nil
    self.reminders[t.key] = seconds == 0 and 0 or time() + seconds
    self:RefreshFollowups()
end

function UI:CancelReminder(t)
    self.reminders[t.key] = nil
    t.due, self.autoReminders[t.key] = nil,nil
end

function UI:CheckNotifications(combatEnded)
    local now = time()
    if self.dndUntil and (self.dndUntil <= now or self.opts.doNotDisturb) then self.dndUntil = nil end
    local label = self:DndLabel()
    if self.dndText then self.dndText:SetText(label or "") end
    if label and not self.inDnd then self:DismissAlerts() end
    self.inDnd = label ~= nil
    if not label and next(self.missed) and not InCombatLockdown() then
        local count = self:MissedCount(self.missed)
        self.missed = {}
        if count > 0 then self:ShowToast(nil, ns.L("Unread during DND • %d"):format(count)) end
    end
    if combatEnded then self:CombatSummary() end
    local count, last=0
    local combat = InCombatLockdown()
    for _,queue in ipairs({self.reminders,self.autoReminders}) do
        for key,due in pairs(queue) do
            local t=self.store.threads[key]
            local auto=queue==self.autoReminders
            if not t or t.ignored or t.request or auto and (self.opts.replyReminder==0 or not self:NeedsReply(t)) then
                queue[key]=nil
            else
                if due==0 and combatEnded then due=now queue[key]=now end
                if due>0 and due<=now and not combat and (not label or self:BypassDnd(t)) then
                    queue[key]=nil
                    if not auto or not (t.notify=="silent" or self.store:IsMuted(t) or self:FolderMuted(t)) then
                        t.due=now
                        count,last=count+1,t
                    end
                end
            end
        end
    end
    if count>0 then
        ns.stats.reminders=ns.stats.reminders+count
        if count==1 then self:ShowToast(last, ns.L("Reminder"), false, "reminder")
        else self:ShowToast(nil, ns.L("%d reminders due"):format(count), false, "reminders") end
    end
    if count>0 then self:RefreshSidebar() end
    self:CheckGroupInvitations()
    self:RefreshFollowups()
end

function UI:FavoriteOnline(t)
    if self.opts.favoriteOnline and t.favorite and not t.ignored and t.notify ~= "silent"
        and not self.store:IsMuted(t) and not self:FolderMuted(t) and not InCombatLockdown() and (not self:DndLabel() or self:BypassDnd(t)) then
        self:ShowToast(t, ns.L("Favorite online"), false, "online")
    end
end

function UI:TestNotification()
    self:ShowToast(nil, ns.L("Test notification"), false, "test")
    self:Sound()
end

-- Validate saved phrases once. Never search hidden item IDs, texture names or
-- other hyperlink payloads. User phrases are literal strings, not Lua patterns.
local function validColor(text)
    return type(text) == "string" and text:match("^%x%x%x%x%x%x$")
end

local function validPhrase(text)
    return type(text) == "string" and #text <= 64 and text:find("%S") and not text:find("[|%c]")
end

local function loadRules(db)
    local rules = {}
    for _, value in ipairs(type(db.keywords) == "table" and db.keywords or {}) do
        if type(value) == "table" and validPhrase(value.phrase) then
            rules[#rules+1] = {phrase=value.phrase, color=validColor(value.color) or "FFC359",
                sound=ns.Choice(ns.fields.sound, value.sound) and value.sound or nil, priority=value.priority == true}
            if #rules == 12 then break end
        end
    end
    db.keywords = rules
end

function UI:KeywordRule(text)
    local rules = self.store.db.keywords
    if not rules or #rules == 0 then return end
    local plain = ns.PlainText(text):lower()
    for _, rule in ipairs(rules) do
        if plain:find(rule.phrase:lower(), 1, true) then return rule end
    end
end

function UI:KeywordColor(text)
    local rule = self:KeywordRule(text)
    if rule then return rule.color, rule.phrase end
end

local function keywordMenu(ui, menu)
    local rules = ui.store.db.keywords
    local function edit(rule)
        ui:EditValue(ns.L("Keyword or phrase"), rule and rule.phrase, function(value)
            value = value:match("^%s*(.-)%s*$")
            if not validPhrase(value) then return ns.L("Use plain text up to 64 bytes.") end
            for _, entry in ipairs(rules) do
                if rule ~= entry and entry.phrase:lower() == value:lower() then return ns.L("Phrase already exists.") end
            end
            if rule then rule.phrase = value
            elseif #rules < 12 then rules[#rules+1] = {phrase=value, color="FFC359"} end
            ui:ReflowMessages()
        end)
    end
    if #rules < 12 then menu:CreateButton(ns.L("Add phrase"), function() edit() end) end
    for i, rule in ipairs(rules) do
        local group = menu:CreateButton("|cff" .. rule.color .. rule.phrase .. "|r")
        if group then
            group:CreateButton(ns.L("Edit phrase"), function() edit(rule) end)
            group:CreateButton(ns.L("Highlight color"), function()
                ui:EditValue(ns.L("Six-digit hex color"), rule.color, function(text)
                    local value = validColor((text:gsub("^#", "")))
                    if not value then return ns.L("Use six hex digits") end
                    rule.color = value:upper()
                    ui:ReflowMessages()
                end)
            end)
            local sounds = group:CreateButton(ns.L("Whisper sound"))
            if sounds then
                sounds:CreateButton(ns.L("Use default"), function() rule.sound = nil end)
                for index, key in ipairs(ns.fields.sound[3]) do
                    local label = ns.L(ns.fields.sound[4][index])
                    sounds:CreateButton((key == rule.sound and "✓ " or "") .. label, function()
                        rule.sound = key
                        ui:Sound(key)
                    end)
                end
            end
            group:CreateButton(ns.L(rule.priority and "Restore frequency limit" or "Bypass frequency limit"),
                function() rule.priority = not rule.priority end)
            group:CreateButton(ns.L("Remove phrase"), function()
                if rules[i] == rule then table.remove(rules, i) ui:ReflowMessages() end
            end)
        end
    end
end

function UI:AlertMenu(root)
    local menu = root:CreateButton(ns.L("Notification tools"))
    if not menu then return end
    menu:CreateButton(ns.L("Test notification"), function() self:TestNotification() end)
    menu:CreateButton(ns.L("Reset notification position"), function()
        self.store.db.toastPosition = nil
        self:ApplyAlerts()
        self:TestNotification()
    end)
    local dnd = menu:CreateButton(self:DndLabel() or ns.L("Do Not Disturb"))
    if dnd then
        dnd:CreateButton(ns.L("End manual DND"), function() self:SetDnd(0) end)
        for _, minutes in ipairs({15, 30, 60, 120}) do
            dnd:CreateButton(ns.L("%d minutes"):format(minutes), function() self:SetDnd(minutes * 60) end)
        end
        dnd:CreateButton(ns.L("Until turned off"), function() self:SetDnd(-1) end)
    end
    if not self.opts.streamer then
        local keywords = menu:CreateButton(ns.L("Keyword alerts"))
        if keywords then keywordMenu(self, keywords) end
    end
end

function UI:BuildNotificationTools()
    self.reminders, self.missed, self.autoReminders = {}, {}, {}
    loadRules(self.store.db)
    -- Check scheduled boundaries even while the main window is minimized.
    if C_Timer and C_Timer.NewTicker then
        self.alertTimer = C_Timer.NewTicker(1, function() self:CheckNotifications() end)
    else
        local elapsed = 0
        self.alertTimer = CreateFrame("Frame")
        self.alertTimer:SetScript("OnUpdate", function(_, dt)
            elapsed = elapsed + dt
            if elapsed >= 1 then elapsed = 0 self:CheckNotifications() end
        end)
    end
end

-- A toast reply has one fixed recipient. It never reuses, clears or sends
-- the normal composer's draft, even if another conversation becomes active.
function UI:CloseAlertReply()
    local box = self.alertReply
    box.thread = nil
    box.input:ClearFocus()
    box.input:SetText("")
    box.title:SetText("")
    box:Hide()
end

function UI:OpenAlertReply(t)
    local box = self.alertReply
    if not t or self.opts.streamer or t.ignored or self.store.threads[t.key] ~= t then return end
    if box.thread ~= t and box.input:GetText() ~= "" then
        box.info:SetText(ns.L("Finish or cancel this reply first."))
        box.input:SetFocus()
        return
    end
    box.thread = t
    box.title:SetText(self:GroupLabel(t, t.tag or t.name))
    box.input.prompt:SetText(ns.L(t.room and "Group message" or "Whisper"))
    box.info:SetText(ns.L("Quick reply"))
    box:Show()
    box.input:SetFocus()
end

function UI:BuildAlertReply()
    local box = self:Frame(UIParent, 0, 0, 358, 112)
    self.alertReply = box
    box:SetFrameStrata("FULLSCREEN_DIALOG")
    box:SetClampedToScreen(true)
    box:ClearAllPoints()
    box:SetPoint("CENTER", UIParent, "CENTER", 0, 140)
    self:Round(box, 0, 0, 358, 112, 14, "base")
    box.title = self:Text(box, 13, 5, 290, 27, "", 14, "ink", "LEFT", true)
    box.info = self:Text(box, 14, 78, 332, 27, "", 12, "soft")
    box.input = self:Edit(box, 10, 36, 264, 38, "Whisper", 1024, "message")
    box.input.changed = function(text)
        box.info:SetText(#text .. " / 255")
    end
    local function cancel() self:CloseAlertReply() end
    local function send()
        local t = box.thread
        if not t or self.store.threads[t.key] ~= t or t.ignored or self.opts.streamer then cancel() return end
        local ok, reason = self:SendDraft(t, box.input:GetText())
        if ok then cancel() else box.info:SetText(ns.L(reason)) end
    end
    box.input:SetScript("OnEscapePressed", cancel)
    box.input:SetScript("OnEnterPressed", function() if self.opts.enter then send() end end)
    box.cancel = self:Button(box, 313, 6, 34, 24, "×", cancel, "Cancel")
    box.send = self:Button(box, 281, 37, 66, 36, "Send", send)
    self:Style(box.send, "accent", "white")
    box:Hide()
end

function UI:BuildToast()
    local b = self:Button(UIParent, 0, 0, 300, 98, "", function(button)
        local t,kind = button.thread,button.kind
        -- A second alert can arrive while a quick reply is in progress.
        -- Expire just this toast, preserving the unsent reply.
        self:ExpireAlert(button)
        if kind=="reminders" then self:ShowFollowups()
        elseif kind=="groups" then self:GroupChats()
        elseif t and self.store.threads[t.key] == t then self:ShowThread(t, false, nil, nil, "unread")
        else self:ShowNotifications() end
    end)
    b:Hide()
    b:SetFrameStrata("DIALOG")
    b:SetMovable(true)
    b:SetClampedToScreen(true)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function()
        if self.opts.toastDrag and not self.opts.lock then
            b.dragging = true
            b:StartMoving()
        end
    end)
    b:SetScript("OnDragStop", function()
        if not b.dragging then return end
        b:StopMovingOrSizing()
        b.dragging = nil
        local point, _, relative, x, y = b:GetPoint()
        self.store.db.toastPosition = {corner=self.opts.toastCorner, point=point, relative=relative, x=x, y=y-b.offset}
        self:PlaceAlerts()
    end)
    b.heading = self:Text(b, 14, 6, 271, 22, "", 14, "ink", "LEFT", true)
    self:Font(b.heading, 14, true, "contact")
    b.detail = self:Text(b, 14, 29, 271, 21, "", 13, "text")
    b.reply = self:Button(b, 10, 59, 78, 28, "Reply", function()
        local t = b.thread
        self:OpenAlertReply(t)
        if self.alertReply.thread == t then self:ExpireAlert(b) end
    end)
    self:Style(b.reply, "accent", "white")
    b.mark = self:Button(b, 96, 59, 110, 28, "Mark read", function()
        local t = b.thread
        if not t then return end
        t.unread = 0
        self:UpdateTabs()
        if self.notifications:IsVisible() then self:RefreshNotifications() end
        if self.history:IsVisible() then self:Results() end
    end)
    b.mute = self:Button(b, 214, 59, 76, 28, "Mute", function()
        local t = b.thread
        if t and not self.store:IsMuted(t) then self:ToggleMute(t) end
        self:ExpireAlert(b)
        if self.notifications:IsVisible() then self:RefreshNotifications() end
    end)
    self:Style(b.mark, "active", "ink")
    self:Style(b.mute, "active", "ink")
    local function close() self:ExpireAlert(b) end
    b.close = self:Button(b, 266, 5, 24, 24, "", close, "Dismiss", "Close")
    b.dismiss = self:Button(b, 168, 59, 122, 28, "Dismiss", close)
    self:Style(b.dismiss, "active", "ink")
    b:SetScript("OnUpdate", function(_, dt)
        if b.dragging then return end
        b.age = b.age + dt
        local paused = self.opts.toastHover and b:IsMouseOver()
        if not paused then b.remaining = b.remaining - dt end
        if b.remaining <= 0 then
            self:ExpireAlert(b)
        else
            b:SetAlpha(self.opts.motion and math.min(1, b.age/.15, paused and 1 or b.remaining/.3) or 1)
        end
    end)
    return b
end
