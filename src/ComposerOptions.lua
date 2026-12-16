local _, ns = ...

ns.RegisterGroup({"Replies",
    {"firstUnread", "Open at first unread message", {true, false}},
    {"autoExpand", "Expand longer drafts", {false, true}},
    {"wheelZoom", "Ctrl + wheel changes text size", {true, false}},
    tip="Use Split to review long whispers. Each part needs its own click.",
})
