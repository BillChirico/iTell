local _, ns = ...
local UI = ns.UI

local labels = {PARTY="Party", RAID="Raid", INSTANCE_CHAT="Instance", GUILD="Guild"}
local colors = {PARTY={.67,.72,1}, RAID={1,.58,.25}, INSTANCE_CHAT={.20,.84,1}, GUILD={.32,.92,.58}}
local dark = {PARTY={.2,.31,.77}, RAID={.70,.30,.04}, INSTANCE_CHAT={.01,.40,.55}, GUILD={.02,.44,.26}}

function UI:ChannelIcon(id)
    return id=="PARTY" and "Contacts" or labels[id]
end

function UI:ChannelLabel(id)
    return ns.L(labels[id])
end

function UI:FirstChannel()
    local rooms=self.channels
    if rooms.INSTANCE_CHAT.available then return "INSTANCE_CHAT" end
    if rooms.RAID.available then return "RAID" end
    if rooms.PARTY.available then return "PARTY" end
    if rooms.GUILD.available then return "GUILD" end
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
    place(b.marker,0,4)
    b.marker:SetSize(3,h-8)
end

local function decorate(ui,b,id,selected,unread)
    local room=ui.channels[id]
    local w,h=b:GetWidth(),b:GetHeight()
    local draft=room.draft~="" and not ui.opts.streamer
    ui:Style(b,selected and "active" or "panel",ui.opts.streamer and "soft" or "text")
    b.marker:SetShown(selected)
    b.marker:SetColorTexture(ui:ChannelColor(id))
    b.symbol:SetVertexColor(ui:ChannelColor(id))
    b.symbol:SetAlpha(ui.opts.streamer and .55 or 1)
    if selected then b.caption:SetTextColor(ui:ChannelColor(id)) end
    ui:SetSidebarBadge(b.badge,unread,w-5,(h-18)/2)
    local right=w-6-(unread>0 and b.badge:GetWidth()+3 or 0)
    -- In a four-channel split, a 99+ badge can leave room only for the
    -- channel icon. The hover hint still identifies an unfinished draft.
    local pencil=draft and right>=39
    b.draft:SetShown(pencil)
    place(b.draft,right-13,(h-12)/2)
    local space=right-31-(pencil and 15 or 0)
    -- Prefer the symbol to a clipped label on a small tab with a large badge.
    local wide=b.caption:GetUnboundedStringWidth()<=space
    place(b.symbol,wide and 7 or math.max(5,(space+20)/2),(h-17)/2)
    b.caption:SetShown(wide)
    b.caption:SetWidth(math.max(1,space))
    b.hint=ui:ChannelLabel(id)
    if ui.opts.streamer then b.hint=b.hint.." • "..ns.L("Streamer mode") end
    if draft then b.hint=b.hint.." • "..ns.L("Draft") end
end

function UI:RefreshChannelButtons()
    local side,total=self.side,0
    for _,id in ipairs(ns.channelIDs) do
        local room=self.channels[id]
        if room.available then
            local unread=self.opts.streamer and 0 or room.unread
            local selected=self.channelID==id and self.channelPane:IsShown()
            total=total+unread
            if side:IsShown() and not side.rail then decorate(self,side.channels[id],id,selected,unread) end
            if self.channelTabs[id]:IsVisible() then decorate(self,self.channelTabs[id],id,selected,unread) end
        end
    end
    if side.rail then self:SetSidebarBadge(side.channelsMenu.badge,total,44,0) end
end

function UI:ChannelsChanged(id)
    if not id then return self:DisplayChannels(true) end
    if self.channelPane:IsVisible() and id==self.channelID then
        self:RefreshChannelPane()
    end
    if self.frame:IsShown() then self:RefreshChannelButtons() end
end

function UI:LeaveChannel()
    self:ShowThread(self.store.active or self.store.tabs[1])
end

