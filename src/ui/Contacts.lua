local _, ns = ...
local UI, read, public = ns.UI, ns.Read, ns.Public

local function availability(online, busy, afk)
    if online == false then return "Offline" end
    if busy then return "Busy" end
    if afk then return "Away" end
    if online then return "Online" end
end

local function localizedToken(names, value)
    if names then
        for token, name in pairs(names) do
            if value == name then return token end
        end
    end
end

function ns.ClassColor(token)
    if not token then return end
    local color = (RAID_CLASS_COLORS and RAID_CLASS_COLORS[token])
        or read(C_ClassColor and C_ClassColor.GetClassColor, token)
    if type(color) == "table" and type(public(color.r)) == "number" and type(public(color.g)) == "number"
        and type(public(color.b)) == "number" then return color end
end

-- Some rosters provide just a display name, even on an English client.
local function classToken(value)
    if type(public(value)) ~= "string" or value == "" then return end
    local key = value:upper():gsub("%s+", "")
    if (CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[key]) or ns.ClassColor(key) then return key end
    return localizedToken(LOCALIZED_CLASS_NAMES_MALE, value) or localizedToken(LOCALIZED_CLASS_NAMES_FEMALE, value)
end

function ns.PlayerClass(guid)
    if not GetPlayerInfoByGUID or type(public(guid)) ~= "string" or not guid:match("^Player%-") then return end
    local ok, name, token = pcall(GetPlayerInfoByGUID, guid)
    if ok then return classToken(token) or classToken(name) end
end

local function rosterClass(info)
    local name = public(info.className) or public(info.classLocalized) or public(info.class)
    local token = classToken(info.classTag) or classToken(info.classFileName)
        or classToken(info.classFile) or classToken(info.classToken) or classToken(name)
    local id = public(info.classID)
    if not token and type(id) == "number" then
        local class = read(C_CreatureInfo and C_CreatureInfo.GetClassInfo, id)
        if type(class) == "table" then token = classToken(class.classFile) end
    end
    return name, token or ns.PlayerClass(public(info.playerGuid) or public(info.guid))
end

-- Client-only directory. Never read accountName or write social metadata into
-- history. Rebuild on roster changes and validate the recipient again at send.
local function directory(source)
    local list = {}
    local function contact(peer, source, status, level, class, token, area)
        if not peer then return end
        local entry = list[peer.key] or {peer=peer}
        list[peer.key] = entry
        entry[source] = true
        entry.status = status or entry.status
        if status ~= "Offline" then
            entry.level = public(level) or entry.level
            entry.class = public(class) or entry.class
            entry.token = public(token) or entry.token
            entry.area = public(area) or entry.area
        end
        return entry
    end
    if source=="guild" then
        for i = 1, read(GetNumGuildMembers) or 0 do
            local ok, name, _, _, level, class, zone, _, _, online, _, token = pcall(GetGuildRosterInfo, i)
            if ok then
                local entry = contact(ns.Character(name), "Guild", availability(public(online)), level, class, token, zone)
                if entry then entry.guild = read(GetGuildInfo, "player") end
            end
        end
    end
    if source=="friends" then
        for i = 1, read(C_FriendList and C_FriendList.GetNumFriends) or 0 do
            local f = read(C_FriendList.GetFriendInfoByIndex, i)
            if type(f) == "table" then
                local connected = public(f.connected)
                local status = availability(connected, public(f.dnd), public(f.afk))
                local class, token
                if connected ~= false then class, token = rosterClass(f) end
                contact(ns.Character(f.name), connected and "Friends" or "offlineFriend", status, f.level,
                    class, token, f.area)
            end
        end
    end
    if source=="bnet" then
        for i = 1, read(BNGetNumFriends) or 0 do
            local f = read(C_BattleNet and C_BattleNet.GetFriendAccountInfo, i)
            if type(f) == "table" and type(public(f.battleTag)) == "string" then
                local game = public(f.gameAccountInfo) or {}
                if type(game) ~= "table" then game = {} end
                local peer = ns.BattlePeer(f.bnetAccountID, f.battleTag)
                local status = availability(public(game.isOnline), public(f.isDND) or public(game.isGameBusy),
                    public(f.isAFK) or public(game.isGameAFK))
                local program = public(game.clientProgram)
                local class, token
                if peer and status ~= "Offline" and (not program or program == (BNET_CLIENT_WOW or "WoW")) then
                    class, token = rosterClass(game)
                end
                local entry = contact(peer, "Battle.net", status, game.characterLevel, class, token, game.areaName)
                if entry and status ~= "Offline" then entry.game = public(game.clientProgram) end
            end
        end
    end
    if source=="group" then
        local raid = read(IsInRaid)
        for i = 1, read(GetNumGroupMembers) or 0 do
            local unit = (raid and "raid" or "party") .. i
            local peer = ns.Character(ns.UnitName(unit))
            if peer then
                local ok, class, token = pcall(UnitClass, unit)
                if not ok then class, token = nil, nil end
                local status = availability(read(UnitIsConnected, unit), read(UnitIsDND, unit), read(UnitIsAFK, unit))
                local entry = contact(peer, "Group", status, read(UnitLevel, unit), class, token)
                entry.unit = unit
                entry.guild = read(GetGuildInfo, unit) or entry.guild
            end
        end
    end
    return list
