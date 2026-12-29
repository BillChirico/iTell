local _, ns = ...
local UI = ns.UI

local function place(object, x, y)
    object:ClearAllPoints()
    object:SetPoint("TOPLEFT",object:GetParent(),"TOPLEFT",x,-y)
end

function UI:BuildBackground()
    local f = self.frame
    self.shadow = self:Round(f,3,6,524,402,19,"shadow")
    self.border = self:Round(f,-1,-1,522,400,18,"edge")
    self.base = self:Round(f,0,0,520,398,17,"base","BORDER")
end

function UI:LayoutWindow(w,h)
    local writingChannel=self.channelPane.input:HasFocus()
    self.shadow:Fit(w+4,h+4)
    self.border:Fit(w+2,h+2)
    self.base:Fit(w,h)
    self.toolbar:SetWidth(w)
    self.editor:SetSize(w,h)
    self.settings:SetSize(w,h-44)
    for _, panel in ipairs({self.history,self.notifications,self.profile,self.storage,self.sharedLinks,self.followups,self.library,self.groupPanel}) do
        place(panel,(w-520)/2,44+(h-398)/2)
    end
    for i, object in ipairs({self.minimize,self.optionsButton,self.historyButton,self.newButton,self.alertButton,self.all,self.sidebarToggle}) do
        place(object,w-50-(i-1)*41,6)
    end
    self.sidebarToggle.hint = ns.L(self.opts.sidebarRail and "Expand sidebar" or "Collapse to slim rail")
    self:Color(self.sidebarToggle.icon, self.opts.sidebarRail and "ink" or "soft")
    place(self.grip,w-16,h-16)
    h = h-44
    local chatWidth = self:LayoutSidebar(w,h)
    place(self.whatsNew,w-370-(self.sidebarVisible and 41 or 0),9)
    w = chatWidth
    self.chat:SetSize(w,h)
    place(self.right,w-29,4)
    local slot = (w-58)/self.opts.tabCount
    for i,b in ipairs(self.tabs) do
        place(b,32+(i-1)*slot,4)
        b:SetWidth(slot-6)
        b.fill:Fit(slot-6,30)
    end
    self.recipient:SetWidth(w-302)
    self.recipientHint:SetWidth(w-302)
    place(self.find,w-282,41)
    place(self.latest,w-249,43)
    place(self.mute,w-150,43)
    place(self.closeTab,w-72,43)
    place(self.error,(w-360)/2,h-102)
    place(self.quick,12,h-45)
    place(self.bytes,w-160,h-64)
    place(self.delivery,58,h-64)
    place(self.send,w-51,h-48)
    place(self.reveal,(w-190)/2,h-48)
    self:LayoutComposer(w,h)
    self:LayoutLog(w,h)
    if self.splitVisible and self.currentPanel==self.channelPane and self.frame:IsShown() then
        self:ShowThread(self.store.active,false,nil,nil,"peek")
        if writingChannel and self.channelPane.input:IsVisible() then self.channelPane.input:SetFocus() end
    elseif not self.splitVisible and writingChannel and self.currentPanel~=self.channelPane then
        self:Panel(self.channelPane)
    else
        self:DisplayChannels()
    end
    if self.ApplyExtras then self:ApplyExtras() end
    self:UpdateTabs(true)
end

