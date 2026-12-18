local _, ns = ...
local UI = ns.UI

-- A delayed outgoing event only answers whispers that existed at submission.
-- These sequence numbers are local to this login, just like the pending queue.
local function question(t)
    local answered=-1
    for i=#t.lines,1,-1 do
        local line=t.lines[i]
        if not line.out then
            if line.serial>answered and line.serial~=t.dismissed then return line end
            return
        end
        if not line.submittedThrough then return end
        answered=math.max(answered,line.submittedThrough)
    end
end

function UI:NeedsReply(t)
    if t.ignored or t.request or self.reminders[t.key] then return false end
    return t.flagged~=nil or t.due~=nil or question(t)~=nil
end

function UI:FlagFollowup(t)
    if t.ignored or t.request then return end
    self:CancelReminder(t)
    t.flagged, t.dismissed = time(), nil
    t.followRevision=(t.followRevision or 0)+1
    self:RefreshFollowups()
end

function UI:FinishFollowup(t)
    self:CancelReminder(t)
    local line=question(t)
    t.flagged=nil
    if line then t.dismissed=line.serial end
    self:RefreshFollowups()
end

function UI:FollowupMessage(t, sent, item)
    if sent then
        if item and item.submittedThrough then
            t.lines[#t.lines].submittedThrough=item.submittedThrough
            if item.followRevision~=t.followRevision or question(t) then return end
        end
        self:FinishFollowup(t)
    else
        t.dismissed = nil
        if self.opts.replyReminder > 0 and not t.request and not t.ignored and not self.reminders[t.key] and not t.due then
            self.autoReminders[t.key] = time() + self.opts.replyReminder*60
        end
    end
end

local function elapsed(at)
    local minutes = math.floor(math.max(0,time()-at)/60)
    if minutes<1 then return ns.L("Now") end
    if minutes<60 then return ns.L("%dm"):format(minutes) end
    if minutes<1440 then return ns.L("%dh"):format(math.floor(minutes/60)) end
    return ns.L("%dd"):format(math.floor(minutes/1440))
end

local function listEntries(ui, mode)
    if mode=="outbox" then return ui:Unconfirmed() end
    local list = {}
    for _,t in pairs(ui.store.threads) do
        local last = question(t) or t.lines[#t.lines]
        local due = ui.reminders[t.key]
        if ui:NeedsReply(t) or mode=="followups" and due and not t.ignored and not t.request then
            local caption = t.due and ns.L("Due") or due and ui:ReminderLabel(t) or t.flagged and ns.L("Flagged")
            local at = t.due or due or t.flagged or last.at
            list[#list+1] = {thread=t, at=at, label=caption or elapsed(at), line=last,
                rank=t.due and 1 or due and 3 or 2}
        end
    end
    table.sort(list,function(a,b)
        if a.rank~=b.rank then return a.rank<b.rank end
        if a.at~=b.at then return a.at<b.at end
        return a.thread.key<b.thread.key
    end)
    return list
end

local function clearRow(row)
    row.thread,row.item,row.identity = nil,nil,nil
    row:Hide()
    row.action:Hide()
    row.done:Hide()
    row.caption:SetText("")
    row.detail:SetText("")
    row.when:SetText("")
end

function UI:RefreshFollowups()
    local p = self.followups
    if not p or not p:IsVisible() then return end
    local outbox = p.mode=="outbox"
    local list = listEntries(self,p.mode)
    local last = math.max(0,math.ceil(#list/5)-1)
    p.page=math.max(0,math.min(last,p.page))
    for key,button in pairs(p.tabs) do
        self:Style(button,p.mode==key and "active" or "panel",p.mode==key and "ink" or "text")
    end
    p.prev:SetShown(p.page>0)
    p.next:SetShown(p.page<last)
    p.summary:SetText(#list==0 and ns.L("Nothing pending") or ns.L("Page %d of %d"):format(p.page+1,last+1))
    p.hint:SetText(ns.L(outbox and "Restore into an empty draft. Sending again can duplicate a whisper."
        or "Open to reply. Done clears the reminder and keeps your unread count."))
    for i,row in ipairs(p.rows) do
        local entry=list[p.page*5+i]
        if not entry then clearRow(row) else
            local t,item=entry.thread,entry.item
            row.thread,row.item=t,item
            row.identity=item or entry.line or t
            row.caption:SetText(self:Label(t))
            row.when:SetText(entry.label or elapsed(entry.at))
            local preview=entry.line and self.store:HistoryPreview(t,entry.line)
            if item and not item.private then preview=self.store:HistoryPreview(t,item) end
            row.detail:SetText(preview and ns.PlainText(preview) or ns.L(item and "No echo yet" or "Open conversation"))
            row.action.caption:SetText(ns.L(item and "Restore" or "Snooze"))
            row.done.caption:SetText(ns.L(item and "Dismiss" or "Done"))
            local enabled=not item or self:CanRecover(t,item)
            row.action:SetEnabled(enabled)
            row.action:SetAlpha(enabled and 1 or .45)
            row:Show()
            row.action:Show()
            row.done:Show()
        end
    end
end

function UI:ShowFollowups(mode)
    local p=self.followups
    p.mode,p.page=mode or "followups",0
    self:Panel(p)
    self:RefreshFollowups()
end

-- Notifications, new whispers and late echoes can all move a row while
-- the mouse is held down. Bind each action to the original entry.
local function guard(row,button)
    local click=button:GetScript("OnClick")
    button:SetScript("OnMouseDown",function() button.pressed=row.identity end)
    button:SetScript("OnClick",function(b,...)
        local pressed=b.pressed
        b.pressed=nil
        if not pressed or pressed==row.identity then click(b,...) end
    end)
end

function UI:BuildFollowups()
    local p=self:Frame(self.frame,0,44,520,354)
    self.followups=p
    p:Hide()
    p.tabs,p.rows={},{}
    for i,pair in ipairs({{"followups","Follow-ups"},{"unanswered","Unanswered"},{"outbox","Outbox"}}) do
        p.tabs[pair[1]]=self:Button(p,16+(i-1)*164,5,160,30,pair[2],function() self:ShowFollowups(pair[1]) end)
    end
    p.hint=self:Text(p,10,35,500,25,"",12,"soft","CENTER")
    for i=1,5 do
        local y=61+(i-1)*49
        local row=self:Button(p,16,y,309,45,"",function(button)
            local t=button.thread
            if t and self.store.threads[t.key]==t then self:ShowThread(t,true) end
        end)
        row.caption:ClearAllPoints()
        row.caption:SetPoint("TOPLEFT",row,"TOPLEFT",10,-2)
        row.caption:SetSize(187,20)
        row.caption:SetJustifyH("LEFT")
        row.detail=self:Text(row,10,22,289,20,"",12,"soft")
        row.when=self:Text(row,199,2,100,20,"",11,"ink","RIGHT")
        row.action=self:Button(p,332,y,87,45,"",function(button)
            local t=row.thread
            if not t or self.store.threads[t.key]~=t then return end
            if row.item then self:RecoverSend(t,row.item) return end
            local identity=row.identity
            MenuUtil.CreateContextMenu(button,function(_,root)
                for _,pair in ipairs({{"5 minutes",300},{"15 minutes",900},{"30 minutes",1800},{"1 hour",3600},{"After combat",0}}) do
                    root:CreateButton(ns.L(pair[1]),function()
                        if row.identity==identity and row.thread==t then self:Remind(t,pair[2]) end
                    end)
                end
            end)
        end)
        row.done=self:Button(p,425,y,79,45,"",function()
            local t=row.thread
            if not t or self.store.threads[t.key]~=t then return end
            if row.item then self:DismissSend(t,row.item) else self:FinishFollowup(t) end
        end)
        self:Style(row.action,"active","ink")
        guard(row,row)
        guard(row,row.action)
        guard(row,row.done)
        p.rows[i]=row
    end
    local function turn(delta) p.page=p.page+delta self:RefreshFollowups() end
    p.prev=self:Button(p,16,310,35,31,"",function() turn(-1) end,"Previous page","Left")
    p.next=self:Button(p,469,310,35,31,"",function() turn(1) end,"Next page","Right")
    p.summary=self:Text(p,56,310,408,31,"",12,"soft","CENTER")
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel",function(_,delta) turn(-delta) end)
    p:SetScript("OnHide",function() for _,row in ipairs(p.rows) do clearRow(row) end end)
end

function UI:ToolsMenu(root)
    local function add(key,fn) root:CreateButton(ns.L(key),fn) end
    add("Shared links",function() self:ShowSharedLinks() end)
    add("Follow-ups",function() self:ShowFollowups() end)
    add("Unconfirmed outbox",function() self:ShowFollowups("outbox") end)
    if not self.opts.streamer then add("Compact messenger",function() self:CompactChat() end) end
    if self.store:CanUndelete() then add("Undo message deletion",function() self:UndoDelete() end) end
end