end

function UI:Directory()
    if ns.Locked() then return {} end
    if not self.contacts then
        self.rosters=self.rosters or {}
        local list={}
        for _,source in ipairs({"guild","friends","bnet","group"}) do
            if not self.rosters[source] then
                self.rosters[source]=directory(source)
                self.rosterScans=(self.rosterScans or 0)+1
            end
            for key,entry in pairs(self.rosters[source]) do
                local combined=list[key] or {}
                for k,v in pairs(entry) do combined[k]=v end
                list[key]=combined
            end
        end
        self.contacts=list
    end
    return self.contacts
end

function UI:ContactUnit(t)
    local info = self:Directory()[t.key]
    if info and info.unit then
        local current = ns.Character(ns.UnitName(info.unit))
        if current and current.key == t.key then return info.unit end
    end
end

function UI:RefreshContacts(event)
    local before=self.contacts
    local source=event and (event:find("^BN_") and "bnet" or event=="FRIENDLIST_UPDATE" and "friends"
        or event=="GROUP_ROSTER_UPDATE" and "group" or event=="GUILD_ROSTER_UPDATE" and "guild")
    if self.rosters and source then self.rosters[source]=nil else self.rosters=nil end
    self.contacts=nil
    if self.opts.favoriteOnline and not ns.Locked() then
        local after=self:Directory()
        for key,t in pairs(self.store.threads) do
            local old,new=before and before[key],after[key]
            if t.favorite and not t.ignored and old and old.status=="Offline" and new and new.status
                and new.status~="Offline" then self:FavoriteOnline(t) end
        end
    end
    if self.profile then self:RefreshProfile() end
    if self.compose:IsVisible() then self:ContactResults() end
    if self.chat:IsVisible() then
        self:UpdateTabs()
        if self.store.active then self:UpdateRecipient(self.store.active) end
    elseif self.side:IsVisible() then
        self:RefreshSidebar()
    end
end

