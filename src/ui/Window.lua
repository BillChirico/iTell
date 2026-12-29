local addon, ns = ...
local UI = ns.UI
local function count(n)
    return n > 99 and "99+" or tostring(n)
end

-- Fade only the halo so the number and the launcher's idle opacity stay steady.
local function pulseBadge(badge, elapsed)
    badge.phase = (badge.phase + elapsed / 1.6) % 1
    badge.halo:SetAlpha(.45 + .4 * math.cos(2 * math.pi * badge.phase))
end

function UI:Badges()
    local n = self.store:Unread()
    self:UpdateStrip(n)
    local mode = self.opts.launcher
    local minimized = not self.frame:IsShown()
    self.launcher:SetShown(mode == "always" or (minimized and (mode == "minimized" or mode == "unread" and n > 0)))
    local badge = self.launchBadge
    badge:SetShown(n > 0)
    local pulse = n > 0 and self.launcher:IsShown() and self.opts.pulse and self.opts.motion
    if badge.halo:IsShown() ~= pulse then
        badge.halo:SetShown(pulse)
        badge:SetScript("OnUpdate", pulse and pulseBadge or nil)
        if pulse then
            badge.phase = 0
            pulseBadge(badge, 0)
        end
    end
    if GameTooltip and GameTooltip.IsShown and GameTooltip:IsShown() and GameTooltip.IsOwned then
        for _,button in ipairs({self.launcher,self.launchBadge}) do
            if GameTooltip:IsOwned(button) then
                button.hint=self:LauncherHint(self.launchHint)
                GameTooltip:SetText(button.hint,1,1,1,1,true)
            end
        end
    end
    local chats, favorite=0,false
    if self.opts.badgeMode=="chats" or self.opts.launchFavorite then
        for _,t in pairs(self.store.threads) do
            if t.unread>0 then
                chats=chats+1
                if t.favorite and not t.request then favorite=true end
            end
        end
    end
    self.launchStar:SetShown(self.opts.launchFavorite and favorite and not self.opts.streamer)
    self.launchBadge.caption:SetText(count(self.opts.badgeMode=="chats" and chats or n))
    self.unread:SetShown(n > 0)
    self.unread.caption:SetText(count(n))
    local back = not self.chat:IsShown() and self.currentPanel~=self.channelPane and (self.store.active ~= nil or self.returnChannel)
    self.back:SetShown(back or self.settings:IsShown())
    self.sidebarToggle:SetShown(self.side:IsShown())
    self:SettingsHeader()
    self.whatsNew:SetShown(self:HasUnseenChangelog() and not self.settings:IsShown()
        and (not back or self.frame:GetWidth() >= 600))
end

