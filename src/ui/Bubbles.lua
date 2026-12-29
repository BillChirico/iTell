local _, ns = ...
local UI = ns.UI

local function bubble(ui)
    local row = ui:Frame(ui.content, 0, 0, 40, 30, "Button")
    row.fill = ui:Round(row, 0, 0, 40, 30, 13, "panel")
    row.body = ui:Text(row, 12, 6, 320, 18, "", "message", "incoming")
    row.body:SetWordWrap(true)
    row.body:SetNonSpaceWrap(true)
    row.stamp = ui:Text(row, 0, 0, 70, 20, "", 11, "soft")
    row.name = ui:Text(row, 0, 0, 300, 16, "", 11, "soft")
    row.day = ui:Text(ui.content, 0, 0, 488, 20, "", 11, "soft", "CENTER")
    ui:Font(row.stamp, 11, false, "time")
    ui:Font(row.day, 11, false, "time")
    ui:Font(row.name, 11, false, "contact")
    ui:BindMessage(row)
    return row
end

local function dayLabel(opts, at)
    if opts.dayStyle == "friendly" then
        -- Compare calendar days at local noon so daylight saving changes
        -- don't make a late-night whisper appear a day early or late.
        local now = date("*t")
        now.hour, now.min, now.sec, now.isdst = 12, 0, 0, nil
        local today, day = time(now), date("%Y%m%d", at)
        for i = 0, 6 do
            if date("%Y%m%d", today - 86400*i) == day then
                if i == 0 then return ns.L("Today") end
                if i == 1 then return ns.L("Yesterday") end
                return date("%A", at)
            end
        end
    end
    return date("%b %d, %Y", at)
end

function ns.Timestamp(opts, at)
    if opts.timeMode == "relative" then
        local age = time() - at
        if age < 60 then return ns.L("Now") end
        if age < 3600 then return ns.L("%dm ago"):format(math.floor(age/60)) end
        if age < 86400 then return ns.L("%dh ago"):format(math.floor(age/3600)) end
        return ns.L("%dd ago"):format(math.floor(age/86400))
    end
    return date(opts.clock == "12h" and "%I:%M %p" or "%H:%M", at)
end

function UI:AtEnd()
    return not self.bottom or self.log:GetVerticalScroll() >= self.bottom - 1
end

function UI:RefreshLatest()
    local thread = self.store.active
    if not thread or not self:Reveal(thread) then self.latest:Hide() return end
    self.latest:SetShown(not self:AtEnd() or thread.unread > 0)
    self.latest.caption:SetText(thread.unread > 0 and ns.L("%d new"):format(thread.unread) or ns.L("Latest"))
end

-- Anchor on the actual rendered line and its offset, even if Store:Add
-- has already rolled the first line out of the underlying history.
local function anchor(ui)
    if ui:AtEnd() then return end
    local scroll = ui.log:GetVerticalScroll()
    for i = 1, ui.lineCount do
        local row = ui.layoutRows[i]
        if row.top + row.height > scroll then
            return {line=row.line, offset=scroll - row.top, next=ui.layoutRows[i+1] and ui.layoutRows[i+1].line}
        end
    end
end

function UI:SaveScroll()
    if self.renderedThread and self:Reveal(self.renderedThread) then
        self.renderedThread.scroll = anchor(self)
    end
    -- Options and dimensions can change behind another panel.
    self.currentDay = nil
end

local function restore(ui, saved)
    if not saved then return ui.bottom end
    for i = 1, ui.lineCount do
        local row = ui.layoutRows[i]
        if row.line == saved.line then
            return math.max(row.start,math.min(row.top+saved.offset,row.top+row.height-1))
        end
        if row.line == saved.next then return row.top end
    end
    return 0
end

local function showFill(fill, show, alpha)
    for _, part in ipairs(fill.parts) do
        part:SetShown(show)
        part:SetAlpha(alpha)
    end