local detailKeys = {{"class", "showClass"}, {"area", "showZone"}, {"guild", "showGuild"}, {"game", "showGame"}}
function UI:ContactHint(t)
    if self.opts.streamer or not self:Reveal(t) then return "" end
    if t.room then
        local n = 0
        for _ in pairs(t.room.members) do n=n+1 end
        return ns.L(n==1 and "Group chat • %d member" or "Group chat • %d members"):format(n)
    end
    local info = self:Directory()[t.key]
    if not info then return "" end
    local parts = {}
    if self.opts.showStatus and info.status then parts[1] = ns.L(info.status) end
    if self.opts.showLevel and tonumber(info.level) and tonumber(info.level) > 0 then
        parts[#parts+1] = ns.L("Level") .. " " .. info.level
    end
    for _, field in ipairs(detailKeys) do
        local value = info[field[1]]
        if self.opts[field[2]] and type(value) == "string" and value ~= "" then parts[#parts+1] = value end
    end
    return table.concat(parts, " • ")
end

ns.statusColors = {Online="71d691", Away="ffc359", Busy="ff9292", Offline="a4adbe"}
function UI:ClassToken(info, thread)
    if self.opts.streamer or ns.Locked() then return end
    return (info and (classToken(info.token) or classToken(info.class))) or (thread and thread.whisperClass)
end

function UI:StyleContact(t, label, sidebar, hasAvatar)
    if self.opts.streamer or not self:Reveal(t) then return end
    if t.room then
        if hasAvatar then return end
        label:SetText("|TInterface\\AddOns\\iTell\\media\\textures\\Contacts.tga:14:14|t " .. label:GetText())
        return
    end
    local info = self:Directory()[t.key]
    local token = self:ClassToken(info, t)
    if not self.opts.highContrast and (self.opts.classColor or sidebar and self.opts.classAccent) then
        local color = ns.ClassColor(token)
        if color then label:SetTextColor(color.r, color.g, color.b) end
    end
    self:ContactColor(t,label)
    if hasAvatar then return end
    local icons = token and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[token]
    if self.opts.classIcon and icons then
        local icon = ("|TInterface\\TargetingFrame\\UI-Classes-Circles:13:13:0:0:256:256:%d:%d:%d:%d|t "):format(
            icons[1]*256, icons[2]*256, icons[3]*256, icons[4]*256)
        label:SetText(icon .. label:GetText())
    end
    local statusColor = info and ns.statusColors[info.status]
    if self.opts.showStatus and statusColor then
        label:SetText("|cff" .. statusColor .. "•|r " .. label:GetText())
    end
end

local function open(ui, peer)
    if ns.Locked() then ui:NewChat(true, "Chat is restricted right now.") return end
    local thread = ui.store:Open(peer)
    if peer.tag then thread.name, thread.tag = peer.name, peer.tag end
    ui:ShowThread(thread, true)
    ui.nameBox:SetText("")
end

function UI:NewChat(focus, reason)
    -- Closing the last tab lands here without going through UpdateTabs.
    self:SyncPopouts()
    self:Panel(self.compose)
    self.groupButton:SetShown(not self.opts.streamer and not ns.Locked())
    self.invalid:SetText(ns.L(reason or ""))
    self.switching,self.contacts,self.rosters,self.contactSource = nil,nil,nil,"Recent"
    self:ContactResults(0)
    if focus then self.nameBox:SetFocus() end
end

function UI:Start(name)
    if type(public(name)) == "string" and name:find("#", 1, true) then
        local entry = self:Directory()["bn:" .. name:lower()]
        if entry then open(self, entry.peer) return end
    end
    local peer, why = ns.Character(name)
    if not peer then self:NewChat(true, why) return end
    open(self, peer)
end

local sources = {"Recent", "Favorites", "Friends", "Battle.net", "Guild", "Group"}
function UI:ContactResults(page)
    local source, query = self.contactSource, self.nameBox:GetText():lower()
    local entries, seen = {}, {}
    local function add(peer)
        local t = self.store.threads[peer.key] or peer
        if t.room and not self.switching then return end
        if not seen[t.key] and (query == "" or self:Label(t):lower():find(query, 1, true)
            or not self.opts.streamer and (t.tag or t.name):lower():find(query, 1, true)) then
            seen[t.key] = true
            entries[#entries+1] = {peer=peer, t=t}
        end
    end
    self.compose.selectedRow=nil
    if source == "Recent" or source == "Favorites" or source=="Frequent" then
        for _, t in pairs(self.store.threads) do
            if source == "Recent" or source=="Frequent" and #t.lines>0 or source=="Favorites" and t.favorite then add(t) end
        end
    end
    for _, info in pairs(self:Directory()) do
        if info[source] or not self.switching and source == "Recent" and query ~= "" and self.opts.completeNames then add(info.peer) end
    end
    table.sort(entries, function(a, b)
        if source=="Frequent" and #a.t.lines~=#b.t.lines then return #a.t.lines>#b.t.lines end
        if (source == "Recent" or source=="Frequent") and (a.t.serial or 0) ~= (b.t.serial or 0) then
            return (a.t.serial or 0) > (b.t.serial or 0)
        end
        return a.t.key < b.t.key
    end)
    for key, button in pairs(self.sources) do
        self:Style(button, key == source and "accent" or "panel", key == source and "white" or "text")
    end
    local last = math.max(0, math.ceil(#entries/5)-1)
    self.contactPage = math.max(0, math.min(last, page or self.contactPage or 0))
    self.prevContact:SetShown(self.contactPage > 0)
    self.nextContact:SetShown(self.contactPage < last)
    self.contactCount:SetText(#entries > 0 and ("%d / %d"):format(self.contactPage+1, last+1) or ns.L("No contacts found"))
    for i, row in ipairs(self.contactRows) do
        local entry = entries[5*self.contactPage+i]
        row:SetShown(entry ~= nil)
        row.peer = entry and entry.peer
        if entry then
            local t = entry.t
            row.hint = self:ContactHint(t)
            row.caption:SetText(self:Label(t))
            self:Style(row,"panel","text")
            self:StyleContact(t, row.caption)
            row.detail:SetText(row.hint)
        end
    end
end

function UI:BuildCompose()
    local p = self.compose
    self:Icon(p, 15, 5, 32, "Logo", "white")
    self:Text(p, 56, 6, 119, 30, "New whisper", 16)
    self.target = self:Button(p, 178, 7, 147, 28, "Use current target", function()
        local name = ns.TargetName()
        if name then self:Start(name) else self.invalid:SetText(ns.L("Select a player with an available name.")) end
    end)
    self:Button(p, 330, 7, 32, 28, "", function() self:ShowHistory() end,"Search history","History")
    self.groupButton = self:Button(p, 367, 7, 137, 28, "Group chats", function() self:GroupChats() end)
    self:Style(self.groupButton,"active","ink")
    self.nameBox = self:Edit(p, 16, 44, 368, 35, "First Surname or find a contact", 100)
    local function start()
        if self.switching then
            local peer=self.contactRows[1].peer
            if peer then open(self,peer) end
        else self:Start(self.nameBox:GetText()) end
    end
    self.nameBox:SetScript("OnEnterPressed", start)
    self.nameBox:SetScript("OnTabPressed", function()
        local peer = self.contactRows[1].peer
        if peer and self.opts.completeNames and self.nameBox:GetText() ~= "" then open(self, peer) end
    end)
    self.nameBox.changed = function()
        if self.compose:IsVisible() then self.invalid:SetText("") self:ContactResults(0) end
    end
    self.invalid = self:Text(p, 16, 80, 488, 20, "", 12, "red", "CENTER")
    self:Style(self:Button(p, 392, 44, 112, 35, "Open chat", start), "accent", "white")
    self.sources, self.contactSource = {}, "Recent"
    for i, key in ipairs(sources) do
        self.sources[key] = self:Button(p, 16+(i-1)*82, 103, 78, 26, key, function()
            self.contactSource = key
            self:ContactResults(0)
        end)
    end
    self.contactRows = {}
    for i = 1, 5 do
        local row = self:Button(p, 16, 135+(i-1)*36, 488, 32, "", function(button)
            if button.peer then open(self, button.peer) end
        end)
        self:Font(row.caption,13,true,"contact")
        row.caption:ClearAllPoints()
        row.caption:SetPoint("LEFT", row, "LEFT", 10, 0)
        row.caption:SetWidth(220)
        row.caption:SetJustifyH("LEFT")
        row.detail = self:Text(row, 234, 0, 244, 32, "", 11, "soft", "RIGHT")
        self.contactRows[i] = row
    end
    self.contactCount = self:Text(p, 100, 316, 320, 30, "", 12, "soft", "CENTER")
    local function turn(delta) self:ContactResults(self.contactPage + delta) end
    self.prevContact = self:Button(p, 16, 317, 32, 28, "", function() turn(-1) end, "Previous contacts", "Left")
    self.nextContact = self:Button(p, 472, 317, 32, 28, "", function() turn(1) end, "Next contacts", "Right")
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, d) turn(-d) end)
    self:HookContacts()
end

function UI:ContactMenu(t, root)
    if self.opts.streamer or t.room then return end
    if t.request then
        root:CreateButton(ns.L("Accept request"), function() self:AcceptRequest(t) end)
    end
    if t.tag or ns.Locked() then return end
    local function action(option, title, fn)
        if not self.opts[option] or not fn then return end
        root:CreateButton(ns.L(title), function()
            if self.store.threads[t.key] ~= t or self.opts.streamer or not self.opts[option] or ns.Locked() then return end
            local peer = ns.Character(t.name)
            if peer and peer.key == t.key then pcall(fn, peer.name) end
        end)
    end
    action("showGroupInvite", "Invite to group", (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit)
    action("socialActions", "Add friend", (C_FriendList and C_FriendList.AddFriend) or AddFriend)
    action("socialActions", "Ignore player", (C_FriendList and C_FriendList.AddIgnore) or AddIgnore)
end

local function menuPeer(context, battleNet)
    if issecretvalue and (issecretvalue(context.bnetAccountID) or issecretvalue(context.accountID)) then return end
    local id = public(context.bnetAccountID) or public(context.accountID)
    if id then return ns.BattlePeer(id) end
    if battleNet or public(context.isBNet) then return end
    local unit = public(context.unit)
    if unit then return ns.Character(ns.UnitName(unit)) end
    return ns.Character(public(context.name))
end

local function startWhisper(ui, box)
    if not ui.opts.startWhispers or ui.opts.streamer or ns.Locked() or ui.editor:IsShown()
        or read(ChatFrameUtil.GetActiveWindow) ~= box or not read(box.HasFocus, box) then return end
    local kind, target = read(box.GetChatType, box), read(box.GetTellTarget, box)
    if type(target) ~= "string" or target == "" then return end
    local peer
    if kind == "WHISPER" then
        peer = ns.Character(target)
    elseif kind == "BN_WHISPER" then
        peer = ns.BattlePeer(read(BNet_GetBNetIDAccount, target))
    end
    if not peer then return end
    local t = ui.store.threads[peer.key]
    if t and (t.request or t.ignored) then return end

    -- A sticky whisper may still have the previous target while a new
    -- command is incomplete. Never move that command or overwrite a draft.
    local text = read(box.GetText, box)
    if type(text) ~= "string" or #text > 1024 or text:sub(1,1) == "/"
        or text:find("|Hcensoredmessage:", 1, true) then return end
    if text ~= "" and t and ui.store:HasDraft(t) then return end
    if not pcall(box.ClearChat, box) then return end
    open(ui, peer)
    if text ~= "" then ui:InsertDraft(text) end
end

-- Menus, autocomplete, /w and replies converge on the native header once
-- WoW has resolved the recipient. Watch each edit box on its first use.
local function hookWhispers(ui)
    if not ChatFrameUtil or not ChatFrameUtil.ActivateChat or not C_Timer or not C_Timer.After then return end
    local hooked = {}
    pcall(hooksecurefunc, ChatFrameUtil, "ActivateChat", function(box)
        if not box or hooked[box] or box.isGM or not box.UpdateHeader or not box.ClearChat then return end
        local pending
        local function finish()
            pending = nil
            if box.setText ~= 1 then startWhisper(ui, box) end
        end
        local function check()
            if pending or not ui.opts.startWhispers or ui.opts.streamer or ns.Locked() then return end
            local kind = read(box.GetChatType, box)
            if kind ~= "WHISPER" and kind ~= "BN_WHISPER" then return end
            pending = true
            C_Timer.After(0, function()
                -- OpenChat can defer filling the text until the next OnUpdate.
                if box.setText == 1 then C_Timer.After(0, finish) else finish() end
            end)
        end
        hooked[box] = pcall(hooksecurefunc, box, "UpdateHeader", check)
        check()
    end)
end

function UI:HookContacts()
    -- Install hooks only once and gate each callback on its own live toggle.
    if Menu and Menu.ModifyMenu then
        local function add(root, context, battleNet)
            if not self.opts.socialMenus or ns.Locked() or type(public(context)) ~= "table" then return end
            local peer = menuPeer(context, battleNet)
            if not peer then return end
            root:CreateButton(ns.L("Open in iTell"), function()
                if self.opts.socialMenus then open(self, peer) end
            end)
        end
        for _, tag in ipairs({"PLAYER", "PARTY", "RAID_PLAYER", "FRIEND", "BN_FRIEND", "GUILD"}) do
            pcall(Menu.ModifyMenu, "MENU_UNIT_" .. tag, function(_, root, context)
                add(root, context, tag == "BN_FRIEND")
            end)
        end
    end
    if not hooksecurefunc then return end
    hookWhispers(self)
    if SetItemRef then
        pcall(hooksecurefunc, "SetItemRef", function(link, _, mouse)
            local modifier = self.opts.nameClick
            if modifier == "off" or mouse ~= "LeftButton" or ns.Locked() or type(public(link)) ~= "string" then return end
            local keys = {alt=IsAltKeyDown, ctrl=IsControlKeyDown, shift=IsShiftKeyDown}
            if not read(keys[modifier]) then return end
            local peer = ns.Character(link:match("^player:([^:]+)"))
            if peer then open(self, peer) end
        end)
    end
    local function insert(link)
        local win = self:FocusedPopout()
        local channel = self.channelPane.input:IsVisible() and self.channelPane.input:HasFocus()
        if not self.opts.insertLinks or (not win and not channel and (not self.input:IsVisible() or not self.input:HasFocus()))
            or ns.Locked() or read(ChatFrameUtil and ChatFrameUtil.GetActiveWindow or ChatEdit_GetActiveWindow) then return end
        if IsModifiedClick then
            if not read(IsModifiedClick, "CHATLINK") then return end
        elseif not read(IsShiftKeyDown) then
            return
        end
        if type(public(link)) ~= "string" or not link:find("|H", 1, true)
            or link:find("|Hcensoredmessage:", 1, true) then return end
        if win then
            if #win.input:GetText()+#link>1024 then
                win.failure="Draft too long to insert."
                self:SyncPopouts()
                return
            end
            win.inserting = true
            if win.input.Insert then win.input:Insert(link) else win.input:SetText(win.input:GetText()..link) end
            win.inserting = nil
        elseif channel then self:InsertChannelLink(link)
        else self:InsertDraft(link) end
    end
    if ChatFrameUtil and ChatFrameUtil.InsertLink then
        pcall(hooksecurefunc, ChatFrameUtil, "InsertLink", insert)
    elseif ChatEdit_InsertLink then
        pcall(hooksecurefunc, "ChatEdit_InsertLink", insert)
    end
end
