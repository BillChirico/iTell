local c = dofile("tests/client.lua")
local ns = c.load()
c.event("ADDON_LOADED", "iTell")
local ui, s = ns.ui, ns.store
s:Set("popup", "never")
local now = 1780000000
time = function() return now end
local function message(text) c.event("CHAT_MSG_WHISPER", text, "Runa Ash") end
message("Buy a rune")
message("Another rune")
local t = s.tabs[1]
t.alias = "Warden"
local oldDate, oldDay = date("%b %d",now), date("%Y-%m-%d",now)
now = now + 3*86400
for i=1,16 do message("Later " .. i) end
local bn = s:Add({key="bn:fen#1001",name="Fen",tag="Fen#1001"},
    "|cffffffff|Hitem:334455:0|h[Crystal Rune]|h|r", true)
s:MuteFor(bn,300)
s:Favorite(bn,true)
s:Close(bn)
assert(s:Find("warden")[1]==t and #s:Find("334455")==0)
assert(s:Find("Crystal",{source="bn",direction="out",items=true,closed=true,muted=true,favorite=true})[1] == bn)
assert(#s:Find("",{source="wow",direction="out"}) == 0)
assert(#s:Find("rune",{days=1}) == 1)
assert(#s:Find("",{unread=true}) == 1)
assert(#s:MatchingLines(t,"run")==2)
local _, _, indexes, hits = s:Find("run", {days=1})
assert(indexes[t.key] == #t.lines and #hits[t.key]==0, "a name hit must not inflate message counts")
ui:ShowHistory()
ui.search:SetText("run")
local row = ui.rows[2]
assert(row.thread == t and row.when:GetText()==oldDate and row.match==2)
assert(row.preview:GetText()=="Another rune" and row.count:GetText():find("2"))
c.click(row.open)
assert(ui.latest:IsVisible() and t.unread == 18, "an old search result should not read newer whispers")
assert(ui.lineTools.query:GetText()=="run" and #ui.lineTools.hits==2)
ui:ShowHistory()
assert(ui.search:GetText()=="run")
c.click(ui.resultMode)
assert(ui.rows[1].thread==bn and ui.rows[2].match==2 and ui.rows[3].match==1)
ui.search:SetText("on:" .. oldDay .. " rune")
assert(ui.rows[1].thread == t and ui.rows[2].match == 1 and not ui.rows[3].open:IsVisible())
ui.search:SetText("")
c.click(ui.nextResults)
assert(ui.historyPage==1)
ui:ShowHistory()
assert(ui.historyPage==1)
c.click(ui.filterButton)
c.click(ui.filterButtons.items)
c.click(ui.filterButton)
assert(ui.historyPage==0 and ui.rows[1].thread==bn and not ui.rows[2].open:IsVisible())
assert(ui.rows[1].preview:GetText()=="[Crystal Rune]")
bn.hidePreviews=true
ui:Results()
assert(ui.rows[1].preview:GetText()=="Closed tab")
bn.hidePreviews=nil
bn.request=true
ui:Results()
assert(ui.rows[1].preview:GetText()=="Closed tab")
bn.request=nil
ui:SetOption(ns.fields.streamer, true)
assert(not ui.rows[1].name:GetText():find("Fen") and not ui.rows[1].preview:GetText():find("Crystal"))
ui:SetOption(ns.fields.streamer, false)
ui:ResetHistorySearch()
c.click(ui.resultMode)
local first=ui.rows[1]
c.click(first.forget)
message("Changed the results")
assert(first.thread==t and not ui.confirm)
c.click(first.forget)
assert(#t.lines==19 and #bn.lines==1)
c.click(first.forget)
assert(#t.lines==18 and #bn.lines==1 and s.threads[t.key]==t)
s:Save()
for _, saved in ipairs(iTellDB.history) do
    for _, line in ipairs(saved.lines) do assert(not line.search) end
end
print("history: individual messages, links, filters, dates, unread search, privacy and safe deletion passed")
