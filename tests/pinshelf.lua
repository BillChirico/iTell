local c = dofile("tests/client.lua")
local ns = c.load()
c.event("ADDON_LOADED","iTell")
local ui, store = ns.ui, ns.store
local side = ui.side
local function left(widget) return select(4,widget:GetPoint()) end
local function top(widget) return -select(5,widget:GetPoint()) end
local function checkRows()
    local prev
    for _, row in ipairs(side.rows) do
        if row:IsShown() then
            assert(left(row)>=0 and left(row)+row:GetWidth()<=side:GetWidth())
            assert(top(row)>=0 and top(row)+row:GetHeight()<=top(side.up))
            if prev then
                assert(top(row)>=top(prev)+prev:GetHeight() or left(row)>=left(prev)+prev:GetWidth())
            end
            prev=row
        else
            assert(not row.thread and not row.hint)
        end
    end
end
local chats = {}
for i=1,15 do
    local t=store:Add(ns.Character("Scout "..string.char(64+i)), "Meet at the gate "..i, false)
    chats[i]=t
    if i<=4 then store:Pin(t,true) end
    if i==4 or i==5 then store:Favorite(t,true) end
end
ui:ShowThread(chats[4],true)
ui.input:SetText("Unsent")
local a,b,d,row=unpack(side.rows,1,4)
assert(a.tile and a.thread==chats[4] and b.thread==chats[3] and d.thread==chats[2])
assert(top(a)==top(b) and top(b)==top(d) and top(row)>top(a))
assert(row.thread==chats[15] and not row.tile and row.detail:IsVisible())
assert(side.headings[1].count:GetText()=="5","a pinned favorite appears only once")
assert(side.shelfNext:IsVisible() and not side.shelfBack:IsEnabled())
c.click(side.shelfNext)
assert(a.thread==chats[1] and b.thread==chats[5] and b.star:IsVisible())
assert(d.thread==chats[15] and b.badge:IsVisible())
c.click(side.down)
assert(a.thread==chats[1] and d.thread~=chats[15],"the shelf stays put when paging conversations")
c.click(side.shelfBack)
assert(a.thread==chats[4] and ui.input:HasFocus() and ui.input:GetText()=="Unsent")
c.fire(a,"OnMouseDown","MiddleButton")
c.hover=a
c.fire(side,"OnMouseWheel",-1)
c.click(a,"MiddleButton")
assert(a.thread==chats[1] and chats[1].tab and chats[4].tab,"ignore a stale click after paging the shelf")
c.fire(a,"OnDragStart")
c.hover=side.shelfBack
c.update(.5)
assert(a.thread==chats[4],"drag across pages using the shelf arrow")
c.hover=d
c.fire(a,"OnDragStop")
c.hover=nil
assert(d.thread==chats[1] and store.tabs[3]==chats[1],"drop at the target pin's position")
store:Move(chats[1],4)
ui:UpdateTabs()
checkRows()
ui:ShowThread(chats[5],true)
assert(b.thread==chats[5] and not b.badge:IsVisible(),"reveal the active favorite on its own shelf page")
c.click(side.shelfBack)
side.search:SetFocus()
c.fire(side.search,"OnArrowPressed","UP")
assert(side.selected==chats[6])
c.fire(side.search,"OnArrowPressed","DOWN")
assert(side.selected==chats[4] and a.thread==chats[4])
side.search:SetText("Scout")
c.click(side.down)
local firstResult=a.thread
c.fire(side.search,"OnArrowPressed","DOWN")
assert(side.offset>0 and side.selected==firstResult,"start keyboard selection on the visible page")
side.search:SetText("Scout B")
assert(not a.tile and a.thread==chats[2] and a.detail:IsVisible())
c.click(side.clear)
c.click(side.headings[1])
assert(a.thread==chats[15])
c.click(side.filters[2])
assert(a.thread==chats[3] and not a.tile,"filters look inside collapsed sections")
c.click(side.filters[3])
assert(a.thread==chats[4] and not b.thread)
c.click(side.filters[1])
side.search:SetText("Scout A")
c.click(ui.sidebarToggle)
assert(side.rail and side:GetWidth()==64 and ui.chat:GetWidth()==676)
assert(not side.search:IsVisible() and not side.drag:IsVisible() and not side.folder:IsVisible())
assert(a.thread==chats[4] and b.thread==chats[3] and a.tile and not a.caption:IsVisible())
assert(not a.detail:IsVisible() and a.draft:IsVisible() and b.badge:IsVisible())
assert(b.hint:find("Meet at the gate 3") and not a.hint:find("Unsent"))
C_ChatInfo={InChatMessagingLockdown=function() return true end}
c.fire(b,"OnEnter")
assert(not b.hint:find("Meet at"),"check chat restrictions again before displaying a tile hint")
c.fire(b,"OnLeave")
C_ChatInfo=nil
ui:TogglePrivate()
assert(not b.hint:find("Meet at") and not a.hint:find("Unsent"))
ui:TogglePrivate()
c.click(side.railUnread)
assert(a.thread==chats[3] and b.thread==chats[2] and not d.thread.request)
c.click(a)
assert(store.active==chats[3] and a.thread==chats[2] and chats[2].unread==1)
c.click(side.railUnread)
checkRows()
ui:ShowThread(chats[6],true)
assert(side.rows[side.limit].thread==chats[6])
local closed=side.rows[1].thread
c.click(side.rows[1],"MiddleButton")
assert(not closed.tab and store.active==chats[6] and store:HasDraft(chats[4]))
c.click(side.railSearch)
assert(not side.rail and side.search:HasFocus() and side.search:GetText()=="Scout A")
assert(a.thread==chats[1] and not a.tile)
c.click(side.clear)
c.click(side.headings[1])
for _,w in ipairs({700,740,800,1040}) do
    ui:SetOption(ns.fields.sidebarWidth,280)
    ui.frame:SetSize(w,398)
    checkRows()
    ui.frame:SetSize(w,860)
    checkRows()
end
ui:SetOption(ns.fields.streamer,true)
c.click(ui.sidebarToggle)
for _,r in ipairs(side.rows) do
    if r.thread then assert(not r.hint:find("Scout") and not r.hint:find("gate")) end
end
ui.frame:SetSize(699,398)
assert(not side:IsVisible() and ui.tabs[1]:IsVisible())
ui.frame:SetSize(700,398)
assert(side:GetWidth()==64 and ui.chat:GetWidth()==636)
ui:SetOption(ns.fields.streamer,false)
c.event("PLAYER_LOGOUT")
local fresh=dofile("tests/client.lua")
local after=fresh.load()
fresh.event("ADDON_LOADED","iTell")
after.ui:Open()
assert(after.ui.opts.sidebarRail and after.ui.side:GetWidth()==64 and after.ui.opts.sidebarWidth==280)
print("pin shelf: sorting, independent pages, filtering, active reveal, slim rail, privacy, resize and reload passed")
