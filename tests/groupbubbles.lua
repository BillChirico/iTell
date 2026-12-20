local c = dofile("tests/client.lua")
local ns = c.load()
local sent = 0
UnitName = function(unit) if unit=="player" then return "Willow Ash" end end
C_ChatInfo = {
    RegisterAddonMessagePrefix=function() return 0 end,
    SendAddonMessage=function(_, data)
        if data:find(":R:",1,true) then sent = sent + 1 end
        return 0
    end,
}
local menu
local function entry(label, pick)
    local item = {label=label, pick=pick}
    function item:CreateButton(text, callback)
        local child = entry(text, callback)
        self[#self+1], self[text] = child, child
        return child
    end
    return item
end
MenuUtil = {CreateContextMenu=function(_, build)
    menu = entry()
    build(nil, menu)
end}
GameTooltip = {
    SetOwner=function(self, owner) self.owner = owner end,
    IsOwned=function(self, owner) return self.owner == owner end,
    SetText=function(self, text) self.text = text end,
    Show=function() end,
    Hide=function(self) self.owner = nil end,
}
c.event("ADDON_LOADED", "iTell")
local ui, s = ns.ui, ns.store
local me, mira, finn = ns.Character("Willow Ash"), ns.Character("Mira Vale"), ns.Character("Finn Bay")
local players = {mira.name, finn.name, me.name, "Dawn", "Reed", "Birch", "Pine", "Fern"}
local recipients = #players - 1
local members = {}
for _, name in ipairs(players) do members[ns.Character(name).key] = name end
local t = assert(s:OpenGroup("group:123-456", "Dawn patrol", {owner=me.name, members=members, revision=1}))
local function add(author)
    assert(s:Add(t, "Ready", author == me, {author=author.name, messageID="123-"..(#t.lines+1)}))
    return t.lines[#t.lines]
end
local function vote(peer, value)
    return {name=peer.name, value=value, revision=1}
end
add(mira)
add(mira)
local message = add(finn)
message.votes = {[me.key]=vote(me,2), [mira.key]=vote(mira,2), [finn.key]=vote(finn,4)}
local reply = add(me)
RAID_CLASS_COLORS = {MAGE={r=.5,g=.8,b=1}}
ui:Directory()[mira.key] = {token="MAGE"}
s:Set("avatarMode","initials")
s:Set("classAccent",true)
s:Set("grouped",true)
s:Set("senderNames",false)
ui:ShowThread(t, true)
ui.input:SetText("Draft")
local first, second, third = ui.drawn[1], ui.drawn[2], ui.drawn[3]
assert(first.name:IsVisible() and first.name:GetText()==mira.name and not second.name:IsShown(),
    "identify group senders even with whisper names off and group only the same author")
assert(first.name._textColor[1]==.5 and first.initials.text:GetText()=="MV")
assert(third.name:GetText()==finn.name and third.name:IsVisible() and third.initials.text:GetText()=="FB")
assert(ui.drawn[4].layout.right and not ui.drawn[4].name:IsShown())
local like, laugh = third.votes[1], third.votes[2]
assert(like.index==2 and like.count:GetText()=="2" and laugh.index==4 and laugh.count:GetText()=="1")
c.fire(like, "OnEnter")
assert(GameTooltip.text:find("Like") and GameTooltip.text:find("You") and GameTooltip.text:find(mira.name))
c.fire(third, "OnMouseUp", "RightButton")
assert(menu.React[2].label:find("Remove Like") and not menu.React[4].label:find("Remove"))
c.click(like)
assert(sent==recipients and message.votes[me.key].value==0 and ui.input:HasFocus())
c.click(like)
assert(sent==2*recipients and message.votes[me.key].value==2 and ui.input:HasFocus())
menu["Select messages"].pick()
c.fire(like,"OnMouseUp","LeftButton")
c.click(like)
assert(sent==2*recipients, "selection mode must not send a reaction")
c.click(ui.lineTools.close)
c.fire(like,"OnMouseDown","LeftButton")
message.votes[me.key].value, message.votes[mira.key].value = 4, 4
ui:ReflowMessages()
c.click(like)
assert(sent==2*recipients, "ignore a click when the badge changes between press and release")
message.votes[mira.key].value = 2
message.votes[me.key].value, message.votes[finn.key].value = 0, 2
ui:ReflowMessages()
assert(not laugh:IsShown() and not GameTooltip.owner and like.count:GetText()=="2")
c.fire(like, "OnEnter")
assert(GameTooltip.text:find(finn.name) and not GameTooltip.text:find("You"))
assert(ui.input:GetText()=="Draft")
ui:SetOption(ns.fields.reactions,false)
assert(not like:IsShown() and not GameTooltip.owner)
ui:SetOption(ns.fields.reactions,true)

-- All eight badges must fit below a short outgoing bubble, even at minimum width.
reply.votes = {}
for i,name in ipairs(players) do
    local peer = ns.Character(name)
    reply.votes[peer.key] = vote(peer, i)
end
local function checkWidth(row, width)
    local left = select(4,row:GetPoint(#row._points))
    local right = 0
    for i=1,#players do
        local badge = assert(row.votes[i], "missing group reaction " .. i)
        local x = left + select(4,badge:GetPoint(#badge._points))
        assert(badge:IsVisible() and x>=right and x+badge:GetWidth()<=width)
        right = x + badge:GetWidth()
    end
end
ui:ReflowMessages()
checkWidth(ui.drawn[4],ui.log:GetWidth())
local win = ui:PopOut(t)
win:SetSize(308,400)
assert(win.title.caption:GetText():find("Group • "..t.name,1,true))
assert(win.input.prompt:GetText()=="Group message" and win.send.hint=="Send group message")
checkWidth(win.rows[4],win.log:GetWidth())
win:SetSize(408,400)
checkWidth(win.rows[4],win.log:GetWidth())
assert(win.rows[4].votes[8]:GetWidth()==ui.drawn[4].votes[8]:GetWidth(), "restore full badges after resizing")
assert(win.rows[3].body:GetText():find(finn.name))
local other = s:Open(ns.Character("June Lake"))
ui:ShowThread(other,true)
c.click(win.rows[3].votes[1])
assert(sent==3*recipients and message.votes[me.key].value==2 and s.active==other)
local compact = ui:CompactChat(t)
compact:SetSize(308,400)
assert(compact.rows[3].body:GetText():find(finn.name))
c.click(compact.title)
assert(menu[1].label:find("Group • "..t.name,1,true) and menu[other.name])
checkWidth(compact.rows[4],compact.log:GetWidth())
c.fire(compact.rows[4].votes[8],"OnEnter")
assert(GameTooltip.text:find("Eggplant") and GameTooltip.text:find("Fern"))
ui:SetOption(ns.fields.conceal,false)
ui:SetOption(ns.fields.streamer,true)
assert(not GameTooltip.owner and not compact:IsVisible())
ui:ShowThread(t)
assert(not ui.drawn[3].name:GetText():find(finn.name) and not ui.drawn[3].votes[1]:IsVisible())
ui:SetOption(ns.fields.streamer,false)
for i=1,30 do add(mira) end
ui:ReflowMessages()
ui:Scroll(ui.layoutRows[17].top+3,true)
message.votes = nil
ui:ReflowMessages()
assert(ui.log:GetVerticalScroll()==ui.layoutRows[17].top+3 and t.unread==30)
for _,row in ipairs(ui.bubbles) do
    if row.votes then assert(not row.votes[1]:IsShown()) end
end
print("groupbubbles: authors, grouping, reactions, privacy, anchors and detached windows passed")

-- A signed-in player's BattleTag is independent of the current character.
-- Identical display names must remain distinguishable in the roster and votes.
local g, tag, secret = ns.groupChats, "Ash#1111", {}
assert(not g:Me(true), "missing Battle.net identity must not fall back to the current character")
function issecretvalue(value) return value==secret end
function BNGetInfo() return 9, tag end
C_BattleNet = {SendGameData=function() error("no verified recipient") end}
local account = assert(g:Me(true))
assert(account.name==tag and account.key=="bn:ash#1111" and g:Me().key==me.key)
local friend = ns.GroupPeer("Ash#2222",true)
local bn = assert(g:Create("Battle group",true))
assert(bn.room.battle and bn.room.owner==tag and g:IsOwner(bn))
bn.room.members[friend.key]=friend.name
assert(s:Add(bn,"Ready",false,{author=friend.name,messageID="123-456"}))
bn.lines[1].votes={[account.key]=vote(account,2), [friend.key]=vote(friend,2)}
ui:ShowThread(bn,true)
assert(ui.recipient:GetText()=="Battle.net group • "..bn.name)
ui:OpenAlertReply(bn)
assert(ui.alertReply.title:GetText()==ui.recipient:GetText())
ui:CloseAlertReply()
local detached = ui:PopOut(bn)
assert(detached.title.caption:GetText()==ui.recipient:GetText())
local row=ui.drawn[1]
assert(row.name:GetText()==friend.name and row.initials.text:GetText()=="A")
c.fire(row.votes[1],"OnEnter")
assert(GameTooltip.text:find("You") and GameTooltip.text:find(friend.name) and not GameTooltip.text:find(tag))
c.fire(row,"OnMouseUp","RightButton")
assert(menu.React[2].label:find("Remove Like"))
for _,bad in ipairs({secret, "Ash", "Ash#2223", false}) do
    tag=bad
    assert(not g:Current(bn) and not g:IsOwner(bn) and not g:Send(bn,"Wrong account"))
end
tag=account.tag
assert(g:Current(bn))
ui:SetOption(ns.fields.streamer,true)
assert(not ui.drawn[1].name:GetText():find("#") and not row.votes[1]:IsVisible())
print("groupbubbles: BattleTag authors, votes, identity changes and masking passed")