function UI:ShowChannel(id)
    if not labels[id] then return end
    -- A menu can outlive the group it was built for.
    if self.channels:Refresh() then self:ChannelsChanged() end
    if not self.channels[id].available then return end
    self.side.search:ClearFocus()
    self.channelID=id
    if self.splitVisible then
        -- The channel tabs never select, mark read, or reload the adjacent
        -- whisper. An explicit switch also stops typing into that recipient.
        if not self.chat:IsVisible() and not self.compose:IsVisible() then
            self:ShowThread(self.store.active,false,nil,nil,"peek")
        end
        self.input:ClearFocus()
        self.nameBox:ClearFocus()
        self:RefreshChannelPane()
        self:RefreshChannelButtons()
    else
        self:Panel(self.channelPane)
    end
    return true
end

function UI:ChannelMenu(root)
    for _,id in ipairs(ns.channelIDs) do
        local room=self.channels[id]
        if room.available then
            local count=not self.opts.streamer and room.unread>0 and " ("..room.unread..")" or ""
            root:CreateButton(self:ChannelLabel(id)..count,function() self:ShowChannel(id) end)
        end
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

-- Give unused rows back to the whisper list, including the slim rail shortcut.
function UI:LayoutChannelRows(y,pinned,space)
    local side=self.side
    local height=side:GetHeight()
    local width=side:GetWidth()-23
    local stride=height>=400 and 33 or pinned and 23 or 26
    local count=0
    for _,id in ipairs(ns.channelIDs) do
        if self.channels[id].available then count=count+1 end
    end
    if count>0 then stride=math.min(stride,math.floor((space-2)/count)) end
    side.channelsMenu:SetShown(side.rail and count>0)
    for _,id in ipairs(ns.channelIDs) do
        local b=side.channels[id]
        b:SetShown(not side.rail and self.channels[id].available)
        if b:IsShown() then
            fitButton(self,b,10,y,width,stride-3)
            y=y+stride
        end
    end
    if side.rail then
        if count==0 then y=y-23 end
        place(side.railLine,14,y-6)
        return y
    end
    return count>0 and y+2 or y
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
end

function UI:LayoutChannelTabs()
    local tabs=not self.sidebarVisible
    local back=self.channelWhispers
    back:SetShown(tabs and not self.splitVisible)
    local count=back:IsShown() and 1 or 0
    for _,id in ipairs(ns.channelIDs) do
        local b=self.channelTabs[id]
        b:SetShown(tabs and self.channels[id].available)
        if b:IsShown() then count=count+1 end
    end
    if count==0 then return end
    local step=(self.channelPane:GetWidth()-16)/count
    local x=10
    for _,id in ipairs(ns.channelIDs) do
        local b=self.channelTabs[id]
        if b:IsShown() then
            fitButton(self,b,x,4,step-4,30)
            x=x+step
        end
    end
    if back:IsShown() then
        place(back,x,4)
        back:SetWidth(step-4)
        back.fill:Fit(step-4,30)
        back.caption:SetWidth(step-10)
    end
end

function UI:DisplayChannels(refreshed)
    local panel=self.currentPanel
    local workspace=panel==self.chat or panel==self.compose or panel==self.channelPane
    if workspace and not refreshed then self.channels:Refresh() end
    if self.channelID and not self.channels[self.channelID].available then
        self.channelPane.input:ClearFocus()
        self.channelID,self.returnChannel=nil,nil
        self:Badges()
    end
    local first=self:FirstChannel()
    -- Only gaining the first or losing the last channel resizes whispers.
    if self.splitLayout and self.splitVisible~=(first~=nil) then
        return self:LayoutWindow(self.frame:GetWidth(),self.frame:GetHeight())
    end
    if panel==self.channelPane and not self.channelID and self.frame:IsShown() then
        return self:ShowThread(self.store.active or self.store.tabs[1],false,nil,nil,"peek")
    end
    self.side:SetShown(workspace and self.sidebarVisible)
    local show=workspace and (self.splitVisible or panel==self.channelPane and self.channelID~=nil)
    self.channelPane:SetShown(show)
    if show then
        self.channelID=self.channelID or first
        self:LayoutChannelTabs()
        self:RefreshChannelPane()
    end
    if self.side:IsVisible() then self:RefreshSidebar() else self:RefreshChannelButtons() end
end
