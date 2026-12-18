local c = dofile("tests/client.lua")
local ns = c.load()
local click, fire = c.click, c.fire
local menu
MenuUtil = {CreateContextMenu = function(_, build)
    menu = {}
    function menu:CreateButton(label, fn) self[label] = fn end
    build(nil, menu)
end}
c.event("ADDON_LOADED", "iTell")
local ui, store = ns.ui, ns.store
local peer = ns.Character("Mira Vale")
local thread = store:Open(peer)
for i = 1, 18 do
    store:Add(peer, i % 8 == 1 and "Boat trip " .. i or "Line " .. i, false)
end
ui:ShowThread(thread, false, 1, "boat")
local bar = ui.lineTools
assert(thread.unread == 18 and not ui:AtEnd(), "an old result cannot acknowledge later whispers")
assert(ui.unreadLine:IsVisible() and ui.latest:IsVisible() and ui.latest.caption:GetText():find("18"))
assert(bar.hit == thread.lines[1] and bar.counter:GetText() == "1 / 3")
assert(ui.selection:IsVisible() and ui.bubbles[1].body:GetText():find("|cff"))
click(bar.next)
assert(bar.hit == thread.lines[9] and thread.unread == 18)
click(bar.prev)
assert(bar.hit == thread.lines[1])
bar.query:SetText("nothing matches")
assert(bar.counter:GetText() == "0 / 0" and not bar.prev:IsEnabled() and not ui.selection:IsShown())
click(bar.close)
click(ui.latest)
assert(thread.unread == 0)
ui:FindMessage()
bar.query:SetText("boat")
assert(bar.hit == thread.lines[17])
click(bar.close)

-- Append and roll over a full history without remeasuring the old bubbles.
local widget = getmetatable(UIParent).__index
local heightCalls, measure = 0, widget.GetStringHeight
function widget:GetStringHeight()
    heightCalls = heightCalls + 1
    return measure(self)
end
for i = 19, 150 do
    store:Add(peer, "Line " .. i, false)
    ui:RenderMessages(false)
