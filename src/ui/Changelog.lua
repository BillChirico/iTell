local _, ns = ...
local UI = ns.UI

local function lastSeen()
    local seen = iTellLastSeenVersion
    if type(seen) == "string" and seen:match("^%d+%.%d+%.%d+$") then return seen end
end

local function newer(version, seen)
    if seen == version then return false end
    local previous = seen:gmatch("%d+")
    for part in version:gmatch("%d+") do
        local a, b = tonumber(part), tonumber(previous())
        if a ~= b then return a > b end
    end
    return false
end

-- Keep the highest version shown on this account, even across rollbacks.
function UI:HasUnseenChangelog()
    local version = ns.changelog[1].version
    if iTellLastSeenVersion == version then return false end
    local seen = lastSeen()
    return not seen or newer(version, seen)
end

function UI:ChangelogButton(parent, x, y)
    local button = self:Button(parent, x, y, 106, 27, "What's New", function() self:ShowChangelog() end,
        "What's new in iTell")
    self:Style(button, "active", "ink")
    return button
end

local function rule(ui, parent, x, y, width, height)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 1, 1, 1)
    line:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    line:SetSize(width, height)
    ui:Color(line, "edge")
    return line
end

local function scrollbar(ui, window)
    local scroll = window.scroll
    local bar = ui:Frame(window, 500, 100, 16, 80, "Slider")
    bar:SetOrientation("VERTICAL")
    bar:EnableMouse(true)
    bar.track = rule(ui, bar, 7, 0, 2, 80)
    bar.track:SetDrawLayer("BACKGROUND")
    local thumb = bar:CreateTexture(nil, "ARTWORK")
    thumb:SetColorTexture(1, 1, 1, 1)
    thumb:SetSize(4, 24)
    ui:Color(thumb, "soft")
    bar:SetThumbTexture(thumb)
    bar:SetScript("OnEnter", function() ui:Color(thumb, "ink") end)
    bar:SetScript("OnLeave", function() ui:Color(thumb, "soft") end)
    bar:SetScript("OnValueChanged", function(_, value) scroll:SetVerticalScroll(value) end)
    local function wheel(_, delta)
        bar:SetValue(scroll:GetVerticalScroll() - delta * 44)
    end
    bar:EnableMouseWheel(true)
    bar:SetScript("OnMouseWheel", wheel)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", wheel)
    window.bar, window.thumb = bar, thumb
end

local function navigation(ui, footer, x, label, arrow, delta)
    local button = ui:Button(footer, x, 0, 100, 34, label, function()
        ui:RenderChangelog(ui.changelog.index + delta)
    end)
    ui:Icon(button, delta > 0 and 10 or 76, 10, 14, arrow, "soft")
    button.caption:ClearAllPoints()
    button.caption:SetPoint("CENTER", button, "CENTER", delta > 0 and 8 or -8, 0)
    button.caption:SetWidth(68)
    return button
end

