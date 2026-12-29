-- Run lua5.1 tools/icons.lua from the add-on folder. White masks take their
-- color from SetVertexColor in game. Sample each pixel on an 8 by 8 grid.
local white = {255,255,255}
local function render(name, sample)
    local file = assert(io.open("media/textures/" .. name .. ".tga", "wb"))
    -- Uncompressed true-color TGA, top-left origin, eight bits of alpha.
    file:write(string.char(0,0,2, 0,0,0,0,0, 0,0,0,0, 64,0,64,0,32,40))
    for y = 0, 63 do
        for x = 0, 63 do
            local count, r, g, b = 0, 0, 0, 0
            for j = 1, 15, 2 do
                for i = 1, 15, 2 do
                    local rgb = sample(x + i/16, y + j/16)
                    if rgb then
                        if rgb == true then rgb = white end
                        count, r, g, b = count + 1, r + rgb[1], g + rgb[2], b + rgb[3]
                    end
                end
            end
            if count == 0 then
                file:write(string.char(255,255,255,0))
            else
                file:write(string.char(b/count + .5, g/count + .5, r/count + .5, count * 255/64 + .5))
            end
        end
    end
    assert(file:close())
end

-- Distance to the nearest point along each segment gives round caps and joins.
local function stroke(...)
    local p = {...}
    return function(x, y)
        for i = 1, #p - 2, 2 do
            local a, b = x - p[i], y - p[i+1]
            local u, v = p[i+2] - p[i], p[i+3] - p[i+1]
            local t = math.max(0, math.min(1, (a*u + b*v)/(u*u + v*v)))
            a, b = a - t*u, b - t*v
            if a*a + b*b <= 2.65^2 then return true end
        end
    end
end

render("Round", function(x, y) return (x-32)^2 + (y-32)^2 <= 32^2 end)
render("Left",  stroke(43,9, 20,32, 43,55))
render("Right", stroke(21,9, 44,32, 21,55))
render("Down",  stroke(9,21, 32,44, 55,21))
render("Minus", stroke(8.5,32, 55.5,32))
local slash, backslash = stroke(9,55, 55,9), stroke(9,9, 55,55)
render("Close", function(x, y) return slash(x,y) or backslash(x,y) end)

-- Crossed blades for the raid and a forked banner for the guild.
local blade = stroke(54,54, 11,11, 9,9, 19,11, 46,38)
local guard = stroke(34,50, 50,34)
render("Raid", function(x,y)
    local function sword(a)
        if a+y<76 and math.abs(a-y)<7 and a>=10 and y>=10 then return true end
        return blade(a,y) or guard(a,y)
    end
    return sword(x) or sword(64-x)
end)

-- A portal with a four-point glint inside the arch.
local sill = stroke(6,55, 58,55)
render("Instance", function(x,y)
    local dx, dy = math.abs(x-32), math.abs(y-34)
    local radius = dx*dx + math.min(y-30,0)^2
    local arch = y<=55 and radius>=16^2 and radius<=24^2
    local glint = (dx/12)^.6+(dy/15)^.6<=1
    return arch or sill(x,y) or glint
end)

local banner = stroke(6,9, 58,9, 51,9, 51,55, 32,46, 13,55, 13,9)
render("Guild", function(x,y)
    return banner(x,y) or math.abs(x-32)/8+math.abs(y-28)/12<=1
end)

local shaft, head = stroke(32,16, 32,48), stroke(17,31, 32,16, 47,31)
render("Send", function(x, y) return shaft(x,y) or head(x,y) end)

render("Chat", function(x, y)
    local bubble = ((x-32)/29)^2 + ((y-29)/24)^2 <= 1
    local tail = y > 44 and x >= 14 - 0.048*(y-46)^2 and y <= 58 - 0.028*(x-8)^2
    local dx = math.min(math.abs(x-20), math.abs(x-32), math.abs(x-44))
    return (bubble or tail) and dx*dx + (y-29)^2 > 3.8^2
end)

local box = stroke(31,13, 16,13, 12,14, 9,17, 8,21, 8,48, 9,52, 12,55, 16,56,
    43,56, 47,55, 50,52, 51,48, 51,33)
