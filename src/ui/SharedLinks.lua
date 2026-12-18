local _, ns = ...
local UI = ns.UI
local pageSize = 4

local function visible(ui, t)
    return ui.store.threads[t.key] == t and not t.ignored and not t.request and not t.hidePreviews
        and not ui.store:IsPrivate(t) and ui.opts.previews and not ui.opts.streamer
end

local function newer(a, b)
    if a.line.at ~= b.line.at then return a.line.at > b.line.at end
    if a.line.serial ~= b.line.serial then return a.line.serial > b.line.serial end
    if a.thread ~= b.thread then return a.thread.key < b.thread.key end
    if a.index ~= b.index then return a.index > b.index end
    return a.order < b.order
end

-- Reuse the transcript parser and original line references. Keep the sorted
-- index only while the browser is open, across pages and search keystrokes.
local function buildIndex(ui, p)
    local index, sources = {}, {}
    for _, t in pairs(ui.store.threads) do
        if (not p.thread or p.thread == t) and visible(ui,t) then
            sources[t] = {lines=t.lines, count=#t.lines, serial=t.serial}
            for i, line in ipairs(t.lines) do
                if ui.store:HistoryPreview(t,line) then
                    ns.TranscriptText(line)
                    if line.links then
                        for order, link in ipairs(line.links) do
                            local item = link:match("|H(item:%d+[^|]*)|h")
                            local kind = item and "item" or link:find("|H",1,true) and "other" or "web"
                            local text = ns.PlainText(link)
                            index[#index+1] = {thread=t, line=line, index=i, order=order, link=link,
                                item=item, kind=kind, text=text, search=text:lower()}
                        end
                    end
                end
            end
        end
    end
    table.sort(index,newer)
    p.index, p.sources = index, sources
end

local function changed(ui,p)
    if not p.index then return true end
    for t in pairs(p.sources) do
        if not visible(ui,t) then return true end
    end
    for _, t in pairs(ui.store.threads) do
        if (not p.thread or p.thread == t) and visible(ui,t) then
            local prev = p.sources[t]
            if not prev or prev.lines ~= t.lines or prev.count ~= #t.lines or prev.serial ~= t.serial then
                return true
            end
        end
    end
    return false
end

local function matches(p)
    local query = p.search:GetText():lower()
    local list, seen = {}, {}
    for _, entry in ipairs(p.index) do
        local direction = entry.line.out and "out" or "in"
        if (p.kind == "all" or p.kind == entry.kind) and (not p.filter or p.filter == direction)
            and (query == "" or entry.search:find(query,1,true)) then
            local latest = p.collapse and seen[entry.link]
            if latest then
                latest.count = latest.count + 1
            else
                entry.count = 1
                list[#list+1], seen[entry.link] = entry, entry
            end
        end
    end
    return list
end

local function copied(p, entry)
    p.copied = entry
    p.nav:SetShown(not entry)
    p.clip:SetShown(entry ~= nil)
    p.copy:SetText(entry and entry.link or "")
    if entry then
        p.copy:SetFocus()
        p.copy:HighlightText()
    end
end

local function valid(ui, entry)
    if not entry or ns.Locked() then return false end
    local t, line = entry.thread, entry.line
    return visible(ui,t) and ui.store:HistoryPreview(t,line) and t.lines[entry.index] == line
        and line.links and line.links[entry.order] == entry.link
end

local function tooltipOff(button)
    if GameTooltip and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
end

local function drawRow(ui, p, row, entry)
    if row.entry ~= entry then
        tooltipOff(row)
        tooltipOff(row.insert)
    end
    row.entry = entry
    row:SetShown(entry ~= nil)
    row.copy:SetShown(entry ~= nil)
    row.insert:SetShown(entry ~= nil)
    if not entry then
        row.caption:SetText("")
        row.detail:SetText("")
        row.insert.hint = nil
        return
    end
    local label = entry.text
    if entry.count > 1 then label = "×" .. entry.count .. "   " .. label end
    row.caption:SetText(label)
    local direction = ns.L(entry.line.out and "Sent" or "Received")
    row.detail:SetText(date("%b %d",entry.line.at).."  •  "..direction.."  •  "..ui:Label(entry.thread))
    row.insert.hint = ns.L("Insert into draft for %s"):format(ui:Label(p.destination or entry.thread))
end

function UI:RefreshSharedLinks(page)
    local p = self.sharedLinks
    if not p or not p:IsVisible() then return end
    p.locked = ns.Locked()
    local restricted = p.locked or self.opts.streamer or not self.opts.previews
        or self.store:IsPrivate(p.thread) or p.thread and not visible(self,p.thread)
    if restricted then
        p.index, p.sources = nil, nil
        if p.search:GetText() ~= "" then p.search:SetText("") end
    elseif changed(self,p) then
        buildIndex(self,p)
    end
    local list = p.index and matches(p) or {}
    if p.copied and (page or not valid(self,p.copied)) then copied(p,nil) end
    p.scope:SetText(not restricted and p.thread and self:Label(p.thread) or ns.L("All conversations"))
    p.search:SetShown(not restricted)
    p.clear:SetShown(p.search:GetText() ~= "")
    p.filters:SetShown(not restricted)
    for key, button in pairs(p.kinds) do
        self:Style(button, key == p.kind and "accent" or "panel", key == p.kind and "white" or "text")
    end
    p.direction.caption:SetText(ns.L(p.filter=="out" and "Outgoing" or p.filter=="in" and "Incoming" or "Both ways"))
    self:Style(p.direction, p.filter and "active" or "panel", p.filter and "ink" or "text")
    self:Style(p.unique, p.collapse and "active" or "panel", p.collapse and "ink" or "text")
    local last = math.max(0, math.ceil(#list/pageSize)-1)
    p.page = math.max(0, math.min(last,page or p.page or 0))
    p.prev:SetShown(p.page > 0)
    p.next:SetShown(p.page < last)
    p.summary:SetText(#list > 0 and ns.L("%d results   •   Page %d of %d"):format(#list,p.page+1,last+1) or "")
    p.empty:SetShown(#list == 0)
    p.empty:SetText(ns.L(restricted and "Shared links are hidden by privacy or chat settings." or "No matching links."))
    for i,row in ipairs(p.rows) do drawRow(self,p,row,list[pageSize*p.page+i]) end
end

function UI:ShowSharedLinks(thread)
    local p = self.sharedLinks
    if thread and self.store.threads[thread.key] ~= thread then return end
    p.thread, p.destination = thread, thread or self.store.active
    p.cursor = p.destination == self.store.active and ns.Read(self.input.GetCursorPosition,self.input)
    p.draft = p.cursor and self.input:GetText()
    p.kind, p.filter, p.collapse, p.index = "all", nil, true, nil
    p.search:SetText("")
    self:Panel(p)
    self:RefreshSharedLinks(0)
    if p.search:IsVisible() then p.search:SetFocus() end
end

local function activate(ui,p,row,button,action)
    local entry, pressed = row.entry, button.pressed
    button.pressed = nil
    if not p:IsVisible() or pressed and pressed ~= entry then return end
    if not valid(ui,entry) then ui:RefreshSharedLinks() return end
    if action == "copy" then
        copied(p,entry)
    elseif action == "insert" then
        local t, cursor, draft = p.destination or entry.thread, p.cursor, p.draft
        if ui.store.threads[t.key] ~= t or not ui:Reveal(t) or t.request or t.ignored then return end
        ui:ShowThread(t,true,nil,nil,"peek")
        if cursor then
            local current=ui.input:GetText()
            ui.input:SetCursorPosition(current==draft and math.min(cursor,#current) or #current)
        end
        ui:InsertDraft(entry.link)
    else
        ui:ShowThread(entry.thread,false,entry.index,entry.text)
    end
end

local function makeRow(ui,p,y)
    local row = ui:Button(p,16,y,332,49,"")
    row.caption:ClearAllPoints()
    row.caption:SetPoint("TOPLEFT",row,"TOPLEFT",12,-3)
    row.caption:SetSize(308,22)
    row.caption:SetJustifyH("LEFT")
    ui:Color(row.caption,"ink")
    row.detail = ui:Text(row,12,25,308,18,"",12,"soft")
    row.copy = ui:Button(p,354,y+5,70,39,"Copy",nil,"Copy link")
    row.insert = ui:Button(p,430,y+5,74,39,"Insert")
    local function bind(button, action)
        button:SetScript("OnMouseDown",function() button.pressed = row.entry end)
        button:SetScript("OnClick",function() activate(ui,p,row,button,action) end)
    end
    bind(row,"jump")
    bind(row.copy,"copy")
    bind(row.insert,"insert")
    row:SetScript("OnEnter", function()
        local entry = row.entry
        if not GameTooltip or not valid(ui,entry) then return end
        GameTooltip:SetOwner(row,"ANCHOR_RIGHT")
        if entry.item and ui.opts.linkTips and GameTooltip.SetHyperlink then
            if not pcall(GameTooltip.SetHyperlink, GameTooltip, entry.item) then GameTooltip:Hide() end
        else
            GameTooltip:SetText(entry.text.."\n"..ns.L("Jump to message"),1,1,1,1,true)
            GameTooltip:Show()
        end
    end)
    return row
end

function UI:BuildSharedLinks()
    local p = self:Frame(self.frame, 0, 44, 520, 354)
    self.sharedLinks = p
    p:Hide()
    self:Text(p,16,0,193,24,"Shared links",16,"text","LEFT",true)
    p.scope = self:Text(p,16,23,193,19,"",12,"soft")
    p.search = self:Edit(p,214,5,258,34,"Search shared links",100)
    p.clear = self:Button(p,474,5,30,34,"",function() p.search:SetText("") end,"Clear search","Close")
    p.search.changed = function() self:RefreshSharedLinks(0) end
    p.search:SetScript("OnEscapePressed",function()
        if p.search:GetText() ~= "" then p.search:SetText("") else p.search:ClearFocus() end
    end)
    p.filters = self:Frame(p,16,47,488,31)
    p.kinds = {}
    local x = 0
    for _, choice in ipairs({{"all","All",47},{"item","Items",63},{"web","Websites",87},{"other","Other",70}}) do
        local key = choice[1]
        p.kinds[key] = self:Button(p.filters,x,0,choice[3],31,choice[2],function()
            p.kind = key
            self:RefreshSharedLinks(0)
        end)
        x = x + choice[3] + 5
    end
    p.direction = self:Button(p.filters,292,0,104,31,"",function()
        p.filter = not p.filter and "in" or p.filter == "in" and "out" or nil
        self:RefreshSharedLinks(0)
    end,"Cycle through incoming and outgoing links")
    p.unique = self:Button(p.filters,401,0,87,31,"Unique",function()
        p.collapse = not p.collapse
        self:RefreshSharedLinks(0)
    end,"Group identical links and show the latest occurrence")
    p.empty = self:Text(p,16,136,488,58,"",14,"soft","CENTER")
    p.empty:SetWordWrap(true)
    p.rows = {}
    for i=1,pageSize do p.rows[i] = makeRow(self,p,86+(i-1)*54) end
    local function turn(delta) self:RefreshSharedLinks(p.page+delta) end
    p.nav = self:Frame(p,16,306,488,34)
    p.prev = self:Button(p.nav,0,0,36,32,"",function() turn(-1) end,"Previous page","Left")
    p.next = self:Button(p.nav,452,0,36,32,"",function() turn(1) end,"Next page","Right")
    p.summary = self:Text(p.nav,40,0,408,32,"",12,"soft","CENTER")
    p.clip = self:Frame(p,16,306,488,34)
    p.copy = self:Edit(p.clip,0,0,332,34,"",65535)
    self:Text(p.clip,336,0,116,34,"Ctrl+C to copy",12,"ink","CENTER")
    local function close() copied(p,nil) end
    p.copy:SetScript("OnEnterPressed",close)
    p.copy:SetScript("OnEscapePressed",close)
    self:Button(p.clip,454,0,34,34,"",close,"Close","Close")
    p.clip:Hide()
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel",function(_,delta) turn(-delta) end)
    local elapsed = 0
    p:SetScript("OnUpdate",function(_,dt)
        elapsed = elapsed + dt
        if elapsed >= .25 then
            elapsed = 0
            if ns.Locked() ~= p.locked then self:RefreshSharedLinks() end
        end
    end)
    p:SetScript("OnHide",function()
        p.cursor, p.draft = nil, nil
        p.thread, p.destination, p.sources, p.index = nil, nil, nil, nil
        p.search:SetText("")
        p.scope:SetText("")
        close()
        for _, row in ipairs(p.rows) do
            row.pressed, row.copy.pressed, row.insert.pressed = nil, nil, nil
            drawRow(self,p,row,nil)
        end
    end)
end
