local c = dofile("tests/client.lua")
iTellDB = {folders={Raid={quiet=true,color="00ff00",text="discard"},
    ["|cbad"]={quiet=true}, Trade={quiet=1,color="red"}}}
local ns = c.load()
c.event("ADDON_LOADED", "iTell")
local ui, s = ns.ui, ns.store
local a = s:Add(ns.Character("Mira Vale"),"hello",false)
a.group = "Raid"
assert(ui.FolderMuted and ui:FolderMuted(a), "restore folder quiet settings for existing contact groups")
assert(not iTellDB.folders["|cbad"] and not iTellDB.folders.Raid.text)
assert(not iTellDB.folders.Trade.color and not iTellDB.folders.Trade.quiet)

local function items()
    local menu = {}
    function menu:CreateButton(label, action)
        local value = action or items()
        self[label] = value
        return value
    end
    function menu:CreateTitle() end
    function menu:CreateDivider() end
    return menu
end
local menu
MenuUtil = {CreateContextMenu=function(owner, build)
    menu = items()
    build(owner, menu)
end}
local b = s:Add(ns.Character("Finn Hollow"),"ready",true, {at=time()-120})
local other = s:Add(ns.Character("Sage River"), "later", false)
ui:ShowThread(b, true)
ui.input:SetText("unfinished")
local side, first, second = ui.side, ui.side.rows[1], ui.side.rows[2]
assert(second.thread == b and second.draft and second.draft:IsVisible(), "a message preview must not hide the draft pencil")
assert(second.detail:GetText()=="You: ready" and second.meta:GetText()=="2m")
ui:SetOption(ns.fields.sidebarRelative,false)
assert(second.meta:GetText():find(":"), "respect absolute time preference")
ui:SetOption(ns.fields.clock,"off")
assert(second.meta:GetText()=="" and first.badge.caption:GetText()=="1")
ui:SetOption(ns.fields.clock,"24h")
s:Favorite(a,true)
s:Pin(a,true)
ui:UpdateTabs()
assert(first.thread==a and first.muted:IsVisible() and first.star:IsVisible() and first.tile)
assert(first.hint:find("hello") and not first.detail:IsVisible())
s:Pin(b,true)
ui:UpdateTabs()
assert(first.thread==b and second.thread==a and first.pin:IsVisible())
c.fire(first,"OnDragStart")
c.hover = second
c.fire(first,"OnDragStop")
c.hover = nil
assert(s.tabs[1]==a and s.tabs[2]==b and first.thread==a and second.thread==b)
c.click(side.headings[1])
assert(first.thread==other and not second:IsVisible() and side.headings[1]:IsVisible())
c.click(side.headings[1])
assert(first.thread==a)
c.click(side.filter)
menu["Drafts"]()
assert(first.thread==b and not second:IsVisible())
c.click(side.filter)
menu["Unread"]()
assert(first.thread==a and second.thread==other)
c.click(side.filter)
menu["Favorites"]()
assert(first.thread==a and not second:IsVisible())
c.click(side.filter)
menu["All"]()
side.search:SetText("Mira")
assert(side.clear:IsVisible() and first.thread==a)
c.click(side.clear)
assert(side.search:GetText()=="" and not side.clear:IsVisible())
side.search:SetText("Sage")
c.fire(side.search,"OnEscapePressed")
assert(side.search:GetText()=="" and first.thread==a)
side.search:SetFocus()
c.fire(side.search,"OnArrowPressed","DOWN")
c.fire(side.search,"OnArrowPressed","DOWN")
c.fire(side.search,"OnEnterPressed")
assert(s.active==b and ui.input:GetText()=="unfinished" and ui.input:HasFocus() and a.unread==1)
ui.frame:SetSize(700,398)
local normal = side.limit
ui:SetOption(ns.fields.sidebarCompact,true)
assert(side.limit>normal and not side.rows[3].detail:IsVisible() and side.rows[3]:GetHeight()<40)
assert(first.badge.caption:GetText()=="1" and second.draft:IsVisible())
ui:SetOption(ns.fields.sidebarCompact,false)
assert(side.rows[3].detail:IsVisible())
c.fire(first,"OnEnter")
assert(first.close:IsVisible())
c.click(first.close)
assert(not a.tab and b.tab and s.active==b and s:HasDraft(b))
s:Open(a)
ui:UpdateTabs()
print("sidebar: draft, pin and mute icons, times, filters, navigation, compact rows, hover close and drag passed")

local function move(t)
    local root = items()
    ui:FolderMenu(root,t)
    return root["Move to folder"]
end
local function save(text)
    assert(ui.editor:IsVisible())
    ui.editor.box:SetText(text)
    c.click(ui.editor.save)
