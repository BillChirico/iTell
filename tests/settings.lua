local client = dofile("tests/client.lua")
local event, click, choose = client.event, client.click, client.choose
local canvas
Settings = {}
function Settings.RegisterCanvasLayoutCategory(panel, name)
    return {panel=panel, name=name}
end
function Settings.RegisterAddOnCategory(category)
    assert(category.name == "iTell" and not canvas, "expected one top-level iTell category")
    canvas = category.panel
end

iTellDB = {options={popup="never", focus=false, insertLinks=false}, insertLinksMigrated=true}
local ns = client.load()
event("ADDON_LOADED", "Other")
assert(not canvas)
event("ADDON_LOADED", "iTell")
event("PLAYER_LOGIN")
event("PLAYER_ENTERING_WORLD", true, false)
client.update(.05)
client.update(1)
assert(canvas, "iTell is missing from Options > AddOns")
assert(not canvas:IsVisible())
canvas:Show()
local ui, menu = ns.ui, ns.ui.menuSettings
assert(menu:IsVisible() and not ui.frame:IsShown())
click(ui.changelog.done)
assert(menu.whatsNew and menu.whatsNew:IsVisible(), "keep What's New in game settings after viewing")
click(menu.whatsNew)
assert(ui.changelog:IsVisible() and not ui.frame:IsShown())
click(ui.changelog.done)
assert(menu.controls[1].value:GetText() == "Never")
choose(menu.controls[2], "Bell")
assert(#client.sounds == 1 and client.sounds[1] == 12889)
choose(menu.controls[4], "Hidden")
assert(not ui.launcher:IsVisible())

-- Editing the menu leaves the active whisper and its unsent text alone.
SlashCmdList.ITELL("Mira Vale")
ui.input:SetText("draft")
event("CHAT_MSG_WHISPER_INFORM", "Hello", "Mira Vale")
assert(ui.bubbles[1].day:IsVisible())
click(menu.categories[2])
choose(menu.controls[2], "120%")
assert(ui.frame:GetScale() == 1.2)
click(menu.resetLook)
assert(ui.frame:GetScale() == 1 and iTellDB.options.popup == "never")
click(menu.categories[3])
click(menu.controls[2].switch)
assert(menu.controls[4].state:GetText() == "On", "turn on continued typing once for existing characters")
assert(ui.opts.insertLinks == false, "leave the Shift-click opt-out alone")
click(menu.controls[4].switch)
assert(not ui.bubbles[1].day:IsVisible())
assert(ui.chat:IsVisible() and ui.input:GetText() == "draft")
SlashCmdList.ITELL("history")
assert(ui.rows[1].preview:GetText() == "Hello")
click(menu.categories[4])
click(menu.controls[3].switch)
assert(ui.rows[1].preview:GetText() == "Open tab")

-- The two settings views share values while keeping their own selected page.
SlashCmdList.ITELL("options")
local window = ui.settings
assert(window.controls[2].value:GetText() == "Bell")
click(menu.categories[1])
assert(menu.controls[6].switch:IsVisible(), "missing minimap switch in game settings")
click(menu.controls[6].switch)
assert(window.controls[6].state:GetText() == "Off" and not ui.launcher:IsVisible())
click(menu.categories[4])
choose(menu.controls[1], "This session")
assert(menu.privacy:IsVisible() and window.controls[1].value:GetText() == "Never")
click(window.categories[4])
assert(window.privacy:IsVisible())
choose(window.controls[1], "7 days")
assert(not menu.privacy:IsVisible() and menu.controls[1].value:GetText() == "7 days")
canvas:Hide()
choose(window.controls[1], "90 days")
canvas:Show()
assert(menu.controls[1].value:GetText() == "90 days" and #client.sounds == 1)

-- Shortening the transcript behind the Options window must not read a whisper.
click(ui.back)
for i = 1, 30 do event("CHAT_MSG_WHISPER_INFORM", "Line " .. i, "Mira Vale") end
ui:Scroll(ui.bottom - 10)
event("CHAT_MSG_WHISPER", "Unread", "Mira Vale")
assert(ui.store:Unread() == 1)
local bottom = ui.bottom
click(menu.categories[3])
choose(menu.controls[3], "Tight")
assert(ui.bottom < bottom and not ui:AtEnd())
assert(ui.store:Unread() == 1 and ui.latest:IsVisible())
menu.lookup:SetText("sidebarWidth")
choose(menu.controls[1], "180")
assert(ui.side:IsVisible() and ui.side:GetWidth() == 180 and ui.chat:GetWidth() == 560)
choose(menu.controls[1], "280")
assert(ui.side:GetWidth() == 280 and ui.chat:GetWidth() == 520)
assert(ui.store:Unread() == 1 and ui.latest:IsVisible() and ui.input:GetText() == "draft")
click(menu.clear)
click(ui.latest)
assert(ui.store:Unread() == 0)
event("PLAYER_LOGOUT")
assert(iTellDB.options.retention == 90 and iTellDB.options.sound == "bell")

-- The Settings module can finish loading after iTell.
local api = Settings
Settings, canvas = nil, nil
local late = dofile("tests/client.lua")
local second = late.load()
late.event("ADDON_LOADED", "iTell")
SlashCmdList.ITELL("settings")
assert(second.ui.settings:IsVisible())
Settings = api
late.event("ADDON_LOADED", "Blizzard_Settings")
late.event("PLAYER_LOGIN")
assert(canvas, "missing settings after a delayed load")
canvas:Show()
assert(second.ui.settings.category == 4 and second.ui.menuSettings.category == 3,
    "both settings views should reopen their own last category after reload")
local typing = second.ui.menuSettings.controls[4]
assert(typing.state:GetText() == "Off", "remember the opt-out after reload")
late.click(typing.reset)
assert(typing.state:GetText() == "On", "reset restores continued typing")
late.click(second.ui.menuSettings.categories[1])
assert(second.ui.menuSettings.controls[2].value:GetText() == "Bell")

-- The category strip should use the whole row even on the last, shorter page.
local function left(w) return select(4, w:GetPoint()) end
local function right(w) return left(w) + w:GetWidth() end
local function top(w) return -select(5, w:GetPoint()) end
local function bottom(w) return top(w) + w:GetHeight() end
for _, panel in ipairs({second.ui.settings, second.ui.menuSettings}) do
    local news = panel.whatsNew
    assert(news:IsVisible() and not second.ui.whatsNew:IsVisible())
    assert(right(news) <= right(panel.tools) and bottom(news) < top(panel.example))
    assert(top(news) > bottom(panel.controls[6].frame) and top(news) > bottom(panel.custom))
    assert(left(news) > right(panel.resetLook) and left(news) > right(panel.testToast))
    local buttons = {panel.lookup, panel.changed, panel.preview, panel.tools}
    assert(left(panel.prev) == left(panel.lookup) and right(panel.next) == right(panel.tools),
        "align both toolbar rows with the settings list")
    for i = 2, #buttons do
        local b = buttons[i]
        assert(top(b) == top(panel.lookup) and bottom(b) == bottom(panel.lookup))
        assert(left(b) - right(buttons[i-1]) >= 6 and b:GetWidth() == panel.tools:GetWidth())
    end
    assert(top(panel.lookup) - bottom(panel.prev) >= 5)
    assert(top(panel.controls[1].frame) - bottom(panel.lookup) >= 6)
    assert(not panel.clear:IsVisible(), "no stray clear button on an empty search")
    while true do
        local first, last
        for _, b in ipairs(panel.categories) do
            if b:IsVisible() then
                first = first or b
                assert(b:GetWidth() == first:GetWidth() and (not last or left(b) >= right(last)))
                last = b
            end
        end
        local gap = left(first) - right(panel.prev)
        assert(gap >= 0 and gap <= 4 and left(panel.next) - right(last) == gap,
            "no empty category slot between the last button and the arrow")
        if not panel.next:IsEnabled() then break end
        late.click(panel.next)
    end
    late.click(panel.categories[#second.groups-1])
    local previous = panel.category
    panel.lookup:SetText("sidebarWidth")
    assert(panel.results:GetText() == "1 setting" and not panel.categories[previous]:IsVisible())
    late.click(news)
    assert(second.ui.changelog:IsVisible())
    late.click(second.ui.changelog.done)
    assert(news:IsVisible() and panel.lookup:GetText()=="sidebarWidth")
    assert(panel.clear:IsVisible() and panel.clear:GetParent() == panel.lookup)
    assert(right(panel.clear) <= panel.lookup:GetWidth() and panel.lookup._insets[2] >= panel.lookup:GetWidth()-left(panel.clear))
    late.click(panel.clear)
    assert(panel.categories[previous]:IsVisible() and not panel.clear:IsVisible())
    late.click(panel.changed)
    assert(panel.clear:IsVisible() and panel.results:IsVisible())
    late.click(panel.clear)
    assert(not panel.changedOnly and panel.category == previous and not panel.results:IsVisible())
    panel.lookup:SetText("a")
    assert(panel.next:IsEnabled() and not panel.prev:IsEnabled() and panel.results:GetText():find("Page 1 of"))
    late.click(panel.next)
    assert(panel.prev:IsEnabled() and panel.results:GetText():find("Page 2 of"))
    panel.lookup:SetText("unmatched search")
    assert(panel.results:GetText() == "No matching settings" and not panel.next:IsEnabled())
    late.fire(panel.lookup, "OnEscapePressed")
    assert(panel.categories[previous]:IsVisible() and not panel.clear:IsVisible())
end
local integration = second.fields.startWhispers.page
local contacts = second.fields.showGroupInvite.page
second.ui:Category(second.ui.settings, integration)
second.ui:Category(second.ui.menuSettings, integration)
local show = second.ui.settings.controls[3]
local share = second.ui.menuSettings.controls[4]
assert(show.field[1]=="showTyping" and show.state:GetText()=="On")
assert(share.field[1]=="shareTyping" and share.state:GetText()=="On")
late.click(show.switch)
assert(second.ui.menuSettings.controls[3].state:GetText()=="Off" and share.state:GetText()=="On")
late.click(share.switch)
assert(second.ui.settings.controls[4].state:GetText()=="Off")
assert(second.fields.nameClick.page==second.fields.navigation.page)
assert(second.fields.socialMenus.page==second.fields.navigation.page)
local reactions = second.ui.settings.controls[6]
assert(reactions.field[1]=="reactions" and reactions.state:GetText()=="On")
late.click(reactions.switch)
assert(second.ui.menuSettings.controls[6].state:GetText()=="Off")
second.ui:Category(second.ui.menuSettings, contacts)
local social = second.ui.menuSettings.controls[6]
assert(social.field[1]=="socialActions")
late.click(social.switch)
late.event("PLAYER_LOGOUT")
local after = second.NewStore(iTellDB).options
assert(after.reactions==false and after.socialActions==true)
assert(after.showTyping==false and after.shareTyping==false)
print("settings: AddOns registration, shared pages, shared values and independent navigation passed")
