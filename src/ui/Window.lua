local addon, ns = ...
local UI = ns.UI
local function count(n)
    return n > 99 and "99+" or tostring(n)
end

function UI:Badges()
    local n = self.store:Unread()
    local mode = self.opts.launcher
    local minimized = not self.frame:IsShown()
    self.launcher:SetShown(mode == "always" or (minimized and (mode == "minimized" or mode == "unread" and n > 0)))
    self.launchBadge:SetShown(n > 0)
    self.launchBadge.caption:SetText(count(n))
    self.unread:SetShown(n > 0)
    self.unread.caption:SetText(count(n))
end

function UI:UpdateTabs(reveal)
    local tabs, active = self.store.tabs, self.store.active
    if reveal then
        for i, t in ipairs(tabs) do
            if t == active then self.page = math.floor((i-1)/3) end
        end
    end
    self.page = math.max(0, math.min(self.page, math.ceil(#tabs/3)-1))
    self.left:SetShown(self.page > 0)
    self.right:SetShown(#tabs > (self.page+1)*3)
    for i, b in ipairs(self.tabs) do
        local t = tabs[self.page*3+i]
        b.thread = t
        b:SetShown(t ~= nil)
        if t then
            b.caption:SetText(t.tag or t.name)
            b.hint = (t.tag or t.name) .. (t.muted and "  (muted)" or "") .. "\nRight-click for options • Middle-click to close"
            b.badge:SetText(t.unread > 0 and count(t.unread) or "")
            b.caption:SetWidth(t.unread > 0 and 110 or 136)
            self:Style(b, t == active and "accent" or "panel", t == active and "white" or "text")
        end
    end
    self:Badges()
end

function UI:Panel(panel)
    for _, item in ipairs({ self.chat, self.compose, self.history, self.settings }) do
        item:SetShown(item == panel)
    end
    self.back:SetShown(panel ~= self.chat and self.store.active ~= nil)
    self.frame:Show()
    self:Badges()
end

function UI:UpdateMute(thread)
    self.mute.caption:SetText(thread.muted and "Unmute" or "Mute")
    self:Style(self.mute, "panel", thread.muted and "ink" or "soft")
end

function UI:ToggleMute(thread)
    thread.muted = not thread.muted
    if thread == self.store.active then self:UpdateMute(thread) end
    self:UpdateTabs()
end

function UI:ShowThread(thread, focus)
    if not thread then self:NewChat(false) return end
    self.store:Select(thread)
    self:Panel(self.chat)
    self.recipient:SetText(thread.tag or thread.name)
    self:UpdateMute(thread)
    self.input:SetText(self.store.drafts[thread.key] or "")
    self.error:Hide()
    self:UpdateTabs(true)
    self:RenderMessages()
    if focus then self.input:SetFocus() else self.input:ClearFocus() end
end

function UI:Open()
    self:ShowThread(self.store:NextUnread() or self.store.active or self.store.tabs[1])
end

function UI:CloseThread(thread)
    local active = self.store.active == thread
    self.store:Close(thread)
    if active then
        self:ShowThread(self.store.active)
    else
        self:UpdateTabs()
    end
end

function UI:TabMenu(button)
    -- Tab buttons are reused across pages. Keep the actions tied to this person.
    local thread = button.thread
    if GameTooltip and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
    MenuUtil.CreateContextMenu(button, function(_, root)
        root:CreateTitle(thread.tag or thread.name)
        root:CreateButton("Reply", function() self:ShowThread(thread, true) end)
        root:CreateButton(thread.muted and "Unmute" or "Mute", function() self:ToggleMute(thread) end)
        if thread.unread > 0 then
            root:CreateButton("Mark as read", function()
                thread.unread = 0
                self:UpdateTabs()
            end)
        end
        root:CreateDivider()
        root:CreateButton("Close tab", function() self:CloseThread(thread) end)
    end)
end

function UI:Submit()
    if not self.chat:IsVisible() or not self.store.active then return end
    local ok, reason = ns.Send(self.store.active, self.input:GetText())
    if not ok then
        self.error.label:SetText(reason)
        self.error:Show()
        return
    end
    self.input:SetText("")
    if self.opts.focus then self.input:SetFocus() else self.input:ClearFocus() end
end

function UI:BuildChat()
    local chat = self.chat
    local function move(delta)
        self.page = self.page + delta
        self:UpdateTabs()
    end
    self.left = self:Button(chat, 5, 4, 24, 30, "", function() move(-1) end, "Previous tabs", "Left")
    self.right = self:Button(chat, 491, 4, 24, 30, "", function() move(1) end, "Next tabs", "Right")
    self.tabs, self.page = {}, 0
    for i = 1, 3 do
        local b = self:Button(chat, 32+(i-1)*154, 4, 148, 30, "", function(button, mouse)
            if mouse == "MiddleButton" then
                self:CloseThread(button.thread)
            elseif mouse == "RightButton" then
                self:TabMenu(button)
            elseif mouse == "LeftButton" then
                self:ShowThread(button.thread, self.input:HasFocus())
            end
        end)
        b:RegisterForClicks("LeftButtonUp", "MiddleButtonUp", "RightButtonUp")
        b.caption:SetPoint("TOPLEFT", b, "TOPLEFT", 6, 0)
        b.badge = self:Text(b, 114, 0, 30, 30, "", 12, "ink", "CENTER")
        self.tabs[i] = b
    end
    self.recipient = self:Text(chat, 17, 42, 278, 28, "", 14)
    self.latest = self:Button(chat, 303, 43, 60, 26, "Latest", function() self:Scroll(self.bottom) end)
    self:Style(self.latest, "active", "ink")
    self.mute = self:Button(chat, 370, 43, 71, 26, "Mute", function()
        self:ToggleMute(self.store.active)
    end, "Toggle sounds, flashes and popups for this conversation")
    self.closeTab = self:Button(chat, 448, 43, 56, 26, "Close", function()
        self:CloseThread(self.store.active)
    end, "Close this tab. Reopen it from History.")
    self:Style(self.closeTab, "panel", "soft")
    self:BuildLog()
    self.error = self:Frame(chat, 120, 252, 280, 34)
    self.error:SetFrameLevel(50)
    self:Round(self.error, 0, 0, 280, 34, 12, "panel")
    self.error.label = self:Text(self.error, 6, 0, 268, 34, "", 12, "red", "CENTER")
    -- Preserve long pastes for correction instead of sending a truncated prefix.
    self.input = self:Edit(chat, 14, 302, 448, 38, "Whisper", 1024, "message")
    self.input.changed = function(text)
        self.error:Hide()
        local t = self.store.active
        if t then self.store.drafts[t.key] = text ~= "" and text or nil end
    end
    self.input:SetScript("OnEnterPressed", function()
        if self.opts.enter then self:Submit() end
    end)
    self.send = self:Button(chat, 469, 302, 38, 38, "", function() self:Submit() end, "Send whisper", "Send")
    local circle = self:Icon(self.send, 1, 1, 36, "Round", "accent")
    circle:SetDrawLayer("BACKGROUND")
    self.send.icon:SetSize(30, 30)
    self.send.icon:SetPoint("TOPLEFT", self.send, "TOPLEFT", 4, -4)
    self:Color(self.send.icon, "white")
end

function UI:BuildHeader()
    local f = self.frame
    local handle = self:Frame(f, 0, 0, 208, 44)
    self:Movable(f, handle, "window")
    self:Icon(handle, 12, 6, 32, "Logo", "white")
    self.title = self:Text(handle, 50, 0, 56, 44, addon, 17, "text", "LEFT", true)
    local function unread() self:Open() end
    self.unread = self:Button(f, 108, 11, 34, 22, "", unread, "Go to an unread conversation")
    self:Style(self.unread, "accent", "white")
    self.back = self:Button(f, 224, 9, 74, 27, "Back", function() self:ShowThread(self.store.active) end)
    self.newButton = self:Button(f, 342, 6, 36, 32, "", function() self:NewChat(true) end, "New whisper", "Compose")
    self.historyButton = self:Button(f, 382, 6, 36, 32, "", function() self:ShowHistory() end, "Search history", "History")
    self.optionsButton = self:Button(f, 422, 6, 36, 32, "", function() self:ShowOptions() end, "Options", "Options")
    self.minimize = self:Button(f, 470, 6, 36, 32, "", function() f:Hide() end, "Minimize", "Minus")
    self:Color(self.newButton.icon, "ink")
    self.launcher = self:Button(UIParent, 0, 0, 44, 44, "", function()
        if self.frame:IsShown() then self.frame:Hide() else self:Open() end
    end, addon .. "   •   Created by Bill Chirico\nClick to toggle, drag to move", "Chat")
    local bg = self:Icon(self.launcher, 0, 0, 44, "Round", "accent")
    bg:SetDrawLayer("BACKGROUND")
    self.launcher.icon:SetSize(28, 28)
    self.launcher.icon:SetPoint("TOPLEFT", self.launcher, "TOPLEFT", 8, -8)
    self:Color(self.launcher.icon, "white")
    self:Movable(self.launcher, self.launcher, "launcher")
    self.launchBadge = self:Button(self.launcher, 27, -5, 29, 20, "", unread)
    self:Style(self.launchBadge, "panel", "white")
end

function ns.CreateWindow(store)
    local self = setmetatable({store=store, opts=store.options, colors={}}, {__index=UI})
    local f = CreateFrame("Frame", "iTellWindow", UIParent)
    f:SetSize(520, 398)
    f:SetToplevel(true)
    f:EnableMouse(true)
    f:Hide()
    self.frame = f
    self:Round(f, 0, 0, 520, 398, 17, "base")
    self.chat = self:Frame(f, 0, 44, 520, 354)
    self.compose = self:Frame(f, 0, 44, 520, 354)
    self.history = self:Frame(f, 0, 44, 520, 354)
    self.settings = self:Frame(f, 0, 44, 520, 354)
    self:BuildHeader()
    self:BuildChat()
    self:BuildPanels()
    self:ApplyLook()
    f:SetScript("OnShow", function()
        if self.retryFont then self:ApplyLook() end
    end)
    f:SetScript("OnHide", function()
        self.input:ClearFocus()
        self.search:ClearFocus()
        self.nameBox:ClearFocus()
        self:Badges()
    end)
    table.insert(UISpecialFrames, f:GetName())
    self:Badges()
    return self
end
