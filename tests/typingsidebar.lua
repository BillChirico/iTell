local c = dofile("tests/client.lua")
local ns = c.load()
local typing = {}
ns.IsTyping = function(t) return typing[t] end
c.event("ADDON_LOADED", "iTell")
local ui, store = ns.ui, ns.store
local pinned = store:Add(ns.Character("Mira Vale"), "See you soon", false)
store:Pin(pinned, true)
local active = store:Open(ns.Character("Finn Hollow"))
ui:ShowThread(active, true)
ui.input:SetText("Keep this draft")
local first, second = ui.side.rows[1], ui.side.rows[2]
local width = second.detail:GetWidth()
typing[pinned] = true
ui:RefreshSidebar()
local indicator = assert(first.typing, "show typing on a background conversation")
assert(first.thread == pinned and indicator:IsVisible() and first.tile)
assert(first.badge.caption:GetText() == "1" and first.hint:find("See you soon"))
assert(not first.detail:IsVisible() and second.detail:GetWidth() == width)

local function left(w) return select(4, w:GetPoint()) end
local function top(w) return -select(5, w:GetPoint()) end
local function checkFit(row)
    local dots = row.typing
    if row.tile then
        assert(top(row.badge)+row.badge:GetHeight()<=top(dots))
        assert(top(dots)+dots:GetHeight()<=top(row.caption))
    else
        assert(left(row.detail) + row.detail:GetWidth() <= left(dots))
    end
    assert(left(dots) + dots:GetWidth() <= row:GetWidth())
    if row.meta:IsVisible() then assert(top(row.meta) + row.meta:GetHeight() <= top(dots)) end
    assert(top(dots) + dots:GetHeight() <= row:GetHeight())
end
typing[active] = true
ui:RefreshTypingSidebar()
assert(second.typing:IsVisible() and second.detail:GetText() == "Draft")
assert(ui.input:HasFocus() and ui.input:GetText() == "Keep this draft" and pinned.unread == 1)
checkFit(first)
ui.frame:SetSize(700, 398)
checkFit(first)
checkFit(second)

-- Use the real update path for both the transcript and the smaller sidebar dots.
local normal = ui:TypingDots(ui.chat, 0, 0, false)
local a, b = indicator.dots, normal.dots
c.update(.18)
assert(top(a[1]) < top(a[3]) and top(b[1]) < top(b[3]), "the dots bounce in sequence")
ui:SetOption(ns.fields.motion, false)
c.update(.1)
local still = top(b[1])
c.update(.2)
assert(top(a[1]) == top(a[3]) and top(b[1]) == top(b[3]) and top(b[1]) == still)
ui:SetOption(ns.fields.motion, true)
c.update(.18)
assert(top(a[1]) < top(a[3]) and top(b[1]) < top(b[3]))
c.update(.82)
ui:SetOption(ns.fields.motion, false)
c.update(.1)
assert(a[1]:GetAlpha() == 1 and b[2]:GetAlpha() == 1, "restore full opacity at the end of a bounce")
ui:SetOption(ns.fields.streamer, true)
assert(not indicator:IsVisible() and not second.typing:IsVisible(), "mask typing across the entire sidebar")
ui:SetOption(ns.fields.streamer, false)
assert(indicator:IsVisible() and second.typing:IsVisible())

typing[active] = nil
ui.side.search:SetText("Finn")
assert(first.thread == active and not indicator:IsVisible() and not second.typing:IsShown())
typing[active] = true
ui:RefreshTypingSidebar()
assert(ui.side.search:GetText() == "Finn" and first.thread == active and indicator:IsVisible())
typing[active] = nil
ui:RefreshTypingSidebar()
assert(not indicator:IsVisible() and left(first.detail)+first.detail:GetWidth() == first:GetWidth()-8)
ui.side.search:SetText("")
assert(first.thread == pinned and indicator:IsVisible())
c.click(first, "MiddleButton")
assert(not pinned.tab and first.thread == active and not indicator:IsVisible())
print("typingsidebar: background typing, motion, resizing, filtering and row reuse passed")
