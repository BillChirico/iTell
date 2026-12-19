local _, ns = ...
local UI = ns.UI

-- The sidebar lives inside chat so changing panels and minimizing also
-- dismisses its input. A narrow chat always fits the original controls.
local function place(o,x,y)
    o:ClearAllPoints()
    o:SetPoint("TOPLEFT",o:GetParent(),"TOPLEFT",x,-y)
end

-- The transcript and sidebar share the same staggered bounce. Hidden frames
-- receive no OnUpdate, and disabling motion returns all three dots to rest.
function UI:TypingDots(parent, x, y, compact)
    local w, h = compact and 22 or 36, compact and 12 or 18
    local size, step = compact and 4 or 8, compact and 7 or 12
    local frame = self:Frame(parent, x, y, w, h)
    local left, top = (w-size)/2, (h-size)/2
    frame.dots = {}
    for i = 1, 3 do
        frame.dots[i] = self:Icon(frame, left+(i-2)*step, top, size, "Round", "ink")
    end
    local phase, elapsed = nil, 0
    frame:SetScript("OnUpdate", function(_, dt)
        if not self.opts.motion and not phase then return end
        elapsed = elapsed + dt
        if self.opts.motion and elapsed < 1/30 then return end
        phase = self.opts.motion and ((phase or 0)+elapsed)%1
        elapsed = 0
        for i, dot in ipairs(frame.dots) do
            local t = ((phase or 0) - (i-1)*.13 - .18)/.18
            local lift = math.max(0, 1-t*t)
            place(dot, left+(i-2)*step, top-lift*(top-1))
            dot:SetAlpha(self.opts.motion and .65+.35*lift or 1)
        end
    end)
    return frame
end

local function fitRow(ui, row)
    local compact, width = ui.opts.sidebarCompact, row:GetWidth()
    local typing = row.typing and row.typing:IsShown()
    local top = compact and 4 or 2
    -- The close action takes the timestamp's place during hover.
    local right = width - 8
    local meta = math.min(65, math.ceil(row.meta:GetUnboundedStringWidth()) + 2)
    local close = row.close:IsShown()
    local space = right - (compact and typing and 29 or 0)
    for _, icon in ipairs(row.flags) do if icon:IsShown() then space=space-14 end end
    local timeFits = row.thread and (row.thread.unread>0 or space-meta>=54)
    row.meta:SetShown(not close and timeFits)
    row.meta:SetWidth(meta)
    place(row.meta, right-meta, top)
    place(row.close, width-25, top)
    right = right - (close and 20 or timeFits and meta or 0)
    if typing then
        if compact then
            right = right - 29
            place(row.typing, right+2, 8)
        else
            place(row.typing, width-33, 25)
        end
    end
    for _, icon in ipairs(row.flags) do
        if icon:IsShown() then
            right = right - 14
            place(icon, right, top+4)
        end
    end
    row.caption:SetWidth(math.max(16, right-12))
    row.detail:SetWidth(width-(typing and 50 or 16))
end

-- A typing update only touches the bound rows. Preserve search, unread
-- counts and the preview or draft on the second line.
function UI:RefreshTypingSidebar()
    local side = self.side
    if not side or not side:IsVisible() then return end
    for _, row in ipairs(side.rows) do
        if row.thread and not self.opts.streamer and ns.IsTyping(row.thread) then
            if not row.typing then
                row.typing = self:TypingDots(row, 0, 0, true)
                self:Round(row.typing, -3, -2, 28, 16, 7, "base")
            end
            row.typing:Show()
        elseif row.typing then
            row.typing:Hide()
        end
        if row.thread then fitRow(self, row) end
    end
end

local function rank(t)
    return t.pinned and 1 or t.favorite and 2 or 3
end

local filters = {"All", "Unread", "Drafts", "Favorites", "Needs a reply"}
local function matches(ui, t)
    local side = ui.side
    if side.activeFolder and t.group ~= side.activeFolder then return false end
    if side.mode == "Unread" then return t.unread > 0 end
    if side.mode == "Drafts" then return ui.store:HasDraft(t) end
    if side.mode == "Favorites" then return t.favorite end
    if side.mode == "Needs a reply" then return ui:NeedsReply(t) end
    return true
