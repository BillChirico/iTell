local _, ns = ...
local UI = ns.UI

-- Slot zero is the compact messenger. Save geometry by slot so detaching a
-- private conversation never adds a recipient or draft to SavedVariables.
local minW, minH, maxW, maxH = 308, 162, 740, 660
local function eligible(ui, t)
    return t and ui.store.threads[t.key] == t and not t.request and not t.ignored
        and not ui.opts.streamer
end

function UI:HasPopout(t)
    if not t or not self.popouts then return end
    for _, win in pairs(self.popouts) do
        if win.thread == t and win:IsShown() then return win end
    end
end

function UI:PopoutActive()
    if not self.popouts then return false end
    for _, win in pairs(self.popouts) do
        if win:IsShown() then return true end
    end
    return false
end

local function atEnd(win)
    return win.log:GetVerticalScroll() >= win.bottom - 1
end

function UI:ReadingPopout(t)
    local win = self:HasPopout(t)
    return win and win.log:IsVisible() and eligible(self,t) and atEnd(win)
end

function UI:FocusedPopout()
    if not self.popouts then return end
    for _,win in pairs(self.popouts) do
        if win.input:HasFocus() and win.input:IsVisible() and eligible(self,win.thread) then return win end
    end
end

local function place(object,x,y)
    object:ClearAllPoints()
    object:SetPoint("TOPLEFT",object:GetParent(),"TOPLEFT",x,-y)
end

local function clearRow(row)
    row:Hide()
    ns.ClearGroupReactions(row)
    row.line, row.clickLine, row.onLink = nil, nil, nil
    row.body:SetText("")
end

local function clearBody(win)
    win.input:ClearFocus()
    win.syncing = true
    win.input:SetText("")
    win.syncing = nil
    win.hintText:SetText("")
    win.layout, win.bottom = {}, 0
    win.measured = setmetatable({}, {__mode="kv"})
    for _,row in ipairs(win.rows) do clearRow(row) end
end

local function firstUnread(ui,win)
    local t = win.thread
    if not t or t.unread==0 or win.topLine or not ui.opts.firstUnread then return end
    local unseen = ui.store:UnreadLines(t)
    for _,line in ipairs(t.lines) do
        if unseen[line] then
            win.topLine, win.offset = line, 0
            break
        end
    end
end

local function release(win)
    win:Hide()
    clearBody(win)
    win.thread, win.failure, win.topLine, win.nextLine = nil, nil, nil, nil
    win.title.caption:SetText("")
    win.title.thread, win.title.hint = nil, nil
    if GameTooltip and GameTooltip:IsOwned(win.title) then GameTooltip:Hide() end
end

local function messageRow(ui, win)
    local row = ui:Frame(win.content,0,0,40,24,"Button")
    if not win.compact then row.fill = ui:Round(row,0,0,40,24,9,"panel") end
    row.body = ui:Text(row,0,0,40,24,"","message")
    row.body:SetWordWrap(true)
    row.body:SetNonSpaceWrap(true)
    local function resolve()
        if row:IsVisible() and eligible(ui,win.thread) then return win.thread end
    end
    ui:BindMessageLinks(row, resolve)
    ui:BindDoubleClick(row, resolve)
    row:SetScript("OnMouseUp",function(_,button)
        local t = resolve()
        if button ~= "RightButton" or not t or ns.Locked() then return end
        for i,line in ipairs(t.lines) do
            if line == row.line then
                ui:ShowThread(t,false,i,nil,"peek")
                ui:LineMenu(row)
                return
            end
        end
    end)
    return row
end

-- The detached view has its own viewport and reading anchor. Never replace
-- the main transcript's active thread or scroll position to render it.
local function paint(ui,win,position)
    local log = win.log
    log:SetVerticalScroll(math.max(0,math.min(win.bottom,position)))
    local start, used = log:GetVerticalScroll(), 0
    win.topLine, win.nextLine = nil, nil
    for i,r in ipairs(win.layout) do
        if r.top > start+log:GetHeight() then break end
        if r.top+r.h > start then
            if used == 0 and not atEnd(win) then
                win.topLine, win.offset = r.line, start-r.top
                win.nextLine = win.layout[i+1] and win.layout[i+1].line
            end
            used = used+1
            local row = win.rows[used] or messageRow(ui,win)
            win.rows[used] = row
            if row.line ~= r.line then clearRow(row) end
            row.line = r.line
            row:SetSize(r.w,r.h)
            place(row,r.line.out and log:GetWidth()-r.w or 0,r.top)
            row.body:SetSize(r.w-2*r.pad,r.bodyHeight-2*r.inset)
            place(row.body,r.pad,r.inset)
            row.body:SetText(r.text)
            if win.compact then ui:Color(row.body,r.line.out and "ink" or "text")
            else ui:StyleBubble(row.fill,row.body,r.line.out,r.w,r.bodyHeight) end
            ui:DrawGroupReactions(row,r.h>r.bodyHeight and win.thread,r.bodyHeight,r.line.out)
            row:Show()
        end
    end
    for i=used+1,#win.rows do clearRow(win.rows[i]) end
    win.latest:SetShown(not atEnd(win) or win.thread.unread>0)
