local addon, ns = ...
local UI = ns.UI
local categoriesPerPage = 4

local function firstCategory(index)
    return index - (index-1)%categoriesPerPage
end

local function setArrow(ui, button, enabled)
    button:SetEnabled(enabled)
    button:SetAlpha(enabled and 1 or .4)
    ui:Color(button.icon, enabled and "ink" or "soft")
end

local tips = {
    "Mute silences extra alerts and keeps unread counts.",
    "Reset restores the theme, font, size and positions.",
    "When Enter is off, click the arrow to send.",
    "History stays on this character. Limits apply at login.",
}

local function savedPage(ui, panel)
    local pages = ui.store.db.optionPages
    local saved = type(pages) == "table" and pages[panel.pageKey]
    for index, group in ipairs(ns.groups) do if group[1] == saved then return index end end
    return 1
end

function UI:ShowOptions()
    local p = self.settings
    self:Panel(p)
    self:Category(p, p.category or savedPage(self, p))
end

function ns.OptionLabel(field, i)
    local value = field[3][i]
    if type(value) == "boolean" then return ns.L(value and "On" or "Off") end
    local label = field[4] and field[4][i] or tostring(value)
    if field.fontChoice and value:match("^file:") then return label end
    return ns.L(label)
end

local function searchFields(ui, panel)
    local query = panel.lookup:GetText():lower():match("^%s*(.-)%s*$")
    if query == "" and not panel.changedOnly then return end
    local fields = {}
    for _, group in ipairs(ns.groups) do
        for i = 2, #group do
            local field = group[i]
            local terms = table.concat({group[1], ns.L(group[1]), field[1], field[2], ns.L(field[2])}, " "):lower()
            if (not panel.changedOnly or ui.opts[field[1]] ~= field.default) and terms:find(query, 1, true) then
                fields[#fields+1] = field
            end
        end
    end
    return fields
end

function UI:ShowPreference(row, field)
    local ui = self
    row.frame:SetShown(field ~= nil)
    if not field then row.field = nil return end
    local changed = row.field ~= field
    local key, value = field[1], ui.opts[field[1]]
    row.field = field
    row.label:SetText(ns.L(field[2]))
    local modified = value ~= field.default
    row.reset:SetShown(modified)
    row.reset.hint = ns.L("Reset") .. " • " .. ns.L(field[2]) .. " • " .. ns.OptionLabel(field, ns.Choice(field, field.default))
    local browse = not row.preview and (field.fontChoice or key == "theme" or key == "sound")
    row.browse:SetShown(browse)
    row.browse.caption:SetText(ns.L(key == "sound" and "Listen" or "Browse"))
    row.label:SetWidth(browse and 160 or 235)
    local label = ns.OptionLabel(field, ns.Choice(field, value))
    row.value:SetText(label)
    local toggle = type(field[3][1]) == "boolean"
    row.dropdown:SetShown(not toggle)
    row.switch:SetShown(toggle)
    if toggle then
        ui:Color(row.switch.fill, value and "accent" or "edge")
        row.knob:SetPoint("TOPLEFT", row.switch, "TOPLEFT", value and 23 or 3, -3)
        row.state:SetText(label)
    elseif changed then
        row.dropdown:GenerateMenu()
    end
end

function UI:Category(panel, index)
    local db = self.store.db
    if type(db.optionPages) ~= "table" then db.optionPages = {} end
    panel.category = index
    local group = ns.groups[index]
    db.optionPages[panel.pageKey] = group[1]
    local start = firstCategory(index)
    local found = searchFields(self, panel)
    if found then
        local last = math.max(0, math.ceil(#found/6)-1)
        panel.lookupPage = math.max(0, math.min(panel.lookupPage or 0, last))
        local summary = #found == 0 and ns.L("No matching settings") or
            ns.L(#found == 1 and "%d setting" or "%d settings"):format(#found)
        if last > 0 then
            summary = summary .. "   •   " .. ns.L("Page %d of %d"):format(panel.lookupPage+1, last+1)
        end
        panel.results:SetText(summary)
        setArrow(self, panel.prev, panel.lookupPage > 0)
        setArrow(self, panel.next, panel.lookupPage < last)
    else
        setArrow(self, panel.prev, start > 1)
        setArrow(self, panel.next, start + categoriesPerPage <= #ns.groups)
    end
    panel.results:SetShown(found ~= nil)
    panel.clear:SetShown(panel.lookup:GetText() ~= "" or panel.changedOnly == true)
    self:Style(panel.changed, panel.changedOnly and "accent" or "panel", panel.changedOnly and "white" or "text")
    for i, b in ipairs(panel.categories) do
        b:SetShown(not found and i>=start and i<start+categoriesPerPage)
        self:Style(b, i == index and "accent" or "panel", i == index and "white" or "text")
    end
    for i, row in ipairs(panel.controls) do
        local field = group[i+1]
        if found then field = found[panel.lookupPage*6+i] end
        self:ShowPreference(row, field)
    end
    local colors = not found and group[1]=="Colors"
    panel.custom:SetShown(colors)
    if colors then self:ColorEditor(panel.custom) end
    local visual = not found and group.visual
    panel.example:SetShown(visual or false)
    panel.tip:SetShown(not visual)
    panel.tip:SetText(ns.L(found and "Clear filters to return to categories." or tips[index] or group.tip or
        "Use the arrows to browse all settings."))
    if visual then
        for _, sample in ipairs(panel.example.samples) do
            self:ApplySample(sample, 230, 36)
        end
    end
    panel.resetLook:SetShown(not found and index == 2)
    panel.testToast:SetShown(not found and (group[1] == "Toasts" or group[1] == "Toast layout"))
    panel.privacy:SetShown(not found and index == 4 and self.opts.retention == 0)
    if panel.browser and panel.browser:IsShown() then self:RefreshBrowser(panel) end
end

-- The game menu and messenger can be open on different pages.
function UI:RefreshOptions()
    for _, panel in ipairs({self.settings, self.menuSettings}) do
        if panel:IsVisible() then self:Category(panel, panel.category or savedPage(self, panel)) end
    end
end

function UI:ResetAppearance()
    self:RememberAppearance()
    self.store:ResetLook()
    self.store.db.toastPosition = nil
    self:ApplyLook()
    self:ApplyAlerts()
    self:Position(self.frame, "window")
    self:Position(self.launcher, "launcher")
    self:ReflowMessages()
    self:RefreshOptions()
end

function UI:SettingsChanged(changed, visual)
    if changed.streamer or changed.showTyping or changed.shareTyping then ns.CheckTyping() end
    if changed.showMinimapIcon then self:UpdateMinimapIcon() end
    if changed.streamer or changed.conceal then
        self.revealed = nil
        self.editor.cancel()
        if self.opts.streamer then
            self.nameBox:SetText("")
            self:ResetHistorySearch()
            self:ConcealWorkspace()
            if GameTooltip then GameTooltip:Hide() end
        end
    end
    if visual then
        self:ApplyLook(not changed.size and (changed.layout or changed.sidebarWidth))
    else
        self:UpdateTabs()
    end
    if self.store.active then self:UpdateRecipient(self.store.active) end
    self:UpdateComposer()
    if not visual then self:ReflowMessages() end
    if self.history:IsVisible() then self:Results() end
    self:ApplyAlerts()
    self:RefreshOptions()
end

function UI:SetOption(field, value, silent)
    if not field or not ns.Choice(field, value) then return end
    local key, group = field[1], ns.groups[field.page]
    local refit = (key=="sidebarWidth" or key=="layout") and self.opts.layout=="sidebar"
        and self.frame:GetWidth()<520+self.opts.sidebarWidth
    if not self.settingBatch and not silent and group.visual and (value ~= self.opts[key] or refit) then
        self:RememberAppearance()
    end
    self.store:Set(key, value)
    if self.settingBatch then self.settingBatch[key] = true return end
    if key == "sound" and not silent then self:Sound() end
    self:SettingsChanged({[key]=true}, group.visual)
end

ns.customRoles = {
    {"accent","Accent"}, {"ink","Highlight"}, {"base","Background"}, {"panel","Panel"},
    {"active","Selection"}, {"text","Labels"}, {"soft","Secondary"}, {"edge","Border"},
}

function UI:ColorEditor(bar)
    local role = ns.customRoles[bar.index]
    bar.role.caption:SetText(ns.L(role[2]))
    local hex = self:Hex(role[1], self.opts.theme)
    bar.hex:SetText(hex)
    bar.swatch:SetColorTexture(tonumber(hex:sub(1,2),16)/255, tonumber(hex:sub(3,4),16)/255, tonumber(hex:sub(5,6),16)/255)
    bar.pick:SetShown(ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow ~= nil)
    bar.apply.caption:SetText(ns.L("Apply custom"))
end

function UI:BuildColorEditor(panel)
    -- Colors has five choices. Use the sixth row for the editor, above the footer buttons.
    local bar = self:Frame(panel,16,242,488,32)
    panel.custom, bar.index = bar,1
    bar.role = self:Button(bar,0,0,146,32,"",function(b)
        MenuUtil.CreateContextMenu(b,function(_,root)
            for i,role in ipairs(ns.customRoles) do
                root:CreateButton(ns.L(role[2]),function()
                    bar.index=i
                    self:ColorEditor(bar)
                end)
            end
        end)
    end)
    self:Text(bar,153,0,16,32,"#",14,"soft")
    bar.hex = self:Edit(bar,169,0,120,32,"007AFF",12)
    bar.pick = self:Button(bar,296,0,34,32,"",function()
        local picker = ColorPickerFrame
        if not picker or not picker.SetupColorPickerAndShow then return end
        local hex, index = self:Hex(ns.customRoles[bar.index][1], self.opts.theme), bar.index
        local previous = bar.hex:GetText()
        picker:SetupColorPickerAndShow({
            r=tonumber(hex:sub(1,2),16)/255, g=tonumber(hex:sub(3,4),16)/255, b=tonumber(hex:sub(5,6),16)/255,
            swatchFunc=function()
                if bar.index ~= index or not bar:IsVisible() then return end
                local r,g,b = picker:GetColorRGB()
                bar.hex:SetText(("%02X%02X%02X"):format(r*255+.5,g*255+.5,b*255+.5))
                bar.swatch:SetColorTexture(r,g,b)
            end,
            cancelFunc=function()
                if bar.index == index then self:ColorEditor(bar) bar.hex:SetText(previous) end
            end,
        })
    end, "Pick a color, then apply it")
    bar.swatch = bar.pick:CreateTexture(nil,"ARTWORK")
    bar.swatch:SetSize(20,20)
    bar.swatch:SetPoint("CENTER",bar.pick,"CENTER")
    local function apply()
        local hex = bar.hex:GetText():match("^#?(%x%x%x%x%x%x)$")
        if not hex then bar.apply.caption:SetText(ns.L("Use six hex digits")) return end
        local db = self.store.db
        self:RememberAppearance()
        if type(db.custom)~="table" then db.custom={} end
        db.custom[ns.customRoles[bar.index][1]] = hex
        bar.hex:ClearFocus()
        self:SetOption(ns.fields.theme,"Custom",true)
    end
    bar.apply = self:Button(bar,337,0,151,32,"Apply custom",apply)
    bar.hex:SetScript("OnEnterPressed",apply)
end

function UI:BuildDropdown(row)
    local dropdown = self:Frame(row.frame, 272, 1, 216, 30, "DropdownButton")
    row.dropdown = dropdown
    self:Round(dropdown, 0, 0, 216, 30, 10, "panel")
    self:Round(dropdown, 0, 0, 216, 30, 10, "active", "HIGHLIGHT")
    row.value = self:Text(dropdown, 13, 0, 169, 30, "", 14, "ink")
    self:Icon(dropdown, 188, 7, 16, "Down", "soft")
    dropdown.disableSelectionText = true
    dropdown:SetupMenu(function(_, root)
        -- Rows are shared across pages. Bind actions to the field that opened this menu.
        local field = row.field
        if not field or type(field[3][1]) == "boolean" then return end
        if field.fontChoice then
            ns.RefreshFonts(self.opts[field[1]])
            row.value:SetText(ns.OptionLabel(field, ns.Choice(field, self.opts[field[1]])))
        end
        if #field[3] > 15 and root.SetScrollMode then root:SetScrollMode(320) end
        local function selected(value) return self.opts[field[1]] == value end
        local function choose(value)
            if row.field == field and dropdown:IsVisible() then self:SetOption(field, value) end
        end
        for i, value in ipairs(field[3]) do
            root:CreateRadio(ns.OptionLabel(field, i), selected, choose, value)
        end
    end)
end

function UI:BuildPreference(p, y, preview)
    local f = self:Frame(p, 16, y, 488, 32)
    local row = {frame=f,preview=preview}
    row.label = self:Text(f, 4, 0, 235, 32, "", 13)
    row.reset = self:Button(f, 243, 3, 25, 26, "", function() self:SetOption(row.field, row.field.default) end,
        "Reset", "Close")
    row.browse = self:Button(f, 164, 3, 74, 26, "Browse", function()
        self:OpenBrowser(p, row.field.fontChoice and "font" or row.field[1], row.field)
    end)
    self:BuildDropdown(row)
    row.switch = self:Frame(f, 439, 4, 44, 24, "Button")
    row.switch:SetScript("OnClick", function()
        self:SetOption(row.field, not self.opts[row.field[1]])
    end)
    row.switch.fill = self:Round(row.switch, 0, 0, 44, 24, 11, "edge")
    row.knob = self:Icon(row.switch, 3, 3, 18, "Round", "white")
    row.state = self:Text(row.switch, -62, 0, 51, 24, "", 13, "soft", "RIGHT")
    return row
end

function UI:BuildOptions(p)
    p.categories, p.controls = {}, {}
    p.pageKey = p == self.settings and "window" or "game"
    p:SetScript("OnHide",function()
        if p.browser then p.browser:Hide() end
    end)
    local function jump(delta)
        if p.results:IsShown() then
            p.lookupPage = p.lookupPage + delta
            self:Category(p, p.category)
            return
        end
        local first = firstCategory(p.category) + delta*categoriesPerPage
        if ns.groups[first] then self:Category(p,first) end
    end
    -- Share the space between the arrows equally, including the last partial page.
    self:Round(p,16,1,488,34,11,"panel")
    p.prev = self:Button(p,16,1,34,34,"",function() jump(-1) end,"Previous settings","Left")
    p.next = self:Button(p,470,1,34,34,"",function() jump(1) end,"More settings","Right")
    for i, group in ipairs(ns.groups) do
        local first = firstCategory(i)
        local width = 420 / math.min(categoriesPerPage, #ns.groups-first+1)
        p.categories[i] = self:Button(p, 51+(i-first)*width, 4, width-2, 28, group[1], function() self:Category(p, i) end)
    end
    p.results = self:Text(p, 50, 1, 420, 34, "", 13, "text", "CENTER", true)
    p.lookup = self:Edit(p, 16, 41, 218, 31, "Search settings", 80)
    self:Icon(p.lookup, 10, 8, 15, "Find", "soft")
    p.lookup:SetTextInsets(32, 30, 0, 0)
    p.lookup.prompt:ClearAllPoints()
    p.lookup.prompt:SetPoint("TOPLEFT", p.lookup, "TOPLEFT", 32, 0)
    p.lookup.prompt:SetWidth(156)
    p.lookup.changed = function()
        p.lookupPage = 0
        self:Category(p, p.category or savedPage(self,p))
    end
    local function clear()
        p.changedOnly = false
        p.lookup:ClearFocus()
        if p.lookup:GetText() == "" then p.lookup.changed() else p.lookup:SetText("") end
    end
    p.lookup:SetScript("OnEscapePressed", clear)
    p.clear = self:Button(p.lookup, 188, 2, 26, 27, "", clear, "Clear filters", "Close")
    p.clear.icon:ClearAllPoints()
    p.clear.icon:SetPoint("CENTER", p.clear, "CENTER")
    p.clear.icon:SetSize(14, 14)
    p.clear:Hide()
    p.changed = self:Button(p, 240, 41, 84, 31, "Changed", function()
        p.changedOnly = not p.changedOnly
        p.lookup.changed()
    end, "Show settings changed from their defaults")
    p.preview = self:Button(p, 330, 41, 84, 31, "Preview", function() self:OpenBrowser(p,"preview") end)
    p.tools = self:Button(p, 420, 41, 84, 31, "Tools", function(b)
        MenuUtil.CreateContextMenu(b, function(_,root) self:PreferencesMenu(root,p) end)
    end, "Profiles, import, export, undo and reset")
    for i = 1, 6 do
        p.controls[i] = self:BuildPreference(p, 80+(i-1)*32)
    end
    self:BuildColorEditor(p)
    p.example = self:Frame(p,16,309,488,36)
    p.example.samples = {}
    for i,text in ipairs({"Ready to go?", "On my way!"}) do
        local x, out = (i-1)*258, i==2
        p.example.samples[i] = self:Sample(p.example,x,0,230,36,text,out)
    end
    p.resetLook = self:Button(p, 172, 276, 176, 28, "Reset appearance", function() self:ResetAppearance() end)
    p.testToast = self:Button(p, 160, 276, 200, 28, "Test notification", function() self:TestNotification() end)
    p.whatsNew = self:ChangelogButton(p, 398, 276)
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
        self:Category(self.menuSettings, self.menuSettings.category or savedPage(self, self.menuSettings))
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
