local _, ns = ...
local UI = ns.UI

-- Preserve a search within this login, including its page. Switching to streamer
-- mode clears it, so an old query cannot reveal names or message contents.
function UI:ShowHistory()
    self:Panel(self.history)
    self.filterPanel:Hide()
    self:Results()
    self.search:SetFocus()
end

function UI:FilteredHistory(filters)
    self.historyFilters,self.historyPage=filters,0
    self.search:SetText("")
    self:ShowHistory()
end

function UI:JumpDate()
    self:EditValue("Jump to date • YYYY-MM-DD",self.historyFilters.on or date("%Y-%m-%d"),function(value)
        local y,m,d=value:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
        if not y or tonumber(y)<2000 or tonumber(y)>2099 or tonumber(m)<1 or tonumber(m)>12
            or tonumber(d)<1 or tonumber(d)>31
            or date("%Y-%m-%d",time({year=tonumber(y),month=tonumber(m),day=tonumber(d),hour=12}))~=value then
            return ns.L("Use a valid YYYY-MM-DD date.")
        end
        self.filterPanel:Hide()
        self.historyFilters.messages=true
        self.search:SetText("on:"..value.." "..self.search:GetText():gsub("^on:%d%d%d%d%-%d%d%-%d%d%s*",""))
        self:Results(0)
    end)
end

function UI:ResetHistorySearch()
    self.historyFilters, self.historyPage = {}, 0
    self.filterPanel:Hide()
    if self.search:GetText() == "" then self:Results(0) else self.search:SetText("") end
end

local function messageOrder(a, b)
    if a.line.at ~= b.line.at then return a.line.at > b.line.at end
    if a.line.serial ~= b.line.serial then return a.line.serial > b.line.serial end
    if a.thread == b.thread then return a.index > b.index end
    return a.thread.key < b.thread.key
end

