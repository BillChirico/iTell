local _, ns = ...
local UI = ns.UI

function UI:Label(t)
    if self.opts.streamer then
        if not t.mask then
            self.nextMask = (self.nextMask or 0)+1
            t.mask = self.nextMask
        end
        return ns.L("Contact") .. " " .. t.mask
    end
    return t.alias or t.tag or t.name
end

function UI:Reveal(t)
    return not self.opts.streamer or not self.opts.conceal or self.revealed == t
end

function UI:UpdateRecipient(t)
    local name = self:Label(t)
    if t.alias and not self.opts.streamer then name = (t.tag or t.name) .. " (" .. name .. ")" end
    self.recipient:SetText(name)
    self:Color(self.recipient,"text")
    self:ContactColor(t,self.recipient,true)
    self.recipientHint.hint = name
    if not self.opts.streamer then
        local detail = self:ContactHint(t)
        if detail and detail ~= "" then self.recipientHint.hint = name .. "\n" .. detail end
    end
end

-- A single modal editor handles local labels, snippets and custom theme values.
function UI:BuildEditor()
    local modal = self:Frame(self.frame, 0, 0, 520, 398)
    self.editor = modal
    modal:SetFrameLevel(self.frame.GetFrameLevel and self.frame:GetFrameLevel()+60 or 60)
    modal:EnableMouse(true)
    modal:Hide()
    local card = self:Frame(modal, 0, 0, 388, 152)
    card:ClearAllPoints()
    card:SetPoint("CENTER", modal, "CENTER")
    self:Round(card, 0, 0, 388, 152, 16, "panel")
    modal.title = self:Text(card, 14, 10, 360, 24, "", 14, "text", "CENTER", true)
    modal.box = self:Edit(card, 16, 42, 356, 36, "", 1024)
    modal.error = self:Text(card, 10, 79, 368, 22, "", 12, "red", "CENTER")
    local function cancel()
        modal.box:ClearFocus()
        modal.box:SetText("")
        modal.action = nil
        modal:Hide()
    end
    local function accept()
        if not modal.action then return end
        local errorText = modal.action(modal.box:GetText())
        if errorText then modal.error:SetText(errorText) else cancel() end
    end
    modal.cancel = cancel
    modal.box:SetScript("OnEnterPressed", accept)
    modal.box:SetScript("OnEscapePressed", cancel)
    self:Button(card, 66, 105, 118, 32, "Cancel", cancel)
    modal.save = self:Button(card, 204, 105, 118, 32, "Save", accept)
    self:Style(modal.save,"accent","white")
end

function UI:EditValue(title, value, action)
    local m = self.editor
    m.action = action
    m.title:SetText(title)
    m.error:SetText("")
    m.box:SetText(value or "")
    m:Show()
    m.box:SetFocus()
    m.box:HighlightText()
end

function UI:InsertDraft(text)
    local t = self.store.active
    if not t or not self.chat:IsVisible() or not self:Reveal(t) or type(text) ~= "string" then return false end
    local input = self.input
    if #input:GetText() + #text > 1024 then
        self.error.label:SetText(ns.L("Draft too long to insert."))
        self.error:Show()
        return false
    end
    -- Insert can report user input even when invoked by a quick reply or link.
    self.insertingDraft = true
    if input.Insert then input:Insert(text) else input:SetText(input:GetText() .. text) end
    self.insertingDraft = nil
    input:SetFocus()
    return true
end

local function equippedGear(ui, root, thread)
    if not GetInventoryItemLink or not thread or not ui:Reveal(thread) or ns.Locked() then return end
    local gear
    for slot = INVSLOT_FIRST_EQUIPPED or 1, INVSLOT_LAST_EQUIPPED or 19 do
        -- Keep the exact item shown, including its enchants and random suffix.
        local link = ns.Read(GetInventoryItemLink, "player", slot)
        if type(link) == "string" and link:find("|Hitem:%d+[^|]*|h.-|h")
            and not link:find("|Hcensoredmessage:", 1, true) then
            if not gear then
                gear = root:CreateButton(ns.L("Link equipped gear"))
                if gear.SetScrollMode then gear:SetScrollMode(360) end
            end
            local row = gear:CreateButton(link, function()
                if ui.store.active == thread and not ns.Locked() then ui:InsertDraft(link) end
            end)
            if ui.opts.linkTips and row.SetTooltip then
                row:SetTooltip(function(tooltip)
                    if not ns.Locked() then ns.Read(tooltip.SetHyperlink, tooltip, link) end
                end)
            end
        end
    end
