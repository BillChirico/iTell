-- lua5.1 tools/preview.lua [existing output directory]
-- Render the real UI's mock widget tree at double resolution. Run from the
-- checkout with rsvg-convert, ffmpeg, base64 and Open Sans installed.
local destination = arg[1] or "docs/listing"
local function quote(value)
    return "'" .. value:gsub("'", "'\\''") .. "'"
end

local function xml(text)
    return text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
end

local function color(rgb)
    if not rgb then return "#ffffff" end
    return ("#%02x%02x%02x"):format(rgb[1]*255+.5, rgb[2]*255+.5, rgb[3]*255+.5)
end

-- Decode the bundled TGA icons as white masks, then apply each widget's tint
-- in SVG. Keep the listing logo and reactions in their original colors.
local assets = {}
local function image(name)
    if not assets[name] then
        assert(name:match("^%w+$"))
        local cmd = name == "Logo" and "base64 -w0 media/Logo.png"
            or "ffmpeg -nostdin -v error -i media/textures/" .. name .. ".tga -f image2pipe -c:v png - | base64 -w0"
        local file = assert(io.popen(cmd))
        local data = file:read("*a")
        file:close()
        assert(data:sub(1,8) == "iVBORw0K", "Cannot load icon " .. name)
        assets[name] = "data:image/png;base64," .. data
    end
    return assets[name]
end

local function anchor(point, w, h)
    local x = point:find("LEFT") and 0 or point:find("RIGHT") and w or w/2
    local y = point:find("TOP") and 0 or point:find("BOTTOM") and h or h/2
    return x, y
end