function UI:ApplyLook(fitSidebar)
    local opts, size = self.opts, self.store.db.size
    self.retryFont = false
    for object, role in pairs(self.colors) do
        self:Color(object, role)
        if object.iTellSize then self:Font(object, object.iTellSize, object.iTellEmphasis) end
    end
    local sidebar = opts.layout=="sidebar"
    local split = opts.layout=="split"
    local minWidth = split and 920 or 520 + (sidebar and opts.sidebarWidth or 0)
    local w,h = minWidth,398
    if (sidebar or split) and fitSidebar then
        -- Split the current window, growing only when chat would be too narrow.
        -- The sidebar may have been squeezed below the selected width by a resize.
        w,h = math.max(minWidth,self.frame:GetWidth()),self.frame:GetHeight()
        if size or w>minWidth then self.store.db.size={w=w,h=h} end
    elseif type(size)=="table" and type(size.w)=="number" and type(size.h)=="number"
        and size.w>=520 and size.w<=1040 and size.h>=398 and size.h<=860 then
        w,h = size.w,size.h
    end
    self:LauncherLook()
    self.frame:SetScale(opts.scale / 100 * (opts.compact and .84 or 1))
    self.launcher:SetScale(opts.buttonSize/44)
    self.frame:SetAlpha(1)
    self.grip:SetShown(not opts.lock and self.canSize)
    self.frame:SetSize(w,h)
    for _, piece in ipairs(self.border.parts) do piece:SetShown(opts.border) end
    for _, piece in ipairs(self.shadow.parts) do piece:SetShown(opts.shadow) piece:SetAlpha(.38) end
    self:LayoutWindow(w,h)
    if self.changelog and self.changelog:IsShown() then self:RenderChangelog(self.changelog.index) end
end

function UI:CheckIdle()
    local timeout = self.opts.autoClose*60
    local now = time()
    if timeout>0 then
        self:CloseWhere(function(t)
            return t~=self.store.active and not self:HasPopout(t) and not t.pinned and t.unread==0 and not self.store:HasDraft(t)
                and t.activity and now-t.activity>=timeout
        end)
    end
    if not self.chat:IsVisible() then return end
    if self.store.active then self:UpdateMute(self.store.active) end
    self:UpdateTabs()
end

function UI:EnableSizing()
    local f = self.frame
    self.grip = self:Button(f,504,382,16,16,"",nil,"Resize iTell","Grip")
    self.grip.icon:SetSize(12,12)
    self.canSize = f.SetResizable ~= nil and f.SetResizeBounds ~= nil
    if self.canSize then
        f:SetResizable(true)
        f:SetResizeBounds(520,398,1040,860)
        self.grip:RegisterForDrag("LeftButton")
        self.grip:SetScript("OnDragStart",function()
            if not self.opts.lock then f:StartSizing("BOTTOMRIGHT") end
        end)
        self.grip:SetScript("OnDragStop",function()
            f:StopMovingOrSizing()
            self.store.db.size={w=f:GetWidth(),h=f:GetHeight()}
            local point, _, relative, x, y = f:GetPoint()
            self.store.db.window = {point=point,relative=relative,x=x,y=y}
        end)
        f:SetScript("OnSizeChanged",function(_,w,h) self:LayoutWindow(w,h) end)
    end
    local elapsed = 0
    f:SetScript("OnUpdate",function(_,dt)
        if self.dragTab then
            local delta=self.left:IsVisible() and self.left:IsMouseOver() and -1
                or self.right:IsVisible() and self.right:IsMouseOver() and 1
            self.dragElapsed=delta and (self.dragElapsed or 0)+dt or 0
            if self.dragElapsed>=.45 then
                self.page=self.page+delta
                self.dragElapsed=0
                self:UpdateTabs()
            end
        end
        if not self.opts.fade then return end
        elapsed=elapsed+dt
        if elapsed<.15 then return end
        if f:IsMouseOver() or self.input:HasFocus() or self.channelPane.input:HasFocus() or self.search:HasFocus() or self.nameBox:HasFocus()
            or self.groupPanel.box:HasFocus() or self.lineTools.query:HasFocus() or self.lineTools.copy:HasFocus()
            or self.library.search:HasFocus() or self.sharedLinks.copy:HasFocus() or self.sharedLinks.search:HasFocus() or self.noticeSearch:HasFocus() or self.side.search:HasFocus() or self.PreferencesBusy and self:PreferencesBusy()
            or self.settings.custom.hex:HasFocus() or self.editor:IsShown() then
            self.idle=0
        else
            self.idle=(self.idle or 0)+elapsed
        end
        elapsed=0
        f:SetAlpha(self.idle>5 and .45 or 1)
    end)
    if C_Timer and C_Timer.NewTicker then
        self.idleTimer=C_Timer.NewTicker(30,function() self:CheckIdle() end)
    end
end
