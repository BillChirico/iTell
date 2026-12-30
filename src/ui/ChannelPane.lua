local _, ns = ...
local UI = ns.UI

local function place(widget,x,y)
    widget:ClearAllPoints()
    widget:SetPoint("TOPLEFT",widget:GetParent(),"TOPLEFT",x,-y)
end

local commands = {PARTY="/p", RAID="/raid", INSTANCE_CHAT="/i", GUILD="/g"}

local function command(id)
    local slash = ns.Public(_G["SLASH_"..id.."1"])
    if type(slash)=="string" and slash:match("^/[^/%s%c|]+$") then return slash end
    return commands[id]
end

local function unavailable(ui,channel)
    if ui.opts.streamer then return "Streamer mode" end
    if not channel or not channel.available then return "This channel is unavailable." end
end

-- Blizzard owns the edit box and the send. Offer only the channel prefix,
-- never an iTell draft, and leave existing or pending native input alone.
local function nativeChat()
    local chat=ChatFrameUtil
    if chat and chat.OpenChat and chat.GetActiveWindow and chat.ChooseBoxForSend then return chat end
end

local function emptyNativeBox(chat)
    local ok, active = pcall(chat.GetActiveWindow)
    local box = ns.Read(chat.ChooseBoxForSend,DEFAULT_CHAT_FRAME)
    -- The game resets the deferred text flag to 0 after OnUpdate.
    if ok and not (issecretvalue and issecretvalue(active)) and not active and box
        and not (issecretvalue and issecretvalue(box.setText)) and box.setText~=1
        and ns.Read(box.GetText,box)=="" then return box end
end

local function openNative(ui)
    local pane, id = ui.channelPane, ui.channelID
    if not pane.native:IsVisible() or pane.native.id~=id or ui.opts.streamer then return end
    if ui.channels:Refresh() then ui:ChannelsChanged() end
    if not ui.channels.locked or not ui.channels[id].available or not ns.Locked() then return end
    local chat, slash = nativeChat(), command(id)
    local hint = ns.L("Type %s in WoW chat."):format(slash)
    if chat then
        local box = emptyNativeBox(chat)
        if box then
            local opened, result = pcall(chat.OpenChat,slash.." ",DEFAULT_CHAT_FRAME)
            if opened and ns.Public(result)==box then hint=ns.L("Finish your message in WoW chat.") end
        else
            hint=ns.L("Finish your current WoW message first.")
        end
    end
    pane.nativeHint:SetText(hint)
end

-- Recheck the exact audience and its session. A roster change can retire a
-- draft without changing the selected channel ID.
local function bound(ui)
    local pane, channel = ui.channelPane, ui.channels[ui.channelID]
    if pane.input:IsVisible() and not ui.channels.locked and not ns.Locked()
        and not unavailable(ui,channel) and channel.lines==pane.lines then
        return channel
    end
end

local function whisperPeer(ui,name)
    local peer = ns.Character(name)
    if not peer then return end
    local thread = ui.store.threads[peer.key]
    if thread and (thread.ignored or thread.request) then return end
    return peer
end

-- In the WoW chat view only the clicked, public player hyperlink can
-- supply a target. Never parse the formatted message or its display text.
local function nativeWhisper(ui,live,link,mouse)
    local ids = live.ids
    if ns.Public(mouse)~="LeftButton" or not live:IsVisible() or not ids or ui.opts.streamer
        or not ns.Locked() or type(ns.Public(link))~="string" then return end
    local name, number, kind = link:match("^player:([^:]+):(%d+):([^:]+)")
    local id = tonumber(number)
    if not id or ns.ChannelForEvent("CHAT_MSG_"..kind)~=ui.channelID then return end
    if ui.channels:Refresh() then ui:ChannelsChanged() end
    if not live:IsVisible() or live.ids~=ids or not ui.channels.locked then return end
    for _,row in pairs(live.rows) do
        if row:IsVisible() and row.liveID==id then
            if ns.Read(C_ChatInfo and C_ChatInfo.IsChatLineCensored,id)~=false then return end
            local peer, chat = whisperPeer(ui,name),nativeChat()
            if not peer or not chat or not chat.SendTell then return end
            if emptyNativeBox(chat) then
                if pcall(chat.SendTell,peer.name,DEFAULT_CHAT_FRAME) then
                    ui.channelPane.nativeHint:SetText(ns.L("Finish your message in WoW chat."))
                end
            else
                ui.channelPane.nativeHint:SetText(ns.L("Finish your current WoW message first."))
            end
            return
        end
    end
