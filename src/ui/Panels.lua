local addon, ns = ...
local UI = ns.UI
local sections = ns.settingsSections

function ns.OptionLabel(field, i)
    local value = field[3][i]
    if type(value) == "boolean" then return ns.L(value and "On" or "Off") end
    local label = field[4] and field[4][i] or tostring(value)
    if field.fontChoice and value:match("^file:") then return label end
    return ns.L(label)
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
    if changed.streamer or changed.reactions then ns.ReactionSettingsChanged() end
    if changed.streamer or changed.showTyping or changed.shareTyping then ns.CheckTyping() end
    if changed.showMinimapIcon then self:UpdateMinimapIcon() end
    if changed.streamer or changed.conceal then
        self.revealed = nil
        self.editor.cancel()
        self:RefreshGroupChats()
        if self.opts.streamer then
            self.nameBox:SetText("")
            self:ResetHistorySearch()
            self:ConcealWorkspace()
            if self.library:IsVisible() then self:ShowNotifications() end
            if GameTooltip then GameTooltip:Hide() end
        end
    end
    if visual then
        self:ApplyLook(not changed.size and (changed.layout or changed.sidebarWidth and self.opts.layout=="sidebar"))
    else
        self:ChannelsChanged()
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
    if self.missingFonts then self.missingFonts[key]=nil end
    local refit = (key=="sidebarWidth" or key=="layout") and self.opts.layout=="sidebar"
        and self.frame:GetWidth()<520+self.opts.sidebarWidth
        or key=="layout" and self.opts.layout=="split" and not self.splitVisible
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
    -- The Colors topic reserves its final row for the custom palette editor.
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

local function place(widget, x, y, w, h)
    widget:ClearAllPoints()
    widget:SetPoint("TOPLEFT", widget:GetParent(), "TOPLEFT", x, -y)
    if w then widget:SetSize(w, h) end
end

local function rule(ui, p, role)
    local line = p:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1,1,1,1)
    ui:Color(line, role or "edge")
    return line
end

local function navButton(ui, p, name, icon, action)
    local b = ui:Button(p,0,0,156,32,name,action,name,icon)
    b.fill = ui:Round(b,0,0,156,32,8,"active")
    b.caption:SetJustifyH("LEFT")
    return b
end

local function layoutNav(ui, b, x, y, width, height, selected)
    place(b,x,y,width,height)
    place(b.icon,10,(height-16)/2,16,16)
    place(b.caption,34,0,width-39,height)
    ui:Font(b.caption,12,true)
    b.fill:Fit(width,height)
    for _, part in ipairs(b.fill.parts) do part:SetShown(selected) end
    ui:Style(b,"active",selected and "ink" or "soft")
end

local function buildNavigation(ui, p)
    p.sections, p.topics, p.lastTopic = {}, {}, {}
    p.rail = ui:Frame(p,0,0,176,354)
    p.railShade = ui:Round(p.rail,0,0,176,354,12,"panel")
    for _, part in ipairs(p.railShade.parts) do part:SetAlpha(.2) end
    p.railLine, p.toolsLine = rule(ui,p.rail), rule(ui,p.rail)
    for i, section in ipairs(sections) do
        p.sections[i] = navButton(ui,p.rail,section.name,section.icon,function()
            ui:SettingsTopic(p,i,p.lastTopic[i] or 1)
        end)
        for j = #p.topics+1, #section.topics do
            local b = ui:Button(p,0,0,90,28,"",function() ui:SettingsTopic(p,p.section,j) end)
            for _, part in ipairs(b.fill.parts) do part:Hide() end
            b.mark = rule(ui,b,"accent")
            ui:Font(b.caption,12,true)
            p.topics[j] = b
        end
    end
    p.picker = ui:Button(p,0,0,152,28,"",function(button)
        MenuUtil.CreateContextMenu(button,function(_,root)
            for i, section in ipairs(sections) do
                root:CreateButton(ns.L(section.name),function() ui:SettingsTopic(p,i,p.lastTopic[i] or 1) end)
            end
        end)
    end)
    p.picker.icon = ui:Icon(p.picker,131,7,14,"Down","soft")
    p.picker.caption:SetJustifyH("LEFT")
    ui:Font(p.picker.caption,12,true)
    place(p.picker.caption,8,0,122,28)
    p.heading = ui:Text(p,0,0,270,28,"",19,"text","LEFT",true)
    p.topicLine = rule(ui,p)
    p.tools = navButton(ui,p,"Profiles & tools","Profiles",function(b)
        MenuUtil.CreateContextMenu(b,function(_,root) ui:PreferencesMenu(root,p) end)
    end)
    p.whatsNew = navButton(ui,p,"What's New","Sparkles",function() ui:ShowChangelog() end)
    p.resetSection = ui:Button(p,0,0,120,28,"Reset section",function(b)
        local section = sections[p.section]
        MenuUtil.CreateContextMenu(b,function(_,root)
            root:CreateTitle(ns.L("Reset section") .. " • " .. ns.L(section.name))
            root:CreateButton(ns.L("Confirm"),function() ui:ResetSettingsTopics(section.topics) end)
        end)
    end,"Restore defaults for this section","Reset")
    place(p.resetSection.icon,4,7,14,14)
    place(p.resetSection.caption,22,0,98,28)
    p.resetSection.caption:SetJustifyH("LEFT")
    ui:Font(p.resetSection.caption,12)
    ui:Style(p.resetSection,nil,"soft")
    p.privacy = ui:Text(p,0,0,488,30,"Character history clears at logout or reload.",13,"ink","CENTER")
