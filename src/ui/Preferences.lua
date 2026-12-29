local _, ns = ...
local UI = ns.UI

function UI:Sample(parent, x, y, w, h, text, out)
    local f = self:Frame(parent,x,y,w,h)
    local fill = self:Round(f,0,0,w,h,13,self:BubbleRole(out))
    local body = self:Text(f,5,0,w-10,h,text,"message",out and "outgoing" or "incoming","CENTER")
    return {frame=f, fill=fill, body=body, out=out}
end

function UI:ApplySample(sample, w, h)
    self:StyleBubble(sample.fill, sample.body, sample.out, w, h)
end

function UI:PreferencesBusy()
    for _, panel in ipairs({self.settings, self.menuSettings}) do
        if panel.lookup:HasFocus() or panel.custom.hex:HasFocus() or panel.browser and panel.browser:IsVisible() then
            return true
        end
    end
    return false
end

local function copy(t)
    if type(t) ~= "table" then return end
    local result = {}
    for key, value in pairs(t) do result[key] = value end
    return result
end

local layoutKeys = {"window", "launcher", "toastPosition", "size", "custom", "popoutSizes", "launchTexture"}
for i=0,4 do layoutKeys[#layoutKeys+1]="popout"..i end
function UI:RememberAppearance()
    local snapshot = {options={}}
    for _, key in ipairs(layoutKeys) do snapshot[key] = copy(self.store.db[key]) end
    for key, field in pairs(ns.fields) do
        if ns.groups[field.page].visual then snapshot.options[key] = self.opts[key] end
    end
    self.previousAppearance = snapshot
end

-- Validate the whole change before applying anything. Use the same setter as
-- direct menu choices, then redraw once without playing selected sounds.
local function apply(ui, values, visual, snapshot)
    for key, value in pairs(values) do
        if not ns.fields[key] or not ns.Choice(ns.fields[key], value) then return false end
    end
    ui.settingBatch = {}
    for key, value in pairs(values) do
        if ui.opts[key] ~= value then ui:SetOption(ns.fields[key], value, true) end
    end
    local changed = ui.settingBatch
    ui.settingBatch = nil
    if snapshot then
        -- Undo restores the exact split, including a manually narrowed window.
        for _, key in ipairs(layoutKeys) do
            ui.store.db[key] = snapshot[key]
            changed[key] = true
        end
    end
    ui:SettingsChanged(changed, visual)
    return true
end

function UI:UndoAppearance()
    local snapshot = self.previousAppearance
    if not snapshot then return end
    self.previousAppearance = nil
    apply(self, snapshot.options, true, snapshot)
    self:Position(self.frame,"window")
    self:Position(self.launcher,"launcher")
end

-- Topic shortcuts can repeat fields. Batch each distinct setting once,
-- preserving the old option groups' visual and portability semantics.
function UI:ResetSettingsTopics(topics)
    local values, visual, colors = {}, false, false
    for _, topic in ipairs(topics) do
        for _, row in ipairs(topic.rows) do
            for _, field in ipairs(row) do
                values[field[1]] = field.default
                if ns.groups[field.page].visual then visual = true end
                if field == ns.fields.incomingFill then colors = true end
            end
        end
    end
    if visual then
        self:RememberAppearance()
        -- A section can also reset nonvisual fields such as launcher visibility.
        for key, value in pairs(values) do
            if self.opts[key] ~= value then self.previousAppearance.options[key] = self.opts[key] end
        end
    end
    if colors then self.store.db.custom = nil end
    apply(self,values,visual)
end

-- Profiles use the same restricted format as copy/paste. Never enumerate the
-- saved database. Only explicit option choices and custom theme colors travel.
local portable = {}
for key in ([[
    popup sound quiet launcher flash showMinimapIcon clock dates spacing focus enter
    grouped senderNames plainChat bubbleWidth bubbleRadius timeMode timeGap dayStyle linkTips
    frequency alertActive combatAlerts priority toasts toastSeconds toastCorner toastScale
    toastQuiet toastStack toastHover toastDrag dndRaid dndDungeon dndBattleground
    quietHours quietStart quietEnd showStatus classColor classIcon completeNames
    showLevel showClass showZone showGuild showGame pulse navigation
    firstUnread autoExpand wheelZoom doubleClick popoutLimit duplicateGuard preserveUnread replyReminder
]]):gmatch("%S+") do portable[key] = true end

local function allowed(field)
    return field and (ns.groups[field.page].visual or portable[field[1]])
end

local function encode(value)
    return (tostring(value):gsub("([^%w_-])", function(c) return ("%%%02X"):format(c:byte()) end))
end

function UI:ExportSettings()
    local parts = {"iTell1"}
    for _, group in ipairs(ns.groups) do
        for i=2,#group do
            local field = group[i]
            local key = field[1]
            if allowed(field) and ns.Choice(field,self.opts[key]) then
                parts[#parts+1] = key .. "=" .. encode(self.opts[key])
            end
        end
    end
    local colors = self.store.db.custom
    for _, role in ipairs(ns.customRoles) do
        local hex = type(colors) == "table" and colors[role[1]]
        if type(hex) == "string" and hex:match("^%x%x%x%x%x%x$") then
            parts[#parts+1] = "color." .. role[1] .. "=" .. hex
        end
    end
    parts[#parts+1] = "end"
    return table.concat(parts, ";")
end

local function decode(text)
    if type(text) ~= "string" or #text > 16384 then return end
    local body = text:match("^%s*iTell1;(.+);end%s*$")
    if not body then return end
    local values, colors, seen = {}, {}, {}
    for part in (body..";"):gmatch("([^;]*);") do
        local key, encoded = part:match("^([%a][%w%.]*)=([%w%%_-]+)$")
        if not key or seen[key] then return end
        seen[key] = true
        local field = ns.fields[key]
        if allowed(field) then
            -- Compare to known choices directly. Never pass imported paths or
            -- arbitrary text to SetFont, nor execute user-provided Lua.
            for _, choice in ipairs(field[3]) do
                if encode(choice) == encoded then values[key] = choice break end
            end
            if values[key] == nil then return end
        else
            local color = key:match("^color%.(%a+)$")
            if not color or not encoded:match("^%x%x%x%x%x%x$") then return end
            for _, role in ipairs(ns.customRoles) do
                if color == role[1] then colors[color] = encoded break end
            end
            if not colors[color] then return end
        end
    end
    if values.theme and values.typeface then return values, colors end
end

function UI:ImportSettings(text)
    ns.RefreshFonts()
    local values, colors = decode(text)
    if not values then return false, ns.L("Check the settings code and installed fonts.") end
    self:RememberAppearance()
    self.store.db.custom = next(colors) and colors or nil
    return apply(self, values, true)
end

local presetNames = {"Default", "Raiding", "Social", "Minimal", "Streaming"}
local presets = {
    Raiding={compact=true, quiet=true, combatAlerts="summary", popup="safe", toastQuiet=true, frequency=5},
    Social={layout="sidebar", compact=false, scale=110, font=16, previews=true, toastPreview=true, showStatus=true},
    Minimal={layout="tabs", compact=true, launcher="off", shadow=false, border=false, backdrop="solid",
        motion=false, plainChat=true, bubbleStyle="plain", avatarMode="off", spacing=2},
    Streaming={streamer=true, conceal=true, previews=false, toastPreview=false},
}

function UI:ApplyPreset(name)
    local values = presets[name]
    if name == "Default" then
        values = {}
        for key, field in pairs(ns.fields) do
            if allowed(field) then values[key] = field.default end
        end
    end
    if not values then return false end
    if name ~= "Streaming" then self:RememberAppearance() end
    if name == "Default" then self.store.db.custom = nil end
    return apply(self, values, true)
end

local function validName(name)
    return type(name) == "string" and #name <= 40 and name:find("%S") and not name:find("[%c|]")
end

function UI:SaveProfile(name, replace)
    if not validName(name) then return false, ns.L("Use a name of 1–40 bytes without formatting.") end
    local db = self.store.db
    if type(db.settingsProfiles) ~= "table" then db.settingsProfiles = {} end
    if db.settingsProfiles[name] and not replace then return false, ns.L("That profile already exists.") end
    db.settingsProfiles[name] = self:ExportSettings()
    return true
end

function UI:LoadProfile(name)
    local profiles = self.store.db.settingsProfiles
    return self:ImportSettings(type(profiles) == "table" and profiles[name])
end

local function confirm(menu, label, action)
    local child = menu:CreateButton(ns.L(label))
    if child then child:CreateButton(ns.L("Confirm"), action) end
end

function UI:PreferencesMenu(root, panel)
    local tools = panel and root or root:CreateButton(ns.L("Settings tools"))
    if not tools then return end
    local function open(mode)
        if not panel then self:ShowOptions() end
        self:OpenBrowser(panel or self.settings, mode)
    end
    local menu = tools:CreateButton(ns.L("Profiles"))
    if menu then
        if menu.SetScrollMode then menu:SetScrollMode(320) end
        for _, name in ipairs(presetNames) do
            menu:CreateButton(ns.L(name), function() self:ApplyPreset(name) end)
        end
        menu:CreateDivider()
        menu:CreateButton(ns.L("Save new profile"), function() open("save") end)
        local profiles = self.store.db.settingsProfiles
        local names = {}
        if type(profiles) == "table" then
            for name in pairs(profiles) do if validName(name) then names[#names+1] = name end end
        end
        table.sort(names)
        for _, name in ipairs(names) do
            local profile = menu:CreateButton(name)
            profile:CreateButton(ns.L("Apply"), function()
                local ok, reason = self:LoadProfile(name)
                if not ok then print("iTell", reason) end
            end)
            confirm(profile,"Replace",function() self:SaveProfile(name, true) end)
            confirm(profile,"Delete",function() profiles[name] = nil end)
        end
    end
    tools:CreateButton(ns.L("Export settings"), function() open("export") end)
    tools:CreateButton(ns.L("Import settings"), function() open("import") end)
    if panel then
        tools:CreateButton(ns.L("Live preview"), function() open("preview") end)
        tools:CreateButton(ns.L("Changelog"), function() self:ShowChangelog() end)
        tools:CreateButton(ns.L("Reset appearance"), function() self:ResetAppearance() end)
    end
    if self.previousAppearance then
        tools:CreateButton(ns.L("Undo appearance change"), function() self:UndoAppearance() end)
    end
    if panel and not panel.results:IsShown() then
        local topic = ns.settingsSections[panel.section].topics[panel.topic]
        confirm(tools, ns.L("Reset topic") .. " • " .. ns.L(topic.name), function() self:ResetSettingsTopics({topic}) end)
    end
end

local function swatch(shape, hex)
    local r, g, b = tonumber(hex:sub(1,2),16)/255, tonumber(hex:sub(3,4),16)/255, tonumber(hex:sub(5,6),16)/255
    if shape.parts then
        for _, part in ipairs(shape.parts) do part:SetVertexColor(r,g,b) end
    else
        shape:SetTextColor(r,g,b)
    end
end

local function buildGallery(ui, b)
    b.gallery = ui:Frame(b, 16, 46, 488, 252)
    b.cards = {}
    for i=1,6 do
        local card = ui:Button(b.gallery, (i-1)%2*248, math.floor((i-1)/2)*84, 240, 78, "", function(button)
            ui:SetOption(ns.fields.theme, button.key)
        end)
        card.name = ui:Text(card, 12, 4, 219, 21, "", 13, "text", "LEFT", true)
        card.left = ui:Round(card, 10, 27, 118, 21, 7, "panel", "ARTWORK")
        card.leftText = ui:Text(card, 14, 27, 110, 21, "Ready?", 12, "incoming", "CENTER")
        card.right = ui:Round(card, 112, 51, 118, 21, 7, "accent", "ARTWORK")
        card.rightText = ui:Text(card, 116, 51, 110, 21, "On my way!", 12, "outgoing", "CENTER")
        b.cards[i] = card
    end
end

local function drawCard(ui, card, theme)
    card.key = theme
    card.name:SetText((ui.opts.theme == theme and "✓  " or "") .. ns.L(theme))
    swatch(card.fill, ui:Hex("base",theme))
    swatch(card.name, ui:Hex("text",theme))
    swatch(card.left, ui:Hex("panel",theme))
    swatch(card.right, ui:Hex("accent",theme))
    -- Thumbnails show the base palette without per-bubble overrides.
    swatch(card.leftText, theme == "iMessage Light" and "16181d" or "ffffff")
    swatch(card.rightText, "ffffff")
end

local function buildList(ui, b)
    b.list = ui:Frame(b, 16, 43, 488, 258)
    b.query = ui:Edit(b.list,0,0,488,32,"Search",100)
    b.query.changed = function()
        b.page = 0
        if b:IsVisible() then ui:RefreshBrowser(b.panel) end
    end
    b.query:SetScript("OnEscapePressed", function() b:Hide() end)
    b.rows = {}
    for i=1,5 do
        local row = ui:Button(b.list,0,38+(i-1)*44,488,40,"",function(button)
            if b.mode == "sound" then ui:Sound(button.key)
            else ui:SetOption(b.field, button.key) end
        end)
        row.name = ui:Text(row,12,0,198,40,"",13)
        row.sample = ui:Text(row,216,0,260,40,"",15,"ink")
        b.rows[i] = row
    end
end

local function drawChoice(ui, b, row, index)
    local field = b.field
    local key = field[3][index]
    row.key = key
    row.name:SetText(ns.OptionLabel(field,index))
    local current = key == ui.opts[field[1]]
    ui:Style(row,current and "active" or "panel")
    ui:Color(row.name, current and "ink" or "text")
    if b.mode == "sound" then
        ui:Font(row.sample,13)
        row.sample:SetText(ns.L(key == "off" and "No extra sound" or "Click to preview"))
        row:SetEnabled(key ~= "off")
    else
        local actual = key == "inherit" and ui.opts.typeface or key
        local ok = ui:TryFace(row.sample, actual, 16)
        row.sample:SetText(ns.L(ok and "Meet at the inn?  12:30" or "Font unavailable"))
        row:SetEnabled(ok)
    end
end

local function drawChoices(ui, b)
    local gallery = b.mode == "theme"
    local controls = gallery and b.cards or b.rows
    local query = gallery and "" or b.query:GetText():lower()
    local matches = {}
    for i in ipairs(b.field[3]) do
        if ns.OptionLabel(b.field,i):lower():find(query,1,true) then matches[#matches+1] = i end
    end
    local last = math.max(0,math.ceil(#matches/#controls)-1)
    b.page = math.max(0,math.min(b.page,last))
    b.prev:SetEnabled(b.page>0)
    b.next:SetEnabled(b.page<last)
    b.info:SetText(#matches == 0 and ns.L("No matches") or ns.L("Page %d of %d"):format(b.page+1,last+1))
    for i, item in ipairs(controls) do
        local index = matches[b.page*#controls+i]
        item:SetShown(index ~= nil)
        if index then
            if gallery then drawCard(ui,item,b.field[3][index])
            else drawChoice(ui,b,item,index) end
        end
    end
end

local function buildTransfer(ui, b)
    b.transfer = ui:Frame(b,16,54,488,232)
    b.instructions = ui:Text(b.transfer,0,0,488,33,"",14,"text","CENTER")
    b.box = ui:Edit(b.transfer,0,43,488,38,"",16384)
    b.note = ui:Text(b.transfer,0,94,488,28,"",12,"soft","CENTER")
    b.error = ui:Text(b.transfer,0,128,488,28,"",13,"red","CENTER")
    local function submit()
        local ok, reason = true
        if b.mode == "import" then ok, reason = ui:ImportSettings(b.box:GetText())
        elseif b.mode == "save" then ok, reason = ui:SaveProfile(b.box:GetText()) end
        if ok then b:Hide() else b.error:SetText(reason) end
    end
    b.submit = ui:Button(b.transfer,149,175,190,34,"",submit)
    ui:Style(b.submit,"accent","white")
    b.box:SetScript("OnEnterPressed", submit)
    b.box:SetScript("OnEscapePressed", function() b:Hide() end)
    b:SetScript("OnHide",function()
        b.shade:Hide()
        b.box:ClearFocus()
        b.query:ClearFocus()
        b.box:SetText("")
    end)
end

local function prepareTransfer(ui, b)
    local saving, exporting = b.mode == "save", b.mode == "export"
    b.instructions:SetText(ns.L(saving and "Name this character’s settings profile" or exporting and
        "Copy with Ctrl+C, then import on your other character." or "Paste an iTell settings code with Ctrl+V."))
    b.note:SetText(ns.L("Includes appearance and preferences. Chat and contacts stay private."))
    b.error:SetText("")
    b.submit.caption:SetText(ns.L(saving and "Save profile" or exporting and "Done" or "Apply settings"))
    b.box:SetMaxBytes(saving and 40 or 16384)
    b.box:SetText(exporting and ui:ExportSettings() or "")
    b.box:SetFocus()
    if exporting then b.box:HighlightText() end
end

local function moveSample(widget, parent, x, y)
    widget:ClearAllPoints()
    widget:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
end

-- This miniature sidebar never binds to a live thread or social roster.
local function buildSidebarSample(ui, scene)
    local side = ui:Frame(scene,12,10,132,158)
    scene.sidebar = side
    side.channels = ui:Frame(side,0,0,104,56)
    side.railIcon = ui:Icon(side,9,3,20,"Contacts","ink")
    side.pins = ui:Text(side,0,56,132,14,"Pins & favorites",11,"ink","LEFT",true)
    side.chats = ui:Text(side,0,109,132,16,"Whispers",11,"ink","LEFT",true)
    side.entries = {}
    for i, name in ipairs({"Mira", "Fen", "Rook", "Lark"}) do
        local tile = i<=3
        local row = ui:Frame(side,0,0,32,30)
        row.avatar = ui:Frame(row,0,0,24,24)
        ui:Icon(row.avatar,0,0,24,"Round",i==1 and "accent" or "panel")
        row.initial = ui:Text(row.avatar,0,0,24,24,"",11,i==1 and "white" or "ink","CENTER",true)
        row.name = ui:Text(row,0,0,32,tile and 14 or 16,"",11,i==1 and "ink" or "text",tile and "CENTER" or "LEFT",true)
        row.sampleName = name
        if not tile then
            row.detail = ui:Text(row,30,16,100,15,"On my way!",11,"soft")
        end
        side.entries[i] = row
    end
    side.badge = ui:Frame(side.entries[2].avatar,16,-3,14,14)
    ui:Icon(side.badge,0,0,14,"Round","badge")
    ui:Text(side.badge,0,0,14,14,"2",10,"badgeText","CENTER",true)
end

local function drawSidebarSample(side, opts)
    local rail, compact = opts.sidebarRail, opts.sidebarCompact
    local width = math.floor((rail and 64 or opts.sidebarWidth)*.6)
    local tile = math.floor(width/3)
    side:SetWidth(width)
    side.channels:SetShown(not rail)
    side.railIcon:SetShown(rail)
    for _, heading in ipairs({side.pins,side.chats}) do
        heading:SetWidth(width)
        heading:SetShown(not rail)
    end
    for i,row in ipairs(side.entries) do
        local name = opts.streamer and tostring(i) or row.sampleName
        row.initial:SetText(name:sub(1,1))
        row.name:SetText(name)
        row.name:SetShown(not rail)
        if row.detail then row.detail:SetShown(not rail and not compact and opts.previews and not opts.streamer) end
        if rail then
            moveSample(row,side,0,30+(i-1)*32)
            row:SetSize(width,30)
            moveSample(row.avatar,row,(width-24)/2,3)
        elseif i<=3 then
            moveSample(row,side,(i-1)*tile,70)
            row:SetSize(tile,38)
            moveSample(row.avatar,row,(tile-24)/2,0)
            moveSample(row.name,row,0,24)
            row.name:SetWidth(tile)
        else
            local height = compact and 26 or 34
            moveSample(row,side,0,125)
            row:SetSize(width,height)
            moveSample(row.avatar,row,0,(height-24)/2)
            moveSample(row.name,row,30,row.detail:IsShown() and 0 or (height-16)/2)
            row.name:SetWidth(width-30)
            row.detail:SetWidth(width-30)
        end
    end
    return width
end

local function buildChannelSamples(ui, scene)
    local side = scene.sidebar.channels
    local split = ui:Frame(scene,12,10,204,158)
    scene.split = split
    scene.whispers = ui:Text(scene,226,10,180,29,"Whispers",13,"ink","LEFT",true)
    for i,id in ipairs(ns.channelIDs) do
        local label = ui:ChannelLabel(id)
        side[id] = ui:Text(side,0,(i-1)*14,104,14,label,11,"text")
        -- Wrap the four sample tabs to keep translated names legible in the miniature.
        local x, y = (i-1)%2*96, math.floor((i-1)/2)*20
        if id=="RAID" then ui:Round(split,x+2,y,92,20,8,"active") end
        split[id] = ui:Text(split,x,y,96,20,label,11,"text","CENTER",id=="RAID")
    end
    local divider = split:CreateTexture(nil,"ARTWORK")
    divider:SetPoint("TOPRIGHT",split,"TOPRIGHT")
    divider:SetSize(1,158)
    divider:SetColorTexture(1,1,1)
    ui:Color(divider,"edge")
    ui:Text(split,0,42,185,23,"",12,"soft"):SetText(ns.L("%d players"):format(40))
    split.left = ui:Sample(split,0,70,126,36,"Ready?",false)
    split.right = ui:Sample(split,68,114,126,36,"Yes!",true)
end

local function buildPreview(ui, b)
    local scene = ui:Frame(b,16,48,488,206)
    b.scene = scene
    scene.bg = ui:Round(scene,0,0,488,206,13,"base")
    buildSidebarSample(ui,scene)
    buildChannelSamples(ui,scene)
    scene.tabs = {}
    for i, name in ipairs({"Mira", "Fen", "Rook", "Lark", "Tess", "Ash"}) do
        local f = ui:Frame(scene,0,0,60,29)
        f.fill = ui:Round(f,0,0,60,29,8,i==1 and "accent" or "panel")
        f.name = ui:Text(f,0,0,60,29,name,13,i==1 and "white" or "text","CENTER",true)
        ui:Font(f.name,13,true,"tab")
        scene.tabs[i] = f
    end
    scene.badge = ui:Frame(scene,269,14,24,22)
    ui:Round(scene.badge,0,0,24,22,9,"badge")
    ui:Text(scene.badge,0,0,24,22,"2",12,"badgeText","CENTER",true)
    scene.contact = ui:Text(scene,16,49,230,23,"Mira Vale",14,"ink")
    ui:Font(scene.contact,14,false,"contact")
    scene.avatar = ui:Frame(scene,14,84,28,28)
    ui:Round(scene.avatar,0,0,28,28,13,"active")
    scene.initials = ui:Text(scene.avatar,0,0,28,28,"MV",11,"ink","CENTER",true)
    scene.class = scene.avatar:CreateTexture(nil,"ARTWORK")
    scene.class:SetAllPoints(scene.avatar)
    scene.left = ui:Sample(scene,50,80,202,36,"Meet at the inn?",false)
    scene.time = ui:Text(scene,262,80,84,36,"12:30",11,"soft")
    ui:Font(scene.time,11,false,"time")
    scene.right = ui:Sample(scene,269,125,202,36,"On my way!",true)
    scene.icon = ui:Icon(scene,434,9,28,"Chat","accent")
    scene.hint = ui:Text(scene,15,171,458,24,"Sample conversation",12,"soft","CENTER")
    b.selector = ui:BuildPreference(b,262,true)
    b.fields = {}
    for _, group in ipairs(ns.groups) do
        if group.visual then
            for i=2,#group do b.fields[#b.fields+1] = group[i] end
        end
    end
end

local function drawPreview(ui, b)
    local opts, scene = ui.opts, b.scene
    local field = b.fields[b.page+1]
    ui:Backdrop(scene,488,206)
    local sidebar, split, tabs = opts.layout == "sidebar", opts.layout == "split", opts.layout == "tabs"
    scene.sidebar:SetShown(sidebar)
    scene.split:SetShown(split)
    scene.whispers:SetShown(split)
    scene.badge:SetShown(tabs)
    if split then
        ui:ApplySample(scene.split.left,126,36)
        ui:ApplySample(scene.split.right,126,36)
        moveSample(scene.split.right.frame,scene.split,opts.plainChat and 0 or 68,106+opts.spacing)
    end
    for _,id in ipairs(ns.channelIDs) do
        local r,g,b = ui:ChannelColor(id)
        scene.sidebar.channels[id]:SetTextColor(r,g,b)
        scene.split[id]:SetTextColor(r,g,b)
    end
    local width = math.floor(400/opts.tabCount)-5
    for i, tab in ipairs(scene.tabs) do
        tab:SetShown(tabs and i<=opts.tabCount)
        moveSample(tab,scene,12+(i-1)*(width+5),10)
        tab:SetWidth(width)
        tab.fill:Fit(width,29)
        tab.name:SetWidth(width-(i==2 and 22 or 0))
    end
    moveSample(scene.badge,scene.tabs[2],width-25,4)
    local margin = sidebar and drawSidebarSample(scene.sidebar,opts)+27 or split and 226 or 16
    moveSample(scene.contact,scene,margin,47)
    ui:Color(scene.contact,opts.classAccent and "ink" or "text")
    moveSample(scene.avatar,scene,margin,84)
    scene.avatar:SetShown(opts.avatarMode ~= "off")
    local coords = opts.avatarMode == "class" and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS.MAGE
    scene.initials:SetShown(not coords)
    scene.class:SetShown(coords ~= nil and coords ~= false)
    if coords then
        scene.class:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
        scene.class:SetTexCoord(unpack(coords))
    end
    local x = margin + (opts.avatarMode ~= "off" and 34 or 0)
    local limit = opts.clock=="off" and 472 or 472-scene.time:GetWidth()-10
    local w = math.min(240, limit-x, math.floor((488-x)*opts.bubbleWidth/100))
    scene.left.body:SetText(ns.L("Meet at the inn?"))
    if scene.left.body:GetUnboundedStringWidth()>w-10 then scene.left.body:SetText(ns.L("Ready?")) end
    for _, sample in ipairs({scene.left, scene.right}) do
        sample.frame:SetWidth(w)
        sample.body:SetWidth(w-10)
        ui:ApplySample(sample,w,36)
    end
    moveSample(scene.left.frame,scene,x,80)
    moveSample(scene.right.frame,scene,opts.plainChat and x or 472-w,116+opts.spacing)
    moveSample(scene.time,scene,x+w+10,80)
    scene.time:SetShown(opts.clock ~= "off")
    scene.time:SetText(opts.clock == "12h" and "12:30 PM" or "12:30")
    ui:LauncherTexture(scene.icon)
    ui:Color(scene.icon,(opts.launchStyle=="Custom" or opts.launchStyle=="Logo") and "white" or "accent")
    scene.icon:SetSize(opts.buttonSize*.65,opts.buttonSize*.65)
    scene.icon:SetShown(opts.launcher ~= "off")
    ui:ShowPreference(b.selector,field)
    b.info:SetText(ns.L(ns.groups[field.page][1]) .. "    " .. (b.page+1) .. " / " .. #b.fields)
    b.prev:Enable()
    b.next:Enable()
end

local titles = {font="Browse fonts", sound="Listen without changing your sound", theme="Theme gallery",
    export="Export settings", import="Import settings", save="Save profile", preview="Live preview"}

function UI:RefreshBrowser(panel)
    local b = panel.browser
    local choices = b.mode == "font" or b.mode == "theme" or b.mode == "sound"
    b.title:SetText(ns.L(titles[b.mode]))
    b.gallery:SetShown(b.mode == "theme")
    b.list:SetShown(b.mode == "font" or b.mode == "sound")
    b.scene:SetShown(b.mode == "preview")
    b.selector.frame:SetShown(b.mode == "preview")
    b.transfer:SetShown(not choices and b.mode ~= "preview")
    b.prev:SetShown(choices or b.mode == "preview")
    b.next:SetShown(choices or b.mode == "preview")
    b.info:SetShown(choices or b.mode == "preview")
    if choices then drawChoices(self,b)
    elseif b.mode == "preview" then drawPreview(self,b) end
end

function UI:BuildBrowser(panel)
    -- The browser is smaller than wide settings panels. Block clicks through
    -- the exposed margins while a gallery or transfer dialog is open.
    local shade = CreateFrame("Button",nil,panel)
    shade:SetAllPoints(panel)
    shade:SetFrameLevel((panel.GetFrameLevel and panel:GetFrameLevel() or 0)+19)
    local tint = shade:CreateTexture(nil,"BACKGROUND")
    tint:SetAllPoints(shade)
    tint:SetColorTexture(0,0,0,.42)
    shade:Hide()
    local b = self:Frame(panel,0,0,520,354)
    b:ClearAllPoints()
    b:SetPoint("CENTER", panel, "CENTER")
    shade:SetScript("OnClick",function() b:Hide() end)
    b:SetScript("OnShow",function() shade:Show() end)
    b.shade = shade
    panel.browser, b.panel = b, panel
    b:Hide()
    b:SetFrameLevel((panel.GetFrameLevel and panel:GetFrameLevel() or 0)+20)
    b:EnableMouse(true)
    self:Round(b,0,0,520,354,14,"panel")
    b.title = self:Text(b,16,6,385,32,"",16,"text","LEFT",true)
    b.close = self:Button(b,418,6,86,32,"Done",function() b:Hide() end)
    self:Style(b.close,"accent","white")
    buildGallery(self,b)
    buildList(self,b)
    buildTransfer(self,b)
    buildPreview(self,b)
    local function turn(delta)
        b.page = b.page + delta
        if b.mode == "preview" then b.page = b.page % #b.fields end
        self:RefreshBrowser(panel)
    end
    b.prev = self:Button(b,16,308,32,31,"",function() turn(-1) end,"Previous","Left")
    b.next = self:Button(b,472,308,32,31,"",function() turn(1) end,"Next","Right")
    b.info = self:Text(b,54,308,412,31,"",13,"soft","CENTER")
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel",function(_,d) if not b.transfer:IsShown() then turn(-d) end end)
end

function UI:OpenBrowser(panel, mode, field)
    if not panel.browser then self:BuildBrowser(panel) end
    local b = panel.browser
    b:Hide()
    panel.lookup:ClearFocus()
    panel.custom.hex:ClearFocus()
    b.mode, b.field, b.page = mode, field, 0
    b.query:SetText("")
    if mode == "font" then ns.RefreshFonts() end
    if mode == "theme" and panel.themeIndex then
        b.page = math.floor((panel.themeIndex-1)/#b.cards)
    elseif mode == "preview" then
        for i, entry in ipairs(b.fields) do
            if entry == panel.controls[1].field then b.page = i-1 break end
        end
    end
    b:Show()
    self:RefreshBrowser(panel)
    if b.transfer:IsShown() then prepareTransfer(self,b)
    elseif b.list:IsShown() then b.query:SetFocus() end
end
