local function load()
    local c = dofile("tests/client.lua")
    local ns = c.load()
    c.event("ADDON_LOADED", "iTell")
    return c, ns.ui, ns
end

local function appearance(c, ui)
    ui:ShowOptions()
    c.click(ui.settings.sections[1])
    c.click(ui.settings.topics[1])
    return ui.settings.controls[3]
end

local function entries(c, row)
    local labels, selected = {}, nil
    local menu = c.click(row.dropdown)
    for _, entry in ipairs(menu) do
        assert(not labels[entry.label], "duplicate font label " .. entry.label)
        labels[entry.label] = entry
        if entry.checked(entry.data) then
            assert(not selected, "multiple fonts selected")
            selected = entry.label
        end
    end
    assert(selected and selected == row.value:GetText(), "caption and selection disagree")
    return labels, menu
end

-- A native font may have many sizes, a global name, or only an API object.
local native = "Interface\\AddOns\\Fable\\Quill.ttf"
local function face(path)
    return {GetFont=function() return path, 15, "" end}
end
FableTitle = face(native)
function FableTitle:GetFontObjectForAlphabet(alphabet)
    if alphabet == "russian" then return face("Interface/AddOns/Fable/Quill-Cyrillic.ttf") end
end
function GetFonts()
    return {"FableTitle", face("interface/addons/FABLE/quill.TTF"), "NoGlobal", "Missing",
        {GetFont=function() error("unavailable") end}, face("Fonts\\arialn.ttf"), face("Fonts/.ttf")}
end
function GetFontInfo(name)
    if name == "NoGlobal" then return {fontObject=face("Fonts/Ink.otf")} end
end
UNIT_NAME_FONT = "Fonts/Names.ttf"
DAMAGE_TEXT_FONT = "Fonts/Numbers.ttf"

local c, ui, ns = load()
c.event("PLAYER_LOGIN")
c.event("CHAT_MSG_WHISPER", "Hello", "Mira Vale")
local row = appearance(c, ui)
local labels, menu = entries(c, row)
assert(labels.Quill and labels.Ink and labels["Arial Narrow"], "native faces missing")
assert(labels.Names and labels.Numbers, "missing world text fonts")
assert(labels["Quill-Cyrillic"], "missing a font family's alternate alphabet")
assert(#menu == 11, "list each file once regardless of size, case and slashes")
C_UIFileAsset = {IsKnownFile=function(path)
    local file = path:lower():gsub("/", "\\")
    return file == "fonts\\skurri.ttf" or file == "fonts\\arheiuhk_bd.ttf"
end}
labels = entries(c, row)
assert(labels.Skurri and labels["AR HeiUHK BD"], "missing game files without an active font object")
C_UIFileAsset = nil
c.choose(row, "Quill")
assert(ui.input:GetFont() == native and ui.bubbles[1].body:GetFont() == native)

-- A pack registering after the panel opens should appear on the next click.
local path = "Interface/AddOns/Paper/Blue.otf"
local shared = {
    ["|cff0088ffBlue Jay|r"]=path, ["Handwriting"]=native, ["Blank"]="", ["Bad"]={}, ["Wrong"]="Paper.tga",
    ["Open Sans"]="Interface/AddOns/Paper/Other.ttf",
    ["Bundled copy"]="Interface/AddOns/iTell/media/fonts/OpenSans-Regular.ttf",
}
local library = {HashTable=function(_, kind) if kind == "font" then return shared end end}
LibStub = setmetatable({}, {__call=function(_, name, silent)
    if name == "LibSharedMedia-3.0" and silent then return library end
end})
ns.locales.enUS = {["Blue Jay"]="unrelated translation"}
labels, menu = entries(c, row)
assert(labels.Handwriting and not labels.Quill and labels["Blue Jay"])
assert(not labels.Blank and not labels.Bad and not labels["Bundled copy"])
assert(#menu == 13, "distinct files with matching names must remain accessible")
assert(row.value:GetText() == "Handwriting" and ui.input:GetFont() == native)
c.choose(row, "Blue Jay")
assert(ui.input:GetFont() == path and ui.title:GetFont() == path)
assert(ui.bubbles[1].body:GetFont() == path and row.value:GetText() == "Blue Jay")
local choice = ui.opts.typeface
local stub = LibStub
LibStub = nil
assert(entries(c, row)["Blue Jay"], "a temporary lookup failure must keep the active choice")
c.click(row.paired.more) -- 15
c.click(row.paired.more) -- 16
c.click(row.paired.more) -- 18
assert(ui.input:GetFont() == path and select(2, ui.input:GetFont()) == 18)
LibStub = stub
shared.Skurri = "Fonts\\SKURRI_CYR.TTF"
shared["Skurri Regular"] = "Fonts\\SKURRI.TTF"
for i = 1, 80 do
    local name = ("Sample %02d"):format(i)
    shared[name] = "Interface/AddOns/Paper/" .. name .. ".ttf"
end
labels, menu = entries(c, row)
assert(labels.Skurri and labels["Skurri Cyrillic"], "distinguish game fonts with the same shared label")
assert(#menu == 95 and menu.scrollHeight and menu.scrollHeight > 0, "long lists need scrolling")
assert(labels["Sample 80"] and ui.opts.typeface == choice)
for i = 7, #menu do
    assert(menu[i-1].label:lower() <= menu[i].label:lower(), "discovered fonts should be sorted")
end
c.event("PLAYER_LOGOUT")

-- This time iTell loads before the pack. The saved choice must survive.
LibStub = nil
c, ui = load()
LibStub = stub
c.event("PLAYER_LOGIN")
assert(ui.opts.typeface == choice and ui.input:GetFont() == path, "late provider lost on reload")
row = appearance(c, ui)
assert(row.value:GetText() == "Blue Jay")
ui:ResetAppearance()
assert(ui.opts.typeface == "open" and ui.input:GetFont():find("OpenSans-Regular.ttf", 1, true))
c.choose(row, "Sample 80")
c.event("PLAYER_LOGOUT")
c, ui = load()
assert(ui.input:GetFont() == "Interface/AddOns/Paper/Sample 80.ttf", "reload before opening options")

-- A provider can finish registering during its own PLAYER_LOGIN callback.
local afterLogin
C_Timer = {After=function(_, callback) afterLogin = callback end}
LibStub = nil
c, ui = load()
c.event("PLAYER_LOGIN")
LibStub = stub
if afterLogin then afterLogin() end
assert(ui.input:GetFont() == "Interface/AddOns/Paper/Sample 80.ttf", "lost font registered during login")
C_Timer = nil

-- Missing providers should leave the bundled choices usable.
LibStub = function() error("no library") end
GetFonts = function() error("no names") end
UNIT_NAME_FONT, DAMAGE_TEXT_FONT = nil, nil
c, ui = load()
c.event("PLAYER_LOGIN")
row = appearance(c, ui)
labels, menu = entries(c, row)
assert(#menu == 5 and ui.opts.typeface == "open" and row.value:GetText() == "Open Sans")
print("fonts: native and shared discovery, deduplication, scrolling, load order and fallback passed")
assert(row.subtitle:IsVisible() and row.subtitle:GetText():find("unavailable"),"indicate fallback to the bundled font")
c.choose(row,"Game UI")
assert(not row.subtitle:IsVisible() or not row.subtitle:GetText():find("unavailable"))
print("fonts: missing saved font is reported until an explicit selection")
