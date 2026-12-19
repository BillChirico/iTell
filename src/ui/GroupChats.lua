local _, ns = ...
local UI = ns.UI

local function allowed(ui)
    return not ui.opts.streamer and not ns.Locked()
end

local function current(ui, t)
    return t and t.room and ui.store.threads[t.key] == t and allowed(ui)
end

local function count(map)
    local n = 0
    for _ in pairs(map) do n = n + 1 end
    return n
end

local function status(ui, key, errorText)
    local label = ui.groupPanel.status
    ui:Color(label, errorText and "red" or "soft")
    label:SetText(ns.L(errorText or key))
end

-- Refresh connection hints on transitions only. Roster updates must preserve
-- any more useful validation error or delivery status alongside the input.
local function availability(ui)
    local p = ui.groupPanel
    local available = ns.groupChats:Available(p.battle)
    if p.available == available then return end
    p.available = available
    p.submit:SetEnabled(available)
    p.contacts:SetEnabled(available)
    p.rename:SetEnabled(available)
    p.leave:SetEnabled(available)
    ui:Style(p.submit,available and "accent" or "panel",available and "white" or "soft")
    ui:Style(p.leave,"panel",available and "red" or "soft")
    if not available then
        status(ui,nil,p.battle and "Battle.net group chat is unavailable right now."
            or "Group chat is unavailable right now.")
    elseif p.thread then
        status(ui,"Up to 10 members. Only online members receive new messages.")
    else
        status(ui,p.battle and "Your characters share Battle.net groups and saved messages."
            or "Create a chat, then invite characters who use iTell.")
    end
end

local function network(battle)
    return ns.L(battle and "Battle.net" or "Characters") .. " • "
end

