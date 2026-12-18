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
