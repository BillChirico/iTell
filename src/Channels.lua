local _, ns = ...
local read = ns.Read
local Channels = {}
Channels.__index = Channels
ns.channelIDs = {"PARTY", "RAID", "INSTANCE_CHAT", "GUILD"}

-- Native WoW chat never enters the whisper store or iTell's group protocol.
-- Subscribe on the event frame only, leaving every native chat frame alone.
local routes = {
    CHAT_MSG_PARTY="PARTY", CHAT_MSG_PARTY_LEADER="PARTY",
    CHAT_MSG_RAID="RAID", CHAT_MSG_RAID_LEADER="RAID", CHAT_MSG_GUILD="GUILD",
    CHAT_MSG_INSTANCE_CHAT="INSTANCE_CHAT", CHAT_MSG_INSTANCE_CHAT_LEADER="INSTANCE_CHAT",
}
function ns.ChannelForEvent(event)
    return routes[ns.Public(event)]
end

local membership = {
    GROUP_JOINED=true, GROUP_LEFT=true, PLAYER_GUILD_UPDATE=true, ADDON_RESTRICTION_STATE_CHANGED=true,
    -- Core also handles these events for the rest of the add-on.
    GROUP_ROSTER_UPDATE=false, GUILD_ROSTER_UPDATE=false, PLAYER_ENTERING_WORLD=false, ZONE_CHANGED_NEW_AREA=false,
    PLAYER_LOGIN=false, PLAYER_REGEN_ENABLED=false, PLAYER_REGEN_DISABLED=false,
}

function Channels:Register(frame)
    for event in pairs(routes) do pcall(frame.RegisterEvent, frame, event) end
    for event, exclusive in pairs(membership) do
        if exclusive then pcall(frame.RegisterEvent, frame, event) end
    end
end

local function assign(room, audience, detail, reset)
    local changed = reset or audience ~= room.audience
    if changed then
        room.lines, room.seen, room.draft, room.incoming, room.unread = {}, {}, "", 0, 0
        room.audience = audience
    end
    changed = changed or detail ~= room.detail
    room.available, room.detail = audience ~= nil, detail
    return changed
end

local function subgroup()
    local index = read(UnitInRaid, "player")
    if type(index) ~= "number" or not GetRaidRosterInfo then return end
    local ok, _, _, group = pcall(GetRaidRosterInfo, index)
    if ok and type(ns.Public(group)) == "number" then return group end
end

local function playerCount(count)
    if type(count)=="number" and count>0 then return ns.L("%d players"):format(count) end
end