local function build(ui)
    local window = CreateFrame("Frame", "iTellChangelogWindow", UIParent)
    window:Hide()
    window:SetSize(520, 260)
    -- Let longer notes grow upward without moving the navigation buttons.
    window:SetPoint("BOTTOM", UIParent, "CENTER", 0, -150)
    window:SetFrameStrata("FULLSCREEN_DIALOG")
    window:SetToplevel(true)
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", function()
        if not ui.opts.lock then window:StartMoving() end
    end)
    window:SetScript("OnDragStop", function() window:StopMovingOrSizing() end)
    table.insert(UISpecialFrames, window:GetName())

    -- Capture the gap before showing the window advances the account marker.
    -- Page one keeps this group for the session. Later pages each show one older release.
    window.firstPageCount = 1
    local seen = lastSeen()
    if seen and newer(ns.changelog[1].version, seen) then
        window.since = seen
        for i = 2, #ns.changelog do
            if not newer(ns.changelog[i].version, seen) then break end
            window.firstPageCount = i
        end
    end

    window.border = ui:Round(window, -1, -1, 522, 262, 21, "edge")
    window.base = ui:Round(window, 0, 0, 520, 260, 20, "base", "BORDER")
    ui:Icon(window, 22, 16, 50, "Logo", "white")
    ui:Text(window, 86, 14, 348, 28, "What's new in iTell", 20, "text", "LEFT", true)
    window.summary = ui:Text(window, 86, 43, 358, 20, "", 13, "ink")
    local function close() window:Hide() end
    window.close = ui:Button(window, 462, 21, 40, 40, "", close, "Close", "Close")
    rule(ui, window, 24, 82, 472, 1)

    window.rows, window.sections = {}, {}
    window.scroll = ui:Frame(window, 24, 100, 472, 80, "ScrollFrame")
    window.content = CreateFrame("Frame", nil, window.scroll)
    window.content:SetSize(472, 80)
    window.scroll:SetScrollChild(window.content)
    window.rail = rule(ui, window.content, 9, 12, 2, 1)
    scrollbar(ui, window)

    local footer = CreateFrame("Frame", nil, window)
    footer:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 24, 20)
    footer:SetSize(472, 34)
    rule(ui, footer, 0, -16, 472, 1)
    window.older = navigation(ui, footer, 0, "Older", "Left", 1)
    window.newer = navigation(ui, footer, 108, "Newer", "Right", -1)
    window.done = ui:Button(footer, 368, 0, 104, 34, "Done", close)
    ui:Style(window.done, "accent", "white")
    return window
end

local function heading(ui, window, slot, release, y)
    local section = window.sections[slot]
    if not section then
        section = CreateFrame("Frame", nil, window.content)
        window.sections[slot] = section
        section:SetSize(472, 24)
        section.version = ui:Text(section, 32, 0, 200, 24, "", 16, "text", "LEFT", true)
        section.date = ui:Text(section, 334, 0, 138, 24, "", 13, "soft", "RIGHT")
        section.halo = ui:Icon(section, 0, 2, 20, "Round", "active")
        section.halo:SetDrawLayer("BACKGROUND")
        section.dot = ui:Icon(section, 5, 7, 10, "Round", "ink")
        if slot == 1 then
            section.latest = CreateFrame("Frame", nil, section)
            section.latest:SetSize(64, 20)
            ui:Round(section.latest, 0, 0, 64, 20, 9, "active")
            ui:Text(section.latest, 0, 0, 64, 20, "Latest", 11, "ink", "CENTER", true)
        end
    end
    section:ClearAllPoints()
    section:SetPoint("TOPLEFT", window.content, "TOPLEFT", 0, -y)
    section.version:SetText("v" .. release.version)
    section.date:SetText(release.date)
    local latest = release == ns.changelog[1]
    section.halo:SetShown(latest)
    ui:Color(section.dot, latest and "ink" or "soft")
    if section.latest then
        section.latest:ClearAllPoints()
        section.latest:SetPoint("LEFT", section, "LEFT", 42 + math.ceil(section.version:GetStringWidth()), 0)
        section.latest:SetShown(latest)
    end
    section:Show()
end

local function note(ui, window, slot, change, multiple, y)
    -- Leave a little space for glyphs that overhang the last character.
    local width = window.content:GetWidth() - 32 - 8
    local row = window.rows[slot]
    if not row then
        row = CreateFrame("Frame", nil, window.content)
        window.rows[slot] = row
        row.bullet = ui:Icon(row, 0, 7, 5, "Round", "ink")
        row.text = ui:Text(row, 0, 0, width, 0, "", 14)
        row.text:SetJustifyV("TOP")
        row.text:SetWordWrap(true)
        row.text:SetNonSpaceWrap(true)
        row.text:SetSpacing(3)
    end
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", window.content, "TOPLEFT", 32, -y)
    row.bullet:SetShown(multiple)
    local indent = multiple and 15 or 0
    row.text:ClearAllPoints()
    row.text:SetPoint("TOPLEFT", row, "TOPLEFT", indent, 0)
    row.text:SetSize(width-indent, 0)
    row.text:SetText((ns.L(change):gsub("|", "||")))
    local height = math.ceil(row.text:GetStringHeight()) + 2
    row.text:SetHeight(height)
    row:SetSize(width, height)
    row:Show()
    return height
