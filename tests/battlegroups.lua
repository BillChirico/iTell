-- Each client sees only its two friends. Account and game session IDs can
-- change at login. Only the current game session may receive a packet.
local a = {tag="Wren#1001", name="Aspen Lake", account=8101, game=9101}
local b = {tag="Oak#2002", name="Piper West", account=8102, game=9102}
local c = {tag="Oak#3003", name="Mira Ash", account=8103, game=9103}
local queue, forbidden = {}, false
local function wrongRoute() forbidden = true return false end
local function login(p, friends)
    p.characters = p.characters or {}
    local env = setmetatable({iTellDB=p.characters[p.name],iTellBattleGroups=p.groups}, {__index=_G})
    env._G = env
    function env.loadfile(path) return setfenv(assert(loadfile(path)),env) end
    p.client = env.loadfile("tests/client.lua")()
    env.C_Timer = {After=function() end}
    env.UnitIsPlayer = function(unit) return unit=="player" end
    env.NameUtil = {FormatUnitNameForDisplay=function() return p.name end}
    env.C_ChatInfo = {
        RegisterAddonMessagePrefix=function(prefix) p.prefix=prefix return 0 end,
        InChatMessagingLockdown=function() return p.locked==true end,
        SendChatMessage=wrongRoute, SendAddonMessage=wrongRoute,
    }
    function env.BNGetInfo() return p.account,p.tag end
    function env.BNGetNumFriends() return #friends end
    local function info(peer)
        return {battleTag=peer.tag, bnetAccountID=peer.account, accountName="Private ID"}
    end
    env.C_BattleNet = {
        GetFriendAccountInfo=function(i) return info(friends[i]) end,
        GetAccountInfoByID=function(id)
            if id==p.account then return info(p) end
            for _, f in ipairs(friends) do if f.account==id then return info(f) end end
        end,
        GetFriendNumGameAccounts=function(i) return friends[i].ambiguous and 2 or 1 end,
        GetFriendGameAccountInfo=function(i,j)
            return {isOnline=true, clientProgram="WoW", wowProjectID=18, gameAccountID=friends[i].game+(j-1)*100}
        end,
        SendGameData=function(id,prefix,data)
            queue[#queue+1] = {from=p.game,to=id,prefix=prefix,data=data}
            return 0
        end,
        SendWhisper=wrongRoute,
    }
    p.ns, p.env = p.client.load(), env
    p.client.event("ADDON_LOADED","iTell")
    p.g, p.ui, p.store = p.ns.groupChats, p.ns.ui, p.ns.store
    p.store:Set("popup","never")
    p.client.event("PLAYER_LOGIN")
    p.client.event("PLAYER_ENTERING_WORLD")
end
local function logout(p)
    p.client.event("PLAYER_LOGOUT")
    p.characters[p.name], p.groups = p.env.iTellDB, p.env.iTellBattleGroups
end
local function deliver(packet)
    if packet.character then
        return packet.character.client.event("CHAT_MSG_ADDON",packet.prefix,packet.data,"WHISPER",packet.from)
    end
    local to = assert(({[a.game]=a,[b.game]=b,[c.game]=c})[packet.to],"stale or incorrect session")
    assert(packet.from~=packet.to and packet.prefix==to.prefix and packet.data:sub(1,3)=="B1:" and #packet.data<=255)
    assert(not packet.data:find("Private ID",1,true))
    to.client.event("BN_CHAT_MSG_ADDON",packet.prefix,packet.data,"WHISPER",packet.from)
end
local function flush()
    local packets = {}
    while #queue>0 do
        assert(#packets<100,"packet loop")
        local packet = table.remove(queue,1)
        deliver(packet)
        packets[#packets+1] = packet
    end
    assert(not forbidden,"Battle.net groups must never send ordinary chat or character packets")
    return packets
end

login(a,{b,c})
login(b,{a,c})
login(c,{a,b})
local t = assert(a.g:Create("Night watch",true))
local key = t.key
assert(t.room.battle and t.room.owner==a.tag,"create a Battle.net group owned by the full BattleTag")
local bk, ck = "bn:oak#2002", "bn:oak#3003"
local tag = c.tag
c.tag = "Oak"
assert(not c.g:Create("Missing BattleTag",true))
c.tag = tag
for _,bad in ipairs({a.tag,b.name,"Oak","Oak#bad","Oak#9999"}) do assert(not a.g:Invite(t,bad)) end
b.ambiguous = true
assert(not a.g:Invite(t,b.tag))
b.ambiguous = nil
local bogus = "1:1-2:I:3-4:11:Wrong route"
b.client.event("CHAT_MSG_ADDON",b.prefix,"B"..bogus,"WHISPER",a.name)
b.client.event("BN_CHAT_MSG_ADDON",b.prefix,"G"..bogus,"WHISPER",a.game)
b.client.event("BN_CHAT_MSG_ADDON",b.prefix,"B"..bogus,"WHISPER",a.account)
assert(not next(b.g.invites) and #queue==0)

local function invite(p, member)
    assert(a.g:Invite(t,p.tag))
    flush()
    local invitation = assert(p.g.invites[key])
    assert(invitation.battle and invitation.owner==a.tag)
    assert(t.room.offers[member].received and not t.room.members[member])
    return invitation
end
assert(c.g:Decline(invite(c,ck)))
flush()
assert(not t.room.pending[ck] and not c.store.threads[key] and not next(b.g.invites))
assert(b.g:Accept(invite(b,bk)))
flush()
assert(c.g:Accept(invite(c,ck)))
flush()
local u,v = assert(b.store.threads[key]), assert(c.store.threads[key])
assert(not b.g:Rename(u,"Wrong owner") and a.g:Rename(t,"Moonrise"))
flush()
for _, thread in ipairs({t,u,v}) do
    assert(thread.room.battle and thread.name=="Moonrise")
    assert(thread.room.members[bk]==b.tag and thread.room.members[ck]==c.tag)
end

-- Two rooms with the same title and overlapping participants stay separate.
do
    local room = assert(a.g:Create(t.name))
    local header = "G1:"..room.key:sub(7)..":"
    local function allowCharacter(from,to)
        from.env.C_ChatInfo.SendAddonMessage = function(prefix,data,channel,target)
            if data:sub(1,#header)~=header or channel~="WHISPER" or target~=to.name then return wrongRoute() end
            queue[#queue+1] = {character=to,from=from.name,prefix=prefix,data=data}
            return 0
        end
    end
    allowCharacter(a,b)
    allowCharacter(b,a)
    assert(room.key~=key and not a.g:Invite(room,b.tag) and a.g:Invite(room,b.name))
    flush()
    assert(b.g:Accept(b.g.invites[room.key]))
    flush()
    local character = assert(b.store.threads[room.key])
    assert(a.ui:SendDraft(room,"Character only"))
    flush()
    assert(character.lines[1].author==a.name and #u.lines==0 and #v.lines==0)

    -- Lose one roster change. Reconnecting checks only the Battle.net room.
    assert(a.g:Rename(t,"Blue hour"))
    for i=#queue,1,-1 do if queue[i].to==b.game then table.remove(queue,i) end end
    flush()
    assert(u.name=="Moonrise" and v.name=="Blue hour")
    b.client.event("BN_CONNECTED")
    assert(#queue==2)
    for _,packet in ipairs(queue) do
        assert(packet.from==b.game and packet.data:find("B1:"..key:sub(7)..":Q:",1,true)==1)
    end
    flush()
    assert(u.name=="Blue hour" and character.name=="Moonrise" and #character.lines==1)
    assert(a.g:Leave(room))
    flush()
    assert(b.g:Leave(character))
    flush()
    a.env.C_ChatInfo.SendAddonMessage, b.env.C_ChatInfo.SendAddonMessage = wrongRoute, wrongRoute
end

-- Two friends share a display name. Match messages and votes by full tag.
a.ui:ShowThread(t,true)
b.ui:ShowThread(u,true)
c.ui:ShowThread(v,true)
local text = string.rep("Ready ",40)
assert(b.ui:SendDraft(u,text))
local packets = flush()
for _,packet in ipairs(packets) do deliver(packet) end
flush()
assert(c.ui:SendDraft(v,text))
flush()
assert(b.ns.React(u,u.lines[2],2) and c.ns.React(v,v.lines[2],2))
flush()
assert(c.ns.React(v,v.lines[2],2))
flush()
for _, thread in ipairs({t,u,v}) do
    assert(#thread.lines==2 and thread.lines[1].author==b.tag and thread.lines[2].author==c.tag)
    assert(thread.lines[1].text==text and not thread.lines[1].votes)
    local votes = thread.lines[2].votes
    assert(votes[bk].name==b.tag and votes[bk].value==2 and votes[ck].name==c.tag and votes[ck].value==0)
end
assert(not a.store.threads[bk] and not a.store.threads[ck])
b.store:Set("streamer",true)
assert(not b.ui:SendDraft(u,"Hidden") and not b.ns.CanReact(u,u.lines[1]))
b.store:Set("streamer",false)
b.locked = true
assert(not b.ui:SendDraft(u,"Restricted") and #queue==0)
b.locked = false

-- One account, two character databases. A local room, a whisper and a draft
-- must not follow the Battle.net transcript onto another character.
local main, alt = b.name, "Lark Haven"
local localKey = assert(b.g:Create("Piper's group")).key
local whisper = b.store:Add(b.ns.Character("June Sky"),"Only on Piper",false)
b.store.drafts[key] = "Unsaved draft"
b.store:SetPrivate(true)
assert(b.ui:SendDraft(u,"Temporary"))
flush()
local routes = {}
local function checkSaved(value, shared)
    if type(value)=="table" then
        for k,v in pairs(value) do checkSaved(k,shared) checkSaved(v,shared) end
    else
        assert(value~="Temporary" and value~="Private ID" and value~="Unsaved draft")
        assert(not routes[value],"numeric Battle.net routing ID persisted")
        if shared then
            assert(value~=localKey and value~=whisper.key and value~="Only on Piper")
        end
    end
end
local function switch(name)
    logout(b)
    for _,p in ipairs({a,b,c}) do routes[p.account],routes[p.game]=true,true end
    checkSaved(b.characters[b.name])
    checkSaved(b.groups,true)
    b.name, b.account, b.game = name, b.account+100, b.game+100
    login(b,{c,a})
    flush()
    return b.store.threads[key]
end
local old = b.game
u = assert(switch(alt),"a new character should inherit the Battle.net room")
assert(not b.store.threads[localKey] and not b.store.threads[whisper.key] and not b.store.drafts[key])
assert(u.room.battle and #u.lines==2 and u.lines[1].text==text and u.lines[2].votes[ck].value==0)
assert(u.lines[2].votes[bk].value==2 and not b.g:IsOwner(u))
b.ui:ShowThread(u,true)
assert(b.ns.React(u,u.lines[2],7))
flush()
assert(t.lines[2].votes[bk].value==7 and v.lines[2].votes[bk].value==7)
a.client.event("BN_CHAT_MSG_ADDON",a.prefix,"B"..bogus,"WHISPER",old)
assert(not next(a.g.invites) and #queue==0)
assert(a.ui:SendDraft(t,"Reconnected"))
flush()
assert(u.lines[3].text=="Reconnected" and u.lines[3].author==a.tag)
assert(b.ui:SendDraft(u,"From the alt"))
flush()
assert(v.lines[#v.lines].text=="From the alt" and v.lines[#v.lines].author==b.tag)
assert(a.g:Leave(t))
flush()
assert(not a.store.threads[key] and b.g:IsOwner(u) and v.room.owner==b.tag)
assert(not b.ns.CanReact(u,u.lines[3]), "a late vote could expose the former author's BattleTag")
local check = key:sub(7)..":Q:44-11:11:"..u.room.revision
a.client.event("CHAT_MSG_ADDON",a.prefix,"G1:"..check,"WHISPER",b.name)
assert(not forbidden and #queue==0, "a Battle.net departure must not answer a character check")
a.client.event("BN_CHAT_MSG_ADDON",a.prefix,"B1:"..check,"WHISPER",b.game)
assert(#queue==1 and queue[1].data:find(":L:",1,true))
flush()
assert(b.g:Rename(u,"Dawn watch"))
flush()
assert(v.name=="Dawn watch" and not v.room.members["bn:wren#1001"])
u = assert(switch(main))
assert(b.g:IsOwner(u) and u.name=="Dawn watch" and not u.room.members["bn:wren#1001"])
assert(#u.lines==4 and u.lines[2].votes[bk].value==7 and u.lines[4].text=="From the alt")
assert(b.store.threads[whisper.key].lines[1].text=="Only on Piper")
b.store:Delete(b.store.threads[whisper.key])
assert(b.g:Leave(b.store.threads[localKey]))
assert(c.g:Leave(v))
flush()
assert(b.g:Leave(u))
flush()
assert(not switch(alt),"a stale character save cannot restore a group left on the main")
assert(not next(b.store.threads) and #queue==0)
b.client.event("BN_CHAT_MSG_ADDON",b.prefix,"B1:"..check,"WHISPER",c.game)
assert(#queue==1 and queue[1].data:find(":L:",1,true),"a different character can confirm the departure")
flush()
for _,p in ipairs({a,b,c}) do
    assert(not next(p.g.invites) and not next(p.store.threads))
    logout(p)
end
print("Battle.net groups: verified sessions, invitations, votes, privacy, alts, ownership and leave passed")
