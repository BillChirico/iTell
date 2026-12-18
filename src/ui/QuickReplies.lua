local _, ns = ...
local UI = ns.UI
local defaults = {
    {code="omw", text="On my way, {name}!"},
    {code="sec", text="Give me a minute, {name}."},
    {code="busy", text="I'm busy in {zone}. I'll whisper you later."},
    {code="invite", text="Level {level} {class} here. Can I get an invite?"},
    {code="price", text="How much are you asking, {name}?"},
    {code="thanks", text="Thanks, {name}!"},
    {code="loc", text="I'm in {zone} at {coords}."},
    {code="group", text="We're at {group}. Want to join?"},
}
local limit=24

local function valid(text, size)
    return type(text)=="string" and #text<=size and not text:find("[%c|]")
end

-- Stable slot numbers keep a contact's preferred reply attached to the same
-- template as it moves. Explicit empty strings suppress the built-in replies.
local function load(ui)
    local db=ui.store.db
    local replies, order, seen, meta = {}, {}, {}, {}
    for i=1,limit do
        local text=type(db.replies)=="table" and db.replies[i]
        if valid(text,255) then replies[i]=text end
        local data=type(db.replyInfo)=="table" and db.replyInfo[i]
        if type(data)=="table" then
            meta[i]={name=valid(data.name,32) and data.name or nil,
                category=valid(data.category,32) and data.category or nil}
        end
        local index=type(db.replyOrder)=="table" and db.replyOrder[i]
        if type(index)=="number" and index>=1 and index<=limit and index%1==0 and not seen[index] then
            order[#order+1],seen[index]=index,true
        end
    end
    for i=1,limit do if not seen[i] then order[#order+1]=i end end
    db.replies,db.replyInfo,db.replyOrder=replies,meta,order
    ui.recentReplies={}
    return db
end

local function data(ui)
    if not ui.recentReplies then return load(ui) end
    return ui.store.db
end

local function body(db,i)
    return db.replies[i] or defaults[i] and defaults[i].text or ""
end

-- A built-in shortcut belongs to the original template only. A custom name
-- anywhere in the library wins, regardless of the order of the slots.
local function presetCode(db,i)
    local preset=defaults[i]
    if not preset or db.replies[i]~=nil or db.replyInfo[i] and db.replyInfo[i].name then return end
    for _,info in pairs(db.replyInfo) do
        if info.name and info.name:lower()==preset.code then return end
    end
    return preset.code
end

local function coordinates()
    local map=ns.Read(C_Map and C_Map.GetBestMapForUnit,"player")
    local pos=map and ns.Read(C_Map.GetPlayerMapPosition,map,"player")
    if not pos then return end
    local ok,x,y=pcall(function() return pos:GetXY() end)
    x,y=ns.Public(x),ns.Public(y)
    if ok and type(x)=="number" and type(y)=="number" and x>=0 and x<=1 and y>=0 and y<=1 then
        return ("%.1f, %.1f"):format(x*100,y*100)
    end
end

local variables={
    name=function(t) return t.name end,
    player=function() return ns.UnitName("player") or ns.Read(UnitName,"player") end,
    target=function() return ns.TargetName() or ns.Read(UnitName,"target") end,
    zone=function() return ns.Read(GetRealZoneText) or ns.Read(GetZoneText) end,
    subzone=function() return ns.Read(GetSubZoneText) end,
    coords=coordinates,
    level=function() return ns.Read(UnitLevel,"player") end,
    class=function() return ns.Read(UnitClass,"player") end,
    time=function() return date("%H:%M") end,
    group=function()
        local n=ns.Read(GetNumGroupMembers)
        if type(n)=="number" then
            return math.max(1,n).."/"..(ns.Read(IsInRaid) and (MAX_RAID_MEMBERS or 40) or 5)
        end
    end,
}

local function expand(t,text)
    local missing
    local result=text:gsub("{(%a+)}",function(key)
        local read=variables[key]
        if not read then return end
        local value=read(t)
        if type(value)=="number" then value=tostring(value) end
        if not valid(value,255) or value=="" then missing=key return end
        return value
    end)
    if missing then return nil,ns.L("Unavailable field • {%s}"):format(missing) end
    return result
end

function UI:InsertReply(t,i,replace)
    if not t or self.store.active~=t or self.store.threads[t.key]~=t or self.opts.streamer
        or ns.Locked() or not self.chat:IsVisible() then return end
    local text=body(data(self),i)
    if text=="" then return end
    local expanded,reason=expand(t,text)
    if not expanded or #expanded>1024 then
        self.error.label:SetText(reason or ns.L("Draft too long to insert."))
        self.error:Show()
        return
    end
    if replace then
        ns.StopTyping()
        self.loadingDraft=true
        self.input:SetText("")
        self.loadingDraft=nil
    end
    if not self:InsertDraft(expanded) then return end
    local recent=self.recentReplies
    for j,slot in ipairs(recent) do if slot==i then table.remove(recent,j) break end end
    table.insert(recent,1,i)
    recent[6]=nil
end

function UI:QuickShortcut(code,replace)
    local db=data(self)
    code=code:lower()
    local i=db.replyOrder[tonumber(code)]
    if not i then
        for _,id in ipairs(db.replyOrder) do
            local info=db.replyInfo[id]
            local name=info and info.name or presetCode(db,id)
            if name and name:lower()==code then i=id break end
        end
    end
    if i then self:InsertReply(self.store.active,i,replace) end
end

local function edit(ui,i,key,initial,guard)
    if ui.opts.streamer then return end
    local db=data(ui)
    local info=db.replyInfo[i] or {}
    local title=key=="name" and "Reply name" or key=="category" and "Category" or "Quick reply • Clear to remove"
    ui:EditValue(ns.L(title),initial or key and (info[key] or "") or body(db,i),function(value)
        if ui.opts.streamer or guard and not guard() then return ns.L("Conversation changed.") end
        if key then
            if not valid(value,32) then return ns.L("Plain text only, up to %d bytes."):format(32) end
            info[key]=value:find("%S") and value or nil
            db.replyInfo[i]=info
        else
            if not valid(value,255) then return ns.L("Use plain text up to 255 bytes.") end
            db.replies[i]=value
            if value=="" then
                db.replyInfo[i]=nil
                for _,t in pairs(ui.store.threads) do if t.preferredReply==i then t.preferredReply=nil end end
            end
        end
        ui:RefreshReplies()
    end)
end

local function create(ui, text, guard)
    local db=data(ui)
    for _,slot in ipairs(db.replyOrder) do
        if body(db,slot)=="" then edit(ui,slot,nil,text or "",guard) return end
    end
    ui:ShowReplies()
    ui.library.hint:SetText(ns.L("All 24 slots are in use. Clear a reply to free a slot."))
end

function UI:SaveReply(t,line)
    local function validSource()
        if self.store.active~=t or self.store.threads[t.key]~=t or ns.Locked() or self.opts.streamer
            or not line.out or line.private or self.store:IsPrivate(t) then return false end
        for _,source in ipairs(t.lines) do if source==line then return true end end
    end
    if validSource() then create(self,ns.PlainText(line.text),validSource) end
end

function UI:ReplyMenu(root,t)
    if self.opts.streamer then return end
    local db=data(self)
    local function add(menu,slot)
        local text=body(db,slot)
        if not menu or text=="" then return end
        local info=db.replyInfo[slot]
        local code=presetCode(db,slot)
        local label=code and "/"..code.."  •  "..text or info and info.name or text
        menu:CreateButton(label,function()
            if body(db,slot)==text then self:InsertReply(t,slot) end
        end)
    end
    root:CreateDivider()
    root:CreateTitle(ns.L("Quick replies"))
    if t.preferredReply then add(root:CreateButton(ns.L("Preferred")),t.preferredReply) end
    if #self.recentReplies>0 then
        local recent=root:CreateButton(ns.L("Recent replies"))
        for _,slot in ipairs(self.recentReplies) do add(recent,slot) end
    end
    local categories={}
    for j,slot in ipairs(db.replyOrder) do
        if j<=8 then add(root,slot) end
        local info=db.replyInfo[slot]
        if info and info.category then
            local group=info.category
            if not categories[group] then categories[group]=root:CreateButton(group) end
            add(categories[group],slot)
        end
    end
    root:CreateDivider()
    root:CreateButton(ns.L("Manage replies"),function() self:ShowReplies() end)
    root:CreateButton(ns.L("New reply"),function() create(self) end)
    local menu=root:CreateButton(ns.L("Edit replies"))
    if not menu then return end
    for j=1,8 do
        local slot=db.replyOrder[j]
        menu:CreateButton(ns.L("Reply").." "..j,function() edit(self,slot) end)
    end
    local reset=menu:CreateButton(ns.L("Restore defaults"))
    if reset then
        reset:CreateButton(ns.L("Confirm"),function()
            db.replies,db.replyInfo,db.replyOrder=nil,nil,nil
            for _,thread in pairs(self.store.threads) do thread.preferredReply=nil end
            load(self)
        end)
    end
end

function UI:ShowReplies()
    if self.opts.streamer then return end
    local p=self.library
    p.target,p.page=self.store.active,0
    self:Panel(p)
    p.search:SetText("")
    self:RefreshReplies()
    p.search:SetFocus()
end

function UI:RefreshReplies()
    local p=self.library
    if not p:IsVisible() then return end
    local db=data(self)
    local query,list=p.search:GetText():lower(),{}
    for j,i in ipairs(db.replyOrder) do
        local info,text=db.replyInfo[i] or {},body(db,i)
        local code=presetCode(db,i)
        local label=table.concat({info.name or code and "/"..code or "",info.category or "",text}," ")
        if text~="" and label:lower():find(query,1,true) then list[#list+1]=j end
    end
    local last=math.max(0,math.ceil(#list/#p.rows)-1)
    p.page=math.max(0,math.min(last,p.page))
    p.prev:SetShown(p.page>0)
    p.next:SetShown(p.page<last)
    p.summary:SetText(#list==0 and ns.L("No matches") or ns.L("Page %d of %d"):format(p.page+1,last+1))
    p.hint:SetText(ns.L("Drag to reorder • Use /1 or /name and Tab in a draft"))
    for j,row in ipairs(p.rows) do
        local index=list[p.page*#p.rows+j]
        local i=index and db.replyOrder[index]
        row.index,row.slot=index,i
        row:SetShown(i~=nil)
        row.edit:SetShown(i~=nil)
        local info=db.replyInfo[i] or {}
        local title=info.name or ns.L("Reply").." "..(index or "")
        local code=presetCode(db,i)
        if code then title=title.."  •  /"..code end
        if info.category then title=title.."  •  "..info.category end
        if p.target and p.target.preferredReply==i then title="★  "..title end
        row.caption:SetText(i and title or "")
        row.detail:SetText(i and body(db,i) or "")
    end
end

function UI:BuildReplies()
    local p=self:Frame(self.frame,0,44,520,354)
    self.library=p
    p:Hide()
    p.rows={}
    p.search=self:Edit(p,16,5,345,34,"Search replies, names and categories",80)
    p.search.changed=function() p.page=0 self:RefreshReplies() end
    p.new=self:Button(p,370,5,134,34,"New reply",function() create(self) end)
    p.hint=self:Text(p,16,42,488,22,"",12,"soft","CENTER")
    self:Text(p,8,65,504,20,"{name} {player} {level} {class} {zone} {subzone} {coords} {target} {group} {time}",11,"ink","CENTER")
    for j=1,4 do
        local y=90+(j-1)*52
        local row=self:Button(p,16,y,393,47,"",function(b)
            local t=p.target
            if not t or t~=self.store.active or self.store.threads[t.key]~=t or not b.slot then return end
            local i=b.slot
            self:ShowThread(t,true,nil,nil,"peek")
            self:InsertReply(t,i)
        end,"Insert into the current draft")
        row.caption:ClearAllPoints()
        row.caption:SetPoint("TOPLEFT",row,"TOPLEFT",10,-2)
        row.caption:SetSize(373,20)
        row.caption:SetJustifyH("LEFT")
        row.detail=self:Text(row,10,23,373,20,"",12,"soft")
        row.edit=self:Button(p,416,y,88,47,"Edit",function(button)
            local id,t=row.slot,p.target
            if not id then return end
            MenuUtil.CreateContextMenu(button,function(_,menu)
                menu:CreateButton(ns.L("Text"),function() edit(self,id) end)
                menu:CreateButton(ns.L("Name"),function() edit(self,id,"name") end)
                menu:CreateButton(ns.L("Category"),function() edit(self,id,"category") end)
                if t and not self.opts.streamer then
                    local preferred=t.preferredReply==id
                    menu:CreateButton(ns.L(preferred and "Remove preference" or "Prefer for this contact"),function()
                        if self.store.threads[t.key]~=t or self.opts.streamer then return end
                        t.preferredReply=not preferred and id or nil
                        self:RefreshReplies()
                    end)
                end
            end)
        end)
        row:RegisterForDrag("LeftButton")
        row:SetScript("OnDragStart",function() p.drag=row.index end)
        row:SetScript("OnDragStop",function()
            local from=p.drag
            p.drag=nil
            if not from then return end
            for _,target in ipairs(p.rows) do
                if target.index and target:IsVisible() and target:IsMouseOver() then
                    local order=data(self).replyOrder
                    table.insert(order,target.index,table.remove(order,from))
                    self:RefreshReplies()
                    return
                end
            end
        end)
        p.rows[j]=row
    end
    local function turn(d) p.page=p.page+d self:RefreshReplies() end
    p.prev=self:Button(p,16,305,35,31,"",function() turn(-1) end,"Previous","Left")
    p.next=self:Button(p,469,305,35,31,"",function() turn(1) end,"Next","Right")
    p.summary=self:Text(p,60,305,400,31,"",12,"soft","CENTER")
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel",function(_,delta) turn(-delta) end)
    p:SetScript("OnHide",function()
        p.drag,p.target=nil,nil
        p.search:SetText("")
        for _,row in ipairs(p.rows) do
            row.caption:SetText("")
            row.detail:SetText("")
        end
    end)
    self.input:SetScript("OnTabPressed",function(box)
        local code=box:GetText():match("^/(.+)$")
        if code and box:HasFocus() then self:QuickShortcut(code,true) end
    end)
end
