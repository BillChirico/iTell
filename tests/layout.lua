-- Exercise the installed paths, including assets the mock client would accept
-- even if the file were missing or its name had the wrong case.
local addon = "Bill's Chat"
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

local icon, modules = nil, {}
for line in io.lines(addon .. ".toc") do
    icon = line:match("^## IconTexture:%s*(%S.-)%s*$") or icon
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
asset(assert(icon, "missing TOC icon"), "textures")

local client = dofile("tests/client.lua")
local ns = client.load()
client.event("ADDON_LOADED", addon)
local headerLogo
for _, object in ipairs(client.objects) do
    if object._path then asset(object._path, "textures") end
    if object._path == icon and object:GetParent() == ns.ui.title:GetParent() then
        headerLogo = object
    end
end
assert(headerLogo and headerLogo.bcRole == "white", "header should show the TOC logo without tinting it")
for _, face in ipairs({"open", "liberation"}) do
    ns.store:Set("typeface", face)
    ns.ui:ApplyLook()
    asset(ns.ui.title:GetFont(), "fonts")
    asset(ns.ui.input:GetFont(), "fonts")
end
print("layout: TOC, bundled fonts and textures passed")
