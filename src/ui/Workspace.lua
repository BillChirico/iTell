local _, ns = ...
local UI = ns.UI

-- The sidebar is shared by the native channel and whisper panes.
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

local function rank(t)
    return t.pinned and 1 or t.favorite and 2 or 3
end

local filters = {"All", "Unread", "Drafts", "Favorites", "Needs a reply"}
local function matches(ui, t)
    local side = ui.side
    if side.rail then return not side.onlyUnread or t.unread>0 end
    if side.activeFolder and t.group ~= side.activeFolder then return false end
    if side.mode == "Unread" then return t.unread > 0 end
    if side.mode == "Drafts" then return ui.store:HasDraft(t) end
    if side.mode == "Favorites" then return t.favorite end
    if side.mode == "Needs a reply" then return ui:NeedsReply(t) end
    return true
end

local sections = {"Pins & favorites","Conversations"}
local function sorted(ui, query, strip, grouped)
    local list, counts, unread = {}, {0,0}, 0
    -- The minimized strip also covers unread history when tab restoration is off.
    local source = strip and ui.store.threads or ui.store.tabs
    for _, t in pairs(source) do
        if not t.request and (strip and t.unread > 0 or not strip and matches(ui,t))
            and (query=="" or ui:Label(t):lower():find(query,1,true)
                or not ui.opts.streamer and (t.tag or t.name):lower():find(query,1,true)) then
            local index = (t.pinned or t.favorite) and 1 or 2
            if t.unread>0 then unread=unread+1 end
            counts[index] = counts[index] + 1
            if not grouped or not ui.side.collapsed[index] then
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
    return list, counts, unread
end

local top, bottom, header, shelfHeight = 74, 35, 21, 70
local columns = 3

local function heading(ui, section, count, y, paged)
    local side=ui.side
    local button=side.headings[section]
    button:SetShown(count>0)
    if count==0 then return y end
    local collapsed=side.collapsed[section]
    local w=side:GetWidth()-23-(paged and 46 or 0)
    button:SetWidth(w)
    if button.labelWidth~=w then
        button.labelWidth=w
        ui:Font(button.caption,11,true)
        if button.caption:GetUnboundedStringWidth()>w-17 then ui:Font(button.caption,10,true) end
    end
    local showCount=button.caption:GetUnboundedStringWidth()+41<=w
    button.count:SetShown(showCount)
    button.caption:SetWidth(w-(showCount and 41 or 17))
    button.count:SetText(count)
    place(button.count,w-24,0)
    place(button,10,y)
    button.icon:SetTexture("Interface\\AddOns\\iTell\\media\\textures\\"..(collapsed and "Right" or "Down")..".tga")
    return y+header
end

local function controls(ui, side, unread)
    local current=ui.store.active
    side.view.caption:SetText(ns.L(current and current.room and "Group info" or "View contact"))
    local detail=current and ui:ContactHint(current) or ""
    side.status:SetText(detail~="" and detail or current and (current.tag and "Battle.net" or ns.L("Character")) or "")
    if side.rail then
        side.railUnread.hint=ns.L(side.onlyUnread and "Show all chats" or "Unread chats")
        ui:Color(side.railUnread.icon,side.onlyUnread and "ink" or "soft")
        ui:SetSidebarBadge(side.unreadBadge,unread,44,0)
        return
    end
    side.clear:SetShown(side.search:GetText()~="")
    for i,button in ipairs(side.filters) do
        local chosen=side.mode==filters[i]
        ui:Style(button,chosen and "active" or "base",chosen and "ink" or "soft")
        for _,part in ipairs(button.fill.parts) do part:SetShown(chosen) end
    end
    local extra=side.mode==filters[4] or side.mode==filters[5]
    side.filter.hint=ns.L(extra and side.mode or "Filter conversations")
    ui:Color(side.filter.icon,extra and "ink" or "soft")
    side.folder.hint=side.activeFolder and ui:FolderLabel(side.activeFolder) or ns.L("Manage folders")
    ui:Color(side.folder.icon,side.activeFolder and "ink" or "soft")
end