end

function UI:RenderChangelog(index)
    local window = self.changelog
    local offset = window:IsShown() and index == window.index and window.scroll:GetVerticalScroll() or 0
    window.index = index
    local last = window.firstPageCount + index - 1
    local first = index == 1 and 1 or last
    if index == 1 and window.since then
        window.summary:SetText(last == 1 and ns.L("1 update since v%s"):format(window.since)
            or ns.L("%d updates since v%s"):format(last, window.since))
    else
        local changes = #ns.changelog[first].changes
        window.summary:SetText(changes == 1 and ns.L("1 change in this release")
            or ns.L("%d changes in this release"):format(changes))
    end
    window.older:SetEnabled(last < #ns.changelog)
    window.newer:SetEnabled(index > 1)
    window.older:SetAlpha(window.older:IsEnabled() and 1 or .4)
    window.newer:SetAlpha(window.newer:IsEnabled() and 1 or .4)

    -- Measure each note at its display width, including after a font change.
    local used, y = 0, 0
    for i = first, last do
        local release = ns.changelog[i]
        if i > first then y = y + 22 end
        heading(self, window, i-first+1, release, y)
        if i == last and i > first then window.rail:SetHeight(y) end
        y = y + 32
        for j, change in ipairs(release.changes) do
            if j > 1 then y = y + 8 end
            used = used + 1
            y = y + note(self, window, used, change, #release.changes > 1, y)
        end
    end
    for i = used+1, #window.rows do window.rows[i]:Hide() end
    for i = last-first+2, #window.sections do window.sections[i]:Hide() end
    window.rail:SetShown(last > first)
    local height = math.max(58, math.min(340, y))
    local total = 100 + height + 88
    window:SetHeight(total)
    window.base:Fit(520, total)
    window.border:Fit(522, total+2)
    window.scroll:SetHeight(height)
    window.content:SetHeight(math.max(height, y))
    window.scroll:UpdateScrollChildRect()
    local limit = math.max(0, y - height)
    offset = math.min(offset, limit)
    window.bar:SetShown(limit > 0)
    window.bar:SetHeight(height)
    window.bar.track:SetHeight(height)
    window.thumb:SetHeight(math.max(24, height * height / window.content:GetHeight()))
    window.bar:SetMinMaxValues(0, limit)
    window.bar:SetValue(offset)
    window.scroll:SetVerticalScroll(offset)
end

-- Startup can close special windows before the player sees them. A child of
-- UIParent only receives OnUpdate while the interface is shown.
function UI:QueueChangelog()
    if self.changelogPending or not self:HasUnseenChangelog() then return end
    local wait = CreateFrame("Frame", nil, UIParent)
    self.changelogPending = wait
    local elapsed
    wait:SetScript("OnHide", function() elapsed = nil end)
    wait:SetScript("OnUpdate", function(frame, dt)
        if UIParent:GetAlpha() == 0 then elapsed = nil return end
        -- Ignore the first frame's delta, which can include loading time.
        elapsed = elapsed and elapsed + dt or 0
        if elapsed < 1 then return end
        elapsed = nil
        if InCombatLockdown() then
            frame:Hide() -- PLAYER_REGEN_ENABLED resumes the wait.
        else
            self:ShowChangelog()
        end
    end)
end

function UI:ShowChangelog()
    if not UIParent:IsVisible() or UIParent:GetAlpha() == 0 then return end
    self.changelog = self.changelog or build(self)
    self:RenderChangelog(1)
    self.changelog:Show()
    if not self.changelog:IsVisible() then return end
    if self.changelogPending then
        self.changelogPending:SetScript("OnUpdate", nil)
        self.changelogPending:SetScript("OnHide", nil)
        self.changelogPending = nil
    end
    if self:HasUnseenChangelog() then
        iTellLastSeenVersion = ns.changelog[1].version
        self.whatsNew:Hide()
    end
end
