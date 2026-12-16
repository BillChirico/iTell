local _, ns = ...

-- Font selectors follow the primary face by default. RefreshFonts rebuilds
-- their choices when a shared font pack becomes available.
ns.fontRoles = {"message", "tab", "time", "contact"}
local typography = {"Fonts", visual=true}
for i, role in ipairs(ns.fontRoles) do
    local keys, labels = {"inherit"}, {"Use main font"}
    for j, value in ipairs(ns.fields.typeface[3]) do
        keys[j+1], labels[j+1] = value, ns.fields.typeface[4][j]
    end
    local name = ({"Messages", "Tabs", "Timestamps", "Contact names"})[i]
    typography[#typography+1] = {role .. "Font", name, keys, labels, fontChoice=true}
end
ns.fields.typeface.fontChoice = true
ns.RegisterGroup(typography)
ns.RegisterGroup({"Text size",
    {"tabSize", "Tabs", {0,10,11,12,13,14,15,16}, {"Automatic"}},
    {"timeSize", "Timestamps", {0,10,11,12,13,14}, {"Automatic"}},
    {"contactSize", "Contact names", {0,11,12,13,14,15}, {"Automatic"}},
    visual=true,
})

ns.RegisterGroup({"Styling",
    {"bubbleStyle", "Bubble style", {"round","square","plain","outline"},
        {"Rounded", "Square", "Plain text", "Outline"}},
    {"avatarMode", "Avatars", {"off","initials","class","portrait"},
        {"Off", "Initials", "Class icons", "Player portraits"}},
    {"classAccent", "Class-colored headers", {false,true}},
    {"highContrast", "High contrast", {false,true}},
    {"motion", "Animate changes", {true,false}},
    visual=true,
})

local levels = {0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100}
local percentages = {}
for i, value in ipairs(levels) do percentages[i] = value .. "%" end
ns.RegisterGroup({"Background",
    {"backdrop", "Background style", {"solid","vertical","horizontal","stripes","grid"},
        {"Solid", "Vertical gradient", "Horizontal gradient", "Pinstripes", "Grid"}},
    {"backdropTone", "Pattern color", {"accent","ink","text","shadow"},
        {"Accent", "Highlight", "Labels", "Black"}},
    {"backdropStrength", "Pattern opacity", levels, percentages, default=20},
    {"bubbleOpacity", "Bubble opacity", levels, percentages, default=100},
    visual=true,
})
