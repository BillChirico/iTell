local _, ns = ...
local UI = ns.UI
local WIDTH, HEIGHT = 488, 212

local function clickLink(_, link, text, button)
    if not ns.Locked() and SetItemRef then SetItemRef(link, text, button) end
end

local function bubble(ui)
    local row = ui:Frame(ui.content, 0, 0, 40, 30)
    row.fill = ui:Round(row, 0, 0, 40, 30, 13, "panel")
    row.body = ui:Text(row, 12, 6, 320, 18, "", "message", "white")
    row.body:SetWordWrap(true)
    row.body:SetNonSpaceWrap(true)
    row:SetHyperlinksEnabled(true)
    row:SetScript("OnHyperlinkClick", clickLink)
    row.stamp = ui:Text(row, 0, 0, 70, 20, "", 11, "soft")
    row.day = ui:Text(ui.content, 0, 0, WIDTH, 20, "", 11, "soft", "CENTER")
    return row
end

local function dayLabel(at)
    if date("%Y%m%d", at) == date("%Y%m%d") then return "Today" end
    return date("%b %d, %Y", at)
end

function UI:AtEnd()
    return not self.bottom or self.log:GetVerticalScroll() >= self.bottom-1
end

function UI:Scroll(to)
    self.log:SetVerticalScroll(math.max(0, math.min(self.bottom, to)))
    local atEnd = self:AtEnd()
    self.latest:SetShown(not atEnd)
    if atEnd and self.store.active and self.chat:IsVisible() then
        self.store.active.unread = 0
        self:UpdateTabs()
    end
end

local function layoutMessages(self, thread)
    local opts, y, lastDay = self.opts, 0
    for i, line in ipairs(thread.lines) do
        local row = self.bubbles[i] or bubble(self)
        self.bubbles[i] = row
        row:Show()
        local day = opts.dates and date("%Y%m%d", line.at)
        row.day:SetShown(day and day ~= lastDay)
        if day and day ~= lastDay then
            row.day:SetText(dayLabel(line.at))
            row.day:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -y)
            y = y + 24
            lastDay = day
        end

        local text = row.body
        text:SetText(line.text)
        text:SetHeight(0)
        local width = math.max(12, math.min(336, math.ceil(text:GetUnboundedStringWidth()) + 2))
        text:SetWidth(width)
        local height = math.max(17, math.ceil(text:GetStringHeight()) + 1)
        text:SetHeight(height)
        width, height = width+24, height+12
        row:SetSize(width, height)
        row.top = y
        row:SetPoint("TOPLEFT", self.content, "TOPLEFT", line.out and WIDTH-width or 0, -y)
        row.fill:Fit(width, height)
        self:Color(row.fill, line.out and "accent" or "panel")
        row.stamp:SetShown(opts.clock ~= "off")
        if opts.clock ~= "off" then
            row.stamp:SetText(date(opts.clock == "12h" and "%I:%M %p" or "%H:%M", line.at))
            row.stamp:SetJustifyH(line.out and "RIGHT" or "LEFT")
            row.stamp:SetPoint("TOPLEFT", row, "TOPLEFT", line.out and -79 or width+9, -(height-20)/2)
        end
        y = y + height + opts.spacing
    end
    for i = #thread.lines+1, #self.bubbles do
        self.bubbles[i]:Hide()
        self.bubbles[i].day:Hide()
    end
    self.empty:SetShown(#thread.lines == 0)
    self.bottom = math.max(0, y - opts.spacing - HEIGHT)
    self.content:SetHeight(HEIGHT + self.bottom)
    self.log:UpdateScrollChildRect()
end

function UI:RenderMessages(keepScroll)
    local thread = self.store.active
    if not thread then return end
    local offset = keepScroll and self.log:GetVerticalScroll()
    layoutMessages(self, thread)
    self:Scroll(offset or self.bottom)
end

-- Changing layout behind the game menu is not a request to read new messages.
function UI:ReflowMessages()
    local thread = self.store.active
    if not thread or not self.chat:IsVisible() then return end
    local distance = self.bottom - self.log:GetVerticalScroll()
    layoutMessages(self, thread)
    self.log:SetVerticalScroll(math.max(0, self.bottom - distance))
    self.latest:SetShown(thread.unread > 0 or not self:AtEnd())
end

function UI:BuildLog()
    local log = self:Frame(self.chat, 16, 79, WIDTH, HEIGHT, "ScrollFrame")
    self.log, self.bubbles = log, {}
    self.content = CreateFrame("Frame", nil, log)
    self.content:SetSize(WIDTH, HEIGHT)
    log:SetScrollChild(self.content)
    self.empty = self:Text(self.chat, 18, 158, 484, 36, "Write a whisper to start the conversation.", 14, "soft", "CENTER")
    log:EnableMouseWheel(true)
    log:SetScript("OnMouseWheel", function(_, delta)
        self:Scroll(log:GetVerticalScroll() - delta * 48)
    end)
end
