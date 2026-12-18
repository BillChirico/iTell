local _, ns = ...
ns.RegisterGroup({ "Layout",
    { "layout", "Conversation list", {"tabs","sidebar"}, {"Tabs","Sidebar"}, default="sidebar" },
    { "sidebarWidth", "Sidebar width", {180,200,220,240,260,280}, default=220 },
    { "snap", "Snap to screen edges", {false,true} },
    { "unreadStrip", "Minimized unread strip", {false,true} },
    { "launchStyle", "Floating button icon", {"Chat","Bell","Tabs","Compose"}, {"Chat","Bell","Tabs","Pencil"} },
    { "launchRing", "Floating button border", {false,true} },
    visual=true,
})
ns.RegisterGroup({ "Shortcuts",
    { "followChat", "Follow WoW chat sends", {"always","open","never"}, {"Always","When open","Never"} },
    { "pulse", "Pulse on new whispers", {false,true} },
    { "navigation", "Arrow key navigation", {true,false} },
    { "nameClick", "Open from player links", { "off", "alt", "ctrl", "shift" },
        { "Off", "Alt-click", "Ctrl-click", "Shift-click" } },
    { "socialMenus", "Add iTell to player menus", { false, true } },
    tip="Use /it switch to find a conversation or /it last to switch back.",
})
