local _, ns = ...

ns.RegisterGroup({ "Notifications",
    { "frequency", "Alert frequency", { 0, -1, 3, 5, 10, 30 },
        { "Every whisper", "First unread", "Every 3 seconds", "Every 5 seconds", "Every 10 seconds", "Every 30 seconds" } },
    { "alertActive", "Alert while reading", { true, false } },
    { "doNotDisturb", "Do not disturb", { false, true } },
    { "combatAlerts", "Combat alerts", { "normal", "silent", "summary" },
        { "Use Alerts settings", "Silent", "Summary afterward" } },
    { "priority", "Favorites bypass DND and limits", { false, true } },
    { "strangers", "Unknown senders", { "normal", "silent", "requests" },
        { "Normal", "Silent", "Message requests" } },
    tip="Open the bell to review unread messages and requests.",
})

ns.RegisterGroup({ "Toasts",
    { "toasts", "Show compact notifications", { false, true } },
    { "toastSeconds", "Show for", { 3, 5, 8, 12, 20 }, { "3 seconds", "5 seconds", "8 seconds", "12 seconds", "20 seconds" }, default=5 },
    { "toastCorner", "Position", { "TOPRIGHT", "TOPLEFT", "BOTTOMRIGHT", "BOTTOMLEFT", "TOP", "BOTTOM" },
        { "Top right", "Top left", "Bottom right", "Bottom left", "Top center", "Bottom center" } },
    { "toastScale", "Size", { 80, 100, 120, 150 }, { "80%", "100%", "120%", "150%" }, default=100 },
    { "toastPreview", "Show message previews", { true, false } },
    { "toastQuiet", "Hide toasts in combat", { true, false } },
    tip="Compact notifications replace automatic window opening.",
})

ns.RegisterGroup({ "Contacts",
    { "showStatus", "Show availability", { true, false } },
    { "classColor", "Class colors", { false, true } },
    { "classIcon", "Class icons", { false, true } },
    { "completeNames", "Suggest names as you type", { true, false } },
    { "showGroupInvite", "Show group invite option", { true, false } },
    { "socialActions", "Friend and ignore actions", { false, true } },
    tip="Press Tab in New whisper to open the first suggestion.",
})

ns.RegisterGroup({ "Details",
    { "showLevel", "Character level", { true, false } },
    { "showClass", "Character class", { true, false } },
    { "showZone", "Zone", { true, false } },
    { "showGuild", "Guild", { true, false } },
    { "showGame", "Battle.net game", { true, false } },
    tip="Details appear when available from your social lists.",
})

ns.RegisterGroup({ "Integration",
    { "hideWhispers", "Hide captured whispers in chat", { true, false } },
    { "startWhispers", "Start whispers in iTell", { true, false } },
    { "nameClick", "Open from player links", { "off", "alt", "ctrl", "shift" },
        { "Off", "Alt-click", "Ctrl-click", "Shift-click" } },
    { "socialMenus", "Add iTell to player menus", { false, true } },
    { "insertLinks", "Shift-click to insert links", { true, false } },
    { "reactions", "Message reactions", { true, false } },
    tip="These integrations are optional and depend on the game client.",
})
