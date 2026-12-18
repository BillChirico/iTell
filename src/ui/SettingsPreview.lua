local _, ns = ...
local UI = ns.UI

-- Fictional content only. These widgets never read the active thread or
-- participate in its scroll position, unread counts or reply focus.
function UI:BuildSettingsPreview(p)
    local info = self:Frame(p, 0, 0, 488, 56)
    p.info = info
    p.testToast = self:Button(info,0,0,146,28,"Test notification",function() self:TestNotification() end)
    self:Style(p.testToast,"active","ink")
    self:Font(p.testToast.caption,12,true)
    info.bg = self:Round(info, 0, 0, 488, 56, 10, "panel")
    info.avatar = self:Icon(info, 12, 11, 34, "Round", "active")
    info.initials = self:Text(info,12,11,34,34,"MV",12,"ink","CENTER",true)
    info.title = self:Text(info,57,9,250,19,"",13,"text","LEFT",true)
    info.detail = self:Text(info,57,28,250,19,"",12,"soft")
    local scene = self:Frame(p, 0, 0, 488, 110, "Button")
    p.preview = scene
    scene:SetScript("OnClick", function() self:OpenBrowser(p, "preview") end)
    scene.art = self:Icon(scene, 0, 0, 110, "Landscape", "white")
    scene.art:SetDrawLayer("BACKGROUND", -2)
    scene.tint = self:Round(scene, 0, 0, 488, 110, 10, "base")
    scene.samples = {}
    for i = 1, 2 do
        local sample = self:Sample(scene, 0, 0, 220, 36, "", i == 2)
        scene.samples[i] = sample
        sample.name = self:Text(sample.frame, 12, 1, 190, 16, "", 11, "white", "LEFT", true)
        self:Font(sample.name, 11, true, "contact")
        sample.stamp = self:Text(scene, 0, 0, 72, 30, "", 11, "white", i == 2 and "RIGHT" or "LEFT")
        self:Font(sample.stamp, 11, false, "time")
        sample.stamp:SetShadowColor(0,0,0,.9)
        sample.stamp:SetShadowOffset(1,-1)
        sample.avatar = self:Frame(scene, 0, 0, 26, 26)
        self:Round(sample.avatar, 0, 0, 26, 26, 12, "active")
        self:Text(sample.avatar, 0, 0, 26, 26, i==1 and "MV" or "Y", 11, "ink", "CENTER", true)
    end
end

local function move(widget, parent, x, y)
    widget:ClearAllPoints()
    widget:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
end