function UI:RefreshSidebar(reveal)
    local side = self.side
    if not side or not side:IsVisible() then return end
    if not side.limit or side.masked~=self.opts.streamer then self:LayoutSidebarControls() end
    -- Search and filters are flat lists, including chats in collapsed sections.
    -- The rail has its own unread switch, so hidden filters never trap a chat.
    local query = side.rail and "" or side.search:GetText():lower()
    local grouped = not side.rail and query=="" and side.mode=="All" and not side.activeFolder
    local list, counts, unread = sorted(self,query,false,grouped)
    controls(self,side,unread)
    side.list=list
    local pins=grouped and not side.collapsed[1] and counts[1] or 0
    local target = side.selected or reveal and self.store.active
    local index
    if target then
        for i,t in ipairs(list) do if t==target then index=i break end end
        if not index then side.selected=nil end
    end

    -- Keep one band of three tiles in place while paging ordinary chats.
    -- Extra pins and favorites page independently without starving the list.
    local pages=math.ceil(pins/columns)
    local page=index and index<=pins and math.floor((index-1)/columns) or side.shelfPage
    page=math.max(0,math.min(page,pages-1))
    if pins>0 then side.shelfPage=page end
    side.shelfBack:SetShown(pages>1)
    side.shelfNext:SetShown(pages>1)
    side.shelfBack:SetEnabled(page>0)
    side.shelfNext:SetEnabled(page+1<pages)
    local width=side:GetWidth()
    -- Reserve a full whisper row above the pager even with four channels
    -- and the pin shelf at the minimum window height.
    local space=side:GetHeight()-top-bottom-header-side.stride
    if pins>0 then space=space-header-shelfHeight end
    local start=self:LayoutChannelRows(top,pins>0,space)
    self:RefreshChannelButtons()
    place(side.shelfBack,width-58,start)
    place(side.shelfNext,width-35,start)
    place(side.filterLabel,10,start)
    place(side.empty,10,start)
    local y=heading(self,1,grouped and counts[1] or 0,start,pages>1)
    local row=1
    if pins>0 then
        local step=(width-20)/columns
        for i=1,math.min(columns,pins-page*columns) do
            self:BindSidebarRow(side.rows[row],list[page*columns+i],10+(i-1)*step,y,step-3,shelfHeight-4,true)
            row=row+1
        end
        y=y+shelfHeight
    end
    local name="Whispers"
    for _,t in ipairs(list) do
        if t.room then name="Conversations" break end
    end
    side.headings[2].caption:SetText(ns.L(name))
    y=heading(self,2,grouped and counts[2] or 0,y)
    local label=side.activeFolder and self:FolderLabel(side.activeFolder) or ns.L(side.mode)
    local filtered=not side.rail and (side.activeFolder~=nil or side.mode==filters[4] or side.mode==filters[5])
    side.filterLabel:SetShown(filtered)
    side.filterLabel:SetText(filtered and label or "")
    if filtered then y=y+header end

    local total=#list-pins
    local available=side:GetHeight()-y-bottom
    side.limit=math.max(1,math.min(#side.rows-row+1,math.floor(available/side.stride)))
    local last=math.max(0,total-side.limit)
    local offset=math.min(last,math.max(0,side.offset or 0))
    if index and index>pins then
        offset=math.max(index-pins-side.limit,math.min(offset,index-pins-1))
    end
    side.offset=offset
    side.up:SetEnabled(offset>0)
    side.down:SetEnabled(offset<last)
    side.up:SetShown(last>0)
    side.down:SetShown(last>0)
    side.total:SetShown(not side.rail and (last>0 or #list==0))
    side.total:SetText(total>0 and ("%d – %d / %d"):format(offset+1,math.min(total,offset+side.limit),total)
        or ns.L(counts[1]+counts[2]>0 and "Collapsed" or "No matches"))
    side.empty:SetShown(side.rail and side.onlyUnread and #list==0)
    local boundary=counts[1]-offset
    local separate=side.rail and boundary>0 and boundary<math.min(side.limit,total-offset)
    side.separator:SetShown(separate)
    if separate then place(side.separator,14,y+boundary*side.stride-2) end
    for i=1,math.min(total-offset,side.limit) do
        local t=list[pins+offset+i]
        local x=side.rail and 5 or 10
        self:BindSidebarRow(side.rows[row],t,x,y,width-(side.rail and 10 or 23),side.stride-4,side.rail)
        y=y+side.stride
        row=row+1
    end
    for i=row,#side.rows do self:BindSidebarRow(side.rows[i],nil) end
    self:RefreshTypingSidebar()
end

function UI:LayoutSidebar(w,h)
    local side=self.side
    self.splitLayout=self.opts.layout=="split" and w>=820
    self.splitVisible=self.splitLayout and self:FirstChannel()~=nil
    local sidebar=self.opts.layout~="tabs" and not self.splitLayout
    local width = sidebar and math.min(self.opts.sidebarWidth,w-520) or 0
    if width<180 then width=0 end
    local rail=width>0 and self.opts.sidebarRail
    if rail then width=64 end
    if side.rail~=rail then
        side.cancelDrag()
        side.rail,side.selected,side.offset,side.onlyUnread=rail,nil,0,false
    end
    self.sidebarVisible=width>0
    side.status:SetShown(self.sidebarVisible)
    side.view:SetShown(self.sidebarVisible)
    side.status:SetWidth(w-width-173)
    place(side.view,w-width-148,4)
    if self.splitVisible then width=w-520 end
    place(self.chat,width,44)
    place(self.compose,width+(w-width-520)/2,44+(h-354)/2)
    self:LayoutChannels(w,h,width)
    if self.splitVisible then return w-width end
    if width==0 then return w end
    place(side,0,44)
    side:SetSize(width,h)
    -- Settings can change the split while chat is hidden. Fit the controls
    -- to the visible sidebar on the next refresh, including Back from Layout.
    side.limit=nil
    return w-width
end

function UI:LayoutSidebarControls()
    local side=self.side
    local width,h=side:GetWidth(),side:GetHeight()
    local rail=side.rail
    side.stride=rail and 48 or self.opts.sidebarCompact and 31 or 47
    side.masked=self.opts.streamer
    side.railSearch:SetShown(rail)
    side.railUnread:SetShown(rail)
    side.railLine:SetShown(rail)
    side.filter:SetShown(not rail)
    side.folder:SetShown(not rail and not self.opts.streamer)
    side.drag:SetShown(not rail and not self.opts.lock)
    for _,button in ipairs(side.filters) do button:SetShown(not rail) end
    place(side.drop,width,40)
    place(side.down,width-(rail and 32 or 42),h-33)
    place(side.up,rail and 2 or 8,h-33)
    -- Hiding a focused edit box can synchronously run OnEditFocusLost.
    side.limit=1
    side.search:SetShown(not rail)
    if rail then return end
    local searchWidth=width-(self.opts.streamer and 23 or 56)
    for _,button in ipairs(side.headings) do button.labelWidth=nil end
    self:ResizeEdit(side.search,searchWidth)
    place(side.clear,searchWidth-29,4)
    place(side.folder,width-43,6)
    local x,room=9,0
    for size=11,10,-1 do
        room=width-49
        for _,button in ipairs(side.filters) do
            self:Font(button.caption,size,true)
            room=room-math.ceil(button.caption:GetUnboundedStringWidth())
        end
        if room>=6 then break end
    end
    for _,button in ipairs(side.filters) do
        local w=math.ceil(button.caption:GetUnboundedStringWidth())+room/3
        place(button,x,43)
        x=x+w+2
        button:SetWidth(w)
        button.fill:Fit(w,25)
        place(button.caption,0,0)
        button.caption:SetWidth(w)
    end
    place(side.filter,width-34,43)
    side.filterLabel:SetWidth(width-23)
    place(side.total,40,h-33)
    side.total:SetWidth(width-84)
    place(side.drag,width-7,0)
    side.drag:SetHeight(h-12)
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
        local shelf = hovered(side.shelfBack) and -1 or hovered(side.shelfNext) and 1
        side.hoverTime = (step or page or shelf) and side.hoverTime+delta or 0
        if side.hoverTime>=.45 then
            if page then showPage(drop.index+page)
            elseif shelf then side.shelfPage=side.shelfPage+shelf ui:RefreshSidebar()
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

function UI:BuildSidebar()
    local side=self:Frame(self.frame,0,44,220,354)
    self.side=side
    side.status=self:Text(self.chat,17,4,330,30,"",13,"soft")
    side.view=self:Button(self.chat,372,4,132,30,"View contact",function() self:ShowProfile(self.store.active) end)
    side:Hide()
    side.rows,side.headings,side.collapsed,side.mode={},{},{},"All"
    side.filters,side.shelfPage={},0
    side.search=self:Edit(side,10,5,197,34,"Search chats",100)
    side.search:SetTextInsets(14,32,0,0)
    side.clear=self:Button(side.search,168,4,24,26,"",function()
        side.search:SetText("")
        side.search:SetFocus()
    end,"Clear search","Close")
    local function setMode(mode)
        side.mode,side.offset,side.selected=mode,0,nil
        self:RefreshSidebar()
    end
    for i=1,3 do
        local mode=filters[i]
        local button=self:Button(side,10,43,54,25,mode,function() setMode(mode) end,mode)
        self:Font(button.caption,11,true)
        side.filters[i]=button
    end
    side.filter=self:Button(side,10,43,24,25,"",function(button)
        MenuUtil.CreateContextMenu(button,function(_,root)
            for _, mode in ipairs(filters) do
                root:CreateButton(ns.L(mode),function() setMode(mode) end)
            end
        end)
    end,"Filter conversations","Filter")
    side.filterLabel=self:Text(side,10,top,197,header,"",11,"ink","LEFT",true)
    side.folder=self:Button(side,112,6,30,32,"",function() self:Folders() end,"Manage folders","Folder")
    side.railSearch=self:Button(side,10,0,44,22,"",function()
        self:SetOption(ns.fields.sidebarRail,false)
        side.search:SetFocus()
    end,"Search chats","Find")
    local function toggleUnread()
        side.onlyUnread,side.offset=not side.onlyUnread,0
        self:RefreshSidebar()
    end
    side.railUnread=self:Button(side,10,23,44,22,"",toggleUnread,"Unread chats","Envelope")
    side.unreadBadge=self:SidebarBadge(side.railUnread)
    local function railLine()
        local line=side:CreateTexture(nil,"BORDER")
        line:SetColorTexture(1,1,1,1)
        line:SetSize(36,1)
        self:Color(line,"edge")
        return line
    end
    side.railLine,side.separator=railLine(),railLine()
    side.empty=self:Button(side,10,top,44,32,"",toggleUnread,"Show all chats","Left")
    local function pageShelf(delta)
        side.selected=nil
        side.shelfPage=side.shelfPage+delta
        self:RefreshSidebar()
    end
    side.shelfBack=self:Button(side,0,top,22,header,"",function() pageShelf(-1) end,"Previous","Left")
    side.shelfNext=self:Button(side,0,top,22,header,"",function() pageShelf(1) end,"Next","Right")
    side.shelfBack.icon:SetSize(13,13)
    side.shelfNext.icon:SetSize(13,13)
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
        heading.count=self:Text(heading,158,0,24,header,"",11,"soft","RIGHT")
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
        local index=1
        local anchor=side.selected or side.rows[1].thread
        for i,t in ipairs(side.list) do if t==anchor then index=i break end end
        if not side.selected and step==1 then index=index-1 end
        side.selected=side.list[(index+step-1)%#side.list+1]
        self:RefreshSidebar()
    end)
    side.search:SetScript("OnEnterPressed",function()
        local t=side.selected or side.rows[1].thread
        if t then self:ShowThread(t,true) end
    end)
    side:EnableMouseWheel(true)
    side:SetScript("OnMouseWheel",function(_,d)
        if side.shelfNext:IsShown() then
            for i=1,columns do
                local b=side.rows[i]
                if b.tile and b:IsMouseOver() then pageShelf(-d) return end
            end
        end
        shift(-d)
    end)
    for i=1,26 do
        side.rows[i]=self:BuildSidebarRow(side,startDrag,stopDrag)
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
    self:BuildChannelWorkspace()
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
    if self.opts.layout~="sidebar" then add("Show sidebar",function() self:SetOption(ns.fields.layout,"sidebar") end) end
    if self.opts.layout~="tabs" then add("Show tabs",function() self:SetOption(ns.fields.layout,"tabs") end) end
    if not self.splitLayout then add("Show split view",function() self:SetOption(ns.fields.layout,"split") end) end
    self:ChannelMenu(root)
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
