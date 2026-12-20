local _, ns = ...
local Store = {}
Store.__index = Store
local LINE_LIMIT, THREAD_LIMIT = 150, 60

-- Stable wire and saved choices. Append new icons without renumbering old ones.
ns.reactions = {"Love", "Like", "Dislike", "Laugh", "Wow", "Sad", "Fire", "Eggplant"}

local function revision(value)
    if type(value) == "number" and value > 0 and value < 1e9 and value % 1 == 0 then return value end
end

function ns.ValidGroupID(id)
    return type(id) == "string" and #id <= 24 and id:match("^%d+%-%d+$")
end

-- Check complete UTF-8 after packet reassembly, including link labels. Reject
-- overlong sequences, surrogates and code points past U+10FFFF.
local function validUTF8(text)
    local i = text:find("[\128-\255]")
    while i do
        local a, b = text:byte(i, i+1)
        if a < 194 or a > 244 or not b or a == 224 and b < 160 or a == 237 and b > 159
            or a == 240 and b < 144 or a == 244 and b > 143 then return end
        local last = i + (a < 224 and 1 or a < 240 and 2 or 3)
        for j=i+1,last do
            local byte = text:byte(j)
            if not byte or byte < 128 or byte > 191 then return end
        end
        i = text:find("[\128-\255]", last+1)
    end
    return true
end

function ns.ValidGroupName(name)
    if type(name) ~= "string" or name:find("[|%c]") then return end
    name = name:gsub("^ +", ""):gsub(" +$", "")
    if #name > 0 and #name <= 48 and validUTF8(name) then return name end
end

-- Group drafts bypass native chat checks. Consume each full item link at its
-- opening pipe so nested markup cannot be stripped into a valid outer link.
function ns.ValidGroupText(text)
    if type(ns.Public(text)) ~= "string" or #text > 255 or not text:find("%S")
        or text:find("%c") or not validUTF8(text) then return end
    local i = text:find("|", 1, true)
    while i do
        local _, color = text:find("^|c%x%x%x%x%x%x%x%x", i)
        if not color then _, color = text:find("^|cnIQ%d:", i) end
        local _, last, id = text:find("^|Hitem:(%d+[%d:%-]*)|h[^|]+|h", color and color+1 or i)
        if not id or id:find("%d%-") or id:find("%-%D") or id:find("%-$") then return end
        if color then
            if text:sub(last+1, last+2) ~= "|r" then return end
            last = last + 2
        end
        i = text:find("|", last+1, true)
    end
    return true
end

local function copyReactions(from, to)
    to.reactionOrder = revision(from.reactionOrder)
    local id = from.reactionID
    if type(id) ~= "string" or #id > 24 or not id:match("^%d+%-%d+$") then return end
    to.reactionID = id
    to.myRevision, to.theirRevision = revision(from.myRevision), revision(from.theirRevision)
    if to.myRevision and ns.reactions[from.mine] then to.mine = from.mine end
    if to.theirRevision and ns.reactions[from.theirs] then to.theirs = from.theirs end
end

local function recentFirst(a, b)
    if a.serial == b.serial then return a.key < b.key end
    return a.serial > b.serial
end

local function indexOf(list, value)
    for i, item in ipairs(list) do
        if item == value then return i end
    end
end

local function countIncoming(lines)
    local n = 0
    for _, line in ipairs(lines) do
        if not line.out then n = n + 1 end
    end
    return n
end

local function tableOrEmpty(value)
    return type(value) == "table" and value or {}
end

local function number(value)
    if type(value) == "number" and value >= 0 and value < 1e14 then return math.floor(value) end
end

local function label(value)
    if type(value) == "string" and #value > 0 and #value <= 255 and not value:find("[|%c]") then return value end
end

local anchors = {CENTER=true, LEFT=true, RIGHT=true, TOP=true, BOTTOM=true,
    TOPLEFT=true, TOPRIGHT=true, BOTTOMLEFT=true, BOTTOMRIGHT=true}
local function position(value)
    if type(value) == "table" and anchors[value.point] and anchors[value.relative]
        and type(value.x) == "number" and math.abs(value.x) < 1e6
        and type(value.y) == "number" and math.abs(value.y) < 1e6 then
        return {point=value.point, relative=value.relative, x=value.x, y=value.y}
    end
end

-- Validate identities without using live APIs at login. The transport verifies
-- the actual recipient again before sending.
local function validContact(t)
    if type(t) ~= "table" or not label(t.name) then return false end
    if t.tag then
        return label(t.tag) and t.tag:match("^([^#%s]+)#%d+$") == t.name and t.key == "bn:" .. t.tag:lower()
    end
    return t.key == "wow:" .. t.name:lower()
end