end

-- The settings preview and the transcript use the same bubble styling.
function UI:StyleBubble(fill, body, out, w, h)
    local style = self.opts.bubbleStyle
    local plain = style == "plain" or self.opts.plainChat
    local alpha = self.opts.bubbleOpacity / 100
    local outline = not plain and style == "outline"
    showFill(fill, not plain, alpha)
    if not plain then
        fill.radius = style == "square" and 1 or self.opts.bubbleRadius
        fill:Fit(w,h)
        self:Color(fill, outline and not out and "ink" or self:BubbleRole(out))
    end
    if outline then
        local radius = math.max(1,fill.radius-2)
        fill.inner = fill.inner or self:Round(fill.parent,fill.x+2,fill.y+2,w-4,h-4,radius,"panel","BORDER")
        fill.inner.radius = radius
        fill.inner:Fit(w-4,h-4)
    end
    if fill.inner then showFill(fill.inner,outline,alpha) end
    local onBase = plain or outline or alpha < 0.3
    self:Color(body, onBase and (out and "ink" or "text") or (out and "outgoing" or "incoming"))
end

-- A cached unit token can now point at somebody else. Verify its current
-- character before either the transcript or sidebar requests a portrait.
function UI:AvatarUnit(thread)
    if thread.tag or thread.room then return end
    local target = ns.Character(ns.TargetName())
    return target and target.key == thread.key and "target" or self:ContactUnit(thread)
end

function ns.AvatarInitials(name, tag)
    local initials, count = "", 0
    for word in name:gmatch("[^%s#]+") do
        local initial = word:match("^.[\128-\191]*")
        initials = initials .. initial:upper()
        count = count + 1
        if count == 2 or tag then break end
    end
    return initials
end

local function contact(ui, thread, out, member)
    local mode = ui.opts.avatarMode
    if ui.opts.streamer or ns.Locked() or (mode == "off" and not ui.opts.classAccent
        and not (member and ui.opts.classColor)) then return {} end
    local unit, token
    if out then
        unit = "player"
    else
        token = ui:ClassToken(ui:Directory()[thread.key], thread)
        unit = ui:AvatarUnit(thread)
    end
    if unit and UnitClass then
        local ok, _, class = pcall(UnitClass,unit)
        if ok then token = ns.Public(class) or token end
    end
    local name = out and (ns.UnitName("player") or ns.L("You")) or ui:Label(thread)
    return {unit=unit, token=token, initials=ns.AvatarInitials(name, thread.tag), color=ns.ClassColor(token)}
end

local function avatar(ui, row, info, x, show)
    if row.portrait then row.portrait:Hide() end
    if row.initials then
        row.initials:Hide()
        row.initials.text:SetText("")
    end
    if not show or not info.initials then return end
    local mode = ui.opts.avatarMode
    local coords = mode == "class" and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[info.token]
    if coords or (info.unit and mode == "portrait" and SetPortraitTexture) then
        row.portrait = row.portrait or row:CreateTexture(nil,"ARTWORK")
        local tex = row.portrait
        tex:SetSize(26,26)
        tex:SetPoint("TOPLEFT",row,"TOPLEFT",x,0)
        if coords then
            tex:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
            tex:SetTexCoord(unpack(coords))
            tex:Show()
            return
        end
        tex:SetTexture(nil)
        tex:SetTexCoord(0,1,0,1)
        if pcall(SetPortraitTexture,tex,info.unit) then tex:Show() return end
    end
    if not row.initials then
        row.initials = ui:Frame(row,0,0,26,26)
        ui:Round(row.initials,0,0,26,26,12,"active")
        row.initials.text = ui:Text(row.initials,1,0,24,26,"",11,"ink","CENTER",true)
    end
    row.initials:SetPoint("TOPLEFT",row,"TOPLEFT",x,0)
    row.initials.text:SetText(info.initials or "")
    row.initials:Show()
