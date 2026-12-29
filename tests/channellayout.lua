local function login()
    local client = dofile("tests/client.lua")
    local ns = client.load()
    client.event("ADDON_LOADED", "iTell")
    return client, ns, ns.ui
end

function GetLocale() return "esES" end
local c, ns, ui = login()
local field = ns.fields.layout
assert(ui.opts.layout == "sidebar" and field.default == "sidebar")
assert(ns.Choice(field, "tabs") and ns.Choice(field, "sidebar") and ns.Choice(field, "split"))
assert(not ns.Choice(field, "combined"))
ui:ShowOptions()
local p = ui.settings
for _, query in ipairs({"channel sidebar", "party", "raid", "instance chat", "guild", "split view",
    "vista dividida", "chat de instancia", "canales hermandad"}) do
    p.lookup:SetText(query)
    assert(p.controls[1].field == field, "missing conversation layout for " .. query)
end
local row = p.controls[1]
for i, choice in ipairs(field[3]) do
    local label = row.segments[i].caption
    assert(label:GetText() == ns.OptionLabel(field, i))
    assert(label:GetUnboundedStringWidth() <= label:GetWidth(), choice .. " label does not fit")
    c.click(row.segments[i])
    assert(ui.opts.layout == choice)
end
assert(ui.opts.layout == "split" and ns.L("Split view") == "Vista dividida")
ui:OpenBrowser(p, "preview")
local scene = p.browser.scene
local function x(frame) return select(4,frame:GetPoint()) end
local function y(frame) return -select(5,frame:GetPoint()) end
assert(scene.split:IsVisible() and not scene.sidebar:IsVisible() and not scene.tabs[1]:IsVisible())
assert(scene.whispers:IsVisible() and scene.whispers:GetText() == "Susurros")
assert(x(scene.split) + scene.split:GetWidth() <= x(scene.contact))
assert(x(scene.time) + scene.time:GetWidth() <= scene:GetWidth())
ui:SetOption(ns.fields.font, 20)
ui:SetOption(ns.fields.avatarMode, "initials")
ui:SetOption(ns.fields.bubbleWidth, 55)
local split, side = scene.split, scene.sidebar.channels
assert(not ui.channels.INSTANCE_CHAT.available, "the sample must work outside an instance group")
assert(split.INSTANCE_CHAT:GetText() == "Instancia" and split.INSTANCE_CHAT:IsVisible())
for _, label in ipairs({scene.left.body, scene.right.body, split.PARTY, split.RAID, split.INSTANCE_CHAT, split.GUILD}) do
    assert(label:GetUnboundedStringWidth() <= label:GetWidth(), "clipped split preview: " .. label:GetText())
end
assert(y(split.RAID) + split.RAID:GetHeight() <= y(split.INSTANCE_CHAT))
assert(x(split.INSTANCE_CHAT) + split.INSTANCE_CHAT:GetWidth() <= x(split.GUILD))
assert(x(split.GUILD) + split.GUILD:GetWidth() < split:GetWidth())
ui:SetOption(field, "sidebar")
assert(not scene.split:IsVisible() and not scene.whispers:IsVisible())
assert(scene.sidebar.channels:IsVisible() and scene.sidebar.pins:IsVisible())
assert(side.INSTANCE_CHAT:GetText() == "Instancia" and side.INSTANCE_CHAT:IsVisible())
local bottom = 0
for _, id in ipairs({"PARTY", "RAID", "INSTANCE_CHAT", "GUILD"}) do
    local label = side[id]
    assert(y(label) >= bottom and label:GetStringHeight() <= label:GetHeight())
    bottom = y(label) + label:GetHeight()
end
assert(bottom <= y(scene.sidebar.pins))
ui:SetOption(ns.fields.sidebarRail, true)
assert(scene.sidebar.railIcon:IsVisible() and not scene.sidebar.channels:IsVisible())
ui:SetOption(field, "tabs")
assert(scene.tabs[1]:IsVisible() and not scene.split:IsVisible() and not scene.sidebar:IsVisible())
ui:SetOption(field, "split")
c.click(p.browser.close)
local code = ui:ExportSettings()
assert(code:find(";layout=split;", 1, true) and ui:SaveProfile("River"))
c.click(row.reset)
assert(ui.opts.layout == "sidebar")
assert(not ui:ImportSettings(code:gsub("layout=split", "layout=combined")))
assert(ui.opts.layout == "sidebar" and ui:LoadProfile("River") and ui.opts.layout == "split")
c.event("PLAYER_LOGOUT")
c, ns, ui = login()
assert(ui.opts.layout == "split")
ui:ResetAppearance()
assert(ui.opts.layout == "sidebar")
ui:SetOption(ns.fields.layout, "tabs")
c.event("PLAYER_LOGOUT")
c, ns, ui = login()
assert(ui.opts.layout == "tabs")
print("channellayout: search, localized controls, profiles, reload and appearance reset passed")
