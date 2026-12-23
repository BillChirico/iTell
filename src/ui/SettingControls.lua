local _, ns = ...
local UI = ns.UI

-- The same rows serve both panels, filtered results and the full preview.
-- Only build specialized controls the first time a row needs them.
local function place(widget, x, y, w, h)
    widget:ClearAllPoints()
    widget:SetPoint("TOPLEFT", widget:GetParent(), "TOPLEFT", x, -y)
    widget:SetSize(w, h)
end

local function fit(button, x, y, w, h)
    place(button, x, y, w, h)
    button.fill:Fit(w, h)
    button.caption:SetSize(w-6, h)
end

local function control(ui, frame)
    local row = {frame=frame}
    row.reset = ui:Button(frame, 0, 0, 22, 26, "", function()
        ui:SetOption(row.field, row.field.default)
    end, "Reset", "Reset")
    row.reset.icon:SetSize(14, 14)
    row.reset.icon:ClearAllPoints()
    row.reset.icon:SetPoint("CENTER", row.reset, "CENTER")
    ui:Color(row.reset.icon, "ink")

    local dropdown = ui:Frame(frame, 0, 0, 177, 30, "DropdownButton")
    row.dropdown = dropdown
    dropdown.fill = ui:Round(dropdown, 0, 0, 177, 30, 8, "panel")
    dropdown.hover = ui:Round(dropdown, 0, 0, 177, 30, 8, "active", "HIGHLIGHT")
    dropdown.arrow = ui:Icon(dropdown, 154, 8, 14, "Down", "soft")
    row.value = ui:Text(dropdown, 10, 0, 140, 30, "", 13)
    dropdown.disableSelectionText = true
    dropdown:SetupMenu(function(_, root)
        -- Bind the menu to the field that opened it, even if search reuses this row.
        local field = row.field
        if not field or type(field[3][1]) == "boolean" then return end
        if field.fontChoice then
            ns.RefreshFonts(ui.opts[field[1]])
            row.value:SetText(ns.OptionLabel(field, ns.Choice(field, ui.opts[field[1]])))
        end
        if #field[3] > 15 and root.SetScrollMode then root:SetScrollMode(320) end
        local function selected(value) return ui.opts[field[1]] == value end
        local function choose(value)
            if row.field ~= field or not dropdown:IsVisible() then return end
            if field==ns.fields.retention and value==0 and ui.opts.retention~=0 then
                local info=ui.store:StorageInfo(true)
                if info.messages>0 then
                    local box=row.frame:GetParent().confirmRetention
                    box.summary:SetText(ns.L("%d saved messages in %d conversations"):format(info.messages,info.threads))
                    box:Show()
                    return
                end
            end
            ui:SetOption(field,value)
        end
        for i, value in ipairs(field[3]) do
            root:CreateRadio(ns.OptionLabel(field, i), selected, choose, value)
        end
    end)
    return row
end

local function dropdown(row, x, y, w, h)
    local d = row.dropdown
    place(d, x, y, w, h)
    d.fill:Fit(w,h)
    d.hover:Fit(w,h)
    place(d.arrow, w-22, (h-14)/2, 14, 14)
    row.value:SetSize(w-32,h)
    d:Show()
    if d.menuField ~= row.field then
        d.menuField = row.field
        d:GenerateMenu()
    end
end

