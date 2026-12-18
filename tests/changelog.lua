-- Each load recreates the client while account and character variables survive.
local function loadClient(releases)
    local client = dofile("tests/client.lua")
    local ns = client.load()
    if releases then ns.changelog = releases end
    client.event("ADDON_LOADED", "iTell")
    assert(not ns.ui.changelog, "wait for world entry before opening the changelog")
    return client, ns.ui, ns.changelog
end

local function advance(client)
    client.update(.05)
    client.update(1)
end

local function login(client, reload)
    client.event("PLAYER_LOGIN")
    client.event("PLAYER_ENTERING_WORLD", not reload, reload or false)
    advance(client)
end

local function checkNotes(window, ...)
    local expected = {...}
    for i, text in ipairs(expected) do
        local row = window.rows[i]
        assert(row and row:IsVisible() and row.text:GetText() == text, "missing or out of order: " .. text)
    end
    for i = #expected+1, #window.rows do
        assert(not window.rows[i]:IsVisible(), "unexpected note: " .. window.rows[i].text:GetText())
    end
end

local function checkSections(window, ...)
    local expected = {...}
    for i, release in ipairs(expected) do
        local heading = window.sections[i]
        assert(heading:IsVisible() and heading.version:GetText() == "v" .. release.version)
        assert(heading.date:GetText() == release.date)
    end
    for i = #expected+1, #window.sections do
        assert(not window.sections[i]:IsVisible(), "hide unused release headings")
    end
end

local client, ui, releases = loadClient()
login(client)
local window = ui.changelog
assert(window and window:IsVisible(), "show the installed release on first login")
assert(not ui.frame:IsShown() and not client.focus and not next(ui.store.threads))
checkSections(window, releases[1])
for i, text in ipairs(releases[1].changes) do
    assert(window.rows[i].text:IsVisible() and window.rows[i].text:GetText() == text:gsub("|", "||"))
end
assert(iTellLastSeenVersion == releases[1].version)
assert(_G[UISpecialFrames[2]] == window, "Escape should dismiss the notes")
client.click(window.done)
client.event("PLAYER_REGEN_ENABLED")
client.event("PLAYER_ENTERING_WORLD", false, false)
advance(client)
assert(not window:IsShown(), "leaving combat or zoning should not reopen dismissed notes")
client.click(ui.launcher)
assert(ui.compose:IsVisible() and not ui.whatsNew:IsVisible(),
    "the login popup counts as viewing the latest notes")
client.event("PLAYER_LOGOUT")

-- A reload or switching characters must not repeat a release.
for i = 1, 2 do
    if i == 2 then iTellDB = nil end
    client, ui = loadClient()
    login(client, i == 1)
    assert(not ui.changelog, "already seen on this account")
    client.click(ui.launcher)
    assert(not ui.whatsNew:IsVisible(), "viewed notes stay out of the title bar across characters")
    client.event("PLAYER_LOGOUT")
end

local updates = {
    {version="1.10.0", date="2026-12-17", changes={"First improvement.", ("A longer description. "):rep(80)}},
    {version="1.9.9", date="2026-12-16", changes={"An earlier fix for |c and |r."}},
}

-- Show the whole gap at once, even when versions share a date or cross 1.9 -> 1.10.
local history = {
    {version="1.11.0", date="2026-12-18", changes={"Newest.", "Also new."}},
    {version="1.10.0", date="2026-12-18", changes={"Middle |c fix."}},
    {version="1.9.10", date="2026-12-17", changes={"First missed.", "Another change."}},
    {version="1.9.9", date="2026-12-16", changes={"Already seen."}},
    {version="1.9.1", date="2026-12-15", changes={"Archive."}},
}
iTellLastSeenVersion = "1.9.9"
client, ui = loadClient(history)
login(client, true)
window = ui.changelog
local function checkGap()
    checkNotes(window, "Newest.", "Also new.", "Middle ||c fix.", "First missed.", "Another change.")
    checkSections(window, history[1], history[2], history[3])
    assert(window.summary:GetText():find("3 updates since v1.9.9", 1, true))
    assert(window.older:IsEnabled() and not window.newer:IsEnabled())
    local edge = 0
    for _, part in ipairs({window.sections[1], window.rows[1], window.rows[2], window.sections[2],
        window.rows[3], window.sections[3], window.rows[4], window.rows[5]}) do
        local top = -select(5, part:GetPoint())
        assert(top >= edge, "overlapping release headings or notes")
        edge = top + part:GetHeight()
    end
    assert(edge <= window.content:GetHeight(), "last note extends beyond the timeline")
    for _, row in ipairs(window.rows) do
        local right = select(4, row:GetPoint()) + select(4, row.text:GetPoint()) + row.text:GetWidth()
        assert(right < window.scroll:GetWidth(), "leave space for glyphs at the clipping edge")
    end
