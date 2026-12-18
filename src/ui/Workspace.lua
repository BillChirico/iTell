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

-- A typing update only touches the bound rows. Preserve search, unread
-- counts and the preview or draft on the second line.
function UI:RefreshTypingSidebar()
    local side = self.side
    if not side or not side:IsVisible() then return end
    for _, row in ipairs(side.rows) do
        if row.thread and not self.opts.streamer and ns.IsTyping(row.thread) then
            local x = row:GetWidth()-33
            if not row.typing then
                row.typing = self:TypingDots(row, x, 25, true)
                self:Round(row.typing, -3, -2, 28, 16, 7, "base")
            else
                place(row.typing, x, 25)
                row.typing:Show()
            end
            row.detail:SetWidth(row:GetWidth()-50)
        elseif row.typing and row.typing:IsShown() then
            row.typing:Hide()
            row.detail:SetWidth(row:GetWidth()-16)
        end
    end
end

local function rank(t)
    return t.pinned and 1 or t.favorite and 2 or 3
end

local sections = {"Pinned","Favorites","Recent"}
local function sorted(ui,query,unread)
    local list = {}
    -- The minimized strip also covers unread history when tab restoration is off.
    local source = unread and ui.store.threads or ui.store.tabs
    for _, t in pairs(source) do
        if not t.request and (not unread or t.unread>0)
            and (query=="" or ui:Label(t):lower():find(query,1,true)
                or not ui.opts.streamer and (t.tag or t.name):lower():find(query,1,true)) then
            list[#list+1] = t
        end
    end
    table.sort(list,function(a,b)
        if rank(a)~=rank(b) then return rank(a)<rank(b) end
        if a.pinned and a.tab~=b.tab then return (a.tab or math.huge)<(b.tab or math.huge) end
        if a.serial~=b.serial then return a.serial>b.serial end
        return a.key<b.key
    end)
    return list
end

function UI:RefreshSidebar(reveal)
    local side = self.side
    if not side or not side:IsVisible() then return end
    if not side.limit then self:LayoutSidebarControls() end
    local current=self.store.active
    local detail=current and self:ContactHint(current) or ""
    side.status:SetText(detail~="" and detail or current and (current.tag and "Battle.net" or ns.L("Character")) or "")
    local list = sorted(self,side.search:GetText():lower())
    local last = math.max(0,#list-side.limit)
    local offset = math.min(last,math.max(0,side.offset or 0))
    if reveal then
        for i,t in ipairs(list) do
            if t==self.store.active and (i<=offset or i>offset+side.limit) then offset=math.min(last,i-1) end
        end
    end
    side.offset = offset
    side.up:SetEnabled(offset>0)
    side.down:SetEnabled(offset<last)
    side.total:SetText(#list>0 and ("%d – %d / %d"):format(offset+1,math.min(#list,offset+side.limit),#list) or ns.L("No matches"))
    local y, section = 45
    for i,b in ipairs(side.rows) do
        local t = i<=side.limit and list[i+offset] or nil
        b.thread = t
        b:SetShown(t~=nil)
        b.group:Hide()
        if t then
            if section~=rank(t) then
                section=rank(t)
                b.group:SetText(ns.L(sections[section]))
                place(b.group,17,y)
                b.group:Show()
                y=y+19
            end
            place(b,10,y)
            y=y+47
            local active = t==self.store.active
            self:Style(b,active and "active" or "panel",active and "ink" or "text")
            b.caption:SetText(self:Label(t))
            self:StyleContact(t,b.caption,true)
            local line=t.lines[#t.lines]
            local text=self.store:HistoryPreview(t,line)
            local draft=self.store:HasDraft(t)
            b.detail:SetText(text and line and ns.PlainText(text) or draft and ns.L("Draft") or "")
            b.meta:SetText(t.unread>0 and tostring(t.unread) or line and self.opts.clock~="off"
                and date(self.opts.clock=="12h" and "%I:%M %p" or "%H:%M",line.at) or "")
            self:Color(b.meta,t.unread>0 and "ink" or "soft")
            if t.unread>0 then self:ContactColor(t,b.meta,true) end
            local info=self:ContactHint(t)
            b.hint=(info~="" and info.."\n" or "")..ns.L("Right-click for options • Middle-click to close")
        else
            b.caption:SetText("")
            b.detail:SetText("")
            b.meta:SetText("")
            b.hint=nil
        end
    end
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
    side.limit=math.min(#side.rows,math.floor((h-45-57-40)/47))
    self:ResizeEdit(side.search,width-23)
    place(side.down,width-42,h-36)
    place(side.up,8,h-36)
    place(side.total,40,h-36)
    side.total:SetWidth(width-84)
    place(side.drag,width-7,0)
    side.drag:SetHeight(h-12)
    side.drag:SetShown(not self.opts.lock)
    for _,b in ipairs(side.rows) do
        b:SetWidth(width-23)
        b.fill:Fit(width-23,43)
        b.caption:SetWidth(width-100)
        b.detail:SetWidth(width-39)
        place(b.meta,width-90,2)
    end
end

function UI:BuildSidebar()
    local side=self:Frame(self.chat,-220,0,220,354)
    self.side=side
    side.status=self:Text(self.chat,17,4,330,30,"",13,"soft")
    side.view=self:Button(self.chat,372,4,132,30,"View contact",function() self:ShowProfile(self.store.active) end)
    side:Hide()
    side.rows={}
    side.search=self:Edit(side,10,5,197,34,"Search chats",100)
    local function shift(delta)
        side.offset=(side.offset or 0)+delta
        self:RefreshSidebar()
    end
    side.search.changed=function() side.offset=0 self:RefreshSidebar() end
    side.search:SetScript("OnEnterPressed",function()
        local t=side.rows[1].thread
        if t then self:ShowThread(t,true) end
    end)
    side:EnableMouseWheel(true)
    side:SetScript("OnMouseWheel",function(_,d) shift(-d) end)
    for i=1,15 do
        local b=self:TabButton(side,10,45,197,43)
        b.group=self:Text(side,17,45,150,18,"",11,"ink")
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
    add(self.opts.layout=="tabs" and "Show sidebar" or "Show tabs",function()
        self:SetOption(ns.fields.layout,self.opts.layout=="tabs" and "sidebar" or "tabs")
    end)
    add("Switch conversation",function() self:SwitchChat() end)
    add("Saved messages",function() self:FilteredHistory({star=true,messages=true}) end)
    add("Unfinished drafts",function() self:FilteredHistory({drafts=true}) end)
    add("Contacts",function() self:ContactLists() end)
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

function UI:LauncherLook()
    self.launcher.icon:SetTexture("Interface\\AddOns\\iTell\\media\\textures\\"..self.opts.launchStyle..".tga")
    self.launchBorder:SetShown(self.opts.launchRing)
    if not self.opts.motion or not self.opts.pulse then self.launcher:SetAlpha(1) end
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