render("Compose", function(x, y)
    local along, across = (x-y+18)/math.sqrt(2), math.abs(x+y-64)/math.sqrt(2)
    local pencil = across <= 5 and across <= 0.62*along and along < 35
    local cap = along >= 38 and math.max(0, along-41)^2 + across^2 <= 25
    return pencil or cap or box(x,y)
end)

local arrow = stroke(8.5,9.5, 13.5,23, 27,18.5)
local hands = stroke(34,19, 34,32, 43,38)
render("History", function(x, y)
    local arc = math.abs(math.sqrt((x-34)^2 + (y-32)^2) - 23) <= 2.65
    return (arc and (x >= 34 or y <= 22 or y >= 33)) or (x-11)^2 + (y-33)^2 <= 2.65^2
        or arrow(x,y) or hands(x,y)
end)

local rail = stroke(8.5,0, 55.5,0)
render("Options", function(x, y)
    for row = 0, 2 do
        local dy, dx = y - 12 - 20*row, x - (row == 1 and 42 or 22)
        if dy*dy + dx*dx <= 6.7^2 or rail(x,dy) then return true end
    end
end)

local handle = stroke(40,40, 55,55)
render("Find", function(x,y)
    return math.abs(math.sqrt((x-26)^2+(y-26)^2)-18) <= 2.65 or handle(x,y)
end)
local tab = stroke(16,9, 34,9, 38,10, 40,12, 41,16, 41,34, 40,38, 38,40, 34,41,
    16,41, 12,40, 10,38, 9,34, 9,16, 10,12, 12,10, 16,9)
render("Tabs", function(x,y)
    -- Hide the part of the rear square covered by the front one.
    return (x < 23 or y < 23) and tab(x,y) or tab(x-14,y-14)
end)
local bell = stroke(10,46, 14,39, 16,22, 18,16, 24,11, 32,9, 40,11, 46,16, 48,22,
    50,39, 54,46, 10,46)
local chime = stroke(26,53, 29,56, 35,56, 38,53)
render("Bell", function(x,y) return bell(x,y) or chime(x,y) end)
local diagonal, corner = stroke(9,55, 55,9), stroke(33,55, 55,33)
render("Grip", function(x,y) return diagonal(x,y) or corner(x,y) end)
local mute = stroke(10,25, 19,25, 32,14, 32,50, 19,39, 10,39, 10,25)
local strike, cross = stroke(41,25, 55,39), stroke(41,39, 55,25)
render("Muted", function(x,y) return mute(x,y) or strike(x,y) or cross(x,y) end)
local pin = stroke(11,39, 39,11, 53,25, 25,53, 11,39)
local needle = stroke(18,46, 7,57)
render("Pin", function(x,y) return pin(x,y) or needle(x,y) end)

-- Settings navigation and inline controls. Combine the same rounded strokes
-- as the toolbar icons so they stay legible at 14–18 units.
local function glyph(name, ...)
    local parts = {...}
    render(name, function(x,y)
        for _, part in ipairs(parts) do if part(x,y) then return true end end
    end)
end
local function dots(radius, ...)
    local centers = {...}
    return function(x,y)
        for i=1,#centers,2 do
            if (x-centers[i])^2+(y-centers[i+1])^2 <= radius^2 then return true end
        end
    end
end

glyph("Folder", stroke(7,15, 10,12, 25,12, 32,19, 54,19, 57,22, 57,49, 54,52, 10,52, 7,49, 7,15),
    stroke(7,25, 57,25))
glyph("Filter", stroke(7,15,57,15), stroke(15,32,49,32), stroke(25,49,39,49))
glyph("Envelope", stroke(7,15,57,15,57,49,7,49,7,15), stroke(7,17,32,35,57,17))
glyph("Palette",
    stroke(32,5, 39,6, 46,9, 52,14, 57,21, 59,29, 58,34, 55,38, 50,40, 40,40,
        36,42, 34,46, 37,52, 37,55, 35,58, 32,59, 25,58, 18,55, 12,50, 7,43,
        5,35, 6,26, 9,19, 14,13, 22,7, 32,5),
    dots(4, 16,28, 26,18, 39,19, 48,29))