end

local defaults = {"On my way!", "Give me a minute.", "In a dungeon right now.", "Invite please.", "How much?", "Thanks!"}
function UI:QuickReplies(button)
    local db, t = self.store.db, self.store.active
    if type(db.replies) ~= "table" then db.replies = {} end
    MenuUtil.CreateContextMenu(button, function(_, root)
        equippedGear(self, root, t)
        local field = ns.fields.insertLinks
        root:CreateCheckbox(ns.L(field[2]), function() return self.opts.insertLinks end, function()
            self:SetOption(field, not self.opts.insertLinks)
            if self.opts.insertLinks and self.store.active == t and self.input:IsVisible() then self.input:SetFocus() end
        end)
        root:CreateDivider()
        root:CreateTitle(ns.L("Quick replies"))
        for i = 1, 8 do
            local text = db.replies[i]
            if type(text) ~= "string" or #text > 255 or text:find("[%c|]") then text = defaults[i] or "" end
            if text ~= "" then
                root:CreateButton(text, function()
                    if self.store.active == t then self:InsertDraft(text) end
                end)
            end
        end
        root:CreateDivider()
        local edit = root:CreateButton(ns.L("Edit replies"))
        if not edit then return end
        for i = 1, 8 do
            edit:CreateButton(ns.L("Reply") .. " " .. i, function()
                local value = db.replies[i]
                self:EditValue(ns.L("Quick reply • Clear to remove"), type(value)=="string" and value or defaults[i], function(text)
                    if #text > 255 or text:find("[%c|]") then return ns.L("Use plain text up to 255 bytes.") end
                    db.replies[i] = text
                end)
            end)
        end
        edit:CreateButton(ns.L("Restore defaults"), function() db.replies = nil end)
    end)
end

function UI:ThreadOptions(t, root)
    local s = self.store
    local function refresh()
        if s.active == t then
            self:UpdateRecipient(t)
            self:UpdateMute(t)
            self:UpdateComposer()
        end
        self:UpdateTabs(true)
        if self.history:IsVisible() then self:Results() end
        self:ApplyAlerts()
    end
    local function add(menu, label, action)
        menu:CreateButton(ns.L(label), function()
            if s.threads[t.key] == t then action() refresh() end
        end)
    end
    self:ContactMenu(t,root)
    add(root,"View contact",function() self:ShowProfile(t) end)
    add(root,"Open without marking read",function() self:ShowThread(t,false,nil,nil,"peek") end)
    if self:CanRecover(t) then
        add(root,"Restore unconfirmed draft",function() self:RecoverSend(t) end)
    end
    local remind = root:CreateButton(ns.L("Remind me later"))
    if remind then
        for _,pair in ipairs({{"5 minutes",300},{"15 minutes",900},{"30 minutes",1800},{"1 hour",3600},{"After combat",0}}) do
            add(remind,pair[1],function() self:Remind(t,pair[2]) end)
        end
        local due = self:ReminderLabel(t)
        if due then add(remind,ns.L("Cancel reminder").." • "..due,function() self:CancelReminder(t) end) end
    end
    add(root, t.pinned and "Unpin" or "Pin", function() s:Pin(t,not t.pinned) end)
    add(root, t.favorite and "Remove favorite" or "Add favorite", function() s:Favorite(t,not t.favorite) end)
    if not self.opts.streamer then
        add(root,"Nickname",function()
            self:EditValue(ns.L("Nickname • Clear to use the real name"),t.alias,function(value)
                if #value>40 or value:find("[%c|]") then return ns.L("Use plain text up to 40 bytes.") end
                t.alias = value:find("%S") and value or nil
                if t==s.active then self:ReflowMessages() end
                refresh()
            end)
        end)
    end
    add(root,s:IsMuted(t) and "Unmute" or "Mute",function() self:ToggleMute(t) end)
    local mute = root:CreateButton(ns.L("Mute for"))
    if mute then
        for _, entry in ipairs({{"5 minutes",300},{"15 minutes",900},{"1 hour",3600},{"Until logout",0}}) do
            add(mute,entry[1],function() s:MuteFor(t,entry[2]) end)
        end
    end
    if t.favorite then
        local sounds = root:CreateButton(ns.L("Whisper sound"))
        if sounds then
            add(sounds,"Use default",function() t.sound=nil end)
            for i, value in ipairs(ns.fields.sound[3]) do
                add(sounds,ns.fields.sound[4][i],function() t.sound=value end)
            end
        end
    end
    local privacy = root:CreateButton(ns.L("History and privacy"))
    if privacy then
        for _, entry in ipairs({{"Use global history","default"},{"Keep one day","day"},{"Never save","never"}}) do
            local function choose() s:SetPrivacy(t,entry[2]) end
            local label = (t.privacy or "default")==entry[2] and "✓ "..ns.L(entry[1]) or entry[1]
            if entry[2]=="never" then
                local confirm = privacy:CreateButton(label)
                add(confirm,"Remove saved history and stop saving",choose)
            else
                add(privacy,label,choose)
            end
        end
        add(privacy,t.hidePreviews and "Allow previews" or "Hide previews",function() t.hidePreviews=not t.hidePreviews end)
        local confirm = privacy:CreateButton(ns.L("Clear messages"))
        add(confirm,"Confirm clear",function()
            s:Clear(t)
            if s.active==t then self:UpdateComposer() self:RenderMessages() end
        end)
    end
