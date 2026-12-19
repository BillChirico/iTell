local ns = {}
assert(loadfile("src/Transport.lua"))("iTell", ns)

local secret, locked = {}, false
function issecretvalue(value) return value == secret end
local prefix, events, calls = nil, {}, {}
local frame = {RegisterEvent=function(_, event) events[event] = true end}
local function send(...)
    calls[#calls+1] = {...}
    return 0
end
local status = 3
C_ChatInfo = {
    InChatMessagingLockdown=function() return locked end,
    RegisterAddonMessagePrefix=function(value) prefix = value return status end,
    SendAddonMessage=send,
}
C_BattleNet = {SendGameData=send}
local wow, bn = "CHAT_MSG_ADDON", "BN_CHAT_MSG_ADDON"
local target = ns.Character("Mira Vale-Stone")
assert(ns.RegisterPeerMessages, "iTell needs a registered add-on whisper transport")
ns.RegisterPeerMessages(frame)
assert(not next(events) and not ns.SendPeerPacket(target, "hello") and #calls == 0,
    "unavailable prefixes must not initiate a one-way exchange")
status = 0
ns.RegisterPeerMessages(frame)
assert(events[wow] and events[bn] and prefix == "iTellReact1")
assert(ns.SendPeerPacket(target, "hello"))
assert(#calls == 1 and calls[1][1] == prefix and calls[1][2] == "hello"
    and calls[1][3] == "WHISPER" and calls[1][4] == target.name)
local peer, data = ns.PeerPacket(wow, prefix, "hello", "WHISPER", "Mira Vale-Stone-CAMWOWEU5Realm8PvP")
assert(peer.key == target.key and data == "hello")
assert(not ns.PeerPacket(wow, prefix, "hello", "GUILD", target.name))
assert(not ns.PeerPacket(wow, "iTellReact2", "hello", "WHISPER", target.name))
assert(not ns.PeerPacket(wow, secret, "hello", "WHISPER", target.name))
assert(not ns.PeerPacket(wow, prefix, "hello", secret, target.name))
assert(not ns.PeerPacket(wow, prefix, "hello", "WHISPER", secret))
assert(not ns.PeerPacket(wow, prefix, "hello", "WHISPER", "Mira#1234"))
assert(not ns.PeerPacket("CHAT_MSG_WHISPER", prefix, "hello", "WHISPER", target.name))
assert(not ns.SendPeerPacket({name="Other Friend", key=target.key}, "hello"))
for _, value in ipairs({"", secret, 5, string.rep("a", 256), "a\0b"}) do
    assert(not ns.PeerPacket(wow, prefix, value, "WHISPER", target.name))
    assert(not ns.SendPeerPacket(target, value))
end
locked = true
assert(not ns.PeerPacket(wow, prefix, "hello", "WHISPER", target.name))
assert(not ns.SendPeerPacket(target, "hello") and #calls == 1)
locked = false
for _, result in ipairs({3, 11, 12, secret, false}) do
    C_ChatInfo.SendAddonMessage = function() return result end
    assert(not ns.SendPeerPacket(target, "hello"), "throttled and rejected packets cannot count as sent")
end
C_ChatInfo.SendAddonMessage = function() error("unavailable") end
assert(not ns.SendPeerPacket(target, "hello"))

-- The game account sending an add-on message is distinct from the account
-- used for a Battle.net whisper. Two friends may have the same display name.
local hawk = {key="bn:hawk#4567", name="Hawk", tag="Hawk#4567"}
local friends = {{battleTag="Hawk#1234", bnetAccountID=8}, {battleTag=hawk.tag, bnetAccountID=9}}
local game = {isOnline=true, gameAccountID=80, clientProgram="WoW", wowProjectID=18}
local games = {
    {{isOnline=true, gameAccountID=70, clientProgram="WoW", wowProjectID=18}},
    {{isOnline=true, gameAccountID=78, clientProgram="App"}, game},
}
function BNGetNumFriends() return #friends end
function C_BattleNet.GetFriendAccountInfo(i) return friends[i] end
function C_BattleNet.GetAccountInfoByID(id) return friends[id-7] end
function C_BattleNet.GetFriendNumGameAccounts(i) return #games[i] end
function C_BattleNet.GetFriendGameAccountInfo(i, j) return games[i][j] end
local function receive(id)
    return ns.PeerPacket(bn, prefix, "world", "WHISPER", id)
end
peer, data = receive(80)
assert(peer and peer.key == hawk.key and peer.tag == hawk.tag and data == "world",
    "resolve the add-on sender's game ID to their full BattleTag")
for _, value in pairs(peer) do assert(type(value) ~= "number") end
assert(receive(70).key == "bn:hawk#1234")
for _, id in ipairs({9, 78, secret, "80", 0}) do assert(not receive(id)) end
assert(ns.SendPeerPacket(hawk, "world") and #calls == 2)
assert(calls[2][1] == 80 and calls[2][2] == prefix and calls[2][3] == "world")
assert(not ns.SendPeerPacket({key=hawk.key, tag="Hawk#1234"}, "world"))
local function unavailable()
    assert(not receive(80) and not ns.SendPeerPacket(hawk, "world") and #calls == 2)
end
games[2][3] = {isOnline=true, gameAccountID=81, clientProgram="WoW", wowProjectID=18}
unavailable()
local invitation = "B1:1-2:I:3-4:11:Dawn"
local origin, body, session = ns.PeerPacket(bn,prefix,invitation,"WHISPER",80)
assert(origin and origin.key==hawk.key and body==invitation and session==80,
    "a Battle.net group invitation has a specific, verifiable sending session")
assert(not ns.PeerPacket(bn,prefix,invitation,"WHISPER",9))
assert(not ns.PeerPacket(bn,prefix,invitation,"WHISPER",82))
assert(not ns.BattleGroupOnline(hawk.tag) and ns.BattleGroupOnline(hawk.tag,80))
assert(not ns.SendPeerPacket(hawk,invitation) and not ns.SendPeerPacket(hawk,"world",80))
assert(not ns.SendPeerPacket(hawk,invitation,70) and not ns.SendPeerPacket(hawk,invitation,82))
assert(ns.SendPeerPacket(hawk,invitation,80) and table.remove(calls)[1]==80)
games[2][3].gameAccountID=80
assert(ns.BattleGroupOnline(hawk.tag),"two roster entries for one session are unambiguous")
games[2][3].gameAccountID=81
games[2][3].isInCurrentRegion=false
assert(ns.BattleGroupOnline(hawk.tag) and not ns.PeerPacket(bn,prefix,invitation,"WHISPER",81))
assert(not ns.SendPeerPacket(hawk,invitation,81))
game.gameAccountID=82
assert(not ns.SendPeerPacket(hawk,invitation,80),"do not redirect a reply to a different game session")
game.gameAccountID=80
games[2][3] = nil
-- A partially loaded friends list may contain a valid session on the
-- account record before the separate game list is available.
local numGames = C_BattleNet.GetFriendNumGameAccounts
friends[2].gameAccountInfo=game
function C_BattleNet.GetFriendNumGameAccounts() return 0 end
assert(receive(80)==nil and not ns.BattleGroupOnline(hawk.tag))
assert(ns.PeerPacket(bn,prefix,invitation,"WHISPER",80),"accept the verified sender during a roster refresh")
assert(ns.SendPeerPacket(hawk,invitation,80) and table.remove(calls)[1]==80)
assert(not ns.PeerPacket(bn,prefix,invitation,"WHISPER",81) and not ns.SendPeerPacket(hawk,invitation,81))
friends[2].gameAccountInfo=nil
C_BattleNet.GetFriendNumGameAccounts=numGames
for key, value in pairs({isOnline=false, clientProgram="App", gameAccountID=secret, wowProjectID=1}) do
    local previous = game[key]
    game[key] = value
    unavailable()
    game[key] = previous
end
local lookup = C_BattleNet.GetAccountInfoByID
function C_BattleNet.GetAccountInfoByID() return {battleTag="Changed#1234", bnetAccountID=9} end
unavailable()
C_BattleNet.GetAccountInfoByID = lookup
game.gameAccountID = 82
assert(not receive(80) and receive(82).key == hawk.key, "recheck game IDs after reconnect")
assert(ns.SendPeerPacket(hawk, "world") and calls[3][1] == 82)
C_BattleNet.SendGameData = function() return 12 end
assert(not ns.SendPeerPacket(hawk, "world"))

print("reaction transport tests passed")
