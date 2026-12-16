local ns = {}
assert(loadfile("src/Transport.lua"))("Bill's Chat", ns)

local secret = {}
function issecretvalue(value) return value == secret end
function GetRealmName() return "Our Realm" end

local target = assert(ns.Character("  Mira   Vale-Stone-OurRealm  "))
assert(target.name == "Mira Vale-Stone" and target.key == "wow:mira vale-stone")
assert(ns.Character("Mira Vale-Other").name == "Mira Vale-Other")
assert(ns.Character("Mira Vale-Stone-CAMWOWEU5Realm8PvP").key == target.key)
assert(ns.Character("Mira Vale-Stone-CAMWOW EU5 Realm 8 PvP").key == target.key)
assert(ns.Character("Mira Vale-Camwow").name == "Mira Vale-Camwow")
assert(ns.Character("Mira O'Brían").name == "Mira O'Brían")
assert(ns.Character("Rook").key == "wow:rook")
for _, value in ipairs({ "", "   ", secret, 42, "|Hplayer:Foo|h", "/w Fred", "Name#1234", "Ab\nCd",
    "-", "Mira -", "Mira Vale hi", "Mira Vale-" }) do
    local peer, why = ns.Character(value)
    assert(peer == nil and type(why) == "string" and why ~= "", "Invalid target accepted")
end

local function event(kind, text, sender, line, id)
    return ns.Decode("CHAT_MSG_" .. kind, text, sender, "", "", "", "", "", 0, 0, "", line, nil, id)
end

C_ChatInfo = { IsChatLineCensored = function(line) return line == 9 end }
local peer, text, sent = event("WHISPER", "  hey  ", "Mira Vale-Stone", 8)
assert(peer.key == target.key and text == "  hey  " and sent == false)
peer, text, sent = event("WHISPER_INFORM", "reply", "Mira Vale-Stone-OurRealm", 10)
assert(peer.key == target.key and text == "reply" and sent == true)
assert(not event("PARTY", "hi", "Mira"))
assert(not event("WHISPER", "hi", "Mira", 9))
assert(not event("WHISPER", "hi", "Mira", secret))
assert(not event("WHISPER", secret, "Mira"))
assert(not event("WHISPER", "hi", secret))
assert(not event("WHISPER_INFORM", "", "Mira"))
C_ChatInfo.IsChatLineCensored = function() error("restricted") end
assert(not event("WHISPER", "hi", "Mira", 20))
C_ChatInfo.IsChatLineCensored = nil
assert(not event("WHISPER", "|Hcensoredmessage:20|h[Show]|h", "Mira", 20))
assert(not event("WHISPER", "   ", "Mira", 21))

assert(ns.Locked() == false)
C_ChatInfo.InChatMessagingLockdown = function() return true end
assert(ns.Locked() and not event("WHISPER", "hi", "Mira"))
C_ChatInfo.InChatMessagingLockdown = function() error("restricted") end
assert(ns.Locked())
C_ChatInfo.InChatMessagingLockdown = function() return false end
Enum = { AddOnRestrictionType = { Chat = 4 }, AddOnRestrictionState = { Active = 2 } }
C_RestrictedActions = { GetAddOnRestrictionState = function(id) return id == 4 and 2 or 0 end }
assert(ns.Locked() and not event("WHISPER_INFORM", "hi", "Mira"))
C_RestrictedActions.GetAddOnRestrictionState = function() return 0 end
assert(ns.Locked() == false)

local accounts = {
    [1] = { battleTag = "Hawk#4567", bnetAccountID = 1, accountName = "Private Name" },
    [2] = { battleTag = "Hawk#8888", bnetAccountID = 2 },
    [3] = { battleTag = secret },
    [4] = { battleTag = "Hawk" },
}
C_BattleNet = { GetAccountInfoByID = function(id) return accounts[id] end }
local hawk, message, direction = event("BN_WHISPER", "hello", "Private Name", 22, 1)
assert(hawk and hawk.key == "bn:hawk#4567" and hawk.name == "Hawk" and hawk.tag == "Hawk#4567",
    "Battle.net threads must use stable tags")
assert(message == "hello" and direction == false)
for _, value in pairs(hawk) do assert(value ~= "Private Name" and value ~= 1) end
peer, text, sent = event("BN_WHISPER_INFORM", "bye", "Hawk", 23, 2)
assert(peer.key == "bn:hawk#8888" and text == "bye" and sent == true)
for _, id in ipairs({ 3, 4, 5, secret }) do
    assert(not event("BN_WHISPER", "hello", "Hawk", 25, id))
end
assert(not event("BN_WHISPER", "hello", "Hawk"))
assert(not event("BN_WHISPER", "hello", secret, 25, 1))

local calls = {}
local function send(...) calls[#calls + 1] = { ... } end
local function rejected(to, value)
    local count = #calls
    local ok, why = ns.Send(to, value)
    assert(ok == nil and type(why) == "string" and why ~= "" and count == #calls,
        "Invalid or restricted whisper dispatched")
end
rejected(target, "no chat API")
C_ChatInfo.SendChatMessage = send
assert(ns.Send(target, "  Keep spaces  ") == true)
assert(#calls == 1 and calls[1][1] == "  Keep spaces  " and calls[1][2] == "WHISPER"
    and calls[1][3] == nil and calls[1][4] == "Mira Vale-Stone")
assert(ns.Send(target, string.rep("a", 255)))
for _, value in ipairs({ "", "  ", secret, 42, string.rep("é", 128), "one\ntwo" }) do
    rejected(target, value)
end
rejected(secret, "hidden")
rejected({ key = target.key, name = "Other Person" }, "mismatched address")
rejected({ key = hawk.key, name = "Hawk" }, "missing tag")
C_ChatInfo.InChatMessagingLockdown = function() return true end
rejected(target, "locked")
rejected(hawk, "locked")
C_ChatInfo.InChatMessagingLockdown = nil
SendChatMessage = send
C_ChatInfo.SendChatMessage = function() error("blocked") end
rejected(target, "do not retry on another API")
C_ChatInfo.SendChatMessage = function() return false end
rejected(target, "denied")
C_ChatInfo.SendChatMessage = nil
assert(ns.Send(target, "legacy") and #calls == 3)

rejected(hawk, "no Battle.net API")
C_BattleNet.SendWhisper = send
assert(ns.Send(hawk, "verified ID"), "Missing verified Battle.net reply")
assert(#calls == 4 and calls[4][1] == 1 and calls[4][2] == "verified ID")
accounts[1] = { battleTag = "SomeoneElse#9012", bnetAccountID = 1 }
rejected(hawk, "stale account ID")
function BNGetNumFriends() return 2 end
C_BattleNet.GetFriendAccountInfo = function(index)
    if index == 1 then return accounts[2] end
    return { battleTag = "Hawk#4567", bnetAccountID = 12 }
end
assert(ns.Send(hawk, "after reconnect"))
assert(#calls == 5 and calls[5][1] == 12 and calls[5][2] == "after reconnect")
C_BattleNet.SendWhisper = function() return false end
BNSendWhisper = send
rejected(hawk, "denied by Battle.net")
C_BattleNet.SendWhisper = nil
assert(ns.Send(hawk, "legacy BN") and #calls == 6 and calls[6][1] == 12)
accounts[12] = { battleTag = "AnotherHawk#2345", bnetAccountID = 12 }
rejected(hawk, "friend list and live account disagree")
accounts[12] = nil
C_BattleNet.GetFriendAccountInfo = function() return { battleTag = secret, bnetAccountID = 12 } end
rejected(hawk, "protected friend info")

print("transport tests passed")
