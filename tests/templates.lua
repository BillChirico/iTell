local c=dofile("tests/client.lua")
local menu
local function submenu()
    local items={}
    function items:CreateButton(title, callback)
        local sub=submenu()
        self[title]=callback or sub
        return sub
    end
    function items:CreateTitle() end
    function items:CreateDivider() end
    function items:CreateCheckbox() end
    return items
end
MenuUtil={CreateContextMenu=function(_,build) menu=submenu() build(nil,menu) end}
local sent=0
C_ChatInfo={SendChatMessage=function() sent=sent+1 end}
function UnitName(unit) return unit=="player" and "Rook" or "Fox" end
function GetRealZoneText() return "Westfall" end
function GetSubZoneText() return "Sentinel Hill" end
function UnitClass() return "Mage","MAGE" end
function UnitLevel() return 41 end
function GetNumGroupMembers() return 4 end
C_Map={GetBestMapForUnit=function() return 17 end,
    GetPlayerMapPosition=function() return {GetXY=function() return .313,.816 end} end}
local map=C_Map
local text="Hi {name}! {player}, {level} {class}, {zone}, {subzone} {coords}, {target}, {group} at {time}"
iTellDB={replies={text,"Trade at {zone}"}}
local ns=c.load()
c.event("ADDON_LOADED","iTell")
local cmd,ui,s=SlashCmdList.ITELL,ns.ui,ns.store
cmd("Mira Vale")
local t=s.active
c.click(ui.quick)
local insert=menu[text]
insert()
assert(ui.input:GetText()=="Hi Mira Vale! Rook, 41 Mage, Westfall, Sentinel Hill 31.3, 81.6, Fox, 4/5 at "..date("%H:%M"),
    "expand template fields only at insertion")
assert(sent==0 and ui.input:HasFocus())
cmd("Fen Gray")
insert()
assert(ui.input:GetText()=="")
ui:ShowThread(t)
ui.input:SetText("Ready ")
cmd("replies")
local p=ui.library
assert(p:IsVisible() and p.target==t)
p.search:SetText("Trade")
assert(p.rows[1].slot==2 and not p.rows[2]:IsShown())
c.click(p.rows[1].edit)
menu["Name"]()
ui.editor.box:SetText("Meet")
c.click(ui.editor.save)
c.click(p.rows[1].edit)
menu["Category"]()
ui.editor.box:SetText("Dungeon")
c.click(ui.editor.save)
p.search:SetText("Dungeon")
assert(p.rows[1].slot==2)
c.click(p.rows[1].edit)
menu["Prefer for this contact"]()
c.click(p.rows[1])
assert(ui.input:GetText()=="Ready Trade at Westfall" and sent==0)
c.click(ui.quick)
assert(menu["Preferred"] and menu["Recent replies"])
ui.input:SetText("/Meet")
t.draftPrivate=true
c.fire(ui.input,"OnTabPressed")
assert(t.draftPrivate,"expanding a private shortcut must preserve its privacy")
assert(ui.input:GetText()=="Trade at Westfall" and sent==0)
cmd("replies")
c.hover=p.rows[2]
c.fire(p.rows[1],"OnDragStart")
c.fire(p.rows[1],"OnDragStop")
assert(p.rows[1].slot==2 and p.rows[2].slot==1)
c.hover=nil
c.click(p.rows[2])
C_Map=nil
ui.input:SetText("safe")
cmd("quick 2")
assert(ui.input:GetText()=="safe" and ui.error:IsVisible(),"missing coordinates must preserve the draft")
c.event("CHAT_MSG_WHISPER_INFORM","Looking for healer",t.name)
ui:SaveReply(t,t.lines[#t.lines])
c.click(ui.editor.save)
assert(iTellDB.replies[9]=="Looking for healer")
s:SetPrivate(true)
ui:SaveReply(t,t.lines[#t.lines])
assert(not ui.editor:IsVisible())
s:SetPrivate(false)
cmd("replies")
ui:SetOption(ns.fields.streamer,true)
assert(not p:IsVisible())
assert(not ui:ExportSettings():find("Looking for healer",1,true))
s:Save()
local restored=ns.NewStore(iTellDB)
assert(restored.threads[t.key].preferredReply==2 and not next(restored.drafts))
print("templates: expansion, unavailable values, search, reorder, shortcuts, privacy and saved preferences passed")

-- The original slots keep their purpose. A reset exposes all eight defaults
-- without copying templates or expanded character information into the DB.
ui:SetOption(ns.fields.streamer,false)
ui:ShowThread(t,true)
c.click(ui.quick)
menu["Edit replies"]["Restore defaults"]["Confirm"]()
C_Map=map
local expected={
    {"omw","On my way, Mira Vale!"},
    {"sec","Give me a minute, Mira Vale."},
    {"busy","I'm busy in Westfall. I'll whisper you later."},
    {"invite","Level 41 Mage here. Can I get an invite?"},
    {"price","How much are you asking, Mira Vale?"},
    {"thanks","Thanks, Mira Vale!"},
    {"loc","I'm in Westfall at 31.3, 81.6."},
    {"group","We're at 4/5. Want to join?"},
}
for i,pair in ipairs(expected) do
    ui.input:SetText("")
    cmd("quick "..i)
    assert(ui.input:GetText()==pair[2],"unexpected built-in reply "..i)
    ui.input:SetText("/"..pair[1]:upper())
    c.fire(ui.input,"OnTabPressed")
    assert(ui.input:GetText()==pair[2] and sent==0,"shortcut failed for "..pair[1])
end
assert(not next(iTellDB.replies) and not next(iTellDB.replyInfo))
ui.input:SetText("Meet here! ")
c.click(ui.quick)
local location=assert(menu["/loc  •  I'm in {zone} at {coords}."])
function GetRealZoneText() return "Duskwood" end
location()
assert(ui.input:GetText()=="Meet here! I'm in Duskwood at 31.3, 81.6.")
cmd("replies")
p.search:SetText("/loc")
assert(p.rows[1].slot==7 and p.rows[1].detail:GetText():find("{coords}",1,true))
ui:ShowThread(t,true)
C_Map=nil
ui.input:SetText("/loc")
c.fire(ui.input,"OnTabPressed")
assert(ui.input:GetText()=="/loc" and ui.error:IsVisible())

-- Upgrading a character must respect edits, clear markers, custom names
-- and the player's order, even in the two newly occupied slots.
iTellDB={replies={[1]="My route",[2]="",[7]="Already here.",[8]=""},
    replyInfo={[3]={name="Away"},[7]={name="Invite",category="Travel"}},
    replyOrder={4,6,8,1,2,3,7,5}}
local upgraded=dofile("tests/client.lua")
local added=upgraded.load()
upgraded.event("ADDON_LOADED","iTell")
local run,window=SlashCmdList.ITELL,added.ui
run("Finn Ash")
for _,code in ipairs({"omw","sec","busy","loc","group","3"}) do
    run("quick "..code)
    assert(window.input:GetText()=="","do not reuse a customized or cleared slot for "..code)
end
for code,result in pairs({invite="Already here.",["7"]="Already here.",["2"]="Thanks, Finn Ash!",
        thanks="Thanks, Finn Ash!",["4"]="My route",away="I'm busy in Duskwood. I'll whisper you later."}) do
    window.input:SetText("")
    run("quick "..code)
    assert(window.input:GetText()==result,code)
end
assert(iTellDB.replyInfo[7].category=="Travel" and iTellDB.replies[8]=="" and sent==0)
print("templates: built-in shortcuts, fresh expansion, reset and customized upgrades passed")
