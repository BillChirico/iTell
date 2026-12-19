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

local function battleIdentity(tag)
    local name = type(tag) == "string" and tag:match("^([^#|%s%c]+)#%d+$")
    if name then return {key="bn:" .. tag:lower(), name=name, tag=tag} end
end

-- The second result is the signed-in account's public BattleTag. Don't
-- cache identities across reconnects or use a character name in its place.
function ns.PlayerBattleTag()
    if ns.Locked() or not BNGetInfo then return end
    local ok, _, tag = pcall(BNGetInfo)
    if ok and not secret(tag) and type(tag)=="string" then return tag end
end

-- A friend list or a verified whisper can establish the full BattleTag.
-- A menu label, character name or numeric ID alone cannot.
function ns.BattlePeer(id, friendTag)
    if ns.Locked() or not validID(id) or secret(friendTag) then return end
    local tag = accountTag(id)
    if tag and friendTag and tag ~= friendTag then return end
    local peer = battleIdentity(tag or friendTag)
    if peer then activeIDs[peer.key] = id end
    return peer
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

-- Keep the existing prefix so reactions still work with older clients.
-- Typing has its own versioned messages on the same verified routes.
local peerPrefix = "iTellReact1"
local channels = {}
function ns.RegisterPeerMessages(frame)
    local result = read(C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix, peerPrefix)
    -- Success and DuplicatePrefix both allow us to receive packets.
    if result ~= 0 and result ~= 1 and result ~= true then return end
    for _, event in ipairs({"CHAT_MSG_ADDON", "BN_CHAT_MSG_ADDON"}) do
        local ok, registered = pcall(frame.RegisterEvent, frame, event)
        channels[event] = ok and not secret(registered) and registered ~= false
    end
end

local function packet(data)
    return not secret(data) and type(data) == "string" and #data > 0 and #data <= 255 and not data:find("%c")
end

function ns.PeerChannel(peer)
    if peer.tag then return channels.BN_CHAT_MSG_ADDON and C_BattleNet and C_BattleNet.SendGameData end
    return channels.CHAT_MSG_ADDON and C_ChatInfo and C_ChatInfo.SendAddonMessage
end

-- A new conversation needs a unique session. A Battle.net group can also
-- use the exact session that previously spoke for this member in this room.
local function gameSession(index, preferred, primary)
    local count = read(C_BattleNet.GetFriendNumGameAccounts, index)
    -- During a roster refresh the friend's primary game can be available
    -- before the list. Only use it to verify a specific known game ID.
    local listed = validID(count)
    if not listed and not preferred then return end
    local id, uncertain
    for slot = 1, listed and count or 1 do
        local game = primary
        if listed then game = read(C_BattleNet.GetFriendGameAccountInfo, index, slot) end
        if secret(game) or type(game) ~= "table" or secret(game.isOnline) or secret(game.clientProgram)
            or secret(game.wowProjectID) or secret(game.isInCurrentRegion) then
            uncertain = true
        elseif game.isOnline == true and game.clientProgram == (BNET_CLIENT_WOW or "WoW")
            and game.isInCurrentRegion ~= false
            and (not game.wowProjectID or game.wowProjectID == (WOW_PROJECT_CAMELOT or 18)) then
            if not validID(game.gameAccountID) then
                uncertain = true
            else
                if game.gameAccountID == preferred then return preferred end
                if id and id ~= game.gameAccountID then uncertain = true end
                id = game.gameAccountID
            end
        end
    end
    if listed and not uncertain then return id end
end

-- Try the last roster position first, rechecking both IDs on every use.
-- Receiving an add-on packet never changes the route for ordinary whispers.
local lastFriend = 1
local function battleRoute(tag, sender, preferred)
    local count = read(BNGetNumFriends)
    if not C_BattleNet or not validID(count) then return end
    for offset = 0, count-1 do
        local index = (lastFriend-1 + offset) % count + 1
        local info = read(C_BattleNet.GetFriendAccountInfo, index)
        if type(info) == "table" and not secret(info.battleTag) and (not tag or info.battleTag == tag) then
            local id = gameSession(index, preferred, info.gameAccountInfo)
            if id and (not sender or id == sender) then
                local peer = battleIdentity(info.battleTag)
                if not peer or accountTag(info.bnetAccountID) ~= peer.tag then return end
                lastFriend = index
                return peer, id
            end
        end
    end
end

-- A roster indicator is only a snapshot. Every actual packet goes through
-- the full friend and game-session lookup again in SendPeerPacket.
function ns.BattleGroupOnline(tag, preferred)
    if ns.Locked() or secret(tag) or secret(preferred) or not battleIdentity(tag) or not ns.PeerChannel({tag=tag}) then return false end
    return battleRoute(tag, nil, preferred) ~= nil
end

-- Session diagnostics count only public invitation traffic, never identities.
local invites = {queued=0, seen=0, verified=0, stored=0, receipts=0, confirmed=0}
ns.battleInvites = invites

function ns.PeerPacket(event, prefix, data, channel, sender)
    if secret(prefix) or prefix ~= peerPrefix or not channels[event] or secret(channel)
        or channel ~= "WHISPER" or not packet(data) or ns.Locked() then return end
    local invitation = event=="BN_CHAT_MSG_ADDON" and data:match("^B1:[%d%-]+:I:")
    if invitation then invites.seen = invites.seen + 1 end
    local peer, session
    if event == "CHAT_MSG_ADDON" then peer = ns.Character(sender)
    elseif validID(sender) then
        if data:sub(1,3) == "B1:" then session = sender end
        peer = battleRoute(nil, sender, session)
    end
    if peer and invitation then invites.verified = invites.verified + 1 end
    if peer then return peer, data, session end
end

function ns.SendPeerPacket(peer, data, session, preferred)
    if not packet(data) or ns.Locked() or secret(peer) or type(peer) ~= "table"
        or secret(peer.key) or secret(peer.tag) then return end
    local send, result, route = ns.PeerChannel(peer)
    if not send then return end
    if peer.tag then
        -- Direct replies must go back to the exact sender. For a new group
        -- send, a room hint can disambiguate only currently verified sessions.
        if secret(session) or secret(preferred) then return end
        if (session or preferred) and data:sub(1,3) ~= "B1:" then return end
        local target, id = battleRoute(peer.tag, session, session or preferred)
        if not target or target.key ~= peer.key then return end
        if data:sub(1,3) == "B1:" then route = id end
        result = read(send, id, peerPrefix, data)
    else
        local target = ns.Character(peer.name)
        if not target or target.key ~= peer.key then return end
        result = read(send, peerPrefix, data, "WHISPER", target.name)
    end
    -- Success means queued for submission. A send failure is never retried as chat.
    if result == 0 or result == true then return true, route end
end
