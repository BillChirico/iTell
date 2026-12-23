local _, ns = ...
local UI = ns.UI

function UI:ClassAccent(t)
    if not t or self.opts.streamer or not self.opts.classAccent or self.opts.highContrast then return end
    local info=self:Directory()[t.key]
    return ns.ClassColor(self:ClassToken(info,t))
end

function UI:AccentFrame()
    local color=self.chat:IsVisible() and self:ClassAccent(self.store.active)
    if color then
        for _,part in ipairs(self.border.parts) do part:SetVertexColor(color.r,color.g,color.b) end
    elseif self.accentedFrame then
        self:Color(self.border,"edge")
    end
    self.accentedFrame=color
end

function UI:ContactColor(t,label,header)
    if self.opts.streamer or self.opts.highContrast then return end
    if t.color then
        local r,g,b=t.color:match("^(%x%x)(%x%x)(%x%x)$")
        if r then label:SetTextColor(tonumber(r,16)/255,tonumber(g,16)/255,tonumber(b,16)/255) end
    elseif header and self.opts.classAccent then
        local color=self:ClassAccent(t)
        if color then label:SetTextColor(color.r,color.g,color.b) end
    end
end

function UI:ConcealWorkspace()
    self.side.activeFolder = nil
    self.side.folder:SetShown(false)
    self.side.filterLabel:SetText("")
    self.side.folder.hint = nil
    self.side.cancelDrag()
    self.side.search:SetText("")
    self.noticeSearch:SetText("")
    if self.storage:IsVisible() then self:ShowStorage(self.storage.target) end
    if self.profile:IsVisible() then self:ShowNotifications() end
    self.profile.notes:SetText("")
    self:RefreshSidebar()
end

-- Contact groups remain the source of membership. Keep only explicitly
-- created folders and folder preferences in this per-character directory.
local function validFolder(name)
    return type(name)=="string" and #name<=32 and name:find("%S") and not name:find("[|%c]")
end

local function loadFolders(db)
    local folders = {}
    for name, data in pairs(type(db.folders)=="table" and db.folders or {}) do
        if validFolder(name) and type(data)=="table" then
            local color = type(data.color)=="string" and data.color:match("^%x%x%x%x%x%x$")
            folders[name] = {quiet=data.quiet==true or nil, color=color or nil}
        end
    end
    db.folders = folders
end

function UI:FolderMuted(t)
    local folder = t and self.store.db.folders[t.group]
    return folder and folder.quiet
end