end

local function displayText(ui, line, color, phrase)
    local text = ns.TranscriptText(line)
    -- Never insert color codes into links. The selection marker still
    -- highlights the entire row when the matching words are inside a link.
    if text:find("|", 1, true) then return text end
    local query, hex = phrase, color
    if line == ui.lineTools.hit then
        query = ui.lineTools.query:GetText()
        local outgoing = line.out and not ui.opts.plainChat and ui.opts.bubbleStyle ~= "plain"
        hex = outgoing and "fff177" or ui:Hex("ink")
    elseif ui.opts.highContrast then return text end
    if not query or query == "" or not hex then return text end
    local a, b = text:lower():find(query:lower(), 1, true)
    if not a then return text end
    return text:sub(1,a-1) .. "|cff" .. hex .. text:sub(a,b) .. "|r" .. text:sub(b+1)
end

-- Measure with a single, hidden FontString. Logical rows have no client
-- widgets. Only the visible range plus one row of overscan owns frames.
local function measure(ui, line, maxWidth, prefix)
    local text, opts = ui.measureText, ui.opts
    local id = opts.typeface .. ":" .. opts.messageFont .. ":" .. opts.font .. ":" .. maxWidth .. ":" .. prefix
    local size = ui.lineSizes[line]
    if not size or size.id ~= id then
        text:SetText(prefix .. ns.TranscriptText(line))
        text:SetHeight(0)
        local w = math.max(12, math.min(maxWidth, math.ceil(text:GetUnboundedStringWidth()) + 2))
        text:SetWidth(w)
        size = {id=id, w=w, h=math.max(17, math.ceil(text:GetStringHeight()) + 1)}
        ui.lineSizes[line] = size
        text:SetText("")
    end
    return size
end

-- Hug the bottom corner opposite the avatar. Only the bubble padding
-- can sit underneath the first disk, even in compact chat.
local badgeSize, badgeInset = 22, 5
local function reactionBadge(ui, row, key, x, y)
    local mine = key == "mine"
    local badge = ui:Frame(row, x, y, badgeSize, badgeSize)
    ui:Icon(badge, 0, 0, badgeSize, "Round", mine and "accent" or "edge"):SetDrawLayer("BACKGROUND")
    ui:Icon(badge, 1, 1, badgeSize-2, "Round", mine and "active" or "panel"):SetDrawLayer("BORDER")
    badge.icon = badge:CreateTexture(nil, "ARTWORK")
    badge.icon:SetSize(badgeSize-4, badgeSize-4)
    badge.icon:SetPoint("CENTER", badge, "CENTER")
    badge:EnableMouse(true)
    badge:SetScript("OnMouseUp", row:GetScript("OnMouseUp"))
    badge:SetScript("OnEnter", function()
        local index = row.line and row.line[key]
        local thread = ui.renderedThread
        if not GameTooltip or not index or not thread or not ui.opts.reactions or ui.opts.streamer
            or ns.Locked() or not ui:Reveal(thread) then return end
        local who = mine and ns.L("You") or ui:Label(thread)
        GameTooltip:SetOwner(badge, "ANCHOR_RIGHT")
        GameTooltip:SetText(who .. "  •  " .. ns.L(ns.reactions[index]), 1, 1, 1)
        GameTooltip:Show()
    end)
    local function hide()
        if GameTooltip and GameTooltip:IsOwned(badge) then GameTooltip:Hide() end
    end
    badge:SetScript("OnLeave", hide)
    badge:SetScript("OnHide", hide)
    return badge
end

