local c = dofile("tests/client.lua")
local ns = c.load()
c.event("ADDON_LOADED","iTell")
local s, db = ns.store, iTellDB
s:Set("strangers","requests")
c.event("CHAT_MSG_WHISPER","First","Vale")
c.event("CHAT_MSG_WHISPER","Second","Vale")
s:Save()
s = ns.NewStore(db)
local t = s.threads["wow:vale"]
s:DeleteLine(t,t.lines[2])
s:Save()
s = ns.NewStore(db)
t = s.threads["wow:vale"]
assert(t.request and not s:NextUnread() and not s:HistoryPreview(t,t.lines[1]),"do not promote a request after deleting its newest line")
local p = {key="wow:rook",name="Rook"}
local a = s:Add(p,"first",false)
s:Select(a)
s:Add(p,"sent",true)
s:Add(p,"unread",false)
local _,_,_,hits = s:Find("",{messages=true,unread=true})
assert(#hits[a.key]==1 and hits[a.key][1]==3,"unread results must exclude outgoing and already seen messages")
assert(s:MarkUnread(a,a.lines[1]) and a.unread==2)
assert(s:Bookmark(a,a.lines[2]) and a.lines[2].star)
s:SetPrivate(true)
s:Add(p,"secret",false)
s:Bookmark(a,a.lines[4])
assert(#s:MatchingLines(a,"",{star=true})==2)
a.note,a.group,a.color,a.bypassDnd,a.notify,a.ignored="Friend from guild","Raid","aabbcc",true,"silent",true
s.drafts[p.key]="draft"
local info=s:StorageInfo()
assert(info.messages==4 and info.threads==2 and info.stars==1 and info.contacts==1 and info.bytes>0)
assert(not db.history and not db.contacts,"previewing storage must not write it")
s:Save()
s = ns.NewStore(db)
a=s.threads[p.key]
assert(#a.lines==3 and a.lines[2].star and not s.drafts[p.key])
assert(a.note=="Friend from guild" and a.group=="Raid" and a.color=="aabbcc" and a.bypassDnd and a.notify=="silent" and a.ignored)
assert(s:Bookmark(a,a.lines[2]) and not a.lines[2].star)
local plan=s:CleanupPlan({thread=a,direction="out"})
s:Add(p,"newer sent",true)
s:Clean(plan)
assert(#a.lines==3 and a.lines[2].text=="unread" and a.lines[3].text=="newer sent")
s:Add(p,"expired",false,{at=time()-8*86400})
s:Clean(s:CleanupPlan({days=7}))
assert(#a.lines==3)
s:SetPrivate(true)
for i=1,151 do s:Add(p,"temp",false) end
s:Clean(s:CleanupPlan({thread=a}))
s:Save()
assert(#a.lines==0 and #db.history==1 and db.history[1].key==t.key,"cleanup must cover retained lines outside the live buffer")
print("organize: requests, unread messages, saved stars, privacy review, contacts and scoped cleanup passed")

-- An entire retention window, including a reply between unread messages.
-- Cleanup must notify the UI once per affected conversation, not per line.
local large=ns.NewStore({})
local callbacks=0
large.onDeleteLine=function() callbacks=callbacks+1 end
for i=1,60 do
    local peer={key="wow:peer"..i,name="Peer"..i}
    for j=1,150 do large:Add(peer,"line "..j,j%3==0) end
end
local bulk=large:CleanupPlan({direction="out"})
assert(#bulk==3000 and large:StorageInfo().messages==9000)
large:Clean(bulk)
assert(callbacks==60 and large:Unread()==6000 and large:StorageInfo().messages==6000)
print("organize: cleanup of 9,000 retained lines batches updates by conversation")
