local c = dofile("tests/client.lua")
local ns = c.load()
local menu, sent
local sends, reactions = 0, 0
C_ChatInfo = {
    RegisterAddonMessagePrefix=function() return 0 end,
    SendAddonMessage=function(prefix, data, channel, recipient)
        sends = sends + 1
        if data:match("^R:") then reactions = reactions + 1 end
        sent = {prefix=prefix, data=data, channel=channel, recipient=recipient}
        return 0
    end,
}
local function entry(label, pick)
    local item = {label=label, pick=pick}
    function item:CreateButton(text, callback)
        local child = entry(text, callback)
        self[#self+1], self[text] = child, child
        return child
    end
    function item:SetTooltip(show) self.tooltip = show end
    function item:SetGridMode(_, columns) self.columns = columns end
    function item:SetMaximumWidth(width) self.maxWidth = width end
    return item
end
MenuConstants = {VerticalGridDirection=1}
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
local ui, store = ns.ui, ns.store
local thread = store:Open(ns.Character("Lark Vale"))
store:Add(thread, "OK", false)
store:Add(thread, "OK", false)
ui:ShowThread(thread, true)
ui.input:SetText("Leave this here")
local line = thread.lines[2]

local function confirm(revision, value)
    local data = line.reactionID .. ":" .. revision .. ":" .. value
    assert(sent.data == "R:" .. data and sent.recipient == thread.name and sent.channel == "WHISPER",
        "send the selected reaction to the right message and peer")
    c.event("CHAT_MSG_ADDON", sent.prefix, "K:" .. data, "WHISPER", thread.name)
    sent = nil
end
local function picker(row)
    menu = nil
    c.fire(row, "OnMouseUp", "RightButton")
    return assert(menu).React
end
assert(not picker(ui.drawn[1]) and menu["Reply to message"] and not sent,
    "keep the usual menu without probing a player who hasn't shown reaction support")
-- Only the second identical message has a match on the other client.
line.reactionID = "1780000000-123456789012"
local choices = assert(picker(ui.drawn[2]), "offer reactions on the matched message")
assert(choices.columns == #choices and #choices == 8 and menu["Copy message"])
assert(choices.maxWidth and choices.maxWidth <= 330, "keep the picker compact beside the message menu")
assert(choices[8].label:find("ReactionEggplant.tga", 1, true))
choices[8].tooltip(GameTooltip)
assert(GameTooltip.text == "Eggplant")
assert(choices[4].label:find("ReactionLaugh.tga", 1, true))
choices[4].tooltip(GameTooltip)
assert(GameTooltip.text == "Laugh")
choices[4].pick()
picker(ui.drawn[2])[4].tooltip(GameTooltip)
assert(GameTooltip.text == "Remove Laugh" and not ui.drawn[2].mine,
    "a second click toggles the pending choice without claiming delivery")
confirm(1, 4)
assert(ui.drawn[2].mine:IsVisible() and not ui.drawn[1].mine)
choices = picker(ui.drawn[2])
choices[4].tooltip(GameTooltip)
assert(GameTooltip.text == "Remove Laugh")
MenuConstants = nil
local fallback = picker(ui.drawn[2])
assert(fallback[4].label:find("Remove Laugh", 1, true) and fallback[7].label:find("Fire", 1, true))
fallback[8].pick()
confirm(2, 8)
assert(ui.drawn[2].mine.icon._path:find("ReactionEggplant.tga", 1, true))
local remove = picker(ui.drawn[2])[8]
assert(remove.label:find("Remove Eggplant", 1, true))
remove.pick()
confirm(3, 0)
assert(not ui.drawn[2].mine:IsVisible() and ui.input:HasFocus() and ui.input:GetText() == "Leave this here")
ui:ShowThread(store:Open(ns.Character("Wren Ash")))
fallback[7].pick()
assert(not sent, "discard a menu from a different conversation")

-- A badge follows its message, separately from the player's private star.
line.star, line.mine, line.theirs = true, 4, 7
store:Add(thread, string.rep("Long reply ", 18), true)
local reply = thread.lines[3]
reply.star, reply.mine, reply.theirs = true, 2, 1
store:Set("bubbleWidth", 95)
store:Set("avatarMode", "initials")
ui:LayoutLog(520, 398)
ui:ShowThread(thread, true)
local row = ui.drawn[2]
assert(row.mine and row.mine:IsVisible() and row.mine.icon._path:find("ReactionLaugh.tga", 1, true))
assert(row.theirs and row.theirs:IsVisible() and row.theirs.icon._path:find("ReactionFire.tga", 1, true))
assert(picker(row.theirs), "right-clicking a badge still opens the message menu")
c.fire(row.mine, "OnEnter")
assert(GameTooltip.text:find("You") and GameTooltip.text:find("Laugh"))
c.fire(row.mine, "OnLeave")
assert(not GameTooltip.owner)
c.fire(row.theirs, "OnEnter")
assert(GameTooltip.text:find("Lark Vale") and GameTooltip.text:find("Fire"))
local function left(widget) return widget._points[#widget._points][4] end
local function right(widget) return left(widget) + widget:GetWidth() end
local function checkBadges()
    local incoming, outgoing = ui.drawn[2], ui.drawn[3]
    assert(right(incoming.body) <= left(incoming.mine) and right(incoming.mine) <= left(incoming.theirs))
    assert(right(incoming.theirs) <= left(incoming.star) and right(incoming.star) <= left(incoming.stamp))
    if outgoing.layout.right then
        assert(outgoing.layout.left + left(outgoing.stamp) >= 0, "timestamp must fit in the viewport")
        assert(right(outgoing.stamp) <= left(outgoing.star) and right(outgoing.star) <= left(outgoing.theirs))
        assert(right(outgoing.theirs) <= left(outgoing.mine) and right(outgoing.mine) <= left(outgoing.body))
    else
        assert(outgoing.layout.left + right(outgoing.stamp) <= ui.log:GetWidth())
    end
    assert(incoming.mine:GetHeight() <= incoming:GetHeight(), "keep the badge clear of neighboring bubbles")
end
checkBadges()
store:Set("plainChat", true)
ui:ReflowMessages()
checkBadges()
line.theirs = nil
ui:ReflowMessages()
assert(not GameTooltip.owner and not row.theirs:IsVisible() and row.mine:IsVisible())
ui:SetOption(ns.fields.reactions, false)
assert(not row.mine:IsVisible() and not picker(row))
ui:SetOption(ns.fields.reactions, true)
ui:SetOption(ns.fields.conceal, false)
ui:SetOption(ns.fields.streamer, true)
assert(row:IsVisible() and not row.mine:IsVisible() and not picker(row))
ui:SetOption(ns.fields.streamer, false)
c.fire(row.mine, "OnEnter")
for i=1,30 do store:Add(thread, "Next " .. i, false) end
ui:ReflowMessages()
assert(row.line ~= line and not row.mine:IsVisible() and not GameTooltip.owner, "clear recycled badges")
ui:Scroll(ui.layoutRows[14].top + 3, true)
thread.lines[14].theirs = 1
ui:ReflowMessages()
assert(ui.drawn[14].theirs:IsVisible() and ui.log:GetVerticalScroll() == ui.layoutRows[14].top + 3)
assert(thread.unread == 30 and ui.input:HasFocus() and ui.input:GetText() == "Leave this here")

-- A saved match establishes support, even when a newer message missed its match.
MenuConstants = {VerticalGridDirection=1}
local timers, now = {}, time()
GetServerTime = function() return now end
C_Timer = {After=function(seconds, callback)
    timers[#timers+1] = {due=now+seconds, run=callback}
end}
local function expire()
    for i=1,8 do
        now = now + 1
        local pending = timers
        timers = {}
        for _, item in ipairs(pending) do
            if now >= item.due then item.run() else timers[#timers+1] = item end
        end
    end
end
local function unmatched(text)
    store:Add(thread, text, false)
    ui:ShowThread(thread, true, nil, nil, true)
    local row = ui.drawn[#thread.lines]
    local before = sends
    local retry = assert(picker(row), "offer React on a missed message from a known iTell player")
    assert(#retry == #ns.reactions and retry[4].label:find("ReactionLaugh.tga", 1, true) and menu["Reply to message"])
    assert(sends == before + 1 and sent.channel == "WHISPER" and sent.recipient == thread.name
        and not sent.data:find(text, 1, true), "start one direct match attempt without sending chat text")
    sent = nil
    return retry, row
end
local initial = reactions
local retry, row = unmatched("At the harbor")
assert(picker(row) and not sent, "reopening the menu must not duplicate a pending match")
retry[4].pick()
local again = picker(row)
again[4].tooltip(GameTooltip)
assert(GameTooltip.text=="Remove Laugh", "indicate the queued choice before the match")
again[4].pick()
picker(row)[4].tooltip(GameTooltip)
assert(GameTooltip.text=="Laugh", "allow cancelling a queued choice")
retry[4].pick()
assert(not sent and not row.line.mine and not (row.mine and row.mine:IsVisible()),
    "wait for a match before sending the choice or showing a badge")
expire()
assert(ui.error:IsVisible() and ui.error.label:GetText():find("%S") and not row.line.mine,
    "explain the missed match when the selected reaction times out")
assert(ui.input:HasFocus() and ui.input:GetText() == "Leave this here")

retry = unmatched("Ready to sail")
ui:SetOption(ns.fields.reactions, false)
retry[1].pick()
assert(not picker(ui.drawn[#thread.lines]), "hide the picker while reactions are disabled")
ui:SetOption(ns.fields.reactions, true)
expire()
assert(reactions==initial and not ui.error:IsVisible(), "discard a choice made while reactions were disabled")
retry = unmatched("Heading north")
ui:ShowThread(store:Open(ns.Character("Wren Ash")))
retry[2].pick()
expire()
assert(reactions==initial and not ui.error:IsVisible(), "stale choices must not send or warn in another conversation")
print("reactionui: picker, missed matches, badge layout, tooltips, privacy, recycling and scroll anchors passed")
