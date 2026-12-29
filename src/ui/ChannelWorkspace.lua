local _, ns = ...
local UI = ns.UI

local labels = {PARTY="Party", RAID="Raid", GUILD="Guild"}
local colors = {PARTY={.67,.72,1}, RAID={1,.58,.25}, GUILD={.32,.92,.58}}
local dark = {PARTY={.2,.31,.77}, RAID={.70,.30,.04}, GUILD={.02,.44,.26}}

function UI:ChannelIcon(id)
    return id=="PARTY" and "Contacts" or labels[id]
end

function UI:ChannelLabel(id)
    return ns.L(labels[id])
end

function UI:ChannelColor(id)
    if self.opts.highContrast then return 1,1,1 end
    local hex=self:Hex("base")
    local light=tonumber(hex:sub(1,2),16)*.30+tonumber(hex:sub(3,4),16)*.59+tonumber(hex:sub(5,6),16)*.11>150
    return unpack((light and dark or colors)[id])
end

local function place(object,x,y)
    object:ClearAllPoints()
    object:SetPoint("TOPLEFT",object:GetParent(),"TOPLEFT",x,-y)
end

local function makeButton(ui,parent,id)
    local b = ui:Button(parent,0,0,100,28,"",function() ui:ShowChannel(id) end)
    b.caption:SetText(ui:ChannelLabel(id))
    b.symbol = ui:Icon(b,5,4,17,ui:ChannelIcon(id))
    b.draft = ui:Icon(b,0,0,12,"Compose","ink")
    b.badge = ui:SidebarBadge(b)
    b.marker = b:CreateTexture(nil,"BORDER")
    return b
end

local function fitButton(ui,b,x,y,w,h)
    place(b,x,y)
    b:SetSize(w,h)
    b.fill:Fit(w,h)
    ui:Font(b.caption,12,true)
    b.caption:SetJustifyH("LEFT")
    b.caption:SetHeight(h)
    place(b.caption,30,0)
    place(b.symbol,7,(h-17)/2)
    place(b.marker,0,4)
    b.marker:SetSize(3,h-8)
end

local function decorate(ui,b,id,selected,unread)
    local room=ui.channels[id]
    local w,h=b:GetWidth(),b:GetHeight()
    local draft=room.draft~="" and not ui.opts.streamer
    local available=room.available and not ui.opts.streamer
    ui:Style(b,selected and "active" or "panel",available and "text" or "soft")
    b.marker:SetShown(selected)
    b.marker:SetColorTexture(ui:ChannelColor(id))
    b.symbol:SetVertexColor(ui:ChannelColor(id))
    b.symbol:SetAlpha(available and 1 or .55)
    if selected then b.caption:SetTextColor(ui:ChannelColor(id)) end
    ui:SetSidebarBadge(b.badge,unread,w-5,(h-18)/2)
    local right=w-6-(unread>0 and b.badge:GetWidth()+3 or 0)
    b.draft:SetShown(draft)
    place(b.draft,right-13,(h-12)/2)
    local space=right-31-(draft and 15 or 0)
    -- Prefer the symbol to a clipped label on a small tab with a large badge.
    local wide=b.caption:GetUnboundedStringWidth()<=space
    b.caption:SetShown(wide)
    b.caption:SetWidth(math.max(1,space))
    b.hint=ui:ChannelLabel(id)
    if not available then b.hint=b.hint.." • "..ns.L(ui.opts.streamer and "Streamer mode" or "This channel is unavailable.") end
    if draft then b.hint=b.hint.." • "..ns.L("Draft") end
end

function UI:RefreshChannelButtons()
    local side,total=self.side,0
    for _,id in ipairs(ns.channelIDs) do
        local unread=self.opts.streamer and 0 or self.channels[id].unread
        local selected=self.channelID==id and self.channelPane:IsShown()
        total=total+unread
        if side:IsShown() and not side.rail then decorate(self,side.channels[id],id,selected,unread) end
        if self.channelTabs[id]:IsShown() then decorate(self,self.channelTabs[id],id,selected,unread) end
    end
    if side.rail then self:SetSidebarBadge(side.channelsMenu.badge,total,44,0) end
end

function UI:ChannelsChanged(id)
    if self.channelPane:IsVisible() and (not id or id==self.channelID) then
        self:RefreshChannelPane()
    end
    if self.frame:IsShown() then self:RefreshChannelButtons() end
end

function UI:LeaveChannel()
    self:ShowThread(self.store.active or self.store.tabs[1])
