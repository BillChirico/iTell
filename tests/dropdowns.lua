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
             "Midnight", "Emerald", "Crimson", "Rose", "Graphite", "WoW Classic", "Class Color", "Custom"},
    scale = {"80%", "90%", "100%", "110%", "120%", "130%"},
    typeface = {"Open Sans", "Open Sans SemiBold", "Liberation Sans", "Game UI", "Game chat"},
    font = {"12", "13", "14", "15", "16", "18", "20"},
    opacity = {"65%", "75%", "85%", "95%", "100%"},
    clock = {"24 hour", "12 hour", "Hidden"},
    spacing = {"Tight", "Normal", "Roomy", "Wide"},
    retention = {"This session", "1 day", "7 days", "30 days", "90 days", "No time limit"},
}
local seen = {}
for page = 1, 4 do
    c.click(ui.settings.categories[page])
    for _, row in ipairs(ui.settings.controls) do
        if row.frame:IsVisible() then
            local key = row.field[1]
            assert(row.dropdown, "missing dropdown control for " .. key)
            if expected[key] then
                seen[key] = true
                assert(row.dropdown:IsVisible() and not row.switch:IsVisible())
                local initial, sounds = store.options[key], #c.sounds
                local menu = c.click(row.dropdown)
                assert(#menu == #expected[key], "incomplete menu for " .. key)
                assert(initial == store.options[key] and #c.sounds == sounds, "opening a menu changed a preference")
                for i, label in ipairs(expected[key]) do
                    local e = menu[i]
                    assert(e.label == label, "wrong item or order in " .. key)
                    assert(e.checked(e.data) == (label == row.value:GetText()), "incorrect selected state")
                end
                -- Choose the last option directly. Reopen to verify the new selection.
                local last = expected[key][#menu]
                c.choose(row, last)
                assert(row.value:GetText() == last, "caption did not update for " .. key)
                local entries = c.click(row.dropdown)
                for i, e in ipairs(entries) do assert(e.checked(e.data) == (i == #entries)) end
            else
                assert(type(store.options[key]) == "boolean" and row.switch:IsVisible() and not row.dropdown:IsVisible())
            end
        end
    end
end
for key in pairs(expected) do assert(seen[key], "missing setting " .. key) end
assert(store.options.scale == 130 and store.options.font == 20 and store.options.retention == -1)
assert(#c.sounds == 1, "preview only the chosen sound")
c.click(ui.settings.categories[2])
c.click(ui.settings.resetLook)
assert(store.options.scale == 100 and store.options.font == 14 and store.options.opacity == 95)
assert(store.options.sound == "raid" and store.options.retention == -1)
print("dropdowns: 11 original menus, saved selections, direct choices, switches and reset passed")
