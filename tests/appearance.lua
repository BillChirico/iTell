local addon = "iTell"
local function load()
    local c = dofile("tests/client.lua")
    ChatFontNormal:SetFont("Fonts/narrow.ttf", 13)
    local ns = c.load()
    c.event("ADDON_LOADED", addon)
    return c, ns.ui, ns.store
end

-- Load the options of a character from v1.0.0.
iTellDB = {options={opacity=96, font=16, sound="bell", popup="always"}}
local c, ui, store = load()
local click = c.click
assert(store.options.opacity == 95 and store.options.font == 16 and store.options.sound == "bell")
assert(store.options.popup == "always")
local function control(name)
    for _, row in ipairs(ui.settings.controls) do
        if row.frame:IsVisible() and row.field[1] == name then return row end
    end
    error("no visible control for " .. name)
end
click(ui.launcher, "RightButton")
assert(ui.settings:IsVisible(), "right-click the minimized launcher to open settings")
click(ui.settings.sections[2])
click(ui.settings.topics[3])
local launcher = control("launcher")
assert(ui.launcher:IsVisible() and launcher.value:GetText() == "Always", "show the floating button by default even while open")
c.choose(launcher, "When minimized")
assert(not ui.launcher:IsVisible())
click(launcher.reset)
assert(ui.launcher:IsVisible() and launcher.value:GetText() == "Always", "always should work with the window open")
click(ui.launcher)
assert(not ui.frame:IsShown() and ui.launcher:IsVisible())
click(ui.launcher)
assert(ui.frame:IsShown() and ui.launcher:IsVisible())
c.event("CHAT_MSG_WHISPER", "Hey", "Mira Vale")
assert(ui.launchBadge:IsVisible())
click(ui.launchBadge, "RightButton")
assert(ui.settings:IsVisible() and store:Unread() == 1, "right-clicking the unread count must not read a whisper")
click(ui.launchBadge)
assert(ui.input:IsVisible() and not ui.launchBadge:IsVisible() and ui.launcher:IsVisible())
ui.input:SetText("unsent")
click(ui.launcher, "RightButton")
assert(ui.settings:IsVisible(), "right-click the launcher in chat to open settings")
click(ui.back)
assert(ui.input:IsVisible() and ui.input:GetText() == "unsent")

local dir = "Interface\\AddOns\\iTell\\media\\fonts\\"
local regular = dir .. "OpenSans-Regular.ttf"
assert(ui.input:GetFont() == regular and ui.bubbles[1].body:GetFont() == regular)
assert(ui.title:GetFont() == dir .. "OpenSans-SemiBold.ttf")
click(ui.optionsButton)
click(ui.settings.sections[1])
click(ui.settings.topics[1])
local opacity, typeface = control("opacity"), control("typeface")
assert(opacity.value:GetText() == "95%" and ui.settings.controls[1].label:GetFont() == regular)
assert(opacity.slider:IsVisible())
opacity.slider:SetValue(5)
assert(store.options.opacity == 100)
opacity.slider:SetValue(4)
assert(store.options.opacity == 95)
opacity.slider:SetValue(3)
assert(store.options.opacity == 85)
local liberation = dir .. "LiberationSans-Regular.ttf"
local fonts = {
    {"Open Sans SemiBold", dir .. "OpenSans-SemiBold.ttf"},
    {"Game chat", "Fonts/narrow.ttf"}, {"Liberation Sans", liberation},
    {"Game UI", STANDARD_TEXT_FONT}, {"Open Sans", regular},
}
for _, font in ipairs(fonts) do
    c.choose(typeface, font[1])
    for _, obj in ipairs({ui.nameBox, ui.search, ui.input, ui.bubbles[1].body, ui.bubbles[1].stamp,
                           ui.rows[1].preview, ui.recipient, typeface.label, typeface.value}) do
        assert(obj:GetFont() == font[2], "font not applied immediately to " .. obj:GetText())
    end
    assert(select(2, ui.input:GetFont()) == 16, "changing the font must preserve text size")
end
c.choose(typeface, "Liberation Sans")
c.event("PLAYER_LOGOUT")
c, ui, store = load()
assert(ui.launcher:IsVisible() and store.options.opacity == 85)
c.click(ui.launcher)
assert(ui.input:GetFont() == liberation and ui.bubbles[1].body:GetFont() == liberation)
assert(ui.frame:IsVisible() and ui.launcher:IsVisible())
c.click(ui.optionsButton)
ui:ResetAppearance()
assert(ui.input:GetFont() == regular and store.options.opacity == 95 and store.options.launcher == "always")
-- A newly added font file may be unavailable until the client restarts.
local setFont = ui.input.SetFont
ui.input.SetFont = function(object, file, ...)
    if file == liberation then error("font unavailable") end
    setFont(object, file, ...)
end
c.choose(control("typeface"), "Liberation Sans")
assert(ui.input:GetFont() == STANDARD_TEXT_FONT, "font exceptions must fall back to the game UI")
c.choose(control("typeface"), "Open Sans")
assert(ui.input:GetFont() == regular, "a nil return alone need not indicate failure")
c.click(ui.settings.sections[2])
c.click(ui.settings.topics[3])
c.choose(control("launcher"), "Only with unread")
assert(not ui.launcher:IsVisible())
c.click(ui.minimize)
assert(not ui.launcher:IsVisible())
c.event("CHAT_MSG_WHISPER", "Another whisper", "Mira Vale")
assert(ui.frame:IsShown() and not ui.launcher:IsVisible())

-- If the first load fails, the whisper handlers still register and a later
-- window opening retries the user's preferred font.
iTellDB = {}
local late = dofile("tests/client.lua")
local widget = getmetatable(UIParent).__index
local original = widget.SetFont
local ready = false
function widget:SetFont(path, ...)
    if not ready and path:find("OpenSans", 1, true) then error("font not loaded") end
    return original(self, path, ...)
end
local ns = late.load()
late.event("ADDON_LOADED", addon)
assert(ns.ui.title:GetFont() == STANDARD_TEXT_FONT)
ready = true
late.event("CHAT_MSG_WHISPER", "Hello", "Sky Ash")
assert(ns.ui.frame:IsVisible() and ns.ui.input:GetFont() == regular and ns.ui.bubbles[1].body:GetText() == "Hello")
print("appearance: migration, launcher modes, built-in fonts, message sizes, opacity, reload and reset passed")