end

function UI:ShowChannel(id)
    if not labels[id] then return end
    self.side.search:ClearFocus()
    self.channelID=id
    if self.splitVisible then
        -- The channel tabs never select, mark read, or reload the adjacent
        -- whisper. An explicit switch also stops typing into that recipient.
        if not self.chat:IsVisible() and not self.compose:IsVisible() then
            self:ShowThread(self.store.active,false,nil,nil,"peek")
        end
        self.channels:Refresh()
        self.input:ClearFocus()
        self.nameBox:ClearFocus()
        self:RefreshChannelPane()
        self:RefreshChannelButtons()
    else
        self:Panel(self.channelPane)
    end
end

function UI:ChannelMenu(root)
    for _,id in ipairs(ns.channelIDs) do
        local room=self.channels[id]
        local count=not self.opts.streamer and room.unread>0 and " ("..room.unread..")" or ""
        root:CreateButton(self:ChannelLabel(id)..count,function() self:ShowChannel(id) end)
    end
end

function UI:BuildChannelWorkspace()
    self.channels=ns.NewChannels()
    self:BuildChannelPane()
    local side,pane=self.side,self.channelPane
    side.channels,self.channelTabs={},{}
    for _,id in ipairs(ns.channelIDs) do
        side.channels[id]=makeButton(self,side,id)
        self.channelTabs[id]=makeButton(self,pane,id)
    end
    side.channelsMenu=self:Button(side,10,46,44,22,"",function(button)
        MenuUtil.CreateContextMenu(button,function(_,root) self:ChannelMenu(root) end)
    end,"Channels","Chat")
    side.channelsMenu.badge=self:SidebarBadge(side.channelsMenu)
    self.channelWhispers=self:Button(pane,0,4,96,30,"Whispers",function() self:LeaveChannel() end)
    self.channelDivider=pane:CreateTexture(nil,"BORDER")
    self.channelDivider:SetColorTexture(1,1,1,1)
    self:Color(self.channelDivider,"edge")
end

-- Keep the channel buttons in a fixed band above whisper pins. At minimum
-- height a shelf leaves room for one whisper row even with three pinned tiles.
function UI:LayoutChannelRows(y,pinned)
    local side=self.side
    local height=side:GetHeight()
    local width=side:GetWidth()-23
    local stride=height>=400 and 33 or pinned and 23 or 26
    side.channelsMenu:SetShown(side.rail)
    for i,id in ipairs(ns.channelIDs) do
        local b=side.channels[id]
        b:SetShown(not side.rail)
        if not side.rail then
            fitButton(self,b,10,y+(i-1)*stride,width,stride-3)
        end
    end
    if side.rail then return y end
    return y+3*stride+2
end

-- With a sidebar the selected channel takes the normal transcript's place.
-- Without one the channel pane has its own tab row and a route back to whispers.
function UI:LayoutChannels(w,h,offset)
    local split=self.splitVisible
    local tabs=not self.sidebarVisible
    local width=split and offset or w-offset
    self:LayoutChannelPane(split and 0 or offset,44,width,h,tabs)
    self.channelDivider:SetShown(split)
    place(self.channelDivider,width-1,5)
    self.channelDivider:SetSize(1,h-10)
    local step=(width-16)/(split and 3 or 4)
    for i,id in ipairs(ns.channelIDs) do
        local b=self.channelTabs[id]
        b:SetShown(tabs)
        if tabs then fitButton(self,b,10+(i-1)*step,4,step-4,30) end
    end
    local back=self.channelWhispers
    back:SetShown(tabs and not split)
    if back:IsShown() then
        place(back,10+3*step,4)
        back:SetWidth(step-4)
        back.fill:Fit(step-4,30)
        back.caption:SetWidth(step-10)
    end
end

function UI:DisplayChannels()
    local panel=self.currentPanel
    local workspace=panel==self.chat or panel==self.compose or panel==self.channelPane
    self.side:SetShown(workspace and self.sidebarVisible)
    local show=workspace and (self.splitVisible or panel==self.channelPane)
    self.channelPane:SetShown(show)
    if show then
        self.channels:Refresh()
        if not self.channelID then
            self.channelID=self.channels.RAID.available and "RAID" or self.channels.PARTY.available and "PARTY" or "GUILD"
        end
        self:RefreshChannelPane()
    end
    if self.side:IsVisible() then self:RefreshSidebar() else self:RefreshChannelButtons() end
end