end

-- A native line can be displayed by WoW even when its contents are opaque
-- to Lua. Only use the formatted, filtered output of WoW's chat windows.
-- Never feed these labels back into the transcript or its sizing code.
local function clearLive(live)
    for _,row in pairs(live.rows) do
        row.liveID=nil
        row:Hide()
        row:ClearAllPoints()
        row:SetText("")
    end
    live.ids, live.dirty, live.retry, live.offset, live.matched = nil, nil, nil, 0, 0
end

local function nativeRow(ui, live, slot)
    local row = live.rows[slot]
    if not row then
        row = ui:Text(live,0,0,live:GetWidth(),0,"","message","text")
        row:SetWordWrap(true)
        row:SetNonSpaceWrap(true)
        row:Hide()
        live.rows[slot] = row
    end
    return row
end

local function readWindow(ui, live, frame, wanted, found)
    if not frame or not frame.GetMessageInfo or not frame.GetNumMessages then return end
    if frame.IsForbidden and ns.Read(frame.IsForbidden,frame)~=false then return end
    local total = ns.Read(frame.GetNumMessages,frame)
    if type(total)~="number" then return end
    for i=total,math.max(1,total-299),-1 do
        local message,_,_,_,_,_,_,event,args = frame:GetMessageInfo(i)
        if ns.ChannelForEvent(event)==ui.channelID and type(ns.Public(args))=="table"
            and (not canaccesstable or canaccesstable(args)) then
            local id = ns.Public(args[11])
            local slot = wanted[id]
            if slot and ns.Read(C_ChatInfo and C_ChatInfo.IsChatLineCensored,id)==false then
                local row = nativeRow(ui,live,slot)
                if pcall(row.SetText,row,message) then
                    row.liveID = id
                    found[slot], wanted[id] = row, nil
                    if not next(wanted) then return end
                end
            end
        end
    end
end

local function renderLive(ui)
    local pane, room = ui.channelPane, ui.channels[ui.channelID]
    local live = pane.live
    local incoming=live.dirty
    live.dirty,live.retry=nil,nil
    if not live:IsVisible() or ui.opts.streamer or not room or not room.available
        or not room.liveIDs or live.ids~=room.liveIDs or not ns.Locked() then return end
    local last = #live.ids-live.offset
    local limit = math.min(last,math.ceil(live:GetHeight()/ui.opts.font)+1)
    local wanted, found = {}, {}
    for slot=1,limit do wanted[live.ids[last-slot+1]]=slot end
    if next(wanted) then
        -- A line can appear in several windows. Consume its public ID once.
        pcall(readWindow,ui,live,DEFAULT_CHAT_FRAME,wanted,found)
        for _,name in ipairs(CHAT_FRAMES or {}) do
            if not next(wanted) then break end
            local frame = _G[name]
            if frame~=DEFAULT_CHAT_FRAME and frame~=ChatFrame2 then
                pcall(readWindow,ui,live,frame,wanted,found)
            end
        end
    end
    -- Clear all old anchors first. Chain wrapped labels from the bottom so
    -- the client, not Lua, determines each protected line's height.
    for slot,row in pairs(live.rows) do
        row:ClearAllPoints()
        if not found[slot] then
            row.liveID=nil
            row:Hide()
            row:SetText("")
        end
    end
    local previous
    live.matched=0
    for slot=1,limit do
        local row=found[slot]
        if row then
            live.matched=live.matched+1
            row:SetWidth(live:GetWidth())
            row:SetTextColor(ui:ChannelColor(ui.channelID))
            row:SetPoint("BOTTOMLEFT",previous or live,previous and "TOPLEFT" or "BOTTOMLEFT",0,previous and 6 or 2)
            row:Show()
            previous=row
        end
    end
    pane.empty:SetShown(not previous)
    -- Some chat replacements defer the native frame update. Retry a
    -- missing newest row once rather than polling a filtered message.
    if incoming and live.offset==0 and not found[1] then live.retry=.25 end
    pane.latest.caption:SetText(ns.L("Latest"))
    pane.latest:SetShown(live.offset>0)