local function drawReaction(ui, row, r, key, offset, changed)
    local badge = row[key]
    local index = r.reactionWidth > 0 and r.line[key]
    if not index then
        if badge then badge:Hide() end
        return
    end
    local x = r.right and badgeInset-badgeSize-offset or r.width-badgeInset+offset
    local y = r.height-badgeSize
    if not badge then
        badge = reactionBadge(ui, row, key, x, y)
        row[key] = badge
    else
        if changed or index ~= badge.index then badge:Hide() end
        badge:SetPoint("TOPLEFT", row, "TOPLEFT", x, -y)
    end
    if index ~= badge.index then
        badge.index = index
        badge.icon:SetTexture(ns.ReactionTexture(index))
    end
    badge:Show()
end

local function layoutRow(ui, thread, i, y)
    local opts, r = ui.opts, ui.layoutRows[i] or {}
    ui.layoutRows[i] = r
    local line, prev = thread.lines[i], thread.lines[i-1]
    local span = ui.log:GetWidth()
    r.start, r.line, r.dayKey = y, line, date("%Y%m%d", line.at)
    local newDay = not prev or ui.layoutRows[i-1].dayKey ~= r.dayKey
    local divider = line == ui.firstUnread
    local joined = opts.grouped and not newDay and not divider and line.out == prev.out
        and line.author == prev.author and line.at-prev.at < 300
    if prev then y = y + (joined and 1 or opts.spacing) end
    r.day = opts.dates and newDay
    if r.day then y = y + 24 end
    if divider then ui.unreadY = y y = y + 24 end
    local member = thread.room and not line.out
    r.name = line.out and ns.L("You") or member and not opts.streamer and line.author or ui:Label(thread)
    r.showName = (opts.senderNames or member) and not joined
    r.nameHeight = math.max(17, opts.contactSize+6)
    if r.showName then y = y + r.nameHeight end
    r.top = y
    r.right = line.out and not opts.plainChat
    local inset = opts.avatarMode ~= "off" and not opts.streamer and 32 or 0
    r.avatar = inset > 0 and not joined
    r.stamp = opts.clock ~= "off" and (opts.timeMode ~= "gap" or newDay or line.at-prev.at >= opts.timeGap*60)
    r.stampWidth = math.max(70,opts.timeSize*6)
    r.starWidth = line.star and 20 or 0
    r.reactionWidth = 0
    if opts.reactions and not opts.streamer and (line.mine or line.theirs) then
        r.reactionWidth = (line.mine and line.theirs and 2 or 1) * badgeSize - badgeInset
    end
    local maxWidth = span - inset - r.starWidth - r.reactionWidth - (r.stamp and r.stampWidth+9 or 0)
    r.xpad, r.ypad = opts.plainChat and 6 or 12, opts.plainChat and 1 or 6
    if not opts.plainChat then maxWidth = math.min(maxWidth, math.floor(span*opts.bubbleWidth/100)) end
    r.prefix = opts.plainChat and not r.showName and not joined and r.name .. "  •  " or ""
    local size = measure(ui, line, maxWidth - 2*r.xpad, r.prefix)
    r.width = size.w + 2*r.xpad
    r.bodyHeight = math.max(r.avatar and 26 or 0, r.reactionWidth > 0 and badgeSize or 0, size.h + 2*r.ypad)
    r.height = r.bodyHeight + (thread.room and ui:GroupReactionHeight(line) or 0)
    r.left = r.right and span-r.width-inset or inset
    return y + r.height
end

local function newLineFade(row, elapsed)
    row.fade = row.fade + elapsed
    row:SetAlpha(math.min(1,0.25 + row.fade*5))
    if row.fade >= .15 then row:SetScript("OnUpdate",nil) end
end