function UI:DrawSettingsInfo(p,section,topic,toast)
    local info, opts = p.info, self.opts
    local w, h = info:GetWidth(), info:GetHeight()
    info.bg:Fit(w,h)
    local title = opts.streamer and ns.L("Contact") or "Mira Vale"
    local detail = ""
    if section=="Contacts" then
        local parts = {}
        if not opts.streamer then
            if opts.showStatus then parts[#parts+1] = ns.L("Online") end
            if opts.showLevel then parts[#parts+1] = ns.L("Level 19") end
            if opts.showClass then parts[#parts+1] = ns.L("Druid") end
            if opts.showZone then parts[#parts+1] = "Westfall" end
            if opts.showGuild then parts[#parts+1] = "Dawn Patrol" end
        end
        detail = table.concat(parts,"  •  ")
    elseif topic=="Schedule" then
        local function hour(key)
            local field = ns.fields[key]
            return ns.OptionLabel(field,ns.Choice(field,opts[key]))
        end
        title = opts.quietHours and (hour("quietStart").." – "..hour("quietEnd")) or ns.L("No scheduled quiet hours")
        detail = ns.L("Local time")
    elseif topic=="Focus" then
        title = ns.L("Do Not Disturb").."   •   "..ns.L(opts.doNotDisturb and "On" or "Off")
        detail = opts.priority and ns.L("Favorites can still reach you.") or ""
    else
        detail = ns.L(opts.toastPreview and not opts.streamer and "Ready for the Deadmines?" or "New whisper received")
    end
    local avatar = not opts.streamer and (toast or section=="Contacts")
    info.avatar:SetShown(avatar)
    info.initials:SetShown(avatar)
    move(info.avatar,info,12,(h-34)/2)
    move(info.initials,info,12,(h-34)/2)
    local left = avatar and 57 or 15
    move(info.title,info,left,h/2-(detail=="" and 10 or 19))
    move(info.detail,info,left,h/2)
    info.title:SetWidth(w-left-(toast and 165 or 15))
    info.detail:SetWidth(info.title:GetWidth())
    info.title:SetText(title)
    info.detail:SetText(detail)
end

function UI:DrawSettingsPreview(scene, w, h)
    local opts = self.opts
    scene:SetSize(w, h)
    scene.art:SetSize(w, h)
    scene.tint:Fit(w, h)
    local subdued = opts.highContrast or opts.plainChat or opts.bubbleStyle == "plain" or opts.bubbleOpacity < 30
    for _, part in ipairs(scene.tint.parts) do
        part:SetAlpha(subdued and 1 or math.max(.02, (opts.opacity-65)/200))
    end
    self:Backdrop(scene, w, h)
    local gap = math.min(opts.spacing+4, h-60)
    local height = math.min(opts.senderNames and 55 or 38, math.floor((h-gap-6)/2))
    local padding = (h-2*height-gap)/2
    local avatar = opts.avatarMode ~= "off" and not opts.streamer
    local margin = avatar and 48 or 15
    for i, sample in ipairs(scene.samples) do
        local out = sample.out
        local right = out and not opts.plainChat
        local text = ns.L(out and "On my way!" or "Ready for the Deadmines?")
        if opts.streamer and opts.conceal then text = ns.L("Private whisper") end
        local name = out and ns.L("You") or opts.streamer and ns.L("Contact") or "Mira Vale"
        local line = opts.senderNames and height >= opts.font + (opts.contactSize > 0 and opts.contactSize or 11) + 10
        if opts.senderNames and not line then text = name .. "   " .. text end
        sample.body:SetText(text)
        local limit = math.min(w-margin-92, w*opts.bubbleWidth/100)
        if sample.body:GetUnboundedStringWidth()+24 > limit and not opts.streamer then
            local short = ns.L(out and "On my way!" or "Ready?")
            sample.body:SetText(opts.senderNames and not line and (name .. "   " .. short) or short)
        end
        local width = math.min(limit, math.max(90, math.ceil(sample.body:GetUnboundedStringWidth())+28))
        local x, y = right and w-width-margin or margin, padding+(i-1)*(height+gap)
        move(sample.frame, scene, x, y)
        sample.frame:SetSize(width, height)
        sample.name:SetShown(line)
        sample.name:SetText(name)
        sample.name:SetWidth(width-24)
        local offset = line and 15 or 0
        move(sample.body, sample.frame, 12, offset)
        sample.body:SetSize(width-24, height-offset)
        sample.body:SetJustifyH(line and "LEFT" or "CENTER")
        self:ApplySample(sample, width, height)
        self:Color(sample.name, sample.body.iTellRole)
        sample.avatar:SetShown(avatar)
        move(sample.avatar, scene, right and w-40 or 14, y+(height-26)/2)
        local stamp = sample.stamp
        move(stamp, scene, right and x-81 or x+width+9, y)
        stamp:SetHeight(height)
        stamp:SetShown(opts.clock ~= "off" and (not out or opts.timeMode ~= "gap"))
        local time = opts.clock == "12h" and (out and "8:42 PM" or "8:41 PM") or (out and "20:42" or "20:41")
        if opts.timeMode == "relative" then time = out and ns.L("Now") or ns.L("1m ago") end
        stamp:SetText(time)
        self:Color(stamp, subdued and "soft" or "white")
    end
end
