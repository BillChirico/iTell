local c = dofile("tests/client.lua")
local ns = c.load()
local typing
ns.IsTyping = function(thread) return typing ~= nil and thread == typing end
c.event("ADDON_LOADED", "iTell")
local ui, store = ns.ui, ns.store
local first = store:Open(ns.Character("Fin Wren"))
local other = store:Open(ns.Character("Lark Vale"))
store:Add(first, "Wait for me", false)
ui:ShowThread(first, true)
ui.input:SetText("unfinished")
local function visible()
    return ui.typingIndicator and ui.typingIndicator:IsVisible()
end
local function signal(thread)
    typing = thread
    ui:RefreshTyping()
end
local function top(widget) return -select(5, widget:GetPoint()) end
local function checkPosition()
    local bubble = ui.typingIndicator
    local last = ui.layoutRows[ui.lineCount]
    assert(visible() and bubble:GetParent() == ui.content)
    assert(not last or top(bubble) > last.top + last.height, "typing must sit below the last message")
    local edge = top(bubble) + bubble:GetHeight() - ui.log:GetVerticalScroll()
    assert(edge <= ui.log:GetHeight() and edge >= ui.log:GetHeight()-6, "keep typing above the composer")
    assert(bubble.caption:GetStringWidth() == bubble.caption:GetUnboundedStringWidth())
end

assert(ui.RefreshTyping, "show typing status inside the active conversation")
signal(other)
assert(not visible())
signal(first)
checkPosition()
local bubble = ui.typingIndicator
assert(bubble.caption:GetText() == "Typing…" and bubble.dots:IsVisible())
assert(#first.lines == 1 and ui.lineCount == 1 and ui.bottom == 0)
assert(ui.input:HasFocus() and ui.input:GetText() == "unfinished" and first.unread == 0)
signal(nil)
assert(not visible())
c.click(ui.minimize)
signal(first)
assert(not ui.frame:IsShown())
c.click(ui.launcher)
checkPosition()
assert(ui.typingIndicator == bubble and ui.input:GetText() == "unfinished")
c.click(ui.minimize)
signal(nil)
c.click(ui.launcher)
assert(not visible(), "a pause while minimized must retire the indicator")
signal(other)
ui:ShowThread(other)
checkPosition()
assert(not ui.empty:IsVisible() and #other.lines == 0)
signal(nil)
assert(not visible() and ui.empty:IsVisible())

-- Incoming typing cannot acknowledge unread lines or move an older result.
for i=1,40 do store:Add(first, "Trail " .. i, false) end
ui:ShowThread(first, true, 8)
local position = ui.log:GetVerticalScroll()
local count, bottom = first.unread, ui.bottom
assert(count == 40 and not ui:AtEnd())
signal(first)
assert(not visible() and ui.log:GetVerticalScroll() == position and first.unread == count)
assert(ui.input:HasFocus() and ui.input:GetText() == "unfinished")
signal(nil)
assert(ui.log:GetVerticalScroll() == position and ui.bottom == bottom and first.unread == count)
ui:FindMessage()
ui.lineTools.query:SetText("Trail 7")
local hit = ui.lineTools.hit
position = ui.log:GetVerticalScroll()
signal(first)
assert(ui.lineTools.query:HasFocus() and ui.lineTools.hit == hit and ui.log:GetVerticalScroll() == position)
assert(first.unread == count and ui.latest:IsVisible())
c.click(ui.latest)
checkPosition()
assert(first.unread == 0)
c.click(ui.lineTools.close)
checkPosition()
signal(nil)
assert(ui:AtEnd() and not visible() and ui.bottom == ui.endY-ui.log:GetHeight())

-- Keep the footer out of the message list and incremental append geometry.
signal(first)
local previous = ui.endY
store:Add(first, "Almost there", true)
ui:RenderMessages(false)
assert(ui.layoutRows[#first.lines].start == previous, "typing cannot create a gap between whispers")
checkPosition()
first.replyLine = first.lines[4]
first.expanded = true
ui:UpdateComposer()
checkPosition()
ui:SetOption(ns.fields.plainChat, true)
assert(not bubble.fill.parts[1]:IsVisible() and bubble.dots:IsVisible())
checkPosition()
ui:SetOption(ns.fields.streamer, true)
assert(not visible())
ui:SetOption(ns.fields.streamer, false)
checkPosition()
store:Clear(first)
assert(not visible(), "a released transcript must hide its typing indicator")
print("typingui: transient status, layout, anchors, find, drafts, unread and privacy passed")