local function draw(ui, row, r)
    local line, opts, bar = r.line, ui.opts, ui.lineTools
    local w, h, x = r.width, r.bodyHeight, r.left
    local info = line.out and ui.me or ui.peer
    local member = ui.groupAuthors and not line.out and line.author
    if member then
        if not ui.groupAuthors[member] then
            local peer = ns.GroupPeer(member, ui.renderedThread.room.battle)
            ui.groupAuthors[member] = peer and contact(ui, peer, false, true) or {}
        end
        info = ui.groupAuthors[member]
    end
    local class = opts.classAccent and info.color
    local keyword, phrase = ui:KeywordColor(line.text)
    local changed = row.line ~= line
    if changed then row.clickLine, row.onLink = nil, nil end
    row.line, row.top, row.layout = line, r.top, r
    row:SetSize(w,r.height)
    row:SetPoint("TOPLEFT",ui.content,"TOPLEFT",x,-r.top)
    row.body:SetPoint("TOPLEFT",row,"TOPLEFT",r.xpad,-r.ypad)
    row.body:SetSize(w-2*r.xpad, h-2*r.ypad)
    row.body:SetText(r.prefix .. displayText(ui,line,keyword,phrase))
    ui:StyleBubble(row.fill,row.body,line.out,w,h)
    row.day:SetShown(r.day)
    if r.day then
        row.day:SetWidth(ui.log:GetWidth())
        row.day:SetText(dayLabel(opts,line.at))
        row.day:SetPoint("TOPLEFT",ui.content,"TOPLEFT",0,-r.start-(r.start > 0 and opts.spacing or 0))
    end
    row.name:SetShown(r.showName)
    if r.showName then
        row.name:SetText(r.name)
        row.name:SetHeight(r.nameHeight-1)
        row.name:SetJustifyH(r.right and "RIGHT" or "LEFT")
        row.name:SetPoint("TOPLEFT",row,"TOPLEFT",(r.right and ui.log:GetWidth()-300 or 0)-x,r.nameHeight)
        local color = class or member and opts.classColor and not opts.highContrast and info.color
        if color then row.name:SetTextColor(color.r,color.g,color.b) else ui:Color(row.name,"soft") end
    else row.name:SetText("") end
    avatar(ui,row,info,r.right and w+5 or -31,r.avatar)
    drawReaction(ui, row, r, "mine", 0, changed)
    drawReaction(ui, row, r, "theirs", line.mine and badgeSize or 0, changed)
    ui:DrawGroupReactions(row, r.height > h and ui.renderedThread, h, r.right)
    row.stamp:SetShown(r.stamp and opts.timeMode ~= "hover")
    if r.stamp then
        row.stamp:SetWidth(r.stampWidth)
        row.stamp:SetText(ns.Timestamp(opts,line.at))
        row.stamp:SetJustifyH(r.right and "RIGHT" or "LEFT")
        local offset = r.reactionWidth+r.starWidth+9
        row.stamp:SetPoint("TOPLEFT",row,"TOPLEFT",r.right and -r.stampWidth-offset or w+offset,-(h-20)/2)
    end
    if line.star then
        row.star = row.star or ui:Text(row,0,0,18,20,"★",13,"ink","CENTER",true)
        row.star:SetPoint("TOPLEFT",row,"TOPLEFT",r.right and -20-r.reactionWidth or w+2+r.reactionWidth,-(h-20)/2)
        row.star:Show()
    elseif row.star then row.star:Hide() end
    local selected = bar.hit == line or bar.line == line or bar.selected[line] or ui.renderedThread.replyLine == line
    if selected or keyword or (class and not line.out) then
        if not row.marker then
            row.marker = row:CreateTexture(nil,"OVERLAY")
            row.marker:SetColorTexture(1,1,1,1)
        end
        row.marker:SetWidth(selected and 4 or keyword and 3 or 2)
        row.marker:SetPoint("TOPLEFT",row,"TOPLEFT",r.right and w-5 or 1,-4)
        row.marker:SetHeight(h-8)
        if selected then
            ui.selection = row.marker
            ui:Color(row.marker,r.right and "white" or "ink")
        elseif keyword then
            row.marker:SetVertexColor(tonumber(keyword:sub(1,2),16)/255,tonumber(keyword:sub(3,4),16)/255,
                tonumber(keyword:sub(5,6),16)/255)
        else
            row.marker:SetVertexColor(class.r,class.g,class.b)
        end
        row.marker:Show()
    elseif row.marker then row.marker:Hide() end
    if changed or not opts.motion then
        row:SetScript("OnUpdate",nil)
        row:SetAlpha(1)
        if opts.motion and line == ui.animateLine then
            row.fade = 0
            row:SetAlpha(.25)
            row:SetScript("OnUpdate",newLineFade)
        end
    end
    row:Show()