end

local function reaction(index)
    return index and ("  |T"..ns.ReactionTexture(index)..":16:16|t") or ""
end

local function transcript(ui,win)
    local t, log, probe = win.thread, win.log, win.probe
    local w = log:GetWidth()
    local plain = win.compact or ui.opts.plainChat
    local pad, inset = plain and 0 or 10, plain and 0 or 5
    local limit = plain and w or math.floor(w*ui.opts.bubbleWidth/100)-2*pad
    local name = ui:Label(t)
    local key = table.concat({limit,ui.opts.typeface,ui.opts.messageFont,ui.opts.font,
        ui.opts.clock,name,pad},":")
    local y, restore, fallback = 0, nil, nil
    for i,line in ipairs(t.lines) do
        -- Measurements follow their lines across deletions and rollovers.
        local r = win.measured[line]
        local mine, theirs = ui.opts.reactions and line.mine, ui.opts.reactions and line.theirs
        if not r or r.key ~= key or mine~=r.mine or theirs~=r.theirs then
            local prefix = ""
            if plain or t.room and not line.out then
                if plain and ui.opts.clock ~= "off" then
                    prefix = date(ui.opts.clock == "12h" and "%I:%M %p  " or "%H:%M  ",line.at)
                end
                prefix = prefix .. (line.out and ns.L("You") or line.author or name) .. "  •  "
            end
            local text = prefix .. ns.TranscriptText(line) .. reaction(mine) .. reaction(theirs)
            probe:SetText(text)
            local width = plain and w or math.min(limit,math.max(14,math.ceil(probe:GetUnboundedStringWidth())+2))
            probe:SetWidth(width)
            r = {line=line,key=key,pad=pad,inset=inset,w=width+2*pad,text=text,mine=mine,theirs=theirs,
                bodyHeight=math.max(17,math.ceil(probe:GetStringHeight())+1)+2*inset}
            win.measured[line] = r
        end
        r.h = r.bodyHeight + (t.room and ui:GroupReactionHeight(line) or 0)
        win.layout[i] = r
        r.top = y
        if line == win.topLine then restore = y+math.min(win.offset,r.h-1) end
        if line == win.nextLine then fallback = y end
        y = y+r.h+(plain and 2 or ui.opts.spacing)
    end
    for i=#win.layout,#t.lines+1,-1 do win.layout[i]=nil end
    probe:SetText("")
    win.bottom = math.max(0,y-log:GetHeight())
    win.content:SetSize(w,log:GetHeight()+win.bottom)
    log:UpdateScrollChildRect()
    paint(ui,win,restore or fallback or (win.topLine and 0) or win.bottom)
end

