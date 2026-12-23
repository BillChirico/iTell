local _, ns = ...
local UI = ns.UI

local function build(ui, row)
    local a = ui:Frame(row,0,0,1,1)
    -- Leave the row's child frames (unread count, close and typing) on top.
    if row.GetFrameLevel then a:SetFrameLevel(row:GetFrameLevel()) end
    a.ring = ui:Icon(a,0,0,1,"Round","accent")
    a.ring:SetDrawLayer("BORDER",0)
    a.disk = ui:Icon(a,0,0,1,"Round","active")
    a.disk:SetDrawLayer("BORDER",1)
    a.art = a:CreateTexture(nil,"ARTWORK")
    a.initials = ui:Text(a,0,0,1,1,"",12,"ink","CENTER",true)
    a.group = ui:Icon(a,0,0,1,"Contacts","ink")
    a.outline = ui:Icon(a,0,0,1,"Round","base")
    a.outline:SetDrawLayer("OVERLAY",1)
    a.presence = ui:Icon(a,0,0,1,"Round","soft")
    a.presence:SetDrawLayer("OVERLAY",2)
    row.avatar = a
    return a
end

local function square(widget, offset, size)
    widget:ClearAllPoints()
    widget:SetPoint("TOPLEFT",widget:GetParent(),"TOPLEFT",offset,-offset)
    widget:SetSize(size,size)
end

local function fit(ui, a, size)
    if a:GetWidth() == size then return end
    local inset = size >= 28 and 2 or 1
    local margin = math.floor(size*.21)
    local dot = size >= 32 and 8 or 6
    a:SetSize(size,size)
    square(a.ring,0,size)
    square(a.disk,inset,size-2*inset)
    square(a.art,inset,size-2*inset)
    square(a.initials,0,size)
    ui:Font(a.initials,math.max(9,math.floor(size*.36)),true)
    square(a.group,margin,size-2*margin)
    square(a.outline,size-dot-3,dot+4)
    square(a.presence,size-dot-1,dot)
end

-- The shelf and rail always need an identifier, including when portraits
-- beside transcript bubbles are off. Never ask for a BattleTag's unit.
local function artwork(ui, tex, t, info)
    local mode = ui.opts.avatarMode
    if mode == "initials" then return false end
    if mode ~= "class" and SetPortraitTexture then
        local unit = ui:AvatarUnit(t)
        if unit then
            tex:SetTexCoord(0,1,0,1)
            local ok, rendered = pcall(SetPortraitTexture,tex,unit)
            if ok and ns.Public(rendered) ~= false then return true end
        end
    end
    local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[ui:ClassToken(info,t)]
    if not coords then return false end
    tex:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
    tex:SetTexCoord(unpack(coords))
    return true
end

function UI:SidebarAvatar(row, t, x, y, size, active)
    local a = row.avatar
    if not a and not t then return end
    a = a or build(self,row)
    a.art:Hide()
    a.art:SetTexture(nil)
    a.initials:SetText("")
    a:SetShown(not not t)
    if not t then return end
    a:ClearAllPoints()
    a:SetPoint("TOPLEFT",row,"TOPLEFT",x,-y)
    fit(self,a,size)
    a.ring:SetShown(active)
    local visible = not self.opts.streamer and not ns.Locked()
    local info = visible and not t.room and self:Directory()[t.key]
    local color = self.opts.showStatus and info and ns.statusColors[info.status]
    a.outline:SetShown(not not color)
    a.presence:SetShown(not not color)
    if color then
        a.presence:SetVertexColor(tonumber(color:sub(1,2),16)/255,
            tonumber(color:sub(3,4),16)/255,tonumber(color:sub(5,6),16)/255)
    end
    a.group:SetShown(visible and t.room ~= nil)
    local initials
    if self.opts.streamer then
        self:Label(t) -- Assign the same anonymous number used by the caption.
        initials = tostring(t.mask)
    elseif not visible then
        initials = "?"
    elseif not t.room then
        if artwork(self,a.art,t,info) then a.art:Show()
        else initials = ns.AvatarInitials(self:Label(t),t.tag) end
    end
    a.initials:SetShown(initials ~= nil)
    if initials then a.initials:SetText(initials) end
    return a
end