end

local function buildSearch(ui,p)
    local bar = ui:Frame(p,0,-44,520,44)
    p.header = bar
    p.topLine = rule(ui,p)
    p.brandLine = rule(ui,bar)
    p.brand = ui:Text(bar,117,0,88,44,"Settings",15,"text","LEFT",true)
    p.lookup = ui:Edit(bar,0,6,218,32,"Search settings",80,13)
    p.lookup.border.radius, p.lookup.inside.radius = 9,8
    ui:Icon(p.lookup,10,9,14,"Find","soft")
    p.lookup:SetTextInsets(31,27,0,0)
    place(p.lookup.prompt,31,0)
    ui:Font(p.lookup.prompt,12)
    p.lookup.changed = function()
        p.lookupPage = 0
        ui:RenderSettings(p)
    end
    local function clear()
        p.changedOnly = false
        p.lookup:ClearFocus()
        if p.lookup:GetText() == "" then p.lookup.changed() else p.lookup:SetText("") end
    end
    p.lookup:SetScript("OnEscapePressed",clear)
    p.clearFilters = ui:Button(p,0,0,120,28,"Clear filters",clear)
    ui:Font(p.clearFilters.caption,12,true)
    p.clear = ui:Button(p.lookup,0,3,25,26,"",clear,"Clear filters","Close")
    place(p.clear.icon,6,6,13,13)
    p.changed = ui:Button(bar,0,0,107,32,"Changed",function()
        p.changedOnly = not p.changedOnly
        p.lookup.changed()
    end,"Show settings changed from their defaults")
    ui:Font(p.changed.caption,12,true)
    p.changed.symbol = ui:Icon(p.changed,7,9,14,"Options","soft")
    p.results = ui:Text(p,0,0,400,30,"",13,"text","CENTER",true)
    local function jump(delta)
        p.lookupPage = p.lookupPage + delta
        ui:RenderSettings(p)
    end
    p.prev = ui:Button(p,0,0,32,30,"",function() jump(-1) end,"Previous settings","Left")
    p.next = ui:Button(p,0,0,32,30,"",function() jump(1) end,"More settings","Right")
end

-- Search occupies the old toolbar's action area. Keep Back, the unread
-- badge and minimize available while changing settings in the messenger.
function UI:SettingsHeader()
    local p = self.settings
    local open = p:IsShown()
    local offset = open and p:GetWidth() >= 700 and 90 or 0
    if p.headerOpen==open and p.headerOffset==offset then return end
    p.headerOpen,p.headerOffset = open,offset
    place(self.unread,108+offset,11)
    place(self.back,150+offset,9)
    for _, b in ipairs({self.all,self.alertButton,self.newButton,self.historyButton,self.optionsButton}) do
        b:SetShown(not open)
    end
end

