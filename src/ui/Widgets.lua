local addon, ns = ...
local UI = {}
ns.UI = UI

local media = "Interface\\AddOns\\" .. addon .. "\\media\\"
local fonts, textures = media .. "fonts\\", media .. "textures\\"
local faces = {
    open = fonts .. "OpenSans-Regular.ttf",
    semibold = fonts .. "OpenSans-SemiBold.ttf",
    liberation = fonts .. "LiberationSans-Regular.ttf",
    game = STANDARD_TEXT_FONT,
    chat = (ChatFontNormal and ChatFontNormal:GetFont()) or STANDARD_TEXT_FONT,
}

-- WoW exposes font objects, often dozens of sizes and styles for the same
-- file. Also check for stock files that no current widget is using.
local stock = {
    ["FRIZQT__.TTF"]="Friz Quadrata TT", ["ARIALN.TTF"]="Arial Narrow",
    ["MORPHEUS.TTF"]="Morpheus", ["SKURRI.TTF"]="Skurri", ["NIM_____.ttf"]="Nimrod MT",
    ["FRIZQT___CYR.TTF"]="Friz Quadrata Cyrillic", ["MORPHEUS_CYR.TTF"]="Morpheus Cyrillic",
    ["SKURRI_CYR.TTF"]="Skurri Cyrillic", ["2002.TTF"]="2002", ["2002B.TTF"]="2002 Bold",
    ["K_Damage.TTF"]="YDIWingsM", ["K_Pagetext.TTF"]="MoK",
    ["ARHei.ttf"]="AR CrystalzcuheiGBK Demibold", ["ARKai_T.ttf"]="AR ZhongkaiGBK Medium",
    ["ARKai_C.ttf"]="AR ZhongkaiGBK Medium (Combat)", ["bHEI00M.ttf"]="AR Heiti2 Medium B5",
    ["bHEI01B.ttf"]="AR Heiti2 Bold B5", ["bKAI00M.ttf"]="AR Kaiti Medium B5",
    ["bLEI00D.ttf"]="AR Leisu Demi B5", ["arheiuhk_bd.TTF"]="AR HeiUHK BD",
}

local function fileKey(path)
    return "file:" .. path:lower():gsub("[/\\]+", "\\")
end

local stockNames = {}
for file, label in pairs(stock) do stockNames[fileKey("Fonts\\" .. file)] = label end

local alphabets = {"roman", "russian", "korean", "simplifiedchinese", "traditionalchinese"}
local function gameFonts(add)
    local known = C_UIFileAsset and C_UIFileAsset.IsKnownFile
    for file in pairs(stock) do
        local path = "Fonts\\" .. file
        if ns.Read(known, path) then add(path) end
    end
    add(UNIT_NAME_FONT)
    add(DAMAGE_TEXT_FONT)
    local objects = ns.Read(GetFonts)
    if type(objects) ~= "table" then return end
    for _, name in ipairs(objects) do
        local object = type(name) == "string" and _G[name] or name
        if type(object) ~= "table" or not object.GetFont then
            local info = ns.Read(GetFontInfo, name)
            object = type(info) == "table" and info.fontObject
        end
        if type(object) == "table" then add(ns.Read(object.GetFont, object)) end
        if type(object) == "table" and object.GetFontObjectForAlphabet then
            for _, alphabet in ipairs(alphabets) do
                local member = ns.Read(object.GetFontObjectForAlphabet, object, alphabet)
                if type(member) == "table" then add(ns.Read(member.GetFont, member)) end
            end
        end
    end
end

