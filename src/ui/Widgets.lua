local addon, ns = ...
local UI = {}
ns.UI = UI

local media = "Interface\\AddOns\\" .. addon .. "\\media\\"
local fonts, textures = media .. "fonts\\", media .. "textures\\"
local faces = {
    open = fonts .. "OpenSans-Regular.ttf",
    liberation = fonts .. "LiberationSans-Regular.ttf",
    game = STANDARD_TEXT_FONT,
    chat = (ChatFontNormal and ChatFontNormal:GetFont()) or STANDARD_TEXT_FONT,
}

-- Remember each label's role so switching fonts also updates hidden panels.
function UI:Font(object, size, emphasis)
    object.iTellSize, object.iTellEmphasis = size, emphasis
    local path = faces[self.opts.typeface]
    if emphasis and self.opts.typeface == "open" then path = fonts .. "OpenSans-SemiBold.ttf" end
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
}
local neutrals = { white="ffffff", text="f2f4fa", soft="a4adbe", edge="343841", red="ff9292" }

function UI:Hex(role)
    return themes[self.opts.theme][role] or neutrals[role]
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
            if i == 1 then p:SetPoint("TOPLEFT", parent, "TOPLEFT", x+radius, -y) end
            if i == 2 then p:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y-radius) end
        else
            local u, v = i % 2 == 0 and 0 or 0.5, i < 6 and 0 or 0.5
            p:SetTexture(textures .. "Round.tga")
            p:SetTexCoord(u, u+0.5, v, v+0.5)
            p:SetSize(radius, radius)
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
    label:SetText(text)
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
    b.hint = hint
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
    self:Round(box, 1, 1, w-2, h-2, 14, "panel", "BORDER")
    local prompt = self:Text(box, 14, 0, w-28, h, placeholder, 13, "soft")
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
