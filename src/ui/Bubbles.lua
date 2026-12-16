local _, ns = ...
local UI = ns.UI

local function bubble(ui)
    local row = ui:Frame(ui.content, 0, 0, 40, 30)
    row.fill = ui:Round(row, 0, 0, 40, 30, 13, "panel")
    row.body = ui:Text(row, 12, 6, 320, 18, "", "message", "incoming")
    row.body:SetWordWrap(true)
    row.body:SetNonSpaceWrap(true)
    row.stamp = ui:Text(row, 0, 0, 70, 20, "", 11, "soft")
    row.name = ui:Text(row, 0, 0, 300, 16, "", 11, "soft")
    row.day = ui:Text(ui.content, 0, 0, 488, 20, "", 11, "soft", "CENTER")
    ui:BindMessage(row)
    return row
end

local function dayLabel(opts, at)
    if opts.dayStyle == "friendly" then
        -- Compare calendar days at local noon so daylight saving changes
        -- don't make a late-night whisper appear a day early or late.
        local now = date("*t")
        now.hour, now.min, now.sec, now.isdst = 12, 0, 0, nil
        local today, day = time(now), date("%Y%m%d", at)
        for i = 0, 6 do
            if date("%Y%m%d", today - 86400*i) == day then
                if i == 0 then return ns.L("Today") end
                if i == 1 then return ns.L("Yesterday") end
                return date("%A", at)
            end
        end
    end
    return date("%b %d, %Y", at)
end

local function timestamp(opts, at)
    if opts.timeMode == "relative" then
        local age = time() - at
        if age < 60 then return ns.L("Now") end
        if age < 3600 then return ns.L("%dm ago"):format(math.floor(age/60)) end
        if age < 86400 then return ns.L("%dh ago"):format(math.floor(age/3600)) end
        return ns.L("%dd ago"):format(math.floor(age/86400))
    end
    return date(opts.clock == "12h" and "%I:%M %p" or "%H:%M", at)
end

function UI:AtEnd()
    return not self.bottom or self.log:GetVerticalScroll() >= self.bottom - 1
end

function UI:RefreshLatest()
    local thread = self.store.active
    if not thread or not self:Reveal(thread) then self.latest:Hide() return end
    self.latest:SetShown(not self:AtEnd() or thread.unread > 0)
    self.latest.caption:SetText(thread.unread > 0 and ns.L("%d new"):format(thread.unread) or ns.L("Latest"))
end

function UI:Scroll(to, preserveUnread)
    self.log:SetVerticalScroll(math.max(0, math.min(self.bottom, to)))
    local thread = self.store.active
    if thread and self:AtEnd() and not preserveUnread and self:Reveal(thread) and self.chat:IsVisible() and thread.unread > 0 then
        thread.unread = 0
        self:UpdateTabs()
    end
    self:RefreshLatest()
end

-- Anchor on the actual rendered line and its offset, even if Store:Add
-- has already rolled the first line out of the underlying history.
local function anchor(ui)
    if ui:AtEnd() then return end
    local scroll = ui.log:GetVerticalScroll()
    for i = 1, ui.lineCount do
        local row = ui.bubbles[i]
        if row.top + row:GetHeight() > scroll then
            return {line=row.line, offset=scroll - row.top, next=ui.bubbles[i+1] and ui.bubbles[i+1].line}
        end
    end
end

function UI:SaveScroll()
    if self.renderedThread and self:Reveal(self.renderedThread) then
        self.renderedThread.scroll = anchor(self)
    end
    -- Options and dimensions can change behind another panel.
    self.currentDay = nil
end

local function restore(ui, saved)
    if not saved then return ui.bottom end
    for i = 1, ui.lineCount do
        local row = ui.bubbles[i]
        if row.line == saved.line then return row.top + saved.offset end
        if row.line == saved.next then return row.top end
    end
    return 0
end

-- Keep the existing strips and corners when the radius changes.
local function backdrop(ui, row, out, w, h)
    local s = row.fill
    s.radius = ui.opts.bubbleRadius
    for _, part in ipairs(s.parts) do part:SetShown(not ui.opts.plainChat) end
    if not ui.opts.plainChat then
        s:Fit(w, h)
        ui:Color(s, ui:BubbleRole(out))
    end
