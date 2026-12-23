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

-- Menu actions run through the same callbacks as WoW's native menus.
local choices
local function submenu()
    local entries = {}
    function entries:CreateButton(label, action)
        local child = submenu()
        self[label] = action or child
        return child
    end
    function entries:CreateDivider() end
    function entries:CreateTitle() end
    return entries
end
MenuUtil = {CreateContextMenu=function(owner, build)
    choices = submenu()
    build(owner, choices)
end}

iTellDB = {options={popup="never", focus=false, insertLinks=false}, insertLinksMigrated=true,
    optionPages={window="History", game="Alerts"}}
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
assert(menu.section == 4 and menu.topic == 1, "migrate the old Alerts page to Notifications")
assert(menu.controls[1].value:GetText() == "Never")
choose(menu.controls[2], "Bell")
assert(#client.sounds == 1 and client.sounds[1] == 12889)
local function selectTopic(c, panel, section, topic)
    if panel.picker:IsVisible() then
        c.click(panel.picker)
        assert(choices[ns.settingsSections[section].name], "missing section in the compact picker")()
    else
        c.click(panel.sections[section])
    end
    c.click(panel.topics[topic])
    assert(panel.section == section and panel.topic == topic)
end
selectTopic(client, menu, 2, 3)
choose(menu.controls[1], "Hidden")
assert(not ui.launcher:IsVisible())

-- Editing the menu leaves the active whisper and its unsent text alone.
SlashCmdList.ITELL("Mira Vale")
ui.input:SetText("draft")
event("CHAT_MSG_WHISPER_INFORM", "Hello", "Mira Vale")
assert(ui.bubbles[1].day:IsVisible())
click(menu.topics[1])
choose(menu.controls[4], "120%")
assert(ui.frame:GetScale() == 1.2)
click(menu.tools)
choices["Reset appearance"]()
assert(ui.frame:GetScale() == 1 and iTellDB.options.popup == "never")
selectTopic(client, menu, 3, 3)
click(menu.controls[4].switch)
click(menu.topics[2])
assert(menu.controls[1].state:GetText() == "On", "turn on continued typing once for existing characters")
assert(ui.opts.insertLinks == false, "leave the Shift-click opt-out alone")
click(menu.controls[1].switch)
assert(not ui.bubbles[1].day:IsVisible())
assert(ui.chat:IsVisible() and ui.input:GetText() == "draft")
SlashCmdList.ITELL("history")
assert(ui.rows[1].preview:GetText() == "Hello")
selectTopic(client, menu, 6, 2)
click(menu.controls[3].switch)
assert(ui.rows[1].preview:GetText() == "Open tab")

-- The settings surfaces share values but keep their own sections and topics.
SlashCmdList.ITELL("options")
local window = ui.settings
assert(not ui.sidebarToggle:IsVisible(), "reserve the settings toolbar for search")
assert(window.section == 6 and window.topic == 2, "migrate the old History page independently")
selectTopic(client, window, 4, 1)
assert(window.controls[2].value:GetText() == "Bell")
selectTopic(client, window, 2, 3)
selectTopic(client, menu, 2, 3)
assert(menu.controls[6].switch:IsVisible(), "missing minimap switch in game settings")
click(menu.controls[6].switch)
assert(window.controls[6].state:GetText() == "Off" and not ui.launcher:IsVisible())
selectTopic(client, menu, 6, 2)
choose(menu.controls[1], "This session")
assert(menu.confirmRetention:IsVisible())
click(menu.confirmRetention.confirm)
assert(menu.privacy:IsVisible() and window.controls[1].value:GetText() == "Hidden")
menu.lookup:SetText("history")
assert(menu.privacy:IsVisible(), "keep the history warning beside filtered retention settings")
click(menu.clearFilters)
assert(menu.privacy:IsVisible() and menu.lookup:GetText() == "")
selectTopic(client, window, 6, 2)
assert(window.privacy:IsVisible())
choose(window.controls[1], "7 days")
assert(not menu.privacy:IsVisible() and menu.controls[1].value:GetText() == "7 days")
canvas:Hide()
choose(window.controls[1], "90 days")
canvas:Show()
assert(menu.controls[1].value:GetText() == "90 days" and #client.sounds == 1)

-- Shortening the transcript behind the Options window must not read a whisper.
click(ui.back)
assert(ui.optionsButton:IsVisible() and ui.historyButton:IsVisible() and not window.header:IsVisible())
for i = 1, 30 do event("CHAT_MSG_WHISPER_INFORM", "Line " .. i, "Mira Vale") end
ui:Scroll(ui.bottom - 10)
event("CHAT_MSG_WHISPER", "Unread", "Mira Vale")
assert(ui.store:Unread() == 1)
local bottom = ui.bottom
selectTopic(client, menu, 1, 2)
choose(menu.controls[4], "Tight")
assert(ui.bottom < bottom and not ui:AtEnd())
assert(ui.store:Unread() == 1 and ui.latest:IsVisible())
menu.lookup:SetText("sidebarWidth")
choose(menu.controls[1], "180")
assert(ui.side:IsVisible() and ui.side:GetWidth() == 180 and ui.chat:GetWidth() == 560)
choose(menu.controls[1], "280")
assert(ui.side:GetWidth() == 280 and ui.chat:GetWidth() == 520)
assert(ui.store:Unread() == 1 and ui.latest:IsVisible() and ui.input:GetText() == "draft")
menu.lookup:SetText("slim rail")
assert(menu.controls[1].field==ns.fields.sidebarRail and menu.controls[1].state:GetText()=="Off")
click(menu.controls[1].switch)
assert(ui.opts.sidebarRail and ui.opts.sidebarWidth==280 and ui.frame:GetWidth()==800)
assert(ui.store:Unread()==1 and ui.latest:IsVisible() and ui.input:GetText()=="draft")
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
window, menu = second.ui.settings, second.ui.menuSettings
assert(window.section == 6 and window.topic == 2 and menu.section == 1 and menu.topic == 2,
    "both settings views should reopen their own last topic after reload")
window.lookup:SetText("sidebarRail")
assert(second.ui.opts.sidebarRail and window.controls[1].state:GetText()=="On", "restore the rail after reload")
late.click(window.controls[1].reset)
assert(not second.ui.opts.sidebarRail and second.ui.opts.sidebarWidth==280)
late.click(window.clear)
selectTopic(late, menu, 3, 2)
local typing = menu.controls[1]
assert(typing.field == second.fields.focus and typing.state:GetText() == "Off", "remember the opt-out after reload")
late.click(typing.reset)
assert(typing.state:GetText() == "On", "reset restores continued typing")
selectTopic(late, menu, 4, 1)
assert(menu.controls[2].value:GetText() == "Bell")

-- Both the compact picker and the wide section rail leave room for the
-- selected topic, all live controls and the What's New shortcut.
local function left(w) return select(4, w:GetPoint()) end
local function right(w) return left(w) + w:GetWidth() end
local function top(w) return -select(5, w:GetPoint()) end
local function bottom(w) return top(w) + w:GetHeight() end
local function checkLayout(panel)
    local visible = {}
    local function check(w)
        if not w:IsVisible() then return end
        local parent = w:GetParent()
        assert(left(w)>=0 and top(w)>=0 and right(w)<=parent:GetWidth() and bottom(w)<=parent:GetHeight(),
            "settings control outside its parent")
        for _, other in ipairs(visible) do
            if other:GetParent()==parent then
                assert(right(w)<=left(other) or right(other)<=left(w) or bottom(w)<=top(other) or bottom(other)<=top(w),
                    "overlapping controls on "..panel.section.."/"..panel.topic)
            end
        end
        visible[#visible+1] = w
    end
    for _, w in ipairs({panel.lookup, panel.changed, panel.tools, panel.whatsNew, panel.picker, panel.preview,
        panel.custom, panel.info, panel.resetSection, panel.clearFilters, panel.heading, panel.results, panel.prev,
        panel.next, panel.privacy}) do
        check(w)
    end
    if panel.testToast:IsVisible() then
        local test, info = panel.testToast, panel.info
        assert(info:IsVisible() and test:GetParent()==info)
        check(test)
        assert(right(info.detail)<=left(test) and right(info.title)<=left(test))
    end
    for _, button in ipairs(panel.sections) do check(button) end
    for _, button in ipairs(panel.topics) do check(button) end
    for _, row in ipairs(panel.controls) do check(row.frame) end
    if panel == window then
        assert(second.ui.back:IsVisible() and second.ui.minimize:IsVisible())
        assert(not second.ui.optionsButton:IsVisible() and not second.ui.historyButton:IsVisible()
            and not second.ui.sidebarToggle:IsVisible())
        assert(right(second.ui.back) <= left(panel.lookup) and right(panel.changed) <= left(second.ui.minimize))
    end
end
assert(window.sections[1]:IsVisible() and not window.picker:IsVisible())
assert(menu.picker:IsVisible() and not menu.sections[1]:IsVisible())
for _, panel in ipairs({window, menu}) do
    local news = panel.whatsNew
    assert(not second.ui.whatsNew:IsVisible() and not panel.clear:IsVisible())
    for _, width in ipairs({520, 699, 700, 1040}) do
        local height = width == 1040 and 860 or 398
        if panel == window then
            second.ui.frame:SetSize(width, height)
        else
            canvas:SetSize(width+12, height+32)
        end
        assert(panel.picker:IsVisible() == (width < 700) and panel.sections[1]:IsVisible() == (width >= 700))
        assert(panel.lookup.prompt:GetUnboundedStringWidth() <= panel.lookup.prompt:GetWidth(),
            "search prompt clipped at width "..width)
        for index, section in ipairs(second.settingsSections) do
            for topic in ipairs(section.topics) do
                selectTopic(late, panel, index, topic)
                assert(news:IsVisible() and not panel.prev:IsVisible() and not panel.next:IsVisible())
                checkLayout(panel)
            end
        end
    end
    local previous, topic = panel.section, panel.topic
    panel.lookup:SetText("sidebarWidth")
    assert(panel.results:GetText() == "1 setting" and not panel.topics[topic]:IsVisible())
    assert(panel.clearFilters:IsVisible() and not panel.resetSection:IsVisible())
    assert(not panel.next:IsVisible() and not panel.prev:IsVisible(), "no arrows for a single result")
    assert(panel.controls[1].field == second.fields.sidebarWidth)
    late.click(news)
    assert(second.ui.changelog:IsVisible())
    late.click(second.ui.changelog.done)
    assert(news:IsVisible() and panel.lookup:GetText()=="sidebarWidth")
    assert(panel.clear:IsVisible() and panel.clear:GetParent() == panel.lookup)
    assert(right(panel.clear) <= panel.lookup:GetWidth() and panel.lookup._insets[2] >= panel.lookup:GetWidth()-left(panel.clear))
    late.click(panel.clear)
    assert(panel.topics[topic]:IsVisible() and not panel.clear:IsVisible())
    late.click(panel.changed)
    assert(panel.clear:IsVisible() and panel.results:IsVisible() and news:IsVisible())
    for _, row in ipairs(panel.controls) do
        if row.frame:IsVisible() then assert(second.ui.opts[row.field[1]] ~= row.field.default) end
    end
    late.click(panel.clearFilters)
    assert(not panel.changedOnly and panel.section == previous and panel.topic == topic and not panel.results:IsVisible())
    panel.lookup:SetText("a")
    assert(panel.next:IsEnabled() and not panel.prev:IsEnabled() and panel.results:GetText():find("Page 1 of"))
    checkLayout(panel)
    late.click(panel.next)
    assert(panel.prev:IsEnabled() and panel.results:GetText():find("Page 2 of"))
    panel.lookup:SetText("unmatched search")
    assert(panel.results:GetText() == "No matching settings" and not panel.next:IsEnabled())
    late.fire(panel.lookup, "OnEscapePressed")
    assert(panel.topics[topic]:IsVisible() and not panel.clear:IsVisible())
    panel.lookup:SetText("sidebarWidth")
    late.click(panel.controls[1].location)
    assert(panel.section == 2 and panel.topic == 1 and panel.controls[2].field == second.fields.sidebarWidth)
    assert(panel.lookup:GetText() == "" and not panel.results:IsVisible())
end
selectTopic(late, window, 7, 1)
selectTopic(late, menu, 7, 1)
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
selectTopic(late, menu, 5, 2)
local social = menu.controls[3]
assert(social.field[1]=="socialActions")
late.click(social.switch)
late.event("PLAYER_LOGOUT")
local after = second.NewStore(iTellDB).options
assert(after.reactions==false and after.socialActions==true)
assert(after.showTyping==false and after.shareTyping==false)
print("settings: AddOns registration, layout, migration, filtering, shared values and independent navigation passed")
