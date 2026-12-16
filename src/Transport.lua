local _, ns = ...

local function secret(value)
    return issecretvalue and issecretvalue(value)
end

-- Client lookups may be unavailable, restricted or return protected values.
local function read(fn, ...)
    if not fn then return nil end
    local ok, value = pcall(fn, ...)
    if ok and not secret(value) then return value end
    return nil
end

ns.Read = read
function ns.Public(value)
    if not secret(value) then return value end
    return nil
end

function ns.Character(name)
    local invalid = "Enter a character name."
    if secret(name) or type(name) ~= "string" or name:find("%c") then return nil, invalid end
    name = name:gsub("^ +", ""):gsub(" +$", ""):gsub(" +", " ")

    -- Numbered CAMWOW layers can differ from the local layer. Never split
    -- at the first hyphen, which can belong to the surname.
    local base, suffix = name:match("^(.+)%-([^%-]+)$")
    if suffix then
        local realm = read(GetNormalizedRealmName) or read(GetRealmName)
        local layer = suffix:gsub("%s", ""):lower()
        if (realm and layer == realm:gsub("%s", ""):lower()) or layer:match("^camwow%a%a%d*realm%d+%a*$") then
            name = base
        end
    end
    if #name > 255 or not name:match("^[%a\128-\255][%a\128-\255 '%-]*$")
        or name:find(" .* ") or name:find("[' %-]$") or name:find("[' %-][' %-]") then return nil, invalid end
    return { key = "wow:" .. name:lower(), name = name }
end

function ns.Locked()
    local lockdown = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
    if lockdown and read(lockdown) ~= false then return true end
    local chat = Enum and Enum.AddOnRestrictionType and Enum.AddOnRestrictionType.Chat
    local check = C_RestrictedActions and C_RestrictedActions.GetAddOnRestrictionState
    if chat and check then
        local state = read(check, chat)
        return state == nil or state == (Enum.AddOnRestrictionState and Enum.AddOnRestrictionState.Active or 2)
    end
    return false
end

function ns.UnitName(unit)
    if ns.Locked() or not read(UnitIsPlayer, unit) then return end
    local name = read(NameUtil and NameUtil.FormatUnitNameForDisplay, unit)
    if name then return name end
    if UnitName then
        local ok, first, surname = pcall(UnitName, unit)
        if ok and not secret(first) and not secret(surname) and first and surname and surname ~= "" then
            return first .. " " .. surname
        end
    end
end

function ns.TargetName() return ns.UnitName("target") end

-- Numeric Battle.net IDs can change on reconnect. Keep them out of history.
local activeIDs = {}

local function validID(id)
    return not secret(id) and type(id) == "number" and id > 0 and id % 1 == 0
end

local function accountTag(id)
    if not validID(id) then return end
    local info = read(C_BattleNet and C_BattleNet.GetAccountInfoByID, id)
    if type(info) ~= "table" or secret(info.battleTag) or secret(info.bnetAccountID) then return end
    if info.bnetAccountID and info.bnetAccountID ~= id then return end
    if type(info.battleTag) == "string" then return info.battleTag end
end

-- A friend list or a verified whisper can establish the full BattleTag.
-- A menu label, character name or numeric ID alone cannot.
function ns.BattlePeer(id, friendTag)
    if ns.Locked() or not validID(id) or secret(friendTag) then return end
    local tag = accountTag(id)
    if tag and friendTag and tag ~= friendTag then return end
    tag = tag or friendTag
    local name = type(tag) == "string" and tag:match("^([^#|%s%c]+)#%d+$")
    if not name then return end
    local key = "bn:" .. tag:lower()
    activeIDs[key] = id
    return {key=key, name=name, tag=tag}
end

local outgoing = {
    CHAT_MSG_WHISPER = false,
    CHAT_MSG_WHISPER_INFORM = true,
    CHAT_MSG_BN_WHISPER = false,
    CHAT_MSG_BN_WHISPER_INFORM = true,
}

function ns.Decode(event, ...)
    if outgoing[event] == nil or ns.Locked() then return end
    local text, sender = ...
    local line = select(11, ...)
    if secret(text) or secret(sender) or secret(line) or type(text) ~= "string" then return end
    if not text:find("%S") or text:find("|Hcensoredmessage:", 1, true) then return end
    local check = C_ChatInfo and C_ChatInfo.IsChatLineCensored
    if check and type(line) == "number" and read(check, line) ~= false then return end

    if event == "CHAT_MSG_BN_WHISPER" or event == "CHAT_MSG_BN_WHISPER_INFORM" then
        local id = select(13, ...)
        local peer = ns.BattlePeer(id)
        if peer then return peer, text, outgoing[event], line end
        return
    end
    local peer = ns.Character(sender)
    if peer then return peer, text, outgoing[event], line end
end

-- Submit only once. The matching *_INFORM event supplies the outgoing line.
local function submit(fn, ...)
    if not fn then return nil, "Whispers are unavailable." end
    local ok, result = pcall(fn, ...)
    if not ok or secret(result) or result == false then return nil, "Couldn't send this whisper." end
    return true
end

local function resolveID(peer)
    local id = activeIDs[peer.key]
    if accountTag(id) == peer.tag then return id end
    local count = read(BNGetNumFriends)
    if type(count) ~= "number" or not C_BattleNet then return end
    for index = 1, count do
        local info = read(C_BattleNet.GetFriendAccountInfo, index)
        if type(info) == "table" and not secret(info.battleTag) and info.battleTag == peer.tag
            and validID(info.bnetAccountID) then
            local tag = accountTag(info.bnetAccountID)
            if tag and tag ~= peer.tag then return end
            activeIDs[peer.key] = info.bnetAccountID
            return info.bnetAccountID
        end
    end
end

function ns.Send(peer, text)
    if ns.Locked() then return nil, "Chat is restricted right now." end
    if secret(text) or type(text) ~= "string" or not text:find("%S") then return nil, "Write a message first." end
    if #text > 255 then return nil, "Keep the message under 256 bytes." end
    if text:find("%c") then return nil, "Send one line at a time." end
    local invalid = "Choose a valid recipient."
    if secret(peer) or type(peer) ~= "table" or secret(peer.key) or secret(peer.tag) then return nil, invalid end
    if peer.tag then
        if type(peer.tag) ~= "string" or "bn:" .. peer.tag:lower() ~= peer.key then return nil, invalid end
        local id = resolveID(peer)
        if not id then return nil, "Can't verify this Battle.net contact." end
        return submit((C_BattleNet and C_BattleNet.SendWhisper) or BNSendWhisper, id, text)
    end
    local target = ns.Character(peer.name)
    if not target or target.key ~= peer.key then return nil, invalid end
    return submit((C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage, text, "WHISPER", nil, target.name)
end
