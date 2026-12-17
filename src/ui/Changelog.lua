local _, ns = ...
local UI = ns.UI

-- Keep the highest version shown on this account, even across rollbacks.
function UI:HasUnseenChangelog()
    local version = ns.changelog[1].version
    local seen = iTellLastSeenVersion
    if seen == version then return false end
    if type(seen) ~= "string" or not seen:match("^%d+%.%d+%.%d+$") then return true end
    local previous = seen:gmatch("%d+")
    for part in version:gmatch("%d+") do
        local a, b = tonumber(part), tonumber(previous())
        if a ~= b then return a > b end
    end
    return false
end

function UI:ChangelogButton(parent, x, y)
    local button = self:Button(parent, x, y, 106, 27, "What's New", function() self:ShowChangelog() end,
        "What's new in iTell")
    self:Style(button, "active", "ink")
    return button
end

local function scrollTo(window, offset)
    local scroll = window.scroll
    local limit = window.content:GetHeight() - scroll:GetHeight()
    offset = math.max(0, math.min(limit, offset))
    scroll:SetVerticalScroll(offset)
    window.thumb:SetShown(limit > 0)
    if limit > 0 then
        local height = scroll:GetHeight()
        local size = math.max(16, height * height / window.content:GetHeight())
        window.thumb:SetHeight(size)
        window.thumb:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 5, -offset * (height-size) / limit)
    end
end

local function build(ui)
    local window = CreateFrame("Frame", "iTellChangelogWindow", UIParent)
    window:Hide()
    window:SetSize(456, 240)
    -- Let longer notes grow upward without moving the navigation buttons.
    window:SetPoint("BOTTOM", UIParent, "CENTER", 0, -90)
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

    window.border = ui:Round(window, -1, -1, 458, 242, 18, "edge")
    window.base = ui:Round(window, 0, 0, 456, 240, 17, "base", "BORDER")
    ui:Icon(window, 20, 16, 44, "Logo", "white")
    ui:Text(window, 76, 13, 320, 27, "What's new in iTell", 18, "text", "LEFT", true)
    window.release = ui:Text(window, 76, 40, 320, 20, "", 13, "ink")
    local function close() window:Hide() end
    window.close = ui:Button(window, 404, 15, 36, 32, "", close, "Close", "Close")

    window.rows = {}
    window.scroll = ui:Frame(window, 22, 80, 412, 100, "ScrollFrame")
    window.content = CreateFrame("Frame", nil, window.scroll)
    window.content:SetSize(412, 100)
    window.scroll:SetScrollChild(window.content)
    window.scroll:EnableMouseWheel(true)
    window.scroll:SetScript("OnMouseWheel", function(scroll, delta)
        scrollTo(window, scroll:GetVerticalScroll() - delta * 44)
    end)
    window.thumb = window:CreateTexture(nil, "ARTWORK")
    window.thumb:SetColorTexture(1, 1, 1, 1)
    window.thumb:SetWidth(3)
    ui:Color(window.thumb, "soft")

    local footer = CreateFrame("Frame", nil, window)
    footer:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 20, 18)
    footer:SetSize(416, 32)
    window.older = ui:Button(footer, 0, 0, 82, 32, "Older", function() ui:RenderChangelog(window.index+1) end)
    window.newer = ui:Button(footer, 90, 0, 82, 32, "Newer", function() ui:RenderChangelog(window.index-1) end)
    ui:Text(footer, 176, 0, 142, 32, "/itell changelog", 12, "soft", "CENTER")
    window.done = ui:Button(footer, 322, 0, 94, 32, "Done", close)
    ui:Style(window.done, "accent", "white")
    return window
end

function UI:RenderChangelog(index)
    local window, release = self.changelog, ns.changelog[index]
    window.index = index
    window.release:SetText("v" .. release.version .. "   •   " .. release.date)
    window.older:SetEnabled(index < #ns.changelog)
    window.newer:SetEnabled(index > 1)
    window.older:SetAlpha(window.older:IsEnabled() and 1 or .4)
    window.newer:SetAlpha(window.newer:IsEnabled() and 1 or .4)

    -- Reuse rows across versions and measure again when the user changes fonts.
    local y = 0
    for i, change in ipairs(release.changes) do
        local row = window.rows[i]
        if not row then
            row = CreateFrame("Frame", nil, window.content)
            window.rows[i] = row
            self:Icon(row, 0, 6, 6, "Round", "ink")
            row.text = self:Text(row, 17, 0, 395, 0, "", 14)
            row.text:SetJustifyV("TOP")
            row.text:SetWordWrap(true)
            row.text:SetNonSpaceWrap(true)
            row.text:SetSpacing(2)
        end
        row:SetPoint("TOPLEFT", window.content, "TOPLEFT", 0, -y)
        row.text:SetHeight(0)
        row.text:SetText((ns.L(change):gsub("|", "||")))
        local height = math.ceil(row.text:GetStringHeight()) + 2
        row.text:SetHeight(height)
        row:SetSize(412, height)
        row:Show()
        y = y + height + 12
    end
    for i = #release.changes+1, #window.rows do window.rows[i]:Hide() end
    local height = math.max(48, math.min(240, y-12))
    window:SetHeight(150+height)
    window.base:Fit(456, 150+height)
    window.border:Fit(458, 152+height)
    window.scroll:SetHeight(height)
    window.content:SetHeight(math.max(height, y-12))
    window.scroll:UpdateScrollChildRect()
    scrollTo(window, 0)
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