local function queryResults(ui)
    local filters, text = ui.historyFilters, ui.search:GetText()
    local day, rest = text:match("^on:(%d%d%d%d%-%d%d%-%d%d)%s*(.*)$")
    filters.on = day
    local query = rest or text
    local list, _, matches, hits = ui.store:Find(query, filters)
    local results = {}
    for _, t in ipairs(list) do
        if filters.messages then
            for _, i in ipairs(hits[t.key]) do
                results[#results+1] = {thread=t, line=t.lines[i], index=i}
            end
        else
            local i = matches[t.key]
            local count = hits[t.key] and #hits[t.key] or 0
            results[#results+1] = {thread=t, line=t.lines[i or #t.lines], index=i, count=count}
        end
    end
    if filters.messages then table.sort(results, messageOrder) end
    return query, results
end

local function resetRow(row)
    row.thread, row.line, row.match, row.query = nil, nil, nil, nil
    row.name:SetText("")
    row.preview:SetText("")
    row.when:SetText("")
    row.count:SetText("")
    row.open:Hide()
    row.forget:Hide()
end

local function drawRow(ui, row, result, query)
    if not result then resetRow(row) return end
    local t, line = result.thread, result.line
    local messages = ui.historyFilters.messages
    ui:Style(row.open,"panel","text")
    local text = ui.store:HistoryPreview(t, line)
    if ui.historyFilters.drafts and not messages then text=ns.L("Draft") end
    local detail = text and ns.PlainText(text) or ns.L(t.tab and "Open tab" or "Closed tab")
    if text and line and line.author and not ui.historyFilters.drafts then
        detail = (line.out and ns.L("You") or line.author) .. ": " .. detail
    end
    row.thread, row.line, row.match = t, line, result.index
    row.query = result.count ~= 0 and query or nil
    row.open:Show()
    row.forget:Show()
    row.name:SetText((line and line.star and "★ " or "") .. ui:Label(t) .. (t.unread > 0 and "   (" .. t.unread .. ")" or ""))
    row.when:SetText(line and date("%b %d", line.at) or "")
    if messages then
        row.count:SetText(ns.L(line.out and "Sent" or "Received"))
    else
        local format = ns.L(result.count == 1 and "%d match" or "%d matches")
        row.count:SetText(result.count > 0 and format:format(result.count) or "")
    end
    row.preview:SetText(detail)
    local unignore=not messages and ui.historyFilters.ignored
    local discard=not messages and ui.historyFilters.drafts
    local clear = t.room and not messages and not discard
    row.forget.caption:SetText(ns.L(unignore and "Unignore" or discard and "Discard" or clear and "Clear" or "Delete"))
    row.forget.hint = ns.L(unignore and "Allow whispers in iTell" or discard and "Discard only this unfinished reply"
        or messages and "Delete just this message" or clear and "Clear local group history"
        or "Delete this conversation, including its draft and history")
    ui:Style(row.forget, "panel", unignore and "ink" or "red")
end

function UI:Results(page)
    self.confirm,self.searchTicket,self.history.selectedRow = nil,nil,nil
    if not self.history:IsVisible() then return end
    local start=debugprofilestop and debugprofilestop()
    local query, list = queryResults(self)
    self.searchRuns=(self.searchRuns or 0)+1
    if start then self.searchMs=debugprofilestop()-start end
    local last = math.max(0, math.ceil(#list/5)-1)
    self.historyPage = math.max(0, math.min(last, page or self.historyPage or 0))
    local filtering = self.filterPanel:IsShown()
    local filters = self.historyFilters
    local count = 0
    for key in pairs(filters) do if key ~= "messages" then count = count+1 end end
    local title = ns.L("Filters") .. (count > 0 and " ("..count..")" or "")
    self.filterButton.caption:SetText(filtering and ns.L("Done") or title)
    self:Style(self.filterButton, filtering and "accent" or "panel", filtering and "white" or "text")
    self.resultMode.caption:SetText(ns.L(filters.messages and "Messages" or "Threads"))
    self:Style(self.resultMode, filters.messages and "active" or "panel", filters.messages and "ink" or "text")
    for _, b in pairs(self.filterButtons) do
        local selected = filters[b.key] == b.value
        self:Style(b, selected and "accent" or "panel", selected and "white" or "text")
    end
    self.prevResults:SetShown(not filtering and self.historyPage > 0)
    self.nextResults:SetShown(not filtering and self.historyPage < last)
    local format = ns.L(#list == 1 and "%d result   •   Page %d of %d" or "%d results   •   Page %d of %d")
    self.summary:SetText(#list == 0 and ns.L("No results found") or format:format(#list, self.historyPage+1, last+1))
    for i, row in ipairs(self.rows) do
        drawRow(self, row, not filtering and list[self.historyPage*5+i], query)
    end
end

local function buildFilters(ui, p)
    local f = ui:Frame(p, 16, 48, 488, 254)
    ui.filterPanel, ui.filterButtons = f, {}
    f:Hide()
    local function button(x, y, w, name, key, value)
        local b = ui:Button(f, x, y, w, 31, name, function()
            local filters = ui.historyFilters
            if filters[key] == value then filters[key] = nil else filters[key] = value end
            ui:Results(0)
        end)
        b.key, b.value = key, value
        ui.filterButtons[value == true and key or value] = b
    end
    ui:Text(f, 4, 0, 119, 31, "Source", 13, "soft")
    button(124, 0, 179, "Character", "source", "wow")
    button(309, 0, 179, "Battle.net", "source", "bn")
    ui:Text(f, 4, 39, 119, 31, "Direction", 13, "soft")
    button(124, 39, 179, "Incoming", "direction", "in")
    button(309, 39, 179, "Outgoing", "direction", "out")
    ui:Text(f, 4, 78, 119, 31, "Last", 13, "soft")
    for i, days in ipairs({1,7,30,90}) do
        button(124+(i-1)*92, 78, 86, days == 1 and "24 hours" or days .. " days", "days", days)
    end
    for i, flag in ipairs({{"Unread","unread"}, {"Closed","closed"}, {"Muted","muted"},
            {"Favorites","favorite"}, {"Requests","requests"}, {"Item links","items"}}) do
        button((i-1)%3*165, 122+math.floor((i-1)/3)*39, 158, flag[1], flag[2], true)
    end
    button(0,207,110,"Saved","star",true)
    button(115,207,105,"Drafts","drafts",true)
    ui:Button(f,225,207,140,31,"Jump to date",function() ui:JumpDate() end)
    ui:Button(f, 371, 207, 117, 32, "Clear filters", function()
        ui.historyFilters = {messages=ui.historyFilters.messages}
        ui.search:SetText((ui.search:GetText():gsub("^on:%d%d%d%d%-%d%d%-%d%d%s*", "")))
        ui:Results(0)
    end)
end

local function openRow(ui, row, button)
    local t = row.thread
    if not t or ui.store.threads[t.key] ~= t then return end
    if button == "RightButton" then
        MenuUtil.CreateContextMenu(row.open, function(_, root)
            root:CreateTitle(ui:Label(t))
            ui:ThreadOptions(t, root)
        end)
    else
        ui:ShowThread(t, false, row.match, row.match and row.query)
    end
end

-- Rebinding a row, changing filters or receiving a new message cancels any
-- outstanding confirmation. An old click cannot delete a different result.
local function forget(ui, row)
    local t = row.thread
    local line = ui.historyFilters.messages and row.line
    if not t or ui.store.threads[t.key] ~= t then return end
    if not line and ui.historyFilters.ignored then
        t.ignored=nil
        ui:Results()
    elseif ui.confirm == (line or t) then
        if line then
            ui.store:DeleteLine(t, line)
        elseif ui.historyFilters.drafts then
            ui.store.drafts[t.key],t.draftPrivate,t.replyLine,t.split=nil,nil,nil,nil
            if ui.store.active==t then
                ui.input:SetText("")
                ui:UpdateComposer()
            end
        elseif t.room then
            ui.store:Clear(t)
        else
            ui.store:Delete(t)
        end
        ui:Results()
        ui:UpdateTabs()
    else
        ui:Results()
        if row.thread ~= t or line and row.line ~= line then return end
        ui.confirm = line or t
        local warning
        if line and t.room and t.room.battle then warning="Delete for all your characters? Undo for 30 seconds."
        elseif line then warning="Delete this message? Undo for 30 seconds."
        elseif ui.historyFilters.drafts then warning="Discard this unsent reply and all remaining parts?"
        elseif t.room and t.room.battle then warning="Clear history for all your characters and stay in this group?"
        elseif t.room then warning="Clear local history and stay in this group?"
        elseif ui.store:HasDraft(t) then warning="Delete this chat, its draft, history and contact settings?"
        else warning="Delete this conversation, history and contact settings?" end
        row.preview:SetText(ns.L(warning))
        row.forget.caption:SetText(ns.L("Confirm"))
        ui:Style(row.forget, "red", "base")
    end
end

function UI:BuildHistory()
    local p = self.history
    self.historyFilters = {}
    self.search = self:Edit(p, 16, 6, 250, 34, "Search names and messages", 100)
    self.search.changed = function()
        self.confirm,self.searchTicket=nil,nil
        if not self.history:IsVisible() then return end
        if not (C_Timer and C_Timer.After) or self.search:GetText()=="" then self:Results(0) return end
        -- Disable stale results during a typing burst, especially Delete.
        for _,row in ipairs(self.rows) do resetRow(row) end
        self.summary:SetText(ns.L("Searching…"))
        local ticket={}
        self.searchTicket=ticket
        self.historyPage=0
        C_Timer.After(.12,function() if self.searchTicket==ticket then self:Results(0) end end)
    end
    self:Button(p, 269, 6, 29, 34, "", function() self:ResetHistorySearch() end, "Reset search and filters", "Close")
    self.resultMode = self:Button(p, 303, 6, 96, 34, "Threads", function()
        self.historyFilters.messages = not self.historyFilters.messages or nil
        self:Results(0)
    end, "Switch between conversations and individual messages")
    self.filterButton = self:Button(p, 405, 6, 99, 34, "Filters", function()
        self.filterPanel:SetShown(not self.filterPanel:IsShown())
        self:Results()
    end)
    buildFilters(self, p)
    self.rows = {}
    for i = 1, 5 do
        local row = {}
        self.rows[i] = row
        local y = 50+(i-1)*51
        row.open = self:Button(p, 16, y, 406, 46, "", function(_, button)
            openRow(self, row, button)
        end, "Right-click for conversation options")
        row.open:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row.name = self:Text(row.open, 12, 4, 205, 19, "", 13)
        self:Font(row.name,13,nil,"contact")
        row.count = self:Text(row.open, 218, 4, 102, 19, "", 11, "ink", "RIGHT")
        row.when = self:Text(row.open, 323, 4, 70, 19, "", 11, "soft", "RIGHT")
        row.preview = self:Text(row.open, 12, 23, 381, 18, "", 12, "soft")
        row.forget = self:Button(p, 429, y, 75, 46, "Delete", function() forget(self, row) end)
    end
    self.summary = self:Text(p, 74, 307, 372, 31, "", 12, "soft", "CENTER")
    local function turn(delta) self:Results(self.historyPage + delta) end
    self.prevResults = self:Button(p, 16, 307, 35, 31, "", function() turn(-1) end, "Previous page", "Left")
    self.nextResults = self:Button(p, 469, 307, 35, 31, "", function() turn(1) end, "Next page", "Right")
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, d) if not self.filterPanel:IsShown() then turn(-d) end end)
    p:SetScript("OnHide", function()
        self.confirm,self.searchTicket = nil,nil
        for _, row in ipairs(self.rows) do resetRow(row) end
    end)
end

function UI:UndoDelete()
    local t=self.store:Undelete()
    if not t then return end
    if self.history:IsVisible() then self:Results() end
    if self.notifications:IsVisible() then self:RefreshNotifications() end
    if self.chat:IsVisible() and self.store.active==t then self:ReflowMessages() end
    self:UpdateTabs()
end
