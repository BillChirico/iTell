-- Before account storage, each character could independently have old group
-- data. Load those characters one at a time, like the real client does.
local ns = {}
for _,path in ipairs({"src/Options.lua","src/Store.lua","src/Transport.lua"}) do
    assert(loadfile(path))("iTell",ns)
end
local now = 1800000000
time = function() return now end
local key, other = "group:123-1", "group:123-2"
local function roster()
    return {battle=true,owner="Lark#1010",revision=3,
        members={["bn:lark#1010"]="Lark#1010",["bn:elm#2222"]="Elm#2222"}}
end
local function legacy(id)
    return {
        options={retention=7},selected=id,
        groupChats={[id]={room=roster(),name="Watch",tab=1,pinned=true,alias="local alias",
            muted=true,note="local note",group="private folder",preferredReply=2}},
        history={{key=id,name="Watch",unread=1,lines={
            {text="Meeting",at=now-3*86400,author="Elm#2222",messageID="1-2",serial=2,star=true,
                votes={["bn:lark#1010"]={name="Lark#1010",revision=1,value=2}}},
            {text="hidden",at=now,author="Elm#2222",messageID="1-3",serial=3,private=true},
        }}},
    }
end
local main,alt,account = legacy(key),{options={retention=1}},{}
local s=ns.NewStore(main,account)
local t=assert(s.threads[key])
assert(t==s.active and t.pinned and t.alias=="local alias" and t.muted and #t.lines==1)
s:Save()
assert(account.groupChats and account.groupChats[key],"migrate Battle.net membership on the first owner's logout")
assert(#account.history==1 and #account.history[1].lines==1 and not main.groupChats[key] and #main.history==0)
assert(not account.contacts and not account.selected)
local record=account.groupChats[key]
assert(not record.pinned and not record.tab and not record.alias and not record.note and not record.group)
assert(not record.muted and not record.preferredReply and not account.history[1].tab)
s=ns.NewStore(alt,account)
t=assert(s.threads[key])
assert(t.tab and t.unread==1 and t.lines[1].star and t.lines[1].votes["bn:lark#1010"].value==2)
assert(not t.pinned and not t.alias and not t.muted and not t.note and not t.group and not t.preferredReply)
assert(s:Find("Meeting")[1]==t and s:StorageInfo().messages==1)
assert(s:StorageInfo(true).messages==0,"an alt cannot erase previously saved group messages by choosing This session")
s:Select(t)
s:Close(t)
s:Save()
s=ns.NewStore(alt,account)
assert(not s.threads[key].tab and s.threads[key].unread==0)
s:Save()
s=ns.NewStore(main,account)
t=assert(s.threads[key])
assert(t.pinned and t.muted and t.tab and t.alias=="local alias" and t.unread==0)
t.name="Later"
s:Save()
s=ns.NewStore(legacy(key),account)
t=assert(s.threads[key])
assert(t.name=="Later" and t.unread==0 and t.muted and t.alias=="local alias")
s:Save()

-- A second legacy character contributes a different room. Stale copies of
-- existing groups cannot undo a rename or refill intentionally cleared history.
s=ns.NewStore(legacy(other),account)
assert(s.threads[other] and s.threads[key].name=="Later")
s:Clear(s.threads[other])
s:Save()
s=ns.NewStore(legacy(other),account)
assert(s.threads[other] and #s.threads[other].lines==0)
s:Save()
local session={options={retention=0,restore=false}}
s=ns.NewStore(session,account)
t=assert(s.threads[key])
assert(not t.tab and #t.lines==0 and #s:Find("Meeting")==0)
assert(s:StorageInfo().messages==1 and #s:CleanupPlan({thread=t})==1)
assert(s:Add(t,"Session only",true,{author="Lark#1010",messageID="2-2"}))
s:Save()
assert(#account.history==1 and account.history[1].lines[1].text=="Meeting")
s=ns.NewStore(alt,account)
t=assert(s.threads[key])
assert(#t.lines==1)
assert(s:Add(t,"Short lived",false,{author="Elm#2222",messageID="2-3"}))
assert(s:StorageInfo(true).messages==1,"warn about new group messages that would be lost")
-- A full character history cannot evict shared rooms, or vice versa.
for i=1,60 do s:Add({key="wow:peer"..i,name="Peer"..i},"Local",true) end
s:Save()
assert(#alt.history==60 and #account.history==1 and #account.history[1].lines==2)
s=ns.NewStore(session,account)
assert(s.threads[key].unread==0 and #s.threads[key].lines==0)
s:Save()
assert(account.history[1].unread==1,"a session-only alt must preserve the shared unread count")
now=now+2*86400
s=ns.NewStore(main,account)
t=s.threads[key]
assert(#t.lines==1 and t.lines[1].text=="Meeting","preserve each line's original expiration on alts")
assert(t.unread==0,"an expired unread message must not mark an older message unread")
s:SetPrivacy(t,"never")
s:Save()
s=ns.NewStore(alt,account)
assert(s.threads[key].privacy=="never" and #s.threads[key].lines==0)
s:Save()
assert(#account.history==0 and account.groupChats[key])
-- Neither malformed account rows nor removed memberships can inject a thread.
local gone=legacy(key)
account.groupChats[key]=nil
account.groupDepartures["battle:123-1"]=now
account.contacts={["wow:ash"]={name="Ash"}}
account.groupChats["group:888-2"]={name="Local",room={owner="Fen",revision=1,members={["wow:fen"]="Fen"}}}
account.history={{key="wow:ash",name="Ash",lines={{at=now,text="Forged"}}},
    {key="group:888-2",name="Local",lines={{at=now,text="Forged",author="Fen",messageID="1-1"}}}}
s=ns.NewStore(gone,account)
assert(not s.threads[key] and not s.threads["group:888-2"] and not s.threads["wow:ash"])
s:Save()
assert(not account.contacts and not account.groupChats[key] and not account.groupChats["group:888-2"] and #account.history==0)
print("account groups: migration, privacy, per-character views, expiration, cleanup and stale data passed")
