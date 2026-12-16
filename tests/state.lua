local ns = {}
for _, path in ipairs({"src/Options.lua", "src/Store.lua"}) do assert(loadfile(path))("iTell", ns) end
local now = 1780000000
time = function() return now end
local db = {history={false, {name="Broken"}, {key="wow:mira",name="Mira",serial=2,lines={
    {at=now,text="keep"}, false, {text="missing timestamp"}, {at=now,text="sensitive",private=true}
}}}, contacts=true, options=4, launcher={x="bad"}, window=3}
local s = ns.NewStore(db)
assert(not db.launcher and not db.window)
local a = assert(s.threads["wow:mira"])
assert(#a.lines == 1 and a.lines[1].text == "keep" and a.unread == 0)
local b = s:Add({key="wow:fen",name="Fen"}, "hello", false)
local c = s:Add({key="bn:rook#1010",name="Rook",tag="Rook#1010"}, "hello", false)
s:Open(a)
s:Pin(a,true)
s:Pin(c,true)
s:Move(a,1)
s:Move(b,1)
assert(s.tabs[1] == a and s.tabs[2] == c and s.tabs[3] == b)
s:Pin(c,false)
s:Move(c,3)
assert(s.tabs[1] == a and s.tabs[3] == c)
s:Favorite(c,true)
s:Select(c,true)
assert(c.unread == 1)
s:Close(c)
s:Add(c,"late reply",true,{keepClosed=true})
assert(not c.tab and s:Reopen() == c and c.tab)
s:Add({key=c.key,name="ROOK",tag="ROOK#1010"},"welcome",false)
assert(c.tag == "ROOK#1010")
s:MuteFor(c,300)
assert(s:IsMuted(c))
now = now + 301
assert(not s:IsMuted(c))
s:MuteFor(c,0)
assert(s:IsMuted(c))
c.alias,c.hidePreviews,c.sound = "Tank",true,"bell"
c.acceptedByUser = true
s:SetPrivacy(b,"never")
s:Add(b,"never",true)
s:SetPrivacy(a,"day")
s:Save()
s = ns.NewStore(db)
a,b,c = s.threads[a.key],s.threads[b.key],s.threads[c.key]
assert(a.pinned and s.tabs[1] == a and a.privacy=="day")
assert(b.privacy=="never" and #b.lines==0)
assert(c.accepted and c.favorite and c.sound=="bell" and c.hidePreviews and c.alias=="Tank" and not s:IsMuted(c))
now = now + 86400
s:Save()
s = ns.NewStore(db)
c = s.threads[c.key]
assert(#s.threads[a.key].lines == 0)
s:SetPrivate(true)
s:Add(c,"private",false)
s:SetPrivate(false)
s:Add(c,"late private",true,{private=true})
s:Save()
assert(#ns.NewStore(db):Find("private") == 0)
s:Select(c)
s:Add(c,"incoming",false)
s:Add(c,"reply",true)
s:Add(c,"second",false)
assert(s:DeleteLine(c,c.lines[1]) and c.unread == 2)
assert(s:DeleteLine(c,c.lines[#c.lines]) and c.unread == 1)
s.drafts[c.key] = "draft"
local cleared = 0
s.onClear = function(_,t) assert(t==c) cleared = cleared+1 end
s:Clear(c)
assert(c.tab and #c.lines==0 and c.unread==0 and s.drafts[c.key]=="draft" and cleared==1)
s:Delete(c)
assert(not s.threads[c.key] and not s.drafts[c.key] and not s:Reopen() and cleared==2)
s:Save()
assert(not ns.NewStore(db).threads[c.key])

-- Temporary private traffic must neither promote an older thread nor evict saved messages.
db = {}
s = ns.NewStore(db)
for i = 1,61 do
    s:Add({key="wow:peer"..i,name="Peer"..i},"public "..i,false)
end
s:SetPrivate(true)
s:Add(s.threads["wow:peer1"],"private",false)
for i = 1,160 do s:Add(s.threads["wow:peer2"],"private",false) end
s:Save()
local restored = ns.NewStore(db)
assert(not restored.threads["wow:peer1"] and #restored:Find("")==60)
assert(restored.threads["wow:peer2"].lines[1].text=="public 2")
assert(restored:Find("")[1].name=="Peer61" and #restored:Find("private")==0)

-- Existing public requests keep their status if a reply is sent privately.
db = {}
s = ns.NewStore(db)
local peer = {key="wow:oak", name="Oak"}
local t = s:Add(peer,"question",false)
t.request, t.lines[1].request = true,true
s:SetPrivate(true)
s:Add(peer,"temporary answer",true)
t.accepted,t.request = true,nil
s:Save()
local check = ns.NewStore(db)
assert(check.threads[t.key].request and not check.threads[t.key].accepted)
assert(#check.threads[t.key].lines == 1)
s:Clear(t)
s:Save()
assert(#db.history==0 and not ns.NewStore(db).threads[t.key])
s:SetPrivate(false)
s:Add(peer,"now visible",false)
s:SetPrivacy(t,"never")
s:SetPrivacy(t,"default")
s:Add(peer,"allowed",true)
s:Save()
assert(#db.history == 1 and #db.history[1].lines==1 and db.history[1].lines[1].text=="allowed")
s:Set("retention",0)
s:Save()
assert(not db.history and not db.selected)

-- Invalid recipients, timestamps and malformed cached data never become live records.
local bad = {selected="wow:missing", history={
    {key="bn:user#1000",tag="User#1000",name="NotUser",lines={{at=now, text="untrusted"}}},
    {key="wow:test",name="Test",tab={},unread=99,serial="bad",lines={
        {at=math.huge,text="invalid"},{at=now,text="|Hcensoredmessage:0|hhidden|h"},
        {at=now,text="good",search="stale",out=false,id=100}
    }}
}}
local fixed = ns.NewStore(bad)
assert(#fixed:Find("")==1 and #fixed:Find("good")==1 and #fixed:Find("stale")==0)
assert(fixed:Unread()==1 and not fixed.active)
fixed:Save()
assert(#bad.history[1].lines==1 and not bad.history[1].lines[1].id)
print("state: migration, pinning, preferences, mute, deletion, privacy and retained ordering passed")