local function sharedFonts(add)
    local lib = ns.Read(LibStub, "LibSharedMedia-3.0", true)
    local shared = type(lib) == "table" and ns.Read(lib.HashTable, lib, "font")
    if type(shared) ~= "table" then return end
    -- Sort a copy so aliases for one file always resolve to the same name.
    local names = {}
    for name in pairs(shared) do
        if type(name) == "string" then names[#names+1] = name end
    end
    table.sort(names)
    for _, name in ipairs(names) do
        local label = name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        if label:find("[%c|]") or not label:find("%S") then label = nil end
        add(shared[name], label)
    end
end

local typeface = ns.fields.typeface
local fixed = #typeface[3]
function ns.RefreshFonts(selected)
    local keys, labels = typeface[3], typeface[4]
    local keepPath, keepLabel
    for i = #keys, fixed+1, -1 do
        if keys[i] == selected then keepPath, keepLabel = faces[selected], labels[i] end
        faces[keys[i]], keys[i], labels[i] = nil, nil, nil
    end
    local files, names, extra = {}, {}, {}
    for i = 1, fixed do
        names[labels[i]:lower()] = true
        -- Game UI and Game chat are roles. Allow choosing their current
        -- files by name too, independently of future changes to those roles.
        if keys[i] ~= "game" and keys[i] ~= "chat" then files[fileKey(faces[keys[i]])] = true end
    end
    local function add(path, label)
        if type(path) ~= "string" or files[path] or path:find("[%c|]") then return end
        -- Most members of WoW's font families repeat a handful of paths.
        files[path] = true
        local key = fileKey(path)
        if files[key] or not key:match("%.[ot]t[fc]$") then return end
        local stem = path:match("([^/\\]+)%.[^.]+$")
        if not stem or not stem:find("%S") then return end
        files[key] = true
        extra[#extra+1] = {key=key, path=path, label=stockNames[key] or label or stem}
    end
    sharedFonts(add)
    gameFonts(add)
    -- A temporary lookup failure must not invalidate a font already in use.
    add(keepPath, keepLabel)
    table.sort(extra, function(a, b)
        local x, y = a.label:lower(), b.label:lower()
        return x < y or x == y and a.key < b.key
    end)
    for _, face in ipairs(extra) do
        local label, n = face.label, 1
        while names[label:lower()] do
            n = n+1
            label = face.label .. " (" .. n .. ")"
        end
        names[label:lower()] = true
        keys[#keys+1], labels[#labels+1] = face.key, label
        faces[face.key] = face.path
    end
end

-- Remember each label's role so switching fonts also updates hidden panels.
function UI:Font(object, size, emphasis)
    object.iTellSize, object.iTellEmphasis = size, emphasis
    local path = faces[self.opts.typeface]
    if emphasis and self.opts.typeface == "open" then path = faces.semibold end
    local height = size == "message" and self.opts.font or size
    local ok, loaded = pcall(object.SetFont, object, path, height, "")
    if not ok or loaded == false or (loaded == nil and not object:GetFont()) then
        object:SetFont(STANDARD_TEXT_FONT, height, "")
        self.retryFont = true
    end
end

local themes = {
    ["iMessage Blue"] = { accent="007AFF", ink="65b1ff", base="111317", panel="25282f", active="132f50" },
    Lagoon = { accent="008580", ink="62e3d6", base="0c181f", panel="1b343d", active="16464a" },
    Ember = { accent="c34b16", ink="ffb586", base="201619", panel="392528", active="5a3125" },
    Orchid = { accent="a33bc6", ink="e6aeff", base="1c1124", panel="35243e", active="502661" },
    ["iMessage Dark"] = {accent="007aff", ink="87c1ff", base="020306", panel="1d1d20", active="0e3156"},
    ["iMessage Light"] = {accent="007aff", ink="004f9e", base="ffffff", panel="e9eaf0", active="d7eaff",
        text="131722", soft="495163", edge="b2bac9", red="ac172e", incoming="16181d"},
    Midnight = {accent="2556da", ink="97bfff", base="091328", panel="192747", active="203a69"},
    Emerald = {accent="08754c", ink="7beba9", base="071c16", panel="16392f", active="16513d"},
    Crimson = {accent="b81e43", ink="ff879d", base="171012", panel="382127", active="561831"},
    Rose = {accent="bd2d71", ink="ffb5da", base="1a131e", panel="392639", active="531b40"},
    Graphite = {accent="505764", ink="eeeeef", base="151518", panel="292b30", active="44464c"},
    ["WoW Classic"] = {accent="8b571c", ink="ffd271", base="1f160e", panel="3b2c20", active="50351a"},
}
local neutrals = {white="ffffff", text="f2f4fa", soft="a4adbe", edge="343841", red="ff9292",
    incoming="ffffff", outgoing="ffffff", shadow="000000"}
local palette = {White="ffffff", Charcoal="25282f", Blue="007aff", Sky="62c1ff", Teal="008580",
    Green="128552", Amber="ffc35b", Rose="d4517d", Purple="9a42cf", Black="000000"}

function UI:BubbleRole(out)
    if out then return self.opts.outgoingFill == "Theme" and "accent" or "outgoingFill" end
    return self.opts.incomingFill == "Theme" and "panel" or "incomingFill"
end

function UI:Hex(role)
    local choice = self.opts.theme
    local theme = themes[choice] or themes["iMessage Blue"]
    if choice == "Custom" then
        local custom = self.store.db.custom
        local hex = type(custom) == "table" and custom[role]
        if type(hex) == "string" and hex:match("^%x%x%x%x%x%x$") then return hex end
    elseif choice == "Class Color" and (role == "accent" or role == "ink") and UnitClass then
        local _, class = UnitClass("player")
        local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if c then
            local factor = role == "accent" and .74 or 1
            return ("%02x%02x%02x"):format(c.r*255*factor,c.g*255*factor,c.b*255*factor)
        end
    end
    if palette[self.opts[role]] then return palette[self.opts[role]] end
    if role == "badge" then return self:Hex("accent") end
    if role == "badgeText" then
        local hex = self:Hex("badge")
        local brightness = tonumber(hex:sub(1,2),16)*.30 + tonumber(hex:sub(3,4),16)*.59 + tonumber(hex:sub(5,6),16)*.11
        return brightness > 145 and "111317" or "ffffff"
    end
    if role == "incomingFill" then return self:Hex("panel") end
    if role == "outgoingFill" then return self:Hex("accent") end
    return theme[role] or neutrals[role]
end

function UI:Color(object, role)
    local hex = self:Hex(role)
    local r, g, b = tonumber(hex:sub(1,2),16)/255, tonumber(hex:sub(3,4),16)/255, tonumber(hex:sub(5,6),16)/255
    if object.parts then
        local alpha = role == "base" and self.opts.opacity / 100 or 1
        for _, part in ipairs(object.parts) do part:SetVertexColor(r, g, b, alpha) end
    elseif object.SetVertexColor then
        object:SetVertexColor(r, g, b)
    else
        object:SetTextColor(r, g, b)
    end
    object.iTellRole = role
    self.colors[object] = role
end

local function place(obj, parent, x, y, w, h)
    obj:SetSize(w, h)
    obj:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    return obj
end

function UI:Frame(parent, x, y, w, h, kind)
    return place(CreateFrame(kind or "Frame", nil, parent), parent, x, y, w, h)
end

function UI:Icon(parent, x, y, size, file, role)
    local icon = place(parent:CreateTexture(nil, "ARTWORK"), parent, x, y, size, size)
    icon:SetTexture(textures .. file .. ".tga")
    self:Color(icon, role or "text")
    return icon
end

-- Three strips and four quadrants of a white disk give a fixed radius at any width.
local function fit(shape, width, height)
    local r, p = shape.radius, shape.parts
    if shape.previousRadius ~= r then
        p[1]:SetPoint("TOPLEFT",shape.parent,"TOPLEFT",shape.x+r,-shape.y)
        p[2]:SetPoint("TOPLEFT",shape.parent,"TOPLEFT",shape.x,-shape.y-r)
        for i=4,7 do p[i]:SetSize(r,r) end
        shape.previousRadius = r
    end
    p[1]:SetSize(width - 2*r, height)
    p[2]:SetSize(r, height - 2*r)
    p[3]:SetSize(r, height - 2*r)
    p[3]:SetPoint("TOPLEFT", shape.parent, "TOPLEFT", shape.x+width-r, -shape.y-r)
    for i = 0, 3 do
        local x = i % 2 == 0 and 0 or width-r
        local y = i < 2 and 0 or height-r
        p[i+4]:SetPoint("TOPLEFT", shape.parent, "TOPLEFT", shape.x+x, -shape.y-y)
    end
end

function UI:Round(parent, x, y, w, h, radius, role, layer)
    local s = {parent=parent, x=x, y=y, radius=radius, parts={}, Fit=fit}
    for i = 1, 7 do
        local p = parent:CreateTexture(nil, layer or "BACKGROUND")
        if i <= 3 then
            p:SetColorTexture(1, 1, 1, 1)
        else
            local u, v = i % 2 == 0 and 0 or 0.5, i < 6 and 0 or 0.5
            p:SetTexture(textures .. "Round.tga")
            p:SetTexCoord(u, u+0.5, v, v+0.5)
        end
        s.parts[i] = p
    end
    s:Fit(w, h)
    self:Color(s, role)
    return s
end

function UI:Text(parent, x, y, w, h, text, size, role, align, emphasis)
    local label = place(parent:CreateFontString(nil, "OVERLAY"), parent, x, y, w, h)
    self:Font(label, size or 13, emphasis)
    label:SetJustifyH(align or "LEFT")
    label:SetWordWrap(false)
    label:SetText(ns.L(text))
    self:Color(label, role or "text")
    return label
end

function UI:Style(b, bg, fg)
    if b.fill then self:Color(b.fill, bg or "panel") end
    self:Color(b.caption, fg or "text")
    if b.icon then self:Color(b.icon, fg or "text") end
end

function UI:Button(parent, x, y, w, h, label, click, hint, icon)
    local b = self:Frame(parent, x, y, w, h, "Button")
    if not icon then b.fill = self:Round(b, 0, 0, w, h, math.min(9, math.floor(h/2)-1), "panel") end
    b.caption = self:Text(b, 3, 0, w-6, h, label, 13, "text", "CENTER", true)
    if icon then b.icon = self:Icon(b, (w-18)/2, (h-18)/2, 18, icon, "soft") end
    b.hint = ns.L(hint)
    b:SetScript("OnClick", click)
    b:SetScript("OnEnter", function(button)
        if button.icon then button.icon:SetVertexColor(1, 1, 1) end
        if button.fill then button.caption:SetAlpha(0.74) end
        if button.hint and GameTooltip then
            GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
            GameTooltip:SetText(button.hint, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(button)
        if button.icon then self:Color(button.icon, button.icon.iTellRole) end
        button.caption:SetAlpha(1)
        if GameTooltip and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
    end)
    return b
end

function UI:Edit(parent, x, y, w, h, placeholder, limit, size)
    local box = self:Frame(parent, x, y, w, h, "EditBox")
    local border = self:Round(box, 0, 0, w, h, 15, "edge")
    local prompt = self:Text(box, 14, 0, w-28, h, placeholder, 13, "soft")
    box.border, box.prompt = border, prompt
    box.inside = self:Round(box, 1, 1, w-2, h-2, 14, "panel", "BORDER")
    box:SetAutoFocus(false)
    self:Font(box, size or 14)
    box:SetTextInsets(14, 14, 0, 0)
    box:SetMaxBytes(limit)
    box:SetAltArrowKeyMode(false)
    self:Color(box, "text")
    box:SetScript("OnEditFocusGained", function() self:Color(border, "accent") end)
    box:SetScript("OnEditFocusLost", function() self:Color(border, "edge") end)
    box:SetScript("OnEscapePressed", function(edit) edit:ClearFocus() end)
    box:SetScript("OnTextChanged", function(edit)
        local text = edit:GetText()
        prompt:SetShown(text == "")
        if edit.changed then edit.changed(text) end
    end)
    return box
end

function UI:ResizeEdit(box, width)
    box:SetWidth(width)
    box.border:Fit(width, box:GetHeight())
    box.inside:Fit(width-2, box:GetHeight()-2)
    box.prompt:SetWidth(width-28)
end

function UI:Position(frame, key)
    local pos = self.store.db[key]
    frame:ClearAllPoints()
    if pos then
        frame:SetPoint(pos.point, UIParent, pos.relative, pos.x, pos.y)
    elseif key == "launcher" then
        frame:SetPoint("RIGHT", UIParent, "RIGHT", -38, 80)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 50)
    end
end

function UI:Movable(frame, handle, key)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:SetFrameStrata("DIALOG")
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function()
        if not self.opts.lock then frame:StartMoving() end
    end)
    handle:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        local point, _, relative, x, y = frame:GetPoint()
        self.store.db[key] = {point=point, relative=relative, x=x, y=y}
    end)
    self:Position(frame, key)
end