end
assert(heightCalls == 132, "expected one measurement per new message")
assert(#ui.bubbles < 20 and not ui.drawn[1] and ui.drawn[150], "only visible history needs widgets")
ui:Scroll(ui.layoutRows[50].top + 4)
local line = thread.lines[50]
store:Add(peer, "Line 151", false)
ui:RenderMessages(true)
assert(heightCalls == 133 and ui.drawn[49].line == line)
assert(ui.log:GetVerticalScroll() == ui.layoutRows[49].top + 4, "scroll moved after eviction")
assert(thread.unread == 1 and ui.latest:IsVisible())
local other = store:Open(ns.Character("Fen Grey"))
ui:ShowThread(other)
ui:ShowThread(thread)
assert(ui.log:GetVerticalScroll() == ui.layoutRows[49].top + 4 and thread.unread == 1)
ui:LayoutLog(700, 490)
assert(ui.log:GetWidth() == 668 and ui.log:GetHeight() == 348 and thread.unread == 1)
click(ui.latest)
ui:Scroll(ui.layoutRows[65].top + 2)
click(ui.minimize)
click(ui.launcher)
assert(ui.log:GetVerticalScroll() == ui.layoutRows[65].top + 2, "minimize lost the reading position")
click(ui.latest)
local raw = "Need |cff00ff00|Hitem:42|h[Fine Cloth]|h|r?"
store:Add(peer, raw, false)
ui:RenderMessages()
ui:FindMessage()
bar.query:SetText("fine cloth")
assert(ui.drawn[150].body:GetText() == raw and ui.selection:IsVisible(), "highlight must preserve link markup")
click(bar.close)
local row = ui.drawn[150]
GameTooltip = {
    SetOwner=function(self, owner) self.owner = owner end,
    IsOwned=function(self, owner) return self.owner == owner end,
    SetHyperlink=function(self, value) self.link = value end,
    Hide=function(self) self.owner = nil end,
}
fire(row, "OnHyperlinkEnter", "item:42")
assert(GameTooltip.link == "item:42" and GameTooltip.owner == row)
fire(row, "OnHyperlinkLeave")
assert(not GameTooltip.owner)
fire(row, "OnMouseUp", "RightButton")
ui.input:SetText("Keep my draft")
assert(menu["Copy link"], "offer the item separately from the message")()
assert(bar.copy:HasFocus() and bar.copy:GetText() == "|cff00ff00|Hitem:42|h[Fine Cloth]|h|r")
assert(ui.input:GetText() == "Keep my draft" and bar.line == thread.lines[150])
fire(bar.copy, "OnEscapePressed")
assert(not bar:IsVisible() and bar.copy:GetText() == "")
ui.input:SetText("")
menu["Copy message"]()
assert(bar.copy:HasFocus() and bar.copy:GetText() == "Need [Fine Cloth]?")
click(bar.close)
menu["Quote message"]()
assert(ui.input:GetText() == "“Need [Fine Cloth]?” " and ui.input:HasFocus())
menu["Delete message"]()
assert(#thread.lines == 150 and bar.confirm:IsVisible())
click(bar.confirm)
assert(#thread.lines == 149 and #store:Find("Fine Cloth") == 0)
for _, bubble in ipairs(ui.bubbles) do
    assert((not bubble.line or bubble.line.text ~= raw) and bubble.body:GetText() ~= raw)
end
menu["Quote message"]()
assert(ui.input:GetText() == "“Need [Fine Cloth]?” ", "stale menu after deletion")
menu["Copy link"]()
assert(not bar:IsVisible() and bar.copy:GetText() == "", "ignore a deleted link")

store:Set("timeMode", "hover")
store:Set("bubbleRadius", 5)
store:Set("grouped", true)
store:Set("senderNames", true)
ui:ReflowMessages()
ui:Scroll(0)
local first = ui.drawn[1]
fire(first, "OnMouseUp", "RightButton")
assert(not menu["Copy link"], "plain messages have no link action")
assert(first.name:IsVisible() and not ui.drawn[2].name:IsVisible() and first.fill.radius == 5)
assert(not first.stamp:IsShown())
fire(first, "OnEnter")
assert(first.stamp:IsVisible())
fire(first, "OnLeave")
assert(not first.stamp:IsShown())
store:Set("timeMode", "gap")
ui:ReflowMessages()
assert(first.stamp:IsShown() and not ui.drawn[2].stamp:IsShown())
store:Set("timeMode", "relative")
store:Set("plainChat", true)
ui:ReflowMessages()
assert(not first.fill.parts[1]:IsShown() and first.stamp:GetText() == "Now")
local now = time()
local originalTime = time
time = function(t) return t and originalTime(t) or now+360 end
fire(ui.log, "OnUpdate", 30)
assert(first.stamp:GetText() == "6m ago")
time = originalTime
SetPortraitTexture = function(texture, unit) texture.unit = unit end
click(ui.latest)
store:Add(peer, "Reply", true)
store:Set("avatarMode", "portrait")
ui:ReflowMessages()
assert(ui.drawn[150].portrait.unit == "player")
ui:FindMessage()
bar.query:SetText("reply")
ui:SetOption(ns.fields.streamer, true)
assert(not first:IsVisible() and first.body:GetText() == "")
assert(bar.query:GetText() == "")
ui:FindMessage()
assert(not bar:IsVisible())
store:Add(peer, "Unseen", false)
ui:RenderMessages(false)
assert(thread.unread == 1 and not first:IsVisible())
click(ui.reveal)
assert(first:IsVisible())
for _, bubble in ipairs(ui.bubbles) do
    assert(not bubble.portrait or not bubble.portrait:IsVisible())
end
store:Clear(thread)
assert(not first.line and first.body:GetText() == "")

-- Visible slots are rebound as the style, font and message content change.
ui:SetOption(ns.fields.streamer,false)
store:Set("grouped",false)
store:Set("plainChat",false)
store:Set("avatarMode","initials")
store:Set("timeSize",14)
store:Set("contactSize",15)
store:Set("bubbleStyle","outline")
store:Set("bubbleOpacity",70)
store.db.keywords = {{phrase="cloth",color="FF8000"}}
store:Add(peer,"Ready?",false)
ui:ShowThread(thread)
ui:ApplyLook()
first = ui.drawn[1]
assert(first.initials.text:GetText()=="MV" and first.initials:IsVisible())
assert(first.fill.inner.parts[1]:IsVisible() and first.fill.inner.parts[1]._alpha==.7)
assert(first.name:GetHeight()>=20 and first.stamp:GetWidth()>=80)
store:Add(peer,raw,true)
ui:RenderMessages(false)
local reply = ui.drawn[2]
assert(reply.marker:IsVisible() and reply.marker._color[1]==1 and reply.marker._color[3]==0)
assert(reply:GetScript("OnUpdate") and reply._alpha<1 and reply.body:GetText()==raw)
fire(reply,"OnUpdate",.16)
assert(not reply:GetScript("OnUpdate") and reply._alpha==1)
CLASS_ICON_TCOORDS = {MAGE={0,.25,.25,.5}}
RAID_CLASS_COLORS = {MAGE={r=.5,g=.8,b=1}}
UnitClass = function(unit) if unit=="player" then return "Mage","MAGE" end end
store:Set("avatarMode","class")
store:Set("classAccent",true)
store:Set("bubbleStyle","square")
store:Set("motion",false)
ui:ReflowMessages()
assert(reply.portrait:IsVisible() and reply.portrait._uv[2]==.25 and reply.name._textColor[1]==.5)
assert(first.initials:IsVisible() and first.fill.radius==1 and not first.fill.inner.parts[1]:IsShown())
thread.whisperClass = "MAGE"
store:Add(peer,"Last",true)
ui:RenderMessages(false)
assert(not ui.drawn[3]:GetScript("OnUpdate"))
assert(first.marker:IsVisible() and first.marker._color[1]==.5, "incoming class marker")
assert(reply.marker:IsVisible() and reply.marker._color[3]==0, "outgoing keyword marker")
ui:FindMessage()
bar.query:SetText("Last")
assert(ui.drawn[3].marker:IsVisible() and ui.drawn[3].marker:GetWidth()==4, "outgoing search marker")
click(bar.close)
assert(not ui.drawn[3].marker:IsShown(), "outgoing messages must not show a class stripe after search")
store:Set("bubbleStyle","plain")
ui:ReflowMessages()
assert(not reply.fill.parts[1]:IsShown() and ui.layoutRows[2].right)
IsControlKeyDown = function() return true end
local font = ui.opts.font
fire(ui.log,"OnMouseWheel",1)
assert(ui.opts.font>font and select(2,reply.body:GetFont())==ui.opts.font)
fire(ui.log,"OnMouseWheel",-1)
assert(ui.opts.font==font)
store:Set("wheelZoom",false)
fire(ui.log,"OnMouseWheel",1)
assert(ui.opts.font==font)
store:Add(peer,"Find Cloth?",false)
ui:RenderMessages()
assert(ui.drawn[4].body:GetText()=="Find |cffFF8000Cloth|r?")
ui:SetOption(ns.fields.highContrast,true)
assert(ui.drawn[4].body:GetText()=="Find Cloth?" and ui.drawn[4].marker:IsVisible())
print("transcript: search, scroll anchors, virtual rows, links, avatars, style, zoom and motion passed")