-- WoW owns the formatted messages during lockdown. Only the public line
-- numbers identify which of its rows belong to this channel and membership.
-- Don't retain event payloads, authors, GUIDs or a copy of the chat text.
local function liveMembership(room, available, entering, reset)
    local changed = room.available ~= available
    if not available then
        room.liveIDs = nil
    elseif entering or reset or changed or not room.liveIDs then
        local ids = {}
        if entering and not reset and not changed then
            for _,line in ipairs(room.lines) do
                if line.id then ids[#ids+1] = line.id end
            end
        end
        room.liveIDs = ids
    end
    room.available = available
    return changed or reset
end

local function nativeLine(ui, room, lineID)
    local ids = room.liveIDs
    if not ids or ns.store.options.streamer or type(ns.Public(lineID)) ~= "number"
        or lineID <= 0 or lineID % 1 ~= 0 then return end
    if read(C_ChatInfo and C_ChatInfo.IsChatLineCensored, lineID) ~= false then return end
    for i=#ids,1,-1 do if ids[i] == lineID then return end end
    if #ids == 150 then table.remove(ids, 1) end
    ids[#ids+1] = lineID
    ui:NativeChannelChanged(room)
end

-- Size and roster changes alone don't invalidate a draft. A different guild,
-- a fresh group or a different raid subgroup does, even before the next send.
function Channels:Refresh(event, category)
    local home, instanceCategory = ns.Public(LE_PARTY_CATEGORY_HOME), ns.Public(LE_PARTY_CATEGORY_INSTANCE)
    if instanceCategory == home then instanceCategory = nil end
    category = ns.Public(category)
    local groupChanged = event == "GROUP_LEFT" or event == "GROUP_JOINED"
    local reset = groupChanged and (not category or category == home)
    local resetInstance = groupChanged and (not category or category == instanceCategory)
    local locked = ns.Locked()
    local changed = self.locked ~= locked
    self.locked = locked
    -- The instance group can coexist with a home group. A zone change or
    -- an unqualified IsInGroup() cannot tell us who would receive /i.
    local instance = instanceCategory ~= nil and read(IsInGroup, instanceCategory) == true
    local checkHome = home ~= nil or not instance
    local raid = checkHome and read(IsInRaid, home) == true
    local party = raid or checkHome and read(IsInGroup, home) == true
    local member = read(IsInGuild) == true
    if locked then
        -- Show membership using only public flags. Wait for unlock to check
        -- the actual audience before restoring any messages or drafts.
        if reset then
            assign(self.PARTY, nil, nil, true)
            assign(self.RAID, nil, nil, true)
        end
        if resetInstance or (self.INSTANCE_CHAT.available and not instance) then
            resetInstance = true
            assign(self.INSTANCE_CHAT, nil, nil, true)
        end
        local partyChanged = liveMembership(self.PARTY, party, changed,
            reset or self.RAID.available ~= raid or (raid and event == "GROUP_ROSTER_UPDATE"))
        local raidChanged = liveMembership(self.RAID, raid, changed, reset)
        local instanceChanged = liveMembership(self.INSTANCE_CHAT, instance, changed, resetInstance)
        local guildChanged = liveMembership(self.GUILD, member, changed,
            event == "PLAYER_GUILD_UPDATE" and (not category or category == "player"))
        return changed or partyChanged or raidChanged or instanceChanged or guildChanged
    end
    for _, id in ipairs(ns.channelIDs) do self[id].liveIDs = nil end
    local count = read(GetNumGroupMembers, home)
    party = party or not IsInGroup and type(count) == "number" and count > 1
    local players = playerCount(count)
    local instanceDetail = instance and playerCount(read(GetNumGroupMembers, instanceCategory)) or nil
    local group = raid and subgroup()
    local partyDetail = group and ns.L("Group %d"):format(group) or not raid and party and players or nil
    local guild = read(GetGuildInfo, "player")
    if type(guild) ~= "string" or guild == "" then guild = nil end
    member = member or not IsInGuild and guild
    local partyID = group or raid and "subgroup" or party and "party" or nil
    local partyChanged = assign(self.PARTY, partyID, partyDetail, reset)
    local raidChanged = assign(self.RAID, raid or nil, raid and players or nil, reset)
    local instanceChanged = assign(self.INSTANCE_CHAT, instance or nil, instanceDetail, resetInstance)
    local guildChanged = assign(self.GUILD, member and (guild or true) or nil, member and guild or nil)
    return changed or partyChanged or raidChanged or instanceChanged or guildChanged
end

function ns.NewChannels()
    local channels = setmetatable({}, Channels)
    for _, id in ipairs(ns.channelIDs) do
        channels[id] = {id=id, lines={}, seen={}, draft="", incoming=0, unread=0, available=false}
    end
    channels:Refresh()
    return channels
end

local function ownMessage(peer, guid)
    local player = read(UnitGUID, "player")
    if type(guid) == "string" and guid ~= "" and player then return guid == player end
    local me = ns.Character(ns.UnitName("player") or read(UnitName, "player"))
    return me ~= nil and me.key == peer.key
end

local function capture(room, event, text, sender, id, guid)
    if not room.available or ns.store.options.streamer then return end
    if issecretvalue and (issecretvalue(id) or issecretvalue(guid)) then return end
    if type(ns.Public(text)) ~= "string" or not text:find("%S") or text:find("|Hcensoredmessage:",1,true) then return end
    local peer = ns.Character(sender)
    if not peer then return end
    local contact = ns.store.threads[peer.key]
    if contact and contact.ignored then return end
    if type(id) == "number" then
        local check = C_ChatInfo and C_ChatInfo.IsChatLineCensored
        if check and read(check, id) ~= false then return end
    end
    id = type(id) == "number" and id > 0 and id % 1 == 0 and id or nil
    if id and room.seen[id] then return end
    local line = {text=text, name=peer.name, out=ownMessage(peer, guid), time=time(),
        leader=event:find("_LEADER$") ~= nil, class=ns.PlayerClass(guid), id=id}
    if #room.lines == 150 then
        local old = table.remove(room.lines, 1)
        if old.id then room.seen[old.id] = nil end
        if not old.out then
            room.incoming = room.incoming - 1
            room.unread = math.min(room.unread, room.incoming)
        end
    end
    room.lines[#room.lines+1] = line
    if id then room.seen[id] = true end
    if not line.out then room.incoming, room.unread = room.incoming+1, room.unread+1 end
    return line
end

function Channels:OnEvent(ui, event, ...)
    local id = routes[event]
    if id then
        -- The first chat event can precede the roster or restriction update.
        local locked = ns.Locked()
        if (self.locked ~= locked or not self[id].available) and self:Refresh() then ui:ChannelsChanged() end
        if locked or self.locked then
            local lineID = select(11, ...)
            nativeLine(ui, self[id], lineID)
            return true
        end
        local text, sender = ...
        local line = capture(self[id], event, text, sender, select(11,...))
        if line then ui:ChannelsChanged(id, line) end
        return true
    end
    if membership[event] ~= nil then
        if self:Refresh(event, ...) then ui:ChannelsChanged() end
        return membership[event]
    end
end

function Channels:Send(id, text)
    if ns.store.options.streamer then return nil, "Chat is restricted right now." end
    if type(ns.Public(id)) ~= "string" or routes["CHAT_MSG_"..id] ~= id then
        return nil, "This channel is unavailable."
    end
    local room = self[id]
    local lines = room.lines
    if self:Refresh() and ns.ui and ns.ui.channels == self then ns.ui:ChannelsChanged() end
    if self.locked or ns.Locked() then return nil, "Chat is restricted right now." end
    if not room.available or room.lines ~= lines then return nil, "This channel is unavailable." end
    if type(ns.Public(text)) ~= "string" or not text:find("%S") then return nil, "Write a message first." end
    if #text > 255 then return nil, "Keep the message under 256 bytes." end
    if text:find("%c") then return nil, "Send one line at a time." end
    if text:find("|Hcensoredmessage:",1,true) then return nil, "Chat is restricted right now." end
    -- Submit once to the exact native audience. Only its chat event appends a line.
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if not send then return nil, "This channel is unavailable." end
    local ok, result = pcall(send, text, id)
    if not ok or issecretvalue and issecretvalue(result) or result == false then return nil, "Send failed" end
    return true
end
