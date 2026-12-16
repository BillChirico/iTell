local _, ns = ...
local UI = ns.UI

function UI:ApplyLook()
    self.frame:SetScale(self.opts.scale / 100)
    self.retryFont = false
    for object, role in pairs(self.colors) do
        self:Color(object, role)
        if object.iTellSize then self:Font(object, object.iTellSize, object.iTellEmphasis) end
    end
    self:Badges()
end

function UI:NewChat(focus, reason)
    self:Panel(self.compose)
    self.invalid:SetText(reason or "")
    if focus then self.nameBox:SetFocus() end
end

function UI:Start(name)
    local peer, why = ns.Character(name)
    if not peer then self:NewChat(true, why) return end
    self.nameBox:SetText("")
    self:ShowThread(self.store:Open(peer), true)
end

function UI:BuildCompose()
    local p = self.compose
    self:Icon(p, 236, 32, 48, "Chat", "accent")
    self:Text(p, 20, 88, 480, 28, "New whisper", 20, "text", "CENTER")
    self:Text(p, 20, 119, 480, 24, "Enter the character’s full name, including their surname.", 13, "soft", "CENTER")
    self.nameBox = self:Edit(p, 63, 162, 284, 38, "First Surname", 100)
    local function start() self:Start(self.nameBox:GetText()) end
    self.nameBox:SetScript("OnEnterPressed", start)
    self.invalid = self:Text(p, 36, 205, 448, 24, "", 13, "red", "CENTER")
    local open = self:Button(p, 356, 162, 100, 38, "Open chat", start)
    self:Style(open, "accent", "white")
    self.target = self:Button(p, 84, 254, 152, 32, "Use current target", function()
        local name = ns.TargetName()
        if name then self:Start(name) else self.invalid:SetText("Select a player with an available name.") end
    end)
    local history = self:Button(p, 246, 254, 190, 32, "Find a conversation", function() self:ShowHistory() end)
    self:Style(history, "active", "ink")
end

function UI:ShowHistory()
    self:Panel(self.history)
    self.search:SetText("")
    self:Results(0)
    self.search:SetFocus()
end

local function preview(text)
    return (text:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        :gsub("|T.-|t", ""):gsub("|A.-|a", ""))
end

