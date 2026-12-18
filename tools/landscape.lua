-- Run lua5.1 tools/landscape.lua with rsvg-convert and FFmpeg installed.
-- The settings preview uses a single full-color texture behind the live rows.
local svg = {}
local function draw(fmt, ...)
    svg[#svg+1] = fmt:format(...)
end

-- Keep the stars, pine silhouettes and lit windows in the same places
-- across Lua versions, independently of the platform's math.random.
local seed = 2142
local function random()
    seed = (seed * 16807) % 2147483647
    return seed / 2147483647
end

local function pines(count, ground, offset, low, high, color)
    draw('<g fill="%s">', color)
    for i=0,count-1 do
        local x = math.floor((i+random())*510/count)-5
        local y = ground(x)+random()*offset
        local h = math.floor(low+(high-low)*random())
        local w = h*(.15+.095*random())
        local water = x>98 and x<222 and y>102 or x>68 and x<=98 and y>108 and y<124
            or x>220 and x<277 and y>105 and y<119
        if not water then
            draw('<use xlink:href="#pine" transform="translate(%d %.1f) scale(%.2f %.2f)"/>',x,y,w/10,h/50)
        end
    end
    draw('</g>')
end

local function tower(x,y,w,h,roof,flag)
    draw('<g transform="translate(%d %d)">',x,y)
    draw('<path fill="#18214b" d="M0 0h%dv%dH0Z"/>',w,h)
    draw('<path fill="#111940" d="M-2 0L%g %g %g %g %g %g %d 0Z"/>',
        w*.35,-roof*.63,w*.5,-roof,w*.67,-roof*.6,w+2)
    draw('<path fill="#343264" d="M0 0h%gv%dH0z"/>',w*.38,h)
    for i=1,math.min(3,math.floor((h-2)/6)) do
        draw('<rect fill="#ffd99c" x="2" y="%d" width="1.25" height="2.8"/>',6*i-3)
    end
    if flag then
        draw('<path stroke="#101b44" stroke-width=".9" d="M%g %gv-8"/>',w/2,2-roof)
        draw('<path fill="#f1a6ba" d="M%g %gq5-2 10 1l-6 .5-4 2z"/>',w/2,-roof-6)
    end
    draw('</g>')
end

draw([[
<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink"
     width="512" height="128" viewBox="0 0 500 130" preserveAspectRatio="xMidYMid slice">
<defs>
  <clipPath id="corners"><rect y="2.5" width="500" height="125" rx="12"/></clipPath>
  <linearGradient id="sky" x2="0" y2="1">
    <stop stop-color="#142459"/><stop offset=".4" stop-color="#4855a9"/>
    <stop offset=".68" stop-color="#9f77be"/><stop offset="1" stop-color="#fdaf9d"/>
  </linearGradient>
  <radialGradient id="haze" cx=".32" cy=".75" r=".62">
    <stop stop-color="#ffc99a"/><stop offset=".19" stop-color="#ed93b1" stop-opacity=".87"/>
    <stop offset=".52" stop-color="#ad6bcc" stop-opacity=".42"/><stop offset="1" stop-color="#7957ec" stop-opacity="0"/>
  </radialGradient>
  <radialGradient id="glow">
    <stop stop-color="#c7edff" stop-opacity=".57"/><stop offset="1" stop-color="#a0c1ff" stop-opacity="0"/>
  </radialGradient>
  <linearGradient id="stream" x2="1" y2="0">
    <stop stop-color="#52579d"/><stop offset=".42" stop-color="#ef9fbd"/>
    <stop offset=".79" stop-color="#8a85cd"/><stop offset="1" stop-color="#5758a6"/>
  </linearGradient>
  <path id="pine" d="M-1 0V-5L-10-4-6-8-10-8-6-12-8-11-4-16-8-14-5-18-7-17-4-21-7-19-3-26-6-25-2-33-4-32-2-38-3-37
       0-50 3-37 2-38 4-31 2-33 6-24 3-26 7-18 4-20 9-12 5-14 10-7 6-8 10-4 1-5 1 0Z"/>
</defs>
<g clip-path="url(#corners)">
<rect width="500" height="130" fill="url(#sky)"/>
<rect width="500" height="130" fill="url(#haze)"/>
]])
for i=1,138 do
    draw('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="#f7f4ff" opacity="%.2f"/>',
        random()*500,random()*76,.22+random()*.53,.3+random()*.7)
end
for _, pos in ipairs({{48,17},{221,19},{293,29},{381,13},{452,24},{256,48},{103,60}}) do
    draw('<path fill="#f3f2ff" opacity=".92" d="M%d %dm0-2.6.5 2 1.8.6-1.8.4-.5 2.3-.5-2.3-1.9-.4 1.9-.6Z"/>',unpack(pos))
end
draw([[
<circle cx="340" cy="29" r="43" fill="url(#glow)"/>
<path fill="#fff7de" d="M343 17.8a11.7 11.7 0 1 0 7.7 16.5 10.6 10.6 0 0 1-7.7-16.5"/>
<path fill="#d4adf8" opacity=".19" d="M190 60l73-9 20 2 50-3-55 6-10-1-32 5zM356 43l42-6 8 1 61-4-74 8zM0 42l90 7 54-9 48 6-37 1-24 6-37 2z"/>
<path fill="#ffdbdb" opacity=".35" d="M92 76l42-6 48 2 40-2-30 5zM127 83l52-1 25-2-34 6zM227 66l78-4-51 6z"/>
<path fill="#786cb7" d="M0 64L28 46 59 68 82 64 108 76 126 75 149 87 165 81 177 85 203 73 212 74 234 57 244 60 259 50 284 68 293 67 320 78 353 65 373 67 404 49 454 66 500 37V130H0Z"/>
<path fill="#ddafe0" opacity=".56" d="M207 77l27-20 10 3 15-10 12 12-14-7-5 10-5-3-11 4 2-5-6 2zM250 65l9-7 6 11-7-6zM116 76l10-1 23 12-16-5z"/>
<path fill="#484b95" d="M0 56l29 6 9 9 26-4 18-9 30 25 42 10 38-3 32-10 10 3 35-22 21 7 11-7 9 1 33-20 21 18 20-3 27-15 18 14 42-20 34 7v87H0Z"/>
<path fill="#9da0eb" opacity=".63" d="M309 64l34-22 21 18-17-10 2 10-9-9-5 5 1-5-9 8-4-1zM268 62l22 6-17-2-3 3zM381 59l30-17-10 13-5-2z"/>
<path fill="#303975" d="M0 59Q29 69 59 78L81 77 136 96 177 99 200 96 221 91 239 91 270 82 292 80 333 61 348 69 374 62 424 55 462 62 500 40V130H0Z"/>
]])
pines(155,function(x) return 99-37*math.abs(x-165)/330+5*math.cos(x/29) end,5,4,12,"#303975")
draw([[
<path fill="url(#stream)" d="M85 101h214l-13 6-65 1 47 5-20 6 64 10H35z"/>
<path fill="#ffe1cf" opacity=".58" d="M123 104h64l-14 1zm24 4 22-1 22 1h-44m-32 6 53-2 17 1zm18 6 25-1 38 1z M155 125l16-1 28 1z"/>
<path fill="#1a2554" d="M0 56l15 4 10 10 35 12 42 13 18 1 20 7 9 2H75l48 7 15 4L0 127ZM193 109l27-6 25-2 20-6 37-4 21-9 30-6 9-7 25-8 24-3 28-3 36 22 25-3v56H295l-66-15 24-5z"/>
]])
tower(397,32,14,32,19,true)
tower(385,43,11,21,14)
tower(416,37,9,24,17)
tower(377,52,8,15,11)
tower(409,48,10,16,12)
tower(430,48,7,14,11)
draw('<path fill="#141d46" d="M373 67V55h6v-2h4v2h5v-2h5v2h4V45h9v7h5v-2h5v3h7v-2h5v2h7v8l-14 16z"/>')
for x=379,431,4 do
    draw('<rect x="%d" y="%g" width="1" height="2" fill="#ffc58e"/>',x,56+random()*4)
end
pines(57,function(x) return 106-41*math.abs(x-161)/280+3*math.sin(x/14) end,8,6,18,"#1a2554")
draw('<path fill="#101936" d="M0 76 36 90 64 110 107 117 130 130H0ZM164 130l20-6 44-3 28-9 31-3 32-15 50-8 51-13 80-24v81Z"/>')
pines(69,function(x) return 124-56*math.abs(x-145)/327 end,9,10,28,"#101936")
pines(49,function(x) return 128-math.max(0,48-x*.67)-math.max(0,(x-406)*.58) end,11,11,44,"#0b122f")
draw([[
<path fill="#080f26" d="M0 75l67 46 56 9H0zm188 55 65-12 53-6 100-22 94-27v67z"/>
<g fill="#081026">
  <use xlink:href="#pine" transform="translate(12 121) scale(1.55 2)"/>
  <use xlink:href="#pine" transform="translate(40 130) scale(1.22 1.46)"/>
  <use xlink:href="#pine" transform="translate(462 111) scale(1.4 1.5)"/>
  <use xlink:href="#pine" transform="translate(492 115) scale(2 2.35)"/>
</g>
</g></svg>
]])

-- Verify the converted pixels before replacing the installed texture.
local tmp = os.tmpname()
local file = assert(io.open(tmp, "w"))
assert(file:write(table.concat(svg, "\n")))
assert(file:close())
local pipe = assert(io.popen(('rsvg-convert %q | ffmpeg -v error -i - -f rawvideo -pix_fmt bgra -'):format(tmp)))
local pixels = pipe:read("*a")
pipe:close()
os.remove(tmp)
assert(#pixels == 512*128*4, "Expected a 512 x 128 RGBA image. Check rsvg-convert and FFmpeg.")
file = assert(io.open("media/textures/Landscape.tga", "wb"))
assert(file:write(string.char(0,0,2, 0,0,0,0,0, 0,0,0,0, 0,2,128,0,32,40), pixels))
assert(file:close())
