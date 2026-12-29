local _, ns = ...

-- Keep field ownership, validation, visual reset and profile eligibility in the
-- options modules. A topic references those same fields, including shortcuts.
local function topic(name, keys)
    local rows = {}
    for key, pair in keys:gmatch("(%w+)%+?(%w*)") do
        local field = assert(ns.fields[key], key)
        local second
        if pair ~= "" then second = assert(ns.fields[pair], pair) end
        rows[#rows+1] = {field, second}
    end
    return {name=name, rows=rows}
end

ns.settingsSections = {
    {name="Appearance", icon="Palette", topics={
        topic("General", "theme bubbleStyle typeface+font opacity senderNames"),
        topic("Bubbles", "bubbleStyle bubbleRadius bubbleWidth spacing bubbleOpacity grouped"),
        topic("Fonts", "typeface+font messageFont tabFont+tabSize timeFont+timeSize contactFont+contactSize"),
        topic("Colors", "incomingFill outgoingFill incoming outgoing badge"),
        topic("Background", "backdrop backdropTone backdropStrength opacity highContrast motion"),
    }},
    {name="Window & layout", icon="Layout", topics={
        topic("Layout", "layout sidebarWidth tabCount scale compact lock"),
        topic("Behavior", "snap unreadStrip autoClose fade border shadow"),
        topic("Launcher", "launcher buttonSize launchStyle launchRing pulse showMinimapIcon"),
        topic("Sidebar", "sidebarRail sidebarCompact sidebarRelative preserveUnread popoutLimit"),
        topic("Badge", "badgeCorner badgeMode launchFavorite launchOpacity launchLock launchPreview"),
    }},
    {name="Chat & replies", icon="SettingsChat", topics={
        topic("Messages", "plainChat grouped senderNames firstUnread linkTips doubleClick"),
        topic("Replies", "focus enter autoExpand wheelZoom navigation duplicateGuard"),
        topic("Time", "clock timeMode timeGap dates dayStyle"),
    }},
    {name="Notifications", icon="Bell", topics={
        topic("Alerts", "popup sound quiet frequency alertActive flash"),
        topic("Focus", "doNotDisturb combatAlerts priority dndRaid dndDungeon dndBattleground"),
        topic("Schedule", "quietHours quietStart quietEnd replyReminder"),
        topic("Toasts", "toasts toastSeconds toastCorner toastScale toastPreview toastQuiet"),
        topic("Stacking", "toastStack toastHover toastDrag favoriteOnline"),
    }},
    {name="Contacts", icon="Contacts", topics={
        topic("Display", "showStatus avatarMode classColor classIcon classAccent"),
        topic("Actions", "completeNames showGroupInvite socialActions favoriteOnline"),
        topic("Details", "showLevel showClass showZone showGuild showGame"),
    }},
    {name="Privacy & history", icon="Shield", topics={
        topic("Privacy", "streamer conceal strangers"),
        topic("History", "retention restore previews"),
    }},
    {name="WoW integration", icon="Plug", topics={
        topic("Whispers", "hideWhispers startWhispers showTyping shareTyping followChat reactions"),
        topic("Links & menus", "insertLinks nameClick socialMenus showGroupInvite socialActions"),
    }},
}

-- Resolve old category names to their closest new home. Persist English
-- identifiers, never translated captions or a position in a reordered list.
local oldPages = {
    Appearance="General", Styling="Bubbles", ["Text size"]="Fonts", Window="Layout",
    Chat="Messages", ["Toast layout"]="Stacking", Notifications="Alerts",
    Contacts="Display", Integration="Whispers", Shortcuts="Links & menus",
}

local entries, locations, saved = {}, {}, {}
for s, section in ipairs(ns.settingsSections) do
    for t, page in ipairs(section.topics) do
        page.id = section.name .. "/" .. page.name
        saved[page.id], saved[page.name] = {s,t}, {s,t}
        for _, row in ipairs(page.rows) do
            for _, field in ipairs(row) do
                if not locations[field] then
                    entries[#entries+1] = field
                    locations[field] = {section=s, topic=t, sectionName=section.name, topicName=page.name}
                end
            end
        end
    end
end

function ns.LastSettingsTopic(db, key)
    local id = type(db.optionPages) == "table" and db.optionPages[key]
    local position = saved[oldPages[id] or id]
    if position then return position[1], position[2] end
    return 1, 1
end

ns.settingLabels = {
    messageFont="Message font", tabFont="Tab font", tabSize="Tab text size",
    timeFont="Timestamp font", timeSize="Timestamp size", contactFont="Contact font", contactSize="Contact text size",
}

local synonyms = {
    popup="outside combat", doNotDisturb="dnd mute", sound="audio ping bell", quiet="mute sound", typeface="font text",
    font="font text", launcher="launcher icon", showMinimapIcon="addon compartment", toasts="toast popups",
    focus="reply typing", retention="save storage", avatarMode="portraits", insertLinks="item gear",
    layout=table.concat({"tabs channels sidebar split view party raid instance chat guild whispers",
        ns.L("Tabs"), ns.L("Sidebar"), ns.L("Channel sidebar"), ns.L("Channels"), ns.L("Split view"),
        ns.L("Party"), ns.L("Raid"), ns.L("Instance"), ns.L("Guild"), ns.L("Whispers")}, " "),
    sidebarRail="collapse expand pin shelf",
}

local themeTerms = {}
for i, name in ipairs(ns.fields.theme[3]) do
    local short = name:gsub("World of Warcraft", "WoW")
    themeTerms[i] = (" " .. name .. " " .. ns.L(name) .. " " .. short):lower()
end

local function matches(terms, words)
    for _, word in ipairs(words) do
        if not terms:find(word, 1, true) then return false end
    end
    return true
end

function ns.SettingsMatches(options, query, changedOnly)
    local words, results, count = {}, nil, 0
    local themeIndex
    for word in query:lower():gmatch("%S+") do words[#words+1] = word end
    if #words > 0 or changedOnly then results = {} end
    for _, field in ipairs(entries) do
        local key = field[1]
        local changed = options[key] ~= field.default
        if changed then count = count + 1 end
        if results and (not changedOnly or changed) then
            local where = locations[field]
            local group = ns.groups[field.page][1]
            local label = ns.settingLabels[key] or field[2]
            local terms = table.concat({key, label, ns.L(label), field[2], ns.L(field[2]), group, ns.L(group),
                where.sectionName, ns.L(where.sectionName), where.topicName, ns.L(where.topicName),
                synonyms[key] or ""}, " "):lower()
            local match = matches(terms, words)
            -- Keep every word on the same preset and open its gallery page.
            if not match and key == "theme" then
                for i, preset in ipairs(themeTerms) do
                    if matches(terms .. preset, words) then
                        match, themeIndex = true, i
                        break
                    end
                end
            end
            if match then results[#results+1] = {field, where=where} end
        end
    end
    return results, count, themeIndex
end