function UI:UpdateTabs(reveal)
    local tabs, active, size = self.store.tabs, self.store.active, self.opts.tabCount
    if reveal and active and active.tab then self.page = math.floor((active.tab-1)/size) end
    self.page = math.max(0, math.min(self.page, math.ceil(#tabs/size)-1))
    self.left:SetShown(not self.sidebarVisible and self.page > 0)
    self.right:SetShown(not self.sidebarVisible and #tabs > (self.page+1)*size)
    for i, b in ipairs(self.tabs) do
        local t = not self.sidebarVisible and i <= size and tabs[self.page*size+i] or nil
        b.thread = t
        b:SetShown(t ~= nil)
        if t then
            local muted, draft = self.store:IsMuted(t), self.store:HasDraft(t)
            b.caption:SetText(self:Label(t))
            b.hint = self:Label(t)
            if t.alias and not self.opts.streamer then b.hint = b.hint .. " • " .. (t.tag or t.name) end
            if muted then b.hint = b.hint .. "  (muted)" end
            if draft then b.hint = b.hint .. "  (draft)" end
            local detail = self:ContactHint(t)
            if detail and detail ~= "" then b.hint = b.hint .. "\n" .. detail end
            b.hint = b.hint .. "\n" .. ns.L("Right-click for options • Middle-click to close")
                .. "\n" .. ns.L("Drag to reorder • Scroll for more tabs")
            self:Style(b, t == active and "accent" or "panel", t == active and "white" or "text")
            self:StyleContact(t,b.caption)
            local fg = t==active and "white" or "ink"
            local right = b:GetWidth()-4
            b.badge:SetText(t.unread > 0 and count(t.unread) or "")
            self:Color(b.badge,fg)
            self:ContactColor(t,b.badge,true)
            if t.unread>0 then
                right = right - (t.unread>9 and 28 or 15)
                b.badge:SetPoint("TOPLEFT",b,"TOPLEFT",right,0)
                b.badge:SetWidth(b:GetWidth()-right-4)
            end
            for _, flag in ipairs(b.flags) do
                local show = flag == b.draft and draft or flag == b.muted and muted or flag == b.pin and t.pinned
                flag:SetShown(show and right>=39 or false)
                if flag:IsShown() then
                    right = right - 15
                    flag:SetPoint("TOPLEFT",b,"TOPLEFT",right,-8)
                    self:Color(flag,fg)
                end
            end
            b.caption:SetWidth(math.max(12,right-6))
        end
    end
    self:RefreshPopouts()
    self:RefreshSharedLinks()
    self:RefreshFollowups()
    self:Badges()
    self:AccentFrame()
    self:RefreshLatest()
    self:RefreshSidebar(reveal)
    self:UpdateAlertCounts()
    if self.storage and self.storage:IsVisible() then self:RefreshStorage() end
    if self.profile and self.profile:IsVisible() then self:RefreshProfile() end
end

function UI:Panel(panel)
    if panel ~= self.chat then ns.StopTyping() end
    if panel~=self.chat and self.chat:IsVisible() then self:SaveScroll() end
    if panel~=self.chat then self.revealed=nil end
    if panel==self.channelPane then
        self.returnChannel=true
    elseif panel==self.chat or panel==self.compose then
        self.returnChannel=nil
    end
    self.currentPanel=panel
    for _, item in ipairs({self.chat,self.compose,self.history,self.settings,self.notifications,self.profile,self.storage,self.sharedLinks,self.followups,self.library,self.groupPanel}) do
        item:SetShown(item == panel)
    end
    self.frame:Show()
    self:DisplayChannels()
    self:AccentFrame()
    self:Badges()
end

function UI:UpdateMute(thread)
    local muted = self.store:IsMuted(thread)
    self.mute.caption:SetText(ns.L(muted and "Unmute" or "Mute"))
    self:Style(self.mute, "panel", muted and "ink" or "soft")
end

function UI:ToggleMute(thread)
    thread.muted, thread.muteUntil = not self.store:IsMuted(thread), nil
    if thread == self.store.active then self:UpdateMute(thread) end
    self:UpdateTabs()
end

function UI:UpdateComposer()
    local t = self.store.active
    local visible = t and self:Reveal(t) or false
    self.reveal:SetShown(t and not visible or false)
    for _, object in ipairs({self.input,self.quick,self.send,self.find,self.bytes,self.delivery}) do
        object:SetShown(visible)
    end
    local state = visible and self:Delivery(t)
    local hint = (state == "Send failed" or state == "No echo yet" or state == "Unconfirmed") and ns.L(state)
    if visible and (self.store:IsPrivate(t) or t.draftPrivate or t.replyLine and t.replyLine.private or t.split and t.split.private) then
        hint = ns.L("Private") .. (hint and "   " .. hint or "")
    end
    self.delivery:SetText(hint or "")
    self:RefreshComposer()
    self:SyncPopouts()
    if not visible then self.error:Hide() end
end

function UI:ShowThread(thread, focus, match, query, latest)
    ns.StopTyping()
    self.channelPane.input:ClearFocus()
    if not thread then self:NewChat(false) return end
    if self.chat:IsVisible() then self:SaveScroll() end
    if thread~=self.store.active then
        self.previousThread=self.store.active
        self.revealed=nil
        self:Animate(self.chat)
    end
    if latest==nil and not match and not thread.scroll and thread.unread>0 and self.opts.firstUnread then
        latest="unread"
    end
    self.peek=latest=="peek" and thread or nil
    self.store:Select(thread,true)
    ns.SyncReactions(thread)
    thread.activity = time()
    self:Panel(self.chat)
    self:UpdateRecipient(thread)
    self:UpdateMute(thread)
    self.loadingDraft = true
    self.input:SetText(self.store.drafts[thread.key] or "")
    self.loadingDraft = nil
    self.error:Hide()
    self:UpdateComposer()
    self:UpdateTabs(true)
    self:RenderMessages(false,match,latest,query)
    if focus and self:Reveal(thread) then self.input:SetFocus() else self.input:ClearFocus() end
end

function UI:Open(reverse)
    local current = self.chat:IsVisible() and self.store.active
    local nextUnread = self.store:NextUnread(current, reverse)
    if not nextUnread and self.store:Unread()>0 then self:ShowNotifications() return end
    if not nextUnread and self.returnChannel and self:ShowChannel(self.channelID) then return end
    self:ShowThread(nextUnread or self.store.active or self.store.tabs[1],false,nil,nil,nextUnread and "unread" or nil)
end

function UI:CloseThread(thread)
    local active = self.store.active == thread and self.chat:IsVisible()
    self.store:Close(thread)
    if active then self:ShowThread(self.store.active) else self:UpdateTabs() end
end

function UI:TabMenu(button)
    local thread = button.thread
    if GameTooltip and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
    MenuUtil.CreateContextMenu(button, function(_, root)
        root:CreateTitle(self:Label(thread))
        root:CreateButton(ns.L("Reply"), function()
            if self.store.threads[thread.key]==thread then self:ShowThread(thread, true) end
        end)
        self:ThreadOptions(thread,root)
        if thread.unread > 0 then
            root:CreateButton(ns.L("Mark as read"), function()
                thread.unread = 0
                self:UpdateTabs()
            end)
        end
        root:CreateDivider()
        root:CreateButton(ns.L("Close tab"), function() self:CloseThread(thread) end)
    end)
end

function UI:Submit()
    if not self.chat:IsVisible() or not self.store.active or not self:Reveal(self.store.active) then return end
    if self:ConfirmPart() then return end
    local ok, reason = self:SendDraft(self.store.active, self.input:GetText())
    if not ok then
        self.error.label:SetText(ns.L(reason))
        self.error:Show()
        return
    end
    self.input:SetText("")
    if self.opts.focus then self.input:SetFocus() else self.input:ClearFocus() end
end

function UI:TabButton(parent,x,y,w,h,keepFocus)
    local b = self:Button(parent,x,y,w,h,"",function(button,mouse)
        if not button.thread then return end
        if mouse=="MiddleButton" then self:CloseThread(button.thread)
        elseif mouse=="RightButton" then self:TabMenu(button)
        elseif mouse=="LeftButton" then self:ShowThread(button.thread,keepFocus and self.input:HasFocus()) end
    end)
    b:RegisterForClicks("LeftButtonUp","MiddleButtonUp","RightButtonUp")
    return b
end

function UI:BuildTabs()
    local function move(delta)
        self.page = self.page + delta
        self:UpdateTabs()
    end
    self.left = self:Button(self.chat,5,4,24,30,"",function() move(-1) end,"Previous tabs","Left")
    self.right = self:Button(self.chat,491,4,24,30,"",function() move(1) end,"Next tabs","Right")
    self.tabs, self.page = {}, 0
    for i=1,6 do
        local b = self:TabButton(self.chat,32,4,148,30,true)
        b:RegisterForDrag("LeftButton")
        b:EnableMouseWheel(true)
        b:SetScript("OnMouseWheel",function(_,delta) move(delta>0 and -1 or 1) end)
        b:SetScript("OnDragStart",function(button) self.dragTab,self.dragElapsed=button.thread,0 end)
        b:SetScript("OnDragStop",function()
            local t = self.dragTab
            self.dragTab=nil
            if not t or not t.tab then return end
            for _, target in ipairs(self.tabs) do
                if target.thread and target:IsMouseOver() then
                    self.store:Move(t,target.thread.tab)
                    self:UpdateTabs()
                    return
                end
            end
        end)
        self:Font(b.caption,13,true,"tab")
        b.caption:SetPoint("TOPLEFT", b, "TOPLEFT", 6, 0)
        b.badge = self:Text(b,114,0,30,30,"",12,"ink","CENTER")
        b.draft = self:Icon(b,0,8,14,"Compose")
        b.muted = self:Icon(b,0,8,14,"Muted")
        b.pin = self:Icon(b,0,8,14,"Pin")
        b.flags = {b.draft,b.muted,b.pin}
        self.tabs[i] = b
    end
end

function UI:BuildChat()
    local chat = self.chat
    self:BuildTabs()
    self.recipient = self:Text(chat,17,42,218,28,"",14)
    self:Font(self.recipient,14,nil,"contact")
    self.recipientHint = self:Frame(chat,17,42,218,28,"Button")
    self.recipientHint:SetScript("OnEnter",function(button)
        if GameTooltip and button.hint then
            GameTooltip:SetOwner(button,"ANCHOR_RIGHT")
            GameTooltip:SetText(button.hint,1,1,1,1,true)
            GameTooltip:Show()
        end
    end)
    self.recipientHint:SetScript("OnLeave",function(button)
        if GameTooltip and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
    end)
    self.recipientHint:RegisterForClicks("LeftButtonUp","RightButtonUp")
    self.recipientHint:SetScript("OnClick",function(button,mouse)
        button.thread=self.store.active
        if mouse=="LeftButton" and button.thread and button.thread.room and not self.opts.streamer then
            self:GroupChats(button.thread)
            return
        end
        if button.thread then self:TabMenu(button) end
    end)
    self.find = self:Button(chat,238,41,32,30,"",function() self:FindMessage() end,"Find in conversation","Find")
    self.latest = self:Button(chat,271,43,93,26,"Latest",function() self:Scroll(self.bottom) end)
    self:Style(self.latest,"active","ink")
    self.mute = self:Button(chat,370,43,71,26,"Mute",function() self:ToggleMute(self.store.active) end,
        "Toggle sounds, flashes and popups for this conversation")
    self.closeTab = self:Button(chat,448,43,56,26,"Close",function() self:CloseThread(self.store.active) end,
        "Close this tab. Reopen it from History.")
    self:Style(self.closeTab,"panel","soft")
    self:BuildLog()
    self.error = self:Frame(chat,80,252,360,34)
    self.error:SetFrameLevel(50)
    self:Round(self.error,0,0,360,34,12,"panel")
    self.error.label = self:Text(self.error,6,0,348,34,"",12,"red","CENTER")
    self.input = self:Edit(chat,49,306,413,38,"Whisper",1024,"message")
    self.input.focusLost = ns.StopTyping
    self.input.changed = function(text, userInput)
        if self.loadingDraft then return end
        self.error:Hide()
        local t = self.store.active
        if t then
            if not text:find("%S") then ns.StopTyping()
            elseif userInput == true and not self.insertingDraft then ns.TypingEdit(t) end
            if text=="" then t.draftPrivate=nil end
            local hadDraft = self.store.drafts[t.key]~=nil
            self.store.drafts[t.key] = text ~= "" and text or nil
            if hadDraft~=(text~="") then self:UpdateTabs() end
        end
        self:UpdateComposer()
    end
    self.input:SetScript("OnEnterPressed",function() if self.opts.enter then self:Submit() end end)
    self.bytes = self:Text(chat,360,290,94,16,"",11,"soft","RIGHT")
    self.delivery = self:Text(chat,58,290,290,16,"",11,"soft")
    self.quick = self:Button(chat,12,309,31,32,"+",function(button) self:QuickReplies(button) end,"Link gear or insert a quick reply")
    self.send = self:Button(chat,469,306,38,38,"",function() self:Submit() end,"Send whisper","Send")
    local circle = self:Icon(self.send,1,1,36,"Round","accent")
    circle:SetDrawLayer("BACKGROUND")
    self.send.icon:SetSize(30,30)
    self.send.icon:SetPoint("TOPLEFT",self.send,"TOPLEFT",4,-4)
    self:Color(self.send.icon,"white")
    self.reveal = self:Button(chat,165,306,190,34,"Reveal conversation",function()
        self.revealed=self.store.active
        self:ShowThread(self.store.active)
    end)
end

function UI:ClearLauncherHint()
    for _,button in ipairs({self.launcher,self.launchBadge}) do
        if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
        button.hint=self.launchHint
    end
end

function UI:LauncherHint(hint)
    local drafts, reminders, previews=0,0,{}
    local canPreview=self.opts.launchPreview and not self.opts.streamer and not ns.Locked()
    for _,t in pairs(self.store.threads) do
        if self.store:HasDraft(t) then drafts=drafts+1 end
        if self.reminders[t.key] or t.due or self.autoReminders[t.key] then reminders=reminders+1 end
        if t.unread>0 and not t.request and canPreview then previews[#previews+1]=t end
    end
    local result={hint,ns.L("Middle-click for history • Scroll for unread"),
        ns.L("%d unread • %d drafts • %d reminders"):format(self.store:Unread(),drafts,reminders)}
    table.sort(previews,function(a,b) return a.serial>b.serial end)
    for i=1,math.min(3,#previews) do
        local t=previews[i]
        local line
        for j=#t.lines,1,-1 do if not t.lines[j].out then line=t.lines[j] break end end
        local text=line and self.store:HistoryPreview(t,line)
        local label=self:Label(t).." ("..t.unread..")"
        result[#result+1]=text and label.."  "..ns.PlainText(text) or label
    end
    return table.concat(result,"\n")
end

function UI:BuildHeader()
    local f = self.frame
    local bar = self:Frame(f, 0, 0, f:GetWidth(), 44)
    self.toolbar = bar
    self:Icon(bar, 12, 6, 32, "Logo", "white")
    self.title = self:Text(bar, 50, 0, 56, 44, addon, 17, "text", "LEFT", true)
    self.unread = self:Button(bar, 108, 11, 34, 22, "", function() self:Open() end, "Go to an unread conversation")
    self:Style(self.unread, "badge", "badgeText")
    self.back = self:Button(bar, 150, 9, 72, 27, "Back", function()
        if self.returnChannel and self:ShowChannel(self.channelID) then return end
        self:ShowThread(self.store.active)
    end)
    self.whatsNew = self:ChangelogButton(bar, 150, 9)
    self.sidebarToggle = self:Button(bar, 224, 6, 36, 32, "", function(button)
        self:SetOption(ns.fields.sidebarRail, not self.opts.sidebarRail)
        if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(button) then
            GameTooltip:SetText(button.hint, 1, 1, 1, 1, true)
        end
    end, "Collapse to slim rail", "Layout")
    self.all = self:Button(bar, 265, 6, 36, 32, "", function(b) self:AllTabs(b) end, "Tabs and privacy", "Tabs")
    self.alertButton = self:Button(bar, 302, 6, 36, 32, "", function() self:ShowNotifications() end, "Notifications", "Bell")
    self.newButton = self:Button(bar, 342, 6, 36, 32, "", function() self:NewChat(true) end, "New whisper", "Compose")
    self.historyButton = self:Button(bar, 382, 6, 36, 32, "", function() self:ShowHistory() end, "Search history", "History")
    self.optionsButton = self:Button(bar, 422, 6, 36, 32, "", function() self:ShowOptions() end, "Options", "Options")
    self.minimize = self:Button(bar, 470, 6, 36, 32, "", function() f:Hide() end, "Minimize", "Minus")
    self:Color(self.newButton.icon, "ink")
    local function launch(button, mouse)
        if mouse == "RightButton" then self:ShowOptions()
        elseif mouse == "MiddleButton" then self:ShowHistory()
        elseif button == self.launchBadge or not self.frame:IsShown() then self:Open()
        else self.frame:Hide() end
    end
    local hint = addon .. "   •   Created by Bill Chirico\n" .. ns.L("Left-click to toggle • Drag to move\nRight-click for settings")
    self.launchHint=hint
    self.launcher = self:Button(UIParent, 0, 0, 44, 44, "", launch, hint, "Chat")
    self.launcher:SetScript("OnHide",function() self:ClearLauncherHint() end)
    self.launcher:RegisterForClicks("LeftButtonUp", "MiddleButtonUp", "RightButtonUp")
    self.launchBorder = self:Icon(self.launcher,-2,-2,48,"Round","text")
    self.launchBorder:SetDrawLayer("BACKGROUND",-2)
    local bg = self:Icon(self.launcher, 0, 0, 44, "Round", "accent")
    bg:SetDrawLayer("BACKGROUND")
    self.launcher.icon:SetSize(28, 28)
    self.launcher.icon:SetPoint("TOPLEFT", self.launcher, "TOPLEFT", 8, -8)
    self:Color(self.launcher.icon, "white")
    self:Movable(self.launcher, "launcher", self.launcher)
    self.launchBadge = self:Button(self.launcher, 27, -5, 29, 20, "", launch)
    self.launchBadge:RegisterForClicks("LeftButtonUp", "MiddleButtonUp", "RightButtonUp")
    local halo = self:Icon(self.launchBadge, -7, -7, 34, "Round", "launchBadge")
    halo:SetWidth(43)
    halo:SetDrawLayer("BACKGROUND", -2)
    halo:Hide()
    self.launchBadge.halo = halo
    local rim = self:Round(self.launchBadge, -1, -1, 31, 22, 10, "white")
    for _, part in ipairs(rim.parts) do part:SetDrawLayer("BACKGROUND", -1) end
    self.launchStar=self:Icon(self.launcher,0,0,16,"Sparkles","ink")
    self.launchStar:SetDrawLayer("OVERLAY")
    for _,button in ipairs({self.launcher,self.launchBadge}) do
        local enter,leave=button:GetScript("OnEnter"),button:GetScript("OnLeave")
        button:SetScript("OnEnter",function(b)
            self.launcher:SetAlpha(1)
            b.hint=self:LauncherHint(hint)
            enter(b)
        end)
        button:SetScript("OnLeave",function(b)
            self.launcher:SetAlpha(self.opts.launchOpacity/100)
            b.hint=hint
            leave(b)
        end)
        button:EnableMouseWheel(true)
        button:SetScript("OnMouseWheel",function(_,delta)
            if self.store:Unread()>0 then self:Open(delta>0) end
        end)
    end
end

function ns.CreateWindow(store)
    local self = setmetatable({store=store, opts=store.options, colors={}}, {__index=UI})
    local f = CreateFrame("Frame", "iTellWindow", UIParent)
    f:SetSize(520, 398)
    f:SetToplevel(true)
    f:EnableMouse(true)
    f:Hide()
    self.frame = f
    self:BuildBackground()
    self.chat = self:Frame(f, 0, 44, 520, 354)
    self.compose = self:Frame(f, 0, 44, 520, 354)
    self.history = self:Frame(f, 0, 44, 520, 354)
    self.settings = self:Frame(f, 0, 44, 520, 354)
    self:BuildHeader()
    self:BuildChat()
    self:BuildComposer()
    self:BuildPanels()
    self:Movable(f, "window", self.toolbar, self.unread, self.back, self.whatsNew, self.sidebarToggle, self.all, self.alertButton,
        self.newButton, self.historyButton, self.optionsButton, self.minimize, self.settings.changed)
    self:BuildEditor()
    self:BuildAlerts()
    self:BuildWorkspace()
    self:BuildSharedLinks()
    self:BuildFollowups()
    self:BuildReplies()
    self:BuildGroupChats()
    self:EnableSizing()
    self:ApplyLook()
    f:SetScript("OnShow", function()
        self.frame:SetAlpha(1)
        self.idle=0
        self:Animate(self.frame)
        if self.retryFont then self:ApplyLook() end
    end)
    f:SetScript("OnHide", function()
        ns.StopTyping()
        if self.chat:IsShown() then self:SaveScroll() end
        self.editor.cancel()
        self.revealed=nil
        self:RefreshComposer()
        if self.opts.streamer and self.renderedThread then self:ReleaseTranscript(self.renderedThread) end
        self.dragTab=nil
        self.input:ClearFocus()
        self.channelPane.input:ClearFocus()
        self:RefreshChannelPane()
        self.search:ClearFocus()
        self.nameBox:ClearFocus()
        self:Badges()
    end)
    table.insert(UISpecialFrames, f:GetName())
    self:Badges()
    return self
end
