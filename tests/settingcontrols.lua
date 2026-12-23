local c = dofile("tests/client.lua")
local ns = c.load()
c.event("ADDON_LOADED", "iTell")
local ui = ns.ui
ui:ShowOptions()
local panel = ui.settings
local function topic(section, page) ui:SettingsTopic(panel, section, page) end
local click = c.click

topic(1,1)
local theme, style, font, opacity = unpack(panel.controls)
assert(theme.dots[1].icon:IsVisible() and theme.subtitle:GetText() == "iMessage Blue")
for i, key in ipairs({"iMessage Blue","Lagoon","Emerald","Ember","Crimson","Rose","Orchid"}) do
    click(theme.dots[i])
    assert(ui.opts.theme == key and theme.dots[i].icon:IsVisible())
    assert(theme.subtitle:GetText() == key)
end
ui:SetOption(ns.fields.theme, "Midnight")
assert(theme.dots[7].theme == "Midnight" and theme.dots[7].icon:IsVisible())
click(theme.reset)
assert(ui.opts.theme == "iMessage Blue" and theme.dots[7].theme == "Orchid")

local function findForever(query)
    panel.lookup:SetText(query)
    assert(theme.field == ns.fields.theme and theme.browse:IsVisible(), "find the theme gallery by preset name")
    click(theme.browse)
    for _, card in ipairs(panel.browser.cards) do
        if card:IsVisible() and card.key == "World of Warcraft Forever" then return card end
    end
    error("gallery missed the matching preset for " .. query)
end
panel.lookup:SetText("Forever Classic")
assert(not theme.frame:IsVisible(), "search words must match the same preset")
findForever("WoW Forever")
click(panel.browser.close)
findForever("theme forever")
click(panel.browser.close)
local forever = findForever("Forever")
assert(ui.opts.theme == "iMessage Blue", "opening the gallery must preserve the theme")
click(forever)
assert(forever.name:GetUnboundedStringWidth() <= forever.name:GetWidth(), "fit the selected theme and checkmark")
click(panel.browser.close)
click(panel.clear)
assert(theme.subtitle:GetText() == "World of Warcraft Forever" and theme.dots[7].icon:IsVisible())
click(theme.reset)

for i, key in ipairs(ns.fields.bubbleStyle[3]) do
    click(style.segments[i])
    assert(ui.opts.bubbleStyle == key)
end
click(style.reset)
assert(ui.opts.bubbleStyle == "round")

-- Both halves of a font row change and reset independently. The stepper
-- follows the allowed sizes, including the gap between 16 and 18.
c.choose(font,"Liberation Sans")
local size = font.paired
for _, n in ipairs({15,16,18,20}) do
    click(size.more)
    assert(ui.opts.font == n and size.value:GetText() == tostring(n))
end
assert(not size.more:IsEnabled())
click(size.less)
assert(ui.opts.font == 18)
click(font.reset)
assert(ui.opts.typeface == "open" and ui.opts.font == 18 and size.reset:IsVisible())
click(size.reset)
assert(ui.opts.font == 14 and not size.reset:IsVisible())

-- Each drag is one undoable edit, even when it crosses multiple stops.
local slider = opacity.slider
c.fire(slider,"OnMouseDown","LeftButton")
slider:SetValue(1)
assert(ui.opts.opacity == 65 and slider.amount:GetText() == "65%")
slider:SetValue(3)
assert(ui.opts.opacity == 85 and slider.amount:GetText() == "85%")
c.fire(slider,"OnMouseUp","LeftButton")
ui:UndoAppearance()
assert(ui.opts.opacity == 95 and slider.amount:GetText() == "95%")

-- A captured slider must not silently edit a different setting when its
-- row is reused before the drag ends.
topic(1,2)
slider = panel.controls[3].slider
c.fire(slider,"OnMouseDown","LeftButton")
topic(1,5)
slider:SetValue(7)
assert(ui.opts.backdropStrength == 20 and slider.amount:GetText() == "20%")
c.fire(slider,"OnMouseUp","LeftButton")
slider:SetValue(7)
assert(ui.opts.backdropStrength == 60)
click(panel.controls[3].reset)

topic(1,3)
local tabs = panel.controls[3]
c.choose(tabs,"Open Sans SemiBold")
c.choose(tabs.paired,"16")
assert(ui.opts.tabFont == "semibold" and ui.opts.tabSize == 16)
click(tabs.paired.reset)
assert(ui.opts.tabFont == "semibold" and ui.opts.tabSize == 0)
local oldMenu = click(tabs.paired.dropdown)
topic(1,1)
oldMenu[2].pick(oldMenu[2].data)
assert(ui.opts.tabSize == 0 and ui.opts.font == 14, "ignore a stale paired dropdown")

-- Search presents size as its own control. A previous menu cannot update a
-- different option after this row has been reassigned.
panel.lookup:SetText("Message size")
local first = panel.controls[1]
assert(first.field == ns.fields.font)
click(first.less)
assert(ui.opts.font == 13)
click(first.reset)
panel.lookup:SetText("retention")
oldMenu = click(first.dropdown)
panel.lookup:SetText("sidebarWidth")
oldMenu[1].pick(oldMenu[1].data)
assert(ui.opts.retention == 30 and ui.opts.sidebarWidth == 220)
click(panel.clear)

local function browse()
    for s, section in ipairs(ns.settingsSections) do
        for t in ipairs(section.topics) do topic(s,t) end
    end
end
browse()
local built = #c.objects
browse()
assert(#c.objects == built, "repeat visits should reuse the settings controls")
print("settingcontrols: swatches, segments, paired font controls, sliders, stale menus and row reuse passed")