end

local function portraitUnit(ui, thread)
    if thread.tag then return end
    local peer = ns.Character(ns.TargetName())
    if peer and peer.key == thread.key then return "target" end
    if ui.ContactUnit then return ui:ContactUnit(thread) end
end

local function portrait(row, unit, right, width)
    if not unit then
        if row.portrait then row.portrait:Hide() end
        return
    end
    if not row.portrait then
        row.portrait = row:CreateTexture(nil, "ARTWORK")
        row.portrait:SetSize(26, 26)
    end
    row.portrait:SetPoint("TOPLEFT", row, "TOPLEFT", right and width+5 or -31, 0)
    row.portrait:SetTexture(nil)
    local ok = pcall(SetPortraitTexture, row.portrait, unit)
    row.portrait:SetShown(ok)
end

local function displayText(ui, line)
    local text = line.text
    if line ~= ui.lineTools.hit or text:find("|", 1, true) then return text end
    -- Never insert color codes into links. The selection marker still
    -- highlights the entire row when the matching words are inside a link.
    local query = ui.lineTools.query:GetText()
    local a, b = text:lower():find(query:lower(), 1, true)
    if not a or query == "" then return text end
    local hex = line.out and not ui.opts.plainChat and "fff177" or ui:Hex("ink")
    return text:sub(1,a-1) .. "|cff" .. hex .. text:sub(a,b) .. "|r" .. text:sub(b+1)
end

local function measure(ui, row, line, maxWidth, prefix)
    local text = row.body
    local id = ui.opts.typeface .. ":" .. ui.opts.font .. ":" .. maxWidth .. ":" .. prefix
    local size = ui.lineSizes[line]
    if not size or size.id ~= id then
        text:SetText(prefix .. line.text)
        text:SetHeight(0)
        local w = math.max(12, math.min(maxWidth, math.ceil(text:GetUnboundedStringWidth()) + 2))
        text:SetWidth(w)
        size = {id=id, w=w, h=math.max(17, math.ceil(text:GetStringHeight()) + 1)}
        ui.lineSizes[line] = size
    end
    local body = prefix .. displayText(ui, line)
    if text:GetText() ~= body then text:SetText(body) end
    text:SetSize(size.w, size.h)
    return size.w, size.h
end