local function layoutHeader(ui,p,w,count)
    local game = p == ui.menuSettings
    local right = w-(game and 16 or 56)
    local wide = w>=700
    local width = math.min(228,right-115-(game and 200 or wide and 325 or 228))
    place(p.topLine,10,0,w-20,1)
    p.header:SetWidth(w)
    place(p.brandLine,105,13,1,18)
    p.brand:SetShown(game or wide)
    p.brandLine:SetShown(game or wide)
    place(p.lookup,right-115-width,6)
    ui:ResizeEdit(p.lookup,width)
    p.lookup.prompt:SetText(ns.L(width<135 and "Search" or "Search settings"))
    p.lookup.prompt:SetWidth(width-34)
    place(p.clear,width-26,3)
    p.clear:SetShown(p.lookup:GetText()~="" or p.changedOnly==true)
    place(p.changed,right-107,6)
    p.changed.symbol:SetShown(count==0)
    place(p.changed.caption,count==0 and 23 or 2,0,count==0 and 80 or 103,32)
    p.changed.caption:SetText(ns.L("Changed") .. (count>0 and "  "..count or ""))
    ui:Style(p.changed,p.changedOnly and "active" or "panel",p.changedOnly and "ink" or "soft")
    ui:Color(p.changed.symbol,p.changedOnly and "ink" or "soft")
end

