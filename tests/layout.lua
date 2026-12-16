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
assert(metadata.SavedVariablesPerCharacter == "iTellDB")
assert(metadata.AddonCompartmentFunc == "iTell_OnAddonCompartmentClick")
local icon = assert(metadata.IconTexture, "missing TOC icon")
asset(icon, "textures")

local client = dofile("tests/client.lua")
local ns = client.load()
client.event("ADDON_LOADED", addon)
assert(ns.ui.title:GetText() == addon and ns.ui.launcher.hint:find(addon, 1, true))
assert(ns.ui.launcher.hint:find("Created by " .. metadata.Author, 1, true))
assert(ns.ui.frame == iTellWindow and UISpecialFrames[1] == "iTellWindow")
local toggle = _G[metadata.AddonCompartmentFunc]
toggle()
assert(ns.ui.frame:IsVisible())
toggle()
assert(not ns.ui.frame:IsVisible())
local headerLogo
for _, object in ipairs(client.objects) do
    if object._path then asset(object._path, "textures") end
    if object._path == icon and object:GetParent() == ns.ui.title:GetParent() then
        headerLogo = object
    end
end
assert(headerLogo and headerLogo.iTellRole == "white", "header should show the TOC logo without tinting it")
for _, face in ipairs({"open", "liberation"}) do
    ns.store:Set("typeface", face)
    ns.ui:ApplyLook()
    asset(ns.ui.title:GetFont(), "fonts")
    asset(ns.ui.input:GetFont(), "fonts")
end
print("layout: TOC, window, add-on compartment, bundled fonts and textures passed")