end

local function paint(ui)
    local rows, pool, n = ui.layoutRows, ui.bubbles, ui.lineCount
    local scroll, height = ui.log:GetVerticalScroll(), ui.log:GetHeight()
    if ui.typingIndicator then
        ui.typingIndicator:SetShown(ui.typingY and ui.typingY < scroll+height)
    end
    local first, last = 1, n
    while first < last do
        local mid = math.floor((first+last)/2)
        if rows[mid].top + rows[mid].height <= scroll then first = mid+1 else last = mid end
    end
    local used = 0
    ui.drawn = {}
    for i = math.max(1,first-1),n do
        local r = rows[i]
        used = used + 1
        local row = pool[used] or bubble(ui)
        pool[used], ui.drawn[i] = row, row
        draw(ui,row,r)
        if r.start > scroll+height then break end
    end
    for i = used+1,#pool do
        local row = pool[i]
        if row.line then
            row:Hide()
            row.day:Hide()
            if row.mine then row.mine:Hide() end
            if row.theirs then row.theirs:Hide() end
            ns.ClearGroupReactions(row)
            row.line, row.layout = nil, nil
            row.body:SetText("")
            row.name:SetText("")
            if row.initials then row.initials.text:SetText("") end
        end
    end
    ui.animateLine = nil
end

function UI:Scroll(to, preserveUnread)
    self.log:SetVerticalScroll(math.max(0, math.min(self.bottom, to)))
    paint(self)
    local thread = self.store.active
    if thread and self:AtEnd() and not preserveUnread and self:Reveal(thread) and self.chat:IsVisible() then
        self.peek = nil
        if thread.unread > 0 then
            thread.unread = 0
            self:UpdateTabs()
        end
    end
    self:RefreshLatest()
end

-- Typing only adds space after the last bubble. Keep endY at the last
-- message so an incremental append never leaves a gap in the transcript.
local function typing(ui)
    local thread = ui.renderedThread
    return thread and not ui.opts.streamer and ui:Reveal(thread) and ns.IsTyping(thread) or false
end

local function fitContent(ui, show)
    local height, y = ui.log:GetHeight(), ui.endY
    ui.typingY = nil
    if show then
        local bubble = ui.typingIndicator
        if not bubble then
            bubble = ui:Frame(ui.content, 0, 0, 120, 28)
            bubble.fill = ui:Round(bubble, 0, 0, 120, 28, 13, "panel")
            bubble.dots = ui:TypingDots(bubble, 8, 5, false)
            bubble.caption = ui:Text(bubble, 50, 0, 120, 28, "Typing…", 12, "incoming")
            ui.typingIndicator = bubble
        end
        local labelWidth = math.ceil(bubble.caption:GetUnboundedStringWidth()) + 2
        local width, inset = 50 + labelWidth + 12, bubble:GetHeight() + 4
        ui.typingY = math.max(y+5, height-inset)
        bubble:ClearAllPoints()
        bubble:SetPoint("TOPLEFT", ui.content, "TOPLEFT", ui.opts.avatarMode == "off" and 0 or 32, -ui.typingY)
        bubble:SetWidth(width)
        bubble.caption:SetWidth(labelWidth)
        ui:StyleBubble(bubble.fill, bubble.caption, false, width, bubble:GetHeight())
        y = ui.typingY + inset
    end
    ui.empty:SetShown(ui.lineCount == 0 and not show and ui.renderedThread and ui:Reveal(ui.renderedThread))
    ui.bottom = math.max(0, y - height)
    ui.content:SetHeight(height + ui.bottom)
    ui.log:UpdateScrollChildRect()
