local c = dofile("tests/client.lua")
local clock, hour, area = 1800000000, 12, "none"
local realDate = date
function time() return clock end
function date(format, value)
    if format == "%H" and not value then return ("%02d"):format(hour) end
    return realDate(format, value)
end
function GetTime() return clock end
function IsInInstance() return area ~= "none", area end
local sends, timers, filters = {}, {}, {}
C_Timer = {After=function(delay, fn) if delay==10 then timers[#timers+1] = fn end end}
ChatFrameUtil = {AddMessageEventFilter=function(name, fn) filters[name] = fn end}
C_ChatInfo = {SendChatMessage=function(text, channel, _, target)
    if text == "fail" then error("raw private error text") end
    sends[#sends+1] = {text=text,target=target}
    return true
end}
iTellDB = {keywords={{phrase="|cffffffff"}, "broken"}, toastPosition={corner="TOPRIGHT", point="bogus"}}
local ns = c.load()
c.event("ADDON_LOADED", "iTell")
local ui, s = ns.ui, ns.store
local a, b, stranger = "Rook Ash", "Wren Green", "Lark Rain"
local function whisper(name, text)
    c.event("CHAT_MSG_WHISPER", text, name)
    return s.threads["wow:" .. name:lower()]
end
local function echo(name, text) c.event("CHAT_MSG_WHISPER_INFORM", text, name) end
local function set(key, value) ui:SetOption(ns.fields[key],value) end
local function tick(seconds)
    clock = clock + seconds
    ui:CheckNotifications()
end
local function menu()
    local root = {}
    function root:CreateButton(label, fn)
        self[label] = fn or menu()
        return self[label]
    end
    return root
end
local function tools()
    local root = menu()
    ui:AlertMenu(root)
    return root["Notification tools"]
end

-- Reading through another control must update the toast without reopening
-- the main window. Repeated lines during cooldown should update silently.
set("toasts", true)
set("frequency", 5)
s:Set("sound", "tell")
local t = whisper(a,"Meet at the gate")
local toast = ui.toast
local sounds = #c.sounds
c.fire(toast, "OnUpdate", .05)
assert(toast._alpha > 0 and toast._alpha < 1)
c.hover = toast
local remaining = toast.remaining
c.fire(toast, "OnUpdate", 10)
assert(toast:IsShown() and toast.remaining == remaining and toast._alpha==1)
c.hover = nil
whisper(a,"Actually, the dock")
assert(toast.count == 2 and toast.detail:GetText() == "Actually, the dock")
assert(#c.sounds == sounds and toast.remaining == remaining)
c.click(toast.mark)
assert(not toast:IsShown() and s:Unread()==0 and not ui.frame:IsShown())
local second = whisper(b,"Hello")
assert(toast.thread==second and toast.count==1)
c.click(toast.mute)
assert(second.muted and second.unread==1 and not toast:IsShown() and not ui.frame:IsShown())
ui:ToggleMute(second)
set("frequency",0)
set("toastStack",2)
whisper(a,"First")
whisper(b,"Second")
assert(ui.toasts[1].thread==t and ui.toasts[2].thread==second)
c.fire(toast,"OnDragStart")
toast:ClearAllPoints()
toast:SetPoint("TOPLEFT",UIParent,"TOPLEFT",45,-237)
c.fire(toast,"OnDragStop")
assert(s.db.toastPosition.x==45 and s.db.toastPosition.y==-237)
ui:ShowNotifications()
c.click(ui.notices[1].action)
assert(not ui.toasts[2]:IsVisible() and toast:IsVisible())
c.click(ui.notices[1].action)
assert(not toast:IsVisible())
tools()["Reset notification position"]()
assert(not s.db.toastPosition and toast.kind=="test")
c.click(toast.dismiss)

-- A reply is explicitly directed at the clicked sender, without borrowing
-- another tab's unsent text. Late echoes never navigate or send again.
ui:Start(a)
ui.input:SetText("main draft")
c.click(ui.minimize)
whisper(b,"Reply to me")
c.click(toast.reply)
local box = ui.alertReply
assert(box.thread==second and box.input:HasFocus() and not ui.frame:IsShown())
box.input:SetText("fail")
c.click(box.send)
assert(box:IsVisible() and box.input:GetText()=="fail" and #sends==0)
box.input:SetText("ready")
assert(box.info:GetText()=="5 / 255")
whisper(a,"unrelated")
c.click(box.send)
assert(not box:IsVisible() and #sends==1 and sends[1].target==b and sends[1].text=="ready")
echo(b,"ready")
assert(not ui.frame:IsShown() and s.drafts[t.key]=="main draft")
ui:DismissAlerts()

-- Pending requests and ignored senders cannot become the reply target.
s:Favorite(t,true)
set("strangers","requests")
whisper(a,"known")
local request = whisper(stranger,"a request")
assert(request.request and request.retainedRequest and not request.tab and s.lastSender == t)
SlashCmdList.ITELL("reply")
assert(s.active==t and ui.input:HasFocus() and ui.input:GetText()=="main draft")
request.ignored = true
set("hideWhispers",true)
local args = {"ignored text", stranger, "", "", "", "", "", 0, 0, "", 310}
assert(not filters.CHAT_MSG_WHISPER(nil,"CHAT_MSG_WHISPER",unpack(args)))
c.event("CHAT_MSG_WHISPER",unpack(args))
c.event("CHAT_MSG_WHISPER",unpack(args))
assert(#request.lines==1 and s.lastSender==t and ns.stats.ignored==1 and ns.stats.repeats==1)
set("strangers","normal")
request.ignored = nil
ui:AcceptRequest(request)
assert(not request.request and request.tab and s.lastSender==request)
c.click(ui.minimize)

-- DND boundaries, schedule crossing midnight, activity policies and exceptions.
set("toastStack",1)
ui:SetDnd(900)
assert(ui:DndLabel():find("15:00"))
whisper(a,"muted by timed DND")
assert(not toast:IsVisible())
tick(899)
assert(ui:DndLabel():find("0:01"))
tick(1)
assert(not ui:DndLabel() and toast.heading:GetText():find("Unread during DND"))
ui:SetDnd(-1)
t.bypassDnd=true
whisper(a,"allowed")
assert(toast:IsVisible())
ui:DismissAlerts()
t.notify="silent"
whisper(a,"still silent")
assert(not toast:IsVisible())
t.notify,t.bypassDnd=nil,nil
ui:SetDnd(0)
set("quietHours",true)
hour=23
tick(1)
assert(ui:DndLabel():find("Quiet hours"))
hour=7
assert(ui:DndLabel())
hour=8
assert(not ui:DndLabel())
set("quietHours",false)
for _, v in ipairs({{"raid","dndRaid"},{"party","dndDungeon"},{"pvp","dndBattleground"}}) do
    set(v[2],true)
    area=v[1]
    c.event("PLAYER_ENTERING_WORLD")
    assert(ui:DndLabel())
    area="none"
    c.event("ZONE_CHANGED_NEW_AREA")
    assert(not ui:DndLabel())
end
-- Closing a favorite login leaves even that contact's stacked whisper unread.
set("toastStack",2)
set("favoriteOnline",true)
ui:FavoriteOnline(t)
assert(toast.kind=="online" and toast.detail:GetText()==a)
assert(toast.close and toast.close:IsVisible(), "favorite login needs a close button")
assert(select(4,toast.heading:GetPoint()) + toast.heading:GetWidth() <= select(4,toast.close:GetPoint()))
whisper(a,"Still here")
local other, unread = ui.toasts[2], t.unread
assert(other:IsVisible() and other.thread==t and not other.close:IsVisible())
c.click(toast.close)
assert(not toast:IsVisible() and other:IsVisible() and other.offset==0)
assert(not ui.frame:IsShown() and not t.muted and t.unread==unread and s.drafts[t.key]=="main draft")
set("toastStack",1)
ui:Remind(t,60)
assert(ui:ReminderLabel(t)=="1:00")
tick(60)
assert(toast.kind=="reminder" and not ui:ReminderLabel(t))
assert(not toast.close:IsVisible() and toast.heading:GetWidth()==other.heading:GetWidth())
ui:Remind(t,0)
tick(300)
assert(ui:ReminderLabel(t)=="After combat")
c.event("PLAYER_REGEN_ENABLED")
assert(toast.kind=="reminder" and not ui:ReminderLabel(t))
set("streamer",true)
ui:FavoriteOnline(t)
assert(not toast.detail:GetText():find(a,1,true) and not toast.reply:IsShown())
assert(toast.close:IsVisible())
assert(not tools()["Keyword alerts"])
set("streamer",false)
ui:ShowNotifications()
tools()["Keyword alerts"]["Add phrase"]()
ui.editor.box:SetText("Raid [now]")
c.click(ui.editor.save)
assert(#s.db.keywords==1)
local function rule()
    local group=tools()["Keyword alerts"]
    for title,value in pairs(group) do if title:find("Raid [now]",1,true) then return value end end
end
rule()["Highlight color"]()
ui.editor.box:SetText("#ace123")
c.click(ui.editor.save)
local color, phrase = ui:KeywordColor("RAID [now] please")
assert(color=="ACE123" and phrase=="Raid [now]")
assert(not ui:KeywordColor("|Hitem:Raid [now]|h[Map]|h"))
rule()["Whisper sound"]["Bell"]()
rule()["Bypass frequency limit"]()
set("frequency",30)
whisper(a,"Raid [now]")
whisper(a,"Raid [now]")
assert(c.sounds[#c.sounds]==12889 and c.sounds[#c.sounds-1]==12889)
rule()["Remove phrase"]()
assert(not ui:KeywordColor("raid [now]"))

-- Follow native sends only under the requested policy. Explicit draft recovery
-- preserves original privacy and never overwrites text or resubmits.
c.click(ui.minimize)
set("followChat","open")
echo(b,"background")
assert(not ui.frame:IsVisible())
ui:Start(a)
echo(b,"visible")
assert(s.active==second)
set("followChat","never")
echo(a,"another")
assert(s.active==second)
assert(ui:SendDraft(second,"unconfirmed",true))
local count=#sends
assert(not ui:CanRecover(second))
timers[#timers]()
ui.input:SetText("my current draft")
assert(not ui:RecoverSend(second) and ui.input:GetText()=="my current draft")
ui.input:SetText("")
second.split={}
assert(not ui:CanRecover(second))
second.split=nil
assert(ui:RecoverSend(second) and second.draftPrivate and ui.input:GetText()=="unconfirmed")
assert(#sends==count)
echo(b,"unconfirmed")
assert(not ui:CanRecover(second) and second.lines[#second.lines].private)
local stats=ns.StatsText()
assert(stats:find("Send failed") and stats:find("No echo yet") and not stats:find("raw private"))
assert(not stats:find(a,1,true) and not stats:find("unconfirmed"))
ui:Remind(t,60)
s:Delete(t)
assert(not ui:ReminderLabel(t))

-- Opening a follow-up toast for the same contact must not erase a quick
-- reply. Explicit privacy changes must still clear its contents.
set("frequency",0)
set("toastStack",2)
ui:DismissAlerts()
local person = whisper("Mira Vale","At the gate")
c.click(toast.reply)
box.input:SetText("Almost there")
whisper("Mira Vale","Can you see us?")
ui:TestNotification()
c.click(ui.toasts[2].dismiss)
assert(toast:IsVisible() and toast.thread==person)
c.click(toast)
assert(s.active==person and not toast:IsVisible())
assert(box:IsVisible() and box.thread==person and box.input:GetText()=="Almost there")
local function scrub(action)
    ui:OpenAlertReply(person)
    box.input:SetText("Keep private")
    action()
    assert(not box:IsVisible() and not box.thread and box.input:GetText()=="" and box.title:GetText()=="")
end
scrub(function() set("streamer",true) end)
set("streamer",false)
ui:ShowProfile(person)
scrub(function() c.click(ui.profile.ignore) end)
c.click(ui.profile.ignore)
scrub(function() s:Clear(person) end)
scrub(function() s:Delete(person) end)
print("alert tools: live counts, quick replies, stacking, DND, reminders, keywords, recovery and diagnostics passed")
