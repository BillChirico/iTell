local addon, ns = ...
local UI = ns.UI

-- A row can be rebound to another message before a menu selection arrives.
local function present(ui, thread, line)
    if ui.store.active ~= thread or not ui.chat:IsVisible() or not ui:Reveal(thread) then return false end
    for _, item in ipairs(thread.lines) do
        if item == line then return true end
    end
    return false
end

local function excerpt(text, limit)
    local plain = ns.PlainText(text)
    if #plain > limit then
        local last = limit
        while plain:byte(last + 1) >= 128 and plain:byte(last + 1) < 192 do last = last - 1 end
        plain = plain:sub(1, last) .. "…"
    end
    return plain
end

function ns.Quote(text)
    return "“" .. excerpt(text, 100) .. "” "
end

-- Strip surrounding punctuation without cutting into balanced URL components.
local balanced = { [")"]="%b()$", ["]"]="%b[]$", ["}"]="%b{}$" }
local function webAddress(word)
    if not word:find(".", 1, true) and not word:find("://", 1, true) then return end
    word = word:gsub("^[%(%[%{']+", "")
    while true do
        word = word:gsub("[.,;:!?']+$", "")
        local pair = balanced[word:sub(-1)]
        if not pair or word:match(pair) then break end
        word = word:sub(1, -2)
    end
    if word:lower():match("^https?://[%w%[]") then return word end
    local host = word:match("^([^:/?#]+)")
    if host and host:match("^%w[%w.-]*%.%a%a+$") and not host:find("..", 1, true) then return word end
end

-- Walk complete chat escapes so item labels, icons and hidden data stay together.
local terminators = {T="|t", A="|a", K="|k"}
local function chatEscape(text, pipe)
    local start = text:match("^|c%x%x%x%x%x%x%x%x()", pipe) or text:match("^|cn[%w_]+:()", pipe) or pipe
    if text:sub(start, start+1) == "|H" then
        local _, last = text:find("^|H[%w_]+:[^|]+|h.-|h", start)
        if not last or text:sub(start+2, last):find("|H", 1, true) then return end
        if start > pipe and text:sub(last+1, last+2) == "|r" then
            start, last = pipe, last+2
        end
        return last, text:sub(start, last)
    end
    if start > pipe then return start-1 end
    local terminator = terminators[text:sub(pipe+1, pipe+1)]
    if terminator then
        local _, last = text:find(terminator, pipe+2, true)
        return last
    end
    return pipe+1
end