end

function UI:RefreshTyping()
    self:SyncPopouts()
    self:RefreshTypingSidebar()
    if not self.chat:IsVisible() or self.renderedThread ~= self.store.active then return end
    local show = typing(self)
    if show == (self.typingY ~= nil) then return end
    local position = not self:AtEnd() and self.log:GetVerticalScroll()
    fitContent(self, show)
    self:Scroll(position or self.bottom, true)
end

local function firstUnread(thread)
    local remaining = thread.unread
    for i = #thread.lines, 1, -1 do
        local line = thread.lines[i]
        if not line.out then
            remaining = remaining - 1
            if remaining == 0 then return line end
        end
    end
end

local function layout(ui, thread, visible, append)
    local count = visible and #thread.lines or 0
    local first, y = 1, 0
    if append then
        first, y = count, ui.endY
    else
        ui.unreadY = nil
    end
    ui.groupAuthors = visible and thread.room and not ui.opts.streamer and {} or nil
    if visible then
        ui.me, ui.peer = contact(ui,thread,true), thread.room and {} or contact(ui,thread,false)
    else
        ui.me, ui.peer = nil,nil
    end
    for i = first, count do y = layoutRow(ui, thread, i, y) end
    for i = count+1, ui.lineCount do ui.layoutRows[i] = nil end
    ui.unreadLine:SetShown(ui.unreadY ~= nil)
    if ui.unreadY then ui.unreadLine:SetPoint("TOPLEFT",ui.content,"TOPLEFT",0,-ui.unreadY) end
    ui.lineCount, ui.endY = count, y
    if visible and count == 0 then
        ui.empty:SetText(ns.L(thread.room and "Write a group message." or "Write a whisper to start the conversation."))
    end
    fitContent(ui, typing(ui))
end

-- Clear hidden text as well as visible controls on deletion.
function UI:ReleaseTranscript(thread)
    if self.renderedThread ~= thread then return end
    self.composer.jump.caption:SetText("")
    self.composer.jump:Hide()
    self.composer.cancel:Hide()
    self:LineTool(nil, nil, nil, true)
    self.renderedThread, self.firstUnread, self.peek = nil, nil, nil
    layout(self, thread, false)
    paint(self)
end