local function navigation(ui,p,w,h,section,filtered)
    local wide = w>=700
    local rail = wide and math.min(196,math.floor(w*.245)) or 0
    local pad = wide and 19 or 16
    local x,width = rail+pad,w-rail-2*pad
    local top = h>=430 and 16 or 7
    p.rail:SetShown(wide)
    p.heading:SetShown(wide)
    p.picker:SetShown(not wide)
    p.resetSection:SetShown(not filtered)
    if wide then
        local stride = math.min(41, math.floor((h-100)/#sections))
        p.rail:SetSize(rail,h)
        p.railShade:Fit(rail,h)
        place(p.railLine,rail-1,0,1,h-4)
        place(p.toolsLine,16,h-84,rail-32,1)
        for i, b in ipairs(p.sections) do
            layoutNav(ui,b,10,top+(i-1)*stride,rail-20,stride-3,not filtered and i==p.section)
        end
        layoutNav(ui,p.tools,10,h-78,rail-20,33,false)
        layoutNav(ui,p.whatsNew,10,h-44,rail-20,33,false)
        place(p.heading,x,top)
        p.heading:SetText(ns.L(filtered and (p.changedOnly and "Changed settings" or "Search results") or section.name))
    else
        place(p.picker,x,top)
        p.picker.caption:SetText(ns.L(section.name))
        layoutNav(ui,p.tools,x+153,top,105,28,false)
        layoutNav(ui,p.whatsNew,x+258,top,105,28,false)
        p.tools.caption:SetText(ns.L("Tools"))
        p.tools.caption:SetWidth(70)
        place(p.whatsNew.caption,27,0,78,28)
    end
    if wide then p.tools.caption:SetText(ns.L("Profiles & tools")) end
    place(p.resetSection,w-pad-120,top)
    p.clearFilters:SetShown(filtered~=nil)
    place(p.clearFilters,w-pad-120,top)
    local y = top+29
    p.topicLine:SetShown(not filtered)
    local tabHeight = h>=430 and 38 or 28
    place(p.topicLine,x,y+tabHeight-1,width,1)
    local used = 0
    for i, button in ipairs(p.topics) do
        local topic = section.topics[i]
        button:SetShown(not filtered and topic~=nil)
        if not filtered and topic then
            local selected = i == p.topic
            button.caption:SetText(ns.L(topic.name))
            local span = math.min(math.ceil(button.caption:GetUnboundedStringWidth())+6,
                (width-used)/(#section.topics-i+1)+16)
            place(button,x+used,y,span,tabHeight)
            place(button.caption,0,0,span,tabHeight-2)
            place(button.mark,0,tabHeight-2,span,2)
            button.mark:SetShown(selected)
            ui:Color(button.caption,selected and "ink" or "soft")
            used = used+span+18
        end
    end
    return x,width,y+tabHeight+(h>=430 and 14 or 7)
end

local function searchHeader(p,found,x,width,y)
    p.results:SetShown(found~=nil)
    p.prev:SetShown(found and #found>6 or false)
    p.next:SetShown(found and #found>6 or false)
    if not found then return end
    local last = math.max(0,math.ceil(#found/6)-1)
    p.lookupPage = math.max(0,math.min(p.lookupPage or 0,last))
    local summary = #found==0 and ns.L("No matching settings") or
        ns.L(#found==1 and "%d setting" or "%d settings"):format(#found)
    if last>0 then summary = summary.."   •   "..ns.L("Page %d of %d"):format(p.lookupPage+1,last+1) end
    p.results:SetText(summary)
    place(p.results,x+35,y-35,width-70,30)
    place(p.prev,x,y-35)
    place(p.next,x+width-32,y-35)
    p.prev:SetEnabled(p.lookupPage>0)
    p.next:SetEnabled(p.lookupPage<last)
    p.prev:SetAlpha(p.prev:IsEnabled() and 1 or .35)
    p.next:SetAlpha(p.next:IsEnabled() and 1 or .35)
end

function UI:RenderSettings(p)
    p.confirmRetention:Hide()
    if not p.section then p.section,p.topic = ns.LastSettingsTopic(self.store.db,p.pageKey) end
    p.lastTopic[p.section] = p.topic
    local w,h = p:GetWidth(),p:GetHeight()
    local section = sections[p.section]
    local topic = section.topics[p.topic]
    local found,count,themeIndex = ns.SettingsMatches(self.opts,p.lookup:GetText(),p.changedOnly)
    p.themeIndex = themeIndex
    layoutHeader(self,p,w,count)
    local x,width,y = navigation(self,p,w,h,section,found)
    searchHeader(p,found,x,width,y)
    local colors = not found and topic.name=="Colors"
    local sample = not found and (p.section==1 or topic.name=="Messages" or topic.name=="Time" or topic.name=="Privacy")
    local toast = not found and section.name=="Notifications" and topic.name~="Schedule" and topic.name~="Focus"
    local entries = found or topic.rows
    local first = found and p.lookupPage*6 or 0
    local rows = found and 6 or #entries+(colors and 1 or 0)
    local extra = not found and topic.name=="General" and 8 or 0
    local room = h-y-10-extra
    local warning = false
    if self.opts.retention==0 then
        for i=1,6 do
            local entry = entries[first+i]
            if entry and entry[1]==ns.fields.retention then warning = true break end
        end
    end
    if warning then room=room-28 end
    p.preview:SetShown(sample)
    p.info:SetShown(not found and (p.section==4 or p.section==5))
    p.testToast:SetShown(toast)
    if sample then
        local height = math.min(131, math.floor(width/4), room-rows*33-5)
        place(p.preview,x,y)
        self:DrawSettingsPreview(p.preview,width,height)
        y,room = y+height+5,room-height-5
    elseif p.info:IsShown() then
        local infoHeight = math.min(64,room-rows*34-6)
        place(p.info,x,y,width,infoHeight)
        self:DrawSettingsInfo(p,section.name,topic.name,toast)
        place(p.testToast,width-156,(infoHeight-28)/2)
        y,room = y+infoHeight+6,room-infoHeight-6
    end
    local height = math.min(found and 56 or 48, math.floor(room/rows))
    for i, row in ipairs(p.controls) do
        local entry = entries[first+i]
        if entry then
            local size = height+(i==1 and extra or 0)
            local where,location,jump = entry.where
            if where then
                location = ns.L(where.sectionName).."  ›  "..ns.L(where.topicName)
                jump = function() self:SettingsTopic(p,where.section,where.topic) end
            end
            place(row.frame,x,y,width,size)
            self:ShowPreference(row,entry[1],entry[2],width,size,location,jump)
            y = y+size
        else
            self:ShowPreference(row,nil)
        end
    end
    p.custom:SetShown(colors)
    if colors then
        place(p.custom,x+(width-488)/2,y)
        self:ColorEditor(p.custom)
    end
    p.privacy:SetShown(warning)
    place(p.privacy,x,y,width,28)
    if p.browser and p.browser:IsShown() then self:RefreshBrowser(p) end
end

function UI:SettingsTopic(p,section,topic)
    local page = sections[section].topics[topic]
    local db = self.store.db
    if type(db.optionPages)~="table" then db.optionPages={} end
    db.optionPages[p.pageKey] = page.id
    p.section,p.topic,p.lastTopic[section] = section,topic,topic
    p.changedOnly,p.lookupPage = false,0
    p.lookup:ClearFocus()
    if p.lookup:GetText()~="" then p.lookup:SetText("") else self:RenderSettings(p) end
end

function UI:ShowOptions()
    self:Panel(self.settings)
    self:RenderSettings(self.settings)
end

function UI:RefreshOptions()
    for _, p in ipairs({self.settings,self.menuSettings}) do
        if p:IsVisible() then self:RenderSettings(p) end
    end
end

-- Keep the confirmation on the panel that opened it, including game settings
-- when the messenger is minimized. Never switch retention on the first click.
local function buildConfirmation(ui,p)
    local box=ui:Frame(p,0,0,456,140)
    p.confirmRetention=box
    box:ClearAllPoints()
    box:SetPoint("CENTER",p,"CENTER")
    box:SetFrameLevel((p.GetFrameLevel and p:GetFrameLevel() or 0)+50)
    box:EnableMouse(true)
    ui:Round(box,0,0,456,140,14,"panel")
    ui:Text(box,10,8,436,27,"Clear this history at logout or reload?",15,"red","CENTER",true)
    box.summary=ui:Text(box,10,37,436,23,"",13,"text","CENTER")
    ui:Text(box,10,61,436,22,"A private session preserves your saved history.",12,"soft","CENTER")
    box.cancel=ui:Button(box,15,95,110,31,"Cancel",function() box:Hide() end)
    box.private=ui:Button(box,133,95,161,31,"Private session",function()
        box:Hide()
        if not ui.store.private then ui:TogglePrivate() end
    end)
    box.confirm=ui:Button(box,302,95,139,31,"This session",function()
        box:Hide()
        ui:SetOption(ns.fields.retention,0)
    end)
    ui:Style(box.confirm,"base","red")
    box:Hide()
end

function UI:BuildOptions(p)
    p.pageKey = p == self.settings and "window" or "game"
    p.controls = {}
    buildNavigation(self,p)
    buildSearch(self,p)
    self:BuildSettingsPreview(p)
    self:BuildColorEditor(p)
    buildConfirmation(self,p)
    for i=1,6 do p.controls[i] = self:BuildPreference(p,0) end
    p:SetScript("OnHide",function()
        p.confirmRetention:Hide()
        p.lookup:ClearFocus()
        p.custom.hex:ClearFocus()
        if p.browser then p.browser:Hide() end
    end)
    p:SetScript("OnSizeChanged",function()
        if p:IsVisible() then self:RenderSettings(p) end
    end)
end

function UI:RegisterSettings()
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
    local canvas = CreateFrame("Frame",nil,UIParent)
    canvas:Hide()
    local card
    local function resize()
        if not card then return end
        local w = math.max(520,math.min(820,canvas:GetWidth()-12))
        local h = math.max(398,math.min(566,canvas:GetHeight()-32))
        card:SetSize(w,h)
        card.base:Fit(w,h)
        self.menuSettings:SetSize(w,h-44)
    end
    canvas:SetScript("OnSizeChanged",resize)
    canvas:SetScript("OnShow",function()
        if not card then
            card = CreateFrame("Frame",nil,canvas)
            card:SetPoint("TOP",canvas,"TOP",0,-16)
            card.base = self:Round(card,0,0,520,398,17,"base")
            self:Icon(card,12,6,32,"Logo","white")
            self:Text(card,50,0,56,44,addon,17,"text","LEFT",true)
            self.menuSettings = self:Frame(card,0,44,520,354)
            self:BuildOptions(self.menuSettings)
        end
        resize()
        self:RenderSettings(self.menuSettings)
    end)
    local category = Settings.RegisterCanvasLayoutCategory(canvas,addon)
    Settings.RegisterAddOnCategory(category)
    return true
end

function UI:BuildPanels()
    self:BuildCompose()
    self:BuildHistory()
    self:BuildOptions(self.settings)
end
