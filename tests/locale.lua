local c=dofile("tests/client.lua")
function GetLocale() return "esMX" end
local ns=c.load()
c.event("ADDON_LOADED","iTell")
local ui,s=ns.ui,ns.store
assert(ui.launcher.hint:find("Clic derecho", 1, true), "localize the settings shortcut")
SlashCmdList.ITELL("options")
local panel=ui.settings
local function fits(button)
    local label=button.caption
    assert(label:GetUnboundedStringWidth()<=label:GetWidth(),"clipped settings label: "..label:GetText())
end
ui.frame:SetSize(700,398)
for _,button in ipairs({panel.changed, panel.whatsNew, panel.tools, panel.resetSection, unpack(panel.sections)}) do
    fits(button)
end
for i,section in ipairs(ns.settingsSections) do
    c.click(panel.sections[i])
    for j,topic in ipairs(section.topics) do
        local button=panel.topics[j]
        assert(button.caption:GetText()==ns.L(topic.name))
        fits(button)
    end
end
c.click(panel.sections[6])
assert(panel.topics[2].caption:GetText()=="Historial","localize history")
ui.frame:SetSize(520,398)
for _,button in ipairs({panel.picker,panel.changed,panel.whatsNew,panel.tools,panel.resetSection}) do fits(button) end
assert(panel.lookup.prompt:GetUnboundedStringWidth()<=panel.lookup.prompt:GetWidth())
panel.lookup:SetText("ancho lista")
assert(panel.controls[1].field==ns.fields.sidebarWidth,"match multiple translated search words")
ui.settings.lookup:SetText("sidebarWidth")
assert(ui.settings.results:GetText()=="1 ajuste")
c.click(ui.settings.clear)
ui.frame:SetSize(740,398)
assert(ns.L("Unknown term")=="Unknown term" and ns.L(nil)==nil)
SlashCmdList.ITELL("Draft")
assert(s.active.name=="Draft" and ui.recipient:GetText()=="Draft")
assert(ui.closeTab.caption:GetText()=="Cerrar")
local actions = {}
MenuUtil = {CreateContextMenu=function(_,build)
    build(nil,{CreateButton=function(_, label, callback) actions[label]=callback end,
        CreateTitle=function() end, CreateDivider=function() end})
end}
local invited
C_PartyInfo={InviteUnit=function(name) invited=name end}
c.click(ui.side.rows[1],"RightButton")
assert(actions["Invitar al grupo"], "offer group invites in Spanish")()
assert(invited=="Draft")
s:Add(s.active, "Mira https://example.org/Guía", false)
ui:RenderMessages()
c.fire(ui.drawn[1], "OnMouseUp", "RightButton")
assert(actions["Copiar enlace"], "offer link copying in Spanish")()
assert(ui.lineTools.copy:GetText()=="https://example.org/Guía")
local hint = ui.lineTools.copyHint
assert(hint:GetText():find("copiar") and hint:GetUnboundedStringWidth()<=hint:GetWidth())
c.click(ui.lineTools.close)
assert(ui.whatsNew and ui.whatsNew.caption:GetText()=="Novedades", "localize the release notes button")
assert(ui.whatsNew.caption:GetUnboundedStringWidth() <= ui.whatsNew.caption:GetWidth())
iTellLastSeenVersion = ns.changelog[3].version
c.click(ui.whatsNew)
local notes = ui.changelog
assert(notes.summary:GetText() == "2 actualizaciones desde v" .. ns.changelog[3].version)
for _,label in ipairs({notes.summary, notes.older.caption, notes.newer.caption, notes.done.caption}) do
    assert(label:GetUnboundedStringWidth() <= label:GetWidth(), "clipped release label: " .. label:GetText())
end
c.click(notes.done)
SlashCmdList.ITELL("history")
assert(ui.resultMode.caption:GetText()=="Conversaciones")
assert(ns.L("%d messages"):format(2)=="2 mensajes")
assert(ns.fields.layout.default=="sidebar" and ui.opts.layout=="sidebar" and ns.L("Sidebar")=="Lista lateral")
assert(ns.L("Follow-ups")=="Seguimiento" and ns.L("Folders")=="Carpetas")
assert(ns.L("Shared links")=="Enlaces compartidos" and ns.L("Badge")=="Contador")
ui:NewChat()
assert(ui.groupButton.caption:GetText()=="Chats de grupo")
fits(ui.groupButton)
c.click(ui.groupButton)
local hub=ui.groupPanel
assert(hub.title:GetText()=="Chats de grupo" and hub.box.prompt:GetText()=="Nombre del grupo")
for _,b in ipairs({hub.all,hub.submit,hub.rename,hub.leave,hub.confirmLeave}) do fits(b) end
assert(ns.L("Group chat • %d members"):format(3)=="Chat de grupo • 3 miembros")
print("locale: Spanish labels, group chats, format strings, fallback, identities and stable options passed")

for i=1,10 do
    s:Pin(s:Open(ns.Character("Test "..string.char(64+i))),true)
end
ui:ShowThread(s.tabs[1])
ui.frame:SetSize(700,398)
assert(ui.side.shelfNext:IsVisible())
fits(ui.side.headings[1])
for _,filter in ipairs(ui.side.filters) do fits(filter) end
print("locale: Spanish pin shelf heading and quick filters at minimum width passed")