function UI:RenderMessages(keepScroll, match, forceLatest, query, reflow)
    local thread = self.store.active
    if not thread then return end
    local visible = self:Reveal(thread)
    local same = self.renderedThread == thread
    -- Rolling history can remove a reply source between ordinary edits.
    if same and self.composer.jump:IsShown() and not thread.replyLine then
        self:LayoutComposer(self.composer.width,self.composer.height)
        self:FitTranscript()
    end
    local saved = keepScroll and same and anchor(self) or thread.scroll
    local n = self.lineCount
    local oldDivider = self.firstUnread
    local today = date("%Y%m%d")
    local incremental = same and visible and not reflow and not match and not self.lineTools.mode
        and self.currentDay == today and n > 0
    self.currentDay = today
    local append = incremental and n + 1 == #thread.lines and self.layoutRows[n].line == thread.lines[n]
    local roll = incremental and n == #thread.lines and n > 2
        and self.layoutRows[2].line == thread.lines[1] and self.layoutRows[n].line == thread.lines[n-1]
    if match and query and query ~= "" and visible then
        self:LineTool("find", nil, query, true)
    elseif self.lineTools.mode and (not same or not visible) then
        self:LineTool(nil, nil, nil, true)
    end
    if self.lineTools.mode == "find" then self:RefreshHits(thread, match) end
    if self.lineTools.mode == "select" then self:UpdateSelection() end
    if forceLatest == "peek" then self.peek = thread end
    self.firstUnread = nil
    if visible and thread.unread > 0 and (not same or keepScroll or match or forceLatest or self.peek == thread) then
        self.firstUnread = append and thread.unread > 1 and oldDivider or firstUnread(thread)
    end
    self.renderedThread, thread.scroll = thread, nil
    if oldDivider ~= self.firstUnread and (oldDivider or self.firstUnread ~= thread.lines[#thread.lines]) then
        append = false
    end
    if append or roll or (visible and same and not reflow and n == 0 and #thread.lines == 1) then
        self.animateLine = thread.lines[#thread.lines]
    end
    layout(self, thread, visible, append)
    local row = match and self.layoutRows[match]
    local to = (row and row.top-12) or forceLatest and self.bottom or restore(self, saved)
    if forceLatest == "unread" and self.opts.firstUnread then to = self.unreadY or self.bottom end
    self:Scroll(to, reflow or not visible or self.peek == thread)
end

-- Changing layout behind the game menu is not a request to read new messages.
function UI:ReflowMessages()
    if self.store.active and self.chat:IsVisible() then
        self:RenderMessages(true, nil, false, nil, true)
    end
end

function UI:FitTranscript()
    local w, h = self.logWidth, self.logHeight - (self.composerInset or 0)
    local inset = self.lineTools.mode and 38 or 0
    self.lineTools:SetPoint("TOPLEFT", self.chat, "TOPLEFT", (w+32-400)/2, -79)
    self.log:SetPoint("TOPLEFT", self.chat, "TOPLEFT", 16, -79-inset)
    self.log:SetSize(w, h-inset)
    self.content:SetWidth(w)
    self.empty:SetWidth(w)
    self.empty:SetPoint("TOPLEFT", self.chat, "TOPLEFT", 16, -61-(h+inset)/2)
    self.unreadLine:SetWidth(w)
end

function UI:LayoutLog(width, height)
    self.logWidth, self.logHeight = width-32, height-142
    self:FitTranscript()
    self:ReflowMessages()
end

function UI:BuildLog()
    local log = self:Frame(self.chat, 16, 79, 488, 212, "ScrollFrame")
    self.log, self.bubbles, self.layoutRows, self.lineCount = log, {}, {}, 0
    self.lineSizes = setmetatable({}, {__mode="k"})
    self.content = CreateFrame("Frame", nil, log)
    self.content:SetSize(488, 212)
    log:SetScrollChild(self.content)
    self.measureText = self:Text(self.chat,0,0,320,0,"","message")
    self.measureText:SetWordWrap(true)
    self.measureText:SetNonSpaceWrap(true)
    self.measureText:Hide()
    self.empty = self:Text(self.chat, 16, 158, 488, 36, "Write a whisper to start the conversation.", 14, "soft", "CENTER")
    self.unreadLine = self:Text(self.content, 0, 0, 488, 22, "—  New messages  —", 12, "ink", "CENTER")
    self:BuildTranscriptTools()
    self:LayoutLog(520, 354)
    log:EnableMouseWheel(true)
    log:SetScript("OnMouseWheel", function(_, delta)
        if self.opts.wheelZoom and IsControlKeyDown and IsControlKeyDown() then
            local field = ns.fields.font
            local index = ns.Choice(field,self.opts.font)
            local size = field[3][index + (delta > 0 and 1 or -1)]
            if size then self:SetOption(field,size) end
        else
            self:Scroll(log:GetVerticalScroll() - delta * 48)
        end
    end)
    local elapsed = 0
    log:SetScript("OnUpdate", function(_, dt)
        if self.opts.timeMode ~= "relative" or self.opts.clock == "off" then return end
        elapsed = elapsed + dt
        if elapsed < 30 then return end
        elapsed = 0
        for _, row in pairs(self.drawn or {}) do
            row.stamp:SetText(ns.Timestamp(self.opts, row.line.at))
        end
    end)
end