local function stepper(ui, row, x, y, h, index)
    if not row.stepper then
        local bar = ui:Frame(row.frame, 0, 0, 90, 30)
        row.stepper = bar
        bar.fill = ui:Round(bar, 0, 0, 90, 30, 8, "panel")
        bar.amount = ui:Text(bar, 28, 0, 34, 30, "", 13, "text", "CENTER", true)
        local function step(delta)
            local f = row.field
            ui:SetOption(f, f[3][ns.Choice(f, ui.opts[f[1]]) + delta])
        end
        row.less = ui:Button(bar, 0, 0, 28, 30, "−", function() step(-1) end, "Decrease message size")
        row.more = ui:Button(bar, 62, 0, 28, 30, "+", function() step(1) end, "Increase message size")
        ui:Font(row.less.caption, 16)
        ui:Font(row.more.caption, 16)
    end
    local bar = row.stepper
    place(bar, x, y, 90, h)
    bar.fill:Fit(90,h)
    bar.amount:SetHeight(h)
    bar.amount:SetText(row.value:GetText())
    fit(row.less, 0, 0, 28, h)
    fit(row.more, 62, 0, 28, h)
    row.less:SetEnabled(index > 1)
    row.more:SetEnabled(index < #row.field[3])
    row.less:SetAlpha(index > 1 and 1 or .35)
    row.more:SetAlpha(index < #row.field[3] and 1 or .35)
    bar:Show()
end

local function buildSlider(ui, row)
    local slider = ui:Frame(row.frame, 0, 0, 213, 28, "Slider")
    row.slider = slider
    slider:SetOrientation("HORIZONTAL")
    slider:SetValueStep(1)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    slider:EnableMouse(true)
    slider.track = ui:Round(slider, 0, 12, 213, 5, 2, "edge")
    slider.fill = ui:Round(slider, 0, 12, 213, 5, 2, "accent", "BORDER")
    local thumb = ui:Icon(slider, 0, 0, 15, "Round", "white")
    thumb:ClearAllPoints()
    slider:SetThumbTexture(thumb)
    local box = ui:Frame(slider, 226, 0, 49, 28)
    ui:Round(box, 0, 0, 49, 28, 7, "panel")
    slider.amount = ui:Text(box, 0, 0, 49, 28, "", 12, "text", "CENTER", true)
    -- A continuous drag is one appearance change for Undo. Filtering can
    -- replace the captured field while the mouse is still down.
    slider:SetScript("OnMouseDown", function() slider.drag = row.field end)
    local function finish() slider.drag, slider.edited = nil, nil end
    slider:SetScript("OnMouseUp", finish)
    slider:SetScript("OnHide", finish)
    slider:SetScript("OnValueChanged", function(_, value)
        if slider.syncing or not slider:IsVisible() then return end
        local field = row.field
        if slider.drag and slider.drag ~= field then
            slider.syncing = true
            slider:SetValue(ns.Choice(field, ui.opts[field[1]]))
            slider.syncing = nil
            return
        end
        local choice = field[3][math.floor(value+.5)]
        if choice ~= ui.opts[field[1]] then
            ui:SetOption(field, choice, slider.edited)
            if slider.drag then slider.edited = true end
        end
    end)
end

local function range(ui, row, x, height, index)
    if not row.slider then buildSlider(ui, row) end
    local slider, n = row.slider, #row.field[3]
    place(slider, x, (height-28)/2, 213, 28)
    slider.syncing = true
    slider:SetMinMaxValues(1,n)
    slider:SetValue(index)
    slider.syncing = nil
    slider.fill:Fit(7.5 + 198 * (index-1)/(n-1), 5)
    slider.amount:SetText(row.value:GetText())
    slider:Show()
end

local function segments(ui, row, x, y, h, index)
    if not row.segmentBox then
        local box = ui:Frame(row.frame, 0, 0, 275, 30)
        row.segmentBox, row.segments = box, {}
        box.fill = ui:Round(box, 0, 0, 275, 30, 8, "panel")
        for i=1,4 do
            row.segments[i] = ui:Button(box, 0, 0, 60, 24, "", function()
                ui:SetOption(row.field, row.field[3][i])
            end)
        end
    end
    local field, box = row.field, row.segmentBox
    place(box, x, y, 275, h)
    box.fill:Fit(275,h)
    local w = 269 / #field[3]
    for i, button in ipairs(row.segments) do
        button:SetShown(i <= #field[3])
        if i <= #field[3] then
            fit(button, 3+(i-1)*w, 3, w, h-6)
            local label = field[3][i] == "plain" and ns.L("Plain") or ns.OptionLabel(field,i)
            button.caption:SetText(label)
            ui:Font(button.caption, 12, index == i)
            ui:Style(button, index == i and "active" or "panel", index == i and "ink" or "soft")
        end
    end
    box:Show()
end

local themes = {"iMessage Blue", "Lagoon", "Emerald", "Ember", "Crimson", "Rose", "Orchid"}
local visibleThemes = {}
for _, theme in ipairs(themes) do visibleThemes[theme] = true end
local function buildDots(ui, row)
    row.dotBox = ui:Frame(row.frame, 0, 0, 248, 32)
    row.dots = {}
    for i=1,#themes do
        local b = ui:Button(row.dotBox, (i-1)*35, 0, 32, 32, "", function(button)
            ui:SetOption(ns.fields.theme, button.theme)
        end, "", "Check")
        b.ring = ui:Icon(b, 0, 0, 32, "Round", "white")
        b.ring:SetDrawLayer("BACKGROUND")
        b.space = ui:Icon(b, 2, 2, 28, "Round", "base")
        b.space:SetDrawLayer("BORDER")
        b.dot = ui:Icon(b, 4, 4, 24, "Round", "white")
        b.dot:SetDrawLayer("ARTWORK")
        -- These two textures sample another theme and have no current role.
        ui.colors[b.ring], ui.colors[b.dot] = nil, nil
        b.icon:SetDrawLayer("OVERLAY")
        ui:Color(b.icon, "white")
        row.dots[i] = b
    end
end

local function dots(ui, row, x, height)
    if not row.dots then buildDots(ui, row) end
    place(row.dotBox, x-4, (height-32)/2, 248, 32)
    local current = ui.opts.theme
    -- Keep an uncommon choice visible until the player selects another theme.
    for i, b in ipairs(row.dots) do
        local theme = (not visibleThemes[current] and i == #themes) and current or themes[i]
        local hex = ui:Hex("accent",theme)
        local r,g,blue = tonumber(hex:sub(1,2),16)/255, tonumber(hex:sub(3,4),16)/255, tonumber(hex:sub(5,6),16)/255
        b.hint, b.theme = ns.L(theme), theme
        b.ring:SetVertexColor(r,g,blue)
        b.dot:SetVertexColor(r,g,blue)
        b.ring:SetShown(current == theme)
        b.space:SetShown(current == theme)
        b.icon:SetShown(current == theme)
    end
    row.dotBox:Show()
end

function UI:BuildPreference(panel, y, preview)
    local frame = self:Frame(panel, 16, y, 488, 32)
    local row = control(self, frame)
    row.preview = preview
    row.label = self:Text(frame, 0, 0, 210, 32, "", 13)
    row.state = row.value
    row.switch = self:Frame(frame, 0, 0, 37, 21, "Button")
    row.switch:SetScript("OnClick", function()
        self:SetOption(row.field, not self.opts[row.field[1]])
    end)
    row.switch.fill = self:Round(row.switch, 0, 0, 37, 21, 10, "edge")
    row.knob = self:Icon(row.switch, 2, 2, 17, "Round", "white")
    if not preview then
        row.line = frame:CreateTexture(nil, "BACKGROUND")
        row.line:SetColorTexture(1,1,1,1)
        self:Color(row.line, "edge")
        row.line:SetAlpha(.6)
        row.browse = self:Button(frame, 0, 0, 26, 26, "", function()
            local f = row.field
            self:OpenBrowser(panel, f.fontChoice and "font" or f[1], f)
        end, "Browse", "More")
        row.browse.fill = self:Round(row.browse, 0, 0, 26, 26, 8, "panel")
        row.location = self:Frame(frame, 0, 0, 140, 16, "Button")
        row.location.caption = self:Text(row.location, 0, 0, 140, 16, "", 11, "ink")
        row.location:SetScript("OnClick", function() row.onLocate(row.field) end)
        row.location:SetScript("OnEnter", function(b) self:Color(b.caption,"text") end)
        row.location:SetScript("OnLeave", function(b) self:Color(b.caption,"ink") end)
        row.subtitle = self:Text(frame, 0, 0, 140, 16, "", 11, "soft")
    end
    return row
end

local function setField(row, field, value)
    local index = ns.Choice(field, value)
    row.field = field
    row.value:SetText(ns.OptionLabel(field, index))
    row.reset:SetShown(value ~= field.default)
    row.reset.hint = ns.L("Reset") .. " • " .. ns.L(field[2]) .. " • " .. ns.OptionLabel(field, ns.Choice(field, field.default))
    if row.stepper then row.stepper:Hide() end
    row.dropdown:Hide()
    return index
end

local function reset(row, x, height)
    if not row.reset:IsShown() then return x end
    place(row.reset, x-25, (height-26)/2, 22, 26)
    return x-25
end

-- Place each part from the right so a reset affects only spare label space.
local function pair(ui, row, field, width, height, h)
    if not row.paired then row.paired = control(ui, ui:Frame(row.frame, 0, 0, 90, height)) end
    local paired = row.paired
    local index = setField(paired, field, ui.opts[field[1]])
    local w = field[1] == "font" and 90 or 110
    local inset = paired.reset:IsShown() and 25 or 0
    reset(paired, inset, height)
    place(paired.frame, width-w-inset, 0, w+inset, height)
    if field[1] == "font" then
        stepper(ui, paired, inset, (height-h)/2, h, index)
    else
        dropdown(paired, inset, (height-h)/2, w, h)
    end
    paired.frame:Show()
    return width-w-inset-8
end

local ranges = {opacity=true, bubbleOpacity=true, backdropStrength=true, bubbleWidth=true}
local segmented = {bubbleStyle=true, layout=true, clock=true}
local hints = {
    lock="Prevents dragging the window and button.",
    sidebarWidth="Used with the sidebar layout.",
    tabCount="Used with the tabs layout.",
    focus="Keep the reply box focused after a send.",
    autoExpand="Grow the reply box as you type.",
    quietHours="Uses local time. Matching times silence the whole day.",
    toasts="Replaces automatic window opening.",
    startWhispers="Open iTell when you start a whisper in WoW.",
    hideWhispers="Keep captured whispers out of regular WoW chat.",
    shareTyping="Only typing status is shared. Draft text stays private.",
    reactions="Share reactions with other iTell users.",
    insertLinks="Add links to the focused reply box.",
    showGroupInvite="Invite a character directly from a conversation.",
    socialActions="Show Add friend and Ignore player in contact menus.",
    streamer="Mask names and hide identifying details.",
    conceal="Also mask the content of messages.",
    restore="Reopen conversations from your last session.",
    timeGap="Used when timestamps appear after a pause.",
    firstUnread="Resume reading where you left off.",
}

function UI:ShowPreference(row, field, pairedField, width, height, locationText, onLocate)
    width, height = width or 488, height or 32
    row.frame:SetShown(field ~= nil)
    if not field then row.field, row.pairedField = nil, nil return end
    row.frame:SetSize(width, height)
    local h = math.min(height-4, 30)
    local y, x = (height-h)/2, width
    local key, value = field[1], self.opts[field[1]]
    local index = setField(row, field, value)
    row.pairedField = pairedField
    if row.paired and not pairedField then
        row.paired.field = nil
        row.paired.frame:Hide()
    end
    if pairedField then x = pair(self, row, pairedField, width, height, h) end
    local toggle = type(value) == "boolean"
    row.switch:SetShown(toggle)
    local theme = not row.preview and key == "theme"
    if row.dotBox then row.dotBox:SetShown(theme) end
    if row.segmentBox then row.segmentBox:SetShown(segmented[key] == true) end
    if row.slider then row.slider:SetShown(ranges[key] == true) end
    if toggle then
        self:Color(row.switch.fill, value and "accent" or "edge")
        place(row.knob, value and 18 or 2, 2, 17, 17)
        x = x-37
        place(row.switch, x, (height-21)/2, 37, 21)
    elseif theme then
        x = x-275
        dots(self, row, x, height)
    elseif not row.preview and ranges[key] then
        x = x-275
        range(self, row, x, height, index)
    elseif not row.preview and segmented[key] then
        x = x-275
        segments(self, row, x, y, h, index)
    elseif not row.preview and key == "font" then
        x = x-90
        stepper(self, row, x, y, h, index)
    else
        local left = pairedField and math.min(width-275,x-166) or x-(key == "theme" and 220 or 177)
        dropdown(row, left, y, x-left, h)
        x = left
    end
    if row.browse then
        local browse = theme or field.fontChoice or key == "sound"
        row.browse:SetShown(browse)
        if browse then
            local icon = theme or pairedField ~= nil
            if not theme then x = x-(icon and 32 or 78) end
            local button = row.browse
            fit(button, theme and width-26 or x, (height-26)/2, icon and 26 or 72, 26)
            button.icon:SetShown(icon)
            button.hint = ns.L(theme and "Theme gallery" or field.fontChoice and "Browse fonts" or "Listen without changing your sound")
            button.caption:SetText(icon and "" or ns.L(key == "sound" and "Listen" or "Browse"))
        end
    end
    x = reset(row, x, height)-8
    local label = pairedField and key == "typeface" and "Font & size" or ns.settingLabels[key] or field[2]
    row.label:SetText(ns.L(label))
    -- Two modified choices can leave little room for a translated role name.
    -- Search still uses the precise label to distinguish font and size.
    if pairedField and row.label:GetUnboundedStringWidth() > x then
        row.label:SetText(ns.L(key == "contactFont" and "Contacts" or field[2]))
    end
    local missing=field.fontChoice and self.missingFonts and self.missingFonts[key]
    local subtitle = locationText or missing and ns.L("Saved font unavailable") or theme and row.value:GetText()
    if not subtitle and row.subtitle and height>=38 and hints[key] then
        row.subtitle:SetText(ns.L(hints[key]))
        if row.subtitle:GetUnboundedStringWidth() <= x then subtitle = row.subtitle:GetText() end
    end
    place(row.label, 0, 0, x, subtitle and height-15 or height)
    if row.location then
        place(row.line, 0, height-1, width, 1)
        row.onLocate = onLocate
        row.location:SetShown(locationText ~= nil)
        row.subtitle:SetShown(not locationText and not not subtitle)
        if subtitle then
            local line = locationText and row.location or row.subtitle
            place(line, 0, (height-15)/2+8, x, 15)
            if locationText then line.caption:SetWidth(x) end
            (line.caption or line):SetText(subtitle)
        end
    end
end
