local _, ns = ...
local Store = {}
Store.__index = Store

local function recentFirst(a, b)
    return a.serial > b.serial
end

local function indexOf(tabs, thread)
    for i, t in ipairs(tabs) do
        if t == thread then return i end
    end
end

local function byTab(a, b)
    return a.tab < b.tab
end

local function incoming(lines)
    local n = 0
    for _, line in ipairs(lines) do
        if not line.out then n = n + 1 end
    end
    return n
end

function ns.NewStore(db)
    db.options = db.options or {}
    local self = setmetatable({
        db = db, options = db.options, drafts = {}, threads = {}, tabs = {}, serial = 0,
    }, Store)
    for k, field in pairs(ns.fields) do
        if not ns.Choice(field, self.options[k]) then self.options[k] = field.default end
    end
    local days = self.options.retention
    local cutoff = days > 0 and time() - days * 86400 or 0
    for _, thread in ipairs(days ~= 0 and db.history or {}) do
        local lines = thread.lines
        while lines[1] and lines[1].at < cutoff do table.remove(lines, 1) end
        if #lines > 0 then
            thread.unread = math.min(thread.unread, incoming(lines))
            self.threads[thread.key] = thread
            self.serial = math.max(self.serial, thread.serial)
            if thread.tab and self.options.restore then
                table.insert(self.tabs, thread)
            else
                thread.tab = nil
            end
        end
    end
    table.sort(self.tabs, byTab)
    self.active = self.threads[db.selected]
    if not self.active or not self.active.tab then self.active = self.tabs[1] end
    -- Rebuild the persisted copy on PLAYER_LOGOUT, including UI reloads.
    db.history, db.selected = nil, nil
    return self
end

-- Keep saved variables bounded even when there are many live tabs. Drafts and
-- Battle.net routing IDs never go into the saved table.
function Store:Save()
    local db = self.db
    db.history, db.selected = nil, nil
    if self.options.retention == 0 then return end
    local history, candidates = {}, {}
    for _, thread in pairs(self.threads) do
        if #thread.lines > 0 then table.insert(candidates, thread) end
    end
    table.sort(candidates, recentFirst)
    local days = self.options.retention
    local cutoff = days > 0 and time() - days * 86400 or 0
    for _, t in ipairs(candidates) do
        local lines, unread, seen = {}, 0, 0
        local total = incoming(t.lines)
        for _, line in ipairs(t.lines) do
            if not line.out then seen = seen + 1 end
            if not line.private and line.at >= cutoff then
                lines[#lines+1] = line
                if not line.out and seen > total - t.unread then unread = unread + 1 end
            end
        end
        if #lines > 0 then
            history[#history+1] = {key=t.key, name=t.name, tag=t.tag, muted=t.muted,
                tab=t.tab, serial=t.serial, lines=lines, unread=unread}
            if t == self.active then db.selected = t.key end
            if #history == 60 then break end
        end
    end
    db.history = history
end

function Store:Set(key, value)
    if not ns.fields[key] or not ns.Choice(ns.fields[key], value) then return end
    self.options[key] = value
    if key == "retention" and value == 0 then
        self.db.history, self.db.selected = nil, nil
    end
end

function Store:ResetLook()
    for i = 2, #ns.groups[2] do
        local field = ns.groups[2][i]
        self:Set(field[1], field.default)
    end
    self.db.window, self.db.launcher = nil, nil
end

function Store:Open(peer)
    local thread = self.threads[peer.key]
    if not thread then
        thread = {key=peer.key, name=peer.name, tag=peer.tag, lines={}, unread=0, serial=0}
        self.threads[peer.key] = thread
    end
    if not thread.tab then
        local last = self.tabs[#self.tabs]
        thread.tab = last and last.tab + 1 or 1
        table.insert(self.tabs, thread)
    end
    return thread
end

function Store:Add(peer, text, out)
    local thread = self:Open(peer)
    self.serial = self.serial + 1
    thread.serial = self.serial
    thread.name = peer.name
    local lines = thread.lines
    if #lines >= 150 then
        table.remove(lines, 1)
        thread.unread = math.min(thread.unread, incoming(lines))
    end
    local private = self.options.retention == 0 or nil
    table.insert(lines, { at=time(), text=text, out=out, private=private })
    if not out then thread.unread = thread.unread + 1 end
    return thread
end

function Store:Select(thread)
    self.active = thread and self:Open(thread)
    if thread then thread.unread = 0 end
end

function Store:Close(thread)
    local i = indexOf(self.tabs, thread)
    if not i then return end
    table.remove(self.tabs, i)
    thread.tab = nil
    -- A dismissed unread tab should not immediately reopen from the launcher.
    thread.unread = 0
    if self.active == thread then self.active = self.tabs[i] or self.tabs[i-1] end
end

function Store:Delete(thread)
    self:Close(thread)
    self.threads[thread.key], self.drafts[thread.key] = nil, nil
end

function Store:Unread()
    local count = 0
    for _, t in pairs(self.threads) do count = count + t.unread end
    return count
end

function Store:NextUnread()
    local first
    for _, t in pairs(self.threads) do
        if t.unread > 0 and (not first or t.serial < first.serial) then first = t end
    end
    return first
end

function Store:Find(query)
    query = query:lower()
    local list, previews, matches = {}, {}, {}
    for _, t in pairs(self.threads) do
        local line = t.lines[#t.lines]
        if not (t.tag or t.name):lower():find(query, 1, true) then
            line = nil
            for i = #t.lines, 1, -1 do
                if t.lines[i].text:lower():find(query, 1, true) then
                    line = t.lines[i]
                    matches[t.key] = i
                    break
                end
            end
        end
        if line or #t.lines == 0 and t.name:lower():find(query, 1, true) then
            table.insert(list, t)
            previews[t.key] = line and line.text or self.drafts[t.key]
        end
    end
    table.sort(list, recentFirst)
    return list, previews, matches
end
