local addon, ns = ...
local UI = ns.UI

local tips = {
    "Mute silences extra alerts and keeps unread counts.",
    "Reset restores the theme, font, size and positions.",
    "When Enter is off, click the arrow to send.",
    "History stays on this character. Limits apply at login.",
}

function UI:ShowOptions()
    self:Panel(self.settings)
    self:Category(self.settings, 1)
end

local function choiceLabel(field, i)
    local value = field[3][i]
    if type(value) == "boolean" then return ns.L(value and "On" or "Off") end
    local label = field[4] and field[4][i] or tostring(value)
    if field == ns.fields.typeface and value:match("^file:") then return label end
    return ns.L(label)
end

function UI:Category(panel, index)
    panel.category = index
    local group = ns.groups[index]
    local start = math.floor((index-1)/4)*4+1
    panel.prev:SetEnabled(start>1)
    panel.next:SetEnabled(start+4<=#ns.groups)
    for i, b in ipairs(panel.categories) do
        b:SetShown(i>=start and i<start+4)
        self:Style(b, i == index and "accent" or "panel", i == index and "white" or "text")
    end
    for i, row in ipairs(panel.controls) do
        local field = group[i+1]
        row.frame:SetShown(field ~= nil)
        if field then
            local compact = #group > 6
            row.frame:SetPoint("TOPLEFT", panel, "TOPLEFT", 16,
                compact and -41-(i-1)*38 or -49-(i-1)*43)
            local changed = row.field ~= field
            row.field = field
            row.label:SetText(ns.L(field[2]))
            local label = choiceLabel(field, ns.Choice(field, self.opts[field[1]]))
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
    local colors = group[1]=="Colors"
    panel.custom:SetShown(colors)
    if colors then self:ColorEditor(panel.custom) end
    panel.example:SetShown(group.visual or false)
    panel.tip:SetShown(not group.visual)
    panel.tip:SetText(ns.L(tips[index] or group.tip or "Use the arrows to browse all settings."))
    for _, sample in ipairs(panel.example.samples) do
        self:Color(sample.fill,self:BubbleRole(sample.out))
        sample.fill.radius = self.opts.bubbleRadius
        sample.fill:Fit(230,36)
    end
    panel.resetLook:SetShown(index == 2)
    panel.privacy:SetShown(index == 4 and self.opts.retention == 0)
end

-- The game menu and messenger can be open on different pages.
function UI:RefreshOptions()
    for _, panel in ipairs({self.settings, self.menuSettings}) do
        if panel:IsVisible() then self:Category(panel, panel.category) end
    end
end

function UI:ResetAppearance()
    self.store:ResetLook()
    self:ApplyLook()
    self:Position(self.frame, "window")
    self:Position(self.launcher, "launcher")
    self:ReflowMessages()
    self:RefreshOptions()
end

function UI:SetOption(field, value)
    local key, group = field[1], ns.groups[field.page]
    self.store:Set(key, value)
    if key == "sound" then self:Sound() end
    if key == "showMinimapIcon" then self:UpdateMinimapIcon() end
    if key == "streamer" or key == "conceal" then
        self.revealed = nil
        self.editor.cancel()
        if self.opts.streamer then
            self.nameBox:SetText("")
            self:ResetHistorySearch()
            if GameTooltip then GameTooltip:Hide() end
        end
    end
    if group.visual then self:ApplyLook()
    else self:UpdateTabs() end
    if self.store.active then self:UpdateRecipient(self.store.active) end
    self:UpdateComposer()
    if group[1]=="Time" or group[1]=="Chat" or key=="streamer" or key=="conceal" then self:ReflowMessages() end
    if self.history:IsVisible() then self:Results() end
    self:ApplyAlerts()
    self:RefreshOptions()
end

local customRoles = {
    {"accent","Accent"}, {"ink","Highlight"}, {"base","Background"}, {"panel","Panel"},
    {"active","Selection"}, {"text","Labels"}, {"soft","Secondary"}, {"edge","Border"},
}

function UI:ColorEditor(bar)
    local role = customRoles[bar.index]
    bar.role.caption:SetText(ns.L(role[2]))
    bar.hex:SetText(self:Hex(role[1]))
    bar.apply.caption:SetText(ns.L("Apply custom"))
end

function UI:BuildColorEditor(panel)
    local bar = self:Frame(panel,16,265,488,36)
    panel.custom, bar.index = bar,1
    bar.role = self:Button(bar,0,0,146,32,"",function(b)
        MenuUtil.CreateContextMenu(b,function(_,root)
            for i,role in ipairs(customRoles) do
                root:CreateButton(ns.L(role[2]),function()
                    bar.index=i
                    self:ColorEditor(bar)
                end)
            end
        end)
    end)
    self:Text(bar,153,0,16,32,"#",14,"soft")
    bar.hex = self:Edit(bar,169,0,120,32,"007AFF",12)
    local function apply()
        local hex = bar.hex:GetText():match("^#?(%x%x%x%x%x%x)$")
        if not hex then bar.apply.caption:SetText(ns.L("Use six hex digits")) return end
        local db = self.store.db
        if type(db.custom)~="table" then db.custom={} end
        db.custom[customRoles[bar.index][1]] = hex
        bar.hex:ClearFocus()
        self:SetOption(ns.fields.theme,"Custom")
    end
    bar.apply = self:Button(bar,301,0,187,32,"Apply custom",apply)
    bar.hex:SetScript("OnEnterPressed",apply)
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
        if field == ns.fields.typeface then
            ns.RefreshFonts(self.opts.typeface)
            row.value:SetText(choiceLabel(field, ns.Choice(field, self.opts.typeface)))
            if #field[3] > 15 and root.SetScrollMode then root:SetScrollMode(320) end
        end
        local function selected(value) return self.opts[field[1]] == value end
        local function choose(value)
            if row.field == field and dropdown:IsVisible() then self:SetOption(field, value) end
        end
        for i, value in ipairs(field[3]) do
            root:CreateRadio(choiceLabel(field, i), selected, choose, value)
        end
    end)
