-- Lua 5.1 stand-in for the client boundary. Run the real TOC, callbacks and state.
local client = { objects = {}, sounds = {}, combat = false }
local widget = {}
local meta = { __index = widget }
local texture = setmetatable({}, meta)
local textureMeta = { __index = texture }
local title = "iTell"

function client.load()
    local ns = {}
    for line in io.lines(title .. ".toc") do
        local path = line:match("^%s*([^#].-%.lua)%s*$")
        if path then assert(loadfile((path:gsub("\\", "/"))))(title, ns) end
    end
    return ns
end

function client.fire(w, event, ...)
    local f = w:GetScript(event)
    if f then return f(w, ...) end
end
function client.event(event, ...)
    for _, w in ipairs(client.objects) do
        if w._events[event] then client.fire(w, "OnEvent", event, ...) end
    end
end
function client.update(elapsed)
    for i = 1, #client.objects do
        local w = client.objects[i]
        if w._scripts.OnUpdate and w:IsVisible() then client.fire(w, "OnUpdate", elapsed) end
    end
end
function client.click(w, button)
    assert(w:IsVisible(), "cannot click a hidden widget")
    button = button or "LeftButton"
    local registered = w._clicks or {LeftButtonUp=true}
    if w:IsEnabled() and (registered[button.."Up"] or registered.AnyUp) then
        if w._kind == "DropdownButton" and button == "LeftButton" then
            w:GenerateMenu()
            return w._menu
        end
        client.fire(w, "OnClick", button)
    end
end

-- The client supplies the dropdown shell. Collect the add-on's actual entries
-- and invoke their selection predicates and callbacks.
function widget:SetupMenu(build)
    self._build = build
    self:GenerateMenu()
end
function widget:GenerateMenu()
    local menu = {}
    function menu:SetScrollMode(height) self.scrollHeight = height end
    function menu:CreateRadio(label, checked, pick, data)
        local entry = {label=label, checked=checked, pick=pick, data=data}
        table.insert(self, entry)
        return entry
    end
    self._build(self, menu)
    self._menu = menu
end
function client.choose(row, label)
    assert(row.dropdown, "missing dropdown for " .. row.field[1])
    for _, entry in ipairs(client.click(row.dropdown)) do
        if entry.label == label then return entry.pick(entry.data) end
    end
    error("no menu entry named " .. label)
end

function widget:RegisterForClicks(...)
    self._clicks = {}
    for _, name in ipairs({...}) do self._clicks[name] = true end
end

