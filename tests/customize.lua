local function setup()
    local c=dofile("tests/client.lua")
    local ns=c.load()
    c.event("ADDON_LOADED","iTell")
    return c,ns,ns.ui
end
iTellDB={options={layout="tabs"}}
local c,ns,ui=setup()
assert(ui.opts.layout=="tabs" and ui.frame:GetWidth()==520,"keep a saved tab layout")
-- A translation affects new labels, never saved IDs or roster data.
ns.locales.enUS={["Color theme"]="Palette",["Mira Vale"]="Player",["Alert frequency"]="Frequency"}
ui:ShowOptions()
c.click(ui.settings.categories[2])
assert(ui.settings.controls[1].label:GetText()=="Palette")
assert(ui.opts.theme=="iMessage Blue")
ui:Start("Mira Vale")
assert(ui.recipient:GetText()=="Mira Vale")
ns.locales.enUS=nil
local f,p=ui.frame,ui.settings
local function set(k,v) ui:SetOption(ns.fields[k],v) end
SlashCmdList.ITELL("Mira Vale")
ui.input:SetText("Stay here")
c.event("CHAT_MSG_WHISPER","Hello","Mira Vale")
c.event("CHAT_MSG_WHISPER_INFORM","Hello","Mira Vale")
c.fire(ui.grip,"OnDragStart")
assert(f.sizing=="BOTTOMRIGHT" and f.bounds[1]==520 and f.bounds[2]==398)
f:SetSize(760,548)
c.fire(ui.grip,"OnDragStop")
assert(ui.log:GetWidth()==728 and ui.log:GetHeight()==362 and ui.input:GetWidth()==653)
assert(ui.input:GetText()=="Stay here")
set("tabCount",6)
set("buttonSize",56)
set("fade",true)
c.hover=nil
ui.input:ClearFocus()
c.fire(f,"OnUpdate",6)
assert(f._alpha==.45)
ui:FindMessage()
c.fire(f,"OnUpdate",6)
assert(f._alpha==1, "typing a search must keep the window visible")
ui:FindMessage()
c.hover=f
c.fire(f,"OnUpdate",1)
assert(f._alpha==1)
set("lock",true)
assert(not ui.grip:IsShown())
c.event("PLAYER_LOGOUT")
c,ns,ui=setup()
p,f=ui.settings,ui.frame
assert(ui.opts.layout=="tabs" and f:GetWidth()==760 and ui.launcher:GetScale()==56/44 and not ui.grip:IsShown())
ui:ShowOptions()
local visited={}
repeat
    for index,b in ipairs(p.categories) do
        if b:IsVisible() then
            c.click(b)
            local group=ns.groups[index]
            assert(p.category==index and #group<=7)
            for i=2,#group do
                local field=group[i]
                local row=p.controls[i-1]
                assert(row.frame:IsVisible() and row.field==field and ns.fields[field[1]]==field)
                assert(not visited[field[1]])
                visited[field[1]]=true
                if row.dropdown:IsVisible() then
                    assert(#c.click(row.dropdown)==#field[3])
                else
                    assert(row.switch:IsVisible())
                end
            end
        end
    end
    if not p.next:IsEnabled() then break end
    c.click(p.next)
until false
for key in pairs(ns.fields) do assert(visited[key],key) end
while p.prev:IsEnabled() do c.click(p.prev) end
c.click(p.categories[2])
for _,theme in ipairs(ns.fields.theme[3]) do
    c.choose(p.controls[1],theme)
    for _,role in ipairs({"ink","base","accent","incoming","outgoing","badge"}) do
        assert(ui:Hex(role):match("^%x%x%x%x%x%x$"))
    end
end
c.click(p.next)
c.click(p.categories[6])
assert(p.example:IsVisible() and p.custom:IsVisible())
p.custom.hex:SetText("no")
c.click(p.custom.apply)
assert(not iTellDB.custom)
p.custom.hex:SetText("#a1b2c3")
c.click(p.custom.apply)
assert(ui:Hex("accent")=="a1b2c3" and ui.opts.theme=="Custom")
c.choose(p.controls[1],"Teal")
assert(ui:Hex("incomingFill")=="008580")
set("compact",true)
assert(f:GetScale()==.84)
set("streamer",true)
ui:ResetAppearance()
assert(ui.opts.streamer and ui.opts.theme=="iMessage Blue" and ui:Hex("accent")=="007AFF")
assert(not iTellDB.custom and not iTellDB.size and f:GetWidth()==740 and ui.opts.tabCount==3)
assert(ui.opts.layout=="sidebar" and ui.sidebarVisible and ui.chat:GetWidth()==520)
assert(ui.opts.incomingFill=="Theme" and ui.launcher:GetScale()==1 and ui.grip:IsShown())
iTellDB={size={w=650,h=450}}
c,ns,ui=setup()
assert(ui.opts.layout=="sidebar" and ui.frame:GetWidth()==650 and not ui.sidebarVisible,
    "keep a valid narrow window on upgrade and fall back to tabs")
iTellDB={options={layout="invalid"},size={w="bad",h=450}}
c,ns,ui=setup()
assert(ui.opts.layout=="sidebar" and ui.sidebarVisible and ui.frame:GetWidth()==740,
    "invalid saved settings should fall back to the default sidebar")
print("customize: every settings page, resize, fade, launcher, custom colors and visual reset passed")

-- The in-window settings hide chat. Check the split after Back, including
-- the case where a manual resize left less room than the selected width.
local function chooseWidth(width)
    c.click(ui.optionsButton)
    ui:Category(ui.settings, ns.fields.sidebarWidth.page)
    c.choose(ui.settings.controls[2], tostring(width))
    c.click(ui.back)
    assert(ui.side:IsVisible() and ui.side:GetWidth()==width, "Back should show the requested sidebar width")
    assert(select(4,ui.chat:GetPoint())==width and select(4,ui.side.drag:GetPoint())==width-7)
    assert(ui.side.rows[1]:IsVisible() and ui.side.rows[1]:GetWidth()==width-23)
    assert(ui.side.search:GetWidth()==width-23 and ui.chat:GetWidth()==ui.frame:GetWidth()-width)
end

iTellDB={size={w=700,h=450},options={layout="sidebar",sidebarWidth=280}}
c,ns,ui=setup()
ui:Start("Mira Vale")
c.event("CHAT_MSG_WHISPER_INFORM","Hello","Mira Vale")
ui.input:SetText("Unsent")
assert(ui.side:GetWidth()==180 and ui.frame:GetWidth()==700)
chooseWidth(280)
assert(ui.frame:GetWidth()==800 and ui.frame:GetHeight()==450 and ui.chat:GetWidth()==520)
ui:UndoAppearance()
assert(ui.frame:GetWidth()==700 and ui.side:GetWidth()==180, "undo should restore the narrower window")
chooseWidth(240)
assert(ui.frame:GetWidth()==760 and ui.chat:GetWidth()==520)
ui:UndoAppearance()
assert(ui.opts.sidebarWidth==280 and ui.frame:GetWidth()==700 and ui.side:GetWidth()==180)
chooseWidth(240)
chooseWidth(180)
assert(ui.frame:GetWidth()==760 and ui.chat:GetWidth()==580 and ui.log:GetWidth()==548)
assert(ui.input:GetWidth()==473 and ui.input:GetText()=="Unsent")
c.event("PLAYER_LOGOUT")
c,ns,ui=setup()
ui:Open()
assert(ui.side:IsVisible() and ui.side:GetWidth()==180 and ui.frame:GetWidth()==760)

iTellDB=nil
c,ns,ui=setup()
ui:Start("Mira Vale")
chooseWidth(220)
assert(not iTellDB.size, "reselecting a fitting default should leave automatic sizing alone")
chooseWidth(180)
assert(ui.frame:GetWidth()==740 and ui.chat:GetWidth()==560, "give freed space to chat even before a manual resize")
print("customize: sidebar width selection, Back, undo and reload passed")