local function newThread(peer)
    return {key=peer.key, name=peer.name, tag=peer.tag, lines={}, eligible={}, unread=0, serial=0,
        privacy="default"}
end

local function groupKey(key)
    return type(key) == "string" and ns.ValidGroupID(key:match("^group:(.+)$"))
end

-- Group rosters, authors and votes all use the complete public identity.
-- Validate its shape here. The transport verifies live Battle.net sessions.
function ns.GroupPeer(name, battle)
    if type(ns.Public(name)) ~= "string" or #name > 64 or not validUTF8(name) then return end
    if not battle then return ns.Character(name) end
    if battle == true and name:match("^[%w\128-\255]+#%d+$") then
        return {key="bn:"..name:lower(), name=name, tag=name}
    end
end

function Store:Departures(battle)
    return (battle and self.account or self.db).groupDepartures
end

-- Older characters also have Battle.net departures. Keep the newest valid
-- marker, so switching characters cannot revive a room that was left.
local function pruneDepartures(self, now)
    local character, shared = {}, {}
    for _, source in ipairs({self.db, self.account}) do
        for key, at in pairs(tableOrEmpty(source.groupDepartures)) do
            local stamp = number(at)
            if stamp and stamp == at and at > now - 90*86400 and at <= now then
                if source == self.db and groupKey(key) then
                    character[key] = at
                elseif type(key)=="string" and ns.ValidGroupID(key:match("^battle:(.+)$")) then
                    shared[key] = math.max(shared[key] or 0, at)
                end
            end
        end
    end
    self.db.groupDepartures, self.account.groupDepartures = character, shared
end

-- Keep membership separate from contacts and message retention. Never restore
-- outstanding invitations or transient delivery state from saved variables.
local function copyRoom(room)
    if type(room) ~= "table" or not revision(room.revision) then return end
    local battle = room.battle or nil
    local owner = ns.GroupPeer(room.owner, battle)
    if not owner then return end
    local members, departed, count = {}, {}, 0
    for key, name in pairs(tableOrEmpty(room.members)) do
        local peer = ns.GroupPeer(name, battle)
        count = count + 1
        if not peer or peer.key ~= key or count > 10 then return end
        members[key] = peer.name
    end
    if not members[owner.key] then return end
    for key, value in pairs(tableOrEmpty(room.departed)) do
        local peer = type(key) == "string" and ns.GroupPeer(key:match(battle and "^bn:(.+)$" or "^wow:(.+)$"), battle)
        if peer and peer.key == key and revision(value) then departed[key] = value end
    end
    return {owner=members[owner.key], members=members, departed=departed, revision=room.revision, battle=battle}
end

local function groupThread(key, name, room)
    if not groupKey(key) then return end
    name = ns.ValidGroupName(name)
    room = copyRoom(room)
    if not name or not room then return end
    local t = newThread({key=key, name=name})
    room.pending = {}
    t.room, t.accepted = room, true
    return t
end

-- Leaving a room must not erase the sender or reaction on an older message.
local function participant(room, name)
    local peer = ns.GroupPeer(name, room.battle)
    if peer and (room.members[peer.key] or room.departed[peer.key]) then return peer end
end

local function copyMetadata(t, from, to, seen)
    if not t.room then
        copyReactions(from, to)
        return true
    end
    local author = participant(t.room, from.author)
    local id = ns.ValidGroupID(from.messageID)
    if not author or not id or not ns.ValidGroupText(from.text) then return end
    if seen then
        local key = author.key .. ":" .. id
        if seen[key] then return end
        seen[key] = true
    end
    to.author, to.messageID = author.name, id
    for key, vote in pairs(tableOrEmpty(from.votes)) do
        local voter = type(vote) == "table" and participant(t.room, vote.name)
        if voter and voter.key == key and revision(vote.revision)
            and (vote.value == 0 or ns.reactions[vote.value]) then
            to.votes = to.votes or {}
            to.votes[key] = {name=voter.name, value=vote.value, revision=vote.revision}
        end
    end
    return true
end

-- A saved Battle.net line keeps its original lifetime. An alt's personal
-- retention choice applies to new messages, never to an older shared copy.
local function retainedDays(t, at, now, days)
    if days == 0 then return end
    if t.privacy == "day" then days = 1 end
    if days < 0 or at >= now - days*86400 then return days end
end