end

function UI:CloseWhere(predicate, remember)
    local s, active = self.store, self.store.active
    local count = #s.tabs
    local batch = {active=active}
    for i=count,1,-1 do
        local t = s.tabs[i]
        if predicate(t) then
            if remember then table.insert(batch,1,{t=t,index=i,unread=s:UnreadLines(t)}) end
            s:Close(t)
        end
    end
    if #s.tabs==count then return end
    if remember then self.closedBatch=batch end
    if s.active ~= active and self.chat:IsVisible() then
        self:ShowThread(s.active)
    else
        self:UpdateTabs(true)
        if self.history:IsVisible() then self:Results() end
        if self.notifications:IsVisible() then self:RefreshNotifications() end
    end
end

function UI:AllTabs(button)
    local s = self.store
    MenuUtil.CreateContextMenu(button,function(_,root)
        self:WorkspaceMenu(root)
        root:CreateDivider()
        local function list(menu,first,last)
            for i=first,last do
                local t = s.tabs[i]
                local label = (t.pinned and "* " or "") .. self:Label(t)
                if t.unread>0 then label = label .. " ("..t.unread..")" end
                if s:HasDraft(t) then label = label .. " • "..ns.L("Draft") end
                menu:CreateButton(label,function()
                    if s.threads[t.key]==t then self:ShowThread(t) end
                end)
            end
        end
        for first=1,#s.tabs,12 do
            local last = math.min(first+11,#s.tabs)
            local menu = #s.tabs>12 and root:CreateButton(("%d – %d"):format(first,last)) or root
            list(menu,first,last)
        end
        root:CreateDivider()
        root:CreateButton(ns.L("Reopen last closed tab"),function()
            local t = s:Reopen()
            if t then self:ShowThread(t) end
        end)
        root:CreateButton(ns.L("Mark all as read"),function()
            for _, t in pairs(s.threads) do t.unread=0 end
            self:UpdateTabs()
            if self.notifications:IsVisible() then self:RefreshNotifications() end
            if self.history:IsVisible() then self:Results() end
        end)
        if #s.tabs>0 then
            root:CreateButton(ns.L("Close other tabs"),function() self:CloseWhere(function(t) return t~=s.active end,true) end)
            root:CreateButton(ns.L("Close read tabs"),function() self:CloseWhere(function(t) return t.unread==0 end,true) end)
            root:CreateButton(ns.L("Close unpinned tabs"),function() self:CloseWhere(function(t) return not t.pinned end,true) end)
        end
        root:CreateDivider()
        root:CreateButton(ns.L(s.private and "End private session" or "Start private session"),function()
            self:TogglePrivate()
        end)
        root:CreateButton(ns.L(self.opts.streamer and "Turn off streamer mode" or "Streamer mode"),function()
            self:SetOption(ns.fields.streamer,not self.opts.streamer)
        end)
    end)
end