end

function UI:NativeChannelChanged(room)
    local live=self.channelPane.live
    if live:IsVisible() and live.ids==room.liveIDs then
        if live.offset>0 then live.offset=math.min(#live.ids-1,live.offset+1) end
        -- Native frames may receive the same event after the add-on.
        live.dirty=true
    end
end

local function updateStatus(ui,text,reason)
    local pane = ui.channelPane
    pane.status:SetText(ns.L(reason or ""))
    pane.bytes:SetText(#text.." / 255")
    ui:Color(pane.bytes,#text>255 and "red" or "soft")
end

function UI:InsertChannelLink(link)
    local pane = self.channelPane
    if not pane or not self.opts.insertLinks or not pane.input:HasFocus() or type(ns.Public(link))~="string"
        or link:find("%c") or link:find("|Hcensoredmessage:",1,true) then return end
    local plain = link:match("^|c%x%x%x%x%x%x%x%x(.-)|r$") or link:match("^|cn[%w_]+:(.-)|r$") or link
    if not plain:match("^|H[%w_]+:[^|]+|h[^|]+|h$") then return end
    local channel = bound(self)
    if not channel or pane.input:GetText()~=channel.draft then return end
    if #channel.draft+#link>1024 then
        updateStatus(self,channel.draft,"Draft too long to insert.")
        return
    end
    if pane.input.Insert then pane.input:Insert(link) else pane.input:SetText(channel.draft..link) end
    return true
end

local function submit(ui)
    local pane, channel = ui.channelPane, bound(ui)
    if not channel or pane.input:GetText()~=channel.draft then return end
    local text = channel.draft
    if #text>255 then updateStatus(ui,text,"Keep the message under 256 bytes.") return end
    local ok, reason = ui.channels:Send(channel.id,text)
    if not ok then
        -- Sending can discover a new group. Never restore the previous draft.
        ui:RefreshChannelPane()
        if bound(ui)==channel then updateStatus(ui,channel.draft,reason or "Send failed") end
        return
    end
    if bound(ui)~=channel or channel.draft~=text then return end
    pane.input:SetText("")
    if ui.opts.focus then pane.input:SetFocus() else pane.input:ClearFocus() end
end

local function whisperSender(ui,row,mouse)
    local sender, line = row.sender,row.line
    local pressed = sender.pressed
    sender.pressed = nil
    if mouse~="LeftButton" or not sender:IsVisible() or not line or line.out
        or (pressed~=nil and pressed~=line) or not bound(ui) then return end
    -- Refresh can retire the session or redraw this pooled row. Only open
    -- the original character while the same line still occupies this slot.
    if ui.channels:Refresh() then ui:ChannelsChanged() end
    local channel = bound(ui)
    if not channel or row.line~=line or channel.lines[row.index]~=line then return end
    local check = C_ChatInfo and C_ChatInfo.IsChatLineCensored
    if line.id and check and ns.Read(check,line.id)~=false then return end
    local peer = whisperPeer(ui,line.name)
    if peer and peer.name==line.name then ui:ShowThread(ui.store:Open(peer),true) end
end

local function senderButton(ui,row)
    local button = ui:Frame(row,0,0,1,1,"Button")
    local underline = button:CreateTexture(nil,"HIGHLIGHT")
    underline:SetColorTexture(1,1,1,1)
    underline:SetPoint("BOTTOMLEFT",button,"BOTTOMLEFT",0,1)
    underline:SetPoint("BOTTOMRIGHT",button,"BOTTOMRIGHT",0,1)
    underline:SetHeight(1)
    ui:Color(underline,"ink")
    button:SetScript("OnMouseDown",function(b) b.pressed=row.line end)
    button:SetScript("OnClick",function(_,mouse) whisperSender(ui,row,mouse) end)
    button:SetScript("OnEnter",function(b)
        if not GameTooltip or not row.line or not bound(ui) then return end
        GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
        GameTooltip:SetText(ns.L("Whisper").." • "..row.line.name,1,1,1)
        GameTooltip:Show()
    end)
    local function leave(b)
        if GameTooltip and GameTooltip:IsOwned(b) then GameTooltip:Hide() end
    end
    button:SetScript("OnLeave",leave)
    button:SetScript("OnHide",function(b)
        if b.pressed then b.pressed=false end
        leave(b)
    end)
    return button
end

local function buildRow(ui,pane)
    local row = ui:Frame(pane.content,0,0,40,30,"Button")
    row.fill = ui:Round(row,0,0,40,30,10,"panel")
    row.body = ui:Text(row,0,0,40,20,"","message")
    row.body:SetWordWrap(true)
    row.body:SetNonSpaceWrap(true)
    row.name = ui:Text(row,0,0,100,17,"",12,"ink","LEFT",true)
    row.sender = senderButton(ui,row)
    row.stamp = ui:Text(row,0,0,64,20,"",11,"soft")
    ui:Font(row.name,12,true,"contact")
    ui:Font(row.stamp,11,false,"time")
    row.avatar = ui:Frame(row,-30,0,24,24)
    ui:Icon(row.avatar,0,0,24,"Round","active")
    row.initials = ui:Text(row.avatar,0,0,24,24,"",10,"ink","CENTER",true)
    -- Preserve native item links. Channel rows have no backing whisper for
    -- the main transcript's URL, quote or reaction actions.
    ui:BindMessageLinks(row,function() end)
    row:SetScript("OnEnter",function()
        if ui.opts.timeMode=="hover" and ui.opts.clock~="off" then row.stamp:Show() end
    end)
    row:SetScript("OnLeave",function() if ui.opts.timeMode=="hover" then row.stamp:Hide() end end)
    return row
end

local function clearRow(row)
    row.sender:Hide()
    row:Hide()
    row.line,row.index=nil,nil
    row.name:SetText("")
    row.body:SetText("")
    row.stamp:SetText("")
    row.initials:SetText("")
end

local function draw(ui,pane,row,r,index)
    local line, opts = r.line, ui.opts
    local right = line.out and not opts.plainChat
    local x = right and pane.log:GetWidth()-r.w or r.inset
    if row.line~=line then row.sender:Hide() row:Hide() end
    row.line,row.index=line,index
    place(row,x,r.top+r.heading)
    row:SetSize(r.w,r.h)
    place(row.body,r.pad,r.yPad)
    row.body:SetSize(r.w-2*r.pad,r.h-2*r.yPad)
    row.body:SetText(line.text)
    ui:StyleBubble(row.fill,row.body,line.out,r.w,r.h)
    row.name:SetShown(r.heading>0)
    row.sender:SetShown(not line.out and r.heading>0)
    if r.heading>0 then
        row.name:SetText(line.out and ns.L("You") or (line.leader and "★ " or "")..line.name)
        row.name:SetSize(pane.log:GetWidth()-r.inset,r.heading)
        row.name:SetJustifyH(right and "RIGHT" or "LEFT")
        place(row.name,r.inset-x,-r.heading)
        if not line.out then
            local width=math.min(row.name:GetWidth(),math.ceil(row.name:GetUnboundedStringWidth())+2)
            row.sender:SetSize(width,r.heading)
            place(row.sender,r.inset-x,-r.heading)
        end
        local color = not opts.highContrast and (opts.classColor or opts.classAccent) and ns.ClassColor(line.class)
        if color then row.name:SetTextColor(color.r,color.g,color.b) else ui:Color(row.name,"ink") end
    end
    row.avatar:SetShown(r.inset>0)
    local coords = opts.avatarMode=="class" and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[line.class]
    if coords then
        if not row.portrait then
            row.portrait=row.avatar:CreateTexture(nil,"ARTWORK")
            row.portrait:SetAllPoints(row.avatar)
            row.portrait:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
        end
        row.portrait:SetTexCoord(unpack(coords))
    end
    if row.portrait then row.portrait:SetShown(not not coords) end
    row.initials:SetText(r.inset>0 and not coords and ns.AvatarInitials(line.name) or "")
    row.stamp:SetShown(r.stamp>0 and opts.timeMode~="hover")
    if r.stamp>0 then
        row.stamp:SetText(ns.Timestamp(opts,line.time))
        row.stamp:SetWidth(r.stamp-6)
        row.stamp:SetJustifyH(right and "RIGHT" or "LEFT")
        place(row.stamp,right and -r.stamp or r.w+6,(r.h-20)/2)
    end
    row:Show()
end

-- Each channel keeps its own reading anchor, keyed by the current membership's
-- line list. Keep only enough frames for the visible part of the log.
local function paint(ui,position,reading)
    local pane, channel = ui.channelPane, bound(ui)
    if not channel then return end
    local log, used = pane.log, 0
    log:SetVerticalScroll(math.max(0,math.min(pane.bottom,position)))
    local start = log:GetVerticalScroll()
    local latest = start>=pane.bottom-1
    -- A resize can make old messages fit. Preserve the anchor and the unread
    -- marker until the reader actually scrolls down or chooses Latest.
    if not latest or not reading then pane.anchors[pane.lines]=nil end
    for i,r in ipairs(pane.layout) do
        if r.top>=start+log:GetHeight() then break end
        if r.top+r.heading+r.h>start then
            if used==0 and not latest then
                pane.anchors[pane.lines]={line=r.line,offset=start-r.top,next=pane.lines[i+1]}
            end
            used=used+1
            local row = pane.rows[used] or buildRow(ui,pane)
            pane.rows[used]=row
            draw(ui,pane,row,r,i)
        end
    end
    for i=used+1,#pane.rows do clearRow(pane.rows[i]) end
    if latest and not reading and channel.unread>0 then
        channel.unread=0
        ui:RefreshChannelButtons()
    end
    pane.latest:SetShown(not latest or channel.unread>0)
    pane.latest.caption:SetText(channel.unread>0 and ns.L("%d new"):format(channel.unread) or ns.L("Latest"))
end

local function transcript(ui,channel,opening)
    local pane, opts = ui.channelPane, ui.opts
    local log, probe = pane.log,pane.probe
    local anchor = pane.anchors[pane.lines]
    local y, restore = 0, nil
    local pad, yPad = opts.plainChat and 0 or 10, opts.plainChat and 1 or 5
    local width = log:GetWidth()
    local cap = opts.plainChat and width or math.floor(width*opts.bubbleWidth/100)
    local font = opts.typeface..":"..opts.messageFont..":"..opts.font
    for i,line in ipairs(pane.lines) do
        local r = pane.layout[i] or {}
        pane.layout[i]=r
        r.line,r.top,r.pad,r.yPad=line,y,pad,yPad
        r.heading = (not line.out or opts.senderNames or opts.plainChat) and math.max(17,opts.contactSize+5) or 0
        r.inset = (not line.out and opts.avatarMode~="off") and 30 or 0
        local stamp = opts.clock~="off" and (opts.timeMode~="gap" or i==1 or line.time-pane.lines[i-1].time>=opts.timeGap*60)
        r.stamp = stamp and math.max((opts.clock=="12h" or opts.timeMode=="relative") and 72 or 45,opts.timeSize*6) or 0
        local limit = math.min(cap,width-r.inset-r.stamp)-2*pad
        local size = pane.sizes[line]
        if not size or size.limit~=limit or size.font~=font then
            probe:SetText(line.text)
            local w = math.min(limit,math.max(14,math.ceil(probe:GetUnboundedStringWidth())+2))
            probe:SetWidth(w)
            size={w=w,h=math.max(17,math.ceil(probe:GetStringHeight())+1),limit=limit,font=font}
            pane.sizes[line]=size
        end
        r.w,r.h=size.w+2*pad,size.h+2*yPad
        if anchor and line==anchor.line then restore=y+math.min(anchor.offset,r.heading+r.h-1)
        elseif anchor and line==anchor.next and not restore then restore=y end
        y=y+r.heading+r.h+opts.spacing
    end
    probe:SetText("")
    for i=#pane.layout,#pane.lines+1,-1 do pane.layout[i]=nil end
    pane.bottom=math.max(0,y-log:GetHeight())
    pane.content:SetSize(width,log:GetHeight()+pane.bottom)
    log:UpdateScrollChildRect()
    if opening and not anchor and opts.firstUnread and channel.unread>0 then
        local unread = channel.unread
        for i=#pane.lines,1,-1 do
            if not pane.lines[i].out then unread=unread-1 end
            if unread==0 then restore=pane.layout[i].top break end
        end
    end
    paint(ui,restore or anchor and 0 or pane.bottom,anchor and channel.unread>0)
end

function UI:RefreshChannelPane()
    local pane, channel = self.channelPane,self.channels[self.channelID]
    if not pane then return end
    local locked = ns.Locked()
    if self.channels.locked~=nil and self.channels.locked~=locked then
        self.channels:Refresh()
        if pane:IsVisible() then return self:ChannelsChanged() end
        locked=self.channels.locked
    end
    local reason = unavailable(self,channel)
    local available = pane:IsVisible() and not reason
    local visible, native = available and not locked, available and locked
    local lines = visible and channel.lines or nil
    local opening = pane.lines~=lines
    local label = channel and self:ChannelLabel(channel.id) or ""
    pane.blocked=reason
    pane.title:SetText(label)
    pane.destination:SetText(label)
    if channel then
        pane.icon:SetTexture("Interface\\AddOns\\iTell\\media\\textures\\"..self:ChannelIcon(channel.id)..".tga")
        pane.icon:SetVertexColor(self:ChannelColor(channel.id))
        pane.title:SetTextColor(self:ChannelColor(channel.id))
        pane.destination:SetTextColor(self:ChannelColor(channel.id))
    end
    pane.detail:SetText(native and ns.L("WoW chat") or visible and channel.detail or "")
    pane.log:SetShown(visible)
    pane.empty:SetShown(not visible or #lines==0)
    pane.empty:SetText(ns.L(reason or native and "Waiting for new messages." or "No messages yet."))
    local live = pane.live
    if not native or live.ids~=channel.liveIDs then clearLive(live) end
    live:SetShown(native)
    pane.native.id=native and channel.id or nil
    pane.native:SetShown(native)
    pane.nativeHint:SetText("")
    if native then
        live.ids=channel.liveIDs
        local slash=command(channel.id)
        pane.native.caption:SetText(ns.L("Open WoW chat").."  •  "..slash)
        if not nativeChat() then
            pane.native:Hide()
            pane.nativeHint:SetText(ns.L("Type %s in WoW chat."):format(slash))
        end
    end
    pane.composer:SetShown(visible)
    pane.send.hint=ns.L("Send to %s"):format(label)
    local draft = visible and channel.draft or ""
    if opening or pane.input:GetText()~=draft then
        if opening then pane.input:ClearFocus() end
        pane.syncing=true
        pane.input:SetText(draft)
        pane.syncing=nil
        updateStatus(self,draft)
    end
    pane.lines=lines
    if not visible then
        pane.latest:Hide()
        pane.layout={}
        for _,row in ipairs(pane.rows) do clearRow(row) end
        if native then renderLive(self) end
        return
    end
    transcript(self,channel,opening)
end

function UI:LayoutChannelPane(x,y,w,h,tabs)
    local pane = self.channelPane
    place(pane,x,y)
    pane:SetSize(w,h)
    local top = tabs and 38 or 0
    local right = w-(tabs and 96 or 183)
    place(pane.icon,14,top+10)
    place(pane.title,47,top+2)
    place(pane.detail,47,top+23)
    pane.title:SetWidth(right-52)
    pane.detail:SetWidth(right-52)
    place(pane.latest,right,top+7)
    pane.back:SetShown(not tabs)
    place(pane.back,w-93,top+7)
    place(pane.log,12,top+48)
    pane.log:SetSize(w-24,h-top-116)
    place(pane.live,12,top+48)
    pane.live:SetSize(w-24,h-top-116)
    local center=top+48+pane.log:GetHeight()/2
    place(pane.empty,12,center-32)
    pane.empty:SetWidth(w-24)
    place(pane.native,(w-220)/2,h-42)
    place(pane.nativeHint,12,h-68)
    pane.nativeHint:SetWidth(w-24)
    place(pane.composer,12,h-64)
    pane.composer:SetWidth(w-24)
    pane.status:SetWidth(w-110)
    place(pane.bytes,w-108,0)
    self:ResizeEdit(pane.input,w-149)
    place(pane.send,w-63,16)
end

function UI:BuildChannelPane()
    local pane = self:Frame(self.frame,0,44,520,354)
    pane:Hide()
    self.channelPane=pane
    pane.rows,pane.layout,pane.bottom={},{},0
    pane.sizes=setmetatable({},{__mode="k"})
    pane.anchors=setmetatable({},{__mode="k"})
    pane.icon=self:Icon(pane,14,10,24,"Contacts","ink")
    pane.title=self:Text(pane,14,2,240,22,"",16,"ink","LEFT",true)
    pane.detail=self:Text(pane,14,23,240,18,"",12,"soft")
    pane.latest=self:Button(pane,300,7,84,28,"Latest",function()
        if pane.live:IsVisible() then
            pane.live.offset=0
            renderLive(self)
        else
            paint(self,pane.bottom)
        end
    end)
    self:Style(pane.latest,"active","ink")
    pane.back=self:Button(pane,380,7,82,28,"Whispers",function() self:LeaveChannel() end)
    pane.empty=self:Text(pane,12,130,496,64,"",13,"soft","CENTER")
    pane.empty:SetWordWrap(true)
    pane.native=self:Button(pane,150,196,220,32,"Open WoW chat",function() openNative(self) end)
    self:Style(pane.native,"accent","white")
    pane.native:Hide()
    pane.nativeHint=self:Text(pane,12,234,496,26,"",12,"soft","CENTER")
    pane.nativeHint:SetWordWrap(true)
    local live=self:Frame(pane,12,48,496,240)
    pane.live=live
    live.rows,live.offset={},0
    live:SetClipsChildren(true)
    if live.SetHyperlinksEnabled then
        live:EnableMouse(true)
        live:SetHyperlinksEnabled(true)
        live:SetScript("OnHyperlinkClick",function(frame,link,_,mouse)
            nativeWhisper(self,frame,link,mouse)
        end)
    end
    live:EnableMouseWheel(true)
    live:SetScript("OnMouseWheel",function(_,delta)
        if not live.ids or not live:IsVisible() then return end
        live.offset=math.max(0,math.min(#live.ids-1,live.offset+delta))
        renderLive(self)
    end)
    live:Hide()
    pane.log=self:Frame(pane,12,48,496,240,"ScrollFrame")
    pane.content=CreateFrame("Frame",nil,pane.log)
    pane.content:SetSize(496,240)
    pane.log:SetScrollChild(pane.content)
    pane.log:EnableMouseWheel(true)
    pane.log:SetScript("OnMouseWheel",function(log,delta) paint(self,log:GetVerticalScroll()-delta*48) end)
    pane.probe=self:Text(pane,0,0,200,0,"","message")
    pane.probe:SetWordWrap(true)
    pane.probe:SetNonSpaceWrap(true)
    pane.probe:Hide()
    local composer = self:Frame(pane,12,290,496,54)
    pane.composer=composer
    pane.destination=self:Text(composer,0,16,76,38,"",13,"ink","CENTER",true)
    pane.input=self:Edit(composer,80,16,371,38,"Message",1024,"message")
    pane.status=self:Text(composer,0,0,410,16,"",11,"red")
    pane.bytes=self:Text(composer,412,0,84,16,"",11,"soft","RIGHT")
    pane.send=self:Button(composer,457,16,38,38,"",function() submit(self) end,nil,"Send")
    self:Icon(pane.send,1,1,36,"Round","accent"):SetDrawLayer("BACKGROUND")
    pane.send.icon:SetSize(30,30)
    place(pane.send.icon,4,4)
    self:Color(pane.send.icon,"white")
    pane.input.changed=function(text)
        if pane.syncing then return end
        local channel = bound(self)
        if not channel then return end
        local changed = (channel.draft=="")~=(text=="")
        channel.draft=text
        updateStatus(self,text)
        if changed then self:RefreshChannelButtons() end
    end
    pane.input:SetScript("OnEnterPressed",function() if self.opts.enter then submit(self) end end)
    pane:SetScript("OnHide",function()
        pane.input:ClearFocus()
        self:RefreshChannelPane()
    end)
    local elapsed, clock = 0, 0
    pane:SetScript("OnUpdate",function(_,dt)
        if live.retry then live.retry=live.retry-dt end
        if live.dirty or live.retry and live.retry<=0 then renderLive(self) end
        elapsed=elapsed+dt
        if elapsed<.25 then return end
        clock=clock+elapsed
        elapsed=0
        local locked=ns.Locked()
        if self.channels.locked~=locked or unavailable(self,self.channels[self.channelID])~=pane.blocked then
            self:RefreshChannelPane()
        end
        if clock<30 then return end
        clock=0
        if self.opts.timeMode=="relative" and self.opts.clock~="off" then
            for _,row in ipairs(pane.rows) do
                if row.line then row.stamp:SetText(ns.Timestamp(self.opts,row.line.time)) end
            end
        end
    end)
end
