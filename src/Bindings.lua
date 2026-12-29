local addon, ns = ...
local keys = {
    toggle="Open or minimize iTell",reply="Reply to last whisper",unread="Next unread conversation",
    next="Next conversation",previous="Previous conversation",close="Close current conversation",
    find="Find in conversation",new="Start a whisper",
    switch="Switch conversation",last="Return to previous conversation",
}
for key,label in pairs(keys) do _G["BINDING_NAME_ITELL_"..key:upper()] = ns.L(label) end

function iTellBinding(key)
    local ui, s = ns.ui, ns.store
    if not ui or ui.editor:IsVisible() then return end
    local t = s.active
    if key=="toggle" then SlashCmdList.ITELL("")
    elseif key=="new" then ui:NewChat(true)
    elseif key=="switch" then ui:SwitchChat()
    elseif key=="last" then
        local last=ui.previousThread
        if last and s.threads[last.key]==last and last.tab then ui:ShowThread(last,ui.input:HasFocus()) end
    elseif key=="reply" and s.lastSender and not s.lastSender.request and not s.lastSender.ignored and s.threads[s.lastSender.key]==s.lastSender then
        ui:ShowThread(s.lastSender,true,nil,nil,true)
    elseif key=="unread" and s:Unread()>0 then ui:Open()
    elseif key=="close" and t and ui.chat:IsVisible() then ui:CloseThread(t)
    elseif key=="find" and t then
        if not ui.chat:IsVisible() then ui:ShowThread(t) end
        ui:FindMessage()
    elseif (key=="next" or key=="previous") and #s.tabs>0 then
        local nextTab = key=="next"
        local index = (t and t.tab or (nextTab and 0 or 1))+(nextTab and 1 or -1)
        ui:ShowThread(s.tabs[(index-1)%#s.tabs+1],ui.input:HasFocus())
    end
end

function ns.UI:TogglePrivate()
    self.store:SetPrivate(not self.store.private)
    ns.CheckTyping()
    self:UpdateComposer()
    self:RefreshSidebar()
    self:RefreshSharedLinks()
    self:RefreshFollowups()
    self:ApplyAlerts()
    if self.history:IsVisible() then self:Results() end
end

function ns.Command(key,ui)
    local s = ui.store
    if key=="alerts" then ui:ShowNotifications()
    elseif key=="followups" or key=="unanswered" or key=="outbox" then ui:ShowFollowups(key)
    elseif key=="undelete" then ui:UndoDelete()
    elseif key=="replies" then ui:ShowReplies()
    elseif key:match("^quick +.") then ui:QuickShortcut(key:match("^quick +(.+)"))
    elseif key=="icon" then ui:EditLauncherIcon()
    elseif key=="links" then ui:ShowSharedLinks()
    elseif key=="popout" then ui:PopOut()
    elseif key=="compact" then ui:CompactChat()
    elseif key=="folders" then ui:Folders()
    elseif key=="saved" then ui:FilteredHistory({messages=true,star=true})
    elseif key=="drafts" then ui:FilteredHistory({drafts=true})
    elseif key=="ignored" then ui:FilteredHistory({ignored=true})
    elseif key=="storage" then ui:ShowStorage()
    elseif key=="profile" then ui:ShowProfile(s.active)
    elseif key=="undo" then ui:UndoClose()
    elseif key=="private" then
        ui:TogglePrivate()
        print(addon,ns.L(s.private and "Private session on" or "Private session off"))
    elseif key=="streamer" or key=="dnd" then
        local option = key=="streamer" and "streamer" or "doNotDisturb"
        if key=="dnd" then ui:SetDnd((s.options.doNotDisturb or ui.dndUntil) and 0 or -1)
        else ui:SetOption(ns.fields[option],not s.options[option]) end
        print(addon,ns.fields[option][2],s.options[option] and ns.L("On") or ns.L("Off"))
    elseif key=="debug" then
        local n, lines = 0,0
        for _,t in pairs(s.threads) do n,lines=n+1,lines+#t.lines end
        local live = ui.channelPane.live
        local native = live:IsVisible() and not ui.opts.streamer and live.ids
            and (" • WoW chat • %d tracked, %d matched"):format(#live.ids,live.matched or 0) or ""
        print(("%s • %d tabs • %d conversations • %d messages • %d unread • chat restricted=%s • combat=%s • private=%s"):format(
            addon,#s.tabs,n,lines,s:Unread(),tostring(ns.Locked()),tostring(not not InCombatLockdown()),tostring(not not s.private)) .. native .. " • " .. ns.StatsText()
            .. (" • %d searches • %d roster scans • %.1f ms last search"):format(ui.searchRuns or 0,ui.rosterScans or 0,ui.searchMs or 0))
    elseif key=="reopen" then
        local t=s:Reopen()
        if t then ui:ShowThread(t) end
    elseif keys[key] then iTellBinding(key)
    else return false end
    return true
end
