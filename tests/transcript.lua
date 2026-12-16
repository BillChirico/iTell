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
ui:Scroll(ui.bubbles[50].top + 4)
local line = thread.lines[50]
store:Add(peer, "Line 151", false)
ui:RenderMessages(true)
assert(heightCalls == 133 and ui.bubbles[49].line == line)
assert(ui.log:GetVerticalScroll() == ui.bubbles[49].top + 4, "scroll moved after eviction")
assert(thread.unread == 1 and ui.latest:IsVisible())
local other = store:Open(ns.Character("Fen Grey"))
ui:ShowThread(other)
ui:ShowThread(thread)
assert(ui.log:GetVerticalScroll() == ui.bubbles[49].top + 4 and thread.unread == 1)
ui:LayoutLog(700, 490)
assert(ui.log:GetWidth() == 668 and ui.log:GetHeight() == 348 and thread.unread == 1)
click(ui.latest)
ui:Scroll(ui.bubbles[65].top + 2)
click(ui.minimize)
click(ui.launcher)
assert(ui.log:GetVerticalScroll() == ui.bubbles[65].top + 2, "minimize lost the reading position")
click(ui.latest)
local raw = "Need |cff00ff00|Hitem:42|h[Fine Cloth]|h|r?"
store:Add(peer, raw, false)
ui:RenderMessages()
local row = ui.bubbles[150]
ui:FindMessage()
bar.query:SetText("fine cloth")
assert(row.body:GetText() == raw and ui.selection:IsVisible(), "highlight must preserve link markup")
click(bar.close)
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
menu["Copy message"]()
assert(bar.copy:HasFocus() and bar.copy:GetText() == "Need [Fine Cloth]?")
click(bar.close)
menu["Quote message"]()
assert(ui.input:GetText() == "“Need [Fine Cloth]?” " and ui.input:HasFocus())
menu["Delete message"]()
assert(#thread.lines == 150 and bar.confirm:IsVisible())
click(bar.confirm)
assert(#thread.lines == 149 and #store:Find("Fine Cloth") == 0)
assert(not row.line and row.body:GetText() == "")
menu["Quote message"]()
assert(ui.input:GetText() == "“Need [Fine Cloth]?” ", "stale menu after deletion")

store:Set("timeMode", "hover")
store:Set("bubbleRadius", 5)
store:Set("grouped", true)
store:Set("senderNames", true)
ui:ReflowMessages()
local first = ui.bubbles[1]
assert(first.name:IsVisible() and not ui.bubbles[2].name:IsVisible() and first.fill.radius == 5)
assert(not first.stamp:IsShown())
fire(first, "OnEnter")
assert(first.stamp:IsVisible())
fire(first, "OnLeave")
assert(not first.stamp:IsShown())
store:Set("timeMode", "gap")
ui:ReflowMessages()
assert(first.stamp:IsShown() and not ui.bubbles[2].stamp:IsShown())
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
store:Add(peer, "Reply", true)
store:Set("portraits", true)
ui:ReflowMessages()
assert(ui.bubbles[150].portrait.unit == "player")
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
print("transcript: search, unread, scroll anchors, measurement cache, links, copy, quote, deletion and display passed")
