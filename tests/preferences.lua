local function login()
    local c = dofile("tests/client.lua")
    local ns = c.load()
    c.event("ADDON_LOADED","iTell")
    return c,ns,ns.ui
end

local menu
local function submenu()
    local items = {}
    function items:CreateButton(label, action)
        local child = submenu()
        self[label] = action or child
        return child
    end
    function items:CreateDivider() end
    return items
end
MenuUtil = {CreateContextMenu=function(_, build)
    menu = submenu()
    build(nil,menu)
end}

local picker
ColorPickerFrame = {
    SetupColorPickerAndShow=function(_, data) picker = data end,
    GetColorRGB=function() return 0, 0.5, 1 end,
}

iTellDB = {options={portraits=true}}
local c, ns, ui = login()
local p, click = ui.settings, c.click
local function set(key,value) ui:SetOption(ns.fields[key],value) end
assert(ui.opts.avatarMode == "portrait" and ui.opts.portraits == nil)
ui:Start("Fictional Contact")
ui.input:SetText("draftmarker")
local t = ui.store.active
t.alias, t.note = "aliasmarker","notesmarker"
iTellDB.replies = {"replymarker"}
c.event("CHAT_MSG_WHISPER","whispermarker",t.name)
ui:ShowOptions()

-- Search, audition, changed-only view and reset use the same live fields.
p.lookup:SetText("sound")
local sound = p.controls[1]
assert(sound.field == ns.fields.sound and sound.browse:IsVisible())
click(sound.browse)
local b = p.browser
b.query:SetText("bell")
local previous, count = ui.opts.sound,#c.sounds
click(b.rows[1])
assert(#c.sounds==count+1 and ui.opts.sound==previous and c.sounds[#c.sounds]==12889)
click(b.close)
c.choose(sound,"Bell")
click(p.changed)
assert(sound.field == ns.fields.sound and sound.reset:IsVisible())
click(sound.reset)
assert(ui.opts.sound==previous and not sound.frame:IsVisible())
click(p.tools)
assert(menu["Live preview"] and not menu["Reset topic • General"])
menu["Live preview"]()
assert(b.scene:IsVisible(), "the full preview stays available from filtered results")
click(b.close)
assert(p.changedOnly and p.lookup:GetText()=="sound")
c.fire(p.lookup,"OnEscapePressed")
assert(not p.changedOnly and p.topics[1]:IsVisible())
ui:SettingsTopic(p,4,3)
assert(p.controls[2].field==ns.fields.quietStart)
assert(click(p.controls[2].dropdown).scrollHeight and #click(p.controls[2].dropdown)==24)
click(p.topics[4])
click(p.testToast)
assert(ui.toast:IsVisible() and ui.toast.kind=="test")
ui:SettingsTopic(p,1,1)
click(p.controls[1].browse)
assert(b.cards[1].key=="iMessage Blue")
click(b.cards[2])
assert(ui.opts.theme=="Lagoon")
click(b.next)
assert(b.cards[1].key=="Midnight")
click(b.close)
click(p.tools)
menu["Undo appearance change"]()
assert(ui.opts.theme=="iMessage Blue" and not ui.previousAppearance)
click(p.tools)
assert(menu.Changelog, "open release notes from settings tools")
menu.Changelog()
assert(ui.changelog:IsVisible() and p:IsVisible())
click(ui.changelog.done)
assert(p:IsVisible() and not ui.changelog:IsShown())

-- Keep external font roles available even if their provider loads late.
local path="Interface/AddOns/Paper/Ribbon.otf"
local lib={HashTable=function() return {Ribbon=path} end}
LibStub=function() return lib end
click(p.topics[3])
assert(p.controls[2].field==ns.fields.messageFont)
click(p.controls[2].browse)
b.query:SetText("ribb")
assert(b.rows[1].sample:GetFont()==path and not b.rows[2]:IsVisible())
click(b.rows[1])
assert(ui.input:GetFont()==path and ui.title:GetFont()~=path)
click(b.close)
set("tabFont","liberation")
set("timeFont","semibold")
set("contactFont","game")
set("contactSize",15)
set("tabSize",16)
set("timeSize",13)
assert(ui.tabs[1].caption:GetFont():find("LiberationSans") and select(2,ui.tabs[1].caption:GetFont())==16)
assert(ui.recipient:GetFont()==STANDARD_TEXT_FONT and select(2,ui.recipient:GetFont())==15)
assert(ui.bubbles[1].stamp:GetFont():find("SemiBold") and select(2,ui.bubbles[1].stamp:GetFont())==13)
click(p.topics[4])
click(p.custom.pick)
picker.swatchFunc()
assert(p.custom.hex:GetText()=="0080FF" and ui.opts.theme=="iMessage Blue")
click(p.custom.apply)
assert(ui.opts.theme=="Custom" and ui:Hex("accent")=="0080FF")
click(p.custom.pick)
picker.swatchFunc()
picker.cancelFunc()
assert(ui:Hex("accent")=="0080FF")
set("backdrop","grid")
assert(ui.frame.iTellPattern[2]:IsShown())
set("highContrast",true)
assert(not ui.frame.iTellPattern[2]:IsShown() and ui:Hex("base")=="000000")
set("highContrast",false)
set("bubbleStyle","outline")
click(p.preview)
assert(b.scene:IsVisible() and b.selector.field==ns.fields.incomingFill)
-- The large settings preview uses fictional chats in all three layouts.
local scene, side = b.scene, b.scene.sidebar
local function x(w) return select(4,w:GetPoint()) end
local function y(w) return -select(5,w:GetPoint()) end
local a, second, third, row = unpack(side.entries)
assert(side:IsVisible() and side.pins:IsVisible() and not scene.tabs[1]:IsVisible())
assert(a.name:GetText()=="Mira" and row.detail:IsVisible() and side.badge:IsVisible())
for _, width in ipairs({180,280,220}) do
    set("sidebarWidth",width)
    assert(x(a)+a:GetWidth()<=x(second) and x(second)+second:GetWidth()<=x(third))
    assert(x(third)+third:GetWidth()<=side:GetWidth() and y(a)==y(third))
    assert(y(row)>y(a)+a:GetHeight() and row:GetWidth()==side:GetWidth())
    assert(x(scene.contact)>=x(side)+side:GetWidth())
    assert(x(scene.time)+scene.time:GetWidth()<=scene:GetWidth())
end
local full = side:GetWidth()
set("sidebarCompact",true)
assert(not row.detail:IsVisible() and a.name:IsVisible())
set("sidebarCompact",false)
set("previews",false)
assert(not row.detail:IsVisible())
set("previews",true)
set("streamer",true)
assert(a.initial:GetText()=="1" and not row.detail:IsVisible())
set("streamer",false)
set("sidebarRail",true)
assert(side:GetWidth()<full and not side.pins:IsVisible() and side.badge:IsVisible())
assert(not a.name:IsVisible() and not row.detail:IsVisible() and row.avatar:IsVisible())
assert(x(a)==x(second) and y(a)+a:GetHeight()<=y(second) and y(third)<y(row))
set("layout","tabs")
assert(not side:IsVisible() and scene.tabs[1]:IsVisible() and scene.badge:IsVisible())
set("layout","sidebar")
assert(side:GetWidth()<full and not scene.badge:IsVisible())
set("sidebarRail",false)
assert(side:GetWidth()==full and row.detail:IsVisible() and a.initial:GetText()=="M")
assert(ui.store.active==t and ui.input:GetText()=="draftmarker")
CLASS_ICON_TCOORDS = {MAGE={0, .25, .25, .5}}
set("avatarMode","class")
assert(b.scene.class:IsShown() and b.scene.class._path=="Interface\\TargetingFrame\\UI-Classes-Circles")
assert(not b.scene.initials:IsShown())
c.choose(b.selector,"Teal")
assert(ui:Hex("incomingFill")=="008580" and b.scene.left.fill.inner)
local seen={}
for i=1,#b.fields do
    seen[b.selector.field[1]]=true
    click(b.next)
end
for key, field in pairs(ns.fields) do
    if ns.groups[field.page].visual then assert(seen[key],key) end
end
click(b.close)
click(p.tools)
menu["Reset topic • Colors"]["Confirm"]()
assert(ui.opts.incomingFill=="Theme" and iTellDB.custom==nil)
ui:UndoAppearance()
assert(ui.opts.incomingFill=="Teal" and iTellDB.custom.accent=="0080FF")

-- Validate the complete copy before applying. Data entered by a player is
-- excluded, as are stream masking, retention and previews on the destination.
set("retention",0)
click(p.tools)
menu["Export settings"]()
local code = b.box:GetText()
for _, word in ipairs({"marker","Fictional","retention","previews","streamer"}) do
    assert(not code:find(word,1,true))
end
assert(code:find("color.accent=0080FF",1,true))
click(b.submit)
click(p.tools)
menu.Profiles["Save new profile"]()
b.box:SetText("Guild nights")
click(b.submit)
assert(iTellDB.settingsProfiles["Guild nights"]==code and not ui:SaveProfile("Guild nights"))
assert(ui:ApplyPreset("Minimal") and ui.opts.layout=="tabs" and ui.opts.compact and not ui.opts.motion and ui.opts.launcher=="off")
assert(ui:ApplyPreset("Default") and ui.opts.layout=="sidebar" and ui.sidebarVisible)
assert(ui:ApplyPreset("Social") and ui.opts.layout=="sidebar" and ui.opts.previews)
assert(ui:ApplyPreset("Raiding") and ui.opts.combatAlerts=="summary")
assert(ui:ApplyPreset("Streaming") and ui.opts.streamer and not ui.opts.previews)
assert(ui:ApplyPreset("Default") and ui.opts.theme=="iMessage Blue" and ui.opts.retention==0)
assert(not ui:ImportSettings(code:gsub(";end",";retention=90;end")) and ui.opts.retention==0)
assert(not ui:ImportSettings(code:gsub(";end",";theme=Custom;end")))
assert(not ui:ImportSettings(code:sub(1,-5)) and ui.opts.theme=="iMessage Blue")
assert(not ui:ImportSettings(code:gsub(";typeface=open",";typeface=file%%3Aunknown")))
assert(ui:LoadProfile("Guild nights") and ui.opts.theme=="Custom" and ui.opts.retention==0)
c.event("PLAYER_LOGOUT")

-- Restore font after login, then copy into an unrelated fictional character.
LibStub=nil
c,ns,ui=login()
assert(ui.opts.messageFont=="inherit")
LibStub=function() return lib end
c.event("PLAYER_LOGIN")
assert(ui.input:GetFont()==path)
iTellDB={options={retention=7,streamer=true,previews=false}}
c,ns,ui=login()
ui:ShowOptions()
c.click(ui.settings.tools)
menu["Import settings"]()
b=ui.settings.browser
b.box:SetText(code)
c.click(b.submit)
assert(not b:IsVisible() and ui.opts.theme=="Custom" and ui.opts.messageFont:find("ribbon"))
assert(ui.opts.streamer and not ui.opts.previews and ui.opts.retention==7)
assert(not next(ui.store.threads) and not iTellDB.replies and not iTellDB.settingsProfiles)
print("preferences: settings search, profiles, safe transfer, previews, independent fonts and undo passed")
