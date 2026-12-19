local ns = {}
for _, path in ipairs({"src/Options.lua", "src/Store.lua", "src/Transport.lua"}) do
    assert(loadfile(path))("iTell", ns)
end
local now = 1780000000
time = function() return now end
local key = "group:1234-5678"
local function room()
    return {owner="Mira", revision=6, members={["wow:mira"]="Mira", ["wow:fen ash-stone"]="Fen Ash-Stone"},
        pending={["wow:oak"]="Oak"}, departed={["wow:rook"]=3}}
end

-- Group membership must survive even without history, and closing a tab isn't leaving.
local db = {options={retention=0}, groupChats={[key]={name="Night Watch", room=room(), tab=1}}}
local s = ns.NewStore(db)
local t = assert(s.threads[key], "restore membership without saved messages")
assert(t.tab == 1 and t.accepted and not t.request and not t.group and not t.tag)
assert(t.room.owner == "Mira" and t.room.members["wow:fen ash-stone"] == "Fen Ash-Stone")
assert(t.room.revision == 6 and t.room.departed["wow:rook"] == 3 and not next(t.room.pending))
s:Close(t)
t.room.pending["wow:oak"] = "Oak"
t.muted = true
s:Save()
assert(not db.history and not db.contacts[key] and not db.groupChats[key].room.pending)
s = ns.NewStore(db)
t = assert(s.threads[key])
assert(t.muted and not t.tab and s:Find("night")[1] == t)
assert(#s:Find("", {source="wow"}) == 0 and #s:Find("", {source="bn"}) == 0)
assert(s:Open(t) == t and t.tab == 1)
s:Delete(t)
assert(not s:Open(t) and not s.threads[key], "a stale tab can't restore a left group")
s:Save()
assert(not ns.NewStore(db).threads[key])

-- Only the distinct group namespace can create group records. Reject malformed rosters.
assert(ns.ValidGroupName("   Night Watch ") == "Night Watch")
assert(ns.ValidGroupName(string.rep("A", 48)))
for _, bad in ipairs({"", "    ", "A|B", "\nTitle", string.rep("a", 49), 5, {}}) do
    assert(not ns.ValidGroupName(bad))
end
assert(ns.ValidGroupID("0-1"))
for _, bad in ipairs({"0", "1--2", "a-1", "1-2:3", "1-"..string.rep("0", 23), false}) do
    assert(not ns.ValidGroupID(bad))
end
local invalid = {
    ["wow:mira"]={name="Mira", room=room()}, ["group:nil"]={name="Watch", room=room()},
    ["group:1-2"]={name="Bad|c", room=room()}, ["group:1-3"]={name="Watch", room=room()},
    ["group:1-4"]={name="Watch", room=room()}, ["group:1-5"]={name="Watch", room=room()},
    ["group:1-6"]={name="Watch", room=room()}, ["group:1-7"]=false,
}
invalid["group:1-3"].room.owner = "Oak"
invalid["group:1-4"].room.revision = 1.5
invalid["group:1-5"].room.members["wow:oak"] = "Rook"
for letter = 65, 73 do
    invalid["group:1-6"].room.members["wow:"..string.char(letter):lower()] = string.char(letter)
end
assert(not next(ns.NewStore({groupChats=invalid}).threads))
assert(not s:OpenGroup("bn:mira#123", "Watch", room()))
assert(not s:OpenGroup(key, "Watch", {owner="Mira", members={}, revision=1}))
local long = string.rep("A", 65)
assert(not s:OpenGroup(key, "Watch", {owner=long, members={["wow:"..long:lower()]=long}, revision=1}))
local roster = room()
roster.members["wow:"..long:lower()] = long
assert(not s:OpenGroup(key, "Watch", roster))
assert(not next(s.threads))

-- A Battle.net group uses full BattleTags throughout. Equal display names
-- and message IDs must still identify separate authors and voters.
do
    local saved = {}
    local store = ns.NewStore({},saved)
    local members = {["bn:finch#1234"]="Finch#1234", ["bn:finch#4321"]="Finch#4321"}
    local group = {battle=true, owner="Finch#1234", members=members, revision=2,
        pending={["bn:oak#1111"]="Oak#1111", ["wow:oak"]="Oak"}}
    local chat = assert(store:OpenGroup(key, "Camp", group), "open a Battle.net group")
    assert(chat.room.battle and not chat.tag and chat.room.owner=="Finch#1234")
    assert(not store:OpenGroup(key,"Other",room()), "a character room cannot reopen a Battle.net group by ID")
    assert(chat.room.pending["bn:oak#1111"]=="Oak#1111" and not chat.room.pending["wow:oak"])
    assert(#store:Find("", {source="wow"})==0 and #store:Find("", {source="bn"})==0)
    for _, author in ipairs({"Finch", "Finch#1111", "Finch#4321 ", "Finch#4321:2"}) do
        assert(not store:Add(chat,"No",false,{author=author,messageID="7-4"}))
    end
    assert(store:Add(chat,"Here",false,{author="Finch#4321",messageID="7-4"}))
    assert(store:Add(chat,"Here too",true,{author="Finch#1234",messageID="7-4"}))
    assert(not store:Add(chat,"Replay",false,{author="FINCH#4321",messageID="7-4"}))
    chat.lines[1].votes = {
        ["bn:finch#1234"]={name="Finch#1234",revision=2,value=0},
        ["bn:finch#4321"]={name="Finch#4321",revision=1,value=3,gameAccountID=314},
        ["wow:finch"]={name="Finch",revision=1,value=4},
    }
    chat.lines[1].bnetAccountID,chat.room.gameAccountID = 172,314
    chat.room.members["bn:finch#4321"] = nil
    chat.room.departed["bn:finch#4321"],chat.room.departed["wow:finch"] = 3,3
    chat.room.revision = 3
    assert(not store:Add(chat,"After leave",false,{author="Finch#4321",messageID="7-5"}))
    assert(store:Add(chat,"Secret",true,{author="Finch#1234",messageID="7-6",private=true}))
    store:Save()
    local roomData, history = saved.groupChats[key].room, saved.history[1].lines
    assert(roomData.battle and not roomData.pending and not roomData.gameAccountID)
    assert(roomData.departed["bn:finch#4321"]==3 and not roomData.departed["wow:finch"])
    assert(#history==2 and not history[1].bnetAccountID and not history[1].votes["wow:finch"])
    assert(history[1].votes["bn:finch#4321"].value==3 and not history[1].votes["bn:finch#4321"].gameAccountID)
    history[1].votes["bn:finch#4321"].name = "Finch#1234"
    history[3] = {at=now,text="Bad author",author="Finch",messageID="7-7"}
    store = ns.NewStore({},saved)
    chat = assert(store.threads[key])
    assert(chat.room.battle and chat.room.members["bn:finch#1234"]=="Finch#1234")
    assert(#chat.lines==2 and chat.lines[1].author=="Finch#4321" and chat.lines[2].author=="Finch#1234")
    assert(not chat.lines[1].votes["bn:finch#4321"] and chat.lines[1].votes["bn:finch#1234"].value==0)
    store:SetPrivacy(chat,"never")
    store:Save()
    assert(#saved.history==0 and ns.NewStore({},saved).threads[key].room.battle)
end

-- Don't infer the delivery route from the contents of an untrusted roster.
do
    local peer = assert(ns.GroupPeer("Écho4#1234",true))
    assert(peer.key=="bn:Écho4#1234" and peer.name=="Écho4#1234" and peer.tag=="Écho4#1234")
    assert(not ns.GroupPeer("Oak#1234",false) and ns.GroupPeer("Fen Ash-Stone").key=="wow:fen ash-stone")
    for _, bad in ipairs({"Mira", "#1234", "Ash#", "Ash#123a", "Ash#1#2", "Ash Oak#1234", "Ash,oak#42",
        "Ash:oak#42", "Ash|oak#42", "Ash\nOak#42", "Ash\255#42", string.rep("A",60).."#1234", 42, {}}) do
        assert(not ns.GroupPeer(bad,true))
    end
    local members = {["bn:oak#1234"]="Oak#1234"}
    local group = {owner="Oak#1234",members=members,revision=1}
    assert(not s:OpenGroup(key,"Missing mode",group))
    group.battle = "true"
    assert(not s:OpenGroup(key,"Invalid mode",group))
    group.battle = true
    members["wow:oak"] = "Oak"
    assert(not s:OpenGroup(key,"Mixed members",group))
    members["wow:oak"] = nil
    members["bn:oak#1234"] = "Oak#4321"
    assert(not s:OpenGroup(key,"Mismatched tag",group))
    local other = room()
    other.battle = true
    assert(not s:OpenGroup(key,"Character members",other))
end

-- A group message bypasses native chat markup checks. Only complete ordinary
-- item links may contain pipes, including inside localized link labels.
local item = "|Hitem:45:17::-7|h[Épée]|h"
assert(ns.ValidGroupText and ns.ValidGroupText("Here "..item.." |cff0070dd"..item.."|r"))
assert(ns.ValidGroupText("|cnIQ4:"..item.."|r") and ns.ValidGroupText("星 🌙"))
assert(ns.ValidGroupText(string.rep("a", 253).."é"))
for _, bad in ipairs({false, "", "   ", "test\n", string.rep("a", 254).."é", "|cff000000text|r",
    "|TIcon:999|t", "|A:Atlas:20:20|a", "|Hplayer:Mira|h[Mira]|h", "|Hitem:1|h[Broken]",
    "|cff123456"..item, item.."|r", "|Hitem:1|h[|cff0000ff"..item.."|r]|h",
    "|Hitem:1:abc|h[Bad]|h", "|Hitem:1--2|h[Bad]|h", "|\0|", "a\128", "\192\128",
    "\224\128\128", "\237\160\128", "\240\128\128\128", "\244\144\128\128", "\245\128\128\128",
    "\226\130", "\240\159\146X", "|Hitem:1|h[\255]|h"}) do
    assert(not ns.ValidGroupText(bad))
end
assert(not ns.ValidGroupName("Invalid\255"))

-- Matching IDs on two senders are distinct. The sender never becomes the title.
db = {}
s = ns.NewStore(db)
local from = {key=key, name="Fen Ash-Stone"}
local details = {author="Fen Ash-Stone", messageID="5-1"}
assert(not s:Add(from, "uninvited", false, details) and not s.threads[key])
t = assert(s:OpenGroup(key, " Night Watch ", room()))
assert(t.room.pending["wow:oak"] == "Oak")
s:Pin(t, true)
s:Select(t)
assert(s:Add(from, "Meet here", false, details) == t and t.name == "Night Watch")
assert(not s:Add(t, "replay", false, details))
assert(not s:Add(t, "tampered", false, {author="Oak", messageID="5-2"}))
assert(not s:Add(t, "tampered", false, {author="Mira", messageID="5x2"}))
assert(s:Add(t, "I am ready", true, {author="Mira", messageID="5-1"}) == t)
assert(#t.lines == 2 and t.unread == 1 and t.lines[1].author == "Fen Ash-Stone")
assert(t.lines[1].messageID == "5-1" and t.lines[2].author == "Mira")
t.lines[1].votes = {
    ["wow:mira"]={name="Mira", value=0, revision=3},
    ["wow:fen ash-stone"]={name="Fen Ash-Stone", value=4, revision=2, privateCache="omit"},
    ["wow:oak"]={name="Oak", value=1, revision=2},
    ["wow:rook"]={name="Rook", value=12, revision=2},
}
t.lines[1].reactionID, t.lines[1].mine, t.lines[1].myRevision = "8-1", 1, 2
s:SetPrivate(true)
s:Add(t, "Never persist", false, {author="Mira", messageID="5-3"})
s:SetPrivate(false)
t.room.members["wow:fen ash-stone"] = nil
t.room.departed["wow:fen ash-stone"] = 7
t.room.revision = 7
s:Save()
local lines = db.history[1].lines
assert(#lines == 2 and not lines[1].reactionID and not lines[1].mine)
assert(not lines[1].votes["wow:fen ash-stone"].privateCache)
assert(not lines[1].votes["wow:oak"] and not lines[1].votes["wow:rook"])
assert(not db.contacts[key] and db.groupChats[key].pinned)

-- Mixed or malformed saved data can't create new rooms, senders or reactions.
db.history[1].name = "Stale title"
db.history[1].request = true
lines[1].votes["wow:rook"] = {name="Mira", value=2, revision=1}
lines[#lines+1] = {at=now, text="missing ID", author="Mira"}
lines[#lines+1] = {at=now, text="unknown", author="Oak", messageID="5-3"}
lines[#lines+1] = {at=now, text="duplicate", author="MIRA", messageID="5-1"}
lines[#lines+1] = {at=now, text="|TIcon:999|t", author="Mira", messageID="5-4"}
db.history[2] = {key="group:1-2", name="Other", lines=lines}
db.history[3] = {key="wow:mira", name="Mira", lines={lines[1]}}
s = ns.NewStore(db)
t = assert(s.threads[key])
assert(t == s.active and t.pinned and t.accepted and not t.request and t.name == "Night Watch")
assert(#t.lines == 2 and t.unread == 1 and t.lines[1] == t.eligible[1])
local first = t.lines[1]
assert(first.author == "Fen Ash-Stone" and first.messageID == "5-1")
assert(first.votes["wow:fen ash-stone"].value == 4 and not first.votes["wow:rook"])
assert(first.votes["wow:mira"].value == 0 and first.votes["wow:mira"].revision == 3)
assert(not s.threads["group:1-2"] and not s.threads["wow:mira"].lines[1].votes)
s:SetPrivacy(t, "never")
s:Save()
s = ns.NewStore(db)
t = assert(s.threads[key])
assert(#t.lines == 0 and t.privacy == "never" and t.pinned)

-- Eviction and tab restoration settings only remove messages or hide tabs.
s:SetPrivacy(t, "default")
for i=1,151 do
    s:Add(t, "line "..i, true, {author="Mira", messageID="6-"..i})
end
assert(#t.lines == 150 and t.lines[1].messageID == "6-2")
for i=1,60 do s:Add({key="wow:peer"..i, name="Peer"..i}, "other", false) end
s:Set("restore", false)
s:Save()
assert(#db.history == 60 and db.groupChats[key])
s = ns.NewStore(db)
t = assert(s.threads[key])
assert(not t.tab and #t.lines == 0 and #s.tabs == 0)

-- A past departure can answer delayed membership checks for at most 90 days.
db = {groupDepartures={[key]=now-10, ["group:1-2"]=now+1, ["group:2-3"]=true, ["wow:oak"]=now}}
db.groupDepartures["battle:1234-5678"] = now-5
db.groupDepartures["battle:Finch#1234"] = now-5
local account = {}
s = ns.NewStore(db,account)
assert(account.groupDepartures["battle:1234-5678"] == now-5 and not account.groupDepartures["battle:Finch#1234"])
assert(not db.groupDepartures["battle:1234-5678"] and not account.groupDepartures[key])
assert(db.groupDepartures[key] == now-10 and not db.groupDepartures["wow:oak"])
assert(not db.groupDepartures["group:1-2"] and not db.groupDepartures["group:2-3"])
now = now + 90*86400
s:Save()
assert(not next(db.groupDepartures) and not next(ns.NewStore({groupDepartures=1}).db.groupDepartures))
assert(not next(account.groupDepartures))
print("groupstore: roster, identity, votes, privacy, closing and leaving passed")
