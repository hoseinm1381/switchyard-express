-- Aseprite batch source for the Whistlewood fleet. Engines and wagons share
-- the same east-facing view and wheel baseline at y=24.
local width, height = 42, 26
local phases = 4
local output = assert(app.params.output, "Pass --script-param output=<file.aseprite>")

local function color(hex)
  return app.pixelColor.rgba(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16),
    tonumber(hex:sub(5, 6), 16), 255)
end

local ink, iron, steel = color("1c2a2a"), color("384443"), color("70847a")
local bronze, brass, ivory = color("96725b"), color("e4ae6c"), color("f5dfac")
local window, glint = color("416b70"), color("8cc5b9")
local plank, oak = color("8a5848"), color("c89564")

local fleet = {
  {id="mail",        paint={"713e50","b75e67","dec18c"}, wheels={11,24,32}, cab=6, chimney=29, nose=36},
  {id="passenger",   paint={"314d51","4c8082","98c7b4"}, wheels={11,22,31}, cab=5, chimney=25, nose=36},
  {id="bakery",      paint={"884a52","d48485","ffe0a8"}, wheels={12,27}, cab=7, chimney=27, nose=34},
  {id="freight",     paint={"4a5344","75845f","cec180"}, wheels={10,16,25,33}, cab=5, chimney=29, nose=37},
  {id="express",     paint={"264455","4f7b91","b8dad6"}, wheels={10,20,31}, cab=6, chimney=24, nose=40},
  {id="maintenance", paint={"64513b","b48d53","efd498"}, wheels={11,22,30}, cab=5, chimney=27, nose=34},
  {id="rescue",      paint={"74413e","b35d4b","f6d291"}, wheels={11,24,32}, cab=7, chimney=30, nose=38},
  {id="festival",    paint={"514b75","826ca4","efd094"}, wheels={10,22,31}, cab=5, chimney=27, nose=37},
  {id="snowplow",    paint={"325465","779ead","e1e4c8"}, wheels={10,21,30}, cab=5, chimney=26, nose=39},
  {id="midnight",    paint={"333a56","575d89","d6b7c5"}, wheels={9,20,29,35}, cab=4, chimney=25, nose=39},
  {id="runaway",     paint={"673536","ab554b","e6a86d"}, wheels={10,16,24,32}, cab=5, chimney=29, nose=38},
}

local function rectangle(img, x, y, w, h, shade)
  for row = y, y + h - 1 do
    for col = x, x + w - 1 do img:drawPixel(col, row, shade) end
  end
end

local function plate(img, x, y, w, h, shade)
  rectangle(img, x, y, w, h, ink)
  rectangle(img, x + 1, y + 1, w - 2, h - 2, shade)
end

local function segment(img, x, y, ex, ey, shade)
  local dx, dy = math.abs(ex - x), -math.abs(ey - y)
  local sx, sy = x < ex and 1 or -1, y < ey and 1 or -1
  local error = dx + dy
  while true do
    img:drawPixel(x, y, shade)
    if x == ex and y == ey then return end
    local twice = 2 * error
    if twice >= dy then error = error + dy; x = x + sx end
    if twice <= dx then error = error + dx; y = y + sy end
  end
end

local function inside(points, x, y)
  local hit, previous = false, #points
  for index, point in ipairs(points) do
    local other = points[previous]
    if (point[2] > y) ~= (other[2] > y)
      and x < (other[1] - point[1]) * (y - point[2]) / (other[2] - point[2]) + point[1] then
      hit = not hit
    end
    previous = index
  end
  return hit
end

local function profile(img, points, fill)
  for y = 0, height - 1 do
    for x = 0, width - 1 do
      local px, py = x + 0.5, y + 0.5
      if inside(points, px, py) then
        local edge = not (inside(points, px - 1, py) and inside(points, px + 1, py)
          and inside(points, px, py - 1) and inside(points, px, py + 1))
        img:drawPixel(x, y, edge and ink or fill)
      end
    end
  end
end

local function wheel(img, x, radius, phase, shade)
  local y = 24 - radius
  for dy = -radius, radius do
    for dx = -radius, radius do
      local distance = dx * dx + dy * dy
      if distance <= radius * radius + 1 then
        local pixel = distance > (radius - 1) ^ 2 and ink or iron
        img:drawPixel(x + dx, y + dy, pixel)
      end
    end
  end
  local spokes = {{1, 0}, {1, 1}, {0, 1}, {-1, 1}}
  local vector = spokes[phase + 1]
  local reach = (vector[1] ~= 0 and vector[2] ~= 0) and math.floor((radius - 1) / math.sqrt(2)) or radius - 1
  segment(img, x - vector[1] * reach, y - vector[2] * reach,
    x + vector[1] * reach, y + vector[2] * reach, shade)
  img:drawPixel(x, y, ivory)
end