end
move(b)["New folder"]()
save("Guild")
assert(b.group=="Guild" and iTellDB.folders.Guild)
c.event("CHAT_MSG_WHISPER","later again","Sage River")
move(other)["Guild"]()
assert(other.group=="Guild" and other.unread==2)
c.click(side.folder)
local guild = assert(menu["Guild (2)"],"show unread count on folders")
guild["Filter sidebar"]()
assert(side.filterLabel:GetText()=="Guild" and first.thread==b and second.thread==other)
guild["Rename folder"]()
save("Friends")
assert(side.filterLabel:GetText()=="Friends" and b.group=="Friends" and other.group=="Friends")
c.click(side.folder)
menu["Friends (2)"]["Mute folder"]()
assert(ui:FolderMuted(other) and not s:IsMuted(other))
c.click(side.folder)
menu["All folders"]()
assert(first.thread==a)
c.fire(first,"OnDragStart")
local target
for _,button in ipairs(side.drop.rows) do
    if button.name=="Friends" and button:IsVisible() then target=button end
end
c.hover = assert(target)
c.fire(first,"OnDragStop")
c.hover = nil
assert(a.group=="Friends" and not side.drop:IsVisible())
c.click(side.folder)
local friends=menu["Friends (2)"]
friends["Filter sidebar"]()
local stale=move(a)["Trade"]
ui:SetOption(ns.fields.streamer,true)
assert(not side.folder:IsVisible() and not side.filterLabel:GetText():find("Friends"))
stale()
assert(a.group=="Friends" and not move(a))
ui:SetOption(ns.fields.streamer,false)
assert(side.folder:IsVisible() and not side.filterLabel:IsVisible())
friends["Delete folder"]["Keep conversations and remove folder"]()
assert(not a.group and not b.group and not other.group and not iTellDB.folders.Friends)
assert(other.unread==2 and s:HasDraft(b) and #other.lines==2)
print("sidebar: folder assignment, drag targets, rename, quiet, filtering, privacy and removal passed")

-- The narrowest compact row can have four flags and typing dots together.
s:Favorite(b,true)
s:MuteFor(b,0)
ns.IsTyping=function(t) return t==b end
ui:SetOption(ns.fields.timeSize,14)
ui:SetOption(ns.fields.clock,"12h")
ui:SetOption(ns.fields.sidebarCompact,true)
ui.frame:SetSize(700,398)
c.click(side.filters[3])
assert(first.thread==b and not first.tile and not first.avatar:IsVisible())
local function left(o) return select(4,o:GetPoint()) end
local function right(o) return left(o)+o:GetWidth() end
assert(first.typing:IsVisible() and first.draft:IsVisible())
local last = right(first.caption)
for _, flag in ipairs({first.star,first.pin,first.muted,first.draft,first.typing,first.meta}) do
    if flag:IsVisible() then
        assert(last<=left(flag) and right(flag)<=first:GetWidth(), "compact flags must leave room for the name")
        last=right(flag)
    end
end
c.click(side.filters[1])
ui:SetOption(ns.fields.streamer,true)
ui.frame:SetSize(700,398)
ui:SetOption(ns.fields.streamer,false)
assert(right(side.search)<=left(side.folder),"show both buttons again after a masked resize")
print("sidebar: compact typing and streamer reflow passed")

-- Preserve the clicked recipient if a new whisper reshuffles Recent between
-- mouse down and mouse up. The other conversation must never be closed.
s:Pin(a,false)
s:Pin(b,false)
s:Favorite(a,false)
s:Favorite(b,false)
s:Add(a,"now",false)
ui:UpdateTabs()
assert(first.thread==a)
c.fire(first,"OnMouseDown","MiddleButton")
c.event("CHAT_MSG_WHISPER","another","Sage River")
assert(first.thread==other)
c.click(first,"MiddleButton")
assert(other.tab and a.tab,"ignore stale row clicks")
c.fire(first,"OnMouseDown","MiddleButton")
c.click(first,"MiddleButton")
assert(not other.tab)
print("sidebar: rebinding while clicking cannot close another player")

-- Exercise the public menu, not only the helper, and reload from the saved
-- folder data with contact settings and no saved message history.
c.click(first,"RightButton")
menu["Move to folder"]["Trade"]()
assert(a.group=="Trade")
SlashCmdList.ITELL("folders")
menu["Trade (1)"]["Folder color"]()
save("#8fdc00")
assert(iTellDB.folders.Trade.color=="8fdc00")
SlashCmdList.ITELL("folders")
menu["|cff8fdc00Trade|r (1)"]["Mute folder"]()
local n = ns.stats.alerts
c.event("CHAT_MSG_WHISPER","still unread","Mira Vale")
assert(a.unread==2 and ns.stats.alerts==n,"silence folder while counting new messages")
s:Set("retention",0)
c.event("PLAYER_LOGOUT")
local saved = dofile("tests/client.lua")
local after = saved.load()
saved.event("ADDON_LOADED","iTell")
local restored=after.store.threads["wow:mira vale"]
assert(restored.group=="Trade" and #restored.lines==0 and after.ui:FolderMuted(restored))
assert(after.ui:FolderLabel("Trade")=="|cff8fdc00Trade|r")
print("sidebar: folder color, quiet alerts, and membership after reload passed")
