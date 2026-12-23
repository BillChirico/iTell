local c = dofile("tests/client.lua")
local ns = c.load()
c.event("ADDON_LOADED", "iTell")
local ui, store = ns.ui, ns.store
SlashCmdList.ITELL("options")

-- The lists should show every value, in human order, with the saved one checked.
local expected = {
    popup = {"Outside combat", "Always", "Never"},
    sound = {"Game sound only", "Whisper", "Map ping", "Bell", "Battle.net", "Quest complete",
             "Epic loot", "Page turn", "Soft click", "Ready check", "Raid warning"},
    launcher = {"When minimized", "Always", "Only with unread", "Hidden"},
    theme = {"iMessage Blue", "Lagoon", "Ember", "Orchid", "iMessage Dark", "iMessage Light",
             "Midnight", "Emerald", "Crimson", "Rose", "Graphite", "World of Warcraft Forever", "WoW Classic",
            "Discord", "WhatsApp", "Telegram", "OLED Black", "Frost", "Alliance", "Horde",
            "Arcane", "Fel", "Holy", "Blood", "Nord", "Solarized", "Catppuccin", "Class Color", "Custom"},
    scale = {"80%", "90%", "100%", "110%", "120%", "130%"},
    typeface = {"Open Sans", "Open Sans SemiBold", "Liberation Sans", "Game UI", "Game chat"},
    font = {"12", "13", "14", "15", "16", "18", "20"},
    opacity = {"65%", "75%", "85%", "95%", "100%"},
    clock = {"24 hour", "12 hour", "Hidden"},
    spacing = {"Tight", "Normal", "Roomy", "Wide"},
    retention = {"This session", "1 day", "7 days", "30 days", "90 days", "No time limit"},
}
local panel, seen = ui.settings, {}
local function checkMenu(row)
    local key = row.field[1]
    local choices = assert(expected[key], key)
    assert(row.dropdown:IsVisible() and not row.switch:IsVisible())
    local initial, sounds = store.options[key], #c.sounds
    local menu = c.click(row.dropdown)
    assert(#menu == #choices, "incomplete menu for " .. key)
    assert(initial == store.options[key] and #c.sounds == sounds, "opening a menu changed a preference")
    for i, label in ipairs(choices) do
        local e = menu[i]
        assert(e.label == label, "wrong item or order in " .. key)
        assert(e.checked(e.data) == (label == row.value:GetText()), "incorrect selected state")
    end
    if key == "theme" then
        local name = "World of Warcraft Forever"
        local base, accent = ui:Hex("base"), ui:Hex("accent")
        c.choose(row, name)
        assert(row.value:GetText() == name and row.value:GetUnboundedStringWidth() <= row.value:GetWidth(),
            "show the full theme name in Live preview")
        assert(ui:Hex("base") ~= base and ui:Hex("accent") ~= accent, "Forever fell back to iMessage Blue")
    end
    -- Choose the last option directly. Reopen to verify the new selection.
    local last = choices[#choices]
    c.choose(row, last)
    assert(row.value:GetText() == last, "caption did not update for " .. key)
    local entries = c.click(row.dropdown)
    for i, e in ipairs(entries) do assert(e.checked(e.data) == (i == #entries)) end
    seen[key] = true
end

-- The full preview retains native lists for the controls that now have
-- shortcuts in Appearance (swatches, a size stepper and an opacity slider).
c.click(panel.preview)
local browser = panel.browser
for i = 1, #browser.fields do
    local key = browser.selector.field[1]
    if key == "theme" or key == "font" or key == "opacity" then checkMenu(browser.selector) end
    c.click(browser.next)
end
c.click(browser.close)

for _, location in ipairs({{1,1}, {1,2}, {2,1}, {2,3}, {3,3}, {4,1}, {6,2}}) do
    ui:SettingsTopic(panel, unpack(location))
    for _, row in ipairs(panel.controls) do
        if row.frame:IsVisible() then
            local key = row.field[1]
            if key == "clock" then
                for i, label in ipairs(expected.clock) do
                    local button = row.segments[i]
                    assert(button.caption:GetText() == label)
                    c.click(button)
                    assert(store.options.clock == row.field[3][i])
                end
                seen.clock = true
            elseif expected[key] and not seen[key] then
                checkMenu(row)
            elseif type(store.options[key]) == "boolean" then
                assert(row.switch:IsVisible() and not row.dropdown:IsVisible())
            end
        end
    end
end
for key in pairs(expected) do assert(seen[key], "missing setting " .. key) end
assert(store.options.scale == 130 and store.options.font == 20 and store.options.retention == -1)
assert(#c.sounds == 1, "preview only the chosen sound")
ui:ResetAppearance()
assert(store.options.scale == 100 and store.options.font == 14 and store.options.opacity == 95)
assert(store.options.sound == "raid" and store.options.retention == -1)
print("dropdowns: native menus, clock choices, saved selections, switches and visual reset passed")
