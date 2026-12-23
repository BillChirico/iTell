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
            { "When minimized", "Always", "Only with unread", "Hidden" }, default="always" },
        { "flash", "Flash taskbar on whispers", { false, true } },
        { "showMinimapIcon", "Show minimap icon", { true, false } },
    },
    { "Appearance",
        { "theme", "Color theme", { "iMessage Blue", "Lagoon", "Ember", "Orchid", "iMessage Dark", "iMessage Light",
            "Midnight", "Emerald", "Crimson", "Rose", "Graphite", "World of Warcraft Forever", "WoW Classic",
            "Discord", "WhatsApp", "Telegram", "OLED Black", "Frost", "Alliance", "Horde",
            "Arcane", "Fel", "Holy", "Blood", "Nord", "Solarized", "Catppuccin", "Class Color", "Custom" } },
        { "scale", "Window size", { 80, 90, 100, 110, 120, 130 },
            { "80%", "90%", "100%", "110%", "120%", "130%" }, default=100 },
        { "typeface", "Font", { "open", "semibold", "liberation", "game", "chat" },
            { "Open Sans", "Open Sans SemiBold", "Liberation Sans", "Game UI", "Game chat" } },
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
        { "focus", "Keep typing after sending", { true, false } },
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
local function register(page, group)
    for i = 2, #group do
        local field = group[i]
        field.page = page
        if field.default == nil then field.default = field[3][1] end
        ns.fields[field[1]] = field
    end
end

for page, group in ipairs(ns.groups) do register(page, group) end

function ns.RegisterGroup(group)
    table.insert(ns.groups, group)
    register(#ns.groups, group)
end

ns.RegisterGroup({ "Window",
    { "tabCount", "Visible tabs", {2,3,4,5,6}, default=3 },
    { "compact", "Compact window", {false,true} },
    { "border", "Window border", {false,true} },
    { "shadow", "Window shadow", {false,true} },
    { "fade", "Fade when inactive", {false,true} },
    { "buttonSize", "Floating button size", {32,38,44,50,56,64}, default=44 },
    visual=true,
})
local palette = {"Theme","White","Charcoal","Blue","Sky","Teal","Green","Amber","Rose","Purple","Black"}
ns.RegisterGroup({ "Colors",
    { "incomingFill", "Incoming bubble", palette },
    { "outgoingFill", "Outgoing bubble", palette },
    { "incoming", "Incoming text", palette },
    { "outgoing", "Outgoing text", palette },
    { "badge", "Unread badge", palette },
    visual=true,
})
ns.RegisterGroup({ "Privacy",
    { "streamer", "Streamer mode", {false,true} },
    { "conceal", "Hide text in streamer mode", {true,false} },
    { "autoClose", "Close idle tabs after", {0,5,15,30,60,120},
        {"Never","5 minutes","15 minutes","30 minutes","1 hour","2 hours"} },
})
ns.groups[2].visual = true

function ns.Choice(field, value)
    for i, choice in ipairs(field[3]) do
        if choice == value then return i end
    end
end