local function preferences(t, now)
    local p = {}
    if t.muted == true then p.muted = true end
    if number(t.muteUntil) and t.muteUntil > now then p.muteUntil = t.muteUntil end
    if t.pinned == true then p.pinned = true end
    if t.favorite == true then p.favorite = true end
    if t.hidePreviews == true then p.hidePreviews = true end
    if t.acceptedByUser == true then p.acceptedByUser = true end
    if t.privacy == "never" or t.privacy == "day" then p.privacy = t.privacy end
    if ns.sounds[t.sound] or t.sound == "off" then p.sound = t.sound end
    p.alias, p.note, p.group = label(t.alias), label(t.note), label(t.group)
    if label(t.color) and t.color:match("^%x%x%x%x%x%x$") then p.color = t.color end
    if t.notify == "silent" or t.notify == "always" then p.notify = t.notify end
    if t.bypassDnd == true then p.bypassDnd = true end
    if t.ignored == true then p.ignored = true end
    if number(t.preferredReply) and t.preferredReply%1==0 and t.preferredReply>=1 and t.preferredReply<=24 then
        p.preferredReply=t.preferredReply
    end
    return p
end

local function renumber(tabs)
    for i, t in ipairs(tabs) do t.tab = i end
end

local function restoreHistory(self, saved, now, shared)
    if type(saved) ~= "table" or type(saved.lines) ~= "table" then return end
    local t = self.threads[saved.key]
    if not (t and t.room) and not validContact(saved) then return end
    t = t or newThread(saved)
    if t.privacy == "never" or #t.eligible > 0 then return end
    local seen = t.room and {}
    -- Shared messages can expire out of order when characters have different
    -- retention periods. Match unread lines before filtering out expired ones.
    local unseen = shared and self:UnreadLines(saved)
    for i = math.max(1, #saved.lines - LINE_LIMIT + 1), #saved.lines do
        local line = saved.lines[i]
        if type(line) == "table" and not line.private and type(line.text) == "string" and line.text:find("%S")
            and not line.text:find("|Hcensoredmessage:", 1, true)
            and number(line.at) and line.at <= 32503680000 then
            local days = self.options.retention
            if shared then
                local field = ns.fields.retention
                days = ns.Choice(field,line.keepDays) and line.keepDays or field.default
            end
            days = retainedDays(t,line.at,now,days)
            local item = {star=line.star == true or nil, text=line.text, at=number(line.at), out=line.out == true,
                serial=number(line.serial) or number(saved.serial) or 0}
            if days and copyMetadata(t, line, item, seen) then
                if t.room and t.room.battle then item.keepDays = days end
                if unseen and unseen[line] then t.unread = t.unread + 1 end
                t.lines[#t.lines+1] = item
                t.eligible[#t.eligible+1] = item
            end
        end
    end
    local last = t.lines[#t.lines]
    if not last then return end
    t.activity, t.serial = last.at, last.serial
    if not shared then t.unread = math.min(number(saved.unread) or 0, countIncoming(t.lines)) end
    if not t.room and saved.muted == true then t.muted = true end -- v1.1 and earlier
    t.accepted = t.room ~= nil or t.acceptedByUser or saved.accepted == true or countIncoming(t.lines) < #t.lines
    t.request = not t.accepted and saved.request == true
    t.retainedRequest = t.request or nil
    self.serial = math.max(self.serial, t.serial)
    self.threads[t.key] = t
    if self.options.restore and not t.room then t.tab = number(saved.tab) end
    if shared and self.options.retention == 0 then
        -- Keep saved history available to cleanup, but out of session-only
        -- transcripts, search results, previews and notification counts.
        for line in pairs(self:UnreadLines(t)) do line.hiddenUnread = true end
        t.lines, t.unread, t.serial, t.activity = {}, 0, 0, nil
    end
end

local function restoreGroup(self, t, view, privacy, now)
    for k, value in pairs(preferences(tableOrEmpty(view), now)) do t[k] = value end
    t.privacy = (privacy == "never" or privacy == "day") and privacy or "default"
    if self.options.restore then
        -- First visit on a new character puts shared rooms after local tabs.
        -- A saved view with no tab means the player explicitly closed it.
        if type(view) == "table" then t.tab = number(view.tab)
        elseif t.room.battle then t.tab = math.huge end
    end
    self.threads[t.key] = t
end

function ns.NewStore(db, account)
    db = tableOrEmpty(db)
    if account == db then account = nil end
    db.options = tableOrEmpty(db.options)
    -- Older versions saved Off even for untouched settings. Apply each new
    -- default once per character so later opt-outs survive reloads.
    if db.insertLinksMigrated ~= true then
        db.options.insertLinks = nil
        db.insertLinksMigrated = true
    end
    if db.focusMigrated ~= true then
        db.options.focus = nil
        db.focusMigrated = true
    end
    if db.pulseMigrated ~= true then
        db.options.pulse = nil
        db.pulseMigrated = true
    end
    db.launcher, db.window = position(db.launcher), position(db.window)
    for i=0,4 do db["popout"..i] = position(db["popout"..i]) end
    local self = setmetatable({
        db=db, account=tableOrEmpty(account), options=db.options, drafts={}, threads={}, tabs={}, closed={}, serial=0, private=false,
    }, Store)
    for k, field in pairs(ns.fields) do
        if not ns.Choice(field, self.options[k]) then self.options[k] = field.default end
    end
    local now = time()
    pruneDepartures(self, now)
    for key, p in pairs(tableOrEmpty(db.contacts)) do
        if validContact(p) and p.key == key then
            local t = newThread(p)
            for k, value in pairs(preferences(p, now)) do t[k] = value end
            t.accepted = t.acceptedByUser
            if t.pinned and self.options.restore then t.tab = number(p.tab) end
            self.threads[key] = t
        end
    end
    -- The account record wins over another character's pre-upgrade copy,
    -- including when the shared history has deliberately been cleared.
    local shared, views, groups = {}, tableOrEmpty(db.battleViews), tableOrEmpty(db.groupChats)
    for key, p in pairs(tableOrEmpty(self.account.groupChats)) do
        local t = type(p) == "table" and groupThread(key, p.name, p.room)
        if t and t.room.battle then
            shared[key] = true
            self.account.groupDepartures["battle:"..key:sub(7)] = nil
            local view, legacy = views[key], groups[key]
            if not view and type(legacy) == "table" and type(legacy.room) == "table" and legacy.room.battle == true then
                view = legacy
            end
            restoreGroup(self,t,view,p.privacy,now)
        end
    end
    for key, p in pairs(groups) do
        local t = type(p) == "table" and groupThread(key, p.name, p.room)
        if t and not shared[key] and not (t.room.battle and self.account.groupDepartures["battle:"..key:sub(7)]) then
            restoreGroup(self,t,p,p.privacy,now)
        end
    end
    for i, saved in ipairs(tableOrEmpty(self.account.history)) do
        if i > THREAD_LIMIT then break end
        if type(saved) == "table" and shared[saved.key] then restoreHistory(self,saved,now,true) end
    end
    if self.options.retention ~= 0 then
        for i, saved in ipairs(tableOrEmpty(db.history)) do
            if i > THREAD_LIMIT then break end
            if type(saved) == "table" and not shared[saved.key] then restoreHistory(self,saved,now) end
        end
    end
    for _, t in pairs(self.threads) do
        if t.tab then self.tabs[#self.tabs+1] = t end
    end
    table.sort(self.tabs, function(a, b)
        if a.pinned ~= b.pinned then return a.pinned == true end
        if a.tab == b.tab then return a.key < b.key end
        return a.tab < b.tab
    end)
    renumber(self.tabs)
    self.retainedSerial = self.serial
    self.active = self.threads[db.selected]
    if not self.active or not self.active.tab then self.active = self.tabs[1] end
    db.history, db.selected, db.contacts, db.groupChats = nil, nil, nil, nil
    db.battleViews = nil
    for key in pairs(self.account) do
        if key ~= "groupDepartures" then self.account[key] = nil end
    end
    return self
end

function Store:UnreadLines(t)
    local unseen, remaining = {}, number(t.unread) or 0
    for i = #t.lines, math.max(1, #t.lines - LINE_LIMIT + 1), -1 do
        if remaining == 0 then break end
        if type(t.lines[i]) == "table" and t.lines[i].out ~= true then
            unseen[t.lines[i]] = true
            remaining = remaining - 1
        end
    end
    return unseen
end

local function savedDays(self, t, line, now)
    if line.private then return end
    return retainedDays(t, line.at, now, line.keepDays or self.options.retention)
end

local function savedThread(self, t, now, atRiskOnly)
    local unseen = self:UnreadLines(t)
    local lines, unread, accepted, request = {}, 0, t.acceptedByUser, t.retainedRequest
    for _, line in ipairs(t.eligible) do
        local days = savedDays(self,t,line,now)
        if days and not (atRiskOnly and line.keepDays) then
            -- Whitelist fields so cached text and transient UI state stay local.
            local item = {star=line.star, at=line.at, text=line.text, out=line.out, serial=line.retainedSerial or line.serial}
            if copyMetadata(t, line, item) then
                if t.room and t.room.battle then item.keepDays = days end
                lines[#lines+1] = item
                if unseen[line] or line.hiddenUnread then unread = unread + 1 end
                if line.out then accepted = true end
                request = request or line.request
            end
        end
    end
    if #lines == 0 then return end
    if t.room and t.room.battle then return {key=t.key,lines=lines,unread=unread} end
    return {key=t.key, name=t.name, tag=t.tag, tab=t.tab, serial=lines[#lines].serial,
        lines=lines, unread=unread, accepted=accepted, request=not accepted and request or nil}
end

-- Private traffic can fill the live window without evicting older saved
-- messages. Rank each scope separately so a busy alt cannot displace a
-- shared transcript and a shared transcript cannot displace an alt's whispers.
local function snapshot(self, atRiskOnly)
    local db, now = {contacts={}, groupChats={}, battleViews={}}, time()
    local account = {groupChats={}, history={}}
    local personal, shared = {}, {}
    for _, t in pairs(self.threads) do
        local p = preferences(t, now)
        local battle = t.room and t.room.battle
        if t.room then
            local name, room = ns.ValidGroupName(t.name), copyRoom(t.room)
            if name and room then
                p.tab = t.tab
                if battle then
                    account.groupChats[t.key] = {name=name,room=room,privacy=p.privacy}
                    p.privacy = nil
                    db.battleViews[t.key] = p
                else
                    p.name, p.room = name, room
                    db.groupChats[t.key] = p
                end
                if t.tab and t == self.active then db.selected = t.key end
            end
        elseif next(p) then
            p.key, p.name, p.tag = t.key, t.name, t.tag
            if p.pinned then p.tab = t.tab end
            db.contacts[t.key] = p
        end
        if t.privacy ~= "never" and (not battle or account.groupChats[t.key]) then
            local candidates = battle and shared or personal
            for i = #t.eligible, 1, -1 do
                local line = t.eligible[i]
                if savedDays(self,t,line,now) then
                    candidates[#candidates+1] = {key=t.key, serial=line.retainedSerial or line.serial}
                    break
                end
            end
        end
    end
    if self.options.retention ~= 0 then db.history = {} end
    for _, candidates in ipairs({personal,shared}) do
        table.sort(candidates, recentFirst)
        local history = candidates == shared and account.history or db.history
        for i = 1, math.min(#candidates, THREAD_LIMIT) do
            local t = self.threads[candidates[i].key]
            history[#history+1] = savedThread(self,t,now,atRiskOnly)
            if t.tab and t == self.active then db.selected = t.key end
        end
    end
    return db, account
end

function Store:Save()
    local saved, account = snapshot(self)
    pruneDepartures(self, time())
    self.db.history, self.db.selected, self.db.contacts = saved.history, saved.selected, saved.contacts
    self.db.groupChats, self.db.battleViews = saved.groupChats, saved.battleViews
    self.account.groupChats, self.account.history = account.groupChats, account.history
end

-- The This session warning excludes already saved Battle.net lines, which
-- stay on the account even if the current character stops saving history.
function Store:StorageInfo(atRiskOnly)
    local saved, account = snapshot(self,atRiskOnly)
    local info = {messages=0, threads=0, bytes=0, stars=0, contacts=0}
    for _, scope in ipairs({saved,account}) do
        for _, t in ipairs(scope.history or {}) do
            info.threads = info.threads + 1
            for _, line in ipairs(t.lines) do
                info.bytes = info.bytes + #line.text
                info.messages = info.messages + 1
                if line.star then info.stars = info.stars + 1 end
            end
        end
    end
    for _ in pairs(saved.contacts) do info.contacts = info.contacts + 1 end
    return info
end

function Store:Set(key, value)
    if not ns.fields[key] or not ns.Choice(ns.fields[key], value) then return end
    self.options[key] = value
    if key == "retention" and value == 0 then
        self.db.history, self.db.selected = nil, nil
    end
end

function Store:ResetLook()
    for _, group in ipairs(ns.groups) do
        if group.visual then
            for i = 2, #group do
                local field = group[i]
                self:Set(field[1], field.default)
            end
        end
    end
    self.db.window, self.db.launcher, self.db.popoutSizes = nil, nil, nil
    for i=0,4 do self.db["popout"..i] = nil end
    self.db.custom, self.db.size, self.db.launchTexture = nil, nil, nil
end

function Store:SetPrivate(enabled)
    self.private = enabled == true
end

function Store:IsPrivate(t)
    return self.private or self.options.retention == 0 or (t and t.privacy == "never") or false
end

function Store:HasDraft(t)
    return self.drafts[t.key] ~= nil or t.split ~= nil or t.replyLine ~= nil
end

function Store:HistoryPreview(t, line)
    if not self.options.previews or self.options.streamer or t.hidePreviews or t.request
        or self:IsPrivate(t) or (line and line.private) then return end
    if line then return line.text end
    if not t.draftPrivate and not (t.split and t.split.private) then return self.drafts[t.key] end
end

function Store:SetPrivacy(t, mode)
    if self.deleted and self.deleted.thread==t then self.deleted=nil end
    if mode ~= "default" and mode ~= "never" and mode ~= "day" then return end
    t.privacy = mode
    if mode == "never" then
        t.eligible, t.retainedRequest = {}, nil
        for _, line in ipairs(t.lines) do line.private = true end
    end
end

function Store:IsMuted(t)
    if t.muteUntil and t.muteUntil > 0 and t.muteUntil <= time() then t.muteUntil = nil end
    return t.muted or t.muteUntil ~= nil
end

function Store:MuteFor(t, seconds)
    t.muted = nil
    t.muteUntil = seconds == 0 and 0 or time() + seconds
end

function Store:Move(t, index)
    if not t.tab then return end
    table.remove(self.tabs, t.tab)
    local first = 1
    while self.tabs[first] and self.tabs[first].pinned do first = first + 1 end
    local lo, hi = t.pinned and 1 or first, t.pinned and first or #self.tabs+1
    table.insert(self.tabs, math.max(lo, math.min(hi, index)), t)
    renumber(self.tabs)
end

function Store:Pin(t, enabled)
    t.pinned = enabled or nil
    if t.pinned and not t.tab then self:Open(t) end
    self:Move(t, t.pinned and 1 or #self.tabs)
end

function Store:Favorite(t, enabled)
    t.favorite = enabled or nil
end

function Store:Open(peer)
    local t = self.threads[peer.key]
    if not t then
        if peer.key:sub(1, 6) == "group:" then return end
        t = newThread(peer)
        self.threads[t.key] = t
    end
    if not t.tab then
        local recent = indexOf(self.closed, t)
        if recent then table.remove(self.closed, recent) end
        t.tab = #self.tabs+1
        self.tabs[t.tab] = t
        if t.pinned then self:Move(t, 1) end
    end
    return t
end

function Store:OpenGroup(key, name, room)
    local t = self.threads[key]
    if t then
        if not t.room or type(room) ~= "table" or t.room.battle ~= (room.battle or nil) then return end
        return self:Open(t)
    end
    t = groupThread(key, name, room)
    if not t then return end
    for id, name in pairs(tableOrEmpty(room.pending)) do
        local peer = ns.GroupPeer(name, t.room.battle)
        if peer and peer.key == id and not t.room.members[id] then t.room.pending[id] = peer.name end
    end
    self.threads[key] = t
    return self:Open(t)
end

function Store:Add(peer, text, out, details)
    details = details or {}
    local t, author = self.threads[peer.key]
    if peer.key:sub(1, 6) == "group:" then
        if not t or not t.room or not ns.ValidGroupID(details.messageID) then return end
        author = ns.GroupPeer(details.author, t.room.battle)
        if not author or not t.room.members[author.key] then return end
        for _, line in ipairs(t.lines) do
            if line.messageID == details.messageID and line.author:lower() == author.name:lower() then return end
        end
    end
    if details.keepClosed then
        t = t or newThread(peer)
        self.threads[peer.key] = t
    else
        t = self:Open(peer)
    end
    self.serial = self.serial + 1
    t.serial = self.serial
    if not t.room then t.name = peer.name end
    if peer.tag and peer.key == "bn:" .. peer.tag:lower() then t.tag = peer.tag end
    local lines = t.lines
    if #lines >= LINE_LIMIT then
        if self.deleted and self.deleted.thread==t then self.deleted=nil end
        if table.remove(lines, 1) == t.replyLine then t.replyLine = nil end
        t.unread = math.min(t.unread, countIncoming(lines))
    end
    t.activity = time()
    local line = {at=details.at or t.activity, text=text, out=out, serial=t.serial,
        private=(details.private or self:IsPrivate(t)) or nil}
    if author then line.author, line.messageID = author.name, details.messageID end
    lines[#lines+1] = line
    if not line.private then
        self.retainedSerial = self.retainedSerial + 1
        line.retainedSerial = self.retainedSerial
        if #t.eligible >= LINE_LIMIT then table.remove(t.eligible, 1) end
        t.eligible[#t.eligible+1] = line
    end
    if not out then t.unread = t.unread + 1 end
    return t
end

function Store:Select(thread, keepUnread)
    self.active = thread and self:Open(thread)
    if thread and not keepUnread then thread.unread = 0 end
end

function Store:Close(t)
    if not t.tab then return end
    local i = t.tab
    table.remove(self.tabs, i)
    renumber(self.tabs)
    t.tab, t.unread = nil, 0
    self.closed[#self.closed+1] = t
    if self.active == t then self.active = self.tabs[i] or self.tabs[i-1] end
end

function Store:Reopen()
    local t = table.remove(self.closed)
    if t then return self:Open(t) end
end

function Store:Clear(t)
    if self.deleted and self.deleted.thread==t then self.deleted=nil end
    if self.onClear then self:onClear(t) end
    if self.lastSender == t then self.lastSender = nil end
    t.scroll, t.request, t.replyLine, t.retainedRequest = nil, nil, nil, nil
    t.lines, t.eligible, t.unread, t.serial, t.activity = {}, {}, 0, 0, nil
end

-- One short undo window. Never evict a newer line to restore an older one,
-- or keep a message available after its contact or history has been cleared.
function Store:CanUndelete()
    local d=self.deleted
    if d and time()<d.expires and self.threads[d.thread.key]==d.thread
        and #d.thread.lines<LINE_LIMIT and (not d.saved or #d.thread.eligible<LINE_LIMIT) then
        return true
    end
    self.deleted=nil
    return false
end

function Store:Undelete()
    if not self:CanUndelete() then return end
    local d=self.deleted
    self.deleted=nil
    local t=d.thread
    table.insert(t.lines,d.index,d.line)
    if d.saved then table.insert(t.eligible,d.saved,d.line) end
    if d.unread and t.unread>=d.after then t.unread=t.unread+1 end
    if d.request and not t.accepted then
        t.request=true
        if d.saved then t.retainedRequest=true end
    end
    local last=t.lines[#t.lines]
    t.activity,t.serial=last.at,last.serial
    return t
end

function Store:DeleteLine(t, line)
    local i = indexOf(t.lines, line)
    if not i then return false end
    -- Undo restores content, never an in-flight send or reaction retry.
    if t.room then line.waiting, line.votePending = nil, nil end
    local d={thread=t,line=line,index=i,saved=indexOf(t.eligible,line),expires=time()+30,request=t.request}
    self.deleted=d
    if C_Timer and C_Timer.After then
        C_Timer.After(30,function() self:CanUndelete() end)
    end
    if not line.out then
        local after = 0
        for j = i+1, #t.lines do if not t.lines[j].out then after = after+1 end end
        d.unread,d.after=after<t.unread,after
        if d.unread then t.unread = t.unread-1 end
    end
    table.remove(t.lines, i)
    line.sync, line.offer, line.pendingReaction = nil, nil, nil
    if t.replyLine == line then t.replyLine = nil end
    if t.scroll and (t.scroll.line == line or t.scroll.next == line) then t.scroll = nil end
    if d.saved then table.remove(t.eligible,d.saved) end
    local last = t.lines[#t.lines]
    t.activity, t.serial = last and last.at, last and last.serial or 0
    if not last then t.request = nil end
    if #t.eligible == 0 then t.retainedRequest = nil end
    if self.onDeleteLine then self:onDeleteLine(t, line) end
    return true
end

function Store:Bookmark(t, line)
    if not indexOf(t.lines, line) then return false end
    line.star = not line.star or nil
    return true
end

function Store:MarkUnread(t, line)
    local first = indexOf(t.lines, line)
    if not first then return false end
    local count = 0
    for i = first, #t.lines do
        if not t.lines[i].out then count = count + 1 end
    end
    t.unread = math.max(t.unread, count)
    return count > 0
end

-- Capture line identities at confirmation time. Incoming whispers, even in
-- the same second, must never be deleted by an already open prompt.
function Store:CleanupPlan(filter)
    local plan, seen = {}, {}
    local before = filter.days and time() - filter.days * 86400
    for _, t in pairs(self.threads) do
        if not filter.thread or filter.thread == t then
            for _, list in ipairs({t.lines, t.eligible}) do
                for _, line in ipairs(list) do
                    if not seen[line] and (not before or line.at < before)
                        and (not filter.direction or (filter.direction == "out") == (line.out == true)) then
                        seen[line] = true
                        plan[#plan+1] = {thread=t, line=line}
                    end
                end
            end
        end
    end
    return plan
end

function Store:Clean(plan)
    local targets={}
    for _,entry in ipairs(plan) do
        local t=entry.thread
        if self.threads[t.key]==t then
            targets[t]=targets[t] or {}
            targets[t][entry.line]=true
        end
    end
    self.deleted=nil
    for t,removed in pairs(targets) do
        local unseen=self:UnreadLines(t)
        local function keep(list)
            local result={}
            for _,line in ipairs(list) do
                if not removed[line] then result[#result+1]=line end
            end
            return result
        end
        t.lines,t.eligible=keep(t.lines),keep(t.eligible)
        t.unread=0
        for _,line in ipairs(t.lines) do
            if unseen[line] then t.unread=t.unread+1 end
        end
        if t.scroll and (removed[t.scroll.line] or removed[t.scroll.next]) then t.scroll=nil end
        if removed[t.replyLine] then t.replyLine=nil end
        local last=t.lines[#t.lines]
        t.activity,t.serial=last and last.at,last and last.serial or 0
        if not last then t.request=nil end
        if #t.eligible==0 then t.retainedRequest=nil end
        if self.onDeleteLine then self:onDeleteLine(t) end
    end
end

function Store:Delete(t)
    self:Clear(t)
    self:Close(t)
    local i = indexOf(self.closed, t)
    if i then table.remove(self.closed, i) end
    t.split, t.draftPrivate = nil, nil
    self.threads[t.key], self.drafts[t.key] = nil, nil
end

function Store:Unread()
    local count = 0
    for _, t in pairs(self.threads) do count = count + t.unread end
    return count
end

-- A long transcript can remain unread while the player visits other chats.
function Store:NextUnread(current, reverse)
    local first, following
    local function before(a,b)
        if reverse then return recentFirst(a,b) end
        return recentFirst(b,a)
    end
    for _, t in pairs(self.threads) do
        if not t.request and t.unread > 0 then
            if not first or before(t,first) then first = t end
            if current and current.unread > 0 and before(current,t)
                and (not following or before(t,following)) then following = t end
        end
    end
    return following or first
end

-- Ignore hidden link IDs and texture paths while matching the displayed words.
function ns.PlainText(text)
    return (text:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[%w_]+:", ""):gsub("|r", "")
        :gsub("|T.-|t", ""):gsub("|A.-|a", ""))
end

local function contains(text, query)
    return text and text:lower():find(query, 1, true) ~= nil
end

local function lineMatches(line, query, filters, since)
    if filters.direction == "in" and line.out or filters.direction == "out" and not line.out then return false end
    if filters.star and not line.star then return false end
    if filters.items and not line.text:find("|Hitem:", 1, true) then return false end
    if line.at < since then return false end
    if filters.on and date("%Y-%m-%d", line.at) ~= filters.on then return false end
    if query == "" then return true end
    -- Immutable lines own their search cache. Removing a line releases its cache too.
    if not line.search then line.search = ns.PlainText(line.text):lower() end
    return line.search:find(query, 1, true) ~= nil
end

function Store:MatchingLines(t, query, filters)
    query, filters = query:lower(), filters or {}
    local since = filters.days and time()-filters.days*86400 or 0
    local matches = {}
    local remaining = filters.messages and filters.unread and t.unread
    local first = 1
    if remaining then
        first = #t.lines + 1
        while first > 1 and remaining > 0 do
            first = first - 1
            if not t.lines[first].out then remaining = remaining - 1 end
        end
    end
    for i = first, #t.lines do
        local line = t.lines[i]
        if (not remaining or not line.out) and lineMatches(line, query, filters, since) then
            matches[#matches+1] = i
        end
    end
    return matches
end

local function matchesThread(store, t, filters)
    if not t.room and not t.tab and #t.lines == 0 and not t.favorite and not t.pinned and not store:HasDraft(t)
        and not filters.muted and not filters.ignored and not filters.group then return false end
    if filters.thread and t~=filters.thread then return false end
    if filters.source == "wow" and (t.tag or t.room) or filters.source == "bn" and not t.tag then return false end
    if filters.unread and t.unread == 0 or filters.closed and t.tab then return false end
    if filters.muted and not store:IsMuted(t) or filters.favorite and not t.favorite then return false end
    if filters.requests and not t.request then return false end
    if filters.drafts and not store:HasDraft(t) then return false end
    if filters.ignored and not t.ignored then return false end
    if filters.group and t.group ~= filters.group then return false end
    return true
end

-- The first three results preserve the conversation lookup used by the rest of
-- the UI. The fourth contains every matching line index, oldest first.
function Store:Find(query, filters)
    query, filters = query:lower(), filters or {}
    local list, previews, matches, hits = {}, {}, {}, {}
    local lineFilter = filters.days or filters.on or filters.direction or filters.items or filters.messages or filters.star
    for _, t in pairs(self.threads) do
        if matchesThread(self, t, filters) then
            local name = contains(t.alias, query) or contains(t.tag or t.name, query)
            local indexes, index
            if query ~= "" or lineFilter then
                indexes = self:MatchingLines(t, query, filters)
                index = indexes[#indexes]
                if not index and name and lineFilter and not filters.messages then
                    -- A matching name still qualifies, but don't count unrelated
                    -- lines in the filtered date range as text matches.
                    local eligible = self:MatchingLines(t, "", filters)
                    index = eligible[#eligible]
                end
            end
            if index or name and not lineFilter then
                list[#list+1] = t
                local line = t.lines[index or #t.lines]
                previews[t.key] = self:HistoryPreview(t, line)
                hits[t.key], matches[t.key] = indexes, index
            end
        end
    end
    table.sort(list, recentFirst)
    return list, previews, matches, hits
end