local function entries(ui, t)
    local list = {}
    if t then
        local me = t.room.battle and ns.groupChats:Me(true)
        for key, name in pairs(t.room.members) do
            local owner = name == t.room.owner
            local detail = ns.L(owner and "Owner" or "Member")
            local session = t.room.sessions and t.room.sessions[key]
            if t.room.battle and (not me or me.key~=key) and not ns.BattleGroupOnline(name,session) then
                detail = detail .. " • " .. ns.L("Unavailable")
            end
            list[#list+1] = {key=key, name=name, rank=owner and 1 or 2, detail=detail}
        end
        for key, name in pairs(t.room.pending or {}) do
            local offer = t.room.offers and t.room.offers[key]
            local detail = offer and (offer.joining and "Joining…" or offer.received and "Invitation received"
                or offer.unconfirmed and "Invitation unconfirmed.")
            list[#list+1] = {key=key, name=name, rank=3, offer=offer, detail=ns.L(detail or "Waiting for delivery…")}
        end
    else
        for key, invite in pairs(ns.groupChats.invites) do
            list[#list+1] = {key=key, name=invite.name, rank=1, invite=invite,
                detail=network(invite.battle) .. ns.L("Invited by %s"):format(invite.owner)}
        end
        for key, thread in pairs(ui.store.threads) do
            if thread.room then
                local n = count(thread.room.members)
                list[#list+1] = {key=key, name=thread.name, rank=2, thread=thread,
                    detail=network(thread.room.battle) .. ns.L(n==1 and "%d member • %s" or "%d members • %s"):format(n,thread.room.owner)}
            end
        end
    end
    table.sort(list,function(a,b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        if a.name ~= b.name then return a.name < b.name end
        return a.key < b.key
    end)
    return list
end

local function render(ui)
    local p = ui.groupPanel
    local t = p.thread
    local owner = t and ns.groupChats:IsOwner(t)
    local list = entries(ui,t)
    local last = math.max(0, math.ceil(#list / #p.rows)-1)
    p.page = math.max(0,math.min(p.page,last))
    p.title:SetText(t and t.name or ns.L("Group chats"))
    p.title:SetWidth(t and 184 or 144)
    p.all.caption:SetText(ns.L(t and "All groups" or "Whispers"))
    p.characters:SetShown(not t)
    p.battleNet:SetShown(not t)
    p.characters.check:SetShown(not p.battle)
    p.battleNet.check:SetShown(p.battle)
    ui:Style(p.characters,p.battle and "panel" or "accent",p.battle and "text" or "white")
    ui:Style(p.battleNet,p.battle and "accent" or "panel",p.battle and "white" or "text")
    availability(ui)
    p.rename:SetShown(owner)
    p.open:SetShown(t ~= nil)
    p.leave:SetShown(t ~= nil)
    p.box:SetShown(not t or owner)
    p.submit:SetShown(not t or owner)
    p.contacts:SetShown(owner)
    ui:ResizeEdit(p.box,t and 300 or 343)
    p.contacts.hint = ns.L(p.battle and "Choose a Battle.net friend" or "Choose a character")
    p.box.prompt:SetText(ns.L(not t and "Group name" or p.battle and "BattleTag#1234" or "First Surname"))
    p.submit.caption:SetText(ns.L(t and "Invite" or "Create group"))
    p.ownerHint:SetShown(t and not owner)
    if t and not owner then
        p.ownerHint:SetText(ns.L(ns.groupChats:LocalOnly(t) and "Your current BattleTag is not a member of this group."
            or "The owner can invite members and rename the chat."))
    end
    p.prev:SetShown(p.page > 0)
    p.next:SetShown(p.page < last)
    p.pageLabel:SetText(#list > 0 and ns.L("Page %d of %d"):format(p.page+1,last+1) or "")
    p.empty:SetShown(#list == 0)
    local disclose = p.battle
    for i, row in ipairs(p.rows) do
        local item = list[p.page*#p.rows+i]
        local manage = owner and item and item.offer and item.offer.unconfirmed
        row.item = item
        row:SetShown(item ~= nil)
        row.name:SetWidth(t and not manage and 464 or 258)
        row.name:SetText(item and item.name or "")
        row.detail:SetText(item and item.detail or "")
        row.primary:SetShown(not t or manage)
        row.secondary:SetShown(not t or manage)
        if item and (not t or manage) then
            if item.invite then
                item.invite.alertPending = nil
                if item.invite.battle then disclose = true end
            end
            if not t and row.detail:GetUnboundedStringWidth() > row.detail:GetWidth() then
                local source = item.invite or item.thread.room
                row.detail:SetText(network(source.battle) .. source.owner)
            end
            local accepting = item.invite and item.invite.accepting
            row.primary.caption:SetText(ns.L(manage and "Retry" or accepting and "Joining…"
                or item.invite and "Accept" or "Open chat"))
            row.secondary.caption:SetText(ns.L(manage and "Remove" or item.invite and "Decline" or "Group info"))
            local enabled = not accepting and (not manage or p.available)
            row.primary:SetEnabled(enabled)
            row.secondary:SetEnabled(enabled)
            row.primary.hint = item.name .. "\n" .. item.detail
            row.secondary.hint = row.primary.hint
            ui:Style(row.primary,item.invite and "accent" or "active",item.invite and "white" or "ink")
            ui:Style(row.secondary,"active",manage and "red" or "text")
        end
    end
    -- Status changes (including validation errors) must not hide this notice.
    p.disclosure:SetShown(disclose)
end

function UI:GroupInvitationCount()
    return allowed(self) and count(ns.groupChats.invites) or 0
end

-- Invitations have no unread thread. Use a standalone alert like reminders,
-- even when ordinary whisper toasts are disabled. A deferred alert belongs
-- to its invitation, so review, decline and expiry cancel it automatically.
function UI:CheckGroupInvitations()
    local invites = ns.groupChats.invites
    local pending
    for _, invite in pairs(invites) do
        if invite.alertPending then pending = true break end
    end
    if not pending or not allowed(self) or self:DndLabel() then return end
    local combat = InCombatLockdown()
    if combat and (self.opts.combatAlerts~="normal" or self.opts.toastQuiet) then return end
    if not self:ShowToast(nil,ns.L("Group chat invitation"),false,"groups") then return end
    for _, invite in pairs(invites) do invite.alertPending = nil end
    if not (combat and self.opts.quiet) then self:Sound() end
    if self.opts.flash and FlashClientIcon then pcall(FlashClientIcon) end
end

-- Membership updates can arrive while an invite name is being typed. Refresh
-- only the rows and buttons, without replacing input or opening a conversation.
function UI:RefreshGroupChats(newInvite)
    local p, g = self.groupPanel, ns.groupChats
    if not p then return end
    local visible = allowed(self)
    local n = self:GroupInvitationCount()
    if newInvite and visible and not (InCombatLockdown() and self.opts.combatAlerts=="silent") then
        newInvite.alertPending = true
    end
    self.groupButton:SetShown(visible)
    self.groupBadge:SetShown(n > 0)
    self.groupBadge.label:SetText(n > 9 and "9+" or n)
    self.groupButton.caption:SetText(ns.L("Group chats") .. (n > 0 and " (" .. n .. ")" or ""))
    self.newButton.hint = ns.L(n > 0 and "Group invitation • Open Group chats" or "New whisper")
    for _, toast in ipairs(self.toasts) do
        if toast.kind=="groups" and (n==0 or p:IsVisible() and not p.thread) then self:ExpireAlert(toast) end
    end
    if p:IsVisible() then
        if not visible then self:NewChat(false)
        elseif p.thread and not current(self,p.thread) then self:GroupChats()
        else
            if p.waiting and (g.invites[p.waiting.key] ~= p.waiting or not p.waiting.accepting) then
                local key = p.waiting.key
                status(self,self.store.threads[key] and "Joined group chat."
                    or g.invites[key] and g.invites[key] ~= p.waiting and "New invitation. Review it before accepting."
                    or g.invites[key] == p.waiting and "Invitation unconfirmed." or "Invitation removed.")
                p.waiting = nil
            end
            render(self)
        end
    end
    if self.notifications:IsVisible() then self:RefreshNotifications() end
    if newInvite then self:CheckGroupInvitations() end
end

function UI:GroupChats(t)
    if not allowed(self) or t and not current(self,t) then return end
    local p = self.groupPanel
    p.thread, p.page, p.waiting = t, 0, nil
    p.battle, p.available = t and t.room.battle or false, nil
    p.confirm:Hide()
    p.box:SetText("")
    self:Panel(p)
    self:RefreshGroupChats()
end

local function choose(ui,row,primary)
    local item, g = row.item, ns.groupChats
    local pressed = row.pressed
    row.pressed = nil
    if not item or not row:IsVisible() or not allowed(ui) then return end
    local t, invite, offer = item.thread, item.invite, item.offer
    if pressed and pressed ~= (t or invite or offer) then return end
    if offer then
        local action = primary and g.RetryInvite or g.CancelInvite
        local _, reason = action(g,ui.groupPanel.thread,item.key,offer)
        status(ui,primary and "Check the member list for delivery." or "Invitation removed.",reason)
    elseif current(ui,t) then
        if primary then ui:ShowThread(t,true) else ui:GroupChats(t) end
    elseif invite and g.invites[item.key] == invite and not invite.accepting then
        local action = primary and g.Accept or g.Decline
        local ok, reason = action(g,invite)
        status(ui,primary and "Waiting for the owner…" or "Invitation declined.",reason)
        if ok then
            ui.groupPanel.waiting = primary and invite or nil
            ui:RefreshGroupChats()
        end
    end
end

-- Keep full BattleTags, including the discriminator. Choosing a contact fills
-- the field for review before sending an invitation.
local function pickContact(ui,button)
    local p = ui.groupPanel
    local t = p.thread
    if not current(ui,t) or not ns.groupChats:IsOwner(t) then return end
    local names, seen = {}, {}
    local function add(peer)
        if not peer or peer.room then return end
        local member = ns.GroupPeer(peer.tag or peer.name,p.battle)
        if not member or member.key ~= peer.key then return end
        local key = member.key
        local thread = ui.store.threads[key]
        if seen[key] or t.room.members[key] or t.room.pending[key]
            or thread and (thread.ignored or thread.request) then return end
        seen[key] = true
        names[#names+1] = member.name
    end
    if not p.battle then add(ns.Character(ns.TargetName())) end
    for _,thread in pairs(ui.store.threads) do add(thread) end
    for _,entry in pairs(ui:Directory()) do add(entry.peer) end
    table.sort(names)
    MenuUtil.CreateContextMenu(button,function(_,root)
        root:CreateTitle(#names>0 and button.hint or ns.L("No contacts found"))
        if root.SetScrollMode then root:SetScrollMode(360) end
        for _,name in ipairs(names) do
            root:CreateButton(name,function()
                if p:IsVisible() and t==p.thread and current(ui,t) and ns.groupChats:IsOwner(t) then
                    p.box:SetText(name)
                end
            end)
        end
    end)
end

function UI:BuildGroupChats()
    local p = self:Frame(self.frame,0,44,520,354)
    self.groupPanel = p
    p:Hide()
    self.groupBadge = self:Frame(self.newButton,20,-2,18,18)
    self:Round(self.groupBadge,0,0,18,18,8,"badge")
    self.groupBadge.label = self:Text(self.groupBadge,0,0,18,18,"",11,"badgeText","CENTER",true)
    self.groupBadge:Hide()

    p.all = self:Button(p,16,7,101,30,"",function()
        if p.thread then self:GroupChats() else self:NewChat(false) end
    end)
    p.title = self:Text(p,127,7,184,30,"",16,"text","LEFT",true)
    local function selectNetwork(battle)
        if p.thread or not allowed(self) then return end
        p.battle, p.available = battle, nil
        render(self)
    end
    p.characters = self:Button(p,277,7,119,30,"Characters",function() selectNetwork(false) end,
        "Create a character group")
    p.battleNet = self:Button(p,402,7,102,30,"Battle.net",function() selectNetwork(true) end,
        "Create a Battle.net group")
    for _,button in ipairs({p.characters,p.battleNet}) do
        button.check = self:Icon(button,6,8,14,"Check","white")
        button.caption:ClearAllPoints()
        button.caption:SetPoint("TOPLEFT",button,"TOPLEFT",22,0)
        button.caption:SetWidth(button:GetWidth()-28)
    end
    p.rename = self:Button(p,316,7,80,30,"Rename",function()
        local t, g = p.thread, ns.groupChats
        if not current(self,t) or not g:IsOwner(t) then return end
        self:EditValue(ns.L("Rename group chat"),t.name,function(value)
            if not p:IsVisible() or t ~= p.thread or not current(self,t) or not g:IsOwner(t) then return end
            local ok, reason = g:Rename(t,value)
            if not ok then return ns.L(reason) end
            self:RefreshGroupChats()
        end)
    end)
    p.open = self:Button(p,402,7,102,30,"Open chat",function()
        if current(self,p.thread) then self:ShowThread(p.thread,true) end
    end)
    self:Style(p.open,"active","ink")

    local function submit()
        if not p.box:IsVisible() or not p.submit:IsEnabled() or not allowed(self) then return end
        local g, t, value = ns.groupChats, p.thread, p.box:GetText()
        if t then
            if not current(self,t) or not g:IsOwner(t) then return end
            local ok, reason = g:Invite(t,value)
            if ok then
                p.box:SetText("")
                self:RefreshGroupChats()
            end
            status(self,"Check the member list for delivery.",reason)
        else
            local thread, reason = g:Create(value,p.battle)
            if not thread then status(self,nil,reason) return end
            self:GroupChats(thread)
            p.box:SetFocus()
        end
    end
    p.box = self:Edit(p,16,46,343,35,"",255)
    p.box:SetScript("OnEnterPressed",submit)
    p.contacts = self:Button(p,322,46,37,35,"",function(b) pickContact(self,b) end,"Choose a character","Contacts")
    p.submit = self:Button(p,367,46,137,35,"",submit)
    p.ownerHint = self:Text(p,16,46,488,35,"The owner can invite members and rename the chat.",13,"text","CENTER")
    p.status = self:Text(p,16,84,488,20,"",12,"soft","CENTER")
    p.disclosure = self:Text(p,16,104,488,20,
        "Battle.net groups show your full BattleTag. All members should be friends.",12,"ink","CENTER")

    p.empty = self:Text(p,16,152,488,70,"No group chats or invitations yet.",14,"soft","CENTER")
    p.rows = {}
    for i=1,4 do
        local row = self:Frame(p,16,128+(i-1)*45,488,41)
        self:Round(row,0,0,488,41,9,"panel")
        row.name = self:Text(row,12,1,258,21,"",13,"text","LEFT",true)
        row.detail = self:Text(row,12,21,258,19,"",12,"soft")
        row.primary = self:Button(row,278,5,100,31,"",function() choose(self,row,true) end)
        row.secondary = self:Button(row,382,5,100,31,"",function() choose(self,row,false) end)
        -- An invitation or decline can move another row under a click.
        local function remember()
            row.pressed = row.item and (row.item.thread or row.item.invite or row.item.offer)
        end
        row.primary:SetScript("OnMouseDown",remember)
        row.secondary:SetScript("OnMouseDown",remember)
        p.rows[i] = row
    end

    local function turn(d)
        if allowed(self) and not p.confirm:IsShown() then p.page=p.page+d render(self) end
    end
    p.prev = self:Button(p,16,312,34,30,"",function() turn(-1) end,"Previous","Left")
    p.pageLabel = self:Text(p,54,312,137,30,"",12,"soft","CENTER")
    p.next = self:Button(p,195,312,34,30,"",function() turn(1) end,"Next","Right")
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel",function(_,d) turn(-d) end)

    local box = self:Frame(p,0,42,520,312)
    p.confirm = box
    box:SetFrameLevel((p.GetFrameLevel and p:GetFrameLevel() or 0)+20)
    box:EnableMouse(true)
    self:Round(box,16,4,488,292,14,"panel")
    self:Text(box,26,40,468,30,"Leave group chat?",16,"text","CENTER",true)
    p.leaveNotice = self:Text(box,26,86,468,24,"",13,"red","CENTER")
    self:Text(box,26,114,468,24,"You will need a new invitation to rejoin.",13,"soft","CENTER")
    p.transfer = self:Text(box,26,142,468,24,"Ownership passes to another member.",13,"soft","CENTER")
    p.cancel = self:Button(box,101,202,150,32,"Cancel",function() box:Hide() end)
    self:Style(p.cancel,"active","text")
    p.confirmLeave = self:Button(box,269,202,150,32,"Leave group chat",function()
        local t = p.thread
        if not box:IsVisible() or not current(self,t) then return end
        local ok, reason = ns.groupChats:Leave(t)
        box:Hide()
        if ok then self:GroupChats() else status(self,nil,reason) end
    end)
    self:Style(p.confirmLeave,"active","red")
    p.leave = self:Button(p,344,312,160,30,"Leave group chat",function()
        local t = p.thread
        if not current(self,t) then return end
        p.box:ClearFocus()
        local localOnly = ns.groupChats:LocalOnly(t)
        p.leaveNotice:SetText(ns.L(t.room.battle and "Leaving removes this chat and history for all your characters."
            or "Leaving removes this chat, local history and draft."))
        p.transfer:SetText(ns.L(localOnly and "Only your local copy will be removed." or "Ownership passes to another member."))
        p.transfer:SetShown(localOnly or ns.groupChats:IsOwner(t) and count(t.room.members)>1)
        box:Show()
    end)
    p:SetScript("OnHide",function()
        p.box:ClearFocus()
        p.box:SetText("")
        p.title:SetText("")
        for _,row in ipairs(p.rows) do
            row.item, row.pressed, row.primary.hint, row.secondary.hint = nil,nil,nil,nil
            row.name:SetText("")
            row.detail:SetText("")
        end
        p.thread, p.waiting = nil, nil
        box:Hide()
    end)
end
