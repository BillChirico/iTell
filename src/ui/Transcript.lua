local _, ns = ...
local UI = ns.UI

-- A row can be rebound to another message before a menu selection arrives.
local function present(ui, thread, line)
    if ui.store.active ~= thread or not ui.chat:IsVisible() or not ui:Reveal(thread) then return false end
    for _, item in ipairs(thread.lines) do
        if item == line then return true end
    end
    return false
end

function ns.Quote(text)
    local plain = ns.PlainText(text)
    if #plain > 100 then
        local last = 100
        while plain:byte(last + 1) >= 128 and plain:byte(last + 1) < 192 do last = last - 1 end
        plain = plain:sub(1, last) .. "…"
    end
    return "“" .. plain .. "” "
end

local function selectedLines(ui)
    local bar, t = ui.lineTools, ui.store.active
    local result = {}
    if not t or t ~= bar.thread or not ui:Reveal(t) then return result end
    for _, line in ipairs(t.lines) do
        if bar.selected[line] then result[#result+1] = line end
    end
    return result
end

function UI:UpdateSelection()
    local bar = self.lineTools
    local lines = selectedLines(self)
    bar.selected = {}
    for _, line in ipairs(lines) do bar.selected[line] = true end
    bar.count:SetText(ns.L("%d selected"):format(#lines))
    bar.copyMany:SetEnabled(#lines > 0)
    bar.deleteMany:SetEnabled(#lines > 0)
    bar.deleteMany.caption:SetText(ns.L(bar.confirmMany and "Confirm" or "Delete"))
end

local function selectLine(ui, line)
    local bar = ui.lineTools
    if bar.mode ~= "select" then ui:LineTool("select",nil,nil,true) end
    bar.selected[line] = not bar.selected[line] or nil
    bar.confirmMany = false
    ui:ReflowMessages()
end

function UI:LineMenu(row)
    local thread, line = self.store.active, row.line
    if not thread or not line or not present(self, thread, line) or not MenuUtil then return end
    MenuUtil.CreateContextMenu(row, function(_, root)
        local function option(label,action)
            root:CreateButton(ns.L(label),function()
                if present(self,thread,line) then action() end
            end)
        end
        option("Reply to message",function()
            thread.replyLine = line
            self:UpdateComposer()
            self:ReflowMessages()
            self.input:SetFocus()
        end)
        option(line.star and "Remove star" or "Star message",function()
            self.store:Bookmark(thread,line)
            self:ReflowMessages()
        end)
        if not line.out then
            option("Mark unread from here",function()
                self.store:MarkUnread(thread,line)
                self.peek = thread
                self:ReflowMessages()
                self:UpdateTabs()
            end)
        end
        option("Select messages",function() selectLine(self,line) end)
        root:CreateButton(ns.L("Copy message"), function()
            if present(self, thread, line) then
                self:LineTool("copy", line)
                self.lineTools.copy:SetFocus()
                self.lineTools.copy:HighlightText()
            end
        end)
        option("Quote message", function()
            if self:InsertDraft(ns.Quote(line.text)) and line.private then
                thread.draftPrivate = true
                self:UpdateComposer()
            end
        end)
        root:CreateButton(ns.L("Delete message"), function()
            if present(self, thread, line) then self:LineTool("delete", line) end
        end)
    end)
end

function UI:BindMessage(row)
    row:EnableMouse(true)
    row:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then self:LineMenu(row) end
        if button == "LeftButton" and self.lineTools.mode == "select" and row.line then
            selectLine(self,row.line)
        end
    end)
    row:SetScript("OnEnter", function()
        if self.opts.clock ~= "off" and self.opts.timeMode == "hover" then row.stamp:Show() end
    end)
    row:SetScript("OnLeave", function()
        if self.opts.timeMode == "hover" then row.stamp:Hide() end
    end)
    if not row.SetHyperlinksEnabled then return end
    row:SetHyperlinksEnabled(true)
    row:SetScript("OnHyperlinkClick", function(_, link, text, button)
        if self.lineTools.mode == "select" then return end
        if ns.Locked() or (issecretvalue and (issecretvalue(link) or issecretvalue(text))) then return end
        if button ~= "RightButton" and SetItemRef then SetItemRef(link, text, button) end
    end)
    if row.HasScript and not (row:HasScript("OnHyperlinkEnter") and row:HasScript("OnHyperlinkLeave")) then return end
    row:SetScript("OnHyperlinkEnter", function(_, link)
        if not self.opts.linkTips or not GameTooltip or not GameTooltip.SetHyperlink or ns.Locked() then return end
        if (issecretvalue and issecretvalue(link)) or type(link) ~= "string" or not link:match("^item:%d+") then return end
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
        if not pcall(GameTooltip.SetHyperlink, GameTooltip, link) then GameTooltip:Hide() end
    end)
    local function hide()
        if GameTooltip and GameTooltip:IsOwned(row) then GameTooltip:Hide() end
    end
    row:SetScript("OnHyperlinkLeave", hide)
    row:SetScript("OnHide", hide)
end

function UI:FindMessage()
    local thread = self.store.active
    if not thread or not self:Reveal(thread) then return end
    if self.lineTools.mode == "find" then
        self:LineTool(nil)
    else
        self:LineTool("find")
        self.lineTools.query:SetFocus()
        self.lineTools.query:HighlightText()
    end
end

-- Keep the selected message, not the result number, across new whispers and evictions.
function UI:RefreshHits(thread, match)
    local bar = self.lineTools
    local query = bar.mode == "find" and bar.query:GetText() or ""
    local hits = query ~= "" and self.store:MatchingLines(thread, query) or {}
    local selected = match and thread.lines[match] or bar.hit
    local n = #hits
    local index = n
    for i, pos in ipairs(hits) do
        if thread.lines[pos] == selected then index = i break end
    end
    bar.hit = thread.lines[hits[index]]
    bar.hits, bar.index = hits, index
    bar.counter:SetText(query == "" and "" or (index .. " / " .. n))
    bar.prev:SetEnabled(n > 1)
    bar.next:SetEnabled(n > 1)
end

function UI:LineTool(mode, line, query, defer)
    local bar = self.lineTools
    bar.mode, bar.thread, bar.line = mode, mode and self.store.active, line
    bar:Hide()
    bar.copy:SetText(mode == "copy" and (line and ns.PlainText(line.text) or query) or "")
    bar.copy:SetShown(mode == "copy")
    bar.copyHint:SetShown(mode == "copy")
    bar.confirm:SetShown(mode == "delete")
    bar.warning:SetShown(mode == "delete")
    bar.query:SetShown(mode == "find")
    bar.counter:SetShown(mode == "find")
    bar.prev:SetShown(mode == "find")
    bar.next:SetShown(mode == "find")
    bar.hit = nil
    bar.selected, bar.confirmMany = {}, false
    bar.count:SetShown(mode=="select")
    bar.copyMany:SetShown(mode=="select")
    bar.deleteMany:SetShown(mode=="select")
    bar.query:SetText(mode=="find" and query or "")
    bar:SetShown(mode ~= nil)
    self:FitTranscript()
    if not defer then self:ReflowMessages() end
end

function UI:BuildTranscriptTools()
    local bar = self:Frame(self.chat, 16, 79, 400, 34)
    self.lineTools = bar
    bar:Hide()
    local function close() self:LineTool(nil) end
    local function selectHit(delta)
        local n = #bar.hits
        if n == 0 then return end
        local pos = bar.hits[(bar.index - 1 + delta) % n + 1]
        self:RenderMessages(true, pos)
    end
    bar.query = self:Edit(bar, 0, 0, 230, 32, "Find in conversation", 100)
    bar.query.changed = function()
        if bar:IsVisible() and bar.mode == "find" then
            bar.hit = nil
            self:RefreshHits(self.store.active)
            self:RenderMessages(true, bar.hits[bar.index])
        end
    end
    bar.query:SetScript("OnEscapePressed", close)
    bar.query:SetScript("OnEnterPressed", function()
        selectHit(IsShiftKeyDown and IsShiftKeyDown() and -1 or 1)
    end)
    bar.counter = self:Text(bar, 230, 0, 67, 32, "", 12, "soft", "CENTER")
    bar.prev = self:Button(bar, 298, 1, 30, 30, "", function() selectHit(-1) end, "Previous match", "Left")
    bar.next = self:Button(bar, 332, 1, 30, 30, "", function() selectHit(1) end, "Next match", "Right")
    bar.copy = self:Edit(bar, 0, 0, 262, 32, "", 65535)
    bar.copy:SetScript("OnEscapePressed", close)
    bar.copy:SetScript("OnEnterPressed", close)
    bar.copyHint = self:Text(bar, 268, 0, 95, 32, "Ctrl+C to copy", 12, "soft", "CENTER")
    bar.warning = self:Text(bar, 4, 0, 248, 32, "Delete this local message?", 13)
    bar.confirm = self:Button(bar, 266, 1, 96, 30, "Delete", function()
        if bar.mode == "delete" and present(self, bar.thread, bar.line) then
            self.store:DeleteLine(bar.thread, bar.line)
            self:UpdateTabs()
        end
        close()
    end)
    self:Style(bar.confirm, "panel", "red")
    bar.count = self:Text(bar,4,0,138,32,"",13,"ink")
    bar.copyMany = self:Button(bar,158,1,96,30,"Copy",function()
        local texts = {}
        for _, line in ipairs(selectedLines(self)) do texts[#texts+1] = ns.PlainText(line.text) end
        if #texts == 0 then return end
        self:LineTool("copy",nil,table.concat(texts,"  •  "))
        bar.copy:SetFocus()
        bar.copy:HighlightText()
    end)
    bar.deleteMany = self:Button(bar,266,1,96,30,"Delete",function()
        if bar.confirmMany then
            for _, line in ipairs(selectedLines(self)) do self.store:DeleteLine(bar.thread,line) end
            self:UpdateTabs()
            close()
        else
            bar.confirmMany = true
            self:UpdateSelection()
        end
    end)
    self:Style(bar.deleteMany,"panel","red")
    bar.selected = {}
    bar.close = self:Button(bar, 366, 1, 32, 30, "", close, "Close", "Close")
end
