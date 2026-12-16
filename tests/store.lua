local ns = {}
local function load(name)
    local chunk = loadfile(name)
    if chunk then chunk("Bill's Chat", ns) end
end
load("Options.lua")
load("Store.lua")
assert(ns.NewStore, "the conversation store is missing")
local now = 1770000000
time = function() return now end
local db = {}
local store = ns.NewStore(db)
local mira = { key="wow:mira vale", name="Mira Vale" }
local fen = { key="wow:fen", name="Fen" }
local bn = { key="bn:fen#1234", name="Fen", tag="Fen#1234" }

local a = store:Add(mira, "hello", false)
assert(store:Unread() == 1 and a.unread == 1)
store:Select(a)
assert(store.active == a and store:Unread() == 0)
store.drafts[a.key] = "just to Mira"
local b = store:Add(fen, "a first message", false)
local c = store:Add(bn, "a second message", true)
store:Add(fen, "and a third", false)
assert(store.active == a and b.unread == 2 and c.unread == 0)
assert(store:NextUnread() == b and store:Unread() == 2)
assert(store.tabs[1] == a and store.tabs[2] == b and store.tabs[3] == c)
store:Select(b)
assert(store:Unread() == 0 and not store.drafts[b.key])
store:Close(b)
assert(store.active == c and #store.tabs == 2)
assert(store:Find("THIRD")[1] == b and #store:Find("Fen") == 2)
store:Add(fen, "back again", false)
assert(store.tabs[3] == b and #b.lines == 3)
store:Close(a)
store:Select(a)
assert(store.drafts[a.key] == "just to Mira" and store.tabs[3] == a)
store:Delete(a)
assert(not store.drafts[a.key] and store.active ~= a and #store:Find("mira") == 0)

-- A saved conversation can be re-opened with its mute state, never with a draft.
b.muted = true
store.drafts[b.key] = "not saved"
store:Close(b)
store:Save()
local restored = ns.NewStore(db)
local old = restored:Find("third")[1]
assert(old and old.muted and not restored.drafts[b.key] and #restored.tabs == 1)
assert(restored.tabs[1].tag == "Fen#1234")
restored:Select(old)
assert(#restored.tabs == 2)
for i = 1, 160 do restored:Add(fen, "line " .. i, i % 2 == 0) end
assert(#old.lines == 150 and old.lines[1].text == "line 11")
assert(old.lines[150].out and old.lines[150].at == now)
assert(old.unread == 75, "trimmed messages should not stay unread")

local aging = {}
local bounded = ns.NewStore(aging)
bounded:Set("retention", 1)
bounded:Add(mira, "yesterday", false)
bounded:Add(mira, "reply", true)
bounded:Add(mira, "one more", false)
bounded:Save()
now = now + 86401
assert(ns.NewStore(aging):Unread() == 0)
bounded:Add(mira, "today", false)
bounded:Save()
assert(ns.NewStore(aging):Unread() == 1)

-- Retention expires old lines and removes empty conversations on the next login.
restored:Set("retention", 7)
restored:Save()
now = now + 8 * 86400
local clean = ns.NewStore(db)
assert(#clean:Find("") == 0)
clean:Add(fen, "secret", false)
clean:Set("retention", 0)
clean:Save()
assert(#clean:Find("secret") == 1 and #ns.NewStore(db):Find("") == 0)
clean:Set("scale", 110)
clean:Set("popup", "never")
clean:Set("popup", "garbage")
local fresh = ns.NewStore(db)
assert(fresh.options.scale == 110 and fresh.options.popup == "never")
fresh:ResetLook()
assert(fresh.options.scale == 100 and fresh.options.popup == "never" and fresh.options.retention == 0)

fresh:Add(mira, "private message", false)
fresh:Set("retention", 1)
fresh:Add(mira, "saved message", false)
fresh:Save()
local again = ns.NewStore(db)
assert(#again:Find("private message") == 0, "session-only messages leaked into saved history")
assert(#again:Find("saved message") == 1 and again:Unread() == 1)
assert(#fresh:Find("private message") == 1, "both messages must still be visible this session")

-- Saved history stays bounded without discarding live open tabs or drafts.
local many = {}
local session = ns.NewStore(many)
for i = 1, 68 do
    local peer = {key="wow:test"..i, name="Test"..i}
    session:Add(peer, "line", true)
end
assert(#session.tabs == 68)
session:Save()
local reload = ns.NewStore(many)
assert(#reload:Find("") == 60 and #reload:Find("Test68") == 1 and #reload:Find("Test10") == 1)
assert(not reload.threads["wow:test8"])
print("store: tabs, drafts, search, history limits, privacy and settings passed")
