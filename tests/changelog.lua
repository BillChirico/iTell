-- Each load recreates the client while account and character variables survive.
local function loadClient(releases)
    local client = dofile("tests/client.lua")
    local ns = client.load()
    if releases then ns.changelog = releases end
    client.event("ADDON_LOADED", "iTell")
    assert(not ns.ui.changelog, "wait for login before opening the changelog")
    return client, ns.ui, ns.changelog
end

local client, ui, releases = loadClient()
client.event("PLAYER_LOGIN")
local window = ui.changelog
assert(window and window:IsVisible(), "show the installed release on first login")
assert(not ui.frame:IsShown() and not client.focus and not next(ui.store.threads))
assert(window.release:GetText():find("v" .. releases[1].version, 1, true))
assert(window.release:GetText():find(releases[1].date, 1, true))
for i, text in ipairs(releases[1].changes) do
    assert(window.rows[i].text:IsVisible() and window.rows[i].text:GetText() == text:gsub("|", "||"))
end
assert(iTellLastSeenVersion == releases[1].version)
assert(_G[UISpecialFrames[2]] == window, "Escape should dismiss the notes")
client.click(window.done)
client.event("PLAYER_REGEN_ENABLED")
assert(not window:IsShown(), "leaving combat should not reopen dismissed notes")
client.click(ui.launcher)
assert(ui.compose:IsVisible() and ui.whatsNew and ui.whatsNew:IsVisible(),
    "offer What's New even before the first conversation")
client.click(ui.whatsNew)
assert(window:IsVisible() and ui.compose:IsVisible() and not next(ui.store.threads))
client.click(window.done)
client.event("PLAYER_LOGOUT")

-- A reload or switching characters must not repeat a release.
for i = 1, 2 do
    if i == 2 then iTellDB = nil end
    client, ui = loadClient()
    client.event("PLAYER_LOGIN")
    assert(not ui.changelog, "already seen on this account")
    client.event("PLAYER_LOGOUT")
end

local updates = {
    {version="1.10.0", date="2026-12-17", changes={"First improvement.", ("A longer description. "):rep(80)}},
    {version="1.9.9", date="2026-12-16", changes={"An earlier fix for |c and |r."}},
}
iTellLastSeenVersion = "1.9.9"
client, ui = loadClient(updates)
client.combat = true
client.event("PLAYER_LOGIN")
assert(not ui.changelog and iTellLastSeenVersion == "1.9.9", "defer automatic notes in combat")
ui:Start("Mira Vale")
ui.input:SetText("Unsent")
local active = ui.store.active
client.event("CHAT_MSG_WHISPER", "Hello", "Wren Ash")
client.combat = false
client.event("PLAYER_REGEN_ENABLED")
window = ui.changelog
assert(window and window:IsVisible() and iTellLastSeenVersion == "1.10.0")
assert(not window.newer:IsEnabled() and window.older:IsEnabled())
assert(window.rows[2].text:GetText() == updates[1].changes[2])
client.fire(window.scroll, "OnMouseWheel", -1)
assert(window.scroll:GetVerticalScroll() > 0, "long notes should scroll")
client.click(window.older)
assert(window.release:GetText():find("v1.9.9", 1, true))
assert(window.rows[1].text:GetText() == "An earlier fix for ||c and ||r.", "release text must not trigger WoW markup")
assert(not window.rows[2]:IsVisible() and window.scroll:GetVerticalScroll() == 0)
assert(not window.older:IsEnabled() and window.newer:IsEnabled())
client.click(window.newer)
assert(window.rows[2]:IsVisible() and window.release:GetText():find("v1.10.0", 1, true))
client.click(window.older)
client.click(window.close)
assert(not window:IsVisible() and iTellLastSeenVersion == "1.10.0")
local function left(button) return select(4, button:GetPoint()) end
for _, width in ipairs({520, 740, 1040}) do
    ui.frame:SetSize(width, 398)
    assert(ui.whatsNew:IsVisible() and ui.unread:IsVisible())
    assert(left(ui.unread) + ui.unread:GetWidth() < left(ui.whatsNew))
    assert(left(ui.whatsNew) + ui.whatsNew:GetWidth() < left(ui.all))
    client.click(ui.whatsNew)
    assert(window:IsVisible() and window.rows[1].text:GetText() == "First improvement.")
    client.click(window.done)
    assert(ui.store.active == active and ui.input:HasFocus() and ui.input:GetText() == "Unsent")
    assert(ui.store:Unread() == 1)
end
SlashCmdList.ITELL(" Changelog ")
assert(window:IsVisible() and window.rows[1].text:GetText() == "First improvement.")
client.click(window.done)
assert(ui.store.active == active and ui.input:HasFocus() and ui.input:GetText() == "Unsent")
assert(ui.store:Unread() == 1 and #ui.store.tabs == 2)
client.click(ui.optionsButton)
assert(ui.back:IsVisible() and ui.whatsNew:IsVisible())
assert(left(ui.back) + ui.back:GetWidth() < left(ui.whatsNew))
ui.frame:SetSize(520, 398)
assert(ui.back:IsVisible() and not ui.whatsNew:IsVisible(), "leave room for Back on narrow panels")
client.click(ui.back)
assert(ui.chat:IsVisible() and ui.whatsNew:IsVisible())
client.click(ui.historyButton)
ui:CloseWhere(function() return true end)
assert(ui.history:IsVisible() and not ui.back:IsVisible() and ui.whatsNew:IsVisible())
client.event("PLAYER_LOGOUT")

-- A rollback must not replace a newer marker, even on a manual open.
client, ui = loadClient({updates[2]})
client.event("PLAYER_LOGIN")
assert(not ui.changelog)
SlashCmdList.ITELL("changelog")
assert(ui.changelog:IsVisible() and iTellLastSeenVersion == "1.10.0")
assert(not ui.changelog.older:IsEnabled() and not ui.changelog.newer:IsEnabled())

-- A manual open also satisfies an outstanding automatic notification.
iTellLastSeenVersion = {}
client, ui = loadClient(updates)
client.combat = true
client.event("PLAYER_LOGIN")
SlashCmdList.ITELL("changelog")
client.click(ui.changelog.done)
client.combat = false
client.event("PLAYER_REGEN_ENABLED")
assert(not ui.changelog:IsShown() and iTellLastSeenVersion == "1.10.0")
print("changelog: installed notes, account updates, combat, browsing, scroll, focus and rollback passed")
