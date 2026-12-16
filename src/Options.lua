local _, ns = ...

-- Stable saved key, menu label, client sound kit and numeric fallback.
local alerts = {
    { "tell",  "Whisper",        "TELL_MESSAGE",                   3081 },
    { "ping",  "Map ping",       "MAP_PING",                       3175 },
    { "bell",  "Bell",           "ALARM_CLOCK_WARNING_3",         12889 },
    { "bnet",  "Battle.net",     "UI_BNET_TOAST",                 18019 },
    { "quest", "Quest complete", "IG_QUEST_LIST_COMPLETE",          878 },
    { "loot",  "Epic loot",      "UI_EPICLOOT_TOAST",             31578 },
    { "page",  "Page turn",      "IG_ABILITY_PAGE_TURN",            836 },
    { "click", "Soft click",     "IG_MAINMENU_OPTION_CHECKBOX_ON",  856 },
    { "ready", "Ready check",    "READY_CHECK",                    8960 },
    { "raid",  "Raid warning",   "RAID_WARNING",                   8959 },
}
local soundKeys, soundLabels = { "off" }, { "Game sound only" }
ns.sounds = {}
for _, alert in ipairs(alerts) do
    table.insert(soundKeys, alert[1])
    table.insert(soundLabels, alert[2])
    ns.sounds[alert[1]] = { kit=alert[3], id=alert[4] }
end

-- Each list follows its display order. Defaults can differ from the first item.
ns.groups = {
    { "Alerts",
        { "popup", "Open for incoming whispers", { "safe", "always", "never" },
            { "Outside combat", "Always", "Never" } },
        { "sound", "Whisper sound", soundKeys, soundLabels },
        { "quiet", "Silence extra sound in combat", { true, false } },
        { "launcher", "Floating button", { "minimized", "always", "unread", "off" },
            { "When minimized", "Always", "Only with unread", "Hidden" } },
        { "flash", "Flash taskbar on whispers", { false, true } },
        { "showMinimapIcon", "Show minimap icon", { true, false } },
    },
    { "Appearance",
        { "theme", "Color theme", { "iMessage Blue", "Lagoon", "Ember", "Orchid" } },
        { "scale", "Window size", { 80, 90, 100, 110, 120, 130 },
            { "80%", "90%", "100%", "110%", "120%", "130%" }, default=100 },
        { "typeface", "Font", { "open", "liberation", "game", "chat" },
            { "Open Sans", "Liberation Sans", "Game UI", "Game chat" } },
        { "font", "Message size", { 12, 13, 14, 15, 16, 18, 20 }, default=14 },
        { "opacity", "Background opacity", { 65, 75, 85, 95, 100 },
            { "65%", "75%", "85%", "95%", "100%" }, default=95 },
        { "lock", "Lock window and button", { false, true } },
    },
    { "Chat",
        { "clock", "Timestamps", { "24h", "12h", "off" },
            { "24 hour", "12 hour", "Hidden" } },
        { "dates", "Day separators", { true, false } },
        { "spacing", "Space between messages", { 2, 5, 8, 11 },
            { "Tight", "Normal", "Roomy", "Wide" }, default=5 },
        { "focus", "Keep typing after sending", { false, true } },
        { "enter", "Press Enter to send", { true, false } },
    },
    { "History",
        { "retention", "Keep history for", { 0, 1, 7, 30, 90, -1 },
            { "This session", "1 day", "7 days", "30 days", "90 days", "No time limit" }, default=30 },
        { "restore", "Restore tabs at login", { true, false } },
        { "previews", "Show previews in history", { true, false } },
    },
}
ns.fields = {}
for page, group in ipairs(ns.groups) do
    for i = 2, #group do
        local field = group[i]
        field.page = page
        if field.default == nil then field.default = field[3][1] end
        ns.fields[field[1]] = field
    end
end

function ns.Choice(field, value)
    for i, choice in ipairs(field[3]) do
        if choice == value then
            local label = field[4] and field[4][i]
            if type(choice) == "boolean" then label = choice and "On" or "Off" end
            return i, label or tostring(choice)
        end
    end
end