glyph("Layout",
    stroke(13,11, 51,11, 55,12, 56,16, 56,48, 55,52, 51,53, 13,53, 9,52, 8,48, 8,16, 9,12, 13,11),
    stroke(24,11, 24,53))
glyph("SettingsChat",
    stroke(55,30, 54,37, 51,43, 46,49, 39,53, 31,54, 25,53, 20,51, 8,56, 11,44, 8,37,
        7,30, 9,22, 14,15, 21,10, 30,7, 39,8, 46,12, 52,19, 55,26, 55,30),
    dots(3, 21,31, 31,31, 41,31))
glyph("Contacts",
    function(x,y) return math.abs(math.sqrt((x-25)^2+(y-21)^2)-10.6) <= 2.65 end,
    stroke(5,53, 6,46, 10,41, 16,38, 34,38, 40,41, 44,46, 45,53),
    stroke(45,12, 50,15, 52,21, 50,27, 45,31), stroke(51,39, 56,43, 58,48, 58,53))
glyph("Shield", stroke(32,5, 56,16, 56,29, 54,37, 49,45, 42,52, 32,58, 22,52, 15,45, 10,37, 8,29, 8,16, 32,5),
    stroke(23,31, 30,38, 42,25))
glyph("Plug", stroke(37,8, 37,19), stroke(51,8, 51,19), stroke(29,19, 59,19),
    stroke(32,19, 32,28, 34,34, 38,38, 44,40, 50,38, 54,34, 56,28, 56,19),
    stroke(44,40, 44,45, 42,51, 38,55, 33,56, 27,55, 23,51, 22,45, 22,31,
        20,26, 15,24, 10,26, 7,31, 7,35))
glyph("Profiles", stroke(32,5, 5,19, 32,32, 59,19, 32,5),
    stroke(5,32, 32,45, 59,32), stroke(5,45, 32,59, 59,45))
glyph("Sparkles",
    stroke(28,8, 31,19, 34,24, 39,27, 51,31, 39,34, 34,37, 31,42, 28,54,
        25,42, 22,37, 17,34, 5,31, 17,27, 22,24, 25,19, 28,8),
    stroke(51,5, 51,16), stroke(45,11, 56,11), stroke(53,45, 53,56), stroke(48,51, 59,51))
glyph("Reset", stroke(9,12, 9,27, 24,27),
    stroke(9,27, 13,18, 20,12, 28,9, 36,9, 44,12, 51,18, 55,26, 55,36,
        52,44, 46,51, 37,55, 28,55, 20,52, 13,45))
render("Check", stroke(11,32, 24,45, 53,16))
render("More", dots(5.4, 14,32, 32,32, 50,32))

-- Reactions carry their own colors, even when the game font has no emoji.
local function gradient(top, bottom)
    local colors = {}
    for y = 0, 63 do
        colors[y] = {}
        for i = 1, 3 do colors[y][i] = top[i] + (bottom[i]-top[i]) * y/63 end
    end
    return function(y) return colors[math.floor(y)] end
end