end
checkGap()
assert(iTellLastSeenVersion == "1.11.0")
ui:ApplyLook()
checkGap()
client.click(window.older)
checkNotes(window, "Already seen.")
checkSections(window, history[4])
client.click(window.older)
checkNotes(window, "Archive.")
assert(not window.older:IsEnabled())
client.click(window.newer)
checkNotes(window, "Already seen.")
client.click(window.newer)
checkGap()
client.click(window.done)
SlashCmdList.ITELL("changelog")
checkGap()
client.event("PLAYER_LOGOUT")
client, ui = loadClient(history)
login(client, true)
assert(not ui.changelog, "do not repeat the group across reloads")
SlashCmdList.ITELL("changelog")
checkNotes(ui.changelog, "Newest.", "Also new.")

-- A prior version need not be in the bundled notes. A manual open wins the race with login.
iTellLastSeenVersion = "1.9.11"
client, ui = loadClient(history)
client.event("PLAYER_ENTERING_WORLD", true, false)
SlashCmdList.ITELL("changelog")
window = ui.changelog
checkNotes(window, "Newest.", "Also new.", "Middle ||c fix.")
client.click(window.older)
checkNotes(window, "First missed.", "Another change.")
client.click(window.done)
advance(client)
assert(not window:IsShown() and iTellLastSeenVersion == "1.11.0")

-- A gap older than the archive includes every version. The final note must still be reachable.
iTellLastSeenVersion = "0.9.0"
client, ui = loadClient(history)
login(client)
window = ui.changelog
checkSections(window, unpack(history))
assert(not window.older:IsEnabled() and not window.newer:IsEnabled())
assert(window.thumb:IsVisible() and window.scroll:GetVerticalScrollRange() > 0)
client.fire(window.scroll, "OnMouseWheel", -100)
local bottom = window.scroll:GetVerticalScroll()
assert(bottom == window.scroll:GetVerticalScrollRange())
local last = window.rows[7]
assert(last.text:GetText() == "Archive." and -select(5, last:GetPoint()) + last:GetHeight() <= bottom + window.scroll:GetHeight())
ui:ApplyLook()
assert(window.scroll:GetVerticalScroll() == bottom, "keep your place while changing the appearance")
assert(window.bar and window.bar:IsVisible(), "offer a draggable scrollbar for long timelines")
window.bar:SetValue(math.floor(bottom/2))
assert(window.scroll:GetVerticalScroll() == math.floor(bottom/2))
client.fire(window.bar, "OnMouseWheel", 100)
assert(window.scroll:GetVerticalScroll() == 0, "wheel over the scrollbar should also scroll")

-- During reload, startup can close special windows before the UI is visible.
iTellLastSeenVersion = "1.9.9"
client, ui = loadClient(updates)
UIParent:Hide()
client.event("PLAYER_LOGIN")
for _, name in ipairs(UISpecialFrames) do _G[name]:Hide() end
client.event("PLAYER_ENTERING_WORLD", false, true)
advance(client)
assert(iTellLastSeenVersion == "1.9.9", "hidden login windows must not consume an update")
UIParent:SetAlpha(0)
UIParent:Show()
advance(client)
assert(not ui.changelog and iTellLastSeenVersion == "1.9.9", "wait for a visible interface")
UIParent:SetAlpha(1)
client.update(10)
assert(not ui.changelog, "a long loading frame must not bypass the startup delay")
client.update(.95)
UIParent:Hide()
client.fire(ui.changelogPending, "OnHide") -- the mock does not propagate parent visibility changes
UIParent:Show()
client.update(.1)
assert(not ui.changelog, "wait for the interface to settle again after it was hidden")
advance(client)
assert(ui.changelog:IsVisible() and iTellLastSeenVersion == "1.10.0", "show new notes after reload")
client.click(ui.changelog.done)
advance(client)
assert(not ui.changelog:IsShown(), "stop waiting after the notes have been seen")

-- Opening the notes during the delay cancels the automatic popup.
iTellLastSeenVersion = "1.9.9"
client, ui = loadClient(updates)
client.event("PLAYER_LOGIN")
client.event("PLAYER_ENTERING_WORLD", true, false)
client.update(.05)
client.click(ui.launcher)
client.click(ui.whatsNew)
client.click(ui.changelog.done)
advance(client)
assert(not ui.changelog:IsShown() and not ui.whatsNew:IsVisible())

iTellLastSeenVersion = "1.9.9"
client, ui = loadClient(updates)
client.event("PLAYER_LOGIN")
client.event("PLAYER_ENTERING_WORLD", true, false)
client.combat = true
advance(client)
assert(not ui.changelog and iTellLastSeenVersion == "1.9.9", "defer automatic notes in combat")
ui:Start("Mira Vale")
ui.input:SetText("Unsent")
local active = ui.store.active
client.event("CHAT_MSG_WHISPER", "Hello", "Wren Ash")
local function left(button) return select(4, button:GetPoint()) end
for _, width in ipairs({520, 740, 1040}) do
    ui.frame:SetSize(width, 398)
    assert(ui.whatsNew:IsVisible() and ui.unread:IsVisible(), "show the button for unseen updates")
    assert(left(ui.unread) + ui.unread:GetWidth() < left(ui.whatsNew))
    assert(left(ui.whatsNew) + ui.whatsNew:GetWidth() < left(ui.all))