function UI:Results(page)
    self.confirm = nil
    local list, previews, matches = self.store:Find(self.search:GetText())
    local last = math.max(0, math.ceil(#list/5)-1)
    self.historyPage = math.max(0, math.min(last, page or self.historyPage))
    self.prevResults:SetShown(self.historyPage > 0)
    self.nextResults:SetShown(self.historyPage < last)
    self.summary:SetText(#list == 0 and "No conversations found" or
        ("Page %d of %d"):format(self.historyPage+1, last+1))
    for i, row in ipairs(self.rows) do
        local t = list[self.historyPage*5+i]
        row.thread = t
        row.open:SetShown(t ~= nil)
        row.forget:SetShown(t ~= nil)
        if t then
            row.match = matches[t.key]
            local lastLine = t.lines[#t.lines]
            row.name:SetText((t.tag or t.name) .. (t.unread > 0 and "   ("..t.unread..")" or ""))
            row.when:SetText(lastLine and date("%b %d", lastLine.at) or "")
            local detail = t.tab and "Open tab" or "Closed tab"
            if self.opts.previews and previews[t.key] then detail = preview(previews[t.key]) end
            row.preview:SetText(detail)
            row.forget.caption:SetText("Delete")
            self:Style(row.forget, "panel", "red")
        end
    end
end

function UI:BuildHistory()
    local p = self.history
    self.search = self:Edit(p, 16, 6, 488, 34, "Search names and messages", 100)
    self.search.changed = function() self:Results(0) end
    self.rows = {}
    for i = 1, 5 do
        local row = {}
        self.rows[i] = row
        local y = 50+(i-1)*51
        row.open = self:Button(p, 16, y, 406, 46, "", function()
            self:ShowThread(row.thread)
            if row.match then self:Scroll(self.bubbles[row.match].top - 12) end
        end)
        row.name = self:Text(row.open, 12, 4, 303, 19, "", 13)
        row.when = self:Text(row.open, 316, 4, 77, 19, "", 11, "soft", "RIGHT")
        row.preview = self:Text(row.open, 12, 23, 381, 18, "", 12, "soft")
        row.forget = self:Button(p, 429, y, 75, 46, "Delete", function()
            if self.confirm == row.thread then
                self.store:Delete(row.thread)
                self:Results()
                self.back:SetShown(self.store.active ~= nil)
                self:Badges()
            else
                self:Results()
                self.confirm = row.thread
                row.forget.caption:SetText("Confirm")
                self:Style(row.forget, "red", "base")
            end
        end, "Delete this conversation, including its draft and history")
    end
    self.summary = self:Text(p, 100, 307, 320, 31, "", 12, "soft", "CENTER")
    local function turn(delta) self:Results(self.historyPage + delta) end
    self.prevResults = self:Button(p, 16, 307, 35, 31, "", function() turn(-1) end, "Previous page", "Left")
    self.nextResults = self:Button(p, 469, 307, 35, 31, "", function() turn(1) end, "Next page", "Right")
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, d) turn(-d) end)
end

local tips = {
    "Mute silences extra alerts and keeps unread counts.",
    "Reset restores the theme, font, size and positions.",
    "When Enter is off, click the arrow to send.",
    "History stays on this character. Limits apply at login.",
}

function UI:ShowOptions()
    self:Panel(self.settings)
    self:Category(1)
end

function UI:Category(index)
    self.category = index
    local group = ns.groups[index]
    for i, b in ipairs(self.categories) do
        self:Style(b, i == index and "accent" or "panel", i == index and "white" or "text")
    end
    for i, row in ipairs(self.controls) do
        local field = group[i+1]
        row.frame:SetShown(field ~= nil)
        if field then
            local compact = #group > 6
            row.frame:SetPoint("TOPLEFT", self.settings, "TOPLEFT", 16,
                compact and -41-(i-1)*38 or -49-(i-1)*43)
            local changed = row.field ~= field
            row.field = field
            row.label:SetText(field[2])
            local _, label = ns.Choice(field, self.opts[field[1]])
            row.value:SetText(label)
            local toggle = type(field[3][1]) == "boolean"
            row.dropdown:SetShown(not toggle)
            row.switch:SetShown(toggle)
            if toggle then
                local enabled = self.opts[field[1]]
                self:Color(row.switch.fill, enabled and "accent" or "edge")
                row.knob:SetPoint("TOPLEFT", row.switch, "TOPLEFT", enabled and 23 or 3, -3)
                row.state:SetText(label)
            elseif changed then
                row.dropdown:GenerateMenu()
            end
        end
    end
    self.tip:SetText(tips[index])
    self.resetLook:SetShown(index == 2)
    self.privacy:SetShown(index == 4 and self.opts.retention == 0)
end

function UI:SetOption(field, value)
    local key = field[1]
    self.store:Set(key, value)
    if key == "sound" then self:Sound() end
    if self.category == 2 then self:ApplyLook() end
    if key == "launcher" then self:Badges() end
    self:Category(self.category)
end

function UI:BuildDropdown(row)
    local dropdown = self:Frame(row.frame, 272, 3, 216, 32, "DropdownButton")
    row.dropdown = dropdown
    self:Round(dropdown, 0, 0, 216, 32, 10, "panel")
    self:Round(dropdown, 0, 0, 216, 32, 10, "active", "HIGHLIGHT")
    row.value = self:Text(dropdown, 13, 0, 169, 32, "", 14, "ink")
    self:Icon(dropdown, 188, 8, 16, "Down", "soft")
    dropdown.disableSelectionText = true
    dropdown:SetupMenu(function(_, root)
        -- Rows are shared across pages. Bind actions to the field that opened this menu.
        local field = row.field
        if not field or type(field[3][1]) == "boolean" then return end
        local function selected(value) return self.opts[field[1]] == value end
        local function choose(value)
            if row.field == field and dropdown:IsVisible() then self:SetOption(field, value) end
        end
        for _, value in ipairs(field[3]) do
            local _, label = ns.Choice(field, value)
            root:CreateRadio(label, selected, choose, value)
        end
    end)
end

function UI:BuildOptions()
    local p = self.settings
    self.categories, self.controls = {}, {}
    for i, group in ipairs(ns.groups) do
        self.categories[i] = self:Button(p, 16+(i-1)*124, 4, 116, 30, group[1], function() self:Category(i) end)
    end
    for i = 1, 6 do
        local f = self:Frame(p, 16, 0, 488, 38)
        local row = {frame=f}
        self.controls[i] = row
        row.label = self:Text(f, 4, 0, 255, 38, "", 14)
        self:BuildDropdown(row)
        row.switch = self:Frame(f, 439, 7, 44, 24, "Button")
        row.switch:SetScript("OnClick", function()
            self:SetOption(row.field, not self.opts[row.field[1]])
        end)
        row.switch.fill = self:Round(row.switch, 0, 0, 44, 24, 11, "edge")
        row.knob = self:Icon(row.switch, 3, 3, 18, "Round", "white")
        row.state = self:Text(row.switch, -62, 0, 51, 24, "", 13, "soft", "RIGHT")
    end
    self.resetLook = self:Button(p, 172, 270, 176, 30, "Reset appearance", function()
        self.store:ResetLook()
        self:ApplyLook()
        self:Position(self.frame, "window")
        self:Position(self.launcher, "launcher")
        self:Category(2)
    end)
    self.privacy = self:Text(p, 12, 209, 496, 32, "Saved history will be cleared at logout or reload.", 13, "ink", "CENTER")
    self.tip = self:Text(p, 10, 306, 500, 32, "", 12, "soft", "CENTER")
end

function UI:BuildPanels()
    self:BuildCompose()
    self:BuildHistory()
    self:BuildOptions()
end