local function messageLinks(text)
    -- Only iTell can supply an index for the current message.
    if text:find("|Hitellurl:", 1, true) then return {} end
    local links, parts, pos, from = {}, {}, 1, 1
    while pos <= #text do
        local pipe = text:find("|", pos, true)
        local plain = text:sub(pos, pipe and pipe-1 or -1)
        for offset, word in plain:gmatch('()([^%s%c<>"]+)') do
            local url = webAddress(word)
            if url then
                links[#links+1] = url
                local first, last = text:find(url, pos+offset-1, true)
                parts[#parts+1] = text:sub(from, first-1) .. "|Hitellurl:" .. #links .. "|h" .. url .. "|h"
                from = last+1
            end
        end
        if not pipe then break end
        local last, link = chatEscape(text, pipe)
        if not last then break end
        if link then links[#links+1] = link end
        pos = last+1
    end
    if #parts > 0 then
        parts[#parts+1] = text:sub(from)
        return links, table.concat(parts)
    end
    return links
end

-- Cache display-only markup on immutable lines. History and quotes use the original.
function ns.TranscriptText(line)
    if not line.links and (line.text:find("[.|]") or line.text:find("://", 1, true)) then
        line.links, line.linkText = messageLinks(line.text)
    end
    return line.linkText or line.text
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

local function copyLinks(ui, root, thread, line)
    local links = line.links
    if not links or #links == 0 or ns.Locked() then return end
    local function copy(link)
        if not ns.Locked() and present(ui, thread, line) then ui:LineTool("copy", line, link) end
    end
    if #links == 1 then
        root:CreateButton(ns.L("Copy link"), function() copy(links[1]) end)
        return
    end
    local list = root:CreateButton(ns.L("Copy link"))
    local preview = ui.store:HistoryPreview(thread, line)
    if list.SetScrollMode then list:SetScrollMode(360) end
    for i, link in ipairs(links) do
        local label = preview and i .. ". " .. excerpt(link, 48) or ns.L("Link %d"):format(i)
        list:CreateButton(label, function() copy(link) end)
    end
end

function ns.ReactionTexture(index)
    return "Interface\\AddOns\\" .. addon .. "\\media\\textures\\Reaction" .. ns.reactions[index] .. ".tga"
end

-- Reserve space in the layout, but only build and sort names for visible rows.
function UI:GroupReactionHeight(line)
    if line.votes and self.opts.reactions and not self.opts.streamer and not ns.Locked() then
        for _, vote in pairs(line.votes) do
            if ns.reactions[vote.value] then return 25 end
        end
    end
    return 0
end

local function groupBadge(ui, row)
    local b = ui:Frame(row, 0, 0, 38, 22, "Button")
    b.edge = ui:Round(b, 0, 0, 38, 22, 10, "edge")
    b.fill = ui:Round(b, 1, 1, 36, 20, 9, "panel", "BORDER")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(16, 16)
    b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -3)
    b.count = ui:Text(b, 19, 0, 18, 22, "", 12, "text", "CENTER", true)
    local function visible()
        return b.thread and b:IsVisible() and row.line and ui.store.threads[b.thread.key] == b.thread
            and not ui.opts.streamer and ui.opts.reactions and not ns.Locked()
    end
    b:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then b.pressed, b.choice = row.line, b.index end
    end)
    b:SetScript("OnClick", function()
        local changed = b.pressed and (b.pressed ~= row.line or b.choice ~= b.index)
        b.pressed = nil
        if changed or row:GetParent() == ui.content and ui.lineTools.mode == "select" then return end
        if visible() then ns.React(b.thread, row.line, b.index) end
    end)
    b:SetScript("OnMouseUp", row:GetScript("OnMouseUp"))
    b:SetScript("OnEnter", function()
        if not GameTooltip or not visible() then return end
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetText(b.hint, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    local function hide()
        if GameTooltip and GameTooltip:IsOwned(b) then GameTooltip:Hide() end
    end
    b:SetScript("OnLeave", hide)
    b:SetScript("OnHide", hide)
    return b
end

function ns.ClearGroupReactions(row, used)
    if not row.votes then return end
    for i = (used or 0)+1, #row.votes do
        local b = row.votes[i]
        b:Hide()
        b.hint, b.thread, b.pressed = nil, nil, nil
    end
end

function UI:DrawGroupReactions(row, thread, height, right)
    local used = 0
    if thread and self:GroupReactionHeight(row.line) > 0 then
        local me, buckets = ns.groupChats:Me(thread.room.battle), {}
        for key, vote in pairs(row.line.votes) do
            if ns.reactions[vote.value] then
                local names = buckets[vote.value] or {}
                buckets[vote.value] = names
                local mine = me and me.key == key
                names.mine = names.mine or mine
                names[#names+1] = mine and ns.L("You") or vote.name
            end
        end
        row.votes = row.votes or {}
        for index, reaction in ipairs(ns.reactions) do
            local names = buckets[index]
            if names then
                used = used + 1
                local b = row.votes[used] or groupBadge(self, row)
                row.votes[used] = b
                table.sort(names)
                local hint = ns.L(reaction) .. "\n" .. table.concat(names, "\n")
                if b.hint ~= hint or b.thread ~= thread then b:Hide() end
                b.hint, b.index, b.thread = hint, index, thread
                b.icon:SetTexture(ns.ReactionTexture(index))
                b.count:SetText(#names)
                self:Color(b.edge, names.mine and "accent" or "edge")
                self:Color(b.fill, names.mine and "active" or "panel")
                self:Color(b.count, names.mine and "ink" or "text")
                b:Show()
            end
        end
    end
    if used == 0 then return ns.ClearGroupReactions(row) end
    -- Eight badges fit the narrowest pop-out at 34 units each with two-unit gaps.
    local step = math.min(40, math.floor((row:GetParent():GetWidth()+2)/used))
    local width = step - 2
    for i = 1, used do
        local b = row.votes[i]
        if b:GetWidth() ~= width then
            b:SetWidth(width)
            b.edge:Fit(width, 22)
            b.fill:Fit(width-2, 20)
            b.count:SetWidth(width-20)
        end
        local x = right and row:GetWidth()-(used-i+1)*step+2 or (i-1)*step
        b:SetPoint("TOPLEFT", row, "TOPLEFT", x, -height-2)
    end
    ns.ClearGroupReactions(row, used)
end

local function reactionChoices(ui, list, thread, line)
    local grid = list.SetGridMode and list.SetTooltip and MenuConstants and MenuConstants.VerticalGridDirection
    if grid then
        list:SetGridMode(grid, #ns.reactions)
        if list.SetMaximumWidth then list:SetMaximumWidth(16 + 38 * #ns.reactions) end
    end
    local current = line.sync and line.sync.choice or line.pendingReaction or line.mine
    if thread.room and line.votes then
        local me = ns.groupChats:Me(thread.room.battle)
        local vote = me and line.votes[me.key]
        current = vote and vote.value
    end
    for index, name in ipairs(ns.reactions) do
        local label = ns.L(name)
        local icon = "|T" .. ns.ReactionTexture(index) .. ":18:18|t"
        if current == index then
            label = ns.L("Remove %s"):format(label)
            icon = icon .. "|TInterface\\Buttons\\UI-CheckBox-Check:14:14|t"
        end
        local button = list:CreateButton(grid and icon or icon .. " " .. label, function()
            if present(ui, thread, line) then ns.React(thread, line, index) end
        end)
        if grid then button:SetTooltip(function(tooltip) tooltip:SetText(label, 1, 1, 1) end) end
    end
end

-- The menu and double-click action must apply the same privacy and draft rules.
local function messageAction(ui, row, thread, line, action)
    if not present(ui, thread, line) then return end
    if action == "reply" then
        thread.replyLine = line
        ui:UpdateComposer()
        ui:ReflowMessages()
        ui:UpdateTabs()
        ui.input:SetFocus()
    elseif action == "react" and MenuUtil and ns.PrepareReaction(thread, line) then
        MenuUtil.CreateContextMenu(row, function(_, root)
            reactionChoices(ui, root, thread, line)
        end)
    elseif action == "star" then
        ui.store:Bookmark(thread,line)
        ui:ReflowMessages()
    elseif action == "unread" and not line.out then
        ui.store:MarkUnread(thread,line)
        ui.peek = thread
        ui:ReflowMessages()
        ui:UpdateTabs()
    elseif action == "select" then
        selectLine(ui,line)
    elseif action == "copy" or action == "delete" then
        ui:LineTool(action,line)
    elseif action == "quote" then
        if ui:InsertDraft(ns.Quote(line.text)) and line.private then
            thread.draftPrivate = true
            ui:UpdateComposer()
        end
    elseif action == "save" and line.out and not line.private and not ui.opts.streamer
        and not ui.store:IsPrivate(thread) and not ns.Locked() then
        ui:SaveReply(thread,line)
    end
end

function UI:LineMenu(row)
    local thread, line = self.store.active, row.line
    if not thread or not line or not present(self, thread, line) or not MenuUtil then return end
    MenuUtil.CreateContextMenu(row, function(_, root)
        local function option(label, action)
            root:CreateButton(ns.L(label), function() messageAction(self, row, thread, line, action) end)
        end
        if ns.PrepareReaction(thread, line) then
            reactionChoices(self, root:CreateButton(ns.L("React")), thread, line)
        end
        option("Reply to message","reply")
        option(line.star and "Remove star" or "Star message","star")
        if not line.out then option("Mark unread from here","unread") end
        option("Select messages","select")
        option("Copy message","copy")
        copyLinks(self, root, thread, line)
        option("Quote message","quote")
        if line.out and not line.private and not self.opts.streamer and not self.store:IsPrivate(thread)
            and not ns.Locked() then
            option("Save as quick reply","save")
        end
        option("Delete message","delete")
    end)
end

-- Pop-outs resolve their own visible recipient. Bring the original line into
-- the main conversation only after checking that it still belongs to them.
local function source(ui, row, resolve, action)
    local line = row.line
    if not line or not row:IsVisible() or ns.Locked() then return end
    if not resolve then
        local t = ui.store.active
        if t and present(ui, t, line) then return t, line end
        return
    end
    local t = resolve(row)
    if not t or ui.store.threads[t.key] ~= t or not ui:Reveal(t) then return end
    if action == "react" and not ns.PrepareReaction(t, line) then return end
    for i, item in ipairs(t.lines) do
        if item == line then
            ui:ShowThread(t,false,i,nil,"peek")
            return t, line
        end
    end
end

function UI:BindDoubleClick(row, resolve)
    -- Let the client handle double-click timing. Require both clicks to be
    -- on the same line even if a scroll recycles this button in between.
    row:SetScript("OnClick", function(_, button)
        row.clickLine = button == "LeftButton" and not row.onLink and row.line or nil
    end)
    row:SetScript("OnDoubleClick", function(_, button)
        local line, action = row.clickLine, self.opts.doubleClick
        row.clickLine = nil
        if button ~= "LeftButton" or not line or line ~= row.line or row.onLink or not action
            or action == "off" or (not resolve and self.lineTools.mode == "select")
            or action == "unread" and line.out then return end
        local t = source(self, row, resolve, action)
        if t then messageAction(self, row, t, line, action) end
    end)
end

function UI:BindMessage(row)
    row:EnableMouse(true)
    self:BindDoubleClick(row)
    self:BindMessageLinks(row)
    row:SetScript("OnMouseDown", function()
        row.selecting = self.lineTools.mode == "select"
    end)
    row:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then self:LineMenu(row) end
        if button == "LeftButton" and row.selecting ~= false and self.lineTools.mode == "select" and row.line then
            selectLine(self,row.line)
        end
        row.selecting = nil
    end)
    row:SetScript("OnEnter", function()
        if self.opts.clock ~= "off" and self.opts.timeMode == "hover" then row.stamp:Show() end
    end)
    row:SetScript("OnLeave", function()
        if self.opts.timeMode == "hover" then row.stamp:Hide() end
    end)
end

function UI:BindMessageLinks(row, resolve)
    local function hide()
        row.onLink = nil
        if GameTooltip and GameTooltip:IsOwned(row) then GameTooltip:Hide() end
    end
    row:SetScript("OnHide", function()
        row.clickLine = nil
        hide()
    end)
    if not row.SetHyperlinksEnabled then return end
    row:SetHyperlinksEnabled(true)
    row:SetScript("OnHyperlinkClick", function(_, link, text, button)
        row.clickLine = nil
        if not resolve and self.lineTools.mode == "select" then return end
        if ns.Locked() or (issecretvalue and (issecretvalue(link) or issecretvalue(text))) then return end
        if type(link) == "string" and link:match("^itellurl:") then
            local line = row.line
            local index = tonumber(link:match("^itellurl:(%d+)$"))
            local url = line and line.linkText and line.links[index]
            if button == "LeftButton" and url and not url:find("|", 1, true)
                and source(self, row, resolve) then
                self:LineTool("copy", line, url)
            end
            return
        end
        if button ~= "RightButton" and SetItemRef then SetItemRef(link, text, button) end
    end)
    if row.HasScript and not (row:HasScript("OnHyperlinkEnter") and row:HasScript("OnHyperlinkLeave")) then return end
    row:SetScript("OnHyperlinkEnter", function(_, link)
        row.onLink = true
        row.clickLine = nil
        if not GameTooltip or ns.Locked() or type(ns.Public(link)) ~= "string" then return end
        if link:match("^itellurl:") and row.line and row.line.linkText and (resolve or self.lineTools.mode ~= "select") then
            GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
            GameTooltip:SetText(ns.L("Copy link"), 1, 1, 1)
            GameTooltip:Show()
        elseif self.opts.linkTips and GameTooltip.SetHyperlink and link:match("^item:%d+") then
            GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
            if not pcall(GameTooltip.SetHyperlink, GameTooltip, link) then GameTooltip:Hide() end
        end
    end)
    row:SetScript("OnHyperlinkLeave", hide)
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
    bar.copy:SetText(mode == "copy" and (query or ns.PlainText(line.text)) or "")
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
    if mode == "copy" then
        bar.copy:SetFocus()
        bar.copy:HighlightText()
    end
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