local function layoutRow(ui, thread, i, y, peerUnit)
    local opts, row = ui.opts, ui.bubbles[i] or bubble(ui)
    ui.bubbles[i] = row
    local line, prev = thread.lines[i], thread.lines[i-1]
    local span = ui.log:GetWidth()
    local day = date("%Y%m%d", line.at)
    local newDay = i == 1 or ui.bubbles[i-1].dayKey ~= day
    local divider = line == ui.firstUnread
    local joined = opts.grouped and not newDay and not divider and line.out == prev.out and line.at-prev.at < 300
    local plain, right = opts.plainChat, line.out and not opts.plainChat
    row.line, row.dayKey = line, day
    row:Show()
    if i > 1 then y = y + (joined and 1 or opts.spacing) end
    row.day:SetShown(opts.dates and newDay)
    if opts.dates and newDay then
        row.day:SetWidth(span)
        row.day:SetText(dayLabel(opts, line.at))
        y = y + 24
    end
    if divider then
        ui.unreadLine:Show()
        y = y + 24
    end
    local showName = opts.senderNames and not joined
    local name = line.out and ns.L("You") or ui:Label(thread)
    row.name:SetShown(showName)
    if showName then
        row.name:SetText(name)
        row.name:SetJustifyH(right and "RIGHT" or "LEFT")
        y = y + 17
    end
    local showPortrait = opts.portraits and not opts.streamer and SetPortraitTexture and not ns.Locked()
    local unit = showPortrait and (line.out and "player" or peerUnit)
    local inset = unit and 32 or 0
    local stamp = opts.clock ~= "off" and (opts.timeMode ~= "gap" or newDay or line.at-prev.at >= opts.timeGap*60)
    local maxWidth = span - inset - (stamp and 79 or 0)
    local xpad, ypad = plain and 1 or 12, plain and 1 or 6
    if not plain then maxWidth = math.min(maxWidth, math.floor(span*opts.bubbleWidth/100)) end
    local prefix = plain and not showName and not joined and name .. "  •  " or ""
    local w, h = measure(ui, row, line, maxWidth - 2*xpad, prefix)
    w, h = w + 2*xpad, math.max(unit and 26 or 0, h + 2*ypad)
    local x = right and span-w-inset or inset
    row.top, row.left = y, x
    row:SetSize(w, h)
    row:SetPoint("TOPLEFT", ui.content, "TOPLEFT", x, -y)
    local above = showName and 17 or 0
    if showName then row.name:SetPoint("TOPLEFT", row, "TOPLEFT", (right and span-300 or 0)-x, above) end
    if divider then
        above = above + 24
        ui.unreadLine:SetPoint("TOPLEFT", row, "TOPLEFT", -x, above)
    end
    if opts.dates and newDay then row.day:SetPoint("TOPLEFT", row, "TOPLEFT", -x, above+24) end
    row.body:SetPoint("TOPLEFT", row, "TOPLEFT", xpad, -ypad)
    ui:Color(row.body, plain and (line.out and "ink" or "text") or (line.out and "outgoing" or "incoming"))
    backdrop(ui, row, line.out, w, h)
    portrait(row, not joined and unit, right, w)
    row.stamp:SetShown(stamp and opts.timeMode ~= "hover")
    if stamp then
        row.stamp:SetText(timestamp(opts, line.at))
        row.stamp:SetJustifyH(right and "RIGHT" or "LEFT")
        row.stamp:SetPoint("TOPLEFT", row, "TOPLEFT", right and -79 or w+9, -(h-20)/2)
    end
    if ui.lineTools.hit == line or ui.lineTools.line == line then
        -- A texture on the scroll child would draw behind the row's fill.
        if not row.marker then
            row.marker = row:CreateTexture(nil, "OVERLAY")
            row.marker:SetColorTexture(1, 1, 1, 1)
            row.marker:SetWidth(3)
        end
        ui.selection = row.marker
        ui:Color(ui.selection, right and "white" or "ink")
        ui.selection:SetPoint("TOPLEFT", row, "TOPLEFT", right and w-6 or 3, -6)
        ui.selection:SetHeight(h-12)
        ui.selection:Show()
    end
    return y + h
end

local function firstUnread(thread)
    local remaining = thread.unread
    for i = #thread.lines, 1, -1 do
        local line = thread.lines[i]
        if not line.out then
            remaining = remaining - 1
            if remaining == 0 then return line end
        end
    end
end

local function layout(ui, thread, visible, append, roll)
    local count = visible and #thread.lines or 0
    local first, y = 1, 0
    local unit = visible and ui.opts.portraits and not ui.opts.streamer and portraitUnit(ui, thread)
    if append then
        first, y = count, ui.endY
    elseif roll then
        -- Recycle the oldest row. Only the first remaining row can gain
        -- a day header, a timestamp or the beginning of a sender group.
        local rows = ui.bubbles
        table.insert(rows, count, table.remove(rows, 1))
        local old = rows[1].top + rows[1]:GetHeight()
        local shift = layoutRow(ui, thread, 1, 0, unit) - old
        for i = 2, count-1 do
            local row = rows[i]
            row.top = row.top + shift
            row:SetPoint("TOPLEFT", ui.content, "TOPLEFT", row.left, -row.top)
        end
        first, y = count, ui.endY + shift
    else
        if ui.selection then ui.selection:Hide() end
        ui.unreadLine:Hide()
    end
    for i = first, count do y = layoutRow(ui, thread, i, y, unit) end
    for i = count+1, ui.lineCount do
        local row = ui.bubbles[i]
        row:Hide()
        row.day:Hide()
        row.line = nil
        row.body:SetText("")
        row.name:SetText("")
    end
    ui.empty:SetShown(count == 0 and visible)
    ui.lineCount, ui.endY = count, y
    ui.bottom = math.max(0, y - ui.log:GetHeight())
    ui.content:SetHeight(ui.log:GetHeight() + ui.bottom)
    ui.log:UpdateScrollChildRect()
end

-- Clear hidden text as well as visible controls on deletion.
function UI:ReleaseTranscript(thread)
    if self.renderedThread ~= thread then return end
    self:LineTool(nil, nil, nil, true)
    self.renderedThread, self.firstUnread = nil, nil
    layout(self, thread, false)