function CreateFrame(kind, name, parent)
    local w = setmetatable({
        _kind = kind, _name = name, _parent = parent, _scripts = {}, _events = {},
        _points = {}, _shown = true, _enabled = true, _text = "", _scroll = 0,
    }, kind == "Texture" and textureMeta or meta)
    client.objects[#client.objects + 1] = w
    if name then _G[name] = w end
    return w
end
function widget:CreateTexture(name, layer)
    local t = CreateFrame("Texture", name, self)
    t._layer = layer
    return t
end
function widget:CreateFontString(name, layer, font)
    local s = CreateFrame("FontString", name, self)
    s._layer, s._fontObject = layer, font
    return s
end
function widget:GetName() return self._name end
function widget:GetParent() return self._parent end
function widget:SetScript(key, fn) self._scripts[key] = fn end
function widget:GetScript(key) return self._scripts[key] end
function widget:RegisterEvent(event) self._events[event] = true end
function widget:UnregisterEvent(event) self._events[event] = nil end
function widget:IsShown() return self._shown end
function widget:IsVisible() return self._shown and (not self._parent or self._parent:IsVisible()) end
function widget:SetShown(show)
    if self._shown == not not show then return end
    self._shown = not not show
    if client.focus and not client.focus:IsVisible() then client.focus:ClearFocus() end
    client.fire(self, show and "OnShow" or "OnHide")
end
function widget:Show() self:SetShown(true) end
function widget:Hide() self:SetShown(false) end
function widget:SetEnabled(value) self._enabled = value end
function widget:IsEnabled() return self._enabled end
function widget:Enable() self:SetEnabled(true) end
function widget:Disable() self:SetEnabled(false) end
function widget:SetText(text)
    self._text = tostring(text or "")
    client.fire(self, "OnTextChanged", false)
end
function widget:GetText() return self._text end
function widget:HasFocus() return self == client.focus end
function widget:ClearFocus()
    if not self:HasFocus() then return end
    client.focus = nil
    client.fire(self, "OnEditFocusLost")
end
function widget:SetFocus()
    if self:HasFocus() then return end
    if client.focus then client.focus:ClearFocus() end
    client.focus = self
    client.fire(self, "OnEditFocusGained")
end
function widget:SetScrollChild(child) self._child, child._parent = child, self end
function widget:GetVerticalScroll() return self._scroll end
function widget:GetVerticalScrollRange() return math.max(0, self._child:GetHeight() - self:GetHeight()) end
function widget:SetVerticalScroll(n) self._scroll = math.max(0, math.min(n, self:GetVerticalScrollRange())) end
function widget:SetMinMaxValues(low, high) self._min, self._max = low, high end
function widget:SetOrientation(value) self._orientation = value end
function widget:SetThumbTexture(thumb) self._thumb = thumb end
function widget:SetValueStep(step) self._step = step end
function widget:SetValue(n)
    n = math.max(self._min, math.min(n, self._max))
    if self._step then n = self._min + math.floor((n-self._min)/self._step+.5)*self._step end
    if self._value == n then return end
    self._value = n
    if self._thumb and self._orientation == "HORIZONTAL" then
        local thumb = self._thumb
        local x = (self:GetWidth()-thumb:GetWidth())*(n-self._min)/(self._max-self._min)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOPLEFT",self,"TOPLEFT",x,-(self:GetHeight()-thumb:GetHeight())/2)
    end
    client.fire(self, "OnValueChanged", n)
end
function widget:SetClipsChildren(value) self._clip = value end
function widget:SetSize(w, h)
    if self._width==w and self._height==h then return end
    self._width, self._height = w, h
    client.fire(self,"OnSizeChanged",w,h)
end
function widget:SetResizable(on) self._resizable = on end
function widget:SetResizeBounds(...) self.bounds = {...} end
function widget:StartSizing(edge) self.sizing = edge end
function widget:RegisterForDrag(...) self._drags = {...} end
function widget:StartMoving() self.moving = true end
function widget:StopMovingOrSizing() self.moving, self.sizing = nil, nil end
function widget:IsMouseOver() return self == client.hover end
function widget:SetWidth(w) self._width = w end
function widget:SetHeight(h) self._height = h end
function widget:GetWidth() return self._width or 0 end
function widget:GetHeight() return self._height or 0 end
function widget:ClearAllPoints() self._points = {} end
function widget:SetPoint(...) self._points[#self._points + 1] = { ... } end
function widget:GetPoint(i) return unpack(self._points[i or 1] or {}) end
function widget:SetAllPoints(w)
    self:SetPoint("TOPLEFT", w or self._parent, "TOPLEFT", 0, 0)
    self:SetPoint("BOTTOMRIGHT", w or self._parent, "BOTTOMRIGHT", 0, 0)
end
function widget:GetCenter() return UIParent:GetWidth() / 2, UIParent:GetHeight() / 2 end
function widget:GetScale() return self._scale or 1 end
function widget:SetScale(scale) self._scale = scale end
function texture:SetColorTexture(...) self._color = { ... } end
function texture:SetTexture(path) self._path = path; return true end
function texture:SetTexCoord(...) self._uv = { ... } end
texture.SetVertexColor = texture.SetColorTexture
function widget:SetDrawLayer(layer, sub) self._layer, self._sub = layer, sub end
function widget:SetTextColor(...) self._textColor = { ... } end
function widget:SetFont(...) self._font = { ... }; return true end
function widget:GetFont() return unpack(self._font or { STANDARD_TEXT_FONT, 12, "" }) end
function widget:SetFontObject(font) self._fontObject = font end
function widget:SetJustifyH(mode) self._justifyH = mode end
function widget:SetTextInsets(...) self._insets = { ... } end
function widget:SetAlpha(alpha) self._alpha = alpha end
function widget:GetAlpha() return self._alpha or 1 end
function widget:SetSpacing(spacing) self._spacing = spacing end
function widget:SetWordWrap(on) self._wrap = on end
-- Approximate font metrics for bubble layout and scrolling, ignoring link markup.
function widget:GetUnboundedStringWidth()
    local text = self._text:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local width = 0
    for c in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        width = width + (c:match("[iljftI %p]") and 0.32 or c:match("[MWmw]") and 0.85 or 0.57)
    end
    return width * select(2, self:GetFont())
end
function widget:GetStringWidth() return math.min(self._width or math.huge, self:GetUnboundedStringWidth()) end
function widget:GetStringHeight()
    local width = self._wrap ~= false and self:GetWidth() or 0
    local lines = width > 0 and math.max(1, math.ceil(self:GetUnboundedStringWidth() / width)) or 1
    return math.ceil(select(2, self:GetFont()) * 1.22 * lines) + (self._spacing or 0) * (lines - 1)
end

-- Rendering, drag handling and native edit behavior belong to the game.
for method in ([[
    SetFrameStrata SetFrameLevel SetToplevel SetMovable SetClampedToScreen EnableMouse
    EnableMouseWheel SetClipsChildren
    SetHighlightTexture UpdateScrollChildRect SetShadowColor SetShadowOffset
    SetNonSpaceWrap SetJustifyV SetAutoFocus SetMaxLetters SetMaxBytes SetMultiLine
    SetCursorPosition HighlightText SetMaxLines SetHyperlinksEnabled SetAltArrowKeyMode
]]):gmatch("%S+") do widget[method] = function() end end

UIParent = CreateFrame("Frame")
UIParent:SetSize(1920, 1080)
STANDARD_TEXT_FONT = "Fonts/FRIZQT__.TTF"
GameFontNormal, ChatFontNormal = CreateFrame("Font"), CreateFrame("Font")
SlashCmdList, UISpecialFrames = {}, {}
time, date = os.time, os.date
function InCombatLockdown() return client.combat end
function PlaySound(id) client.sounds[#client.sounds + 1] = id end
return client