local function sync(ui,win)
    local t = win.thread
    local name = t.tag or t.name
    if t.alias then name = name .. " (" .. t.alias .. ")" end
    if t.room then name = ns.L("Group") .. " • " .. name end
    local count = t.unread>0 and "(" .. t.unread .. ")  " or ""
    win.title.caption:SetText(count .. name)
    win.title.hint = name .. "\n" .. ns.L(win.compact and "Switch conversation" or "Conversation options")
    ui:Color(win.title.caption,"text")
    ui:ContactColor(t,win.title.caption,true)
    if win.minimized then return end
    win.dots:SetShown(ns.IsTyping(t))
    -- Quoted and split drafts require their explicit review controls. Do
    -- not send or edit only the visible portion from a smaller window.
    local review = t.replyLine ~= nil or t.split ~= nil
    win.continue:SetShown(review)
    win.input:SetShown(not review)
    win.send:SetShown(not review)
    win.input.prompt:SetText(ns.L(t.room and "Group message" or "Whisper"))
    win.send.hint = ns.L(t.room and "Send group message" or "Send whisper")
    local draft = ui.store.drafts[t.key] or ""
    if win.input:GetText() ~= draft then
        win.syncing = true
        win.input:SetText(draft)
        win.syncing, win.failure = nil, nil
    end
    win.bytes:SetText(review and "" or #draft.." / 255")
    ui:Color(win.bytes,#draft>255 and "red" or "soft")
    local state = ui:Delivery(t)
    local warning = win.failure or (t.room or state=="No echo yet" or state=="Send failed") and state
    local private = ui.store:IsPrivate(t) or t.draftPrivate or t.replyLine and t.replyLine.private
        or t.split and t.split.private
    win.hintText:SetText((private and ns.L("Private").."  " or "") .. ns.L(warning or ""))
    ui:Color(win.hintText,warning and "red" or "soft")
end

function UI:SyncPopouts()
    if not self.popouts then return end
    for _,win in pairs(self.popouts) do
        if win.thread then
            if eligible(self,win.thread) and win.thread.tab then sync(self,win)
            else release(win) end
        end
    end
end

local function layout(ui,win)
    local w,h = win:GetWidth(),win:GetHeight()
    win.base:Fit(w,h)
    win.bar:SetWidth(w)
    win.title:SetWidth(w-155)
    win.title.caption:SetWidth(w-163)
    place(win.dots,w-150,11)
    place(win.latest,w-125,2)
    place(win.dock,w-95,2)
    place(win.minimize,w-65,2)
    place(win.close,w-35,2)
    win.minimize.hint = ns.L(win.minimized and "Restore" or "Minimize")
    win.minimize.icon:SetTexture("Interface\\AddOns\\iTell\\media\\textures\\"..
        (win.minimized and "Down" or "Minus")..".tga")
    win.body:SetShown(not win.minimized)
    if win.minimized then
        win.latest:Hide()
        win.dots:Hide()
        return
    end
    win.body:SetSize(w,h-34)
    win.log:SetSize(w-22,h-94)
    place(win.input,9,h-76)
    ui:ResizeEdit(win.input,w-65)
    place(win.send,w-54,h-76)
    place(win.hintText,11,h-93)
    win.hintText:SetWidth(w-110)
    place(win.bytes,w-96,h-93)
    place(win.continue,(w-210)/2,h-76)
    place(win.grip,w-16,h-50)
    win.grip:SetShown(win.SetResizeBounds and not ui.opts.lock)
    if win.thread then transcript(ui,win) end
end

local function restoreSize(ui,win)
    local db = ui.store.db
    if type(db.popoutSizes) ~= "table" then db.popoutSizes = {} end
    win.sizes = db.popoutSizes
    local size = win.sizes[win.slot]
    local w,h = win.compact and 350 or 408, win.compact and 192 or 278
    if type(size)=="table" and type(size.w)=="number" and type(size.h)=="number"
        and size.w>=minW and size.h>=minH and size.w<=maxW and size.h<=maxH then
        w,h = size.w,size.h
    end
    win.fullHeight = h
    win:SetSize(w,win.minimized and 34 or h)
    ui:Position(win,win.key)
    if not db[win.key] then
        local anchor = win.slot==0 and "BOTTOMRIGHT" or (win.slot%2==0 and "TOPLEFT" or "TOPRIGHT")
        win:ClearAllPoints()
        win:SetPoint(anchor,UIParent,anchor,anchor=="TOPLEFT" and 40 or -40,
            win.slot==0 and 140 or win.slot<=2 and -80 or -400)
    end
end

function UI:RefreshPopouts()
    if not self.popouts then return end
    for _,win in pairs(self.popouts) do
        if win.thread then
            if not eligible(self,win.thread) or not win.thread.tab or win.slot>self.opts.popoutLimit then
                release(win)
            else
                win:SetScale(self.opts.scale/100)
                if not self.opts.fade then win.idle=0 win:SetAlpha(1) end
                if win.sizes ~= self.store.db.popoutSizes then restoreSize(self,win) end
                layout(self,win)
                sync(self,win)
            end
        end
    end
end

local function changed(ui,win,text,user)
    local t = win.thread
    if win.syncing or not eligible(ui,t) or not win.input:IsVisible() or t.replyLine or t.split then return end
    win.failure = nil
    local hadDraft = ui.store:HasDraft(t)
    if not text:find("%S") then ns.StopTyping(t)
    elseif user and not win.inserting then ns.TypingEdit(t) end
    if text=="" then t.draftPrivate=nil end
    ui.store.drafts[t.key] = text~="" and text or nil
    if ui.store.active==t then
        ui.loadingDraft = true
        ui.input:SetText(text)
        ui.loadingDraft = nil
        ui.error:Hide()
        ui:UpdateComposer()
    else sync(ui,win) end
    if hadDraft ~= (text~="") then ui:UpdateTabs() end
end

local function send(ui,win)
    local t = win.thread
    if not eligible(ui,t) or not win.input:IsVisible() or t.replyLine or t.split then return end
    local text = win.input:GetText()
    if text ~= (ui.store.drafts[t.key] or "") then sync(ui,win) return end
    if #text>255 then ui:ShowThread(t,true) return end
    local ok,reason = ui:SendDraft(t,text,t.draftPrivate)
    if not ok then
        win.failure = reason
        sync(ui,win)
        return
    end
    win.input:SetText("")
    if ui.opts.focus then win.input:SetFocus() else win.input:ClearFocus() end
end

local function minimize(ui,win,collapse)
    win.minimized = collapse
    if collapse then
        win.fullHeight = win:GetHeight()
        clearBody(win)
    else firstUnread(ui,win)
    end
    local point,_,relative,x,y = win:GetPoint()
    if win.GetTop and win:GetTop() then
        point,relative,x,y = "TOPLEFT","BOTTOMLEFT",win:GetLeft(),win:GetTop()
    end
    win:ClearAllPoints()
    win:SetPoint(point,UIParent,relative,x,y)
    if win.SetResizeBounds then win:SetResizeBounds(minW,collapse and 34 or minH,maxW,maxH) end
    win:SetSize(win:GetWidth(),collapse and 34 or win.fullHeight)
    layout(ui,win)
    sync(ui,win)
    if not collapse and atEnd(win) then
        win.thread.unread = 0
        ui:UpdateTabs()
    end
end

local function switch(ui,win)
    if not win.compact then ui:TabMenu(win.title) return end
    if not MenuUtil then return end
    MenuUtil.CreateContextMenu(win.title,function(_,root)
        if root.SetScrollMode then root:SetScrollMode(360) end
        for _,t in ipairs(ui.store.tabs) do
            if eligible(ui,t) then
                local label = ui:Label(t) .. (t.unread>0 and " ("..t.unread..")" or "")
                if t.room then label = ns.L("Group") .. " • " .. label end
                root:CreateButton(label,function()
                    if win:IsShown() and eligible(ui,t) and t.tab then ui:CompactChat(t) end
                end)
            end
        end
    end)
end

local function build(ui,slot)
    local win = CreateFrame("Frame",nil,UIParent)
    win.slot,win.key,win.compact = slot,"popout"..slot,slot==0
    win.rows,win.layout,win.bottom = {},{},0
    win:Hide()
    win:SetToplevel(true)
    win:EnableMouse(true)
    win:SetSize(408,278)
    win.base = ui:Round(win,0,0,408,278,14,"base")
    win.bar = ui:Frame(win,0,0,408,34)
    win.title = ui:Button(win.bar,8,2,220,30,"",function() switch(ui,win) end)
    for _,part in ipairs(win.title.fill.parts) do part:Hide() end
    win.title.caption:SetJustifyH("LEFT")
    ui:Font(win.title.caption,13,true,"contact")
    win.dots = ui:TypingDots(win.bar,0,0,true)
    local function scroll(to)
        if not win.thread or win.minimized then return end
        paint(ui,win,to)
        if atEnd(win) and win.thread.unread>0 then
            win.thread.unread=0
            ui:UpdateTabs()
        end
    end
    win.latest = ui:Button(win.bar,0,0,28,30,"",function() scroll(win.bottom) end,"Latest","Down")
    local function dock()
        local t = win.thread
        release(win)
        if eligible(ui,t) then ui:ShowThread(t,true) end
    end
    win.dock = ui:Button(win.bar,0,0,28,30,"",dock,"Dock in iTell","Tabs")
    win.minimize = ui:Button(win.bar,0,0,28,30,"",function() minimize(ui,win,not win.minimized) end,"Minimize","Minus")
    win.close = ui:Button(win.bar,0,0,28,30,"",function() release(win) end,"Close","Close")
    ui:Movable(win,win.key,win.bar,win.title,win.latest,win.dock,win.minimize,win.close)
    win.body = ui:Frame(win,0,34,408,244)
    win.log = ui:Frame(win.body,11,0,386,184,"ScrollFrame")
    win.content = CreateFrame("Frame",nil,win.log)
    win.content:SetSize(386,184)
    win.log:SetScrollChild(win.content)
    win.log:EnableMouseWheel(true)
    win.log:SetScript("OnMouseWheel",function(_,d) scroll(win.log:GetVerticalScroll()-d*44) end)
    win.probe = ui:Text(win.body,0,0,120,0,"","message")
    win.probe:SetWordWrap(true)
    win.probe:SetNonSpaceWrap(true)
    win.probe:Hide()
    win.input = ui:Edit(win.body,0,0,340,33,"Whisper",1024,"message")
    win.input.focusLost = function() ns.StopTyping(win.thread) end
    win.input.changed = function(text,user) changed(ui,win,text,user) end
    win.input:SetScript("OnEnterPressed",function() if ui.opts.enter then send(ui,win) end end)
    win.bytes = ui:Text(win.body,0,0,84,16,"",11,"soft","RIGHT")
    win.hintText = ui:Text(win.body,0,0,205,16,"",11,"soft")
    win.send = ui:Button(win.body,0,0,32,33,"",function() send(ui,win) end,"Send whisper","Send")
    ui:Color(win.send.icon,"ink")
    win.continue = ui:Button(win.body,0,0,210,33,"Continue in iTell",dock)
    win.grip = ui:Button(win.body,0,0,16,16,"",nil,"Resize iTell","Grip")
    win.grip.icon:SetSize(12,12)
    if win.SetResizable and win.SetResizeBounds then
        win:SetResizable(true)
        win:SetResizeBounds(minW,minH,maxW,maxH)
        win.grip:RegisterForDrag("LeftButton")
        win.grip:SetScript("OnDragStart",function()
            if not ui.opts.lock and not win.minimized then win:StartSizing("BOTTOMRIGHT") end
        end)
        win.grip:SetScript("OnDragStop",function()
            win:StopMovingOrSizing()
            win.sizes[slot] = {w=win:GetWidth(),h=win:GetHeight()}
            local point,_,relative,x,y = win:GetPoint()
            ui.store.db[win.key] = {point=point,relative=relative,x=x,y=y}
        end)
    end
    win:SetScript("OnSizeChanged",function() layout(ui,win) end)
    local elapsed = 0
    win:SetScript("OnUpdate",function(_,dt)
        if not ui.opts.fade then return end
        elapsed = elapsed+dt
        if elapsed<.15 then return end
        if win:IsMouseOver() or win.input:HasFocus() then win.idle=0
        else win.idle=win.idle+elapsed end
        elapsed=0
        win:SetAlpha(win.idle>5 and .45 or 1)
    end)
    return win
end

local function open(ui,t,slot)
    if not eligible(ui,t) then return end
    local previous = ui:HasPopout(t)
    if previous and previous.slot ~= slot then release(previous) end
    local win = ui.popouts[slot] or build(ui,slot)
    ui.popouts[slot] = win
    if win.thread ~= t then
        release(win)
        win.minimized = nil
        if win.SetResizeBounds then win:SetResizeBounds(minW,minH,maxW,maxH) end
        restoreSize(ui,win)
    end
    ui.store:Open(t)
    win.thread,win.title.thread = t,t
    win.idle=0
    win:SetAlpha(1)
    firstUnread(ui,win)
    win:Show()
    if win.minimized then minimize(ui,win,false) end
    if win.Raise then win:Raise() end
    if win.compact then ui.frame:Hide() end
    win:SetScale(ui.opts.scale/100)
    layout(ui,win)
    if atEnd(win) then t.unread=0 end
    ui:UpdateTabs()
    if win.input:IsVisible() and (win.compact or ui.store.active==t and ui.input:HasFocus()) then
        win.input:SetFocus()
    end
    return win
end

function UI:PopOut(t)
    t = t or self.store.active
    if not t then self:NewChat(true) return end
    if not eligible(self,t) then return end
    self.popouts = self.popouts or {}
    local current = self:HasPopout(t)
    if current and not current.compact then return open(self,t,current.slot) end
    for i=1,self.opts.popoutLimit do
        if not self.popouts[i] or not self.popouts[i].thread then return open(self,t,i) end
    end
    print("iTell",ns.L("Close or dock a separate window first."))
end

function UI:CompactChat(t)
    local current = self.popouts and self.popouts[0]
    if not t and current and current:IsShown() then
        current.dock:GetScript("OnClick")()
        return
    end
    t = t or self.store.active
    if not t then self:NewChat(true) return end
    self.popouts = self.popouts or {}
    return open(self,t,0)
end
