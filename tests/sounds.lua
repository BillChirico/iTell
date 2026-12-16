local client = dofile("tests/client.lua")
local ns = client.load()
client.event("ADDON_LOADED", "iTell")
local ui, store = ns.ui, ns.store
ui:ShowOptions()
local sound = ui.settings.controls[2]
local function receive()
    client.event("CHAT_MSG_WHISPER", "Hello", "Wren Ash")
end

-- A client without named sound kits can still play the same preview and alert.
SOUNDKIT = nil
receive()
assert(#client.sounds == 0, "default should leave alert sounds to the game")
local expected = {
    { "Whisper", 3081 }, { "Map ping", 3175 }, { "Bell", 12889 },
    { "Battle.net", 18019 }, { "Quest complete", 878 }, { "Epic loot", 31578 },
    { "Page turn", 836 }, { "Soft click", 856 }, { "Ready check", 8960 },
    { "Raid warning", 8959 },
}
for _, choice in ipairs(expected) do
    local n = #client.sounds
    client.choose(sound, choice[1])
    assert(sound.value:GetText() == choice[1], "unavailable sound " .. choice[1])
    assert(#client.sounds == n+1 and client.sounds[n+1] == choice[2], "wrong preview for " .. choice[1])
    receive()
    assert(#client.sounds == n+2 and client.sounds[n+2] == choice[2], "wrong alert for " .. choice[1])
end
local n = #client.sounds
client.choose(sound, "Game sound only")
receive()
assert(store.options.sound == "off" and #client.sounds == n, "game only should be silent")

-- Prefer the client's own kit and never let optional audio break whisper delivery.
SOUNDKIT = { RAID_WARNING = 777 }
client.choose(sound, "Raid warning")
assert(client.sounds[n+1] == 777)
client.combat = true
receive()
client.combat = false
local t = store.tabs[1]
t.muted = true
receive()
t.muted = false
client.event("CHAT_MSG_WHISPER_INFORM", "Reply", "Wren Ash")
assert(#client.sounds == n+1, "quiet combat, mute and outgoing should suppress alerts")
local lines = #t.lines
PlaySound = function() error("audio unavailable") end
receive()
PlaySound = nil
receive()
assert(#t.lines == lines+2)
print("sounds: previews, alerts, fallback IDs, quiet modes and audio errors passed")