end

local sections = {"Pinned","Favorites","Recent"}
local function sorted(ui, query, strip)
    local list, counts = {}, {0,0,0}
    -- The minimized strip also covers unread history when tab restoration is off.
    local source = strip and ui.store.threads or ui.store.tabs
    for _, t in pairs(source) do
        if not t.request and (strip and t.unread > 0 or not strip and matches(ui,t))
            and (query=="" or ui:Label(t):lower():find(query,1,true)
                or not ui.opts.streamer and (t.tag or t.name):lower():find(query,1,true)) then
            local index = rank(t)
            counts[index] = counts[index] + 1
            if strip or query ~= "" or not ui.side.collapsed[index] then
                list[#list+1] = t
            end
        end
    end
    table.sort(list,function(a,b)
        if rank(a)~=rank(b) then return rank(a)<rank(b) end
        if a.pinned and a.tab~=b.tab then return (a.tab or math.huge)<(b.tab or math.huge) end
        if a.serial~=b.serial then return a.serial>b.serial end
        return a.key<b.key
    end)
    return list, counts
end

local function sidebarTime(opts, line)
    if not line or opts.clock=="off" then return "" end
    if opts.sidebarRelative then
        local age = time() - line.at
        if age < 60 then return ns.L("Now") end
        if age < 3600 then return ns.L("%dm"):format(math.floor(age/60)) end
        if age < 86400 then return ns.L("%dh"):format(math.floor(age/3600)) end
        if age < 604800 then return ns.L("%dd"):format(math.floor(age/86400)) end
        return date("%b %d", line.at)
    end
    return date(opts.clock=="12h" and "%I:%M %p" or "%H:%M",line.at)
end

local function showRow(ui, b, t, y)
    if b.thread ~= t then b.close:Hide() end
    b.thread = t
    b:SetShown(t~=nil)
    if not t then
        b.caption:SetText("")
        b.detail:SetText("")
        b.meta:SetText("")
        b.hint=nil
        return
    end
    place(b,10,y)
    local active = t==ui.store.active
    local selected = t==ui.side.selected
    ui:Style(b, selected and "edge" or active and "active" or "panel", active and "ink" or "text")
    b.caption:SetText(ui:Label(t))
    ui:StyleContact(t,b.caption,true)
    local line=t.lines[#t.lines]
    local text=line and ui.store:HistoryPreview(t,line)
    local draft=ui.store:HasDraft(t)
    b.draft:SetShown(draft)
    b.muted:SetShown(ui.store:IsMuted(t) or ui:FolderMuted(t))
    b.pin:SetShown(t.pinned)
    b.star:SetShown(t.favorite)
    local sender = line and (line.out and ns.L("You") or line.author)
    b.detail:SetText(text and ((sender and sender..": " or "")..ns.PlainText(text)) or draft and ns.L("Draft") or "")
    b.detail:SetShown(not ui.opts.sidebarCompact)
    b.meta:SetText(t.unread>0 and tostring(t.unread) or sidebarTime(ui.opts,line))
    ui:Color(b.meta,t.unread>0 and "ink" or "soft")
    if t.unread>0 then ui:ContactColor(t,b.meta,true) end
    local info=ui:ContactHint(t)
    local folder = t.group and not ui.opts.streamer and ui:FolderLabel(t.group) or ""
    b.hint=ui:Label(t).."\n"..(info~="" and info.."\n" or "")..(folder~="" and folder.."\n" or "")
        ..ns.L("Right-click for options • Middle-click to close")
end

local top, bottom, header = 72, 38, 18
function UI:RefreshSidebar(reveal)
    local side = self.side
    if not side or not side:IsVisible() then return end
    if not side.limit or side.masked~=self.opts.streamer then self:LayoutSidebarControls() end
    local current=self.store.active
    side.view.caption:SetText(ns.L(current and current.room and "Group info" or "View contact"))
    local detail=current and self:ContactHint(current) or ""
    side.status:SetText(detail~="" and detail or current and (current.tag and "Battle.net" or ns.L("Character")) or "")
    side.filter.caption:SetText(ns.L(side.mode=="Needs a reply" and "To reply" or side.mode))
    self:Style(side.filter,side.mode~="All" and "active" or "panel","ink")
    side.folder:SetShown(not self.opts.streamer)
    side.folder.caption:SetText(side.activeFolder and self:FolderLabel(side.activeFolder) or ns.L("Folders"))
    side.folder.hint=side.activeFolder or ns.L("Manage folders")
    self:Style(side.folder,side.activeFolder and "active" or "panel","ink")
    local query = side.search:GetText():lower()
    side.clear:SetShown(query~="")
    local list, counts = sorted(self, query)
    local available = side:GetHeight()-top-bottom
    for _, count in ipairs(counts) do if count>0 then available=available-header end end
    side.limit=math.max(1,math.min(#side.rows,math.floor(available/side.stride)))
    local last = math.max(0,#list-side.limit)
    local offset = math.min(last,math.max(0,side.offset or 0))
    local target = side.selected or reveal and current
    if target then
        local found
        for i,t in ipairs(list) do
            if t==target then
                found = true
                if i<=offset then offset=i-1 end
                if i>offset+side.limit then offset=i-side.limit end
                break
            end
        end
        if not found then side.selected=nil end
    end
    side.offset,side.list = offset,list
    side.up:SetEnabled(offset>0)
    side.down:SetEnabled(offset<last)
    side.total:SetText(#list>0 and ("%d – %d / %d"):format(offset+1,math.min(#list,offset+side.limit),#list)
        or available<side:GetHeight()-top-bottom and ns.L("Collapsed") or ns.L("No matches"))
    local y, row = top, 1
    for section, heading in ipairs(side.headings) do
        local collapsed = query=="" and side.collapsed[section]
        local t = list[offset+row]
        local visible = counts[section]>0 and (collapsed or row<=side.limit and t and rank(t)==section)
        heading:SetShown(visible)
        if visible then
            place(heading,10,y)
            heading.icon:SetTexture("Interface\\AddOns\\iTell\\media\\textures\\"..(collapsed and "Right" or "Down")..".tga")
            heading.count:SetText(counts[section])
            heading:SetEnabled(query=="")
            y=y+header
            while row<=side.limit and t and rank(t)==section do
                local b = side.rows[row]
                b.group = heading.caption
                showRow(self,b,t,y)
                y=y+side.stride
                row=row+1
                t=list[offset+row]
            end
        end
    end
    for i=row,#side.rows do showRow(self,side.rows[i],nil) end
    self:RefreshTypingSidebar()
end

function UI:LayoutSidebar(w,h)
    local side=self.side
    local width = self.opts.layout=="sidebar" and math.min(self.opts.sidebarWidth,w-520) or 0
    if width<180 then width=0 end
    self.sidebarVisible=width>0
    side:SetShown(self.sidebarVisible)
    side.status:SetShown(self.sidebarVisible)
    side.view:SetShown(self.sidebarVisible)
    side.status:SetWidth(w-width-173)
    place(side.view,w-width-148,4)
    place(self.chat,width,44)
    if width==0 then return w end
    place(side,-width,0)
    side:SetSize(width,h)
    -- Settings can change the split while chat is hidden. Fit the controls
    -- to the visible sidebar on the next refresh, including Back from Layout.
    side.limit=nil
    return w-width
end

function UI:LayoutSidebarControls()
    local side=self.side
    local width,h=side:GetWidth(),side:GetHeight()
    side.stride=self.opts.sidebarCompact and 31 or 47
    side.masked=self.opts.streamer
    self:ResizeEdit(side.search,width-23)
    place(side.clear,width-52,4)
    place(side.drop,width,40)
    local half=math.floor((width-28)/2)
    place(side.folder,15+half,43)
    for _,button in ipairs({side.filter,side.folder}) do
        local w=button==side.filter and self.opts.streamer and width-23 or half
        button:SetWidth(w)
        button.fill:Fit(w,25)
        button.caption:SetWidth(w-6)
    end
    for _,heading in ipairs(side.headings) do
        heading:SetWidth(width-23)
        heading.caption:SetWidth(width-75)
        place(heading.count,width-57,0)
    end
    place(side.down,width-42,h-36)
    place(side.up,8,h-36)
    place(side.total,40,h-36)
    side.total:SetWidth(width-84)
    place(side.drag,width-7,0)
    side.drag:SetHeight(h-12)
    side.drag:SetShown(not self.opts.lock)
    for _,b in ipairs(side.rows) do
        b:SetSize(width-23,side.stride-4)
        b.fill:Fit(width-23,side.stride-4)
        place(b.caption,8,self.opts.sidebarCompact and 4 or 2)
    end
end

-- Display a small drop target beside the list without replacing the
-- conversations themselves. Pinned rows can still be dragged over each other.
local function buildDropTargets(ui, side)
    local drop = ui:Frame(side,216,40,154,276)
    side.drop = drop
    drop:Hide()
    drop:SetFrameLevel(side.GetFrameLevel and side:GetFrameLevel()+10 or 10)
    drop.bg = ui:Round(drop,0,0,154,276,12,"panel")
    ui:Text(drop,8,4,138,22,"Move to folder",12,"ink","CENTER",true)
    drop.rows = {}
    for i=1,8 do
        drop.rows[i] = ui:Button(drop,5,28+(i-1)*28,144,26,"")
    end
    drop.back = ui:Button(drop,12,252,28,24,"",nil,"Previous","Left")
    drop.next = ui:Button(drop,114,252,28,24,"",nil,"Next","Right")
    drop.page = ui:Text(drop,43,252,68,24,"",11,"soft","CENTER")
    local function showPage(index)
        local pages = math.ceil(#drop.names/#drop.rows)
        drop.index = math.max(1,math.min(index,pages))
        for i,row in ipairs(drop.rows) do
            row.name = drop.names[(drop.index-1)*#drop.rows+i]
            row:SetShown(row.name~=nil)
            row.caption:SetText(row.name and ui:FolderLabel(row.name) or "")
            ui:Style(row,"base","text")
        end
        drop.back:SetShown(drop.index>1)
        drop.next:SetShown(drop.index<pages)
        drop.page:SetShown(pages>1)
        drop.page:SetText(drop.index.." / "..pages)
        local height = pages>1 and 276 or 32+#drop.names*28
        drop:SetHeight(height)
        drop.bg:Fit(154,height)
    end
    drop:SetScript("OnHide",function()
        drop.names = nil
        for _, row in ipairs(drop.rows) do
            row.name = nil
            row.caption:SetText("")
        end
    end)
    local function stop()
        side.dragging,side.hoverTime = nil,0
        drop:Hide()
        side:SetScript("OnUpdate",nil)
    end
    local function hovered(button) return button:IsVisible() and button:IsMouseOver() end
    local function track(_,delta)
        local step = hovered(side.up) and -1 or hovered(side.down) and 1
        local page = hovered(drop.back) and -1 or hovered(drop.next) and 1
        side.hoverTime = (step or page) and side.hoverTime+delta or 0
        if side.hoverTime>=.45 then
            if page then showPage(drop.index+page)
            else side.offset=side.offset+step ui:RefreshSidebar() end
            side.hoverTime=0
        end
        for _, row in ipairs(drop.rows) do
            local over = hovered(row)
            if over~=row.over then
                ui:Style(row,over and "accent" or "base",over and "white" or "text")
                row.over=over
            end
        end
    end
    side.cancelDrag=stop
    side:SetScript("OnHide",stop)
    local function start(row)
        local t=row.thread
        if not t or not t.tab or row.pressed and row.pressed~=t then return end
        local names=ui:FolderList()
        if #names==0 and not t.pinned then return end
        side.dragging,side.hoverTime=t,0
        if #names>0 then
            drop.names=names
            showPage(1)
            drop:Show()
        end
        side:SetScript("OnUpdate",track)
    end
    local function finish()
        local t,name=side.dragging
        for _,row in ipairs(drop.rows) do if hovered(row) then name=row.name break end end
        stop()
        if not t or not t.tab or t.request or ui.store.threads[t.key]~=t then return end
        if name then ui:AssignFolder(t,name) return end
        if t.pinned then
            for _,target in ipairs(side.rows) do
                if hovered(target) and target.thread and target.thread.pinned then
                    ui.store:Move(t,target.thread.tab)
                    ui:UpdateTabs()
                    return
                end
            end
        end
    end
    return start,finish
end

-- A new whisper can reorder Recent between pressing and releasing a
-- button. Ignore that gesture if the row now belongs to someone else.
local function guardClick(row, button)
    local click = button:GetScript("OnClick")
    button:SetScript("OnMouseDown",function() button.pressed=row.thread end)
    button:SetScript("OnClick",function(_,mouse)
        local target=button.pressed
        button.pressed=nil
        if not target or target==row.thread then click(button,mouse) end
    end)
end

local function hoverClose(ui,b)
    guardClick(b,b)
    guardClick(b,b.close)
    local enter,leave=b:GetScript("OnEnter"),b:GetScript("OnLeave")
    local function hide()
        if not b:IsMouseOver() then b.close:Hide() fitRow(ui,b) end
    end
    b:SetScript("OnEnter",function()
        if not b.thread then return end
        b.close:Show()
        fitRow(ui,b)
        enter(b)
    end)
    b:SetScript("OnLeave",function()
        leave(b)
        hide()
    end)
    local closeLeave=b.close:GetScript("OnLeave")
    b.close:SetScript("OnLeave",function()
        closeLeave(b.close)
        hide()
    end)
end

function UI:BuildSidebar()
    local side=self:Frame(self.chat,-220,0,220,354)
    self.side=side
    side.status=self:Text(self.chat,17,4,330,30,"",13,"soft")
    side.view=self:Button(self.chat,372,4,132,30,"View contact",function() self:ShowProfile(self.store.active) end)
    side:Hide()
    side.rows,side.headings,side.collapsed,side.mode={},{},{},"All"
    side.search=self:Edit(side,10,5,197,34,"Search chats",100)
    side.search:SetTextInsets(14,32,0,0)
    side.clear=self:Button(side.search,168,4,24,26,"",function()
        side.search:SetText("")
        side.search:SetFocus()
    end,"Clear search","Close")
    side.filter=self:Button(side,10,43,95,25,"All",function(button)
        MenuUtil.CreateContextMenu(button,function(_,root)
            for _, mode in ipairs(filters) do
                root:CreateButton(ns.L(mode),function()
                    side.mode,side.offset,side.selected=mode,0,nil
                    self:RefreshSidebar()
                end)
            end
        end)
    end,"Filter conversations")
    side.folder=self:Button(side,112,43,95,25,"Folders",function() self:Folders() end)
    local startDrag,stopDrag=buildDropTargets(self,side)
    for i,section in ipairs(sections) do
        local heading=self:Button(side,10,top,197,header,section,function()
            side.collapsed[i]=not side.collapsed[i]
            side.offset,side.selected=0,nil
            self:RefreshSidebar()
        end,"Collapse or expand","Down")
        heading.icon:SetSize(12,12)
        place(heading.icon,0,3)
        place(heading.caption,17,0)
        heading.caption:SetJustifyH("LEFT")
        self:Font(heading.caption,11,true)
        self:Color(heading.caption,"ink")
        heading.count=self:Text(heading,158,0,28,header,"",11,"soft","RIGHT")
        side.headings[i]=heading
    end
    local function shift(delta)
        side.selected=nil
        side.offset=(side.offset or 0)+delta
        self:RefreshSidebar()
    end
    side.search.changed=function()
        side.offset,side.selected=0,nil
        self:RefreshSidebar()
    end
    side.search:SetScript("OnEscapePressed",function(edit)
        if edit:GetText()~="" then edit:SetText("") else edit:ClearFocus() end
    end)
    side.search.focusLost=function()
        side.selected=nil
        self:RefreshSidebar()
    end
    side.search:SetScript("OnArrowPressed",function(_,key)
        if not self.opts.navigation or (key~="UP" and key~="DOWN") or #side.list==0 then return end
        local step=key=="UP" and -1 or 1
        local index=side.offset+(step==1 and 0 or 1)
        for i,t in ipairs(side.list) do if t==side.selected then index=i break end end
        side.selected=side.list[(index+step-1)%#side.list+1]
        self:RefreshSidebar()
    end)
    side.search:SetScript("OnEnterPressed",function()
        local t=side.selected or side.rows[1].thread
        if t then self:ShowThread(t,true) end
    end)
    side:EnableMouseWheel(true)
    side:SetScript("OnMouseWheel",function(_,d) shift(-d) end)
    for i=1,23 do
        local b=self:TabButton(side,10,45,197,43)
        b.draft=self:Icon(b,0,0,12,"Compose","ink")
        b.pin=self:Icon(b,0,0,12,"Pin","soft")
        b.star=self:Text(b,0,0,13,13,"★",12,"ink","CENTER")
        b.muted=self:Icon(b,0,0,12,"Muted","soft")
        b.flags={b.draft,b.muted,b.pin,b.star}
        b.close=self:Button(b,170,2,20,20,"",function()
            if b.thread then self:CloseThread(b.thread) end
        end,"Close tab","Close")
        b.close:Hide()
        hoverClose(self,b)
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnDragStart",startDrag)
        b:SetScript("OnDragStop",stopDrag)
        b.caption:SetJustifyH("LEFT")
        b.caption:SetHeight(20)
        self:Font(b.caption,13,true,"contact")
        place(b.caption,8,2)
        b.detail=self:Text(b,8,22,175,18,"",12,"soft")
        b.meta=self:Text(b,130,2,60,20,"",11,"ink","RIGHT")
        self:Font(b.meta,11,nil,"time")
        side.rows[i]=b
    end
    side.up=self:Button(side,8,0,30,28,"",function() shift(-side.limit) end,"Previous","Left")
    side.down=self:Button(side,170,0,30,28,"",function() shift(side.limit) end,"Next","Right")
    side.total=self:Text(side,40,0,128,28,"",11,"soft","CENTER")
    local drag=self:Frame(side,213,0,7,340,"Button")
    side.drag=drag
    self:Round(drag,1,130,4,50,1,"edge")
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart",function()
        if not self.opts.lock and GetCursorPosition then drag.start=GetCursorPosition() drag.width=side:GetWidth() end
    end)
    drag:SetScript("OnDragStop",function()
        if not drag.start then return end
        local dx=(GetCursorPosition()-drag.start)/self.frame:GetEffectiveScale()
        drag.start=nil
        self:SetOption(ns.fields.sidebarWidth,math.max(180,math.min(280,math.floor((drag.width+dx+10)/20)*20)))
    end)
end

function UI:UpdateStrip(n)
    local strip=self.strip
    if not strip then return end
    local show=n>0 and self.opts.unreadStrip and not self.frame:IsShown()
    strip:SetShown(show)
    if not show then return end
    local list=sorted(self,"",true)
    local remaining=n
    for i,b in ipairs(strip.rows) do
        local t=list[i]
        if t and (i<3 or remaining==t.unread) then
            b.thread=t
            b.caption:SetText(self:Label(t).." ("..t.unread..")")
            remaining=remaining-t.unread
            b:Show()
        elseif remaining>0 then
            b.caption:SetText(ns.L("Notifications").." ("..remaining..")")
            b.thread,remaining=nil,0
            b:Show()
        else
            b.thread=nil
            b:Hide()
        end
    end
end

function UI:BuildWorkspace()
    self:BuildSidebar()
    local strip=CreateFrame("Frame",nil,UIParent)
    self.strip=strip
    strip:SetSize(405,31)
    strip:SetPoint("TOP",UIParent,"TOP",0,-70)
    strip:SetFrameStrata("DIALOG")
    strip.rows={}
    for i=1,3 do
        strip.rows[i]=self:Button(strip,(i-1)*135,0,130,30,"",function(b)
            if b.thread then self:ShowThread(b.thread,false,nil,nil,"unread") else self:ShowNotifications() end
        end)
    end
    strip:Hide()
    self:BuildProfiles()
    self:EnableNavigation()
    self:EnablePositionRecovery()
    local enter=self.alertButton:GetScript("OnEnter")
    self.alertButton:SetScript("OnEnter",function(b)
        b.hint=self:DndLabel() or ns.L("Notifications")
        enter(b)
    end)
end

function UI:WorkspaceMenu(root)
    local function add(label,fn) root:CreateButton(ns.L(label),fn) end
    self:ToolsMenu(root)
    add(self.opts.layout=="tabs" and "Show sidebar" or "Show tabs",function()
        self:SetOption(ns.fields.layout,self.opts.layout=="tabs" and "sidebar" or "tabs")
    end)
    add("Switch conversation",function() self:SwitchChat() end)
    add("Saved messages",function() self:FilteredHistory({star=true,messages=true}) end)
    add("Unfinished drafts",function() self:FilteredHistory({drafts=true}) end)
    add("Contacts",function() self:ContactLists() end)
    if not self.opts.streamer then add("Folders",function() self:Folders() end) end
    add("Storage and privacy",function() self:ShowStorage() end)
    if self.closedBatch then add("Undo close tabs",function() self:UndoClose() end) end
    if self.AlertMenu then self:AlertMenu(root) end
    if self.PreferencesMenu then self:PreferencesMenu(root) end
end

function UI:SwitchChat()
    self:NewChat(true)
    self.switching=true
    self.nameBox:SetText("")
    self:ContactResults(0)
end

function UI:UndoClose()
    local batch,s=self.closedBatch,self.store
    if not batch then return end
    self.closedBatch=nil
    for _,entry in ipairs(batch) do
        local t=entry.t
        if s.threads[t.key]==t and not t.tab then
            s:Open(t)
            s:Move(t,entry.index)
            for _,line in ipairs(t.lines) do
                if entry.unread[line] then t.unread=t.unread+1 end
            end
        end
    end
    if batch.active and batch.active.tab then
        self:ShowThread(batch.active,false,nil,nil,"peek")
    else self:UpdateTabs(true) end
end

function UI:Animate(frame)
    if not self.opts.motion or not frame.CreateAnimationGroup then return end
    if not frame.iTellFade then
        local group=frame:CreateAnimationGroup()
        local effect=group:CreateAnimation("Alpha")
        effect:SetFromAlpha(.58)
        effect:SetToAlpha(1)
        effect:SetDuration(.14)
        frame.iTellFade=group
    end
    frame.iTellFade:Stop()
    frame.iTellFade:Play()
end

local function iconPath(path)
    if type(path)~="string" or #path>220 or path:find("[%c|:]") or path:find("..",1,true) then return end
    path=path:gsub("/","\\")
    local lower=path:lower()
    if lower:match("^interface\\.+") and (lower:match("%.tga$") or lower:match("%.blp$")) then return path end
end

function UI:EditLauncherIcon()
    if not self.frame:IsShown() then self:ShowOptions() end
    local db=self.store.db
    local current=type(db.launchTexture)=="table" and iconPath(db.launchTexture.path)
    self:EditValue(ns.L("Launcher texture • Clear to reset"),current or "",function(value)
        local path=iconPath(value)
        if not path and value~="" then return ns.L("Enter an Interface path ending in .tga or .blp.") end
        self:RememberAppearance()
        db.launchTexture=path and {path=path} or nil
        self:SetOption(ns.fields.launchStyle,path and "Custom" or "Chat",true)
    end)
end

function UI:LauncherTexture(icon)
    local style,texture=self.opts.launchStyle,self.store.db.launchTexture
    local path=style=="Custom" and type(texture)=="table" and iconPath(texture.path)
    if not path or icon:SetTexture(path)==false then
        icon:SetTexture("Interface\\AddOns\\iTell\\media\\textures\\"..(style=="Custom" and "Chat" or style)..".tga")
    end
end

function UI:LauncherLook()
    self:LauncherTexture(self.launcher.icon)
    self.launchBorder:SetShown(self.opts.launchRing)
    local red = self.opts.badge == "Theme" and not self.opts.highContrast
    local fill = red and "launchBadge" or "badge"
    self:Style(self.launchBadge, fill, red and "white" or "badgeText")
    self:Color(self.launchBadge.halo, fill)
    local corner=self.opts.badgeCorner
    local left=corner:find("LEFT",1,true)
    local top=corner:find("TOP",1,true)
    place(self.launchBadge,left and -12 or 27,top and -5 or 29)
    place(self.launchStar,left and 31 or -3,top and -3 or 31)
    self.launcher:SetAlpha(self.launcher:IsMouseOver() and 1 or self.opts.launchOpacity/100)
end

-- Keep the window on screen across resolution and scale changes, including
-- old saved positions. Work in the moving frame's coordinate system.
function UI:Snap(frame,key,recover)
    if not frame.GetLeft or not frame:GetLeft() then return end
    local scale=UIParent:GetEffectiveScale()/frame:GetEffectiveScale()
    local width,height=UIParent:GetWidth()*scale,UIParent:GetHeight()*scale
    local x,y=frame:GetLeft(),frame:GetBottom()
    local maxX,maxY=math.max(0,width-frame:GetWidth()),math.max(0,height-frame:GetHeight())
    if recover and x>=0 and x<=maxX and y>=0 and y<=maxY then return end
    if self.opts.snap and not recover then
        if x<18 then x=0 elseif maxX-x<18 then x=maxX end
        if y<18 then y=0 elseif maxY-y<18 then y=maxY end
    end
    x=math.min(maxX,math.max(0,x))
    y=math.min(maxY,math.max(0,y))
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",x,y)
    self.store.db[key]={point="BOTTOMLEFT",relative="BOTTOMLEFT",x=x,y=y}
end

function UI:EnablePositionRecovery()
    local monitor=CreateFrame("Frame")
    local function recover()
        self:Snap(self.frame,"window",true)
        self:Snap(self.launcher,"launcher",true)
        for _, window in pairs(self.popouts or {}) do
            if window:IsShown() then self:Snap(window,window.key,true) end
        end
    end
    monitor:RegisterEvent("DISPLAY_SIZE_CHANGED")
    monitor:RegisterEvent("UI_SCALE_CHANGED")
    monitor:RegisterEvent("PLAYER_ENTERING_WORLD")
    monitor:SetScript("OnEvent",function()
        if C_Timer and C_Timer.After then C_Timer.After(0,recover) else recover() end
    end)
end

-- Keyboard handling belongs to the open list. Never intercept ordinary
-- movement or chat keys outside a list, or enable a keyboard hook in combat.
function UI:EnableNavigation()
    local function arrows(panel,rows,box,open,turn)
        local function active(row)
            return row and (row.open or row):IsVisible()
        end
        local function move(_,key)
            if not self.opts.navigation or not panel:IsVisible() or (key~="UP" and key~="DOWN") then return end
            local index=panel.selectedRow or 0
            local step=key=="UP" and -1 or 1
            local nextIndex=index+step
            if not active(rows[nextIndex]) then
                turn(step)
                nextIndex=step==1 and 1 or #rows
                while nextIndex>1 and not active(rows[nextIndex]) do nextIndex=nextIndex-1 end
            end
            for i,row in ipairs(rows) do
                if active(row) then self:Style(row.open or row, i==nextIndex and "active" or "panel","text") end
            end
            panel.selectedRow=active(rows[nextIndex]) and nextIndex or nil
        end
        local function choose()
            if not panel.selectedRow or not active(rows[panel.selectedRow]) then return false end
            open(rows[panel.selectedRow])
            return true
        end
        local enter=box:GetScript("OnEnterPressed")
        box:SetScript("OnArrowPressed",move)
        box:SetScript("OnEnterPressed",function(...)
            if not choose() and enter then enter(...) end
        end)
    end
    local function open(row)
        local b=row.open or row
        b:GetScript("OnClick")(b,"LeftButton")
    end
    arrows(self.compose,self.contactRows,self.nameBox,open,function(step)
        self:ContactResults(self.contactPage+step)
    end)
    arrows(self.history,self.rows,self.search,open,function(step)
        self:Results(self.historyPage+step)
    end)
    arrows(self.notifications,self.notices,self.noticeSearch,open,function(step)
        self:RefreshNotifications(self.noticePage+step)
    end)
end
