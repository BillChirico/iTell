local _, ns = ...

ns.RegisterGroup({ "Messages",
    { "grouped", "Group consecutive messages", { false, true } },
    { "senderNames", "Show sender names", { false, true } },
    { "portraits", "Available player portraits", { false, true } },
    { "plainChat", "Compact left-aligned chat", { false, true } },
    { "bubbleWidth", "Maximum bubble width", { 55, 65, 74, 85, 95 },
        { "55%", "65%", "74%", "85%", "95%" }, default=74 },
    { "bubbleRadius", "Bubble corners", { 1, 5, 9, 13 },
        { "Square", "Small", "Medium", "Round" }, default=13 },
    visual=true,
})
ns.RegisterGroup({ "Time",
    { "timeMode", "Timestamp display", { "always", "hover", "gap", "relative" },
        { "Always", "On hover", "After a pause", "Relative" } },
    { "timeGap", "Pause between timestamps", { 1, 2, 5, 10, 15, 30 },
        { "1 minute", "2 minutes", "5 minutes", "10 minutes", "15 minutes", "30 minutes" }, default=5 },
    { "dayStyle", "Day labels", { "friendly", "date" }, { "Today and weekdays", "Full dates" } },
    { "linkTips", "Show item tooltips", { true, false } },
})
