local c = dofile("tests/client.lua")
local target, restricted, portraits = "Mira Vale", false, 0
function UnitIsPlayer(unit) return unit == "target" end
NameUtil = {FormatUnitNameForDisplay=function() return target end}
C_ChatInfo = {InChatMessagingLockdown=function() return restricted end}
function SetPortraitTexture(texture, unit)
    portraits = portraits + 1
    assert(unit == "target")
    texture:SetTexture("portrait")
end
CLASS_ICON_TCOORDS = {DRUID={.25,.5,0,.25}}
C_FriendList = {
    GetNumFriends=function() return 1 end,
    GetFriendInfoByIndex=function() return {name="Mira Vale", connected=true, classTag="DRUID"} end,
}
local ns = c.load()
c.event("ADDON_LOADED","iTell")
local ui, store = ns.ui, ns.store
local mira = store:Open(ns.Character("Mira Vale"))
store:Pin(mira,true)
ui:ShowThread(mira,true)
local row = ui.side.rows[1]
local avatar = assert(row.avatar, "pin shelf must display an avatar")
assert(avatar.ring:IsVisible() and avatar.art._path=="portrait")
assert(avatar.presence:IsVisible() and not avatar.initials:IsVisible())

-- The same pooled widget must never keep a portrait when a unit changes.
target = "Sable Dawn"
ui:RefreshSidebar()
assert(row.avatar==avatar and avatar.art:IsVisible() and avatar.art._uv[1]==.25)
assert(avatar.art._path:find("UI%-Classes%-Circles"))
ui:SetOption(ns.fields.showStatus,false)
assert(not avatar.presence:IsShown())
target = "Mira Vale"
local portrait = SetPortraitTexture
SetPortraitTexture = function() error("portrait unavailable") end
ui:RefreshSidebar()
assert(avatar.art:IsVisible() and avatar.art._path:find("UI%-Classes%-Circles"))
SetPortraitTexture = portrait
ui:SetOption(ns.fields.avatarMode,"class")
assert(avatar.art._uv[2]==.5)
ui:SetOption(ns.fields.avatarMode,"initials")
assert(avatar.initials:IsVisible() and avatar.initials:GetText()=="MV" and not avatar.art:IsShown())
ui:SetOption(ns.fields.avatarMode,"portrait")
assert(avatar.art._path=="portrait" and avatar.art._uv[1]==0 and avatar.art._uv[2]==1)
ui:SetOption(ns.fields.showStatus,true)
c.click(ui.sidebarToggle)
assert(row.thread==mira and avatar.art:IsVisible() and avatar.presence:IsVisible())
local before = portraits
ui:SetOption(ns.fields.streamer,true)
assert(avatar.initials:GetText()==tostring(mira.mask) and not avatar.presence:IsShown())
assert(not avatar.art:IsShown() and not avatar.art._path and portraits==before)
ui:SetOption(ns.fields.streamer,false)
restricted = true
ui:RefreshSidebar()
assert(not avatar.art:IsShown() and not avatar.presence:IsShown() and avatar.initials:GetText()=="?")
restricted = false

-- Resolve a BattleTag separately even when a matching character is targeted.
local friend = {key="bn:mira#2401",tag="Mira#2401",name="Mira"}
target = "Mira"
ui:SidebarAvatar(row,friend,0,0,30,false)
assert(avatar.initials:GetText()=="M" and not avatar.art:IsShown() and not avatar.ring:IsShown())
ui:SidebarAvatar(row,ns.Character("Élan Vale"),0,0,30,false)
assert(avatar.initials:GetText()=="ÉV")
ui:SidebarAvatar(row,{room={},key="group:1-1",name="Raid"},0,0,36,true)
assert(avatar.group:IsVisible() and not avatar.presence:IsShown() and avatar.initials:GetText()=="")
ui:SidebarAvatar(row,nil)
assert(not avatar:IsShown() and not avatar.art._path and avatar.initials:GetText()=="")
print("sidebar avatars: portraits, class icons, availability, masking and reuse passed")