-- Closed quadratic curves. Each segment gives a control point and an end point.
local function shape(x, y, ...)
    local points, edges = {...}, {}
    for i = 1, #points, 4 do
        local a, b, u, v, c, d = x, y, unpack(points, i, i+3)
        for j = 1, 12 do
            local t, s = j/12, 1-j/12
            local nx, ny = a*s*s + 2*u*s*t + c*t*t, b*s*s + 2*v*s*t + d*t*t
            if ny ~= y then
                edges[#edges+1] = {math.min(y,ny), math.max(y,ny), x, y, (nx-x)/(ny-y)}
            end
            x, y = nx, ny
        end
    end
    return function(px, py)
        local inside = false
        for _, e in ipairs(edges) do
            if e[1] <= py and py < e[2] and px < e[3] + (py-e[4])*e[5] then inside = not inside end
        end
        return inside
    end
end

local berry = gradient({255,102,142}, {220,0,52})
local gleam = stroke(11,22, 13,17, 18,14)
local shine = {255,194,204}
render("ReactionLove", function(x,y)
    local dx = math.abs(x-32)
    if gleam(x,y) then return shine end
    if y < 23 then return (dx-14)^2 + (y-23)^2 < 16^2 and berry(y) end
    if dx < 30*(1-((y-23)/35)^1.65) then return berry(y) end
end)

local gold = gradient({255,244,104}, {255,156,20})
local cuff = gradient({114,233,255}, {16,106,245})
local hand = shape(20,27, 30,21, 32,7, 33,1, 39,4, 46,8, 40,24,
    48,24, 55,24, 64,24, 59,34, 63,39, 57,43, 59,48, 54,51, 55,58, 47,58,
    30,58, 20,55, 20,40, 20,27)
local function thumb(x,y)
    if math.max(0, math.abs(x-10)-3)^2 + math.max(0, math.abs(y-42)-12)^2 <= 3^2 then
        return (x-10)^2+(y-51)^2 < 2.5^2 and white or cuff(y)
    end
    if hand(x,y) then return gold(y) end
end
render("ReactionLike", thumb)
render("ReactionDislike", function(x,y) return thumb(64-x,64-y) end)

local ink, tongue = {67,35,31}, {255,88,112}
local water = gradient({117,244,255}, {0,140,255})
local function tear(x,y)
    return x^2 + (y-11)^2 < 7^2 or y > 0 and y < 6.55 and math.abs(x) < y*.825
end
local eyes = stroke(18,18, 25,24, 15,27)
render("ReactionLaugh", function(x,y)
    local dx = math.abs(x-32)
    if tear(dx-20-.30*(y-29),y-29) then return water(y) end
    if eyes(32-dx,y) then return ink end
    if dx < 21 and y >= 35 - .01*dx^2 and y <= 54 - .05*dx^2 then
        if y < 41 - .01*dx^2 then return white end
        return y > 46 + .025*dx^2 and tongue or ink
    end
    if dx^2 + (y-32)^2 < 29^2 then return gold(y) end
end)
render("ReactionWow", function(x,y)
    local dx = math.abs(x-32)
    if (dx-11)^2/21 + (y-23)^2/40 < 1 or dx^2/58 + (y-44)^2/110 < 1 then return ink end
    if dx^2 + (y-32)^2 < 29^2 then return gold(y) end
end)
local brow = stroke(14,20, 20,18, 24,14)
render("ReactionSad", function(x,y)
    local dx = math.abs(x-32)
    if tear(x-52,y-29) then return water(y) end
    if brow(32-dx,y) or (dx-11)^2/18 + (y-30)^2/28 < 1 then return ink end
    if dx < 11 and math.abs(y-44-.05*dx^2) < 2.6 then return ink end
    if dx^2 + (y-32)^2 < 29^2 then return gold(y) end
end)

local flame = shape(25,2, 41,9, 44,27, 49,23, 48,15, 72,52, 39,61,
    22,65, 11,51, 3,40, 16,19, 15,27, 20,30, 29,18, 25,2)
local core = shape(34,25, 39,30, 43,41, 51,58, 32,62, 15,58, 21,40,
    23,45, 26,46, 34,37, 34,25)
local lava = gradient({255,153,40}, {252,38,28})
render("ReactionFire", function(x,y)
    if core(x,y) then return gold(64-y) end
    if flame(x,y) then return lava(y) end
end)

local eggplant = shape(10,18, 13,8, 25,11, 43,14, 57,32, 67,46, 55,57,
    44,67, 31,57, 24,52, 21,40, 18,29, 10,18)
local leaves = shape(10,11, 8,7, 3,6, 1,2, 7,2, 14,3, 17,9,
    25,4, 34,12, 26,12, 23,16, 28,20, 28,27, 22,22, 16,22,
    13,25, 12,32, 4,25, 7,17, 5,15, 2,15, 5,11, 10,11)
local gloss = shape(30,17, 43,21, 51,33, 53,39, 47,37, 39,26, 30,17)
local violet = gradient({202,119,255}, {102,40,186})
local green = gradient({177,240,78}, {15,128,39})
local lilac = {232,185,255}
render("ReactionEggplant", function(x,y)
    if leaves(x,y) then return green(y*2) end
    if gloss(x,y) then return lilac end
    if eggplant(x,y) then return violet(y) end
end)
