-- Snow-covered stone portal, signal tower and weather mast for Frostpeak.
local out = assert(app.params.output, "Pass --script-param output=<art_source folder>")
local palette = {}
for key, hex in pairs({
  ink="24353d", deep="33434c", dark="475963", stone="687980",
  rock="83959a", snow="c1d8dc", light="e1eae4", ice="9dbcc2",
  wood="64534a", lid="987762", brass="b99a68", red="aa5b50"
}) do
  palette[key] = app.pixelColor.rgba(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16),
    tonumber(hex:sub(5, 6), 16), 255)
end

local function rect(image, x, y, w, h, tint)
  for row = y, y + h - 1 do
    for col = x, x + w - 1 do image:drawPixel(col, row, palette[tint]) end
  end
end

local function polygon(image, corners, tint)
  for y = 0, 55 do
    for x = 0, 55 do
      local inside = false
      local j = #corners
      for i = 1, #corners do
        local a, b = corners[i], corners[j]
        if (a[2] > y) ~= (b[2] > y) and x < (b[1] - a[1]) * (y - a[2]) / (b[2] - a[2]) + a[1] then
          inside = not inside
        end
        j = i
      end
      if inside then image:drawPixel(x, y, palette[tint]) end
    end
  end
end

local function portal(body, snow, trim)
  polygon(body, {{3,49},{9,30},{15,18},{21,14},{37,14},{44,20},{52,48},{49,53},{7,53}}, "ink")
  polygon(body, {{6,48},{12,31},{17,20},{23,16},{36,16},{42,22},{49,48},{45,51},{10,51}}, "stone")
  polygon(body, {{38,18},{42,22},{48,47},{44,51},{36,51},{37,29}}, "dark")
  polygon(snow, {{14,24},{18,17},{23,13},{36,13},{42,17},{45,27},{38,25},{35,20},{25,21},{20,24}}, "snow")
  polygon(snow, {{20,17},{24,13},{36,13},{40,17},{35,17},{29,19},{25,18}}, "light")
  polygon(trim, {{11,50},{12,36},{16,29},{22,24},{34,24},{39,28},{43,35},{43,50}}, "deep")
  polygon(trim, {{12,50},{14,36},{19,29},{23,27},{33,27},{38,31},{41,37},{41,50}}, "rock")
  polygon(trim, {{18,53},{18,37},{21,32},{25,30},{32,30},{36,33},{37,38},{37,53}}, "ink")
  rect(trim, 15, 37, 3, 1, "dark")
  rect(trim, 37, 38, 3, 1, "dark")
  rect(trim, 15, 44, 3, 1, "dark")
  rect(trim, 37, 45, 4, 1, "dark")
  rect(trim, 24, 49, 1, 4, "ice")
  rect(trim, 32, 49, 1, 4, "rock")
end

local function tower(body, snow, trim)
  polygon(body, {{10,51},{18,47},{18,23},{14,22},{17,15},{28,5},{42,16},{46,23},{43,26},{43,46},{50,52}}, "ink")
  polygon(body, {{14,50},{20,47},{20,22},{28,18},{41,22},{41,47},{47,51}}, "stone")
  polygon(body, {{30,22},{40,23},{40,47},{45,50},{32,50}}, "dark")
  polygon(body, {{16,20},{21,13},{29,7},{42,18},{44,22},{34,21},{28,18},{22,23}}, "wood")
  polygon(snow, {{17,18},{21,12},{28,6},{32,8},{42,17},{43,21},{34,18},{28,15},{22,20}}, "snow")
  polygon(snow, {{18,17},{22,12},{28,7},{32,9},{29,12},{25,13},{21,18}}, "light")
  rect(trim, 21, 25, 19, 11, "ink")
  rect(trim, 22, 26, 17, 9, "wood")
  for x = 24, 36, 6 do
    rect(trim, x - 1, 28, 4, 5, "deep")
    rect(trim, x, 28, 2, 1, "brass")
  end
  rect(trim, 26, 41, 7, 9, "ink")
  rect(trim, 27, 42, 5, 8, "lid")
  rect(trim, 29, 43, 1, 6, "wood")
  rect(snow, 16, 50, 10, 2, "snow")
  rect(snow, 34, 49, 10, 3, "ice")
end

local function mast(body, snow, trim)
  rect(body, 24, 13, 5, 39, "ink")
  rect(body, 25, 14, 2, 37, "stone")
  polygon(trim, {{25,16},{44,18},{39,23},{43,28},{25,26}}, "red")
  polygon(trim, {{26,17},{41,19},{38,21},{26,21}}, "lid")
  rect(trim, 22, 11, 9, 4, "ink")
  rect(trim, 24, 10, 5, 4, "brass")
  polygon(snow, {{15,54},{20,50},{30,49},{38,52},{43,55},{15,55}}, "snow")
end

local sprite = Sprite(56, 56, ColorMode.RGB)
local base = sprite.layers[1]
base.name = "Stone and timber"
local mineral = sprite:newLayer()
mineral.name = "Snow and ice"
local accents = sprite:newLayer()
accents.name = "Tunnel mouth, windows and warning flag"
for i, draw in ipairs({portal, tower, mast}) do
  local frame = i == 1 and sprite.frames[1] or sprite:newEmptyFrame(i)
  local a, b, c = Image(56, 56), Image(56, 56), Image(56, 56)
  draw(a, b, c)
  sprite:newCel(base, frame, a, Point(0, 0))
  sprite:newCel(mineral, frame, b, Point(0, 0))
  sprite:newCel(accents, frame, c, Point(0, 0))
end
sprite:newTag(1, 1).name = "tunnel_portal"
sprite:newTag(2, 2).name = "signal_tower"
sprite:newTag(3, 3).name = "avalanche_mast"
sprite:saveAs(out .. "/frostpeak_moments.aseprite")
