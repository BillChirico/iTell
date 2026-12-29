local _, ns = ...
local UI = ns.UI

local function place(o,x,y)
    o:ClearAllPoints()
    o:SetPoint("TOPLEFT",o:GetParent(),"TOPLEFT",x,-y)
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

-- A single button pool serves the shelf, the rail and text results. The
-- unread badge and status flags sit above the artwork, outside its hit box.
function UI:SidebarBadge(parent)
    local badge = self:Frame(parent,0,0,18,18)
    badge.fill = self:Round(badge,0,0,18,18,8,"badge")
    badge.caption = self:Text(badge,0,0,18,18,"",11,"badgeText","CENTER",true)
    return badge
end

function UI:SetSidebarBadge(badge, count, right, y)
    badge:SetShown(count>0)
    badge.caption:SetText(count>99 and "99+" or count>0 and count or "")
    if count==0 then return end
    local w = math.max(18,math.ceil(badge.caption:GetUnboundedStringWidth())+6)
    badge.caption:SetWidth(w)
    badge:SetWidth(w)
    badge.fill:Fit(w,18)
    place(badge,right-w,y)
end

local function fitRow(ui, row)
    if not row.thread then return end
    local width = row:GetWidth()
    local typing = row.typing and row.typing:IsShown()
    local close = row.close:IsShown()
    local unread = row.thread.unread
    local compact = ui.opts.sidebarCompact
    row.meta:SetShown(false)
    row.badge:SetShown(unread>0 and not close)
    if row.tile then
        local y = row.avatar:GetHeight()-8
        place(row.close,width-20,0)
        place(row.star,1,1)
        place(row.pin,1,2)
        place(row.draft,1,y)
        place(row.muted,1,row.draft:IsShown() and y-14 or y)
        if typing then place(row.typing,width-25,y) end
        return
    end
    -- Reserve the name first. At minimum width the timestamp yields to
    -- flags, unread counts and the close button.
    local left = compact and 8 or 44
    local top = compact and 4 or 2
    local right = width-7
    place(row.close,width-25,top)
    if close then right=right-20 end
    if unread>0 and not close then right=right-row.badge:GetWidth()-3 end
    local space = right-left-(compact and typing and 29 or 0)
    for _, icon in ipairs(row.flags) do if icon:IsShown() then space=space-14 end end
    local meta = math.min(70,math.ceil(row.meta:GetUnboundedStringWidth())+2)
    if not close and unread==0 and space-meta>=44 then
        right=right-meta
        row.meta:SetWidth(meta)
        place(row.meta,right,top)
        row.meta:Show()
    end
    if typing then
        if compact then
            right=right-29
            place(row.typing,right+2,8)
        else
            place(row.typing,width-33,25)
        end
    end
    for _, icon in ipairs(row.flags) do
        if icon:IsShown() then
            right=right-14
            place(icon,right,top+4)
        end
    end
    place(row.caption,left,top)
    row.caption:SetWidth(math.max(10,right-left-3))
    row.detail:SetWidth(width-left-(typing and 39 or 8))
end

-- Only touch bound rows. A typing update must not refilter the list or
-- overwrite the preview, draft or unread count.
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
        fitRow(self,row)
    end
end

local function preview(ui, t, line, draft)
    if ns.Locked() then return "" end
    local text=line and ui.store:HistoryPreview(t,line)
    if not text then return draft and ns.L("Draft") or "" end
    local sender=line.out and ns.L("You") or line.author
    return (sender and sender..": " or "")..ns.PlainText(text)
end

