local _, ns = ...
local hours, labels = {}, {}
for hour = 0, 23 do
    hours[#hours+1], labels[#labels+1] = hour, ("%02d:00"):format(hour)
end

ns.RegisterGroup({ "Focus",
    { "dndRaid", "Do Not Disturb in raids", {false,true} },
    { "dndDungeon", "In dungeons", {false,true} },
    { "dndBattleground", "In battlegrounds", {false,true} },
    { "quietHours", "Scheduled quiet hours", {false,true} },
    { "quietStart", "Start at local time", hours, labels, default=22 },
    { "quietEnd", "End at local time", hours, labels, default=8 },
    tip="Times use your computer clock. Matching times silence the whole day.",
})

ns.RegisterGroup({ "Toast layout",
    { "toastStack", "Different senders", {1,2,3,4}, {"Combine", "Stack up to 2", "Stack up to 3", "Stack up to 4"} },
    { "toastHover", "Pause dismissal on hover", {true,false} },
    { "toastDrag", "Allow dragging notifications", {true,false} },
    { "favoriteOnline", "Notify when favorites log in", {false,true} },
    tip="Use Notification tools to test alerts or reset the position.",
})
