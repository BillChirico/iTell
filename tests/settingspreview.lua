local c = dofile("tests/client.lua")
local ns = c.load()
c.event("ADDON_LOADED","iTell")
local ui = ns.ui
local p = ui.settings
local function set(key,value) ui:SetOption(ns.fields[key],value) end
local function topic(s,t) ui:SettingsTopic(p,s,t) end
local confirm
MenuUtil = {CreateContextMenu=function(button,build)
    build(button,{
        CreateTitle=function() end,
        CreateButton=function(_,name,fn) if name=="Confirm" then confirm=fn end end,
    })
end}

ui:Start("Fictional Friend")
ui.input:SetText("untouched")
ui:ShowOptions()
assert(p.changed:GetScript("OnDragStart") and p.changed:GetScript("OnDragStop"))
c.click(p.preview)
assert(p.browser:IsVisible() and p.browser.shade:IsVisible())
c.click(p.browser.shade)
assert(not p.browser:IsVisible() and not p.browser.shade:IsVisible())
local scene = p.preview
local first, last = unpack(scene.samples)
assert(p.section==1 and p.topic==1 and scene:IsVisible())
assert(scene.art._path:find("Landscape.tga",1,true))
assert(first.body:GetText()=="Ready for the Deadmines?" and last.body:GetText()=="On my way!")
assert(first.stamp:GetText()=="20:41" and last.stamp:GetText()=="20:42")
set("senderNames",true)
set("font",20)
set("bubbleStyle","outline")
set("avatarMode","initials")
set("clock","12h")
assert(first.fill.inner and first.avatar:IsVisible() and last.stamp:GetText()=="8:42 PM")
assert(select(2,last.body:GetFont())==20)
for _, width in ipairs({520,699,700,740,1040}) do
    for _, height in ipairs({398,480,860}) do
        ui.frame:SetSize(width,height)
        for t=1,5 do
            topic(1,t)
            assert(scene:IsVisible())
            for _, sample in ipairs(scene.samples) do
                local _,_,_,x,y = sample.frame:GetPoint()
                assert(x>=0 and x+sample.frame:GetWidth()<=scene:GetWidth())
                assert(y<=0 and sample.frame:GetHeight()-y<=scene:GetHeight())
                assert(sample.fill.parts[1]:GetWidth()>0 and sample.fill.parts[2]:GetHeight()>0)
            end
        end
    end
end
set("streamer",true)
assert(not first.avatar:IsVisible() and not first.name:GetText():find("Mira"))
assert(first.body:GetText():find("Private whisper"))
topic(4,1)
assert(p.info:IsVisible() and not p.info.avatar:IsVisible())
assert(p.info.title:GetText()=="Contact" and p.info.detail:GetText()=="New whisper received")
topic(4,3)
set("quietHours",true)
assert(p.info.title:GetText()=="22:00 – 08:00")
topic(5,1)
assert(p.info.title:GetText()=="Contact" and p.info.detail:GetText()=="")
set("streamer",false)
assert(p.info.title:GetText()=="Mira Vale" and p.info.detail:GetText():find("Westfall"))
set("showZone",false)
assert(not p.info.detail:GetText():find("Westfall"))

-- Reset the chosen section only after confirmation, and restore every
-- affected choice together, even those from a different original group.
topic(2,1)
set("scale",120)
set("launcher","off")
set("showMinimapIcon",false)
c.click(p.resetSection)
assert(confirm and ui.opts.scale==120 and ui.opts.launcher=="off")
confirm()
assert(ui.opts.scale==100 and ui.opts.launcher=="always" and ui.opts.showMinimapIcon)
assert(ui.opts.bubbleStyle=="outline" and ui.opts.font==20)
ui:UndoAppearance()
assert(ui.opts.scale==120 and ui.opts.launcher=="off" and not ui.opts.showMinimapIcon)
topic(1,1)
set("spacing",11)
c.click(p.resetSection)
confirm()
assert(ui.opts.spacing==5 and ui.opts.font==14 and not ui.opts.senderNames)
ui:UndoAppearance()
assert(ui.opts.spacing==11 and ui.opts.font==20 and ui.opts.senderNames)
assert(ui.input:GetText()=="untouched")
set("retention",0)
p.lookup:SetText("history")
assert(p.privacy:IsVisible(),"keep the history deletion warning in filtered results")
c.click(p.clear)
assert(not p.privacy:IsVisible())
c.click(ui.back)
assert(ui.chat:IsVisible() and ui.input:GetText()=="untouched" and ui.optionsButton:IsVisible())
print("settingspreview: live samples, section defaults, undo, masking, retention warning and draft preservation passed")
