local c = dofile("tests/client.lua")
local ns = c.load()
local click, fire = c.click, c.fire
local menu
MenuUtil = {CreateContextMenu = function(_, build)
    menu = {}
    function menu:CreateButton(label, fn)
        local child = {CreateButton=self.CreateButton}
        self[label] = fn or child
        self[#self+1] = label
        return child
    end
    build(nil, menu)
end}
c.event("ADDON_LOADED", "iTell")
local ui, store = ns.ui, ns.store
local bar = ui.lineTools
ui:ShowThread(store:Open(ns.Character("Mira Vale")))

local function messageMenu(text, outgoing)
    local thread = store.active
    store:Add(thread, text, outgoing or false)
    ui:RenderMessages()
    local bubble = assert(ui.drawn[#thread.lines])
    menu = nil
    fire(bubble, "OnMouseUp", "RightButton")
    return assert(menu), bubble
end

-- The submenu follows the message order, including links with the same visible name.
local helm = "|cnIQ4:|Hitem:45:17|h[Moon Helm |A:Quality:16:16|a]|h|r"
local plainHelm = "|Hitem:45|h[Moon Helm]|h"
local comparison = messageMenu("Compare " .. helm .. " with " .. plainHelm, true)
local choices = assert(comparison["Copy link"], "pick one of several links")
assert(#choices == 2 and choices[1] ~= choices[2])
choices[choices[2]]()
assert(bar.copy:GetText() == plainHelm and bar.copy:HasFocus())
choices[choices[1]]()
assert(bar.copy:GetText() == helm and bar.copy:HasFocus(), "preserve quality icons and item data")
local other = store:Open(ns.Character("Fen Grey"))
ui:ShowThread(other)
choices[choices[1]]()
assert(bar.copy:GetText() == "" and not bar:IsVisible(), "ignore a menu from another conversation")

for _, example in ipairs({
    {"See (HTTPS://Example.org/wiki/Map_(north)?x=1&y=2#Dock).", "HTTPS://Example.org/wiki/Map_(north)?x=1&y=2#Dock"},
    {"Use <http://example.org:8080/a%20b>!", "http://example.org:8080/a%20b"},
    {"Try www.example.org/Guild_(East).", "www.example.org/Guild_(East)"},
    {"Join discord.gg/AbC123!", "discord.gg/AbC123"},
    {"|cff00ff00https://example.org/mañana|r", "https://example.org/mañana"},
    {"[https://[2001:db8::1]]", "https://[2001:db8::1]"},
}) do
    local actions = messageMenu(example[1])
    assert(actions["Copy link"], "recognize " .. example[1])()
    assert(bar.copy:HasFocus() and bar.copy:GetText() == example[2], "copy just the address from " .. example[1])
    fire(bar.copy, "OnEnterPressed")
end

-- Clicking a URL selects it for Ctrl+C, while native links still use SetItemRef.
local mixed = "See www.example.org and " .. helm .. " at https://example.org/help."
local actions, webRow = messageMenu(mixed)
local displayed = webRow.body:GetText()
local destination = assert(displayed:match("|H([^|]+)|hhttps://example.org/help|h"), "make the address clickable")
assert(displayed:find(helm, 1, true) and other.lines[#other.lines].text == mixed)
store:Save()
local saved = iTellDB.history[1].lines[#other.lines]
assert(saved.text == mixed and not saved.links and not saved.linkText, "save the original whisper without UI markup")
local native
function SetItemRef(link) native = link end
GameTooltip = {
    SetOwner=function(self, owner) self.owner = owner end,
    IsOwned=function(self, owner) return self.owner == owner end,
    SetText=function(self, text) self.text = text end,
    Show=function() end,
    Hide=function(self) self.owner = nil end,
}
fire(webRow, "OnHyperlinkEnter", destination)
assert(GameTooltip.owner == webRow and GameTooltip.text == "Copy link", "explain the URL click")
fire(webRow, "OnHyperlinkLeave")
assert(not GameTooltip.owner)
local highlighted
function bar.copy:HighlightText(first, last)
    highlighted = self:HasFocus() and self:GetText():sub((first or 0)+1, last or -1)
end
fire(webRow, "OnHyperlinkClick", destination, "https://example.org/help", "LeftButton")
assert(highlighted == "https://example.org/help", "select the whole address in the focused copy box")
assert(not native and bar.copy:GetText() == "https://example.org/help" and bar.copy:HasFocus())
click(bar.close)
webRow = ui.drawn[#other.lines]
fire(webRow, "OnHyperlinkClick", destination, "https://example.org/help", "RightButton")
assert(not native and not bar:IsVisible(), "right-click leaves the menu in charge")
fire(webRow, "OnHyperlinkClick", "item:45:17", helm, "LeftButton")
assert(native == "item:45:17", "keep native item clicks")
actions["Select messages"]()
fire(ui.drawn[#other.lines], "OnHyperlinkClick", destination, "https://example.org/help", "LeftButton")
assert(bar.mode == "select" and not bar.copy:IsVisible(), "selecting a message must not open a link")
click(bar.close)

choices = actions["Copy link"]
assert(#choices == 3)
for i, expected in ipairs({"www.example.org", helm, "https://example.org/help"}) do
    choices[choices[i]]()
    assert(bar.copy:GetText() == expected)
end
actions["Copy message"]()
assert(bar.copy:GetText() == "See www.example.org and [Moon Helm ] at https://example.org/help.")
click(bar.close)

other.hidePreviews = true
fire(ui.drawn[#other.lines], "OnMouseUp", "RightButton")
local masked = menu["Copy link"]
assert(#masked == 3 and not table.concat(masked):find("example"), "respect contact preview privacy")
other.hidePreviews = nil
for _, text in ipairs({"v1.10.0 user@example.org", "https:// www.", "|Thttps://example.org/icon|t",
        "|Ahttps://example.org/atlas|a", "|Khttps://example.org/hidden|k", "|Hitellurl:1|h[Imitation]|h",
        "||Hitem:42||h[Not a link]||h", "|Hitem:42|h[broken]", "|Hitem:42|h[broken] " .. plainHelm}) do
    assert(not messageMenu(text)["Copy link"], "ignore " .. text)
end
store:SetPrivate(true)
local private = messageMenu("https://example.org/secret " .. helm)["Copy link"]
assert(#private == 2 and not table.concat(private):find("secret"), "hide private URLs in previews")
ui:SetOption(ns.fields.streamer, true)
private[private[1]]()
assert(not bar:IsVisible() and bar.copy:GetText() == "", "ignore a concealed conversation")
print("links: URL clicks, individual link copying, menu order and privacy passed")