end

function UI:BuildOptions(p)
    p.categories, p.controls = {}, {}
    local function jump(delta)
        local page = math.floor((p.category-1)/4) + delta
        if page>=0 and page*4<#ns.groups then self:Category(p,page*4+1) end
    end
    p.prev = self:Button(p,6,4,28,30,"",function() jump(-1) end,"Previous settings","Left")
    p.next = self:Button(p,486,4,28,30,"",function() jump(1) end,"More settings","Right")
    for i, group in ipairs(ns.groups) do
        p.categories[i] = self:Button(p, 36+(i-1)%4*113, 4, 108, 30, group[1], function() self:Category(p, i) end)
    end
    for i = 1, 6 do
        local f = self:Frame(p, 16, 0, 488, 38)
        local row = {frame=f}
        p.controls[i] = row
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
    self:BuildColorEditor(p)
    p.example = self:Frame(p,16,309,488,36)
    p.example.samples = {}
    for i,text in ipairs({"Ready to go?", "On my way!"}) do
        local x, out = (i-1)*258, i==2
        local sample = self:Round(p.example,x,0,230,36,13,self:BubbleRole(out))
        self:Text(p.example,x+5,0,220,36,text,"message",out and "outgoing" or "incoming","CENTER")
        p.example.samples[i] = {fill=sample,out=out}
    end
    p.resetLook = self:Button(p, 172, 270, 176, 30, "Reset appearance", function() self:ResetAppearance() end)
    p.privacy = self:Text(p, 12, 209, 496, 32, "Saved history will be cleared at logout or reload.", 13, "ink", "CENTER")
    p.tip = self:Text(p, 10, 306, 500, 32, "", 12, "soft", "CENTER")
end

function UI:RegisterSettings()
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
    local canvas = CreateFrame("Frame", nil, UIParent)
    canvas:Hide()
    canvas:SetScript("OnShow", function()
        if not self.menuSettings then
            local card = CreateFrame("Frame", nil, canvas)
            card:SetSize(520, 398)
            card:SetPoint("TOP", canvas, "TOP", 0, -16)
            self:Round(card, 0, 0, 520, 398, 17, "base")
            self:Icon(card, 12, 6, 32, "Logo", "white")
            self:Text(card, 50, 0, 100, 44, addon, 17, "text", "LEFT", true)
            self:Text(card, 160, 0, 340, 44, "Changes apply to this character.", 13, "soft", "RIGHT")
            self.menuSettings = self:Frame(card, 0, 44, 520, 354)
            self:BuildOptions(self.menuSettings)
        end
        self:Category(self.menuSettings, self.menuSettings.category or 1)
    end)
    local category = Settings.RegisterCanvasLayoutCategory(canvas, addon)
    Settings.RegisterAddOnCategory(category)
    return true
end

function UI:BuildPanels()
    self:BuildCompose()
    self:BuildHistory()
    self:BuildOptions(self.settings)
end