local function position(obj)
    if obj.x then return obj.x, obj.y end
    local parent = obj:GetParent()
    if parent._child == obj then
        obj.x, obj.y = parent.x, parent.y - parent:GetVerticalScroll()
    else
        local point, relative, target, dx, dy = obj:GetPoint(#obj._points)
        relative = relative or parent
        local x, y = position(relative)
        local u, v = anchor(point or "TOPLEFT", obj:GetWidth(), obj:GetHeight())
        local a, b = anchor(target or "TOPLEFT", relative:GetWidth(), relative:GetHeight())
        obj.x, obj.y = x+a-u+(dx or 0), y+b-v-(dy or 0)
    end
    return obj.x, obj.y
end

local layers = {BACKGROUND=1, BORDER=2, ARTWORK=3, OVERLAY=4}
local function linkTree(client)
    for i, obj in ipairs(client.objects) do
        local p = obj:GetParent()
        if p and obj._layer ~= "HIGHLIGHT" and obj:IsVisible() and not obj.skip then
            obj.order = (layers[obj._layer] or 5)*100000+i
            -- The add-on puts sidebar avatars at the row's frame level,
            -- below the badge, typing and flag frames.
            if p.avatar==obj and p.overlay then obj.order=499999 end
            p.children = p.children or {}
            p.children[#p.children+1] = obj
        end
    end
    for _, obj in ipairs(client.objects) do
        if obj.children then table.sort(obj.children, function(a,b) return a.order < b.order end) end
    end
end

local function render(name, view, other)
    local ui, withToasts = view.ui, name=="notifications"
    local elements, masks, clips = {}, {}, 0
    local function draw(fmt, ...)
        elements[#elements+1] = fmt:format(...)
    end
    local function rect(x,y,w,h,r,fill,alpha)
        draw('<rect x="%g" y="%g" width="%g" height="%g" rx="%g" fill="%s" opacity="%g"/>',
            x,y,w,h,r,fill,alpha or 1)
    end
    local function icon(obj,x,y,w,h)
        local key = assert(obj._path:match("(%w+)%.tga$"), obj._path)
        if key == "Landscape" then
            draw('<image x="%g" y="%g" width="%g" height="%g" preserveAspectRatio="none" xlink:href="%s"/>',
                x,y,w,h,image(key))
        elseif key == "Logo" or key:match("^Reaction") then
            draw('<image x="%g" y="%g" width="%g" height="%g" xlink:href="%s"/>', x,y,w,h,image(key))
        elseif key == "Round" then
            rect(x,y,w,h,w/2,color(obj._color))
        else
            if not masks[key] then
                masks[key] = true
                draw('<defs><mask id="icon%s" maskUnits="userSpaceOnUse" x="0" y="0" width="64" height="64">' ..
                    '<image width="64" height="64" xlink:href="%s"/></mask></defs>',key,image(key))
            end
            draw('<g transform="translate(%g %g) scale(%g %g)"><rect width="64" height="64" fill="%s" mask="url(#icon%s)"/></g>',
                x,y,w/64,h/64,color(obj._color),key)
        end
    end
    local function text(obj,x,y,w,h)
        local value = obj:GetText()
        if value == "" then return end
        local path, size = obj:GetFont()
        local align = obj._justifyH or "LEFT"
        if obj._kind == "EditBox" then x=x+(obj._insets and obj._insets[1] or 14) end
        if align == "RIGHT" then x=x+w elseif align == "CENTER" then x=x+w/2 end
        local at = align == "RIGHT" and "end" or align == "CENTER" and "middle" or "start"
        local family = path:find("Liberation") and "Liberation Sans" or "Open Sans"
        local weight = path:find("SemiBold") and 600 or 400
        value = xml(value):gsub("|c%x%x(%x%x%x%x%x%x)", '<tspan fill="#%1">'):gsub("|r","</tspan>")
        if obj:HasFocus() then value = value .. '<tspan fill="#b8ccff">│</tspan>' end
        draw('<text x="%g" y="%g" font-family="%s" font-weight="%d" font-size="%g" text-anchor="%s" fill="%s" xml:space="preserve">%s</text>',
            x,y+h/2+size*.345,family,weight,size,at,color(obj._textColor),value)
    end
    local function paint(obj)
        local x,y = position(obj)
        local w,h = obj:GetWidth(),obj:GetHeight()
        if obj._kind == "Texture" then
            local shape, rgba = obj.shape, obj._color
            if shape then
                local p = shape.parts
                rect(shape.parent.x+shape.x,shape.parent.y+shape.y,p[1]:GetWidth()+2*shape.radius,
                    p[1]:GetHeight(),shape.radius,color(rgba),(rgba[4] or 1)*(obj._alpha or 1))
            elseif obj._path then icon(obj,x,y,w,h)
            elseif rgba then rect(x,y,w,h,0,color(rgba),rgba[4]) end
            return
        end
        if obj._kind == "FontString" then text(obj,x,y,w,h) return end
        if obj._child then
            clips = clips+1
            draw('<clipPath id="view%d"><rect x="%g" y="%g" width="%g" height="%g"/></clipPath><g clip-path="url(#view%d)">',
                clips,x,y,w,h,clips)
        end
        local fade = obj._kind == "Button" and obj._alpha and obj._alpha < 1
        if fade then draw('<g opacity="%g">', obj._alpha) end
        for _, child in ipairs(obj.children or {}) do paint(child) end
        if fade then draw("</g>") end
        if obj._kind == "EditBox" then text(obj,x,y,w,h) end
        if obj._child then draw("</g>") end
    end

    linkTree(view.client)
    local frame = ui.frame
    local width = frame:GetWidth() + 104 + (withToasts and 324 or 0)
    local height = frame:GetHeight() + 92
    if other then
        linkTree(other.client)
        width = width + 24 + other.ui.frame:GetWidth()
        height = height + 34
    end
    draw('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="%d" height="%d" viewBox="0 0 %d %d">',
        width*2,height*2,width,height)
    draw([[<defs>
        <linearGradient id="sky" x2="0" y2="1">
          <stop stop-color="#172336"/><stop offset=".66" stop-color="#425571"/><stop offset="1" stop-color="#263750"/>
        </linearGradient>
        <radialGradient id="glow" cx=".23" cy=".51" r=".82">
          <stop stop-color="#%s" stop-opacity=".44"/><stop offset="1" stop-color="#%s" stop-opacity="0"/>
        </radialGradient>
        <filter id="shadow" x="-.3" y="-.5" width="1.6" height="2">
          <feGaussianBlur stdDeviation="11"/>
        </filter>
        <clipPath id="backdrop"><rect width="%d" height="%d" rx="18"/></clipPath>
    </defs><g clip-path="url(#backdrop)">]],ui:Hex("accent"),ui:Hex("accent"),width,height)
    rect(0,0,width,height,0,"url(#sky)")
    rect(0,0,width,height,0,"url(#glow)")
    -- A quiet, deterministic night sky frames the controls.
    for i = 1, 275 do
        local x, y = (i * 257.3) % width, (i * i * 89.7) % (height*.8)
        draw('<circle cx="%g" cy="%g" r="%g" fill="#ffffff" opacity="%g"/>',x,y,.28+(i%7)*.07,.24+.075*(i%6))
    end
    for i, fill in ipairs({"#283c55","#192a41","#101d30"}) do
        local ridge = {}
        for x = 0,width+12,12 do
            local y = height - (4-i)*27 + 15*math.sin(i+x/80)+6*math.sin(x/27+i)+5*math.cos(x/5)
            ridge[#ridge+1] = ("L %g %g"):format(x,y)
        end
        draw('<path d="M 0 %g %s L %g %g Z" fill="%s"/>',height,table.concat(ridge," "),width,height,fill)
    end
    draw("</g>")
    local function card(obj,x,y,r)
        obj.x, obj.y = x,y
        draw('<g filter="url(#shadow)">')
        rect(x,y+6,obj:GetWidth(),obj:GetHeight(),r,"#020814",.62)
        draw('</g>')
        rect(x-1,y-1,obj:GetWidth()+2,obj:GetHeight()+2,r+1,"#d2e2ff",.15)
        paint(obj)
    end
    if other then
        local x = 52
        for _, screen in ipairs({view,other}) do
            local window = screen.ui.frame
            card(window,x,80,17)
            draw('<text x="%g" y="57" font-family="Open Sans" font-weight="600" font-size="20" text-anchor="middle" fill="white">%s</text>',
                x+window:GetWidth()/2, xml(screen.title))
            x = x+window:GetWidth()+24
        end
    else
        card(frame,52,46,17)
    end
    if withToasts then
        for i,b in ipairs(ui.toasts) do
            if b:IsShown() then card(b,52+frame:GetWidth()+24,46+41+(i-1)*110,9) end
        end
    end
    draw("</svg>")
    local output = destination .. "/" .. name .. ".png"
    local process = assert(io.popen("rsvg-convert --output " .. quote(output), "w"))
    assert(process:write(table.concat(elements,"\n")))
    assert(process:close())
    local file = assert(io.open(output,"rb"))
    assert(file:read(8) == "\137PNG\r\n\26\n")
    file:close()
    print(output)
end

-- The fixtures use only the add-on's public UI and storage paths. The mock
-- has no game account or saved data. Pin local time for repeatable labels.
local function screen(theme, setup, title)
    local client = dofile("tests/client.lua")
    local now = os.time({year=2026,month=12,day=16,hour=20,min=43,sec=0})
    time = function(t) return t and os.time(t) or now end
    date = function(fmt,t) return os.date(fmt,t or now) end
    C_FriendList, C_BattleNet, BNGetNumFriends, RAID_CLASS_COLORS = nil, nil, nil, nil
    -- Use the compact tab layout for the narrow previews.
    iTellDB = {options={theme=theme,opacity=100,motion=false,layout="tabs"}}
    local ns = client.load()
    -- Show the normal workspace after reading this release's notes.
    iTellLastSeenVersion = ns.changelog[1].version
    -- The real client uses seven textured regions per rounded rectangle.
    -- Preserve its current sizing, radius and tint as one SVG shape.
    local round = ns.UI.Round
    ns.UI.Round = function(...)
        local shape = round(...)
        shape.parts[1].shape = shape
        for i = 2,7 do shape.parts[i].skip=true end
        return shape
    end
    client.event("ADDON_LOADED", "iTell")
    local ui,s = ns.ui, ns.store
    local function add(who, value, out, minutes)
        local tag = who:match("#%d+$") and who
        local peer = tag and {name=tag:match("^[^#]+"), tag=tag, key="bn:"..tag:lower()} or assert(ns.Character(who))
        local thread = s:Add(peer,value,out or false,{at=now-(minutes or 0)*60})
        thread.unread = 0
        return thread
    end
    setup(ui,s,client,add,ns)
    return {client=client,ui=ui,title=title}
end

local function scene(name, theme, setup)
    render(name,screen(theme,setup))
end

local function voyage(ui, s, c, add)
    local t = add("Mira Vale","Did we miss the boat?",false,2)
    add(t.name,"Just barely. I can still see it.",true,2)
    add(t.name,"Where are you?",false,1)
    add(t.name,"On the dock. Look for the bear.",true,1)
    add(t.name,"There are three bears.")
    t.lines[2].theirs, t.lines[5].mine = 6, 4
    s:Pin(t,true)
    add("Pipfin#2481","We saved you a spot.").unread = 1
    add("Rowan Moss","Need a portal?").unread = 1
    ui:ShowThread(t,true)
    ui.input:SetText("I'm the one dancing.")
end

scene("whispers", "iMessage Blue", voyage)

-- Mirror the same four confirmed whispers. Only Finn's screen has the draft.
local function exchange(finn)
    return function(ui,s,c,add,ns)
        local who = finn and "Mira Vale" or "Finn Hollow"
        local t = add(who,"The mount finally dropped!",not finn,2)
        add(who,"How many runs?",finn,1)
        add(who,"Only one.",not finn)
        add(who,"This year.",not finn)
        local finnBadge = finn and "mine" or "theirs"
        local miraBadge = finn and "theirs" or "mine"
        t.lines[1][finnBadge] = 1 -- Finn loves the news.
        t.lines[4][finnBadge], t.lines[4][miraBadge] = 4, 6 -- Finn laughs, Mira is sad.
        ns.IsTyping = function(thread) return not finn and thread == t end
        ui:ShowThread(t,finn)
        if finn then ui.input:SetText("How many last year?") end
    end
end
render("shared-whispers", screen("iMessage Blue",exchange(true),"Finn’s screen"),
    screen("Orchid",exchange(false),"Mira’s screen"))

scene("integration", "Lagoon", function(ui,s)
    s.db.size = {w=740,h=450}
    ui:ApplyLook()
    s.db.optionPages = {window="WoW integration/Whispers"}
    s:Set("shareTyping",false)
    ui:ShowOptions()
    assert(ui.opts.showTyping and not ui.opts.shareTyping and ui.opts.reactions)
end)

scene("new-whisper", "Lagoon", function(ui, s, c)
    local friends = {
        {"Finn Hollow","Rogue","Westfall"}, {"Mira Vale","Druid","Ratchet"},
        {"Rowan Moss","Mage","Ironforge"}, {"Sable Dawn","Priest","Stormwind"}, {"Wren Ash","Hunter","Duskwood"},
    }
    C_FriendList = {
        GetNumFriends=function() return #friends end,
        GetFriendInfoByIndex=function(i)
            local f = friends[i]
            return {name=f[1], className=f[2], area=f[3], level=32+i, connected=true, afk=i==3, dnd=i==4}
        end,
    }
    ui:NewChat(true)
    c.click(ui.sources.Friends)
end)
scene("appearance", "iMessage Blue", function(ui,s)
    s.db.size = {w=740,h=550}
    s:Set("opacity",95)
    s:Set("layout","sidebar")
    s:Set("motion",true)
    ui:ApplyLook()
    ui:ShowOptions()
end)
scene("history", "Ember", function(ui,s,c,add)
    add("Sable Dawn","Which boat goes to Auberdine?",false,5800)
    add("Pipfin#2481","The boat is almost here.",false,3400)
    add("Rowan Moss","Did you catch the boat?",false,1700)
    add("Mira Vale","Did we miss the boat?",false,9)
    add("Finn Hollow","Next boat leaves in a minute.",false,5)
    add("Finn Hollow","Meet me on the boat to Booty Bay.",false,2)
    ui:ShowHistory()
    ui.search:SetText("boat")
end)
local function sidebar(ui,s,c,add,ns)
    local friends = {
        {name="Mira Vale", connected=true, className="Druid", classTag="DRUID", level=19, area="Westfall"},
        {name="Rowan Moss", connected=true, className="Mage", area="Ironforge"},
        {name="Finn Hollow", connected=true, className="Rogue", afk=true},
        {name="Sable Dawn", connected=true, className="Priest", dnd=true},
    }
    C_FriendList = {
        GetNumFriends=function() return #friends end,
        GetFriendInfoByIndex=function(i) return friends[i] end,
    }
    local account = {bnetAccountID=17, battleTag="Pipfin#2481",
        gameAccountInfo={clientProgram="WoW", isOnline=true, className="Paladin"}}
    function BNGetNumFriends() return 1 end
    C_BattleNet = {
        GetFriendAccountInfo=function(i) if i==1 then return account end end,
        GetAccountInfoByID=function(id) if id==account.bnetAccountID then return account end end,
    }
    RAID_CLASS_COLORS = {
        DRUID={r=1,g=.49,b=.04}, MAGE={r=.25,g=.78,b=.92}, PALADIN={r=.96,g=.55,b=.73},
        PRIEST={r=1,g=1,b=1}, ROGUE={r=1,g=.96,b=.41},
    }
    c.event("PLAYER_LOGIN")
    s.db.size = {w=760,h=496}
    s:Set("layout","sidebar")
    s:Set("sidebarWidth",240)
    s:Set("avatarMode","initials")
    s:Set("classColor",true)
    ui:ApplyLook()
    local room = assert(s:OpenGroup("group:4-12","Deadmines",{
        owner="Mira Vale", revision=2,
        members={["wow:mira vale"]="Mira Vale", ["wow:finn hollow"]="Finn Hollow"},
    }))
    for i,msg in ipairs({"At the entrance.", "We have a healer.", "Ready to go?"}) do
        s:Add(room,msg,false,{author="Mira Vale",messageID="2-"..i})
    end
    s:Pin(room,true)
    add("Sable Dawn","On my way!",false,18)
    add("Finn Hollow","Good luck in there.",false,8)
    local t = add("Mira Vale","Ready for the Deadmines?",false,2)
    add(t.name,"Nearly. Who's healing?",true,2)
    add(t.name,"Pipfin is. Can you tank?",false,1)
    add(t.name,"Sure, I'll grab my shield.",true,1)
    t.lines[#t.lines].theirs = 1 -- Mira reacts with a heart.
    add(t.name,"Meet us in Moonbrook.")
    add(t.name,"Where exactly?",true)
    add(t.name,"By the meeting stone.")
    s:Pin(t,true)
    local favorite = add(account.battleTag,"We saved you a spot.")
    s:Favorite(favorite,true)
    favorite.unread = 1
    local other = add("Rowan Moss","Need a portal?")
    other.unread = 1
    ns.IsTyping = function(thread) return thread == t or thread == other end
    ui:ShowThread(t,true)
    ui.input:SetText("On my way now.")
end
scene("sidebar", "Midnight", sidebar)
scene("slim-rail", "Midnight", function(ui,s,c,add,ns)
    sidebar(ui,s,c,add,ns)
    c.click(ui.sidebarToggle)
end)
scene("notifications", "Emerald", function(ui,s,c)
    s:Set("toasts",true)
    s:Set("toastStack",3)
    ui:ShowNotifications()
    s:Set("strangers","requests")
    c.event("CHAT_MSG_WHISPER","Hello","Briar Moon")
    s:Set("strangers","normal")
    c.event("CHAT_MSG_WHISPER","Are you still in town?","Sable Dawn")
    c.event("CHAT_MSG_WHISPER","Room for one more?","Rowan Moss")
    c.event("CHAT_MSG_WHISPER","Heading to the harbor now.","Finn Hollow")
    c.event("CHAT_MSG_WHISPER","Want me to wait?","Finn Hollow")
    c.event("CHAT_MSG_WHISPER","I found our boat!","Mira Vale")
end)
