local addon, ns = ...
local keys = {
    toggle="Open or minimize iTell",reply="Reply to last whisper",unread="Next unread conversation",
    next="Next conversation",previous="Previous conversation",close="Close current conversation",
    find="Find in conversation",new="Start a whisper",
}
for key,label in pairs(keys) do _G["BINDING_NAME_ITELL_"..key:upper()] = ns.L(label) end

function iTellBinding(key)
    local ui, s = ns.ui, ns.store
    if not ui or ui.editor:IsVisible() then return end
    local t = s.active
    if key=="toggle" then SlashCmdList.ITELL("")
    elseif key=="new" then ui:NewChat(true)
    elseif key=="reply" and s.lastSender and s.threads[s.lastSender.key]==s.lastSender then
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

function ns.Command(key,ui)
    local s = ui.store
    if key=="alerts" then ui:ShowNotifications()
    elseif key=="private" then
        s:SetPrivate(not s.private)
        ui:UpdateComposer()
        ui:ApplyAlerts()
        if ui.history:IsVisible() then ui:Results() end
        print(addon,ns.L(s.private and "Private session on" or "Private session off"))
    elseif key=="streamer" or key=="dnd" then
        local option = key=="streamer" and "streamer" or "doNotDisturb"
        ui:SetOption(ns.fields[option],not s.options[option])
        print(addon,ns.fields[option][2],s.options[option] and ns.L("On") or ns.L("Off"))
    elseif key=="debug" then
        local n, lines = 0,0
        for _,t in pairs(s.threads) do n,lines=n+1,lines+#t.lines end
        print(("%s • %d tabs • %d conversations • %d messages • %d unread • chat restricted=%s • combat=%s • private=%s"):format(
            addon,#s.tabs,n,lines,s:Unread(),tostring(ns.Locked()),tostring(not not InCombatLockdown()),tostring(not not s.private)))
    elseif key=="reopen" then
        local t=s:Reopen()
        if t then ui:ShowThread(t) end
    elseif keys[key] then iTellBinding(key)
    else return false end
    return true
end