local function running_gear(img, engine, phase, wagon)
  local wheels = wagon and {12, 29} or engine.wheels
  rectangle(img, wagon and 6 or 3, 18, wagon and 30 or (engine.nose - 2), 3, ink)
  rectangle(img, wagon and 3 or 1, 19, 4, 2, steel)
  if wagon then rectangle(img, 35, 19, 4, 2, steel) end
  for index, x in ipairs(wheels) do
    local radius = (wagon or index == 1 or #wheels == 4) and 3 or 4
    wheel(img, x, radius, phase, wagon and steel or bronze)
  end
  if not wagon and #wheels < 4 then
    local lift = ({0, -1, 0, 1})[phase + 1]
    local last = wheels[#wheels]
    segment(img, wheels[1], 21 + lift, last, 20 - lift, brass)
    img:drawPixel(last, 20 - lift, ivory)
  end
end

local function cabin(body, detail, x, y, main, shade, trim)
  profile(body, {{x,y+4},{x+3,y+1},{x+11,y+1},{x+14,y+4},{x+14,19},{x,19}}, main)
  rectangle(body, x + 2, y + 1, 10, 2, shade)
  segment(detail, x + 4, y + 1, x + 10, y + 1, trim)
  plate(detail, x + 4, y + 5, 7, 5, window)
  rectangle(detail, x + 6, y + 6, 3, 1, glint)
end

local function lamp(detail, x, y)
  rectangle(detail, x - 1, y - 1, 4, 4, ink)
  rectangle(detail, x, y, 2, 2, brass)
  detail:drawPixel(x, y, ivory)
end

local function engine_body(body, detail, engine)
  local shade, main, trim = table.unpack(engine.paint)
  shade, main, trim = color(shade), color(main), color(trim)
  local x, stack, nose, kind = engine.cab, engine.chimney, engine.nose, engine.id
  if kind == "express" or kind == "rescue" then
    local roof = kind == "express" and 6 or 8
    profile(body, {{x-2,13},{x+1,roof},{25,roof},{32,8},{nose,13},{nose,18},{x-2,18}}, main)
    rectangle(body, x, 15, nose - x - 1, 2, shade)
    segment(detail, x + 1, roof + 1, 25, roof + 1, trim)
    plate(detail, 24, 9, 6, 5, window)
    detail:drawPixel(27,10, glint)
    for hatch = x + 2, 20, 5 do rectangle(detail, hatch, 11, 3, 2, steel) end
    if kind == "rescue" then
      rectangle(detail, 12, 10, 5, 5, ivory)
      segment(detail, 13, 13, 15, 11, main)
      rectangle(body, 20, 5, 4, 3, ink)
      rectangle(detail, 21, 5, 2, 2, brass)
    end
  else
    local roof = kind == "bakery" and 5 or (kind == "midnight" and 3 or 4)
    local barrel = kind == "freight" or kind == "runaway"
    local top = barrel and 9 or 11
    profile(body, {{x+7,top},{nose-5,top},{nose-2,top+2},{nose-2,18},{x+5,18}}, main)
    rectangle(body, x + 10, 16, nose - x - 12, 2, shade)
    segment(detail, x + 14, top + 1, nose - 6, top + 1, trim)
    rectangle(body, stack, top - 4, 4, 5, ink)
    rectangle(body, stack - 1, top - 5, 6, 2, iron)
    rectangle(detail, stack + 1, top - 3, 1, 2, steel)
    cabin(body, detail, x, roof, main, shade, trim)
    if kind == "mail" then
      rectangle(detail, 22, 13, 6, 4, ivory)
      segment(detail, 22, 13, 25, 15, shade)
      segment(detail, 25, 15, 27, 13, shade)
    elseif kind == "passenger" then
      for sx = 22, 30, 4 do rectangle(detail, sx, 13, 1, 4, ivory) end
    elseif kind == "bakery" then
      for sx = 8, 18, 2 do detail:drawPixel(sx, 8, ivory) end
      rectangle(detail, 23, 14, 5, 2, oak)
      rectangle(detail, 24, 13, 3, 1, ivory)
    elseif kind == "freight" then
      for rib = 21, 32, 4 do rectangle(detail, rib, 12, 2, 5, steel) end
    elseif kind == "maintenance" then
      rectangle(detail, 21, 13, 8, 4, iron)
      for rib = 20, 28, 3 do segment(detail, rib, 16, rib + 2, 14, brass) end
    elseif kind == "festival" then
      for i = 0, 3 do
        local px = 20 + i * 4
        rectangle(detail, px, 13 + i % 2, 2, 2, i % 2 == 0 and ivory or glint)
      end
      rectangle(body, x + 4, 2, 1, 4, iron)
      rectangle(detail, x + 5, 2, 4, 2, brass)
    elseif kind == "midnight" then
      rectangle(body, 18, 7, 5, 5, ink)
      rectangle(detail, 19, 8, 3, 2, ivory)
      segment(detail, 22, 15, 32, 15, trim)
      detail:drawPixel(23, 13, ivory)
      detail:drawPixel(33, 12, ivory)
    elseif kind == "runaway" then
      for i = 0, 2 do segment(detail, 21 + i * 4, 16, 23 + i * 4, 13, brass) end
      rectangle(body, x - 1, roof + 2, 6, 2, iron)
    end
  end
  segment(detail, 5, 18, nose - 2, 18, trim)
  if kind == "snowplow" then
    profile(body, {{29,17},{33,11},{37,12},{40,17},{41,20},{30,20}}, main)
    segment(detail, 34, 13, 39, 18, ivory)
    segment(detail, 32, 19, 39, 19, steel)
  elseif kind == "freight" or kind == "runaway" then
    profile(body, {{nose-4,16},{nose-2,16},{nose+2,20},{nose-7,20}}, shade)
    segment(detail, nose - 4, 17, nose, 19, trim)
  end
  lamp(detail, nose - 3, kind == "snowplow" and 11 or 13)
end

local function wagon_body(body, detail, engine)
  local _, main, trim = table.unpack(engine.paint)
  main, trim = color(main), color(trim)
  local kind = engine.id
  if kind == "passenger" or kind == "express" or kind == "midnight" or kind == "rescue" then
    local top = kind == "midnight" and 7 or 9
    profile(body, {{5,13},{9,top},{31,top},{36,13},{36,19},{5,19}}, main)
    segment(detail, 10, top + 1, 30, top + 1, trim)
    for sx = 9, 31, kind == "rescue" and 9 or 5 do
      plate(detail, sx, top + 3, 5, 5, window)
      detail:drawPixel(sx + 1, top + 4, glint)
    end
    if kind == "midnight" then rectangle(detail, 12, 16, 17, 1, brass) end
    if kind == "rescue" then rectangle(detail, 17, 14, 6, 2, ivory) end
  elseif kind == "mail" then
    profile(body, {{6,11},{10,8},{31,8},{35,11},{35,19},{6,19}}, main)
    plate(detail, 16, 11, 10, 7, ivory)
    segment(detail, 17, 12, 21, 15, plank)
    segment(detail, 21, 15, 24, 12, plank)
    rectangle(detail, 10, 11, 2, 5, trim)
  elseif kind == "bakery" or kind == "festival" then
    rectangle(body, 7, 16, 29, 3, main)
    rectangle(body, 9, 10, 2, 7, iron)
    rectangle(body, 32, 10, 2, 7, iron)
    profile(body, {{6,10},{10,7},{31,7},{36,11},{6,11}}, main)
    for sx = 9, 33, 4 do rectangle(detail, sx, 9, 2, 1, trim) end
    for sx = 13, 27, 6 do
      rectangle(detail, sx, 14, 4, 2, kind == "bakery" and oak or glint)
      detail:drawPixel(sx + 2, 13, ivory)
    end
    if kind == "festival" then rectangle(detail, 12, 5, 10, 2, brass) end
  elseif kind == "maintenance" then
    rectangle(body, 5, 16, 31, 3, main)
    profile(body, {{11,16},{14,10},{22,6},{31,6},{32,9},{22,10},{17,16}}, oak)
    segment(detail, 30, 9, 30, 13, steel)
    rectangle(detail, 28, 13, 3, 2, iron)
  elseif kind == "snowplow" then
    profile(body, {{6,15},{11,10},{29,10},{35,13},{35,19},{6,19}}, main)
    segment(detail, 12, 11, 29, 11, ivory)
    for sx = 12, 28, 5 do rectangle(detail, sx, 13, 2, 3, glint) end
  else
    rectangle(body, 5, 16, 31, 3, main)
    for index, sx in ipairs({8, 16, 24}) do
      local top = 12 - (index % 2) * 3
      plate(body, sx, top, 7, 17 - top, kind == "runaway" and iron or plank)
      segment(detail, sx + 1, top + 2, sx + 5, 15, kind == "runaway" and trim or oak)
    end
  end
  segment(detail, 7, 18, 34, 18, trim)
end

local sprite = Sprite(width, height, ColorMode.RGB)
local gear = sprite.layers[1]
gear.name = "Running gear"
local body = sprite:newLayer()
body.name = "Bodies and cargo"
local details = sprite:newLayer()
details.name = "Windows, livery and lamps"
local index = 1
for _, wagon in ipairs({false, true}) do
  for _, engine in ipairs(fleet) do
    local first = index
    for phase = 0, phases - 1 do
      local frame = index == 1 and sprite.frames[1] or sprite:newEmptyFrame(index)
      frame.duration = ({0.11, 0.10, 0.11, 0.10})[phase + 1]
      local gear_image = Image(width, height, ColorMode.RGB)
      local body_image = Image(width, height, ColorMode.RGB)
      local detail_image = Image(width, height, ColorMode.RGB)
      running_gear(gear_image, engine, phase, wagon)
      if wagon then wagon_body(body_image, detail_image, engine) else engine_body(body_image, detail_image, engine) end
      sprite:newCel(gear, frame, gear_image, Point(0, 0))
      sprite:newCel(body, frame, body_image, Point(0, 0))
      sprite:newCel(details, frame, detail_image, Point(0, 0))
      index = index + 1
    end
    local tag = sprite:newTag(first, index - 1)
    tag.name = (wagon and "wagon_" or "engine_") .. engine.id
  end
end

sprite:saveAs(output)
assert(#sprite.frames == 88 and #sprite.tags == 22)
print("Aseprite fleet source written: 88 animation frames across 22 tags")