local function hint(ui, t, row, text)
    local name=ui:Label(t)
    if t.alias and not ui.opts.streamer then name=name.." • "..(t.tag or t.name) end
    local parts = {name}
    local info = ui:ContactHint(t)
    if info~="" then parts[#parts+1]=info end
    if t.group and not ui.opts.streamer then parts[#parts+1]=ui:FolderLabel(t.group) end
    if row.tile and text~="" then parts[#parts+1]=text end
    parts[#parts+1]=ns.L("Right-click for options • Middle-click to close")
    return table.concat(parts,"\n")
end

function UI:BindSidebarRow(b, t, x, y, w, h, tile)
    local owned = GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(b)
    if b.thread~=t or b.tile~=tile then
        b.close:Hide()
        b.caption:SetAlpha(1)
        if owned then GameTooltip:Hide() owned=false end
    end
    b.thread,b.tile=t,tile
    b:SetShown(t~=nil)
    if not t then
        self:SidebarAvatar(b,nil)
        b.caption:SetText("")
        b.detail:SetText("")
        b.meta:SetText("")
        b.hint=nil
        return
    end
    local rail,compact = self.side.rail,self.opts.sidebarCompact
    local active,selected = self.chat:IsShown() and t==self.store.active,t==self.side.selected
    place(b,x,y)
    b:SetSize(w,h)
    b.fill:Fit(w,h)
    b.overlay:SetSize(w,h)
    self:Style(b,selected and "edge" or active and "active" or "base",active and "ink" or "text")
    for _,part in ipairs(b.fill.parts) do part:SetShown(active or selected) end
    b.marker:SetShown(active and not tile)
    b.marker:SetHeight(h-10)
    local size = tile and (rail and 36 or math.min(42,w-12)) or 32
    local face = tile or not compact
    self:SidebarAvatar(b,face and t or nil,tile and (w-size)/2 or 5,tile and 4 or (h-size)/2,size,active)
    local label = self:Label(t)
    if tile and not self.opts.streamer and not t.alias and not t.room then
        label = label:match("^[^%s#]+") or label
    end
    b.caption:SetText(label)
    b.caption:SetShown(not rail)
    b.caption:SetJustifyH(tile and "CENTER" or "LEFT")
    local font = tile and 11 or 13
    if b.caption.iTellSize~=font then self:Font(b.caption,font,true,"contact") end
    if tile then
        place(b.caption,1,h-20)
        b.caption:SetWidth(w-2)
    end
    self:StyleContact(t,b.caption,true,face)
    local line = t.lines[#t.lines]
    local draft = self.store:HasDraft(t)
    b.draft:SetShown(draft)
    b.muted:SetShown(self.store:IsMuted(t) or self:FolderMuted(t))
    b.pin:SetShown(t.pinned and not (tile and t.favorite))
    b.star:SetShown(t.favorite)
    local text=preview(self,t,line,draft)
    b.detail:SetText(text)
    b.detail:SetShown(not tile and not compact)
    b.meta:SetText(not tile and t.unread==0 and sidebarTime(self.opts,line) or "")
    self:SetSidebarBadge(b.badge,t.unread,tile and w or w-6,tile and 0 or compact and 4 or 3)
    b.hint=hint(self,t,b,text)
    if owned then GameTooltip:SetText(b.hint,1,1,1,1,true) end
end

-- A new whisper can reorder conversations between pressing and releasing a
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
        local t=b.thread
        if not t then return end
        -- Restrictions and preview permissions can change between refreshes.
        b.hint=hint(ui,t,b,preview(ui,t,t.lines[#t.lines],ui.store:HasDraft(t)))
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

function UI:BuildSidebarRow(side, startDrag, stopDrag)
    local b = self:TabButton(side,10,45,197,43)
    b.overlay=self:Frame(b,0,0,197,43)
    b.marker=b:CreateTexture(nil,"BORDER")
    b.marker:SetColorTexture(1,1,1,1)
    b.marker:SetPoint("TOPLEFT",b,"TOPLEFT",0,-5)
    b.marker:SetWidth(3)
    self:Color(b.marker,"accent")
    b.draft=self:Icon(b.overlay,0,0,12,"Compose","ink")
    b.pin=self:Icon(b.overlay,0,0,12,"Pin","soft")
    b.star=self:Text(b.overlay,0,0,13,13,"★",12,"ink","CENTER")
    b.muted=self:Icon(b.overlay,0,0,12,"Muted","soft")
    b.flags={b.draft,b.muted,b.pin,b.star}
    b.badge=self:SidebarBadge(b)
    b.close=self:Button(b,170,2,20,20,"",function()
        if b.thread then self:CloseThread(b.thread) end
    end,"Close tab","Close")
    b.close:Hide()
    hoverClose(self,b)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart",startDrag)
    b:SetScript("OnDragStop",stopDrag)
    b.caption:SetHeight(20)
    self:Font(b.caption,13,true,"contact")
    b.detail=self:Text(b,44,22,145,18,"",12,"soft")
    b.meta=self:Text(b,130,2,60,20,"",11,"soft","RIGHT")
    self:Font(b.meta,11,nil,"time")
    return b
end
