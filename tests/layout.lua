-- Exercise the installed paths, including assets the mock client would accept
-- even if the file were missing or its name had the wrong case.
local addon = "iTell"
local base = "Interface/AddOns/" .. addon .. "/"
local checked = {}
local function asset(path, folder)
    path = path:gsub("\\", "/")
    local prefix = base .. "media/" .. folder .. "/"
    assert(path:sub(1, #prefix) == prefix, "unexpected asset path: " .. path)
    if checked[path] then return end
    local file = assert(io.open(path:sub(#base + 1), "rb"))
    assert(file:read(1), "empty asset: " .. path)
    file:close()
    checked[path] = true
end

local metadata, modules = {}, {}
for line in io.lines(addon .. ".toc") do
    local key, value = line:match("^## (%w+):%s*(%S.-)%s*$")
    if key then metadata[key] = value end
    local path = line:match("^%s*([^#].-%.lua)%s*$")
    if path then
        path = path:gsub("\\", "/")
        assert(path:match("^src/"), "unexpected runtime module: " .. path)
        assert(not modules[path], "duplicate TOC entry: " .. path)
        modules[path] = true
    end
end
for _, path in ipairs(arg) do
    assert(modules[path], "missing TOC entry: " .. path)
end
assert(metadata.Title == addon)
assert(metadata.Author == "Bill Chirico")
assert(metadata.SavedVariables == "iTellLastSeenVersion, iTellBattleGroups", "share only release tracking and Battle.net groups")
assert(metadata.SavedVariablesPerCharacter == "iTellDB")
local icon = assert(metadata.IconTexture, "missing TOC icon")
asset(icon, "textures")

-- The minimap menu is shared with other add-ons and can be sorted between clicks.
local other = {text="iTell"} -- A matching title alone doesn't identify our entry.
local menu = {registeredAddons={other}}
function menu:UpdateDisplay()
    self.count = #self.registeredAddons
end
function menu:RegisterAddon(entry)
    table.insert(self.registeredAddons, entry)
    self:UpdateDisplay()
end
C_AddOns = {GetAddOnMetadata=function(name, key) return name == addon and metadata[key] end}
local client = dofile("tests/client.lua")
local ns = client.load()
-- The picker loads these full-color textures only after another client responds.
for i = 1, #ns.reactions do asset(ns.ReactionTexture(i), "textures") end
client.event("ADDON_LOADED", addon)
AddonCompartmentFrame = menu
client.event("PLAYER_LOGIN")
assert(ns.ui.title:GetText() == addon and ns.ui.launcher.hint:find(addon, 1, true))
assert(ns.ui.launcher.hint:find("Created by " .. metadata.Author, 1, true))
assert(ns.ui.frame == iTellWindow and UISpecialFrames[1] == "iTellWindow")
assert(menu.count == 2, "iTell should register one minimap icon by default")
assert(not metadata.AddonCompartmentFunc, "automatic registration would bypass the minimap setting")
local entry = menu.registeredAddons[2]
assert(entry.text == addon and entry.icon == icon)
local toggle = entry.func
toggle()
assert(ns.ui.frame:IsVisible())
toggle()
assert(not ns.ui.frame:IsVisible())

local function checkUntinted(texture, name)
    local r, g, b = unpack(texture._color)
    assert(r == 1 and g == 1 and b == 1, name .. " should keep its original colors")
end

local logos = {}
local launcher = ns.ui.launcher
local disk
for _, object in ipairs(client.objects) do
    if object._path then asset(object._path, "textures") end
    if object._path == icon then logos[object:GetParent()] = object end
    if object:GetParent() == launcher and object._layer == "BACKGROUND" then disk = object end
end
ns.store:Set("theme", "Ember")
ns.ui:ApplyLook()
client.fire(launcher, "OnEnter")
client.fire(launcher, "OnLeave")
assert(launcher.icon._path:match("Chat%.tga$"), "floating button should show the speech bubble")
assert(launcher.icon:GetWidth() == 28 and launcher.icon:GetHeight() == 28)
checkUntinted(launcher.icon, "speech bubble")
assert(disk and disk._path:match("Round%.tga$") and disk.iTellRole == "accent")
local x, y = select(4, ns.ui.launchBadge:GetPoint())
assert(x == 27 and y == 5, "unread count should sit at the upper right")
for name, parent in pairs({header=ns.ui.title:GetParent(), compose=ns.ui.compose}) do
    local logo = assert(logos[parent], name .. " should show the TOC logo")
    checkUntinted(logo, name)
end
for _, face in ipairs({"open", "liberation"}) do
    ns.store:Set("typeface", face)
    ns.ui:ApplyLook()
    asset(ns.ui.title:GetFont(), "fonts")
    asset(ns.ui.input:GetFont(), "fonts")
end

menu.registeredAddons = {entry, other}
SlashCmdList.ITELL("options")
client.click(ns.ui.settings.sections[2])
client.click(ns.ui.settings.topics[3])
local switch = ns.ui.settings.controls[6].switch
assert(ns.ui.settings.controls[6].field == ns.fields.showMinimapIcon and switch:IsVisible(),
    "missing minimap switch in Window & layout > Launcher")
client.click(switch)
assert(menu.count == 1 and menu.registeredAddons[1] == other, "hide only iTell and refresh the count")
client.click(ns.ui.minimize)
assert(launcher:IsVisible(), "hiding the minimap icon must leave the floating button alone")
client.event("PLAYER_LOGOUT")

-- A hidden icon stays hidden across reloads and appearance resets.
local reload = dofile("tests/client.lua")
local loaded = reload.load()
reload.event("ADDON_LOADED", addon)
reload.event("PLAYER_LOGIN")
SlashCmdList.ITELL("reset")
SlashCmdList.ITELL("options")
local row = loaded.ui.settings.controls[6]
assert(row.field == loaded.fields.showMinimapIcon, "restore the Launcher topic after reload")
assert(row.state:GetText() == "Off" and #menu.registeredAddons == 1)
reload.click(row.switch)
assert(row.state:GetText() == "On" and menu.count == 2)
menu.registeredAddons[2].func()
assert(not loaded.ui.frame:IsVisible(), "restored minimap icon must toggle the current window")
reload.event("PLAYER_LOGOUT")

-- With the compartment already available, login must not add a second icon.
menu.registeredAddons = {other}
local ready = dofile("tests/client.lua")
ready.load()
ready.event("ADDON_LOADED", addon)
ready.event("PLAYER_LOGIN")
assert(#menu.registeredAddons == 2 and menu.registeredAddons[2].icon == icon)
print("layout: TOC, window, add-on compartment, bundled fonts and textures passed")