function UI:FolderList()
    local names, counts = {}, {}
    if self.opts.streamer then return names, counts end
    for name in pairs(self.store.db.folders) do counts[name] = 0 end
    for _, t in pairs(self.store.threads) do
        if t.group and not t.request then counts[t.group] = (counts[t.group] or 0) + t.unread end
    end
    for name in pairs(counts) do names[#names+1] = name end
    table.sort(names)
    return names, counts
end

function UI:FolderLabel(name)
    if self.opts.streamer then return "" end
    local data = self.store.db.folders[name]
    if data and data.color and not self.opts.highContrast then
        return "|cff" .. data.color .. name .. "|r"
    end
    return name
end

function UI:AssignFolder(t, name)
    if self.opts.streamer or self.store.threads[t.key] ~= t or t.request then return end
    if name then
        local _, counts = self:FolderList()
        if not counts[name] then return end
    end
    t.group = name
    self:UpdateTabs()
    if self.history:IsVisible() then self:Results(0) end
end

local function replaceFolder(ui, old, name)
    local folders = ui.store.db.folders
    if name then folders[name] = folders[old] or {} end
    folders[old] = nil
    for _, t in pairs(ui.store.threads) do
        if t.group == old then t.group = name end
    end
    if ui.side.activeFolder == old then ui.side.activeFolder = name end
    if ui.historyFilters.group == old then ui.historyFilters.group = name end
    if ui.history:IsVisible() then ui:Results(0) end
    ui:UpdateTabs()
end

local function editFolder(ui, old, t)
    if ui.opts.streamer then return end
    ui:EditValue(ns.L(old and "Rename folder" or "New folder"), old, function(value)
        if ui.opts.streamer or t and ui.store.threads[t.key] ~= t then return end
        local name = value:match("^%s*(.-)%s*$")
        if not validFolder(name) then return ns.L("Plain text only, up to %d bytes."):format(32) end
        local _, counts = ui:FolderList()
        if old and not counts[old] or old == name then return end
        if counts[name] then return ns.L("Folder already exists.") end
        if old then
            replaceFolder(ui, old, name)
        else
            ui.store.db.folders[name] = {}
            if t then ui:AssignFolder(t, name) end
        end
    end)
end

function UI:FolderMenu(root, t)
    if self.opts.streamer or t.request then return end
    local menu = root:CreateButton(ns.L("Move to folder"))
    if not menu then return end
    if menu.SetScrollMode then menu:SetScrollMode(360) end
    menu:CreateButton(ns.L("New folder"), function() editFolder(self, nil, t) end)
    if t.group then
        menu:CreateButton(ns.L("Remove from folder"), function() self:AssignFolder(t, nil) end)
    end
    for _, name in ipairs(self:FolderList()) do
        menu:CreateButton((t.group == name and "✓ " or "") .. self:FolderLabel(name),
            function() self:AssignFolder(t, name) end)
    end
end

-- The same folder can be viewed in History (all members) or used as a
-- sidebar filter (only open conversations, just like sidebar search).
function UI:Folders()
    if self.opts.streamer then return end
    if not self.frame:IsShown() or not self.all:IsVisible() then
        self:ShowThread(self.store.active, false, nil, nil, "peek")
    end
    local side, folders = self.side, self.store.db.folders
    local function selectFolder(name)
        side.activeFolder, side.offset, side.selected = name, 0, nil
        if side.rail then self:SetOption(ns.fields.sidebarRail,false) end
        self:RefreshSidebar()
    end
    MenuUtil.CreateContextMenu(side.folder:IsVisible() and side.folder or self.all, function(_, root)
        if self.opts.streamer then return end
        if root.SetScrollMode then root:SetScrollMode(360) end
        if side:IsVisible() then
            root:CreateButton(ns.L("All folders"), function() selectFolder(nil) end)
        end
        root:CreateButton(ns.L("New folder"), function() editFolder(self) end)
        local names, counts = self:FolderList()
        if #names > 0 then root:CreateDivider() end
        for _, name in ipairs(names) do
            local label = self:FolderLabel(name)
            if counts[name] > 0 then label = label .. " (" .. counts[name] .. ")" end
            local folder = root:CreateButton(label)
            if folder then
                local function valid()
                    local _, current = self:FolderList()
                    return current[name] ~= nil
                end
                local function add(menu, title, fn)
                    menu:CreateButton(ns.L(title), function() if valid() then fn() end end)
                end
                if side:IsVisible() then
                    add(folder, "Filter sidebar", function() selectFolder(name) end)
                end
                add(folder, "View history", function() self:FilteredHistory({group=name}) end)
                add(folder, "Rename folder", function() editFolder(self, name) end)
                add(folder, "Folder color", function()
                    self:EditValue(ns.L("Hex color • Clear to reset"), folders[name] and folders[name].color, function(hex)
                        if not valid() then return end
                        hex = hex:gsub("^#", "")
                        if hex ~= "" and not hex:match("^%x%x%x%x%x%x$") then return ns.L("Use six hex digits") end
                        folders[name] = folders[name] or {}
                        folders[name].color = hex ~= "" and hex or nil
                        self:RefreshSidebar()
                    end)
                end)
                add(folder, folders[name] and folders[name].quiet and "Unmute folder" or "Mute folder", function()
                    folders[name] = folders[name] or {}
                    folders[name].quiet = not folders[name].quiet or nil
                    self:UpdateTabs()
                end)
                local remove = folder:CreateButton(ns.L("Delete folder"))
                if remove then
                    add(remove, "Keep conversations and remove folder", function() replaceFolder(self, name) end)
                end
            end
        end
    end)
end

function UI:BuildProfiles()
    loadFolders(self.store.db)
    self.profile=self:Frame(self.frame,0,44,520,354)
    self.profile:Hide()
    self.storage=self:Frame(self.frame,0,44,520,354)
    self.storage:Hide()
    self:BuildProfileCard()
    self:BuildStorage()
end

function UI:ShowProfile(t)
    if not t or self.store.threads[t.key]~=t then return end
    if t.room then return self:GroupChats(t) end
    local card=self.profile
    self:Panel(card)
    card.thread=t
    self:RefreshProfile()
end

function UI:RefreshProfile()
    local card=self.profile
    local t=card.thread
    if not t or not card:IsVisible() then return end
    card.name:SetText(self:Label(t))
    self:Color(card.name,"text")
    self:ContactColor(t,card.name,true)
    card.info:SetText(self:ContactHint(t))
    local line=t.lines[#t.lines]
    local last=line and date("%b %d • %H:%M",line.at) or ns.L("No messages")
    card.stats:SetText(ns.L("%d messages"):format(#t.lines).."   •   "..last)
    local visible=not self.opts.streamer
    card.notes:SetText(visible and (t.note or ns.L("No personal notes")) or "")
    card.note:SetShown(visible)
    card.group:SetShown(visible)
    card.group.caption:SetText(visible and (t.group or ns.L("Assign group")) or "")
    card.color:SetShown(visible)
    card.fav.caption:SetText(ns.L(t.favorite and "Unfavorite" or "Favorite"))
    card.pin.caption:SetText(ns.L(t.pinned and "Unpin" or "Pin"))
    card.ignore.caption:SetText(ns.L(t.ignored and "Unignore in iTell" or "Ignore in iTell"))
    card.notify.caption:SetText(ns.L(t.notify=="silent" and "Quiet" or t.notify=="always" and "Priority" or "Default alerts"))
    card.bypass.caption:SetText(ns.L(t.bypassDnd and "Bypass DND • On" or "Bypass DND • Off"))
end

function UI:BuildProfileCard()
    local p=self.profile
    p.name=self:Text(p,20,6,330,32,"",18,"text","LEFT",true)
    self:Font(p.name,18,true,"contact")
    p.info=self:Text(p,20,40,480,24,"",13,"soft")
    p.stats=self:Text(p,20,66,480,24,"",13,"ink")
    self:Round(p,17,97,486,64,11,"panel")
    p.notes=self:Text(p,27,99,466,60,"",13,"text")
    p.notes:SetWordWrap(true)
    local function action(x,y,title,fn,hint)
        return self:Button(p,x,y,154,32,title,function(button)
            local t=p.thread
            if not t or self.store.threads[t.key]~=t then return end
            fn(t,button)
            self:UpdateTabs(true)
            self:RefreshProfile()
        end,hint)
    end
    local function edit(label,key,limit)
        return function(t)
            if self.opts.streamer then return end
            self:EditValue(label,t[key],function(value)
                if self.opts.streamer or self.store.threads[t.key]~=t then return end
                if #value>limit or value:find("[|%c]") then return ns.L("Plain text only, up to %d bytes."):format(limit) end
                if key=="color" and value~="" then
                    value=value:gsub("^#","")
                    if not value:match("^%x%x%x%x%x%x$") then return ns.L("Use six hex digits") end
                end
                t[key]=value:find("%S") and value or nil
                self:RefreshProfile()
                self:UpdateTabs()
            end)
        end
    end
    p.note=action(17,171,"Edit notes",edit("Personal notes • Saved with contact","note",255))
    p.group=action(183,171,"Assign group",edit("Contact group • Clear to remove","group",32))
    p.color=action(349,171,"Name color",edit("Hex color • Clear to reset","color",7))
    p.fav=action(17,211,"Favorite",function(t) self.store:Favorite(t,not t.favorite) end)
    p.pin=action(183,211,"Pin",function(t) self.store:Pin(t,not t.pinned) end)
    p.ignore=action(349,211,"Ignore in iTell",function(t)
        t.ignored=not t.ignored or nil
        if t.ignored then
            self:DismissAlerts(t)
            self:CancelReminder(t)
            if self.store.lastSender==t then self.store.lastSender=nil end
        end
    end,"Skip future incoming messages in iTell. Blizzard chat is unchanged.")
    p.notify=action(17,251,"Default alerts",function(t)
        if not t.notify then t.notify="silent" elseif t.notify=="silent" then t.notify="always" else t.notify=nil end
    end,"Cycle between normal, silent and priority alerts")
    p.bypass=action(183,251,"Bypass DND",function(t) t.bypassDnd=not t.bypassDnd or nil end)
    action(349,251,"More actions",function(t,b) b.thread=t self:TabMenu(b) end)
    local whisper=action(183,301,"Whisper",function(t) self:ShowThread(t,true) end)
    self:Style(whisper,"accent","white")
    action(17,301,"View history",function(t) self:FilteredHistory({thread=t,messages=true}) end)
    action(349,301,"Clean up",function(t) self:ShowStorage(t) end)
    p:SetScript("OnHide",function()
        p.thread=nil
        p.name:SetText("")
        p.info:SetText("")
        p.notes:SetText("")
        p.group.caption:SetText("")
    end)
end

function UI:ContactLists()
    MenuUtil.CreateContextMenu(self.all,function(_,root)
        for _,pair in ipairs({{"Recent","Recent"},{"Frequent","Frequent"},{"Favorites","Favorites"}}) do
            root:CreateButton(ns.L(pair[1]),function()
                self:NewChat(true)
                self.contactSource=pair[2]
                self:ContactResults(0)
            end)
        end
        root:CreateButton(ns.L("Ignored in iTell"),function() self:FilteredHistory({ignored=true}) end)
        if self.opts.streamer then return end
        local groups={}
        for _,t in pairs(self.store.threads) do
            if t.group then groups[t.group]=true end
        end
        if next(groups) then root:CreateDivider() end
        for group in pairs(groups) do
            root:CreateButton(group,function()
                if not self.opts.streamer then self:FilteredHistory({group=group}) end
            end)
        end
    end)
end

function UI:ShowStorage(t)
    local p=self.storage
    self:Panel(p)
    p.target=t
    self:PlanCleanup()
    self:RefreshStorage()
end

function UI:RefreshStorage()
    local p=self.storage
    local t=p.target
    local info=self.store:StorageInfo()
    p.summary:SetText(ns.L("%d conversations   •   %d messages   •   %d saved"):format(info.threads,info.messages,info.stars))
    p.space:SetText(ns.L("%.1f KiB of message text   •   %d contact preferences"):format(info.bytes/1024,info.contacts))
    local field=ns.fields.retention
    local ttl=ns.L(field[4][ns.Choice(field,self.opts.retention)])
    p.retention:SetText(ns.L("History").."   •   "..ttl.."   •   "..ns.L("60 chats per file, 150 messages each"))
    p.scope:SetText(ns.L("Clean up").."   •   "..(t and self:Label(t) or ns.L("All conversations")))
    p.privacy:SetText(ns.L("Saved locally without encryption. Battle.net group history and cleanup apply to all your characters. Contacts, notes, settings, replies and keywords can persist with history off. Drafts and private messages are never saved."))
end

function UI:PlanCleanup(filter)
    local p=self.storage
    p.plan=filter and self.store:CleanupPlan(filter) or nil
    p.confirm:SetShown(p.plan and #p.plan>0 or false)
    p.cancel:SetShown(p.plan~=nil)
    p.warning:SetText(p.plan and ns.L("Delete %d messages?"):format(#p.plan) or ns.L("Cleanup includes bookmarks. Contacts and drafts stay."))
end

function UI:BuildStorage()
    local p=self.storage
    self:Text(p,18,6,485,28,"Storage and privacy",17,"text","LEFT",true)
    p.summary=self:Text(p,18,38,485,23,"",14,"ink")
    p.space=self:Text(p,18,62,485,20,"",13)
    p.retention=self:Text(p,18,84,485,20,"",13)
    p.privacy=self:Text(p,18,108,485,68,"",12,"soft")
    p.privacy:SetWordWrap(true)
    p.scope=self:Text(p,18,181,485,24,"",14,"ink")
    for i,pair in ipairs({{"Over 1 day",1},{"Over 7 days",7},{"Over 30 days",30},{"Over 90 days",90},
            {"Incoming","in"},{"Outgoing","out"},{"All messages","all"}}) do
        self:Button(p,18+((i-1)%4)*122,211+math.floor((i-1)/4)*36,116,30,pair[1],function()
            local filter={thread=p.target}
            if type(pair[2])=="number" then filter.days=pair[2]
            elseif pair[2]~="all" then filter.direction=pair[2] end
            self:PlanCleanup(filter)
        end)
    end
    p.warning=self:Text(p,18,294,485,36,"",12,"soft")
    p.cancel=self:Button(p,280,295,100,32,"Cancel",function() self:PlanCleanup() end)
    p.confirm=self:Button(p,388,295,114,32,"Delete",function()
        if p.plan then
            self.store:Clean(p.plan)
            self:ShowStorage(p.target)
            self:UpdateTabs()
        end
    end)
    self:Style(p.confirm,"red","base")
    p:SetScript("OnHide",function() p.plan=nil p.target=nil p.scope:SetText("") end)
end