end
client.combat = false
client.event("PLAYER_REGEN_ENABLED")
advance(client)
window = ui.changelog
assert(window and window:IsVisible() and iTellLastSeenVersion == "1.10.0")
assert(not ui.whatsNew:IsVisible(), "hide the title-bar button as soon as the deferred popup opens")
assert(not window.newer:IsEnabled() and window.older:IsEnabled())
assert(window.rows[2].text:GetText() == updates[1].changes[2])
client.fire(window.scroll, "OnMouseWheel", -1)
assert(window.scroll:GetVerticalScroll() > 0, "long notes should scroll")
client.click(window.older)
checkSections(window, updates[2])
assert(window.rows[1].text:GetText() == "An earlier fix for ||c and ||r.", "release text must not trigger WoW markup")
assert(not window.rows[2]:IsVisible() and window.scroll:GetVerticalScroll() == 0 and not window.bar:IsVisible())
assert(not window.older:IsEnabled() and window.newer:IsEnabled())
client.click(window.newer)
assert(window.rows[2]:IsVisible())
checkSections(window, updates[1])
client.click(window.older)
client.click(window.close)
assert(not window:IsVisible() and iTellLastSeenVersion == "1.10.0")
for _, width in ipairs({520, 740, 1040}) do
    ui.frame:SetSize(width, 398)
    assert(not ui.whatsNew:IsVisible() and ui.unread:IsVisible())
    assert(ui.store.active == active and ui.input:HasFocus() and ui.input:GetText() == "Unsent")
    assert(ui.store:Unread() == 1)
end
SlashCmdList.ITELL(" Changelog ")
assert(window:IsVisible() and window.rows[1].text:GetText() == "First improvement.")
client.click(window.done)
assert(ui.store.active == active and ui.input:HasFocus() and ui.input:GetText() == "Unsent")
assert(ui.store:Unread() == 1 and #ui.store.tabs == 2)
client.click(ui.optionsButton)
assert(ui.back:IsVisible() and not ui.whatsNew:IsVisible() and ui.settings.whatsNew:IsVisible())
ui.frame:SetSize(520, 398)
client.click(ui.settings.whatsNew)
assert(window:IsVisible() and window.rows[1].text:GetText() == "First improvement.")
client.click(window.done)
assert(ui.settings.whatsNew:IsVisible() and ui.back:IsVisible())
client.click(ui.back)
assert(ui.chat:IsVisible() and not ui.whatsNew:IsVisible() and not ui.settings.whatsNew:IsVisible())
client.click(ui.historyButton)
ui:CloseWhere(function() return true end)
assert(ui.history:IsVisible() and not ui.back:IsVisible() and not ui.whatsNew:IsVisible())
client.event("PLAYER_LOGOUT")

-- A rollback must not replace a newer marker, even on a manual open.
client, ui = loadClient({updates[2]})
login(client)
assert(not ui.changelog)
client.click(ui.launcher)
assert(not ui.whatsNew:IsVisible(), "a rollback must not advertise an older release")
SlashCmdList.ITELL("changelog")
assert(ui.changelog:IsVisible() and iTellLastSeenVersion == "1.10.0")
assert(not ui.changelog.older:IsEnabled() and not ui.changelog.newer:IsEnabled())

-- Each manual entry point consumes the pending update without a second popup.
for _, via in ipairs({"header", "settings", "command"}) do
    iTellLastSeenVersion = {}
    client, ui = loadClient(updates)
    client.combat = true
    login(client)
    ui:Start("Mira Vale")
    ui.input:SetText("Unsent")
    assert(ui.whatsNew:IsVisible())
    if via == "header" then
        client.click(ui.whatsNew)
        assert(ui.input:HasFocus() and ui.input:GetText() == "Unsent")
    elseif via == "settings" then
        client.click(ui.optionsButton)
        assert(not ui.whatsNew:IsVisible(), "avoid duplicate buttons in settings")
        client.click(ui.settings.whatsNew)
    else
        SlashCmdList.ITELL("changelog")
    end
    assert(ui.changelog:IsVisible() and not ui.whatsNew:IsVisible())
    checkSections(ui.changelog, updates[1])
    client.click(ui.changelog.done)
    if via == "settings" then client.click(ui.back) end
    client.combat = false
    client.event("PLAYER_REGEN_ENABLED")
    advance(client)
    assert(not ui.changelog:IsShown() and not ui.whatsNew:IsVisible() and iTellLastSeenVersion == "1.10.0")
end
print("changelog: installed notes, login and reload, missed releases, combat, browsing, scrolling, focus and rollback passed")
