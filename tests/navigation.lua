local c=dofile("tests/client.lua")
local connected=false
C_FriendList={
    GetNumFriends=function() return 1 end,
    GetFriendInfoByIndex=function() return {name="Rook", connected=connected} end,
}
local ns=c.load()
c.event("ADDON_LOADED","iTell")
local ui,s,cmd=ns.ui,ns.store,SlashCmdList.ITELL
ui:SetOption(ns.fields.layout,"tabs")
for _,name in ipairs({"Rook","Fern","Sage","Ash","Mira Vale"}) do cmd(name) end
local first=s.tabs[1]
local last=s.tabs[5]
c.fire(ui.tabs[2],"OnDragStart")
c.hover=ui.left
c.fire(ui.frame,"OnUpdate",.7)
assert(ui.page==0,"hover an arrow during drag to move between pages")
c.hover=ui.tabs[1]
c.fire(ui.tabs[2],"OnDragStop")
assert(s.tabs[1]==last)
s:Favorite(first,true)
s:Set("favoriteOnline",true)
c.event("PLAYER_LOGIN")
local before=ui.rosterScans
connected=true
c.event("FRIENDLIST_UPDATE")
assert(ui.rosterScans==before+1 and ui.toast:IsVisible() and ui.toast.thread==first,"update only changed source and notify once")
assert(ui.toast.close and ui.toast.close:IsVisible())
c.click(ui.toast.close)
c.event("FRIENDLIST_UPDATE")
assert(not ui.toast:IsVisible())
cmd("new")
c.fire(ui.nameBox,"OnArrowPressed","DOWN")
local chosen=ui.contactRows[1].peer
c.fire(ui.nameBox,"OnEnterPressed")
assert(s.active==chosen)
s:Set("followChat","never")
c.event("CHAT_MSG_WHISPER_INFORM","Sent","Orchid")
assert(s.active==chosen)
cmd("history")
local callbacks={}
C_Timer={After=function(_,fn) callbacks[#callbacks+1]=fn end}
local n=ui.searchRuns
ui.search:SetText("wrong")
ui.search:SetText("sent")
for _,fn in ipairs(callbacks) do fn() end
assert(ui.searchRuns==n+1 and ui.rows[1].thread.name=="Orchid")
c.fire(ui.search,"OnArrowPressed","DOWN")
c.fire(ui.search,"OnEnterPressed")
assert(s.active.name=="Orchid")
cmd("history")
ui:JumpDate()
ui.editor.box:SetText("2025-02-29")
c.click(ui.editor.save)
assert(ui.editor:IsVisible())
ui.editor.box:SetText(date("%Y-%m-%d"))
c.click(ui.editor.save)
assert(not ui.editor:IsVisible() and ui.historyFilters.messages and ui.rows[1].line.text=="Sent")
cmd("alerts")
c.event("CHAT_MSG_WHISPER","Hello","Oak")
c.fire(ui.noticeSearch,"OnArrowPressed","DOWN")
c.fire(ui.noticeSearch,"OnEnterPressed")
assert(s.active.name=="Oak")
print("navigation: cross-page drag, roster changes, keyboard lists, chat preference, debounced date search passed")
