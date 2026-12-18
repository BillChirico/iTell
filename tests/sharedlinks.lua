local c = dofile("tests/client.lua")
local ns = c.load()
c.event("ADDON_LOADED", "iTell")
local ui, store = ns.ui, ns.store
local t = store:Open(ns.Character("Mira Vale"))
store:Add(t, "Go to https://example.org/maps", false)
ui:ShowThread(t)
assert(ui.ShowSharedLinks, "a conversation needs a shared links browser")
ui:ShowSharedLinks(t)
local panel = ui.sharedLinks
assert(panel:IsVisible() and panel.rows[1].caption:GetText() == "https://example.org/maps")

local click, fire = c.click, c.fire
local helm = "|cnIQ4:|Hitem:45:17|h[Moon Helm |A:Quality:16:16|a]|h|r"
local plain = "|Hitem:45|h[Moon Helm]|h"
local recipe = "|Hspell:231|h[Moon Cloth]|h"
local other = store:Open(ns.Character("Finn Hollow"))
store:Add(t, "Check "..helm.." and "..plain, true)
store:Add(t, "Maybe "..helm, false)
store:Add(other, "Craft "..recipe, false)
store:Add(t, "https://example.org/private", false, {private=true})
other.unread = 1
ui:ShowThread(t, true)
ui.input:SetText("Must keep ")
ui:ShowSharedLinks(t)
local row = panel.rows[1]
assert(row.entry and row.entry.link == helm and row.entry.count == 2,
    "collapse repeated variants into their newest appearance")
assert(panel.rows[2].entry.link == plain and panel.rows[3].entry.link == "https://example.org/maps")
assert(not panel.rows[4].entry and not panel.rows[4]:IsVisible(), "exclude private lines and other conversations")
click(panel.unique)
assert(row.entry.line == t.lines[3] and panel.rows[2].entry.line == t.lines[2])
click(panel.kinds.item)
assert(panel.rows[3].entry.link == plain and not panel.rows[4].entry)
click(panel.direction)
assert(row.entry.line == t.lines[3] and not panel.rows[2].entry)
click(panel.direction)
assert(row.entry.line == t.lines[2] and panel.rows[2].entry.link == plain)
click(panel.direction)
panel.search:SetText("45:17")
assert(not row.entry, "never search item IDs or enchantment payloads")
panel.search:SetText("moon HELM")
assert(row.entry.link == helm and panel.rows[3].entry.link == plain)
fire(panel.search,"OnEscapePressed")
assert(panel.search:GetText() == "")
GameTooltip = {
    SetOwner=function(self, owner) self.owner = owner end,
    IsOwned=function(self, owner) return self.owner == owner end,
    SetHyperlink=function(self, value) self.link = value end,
    SetText=function(self, text) self.text = text end,
    Show=function() end,
    Hide=function(self) self.owner = nil end,
}
fire(row,"OnEnter")
assert(GameTooltip.owner == row and GameTooltip.link == "item:45:17")
fire(row,"OnLeave")
assert(not GameTooltip.owner)
click(row.copy)
assert(panel.copy:HasFocus() and panel.copy:GetText()==helm)
fire(panel.copy,"OnEscapePressed")
assert(not panel.copy:IsVisible() and panel.copy:GetText()=="")
click(panel.kinds.web)
assert(row.entry.link=="https://example.org/maps" and not panel.rows[2].entry)
click(row.insert)
assert(ui.input:GetText() == "Must keep https://example.org/maps" and ui.input:HasFocus(),
    "insert the complete link into the original draft without sending it")
assert(not panel:IsVisible() and not row.entry and row.caption:GetText()=="")

SlashCmdList.ITELL("links")
assert(panel:IsVisible() and row.entry.link==recipe and row.detail:GetText():find(other.name,1,true))
click(panel.kinds.other)
assert(row.entry.link==recipe and not panel.rows[2].entry)
click(row.insert)
assert(store.active==t and ui.input:GetText()=="Must keep https://example.org/maps"..recipe)
assert(other.unread==1, "inserting a link from another conversation cannot mark it read")
for i=1,22 do store:Add(other,"Filler "..i,false) end
SlashCmdList.ITELL("links")
click(row)
assert(store.active==other and ui.drawn[1] and ui.drawn[1].line==other.lines[1] and other.unread==23,
    "open the actual message while preserving newer offscreen unread lines")

-- A matching result must remain valid on click, even if the source was
-- removed or privacy changed after the last page redraw.
ui:ShowSharedLinks(t)
local top = row.entry
store:DeleteLine(t, top.line)
click(row.copy)
assert(not panel.copy:IsVisible() and row.entry.line~=top.line)
fire(row.copy, "OnMouseDown", "LeftButton")
store:Add(t, "www.example.org/first", false)
ui:UpdateTabs()
click(row.copy)
assert(not panel.copy:IsVisible(), "a newly arrived whisper cannot redirect a pressed button")
click(row.copy)
assert(panel.copy:IsVisible() and panel.copy:GetText()=="www.example.org/first")
ui:TogglePrivate()
assert(not row.entry and panel.copy:GetText()=="" and not panel.copy:IsVisible())
ui:TogglePrivate()
assert(row.entry)
t.hidePreviews = true
click(row.insert)
assert(panel:IsVisible() and not row.entry)
t.hidePreviews=nil
ui:RefreshSharedLinks()
panel.search:SetText("first")
ui:SetOption(ns.fields.streamer,true)
assert(not row.entry and row.detail:GetText()=="" and panel.search:GetText()=="")
ui:SetOption(ns.fields.streamer,false)
C_ChatInfo = {InChatMessagingLockdown=function() return true end}
click(row)
assert(panel:IsVisible() and not row.entry)
C_ChatInfo = nil
ui:RefreshSharedLinks()
assert(row.entry)
t.request=true
ui:RefreshSharedLinks()
assert(not row.entry)
t.request=nil
ui:SetOption(ns.fields.previews,false)
assert(not row.entry)
ui:SetOption(ns.fields.previews,true)
for i=1,7 do store:Add(t,"example.org/"..i,false) end
ui:RefreshSharedLinks()
click(panel.next)
assert(row.entry.link=="example.org/3")
fire(panel,"OnMouseWheel",1)
assert(row.entry.link=="example.org/7")
store:Save()
for _, saved in ipairs(iTellDB.history) do
    for _, line in ipairs(saved.lines) do assert(not line.links and not line.linkText and not line.private) end
end
print("shared links: native item previews, search, variants, copy, insert, navigation, privacy and stale actions passed")
ui:ShowThread(t,true)
ui.input:SetText("OK")
local separate=ui:PopOut(t)
function ui.input:GetCursorPosition() return 2 end
function ui.input:SetCursorPosition(i) self.cursor=i end
function ui.input:Insert(link)
    local text=self:GetText()
    local i=self.cursor or #text
    self:SetText(text:sub(1,i)..link..text:sub(i+1))
end
ui:ShowSharedLinks(t)
separate.input:SetText(plain)
click(row.insert)
assert(ui.input:GetText()==plain.."example.org/7","discard an obsolete cursor when a separate window changed the draft")
