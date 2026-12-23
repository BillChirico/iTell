local c = dofile("tests/client.lua")
local click, fire, event = c.click,c.fire,c.event
local menu
local function submenu()
    local items = {tips={}}
    function items:CreateButton(title, callback)
        local sub = submenu()
        self[title] = callback or sub
        function sub:SetTooltip(build) items.tips[title] = build end
        return sub
    end
    function items:CreateCheckbox(title, checked, toggle)
        self[title] = {checked=checked, toggle=toggle}
    end
    function items:CreateTitle() end
    function items:CreateDivider() end
    return items
end
MenuUtil = {CreateContextMenu=function(owner, build)
    menu=submenu()
    build(owner,menu)
end}
local now = 1780000000
time = function(t) return t and os.time(t) or now end
local function login()
    local ns = c.load()
    event("ADDON_LOADED","iTell")
    return ns,ns.ui,ns.store
end
iTellDB = {options={insertLinks=false}}
local ns,ui,s = login()
local function option(key, value) ui:SetOption(ns.fields[key],value) end
local function left(button) return select(4,button:GetPoint()) end
local function right(i)
    click(ui.tabs[i],"RightButton")
    return menu
end
local slash = SlashCmdList.ITELL
slash("Mira Vale")
local toggle = ui.sidebarToggle
assert(toggle and toggle:IsVisible() and not ui.opts.sidebarRail and toggle.hint=="Collapse to slim rail")
assert(toggle:GetParent()==ui.toolbar and toggle.icon._path:match("Layout%.tga$"))
local width, height = ui.frame:GetWidth(), ui.frame:GetHeight()
ui.frame:SetSize(699,height)
assert(not toggle:IsVisible(), "hide the sidebar switch while the narrow window uses tabs")
ui.frame:SetSize(700,height)
assert(toggle:IsVisible() and left(ui.whatsNew)+ui.whatsNew:GetWidth()<left(toggle))
assert(left(toggle)+toggle:GetWidth()<left(ui.all))
ui.frame:SetSize(width,height)
fire(toggle,"OnDragStart")
assert(ui.frame.moving)
fire(toggle,"OnDragStop")
assert(not ui.frame.moving and not ui.opts.sidebarRail, "dragging the switch only moves the window")
ui.input:SetText("still writing")
click(toggle)
assert(ui.opts.sidebarRail and toggle.hint=="Expand sidebar" and ui.frame:GetWidth()==width)
assert(ui.input:HasFocus() and ui.input:GetText()=="still writing" and s.active.name=="Mira Vale")
click(toggle)
assert(not ui.opts.sidebarRail and ui.frame:GetWidth()==width)
ui.input:SetText("")
click(ui.all)
assert(not menu["Settings tools"].Changelog, "keep changelog actions inside the settings window")
menu["Show tabs"]()
assert(ui.tabs[1]:IsVisible() and not ui.side:IsVisible() and not toggle:IsVisible())
local mira=s.active
click(ui.quick)
menu["Edit replies"]["Reply 1"]()
ui.editor.box:SetText("Let's meet on the dock.")
click(ui.editor.save)
click(ui.quick)
menu["Let's meet on the dock."]()
assert(ui.input:GetText()=="Let's meet on the dock." and ui.input:HasFocus() and #mira.lines==0)

-- Adopt the new shortcut default once. The picker also works after opting out.
local shortcut = menu["Shift-click to insert links"]
assert(shortcut.checked() and ui.opts.insertLinks, "enable Shift-click for characters with the old saved default")
shortcut.toggle()
assert(not shortcut.checked() and not ui.opts.insertLinks)
local helm = "|cff0070dd|Hitem:42002:0:0:0:0:0:123:0:60|h[Wind Helm |A:Quality:16:16|a]|h|r"
local bow = "|cnIQ4:|Hitem:42003:2506:0:0:0:0:0:0:60|h[Moon Bow]|h|r"
local secret = "|Hitem:99|h[Hidden]|h"
function issecretvalue(value) return value==secret end
local equipped = {[1]=helm, [5]=secret, [8]="|Hcensoredmessage:1|h[hidden]|h", [18]=bow}
function GetInventoryItemLink(unit, slot)
    if unit=="player" then return equipped[slot] end
end
click(ui.quick)
local gear = assert(menu["Link equipped gear"], "offer equipped gear from the + menu")
assert(gear[helm], "keep links with icons inside the item name")
assert(gear[bow] and not gear[secret] and not gear[equipped[8]])
local tip = {}
function tip:SetHyperlink(link) self.link=link end
gear.tips[bow](tip)
assert(tip.link==bow)
ui.input:SetText("Use ?")
function ui.input:Insert(text)
    local draft = self:GetText()
    self:SetText(draft:sub(1,4)..text..draft:sub(5))
end
gear[bow]()
ui.input.Insert=nil
local draft = "Use "..bow.."?"
assert(ui.input:GetText()==draft and s.drafts[mira.key]==draft and ui.input:HasFocus())
assert(#mira.lines==0 and not ui:Delivery(mira))
ui.input:ClearFocus()
shortcut.toggle()
assert(shortcut.checked() and iTellDB.options.insertLinks and ui.input:GetText()==draft and ui.input:HasFocus())
local sends = {}
C_ChatInfo = {SendChatMessage=function(text, channel, _, target)
    sends[#sends+1] = {text, channel, target}
end}
fire(ui.input,"OnEnterPressed")
assert(#sends==1 and sends[1][1]==draft and sends[1][2]=="WHISPER" and sends[1][3]=="Mira Vale")
assert(#mira.lines==0 and ui.input:GetText()=="")
assert(ui.bytes:GetText()=="0 / 255")
event("CHAT_MSG_WHISPER_INFORM",draft,"Mira Vale")
assert(#mira.lines==1 and ui.drawn[1].body:GetText()==draft and ui:Delivery(mira)=="Echo received")
assert(ns.Quote(mira.lines[1].text)=="“Use [Moon Bow]?” ", "hide item quality color codes when quoting a link")
fire(ui.drawn[1],"OnMouseUp","RightButton")
local copyBow = assert(menu["Copy link"], "copy an outgoing gear link")
copyBow()
assert(ui.lineTools.copy:GetText()==bow, "keep named colors and enchant data")
click(ui.lineTools.close)
C_ChatInfo.InChatMessagingLockdown=function() return true end
copyBow()
assert(not ui.lineTools:IsVisible(), "recheck chat restrictions before copying")
gear[helm]()
click(ui.quick)
assert(not menu["Link equipped gear"] and ui.input:GetText()=="")
C_ChatInfo.InChatMessagingLockdown=nil
ui.input:SetText(string.rep("x",1020))
gear[helm]()
assert(ui.error:IsVisible() and ui.input:GetText()==string.rep("x",1020))
equipped[1],equipped[18]=nil,nil
click(ui.quick)
assert(not menu["Link equipped gear"], "skip empty, private and unavailable slots")
ui.input:SetText(string.rep("é",128))
assert(ui.bytes:GetText()=="256 / 255" and ui.bytes.iTellRole=="red")
ui.input:SetText("keep my draft")
event("CHAT_MSG_WHISPER","check","Fern Ash")
local fern=s.tabs[2]
assert(ui.tabs[1].draft:IsShown() and ui.tabs[2].badge:GetText()=="1")
right(2)["Add favorite"]()
right(2)["Whisper sound"]["Bell"]()
right(2)["Mute for"]["5 minutes"]()
assert(fern.favorite and fern.sound=="bell" and s:IsMuted(fern))
now=now+301
ui:CheckIdle()
assert(not s:IsMuted(fern) and not ui.tabs[2].muted:IsShown())
right(2)["Nickname"]()
ui.editor.box:SetText("Healer")
click(ui.editor.save)
assert(fern.alias=="Healer" and ui.tabs[2].caption:GetText()=="Healer")
right(2)["Pin"]()
assert(fern.pinned and fern.tab==1 and s.active==mira)
right(1)["History and privacy"]["Keep one day"]()
assert(fern.privacy=="day")
iTellBinding("reply")
assert(s.active==fern and ui.recipient:GetText():find("Fern Ash") and ui.input:HasFocus())
gear[helm]()
assert(ui.input:GetText()=="", "an old gear menu cannot write to another conversation")
iTellBinding("next")
assert(s.active==mira and ui.input:GetText()=="keep my draft")
iTellBinding("previous")
assert(s.active==fern)
iTellBinding("find")
assert(ui.lineTools.query:HasFocus())
iTellBinding("find")
assert(not ui.lineTools:IsShown())
slash("Rook")
local rook=s.active
fire(ui.tabs[3],"OnDragStart")
c.hover=ui.tabs[2]
fire(ui.tabs[3],"OnDragStop")
assert(rook.tab==2 and mira.tab==3 and fern.tab==1)
option("tabCount",2)
assert(not ui.tabs[3]:IsShown())
fire(ui.tabs[2],"OnMouseWheel",-1)
assert(ui.tabs[1].thread==mira and s.active==rook)
option("autoClose",5)
ui:CheckIdle()
assert(ui.page==1, "an idle check without removals must preserve the visible tab page")
click(ui.all)
menu["Close unpinned tabs"]()
assert(#s.tabs==1 and s.active==fern and s.drafts[mira.key])
iTellBinding("close")
assert(#s.tabs==0 and ui.compose:IsVisible())
slash("reopen")
assert(s.active==fern)
slash("Mira Vale")
slash("Oak")
slash("Rook")
event("CHAT_MSG_WHISPER","Unread","Lark")
option("autoClose",5)
now=now+310
ui:CheckIdle()
assert(not s.threads["wow:oak"].tab and fern.tab and mira.tab and rook.tab and s.threads["wow:lark"].tab)
iTellBinding("unread")
assert(s.active.name=="Lark" and s:Unread()==0)
slash("Mira Vale")
event("CHAT_MSG_WHISPER","An example","Mira Vale")
option("streamer",true)
assert(not ui.input:IsVisible() and not ui.bubbles[1]:IsVisible() and ui.reveal:IsVisible())
assert(not ui.recipient:GetText():find("Mira"))
event("CHAT_MSG_WHISPER","Still hidden","Mira Vale")
assert(mira.unread==1)
click(ui.reveal)
assert(ui.input:GetText()=="keep my draft" and ui.bubbles[1]:IsVisible() and mira.unread==0)
click(ui.minimize)
slash("")
assert(ui.reveal:IsVisible() and not ui.bubbles[1]:IsVisible())
option("streamer",false)
assert(ui.input:GetText()=="keep my draft")
right(mira.tab)["History and privacy"]["Clear messages"]["Confirm clear"]()
assert(mira.tab and #mira.lines==0 and s.drafts[mira.key])
click(ui.all)
menu["Start private session"]()
assert(s.private and ui.delivery:GetText():find("Private"))
event("CHAT_MSG_WHISPER","temporary","Mira Vale")
slash("private")
assert(not s.private)
event("CHAT_MSG_WHISPER","One more","Fern Ash")
click(ui.alertButton)
assert(ui.notices[1]:IsVisible())
assert(ui.all.icon and ui.all.icon._path:match("Tabs%.tga$") and not ui.all.fill and ui.all.caption:GetText()=="",
    "the tabs menu should use a standalone icon")
assert(ui.all.hint:find("Tabs") and ui.back:IsVisible() and ui.unread:IsVisible())
local toolbar = ui.title:GetParent()
for _,width in ipairs({520,1040}) do
    ui.frame:SetSize(width,398)
    assert(left(toolbar)==0 and toolbar:GetWidth()==width and toolbar:GetHeight()==44,
        "drag area should cover the whole toolbar and stop above the tabs")
    assert(left(ui.unread)+ui.unread:GetWidth() < left(ui.back))
    assert(left(ui.back)+ui.back:GetWidth() < left(ui.all), "Back must leave the tabs icon clickable")
    assert(left(ui.alertButton)-left(ui.all) == left(ui.newButton)-left(ui.alertButton),
        "the tabs icon should stay aligned with the header icons when resizing")
end
for i,handle in ipairs({toolbar,ui.unread,ui.back,ui.whatsNew,ui.all,ui.alertButton,
                        ui.newButton,ui.historyButton,ui.optionsButton,ui.minimize}) do
    assert(handle:IsVisible() and handle._drags and handle._drags[1]=="LeftButton",
        "the toolbar and each visible button should accept left-button drags")
    fire(handle,"OnDragStart")
    assert(ui.frame.moving, "drag the main window from any toolbar control")
    ui.frame:ClearAllPoints()
    ui.frame:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",100+i,200)
    fire(handle,"OnDragStop")
    assert(not ui.frame.moving and ui.notifications:IsVisible() and s:Unread()==1)
    assert(s.db.window.point=="BOTTOMLEFT" and s.db.window.x==100+i and s.db.window.y==200,
        "save the new window position after every drag")
end
option("lock",true)
local saved = s.db.window
fire(ui.minimize,"OnDragStart")
assert(not ui.frame.moving)
fire(ui.minimize,"OnDragStop")
assert(s.db.window==saved, "a locked drag must leave the saved position alone")
option("lock",false)
click(ui.all)
menu["Mark all as read"]()
assert(not ui.notices[1]:IsVisible() and s:Unread()==0)
local original,debugText = print
print=function(text) debugText=text end
slash("debug")
print=original
assert(debugText:find("messages") and not debugText:find("Mira") and not debugText:find("temporary"))
local xml=assert(io.open("Bindings.xml"))
local n=0
for line in xml:lines() do
    local name,action=line:match('name="(ITELL_%u+)" category="iTell">iTellBinding%("(%l+)"%)')
    if name then
        assert(_G["BINDING_NAME_"..name] and name=="ITELL_"..action:upper())
        n=n+1
    end
end
xml:close()
assert(n==10)
option("insertLinks",false)
event("PLAYER_LOGOUT")
assert(iTellDB.replies[1]=="Let's meet on the dock." and not iTellDB.drafts)
local restored = ns.NewStore(iTellDB)
assert(#restored:Find("temporary")==0)
assert(restored.options.insertLinks==false, "keep a later opt-out on reload")
for _, db in ipairs({{}, {options={insertLinks=true}}}) do
    local store = ns.NewStore(db)
    assert(store.options.insertLinks)
    store:Set("insertLinks",false)
    store:Save()
    assert(ns.NewStore(db).options.insertLinks==false, "respect opt-outs even if the shortcut started on")
end
print("controls: quick replies, menus, pins, drag, idle tabs, privacy and ten bindings passed")
