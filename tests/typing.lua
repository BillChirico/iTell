-- Two isolated TOC loads. Transport, focus, timers and events cross the
-- mock client boundary, but the actual add-on handles each delivery.
local now = 100
local function player(name, db)
    local p = setmetatable({name=name, packets={}, whispers={}, iTellDB=db}, {__index=_G})
    p._G = p
    function p.loadfile(path) return setfenv(assert(loadfile(path)), p) end
    p.client = p.loadfile("tests/client.lua")()
    p.GetTime = function() return now end
    p.C_ChatInfo = {
        RegisterAddonMessagePrefix=function() return 0 end,
        InChatMessagingLockdown=function() return p.locked == true end,
        SendAddonMessage=function(prefix, data, channel, target)
            if p.failed then return 3 end
            assert(channel=="WHISPER")
            p.packets[#p.packets+1] = {prefix,data,channel,target}
            return 0
        end,
        SendChatMessage=function(text) table.insert(p.whispers,text) return true end,
    }
    p.ns = p.client.load()
    p.client.event("ADDON_LOADED","iTell")
    p.ui, p.store = p.ns.ui, p.ns.store
    p.store:Set("reactions",false)
    p.store:Set("popup","never")
    return p
end

local a,b = player("Fin Wren"),player("Mira Vale-Stone")
local function open(p, name)
    local t = p.store:Add(p.ns.Character(name), "Hello", false)
    p.ui:ShowThread(t,true)
    return t
end
local x,y = open(a,b.name),open(b,a.name)
local function edit(p, text)
    local input=p.ui.input
    input._text = text
    p.client.fire(input,"OnTextChanged",true)
end
local function receive(p, sender, packet)
    p.client.event("CHAT_MSG_ADDON",packet[1],packet[2],packet[3],sender)
end
local function deliver(from, to)
    local packet = assert(table.remove(from.packets,1), "missing add-on packet")
    assert(packet[4]==to.name and packet[2]:match("^T1:[QASE]:%d+:%d+$"))
    receive(to,from.name,packet)
    return packet
end
local function advance(seconds)
    now = now+seconds
    a.client.update(seconds)
    b.client.update(seconds)
end
local function visible(p)
    return p.ui.typingIndicator and p.ui.typingIndicator:IsVisible()
end

-- Merely opening, restoring, inserting, or focusing a draft is silent.
assert(a.ui.opts.shareTyping and b.ui.opts.showTyping, "typing indicators default on")
a.ui.input:SetText("restore")
a.ui:ShowThread(x,true)
function a.ui.input:Insert(text) edit(a,self:GetText()..text) end
a.ui:InsertDraft(" a link")
assert(a.store.drafts[x.key]=="restore a link" and #a.packets==0)
edit(a,"   ")
assert(#a.packets==0)
b.ui.input:SetText("Keep this draft")
local sounds, unread = #b.client.sounds,y.unread
edit(a,"a very secret draft")
assert(#a.packets==1 and not visible(b), "probe before sharing with an unknown version")
local hello=deliver(a,b)
assert(hello[2]:match("^T1:Q:") and not visible(b))
for i=1,20 do edit(a,"a very secret draft "..i) end
assert(#a.packets==0, "never send keystrokes while waiting for compatibility")
local answer=deliver(b,a)
assert(answer[2]:match("^T1:A:"))
local start=deliver(a,b)
assert(start[2]:match("^T1:S:") and visible(b) and b.ns.IsTyping(y))
assert(b.ui.input:GetText()=="Keep this draft" and b.ui.input:HasFocus())
assert(#b.client.sounds==sounds and y.unread==unread and #y.lines==1 and #a.whispers==0)
for i=1,50 do edit(a,string.rep("z",i)) end
advance(1)
assert(#a.packets==0)
edit(a,"still editing")
advance(1.1)
assert(#a.packets==1, "a sustained burst has one refresh after two seconds")
local refresh=deliver(a,b)
assert(visible(b) and #a.packets==0)
advance(2.8)
assert(visible(b) and #a.packets==0)
advance(.2)
assert(deliver(a,b)[2]:match("^T1:E:") and not visible(b), "stop four seconds after last edit")
receive(b,a.name,refresh)
assert(not visible(b), "a late refresh cannot undo a stop")

-- A fast submission can overtake the capability reply. Old replies cannot
-- start typing, but they must not suppress the next genuine edit either.
edit(a,"fast")
deliver(a,b)
a.client.click(a.ui.send)
deliver(b,a)
assert(#a.packets==0 and not visible(b))

-- Resume, acknowledging a new capability request if needed.
local function resume()
    edit(a,"typing again")
    if a.packets[1] and a.packets[1][2]:match("^T1:Q:") then
        deliver(a,b)
        deliver(b,a)
    end
    local packet=deliver(a,b)
    assert(visible(b))
    return packet
end
local function stopped()
    assert(deliver(a,b)[2]:match("^T1:E:") and not visible(b) and #a.packets==0)
end
-- A dropped refresh can expire the visible bubble without making later
-- activity invisible for the entire rest of this draft.
resume()
edit(a,"typing through lag")
advance(2.1)
local lost=table.remove(a.packets)
edit(a,"still typing through lag")
advance(2.1)
assert(not visible(b))
deliver(a,b)
assert(visible(b))
edit(a,"")
stopped()
receive(b,a.name,lost)
assert(not visible(b))
resume()
edit(a,"")
stopped()
resume()
a.ui.input:ClearFocus()
stopped()
edit(a,"no focus")
assert(#a.packets==0)
a.ui.input:SetFocus()
resume()
a.ui:ShowThread(a.store:Open(a.ns.Character("June Ash")),true)
stopped()
a.ui:ShowThread(x,true)
assert(#a.packets==0)
resume()
a.client.click(a.ui.minimize)
stopped()
a.ui:ShowThread(x,true)
resume()
a.client.click(a.ui.send)
stopped()
assert(#a.whispers==2 and a.whispers[2]=="typing again")
resume()
a.ui:CloseThread(x)
stopped()
a.ui:ShowThread(x,true)
resume()
a.ui:TogglePrivate()
stopped()
edit(a,"temporary private mode")
a.ui:TogglePrivate()
x.privacy="never"
edit(a,"never save")
x.privacy=nil
assert(#a.packets==0)
resume()
a.ui:SetOption(a.ns.fields.streamer,true)
stopped()
a.ui:SetOption(a.ns.fields.streamer,false)
a.ui:ShowThread(x,true)

-- A normal incoming whisper clears an indicator even if the stop gets lost.
local last=resume()
b.client.event("CHAT_MSG_WHISPER","Here it is",a.name)
receive(b,a.name,last)
assert(not visible(b) and #y.lines==2)
edit(a,"")
a.packets={}
-- Normal chat can also arrive before a delayed start.
edit(a,"a quick reply")
deliver(a,b)
deliver(b,a)
b.client.event("CHAT_MSG_WHISPER","Reply delivered",a.name)
deliver(a,b)
assert(not visible(b), "a late start should not follow an already delivered reply")
edit(a,"")
deliver(a,b)
resume()
edit(a,"")
a.packets={}
advance(4.1)
assert(not visible(b), "expire independently after disconnect or a lost stop")
local background = open(b,"June Ash")
edit(a,"background")
if a.packets[1][2]:match("^T1:Q:") then deliver(a,b) deliver(b,a) end
deliver(a,b)
assert(b.ns.IsTyping(y) and not visible(b) and b.store.active==background and b.ui.input:HasFocus())
b.ui:ShowThread(y,true)
assert(visible(b))

-- Both controls are independent of each other and of reactions.
a.ui:SetOption(a.ns.fields.shareTyping,false)
stopped()
edit(a,"opt out")
assert(#a.packets==0)
a.ui:SetOption(a.ns.fields.showTyping,false)
a.ui:SetOption(a.ns.fields.shareTyping,true)
b.ui:SetOption(b.ns.fields.shareTyping,false)
resume()
b.ui:SetOption(b.ns.fields.showTyping,false)
assert(not visible(b))
receive(b,a.name,start)
assert(not b.ns.IsTyping(y))
edit(a,"")
a.packets={}
b.ui:SetOption(b.ns.fields.showTyping,true)
assert(not visible(b), "do not resurrect a hidden indicator")

for _, flag in ipairs({"request","ignored"}) do
    x[flag]=true
    edit(a,flag)
    x[flag]=nil
end
a.locked=true
edit(a,"locked")
a.locked=false
a.ui:SetOption(a.ns.fields.streamer,true)
edit(a,"streamer")
a.ui:SetOption(a.ns.fields.streamer,false)
assert(#a.packets==0)
receive(b,"Unknown",hello)
receive(b,a.name,{hello[1],"T1:S:bad:1","WHISPER"})
assert(#b.packets==0 and not b.store.threads["wow:unknown"] and not visible(b))
-- Declining incoming status also suppresses the probe reply.
b.ui:SetOption(b.ns.fields.showTyping,false)
receive(b,a.name,hello)
assert(#b.packets==0)
b.ui:SetOption(b.ns.fields.showTyping,true)
for _,flag in ipairs({"request","ignored"}) do
    y[flag]=true
    receive(b,a.name,hello)
    y[flag]=nil
end
assert(#b.packets==0)

-- A peer with no compatible add-on receives no activity signals.
a.ui:ShowThread(a.store:Open(a.ns.Character("New Name")),true)
edit(a,"before our first whisper")
assert(#a.packets==0)
local z=open(a,"June Ash")
edit(a,"first")
local unsupported=table.remove(a.packets)
assert(unsupported[2]:match("^T1:Q:"))
receive(a,z.name,answer)
advance(2)
edit(a,"more")
assert(#a.packets==0)
a.ui:ShowThread(x,true)
receive(a,z.name,{unsupported[1],unsupported[2]:gsub(":Q:",":A:"),"WHISPER"})
assert(#a.packets==0, "a late reply must not send to a previous contact")
a.client.event("PLAYER_LOGOUT")
b.client.event("PLAYER_LOGOUT")
local copy = player(b.name,b.iTellDB)
local saved=copy.store.threads[y.key]
assert(not copy.ns.IsTyping(saved) and not copy.ui.opts.shareTyping and copy.ui.opts.showTyping)
assert(#saved.lines==3 and not copy.store.drafts[saved.key])
print("typing: two clients, compatibility, rate limits, expiry, delivery, background, privacy and reload passed")