end

function UI:RenderMessages(keepScroll, match, forceLatest, query, reflow)
    local thread = self.store.active
    if not thread then return end
    local visible = self:Reveal(thread)
    local same = self.renderedThread == thread
    local saved = keepScroll and same and anchor(self) or thread.scroll
    local n = self.lineCount
    local oldDivider = self.firstUnread
    local today = date("%Y%m%d")
    local incremental = same and visible and not reflow and not match and not self.lineTools.mode
        and self.currentDay == today and n > 0
    self.currentDay = today
    local append = incremental and n + 1 == #thread.lines and self.bubbles[n].line == thread.lines[n]
    local roll = incremental and n == #thread.lines and n > 2
        and self.bubbles[2].line == thread.lines[1] and self.bubbles[n].line == thread.lines[n-1]
    if match and query and query ~= "" and visible then
        self:LineTool("find", nil, query, true)
    elseif self.lineTools.mode and (not same or not visible) then
        self:LineTool(nil, nil, nil, true)
    end
    if self.lineTools.mode == "find" then self:RefreshHits(thread, match) end
    self.firstUnread = nil
    if visible and thread.unread > 0 and (not same or keepScroll or match or forceLatest) then
        self.firstUnread = append and thread.unread > 1 and oldDivider or firstUnread(thread)
    end
    self.renderedThread, thread.scroll = thread, nil
    if oldDivider ~= self.firstUnread and (oldDivider or self.firstUnread ~= thread.lines[#thread.lines]) then
        roll, append = false, false
    end
    layout(self, thread, visible, append, roll)
    local row = match and self.bubbles[match]
    local to = forceLatest and self.bottom or (row and row.top-12) or restore(self, saved)
    self:Scroll(to, reflow or not visible)
end

-- Changing layout behind the game menu is not a request to read new messages.
function UI:ReflowMessages()
    if self.store.active and self.chat:IsVisible() then
        self:RenderMessages(true, nil, false, nil, true)
    end
end

function UI:FitTranscript()
    local w, h = self.logWidth, self.logHeight
    local inset = self.lineTools.mode and 38 or 0
    self.lineTools:SetPoint("TOPLEFT", self.chat, "TOPLEFT", (w+32-400)/2, -79)
    self.log:SetPoint("TOPLEFT", self.chat, "TOPLEFT", 16, -79-inset)
    self.log:SetSize(w, h-inset)
    self.content:SetWidth(w)
    self.empty:SetWidth(w)
    self.empty:SetPoint("TOPLEFT", self.chat, "TOPLEFT", 16, -61-(h+inset)/2)
    self.unreadLine:SetWidth(w)
end

function UI:LayoutLog(width, height)
    self.logWidth, self.logHeight = width-32, height-142
    self:FitTranscript()
    self:ReflowMessages()
end

function UI:BuildLog()
    local log = self:Frame(self.chat, 16, 79, 488, 212, "ScrollFrame")
    self.log, self.bubbles, self.lineCount = log, {}, 0
    self.lineSizes = setmetatable({}, {__mode="k"})
    self.content = CreateFrame("Frame", nil, log)
    self.content:SetSize(488, 212)
    log:SetScrollChild(self.content)
    self.empty = self:Text(self.chat, 16, 158, 488, 36, "Write a whisper to start the conversation.", 14, "soft", "CENTER")
    self.unreadLine = self:Text(self.content, 0, 0, 488, 22, "—  New messages  —", 12, "ink", "CENTER")
    self:BuildTranscriptTools()
    self:LayoutLog(520, 354)
    log:EnableMouseWheel(true)
    log:SetScript("OnMouseWheel", function(_, delta)
        self:Scroll(log:GetVerticalScroll() - delta * 48)
    end)
    local elapsed = 0
    log:SetScript("OnUpdate", function(_, dt)
        if self.opts.timeMode ~= "relative" or self.opts.clock == "off" then return end
        elapsed = elapsed + dt
        if elapsed < 30 then return end
        elapsed = 0
        for i = 1, self.lineCount do
            local row = self.bubbles[i]
            row.stamp:SetText(timestamp(self.opts, row.line.at))
        end
    end)
end
