-- Brassbell masonry, shopfront, inspection placard and archive folio.
local out = assert(app.params.output, "Pass --script-param output=<art_source folder>")
local points = {}
for key, value in pairs({
  ink="303b3c", stone="ad9a7c", lit="dbca9c", shadow="796d5b",
  dark="66494a", red="a36b5d", bronze="b3895c", cream="eddaad",
  blue="477071", glass="75a29b", green="5b795e", gold="e1af61"
}) do
  points[key] = app.pixelColor.rgba(tonumber(value:sub(1,2),16), tonumber(value:sub(3,4),16),
    tonumber(value:sub(5,6),16), 255)
end

local function rect(image, x, y, width, height, paint)
  for row = y, y + height - 1 do
    for col = x, x + width - 1 do image:drawPixel(col, row, points[paint]) end
  end
end

local function triangle(image, y, height, center, spread, paint)
  for i = 0, height - 1 do
    local wing = math.floor(spread * i / (height - 1))
    rect(image, center - wing, y + i, 2 * wing + 1, 1, paint)
  end
end

local function disc(image, x, y, radius, paint)
  for row = -radius, radius do
    for col = -radius, radius do
      if row * row + col * col <= radius * radius then
        image:drawPixel(x + col, y + row, points[paint])
      end
    end
  end
end

local function clock(base, trim, face)
  rect(base, 12, 21, 32, 34, "ink")
  rect(base, 14, 20, 28, 33, "stone")
  rect(base, 33, 21, 9, 33, "shadow")
  rect(base, 11, 51, 34, 5, "ink")
  rect(trim, 11, 50, 33, 3, "lit")
  rect(base, 23, 37, 9, 14, "ink")
  rect(base, 25, 38, 5, 12, "blue")
  rect(trim, 13, 34, 28, 2, "lit")
  triangle(trim, 3, 19, 28, 19, "ink")
  triangle(trim, 5, 15, 28, 16, "dark")
  triangle(trim, 7, 12, 26, 10, "red")
  rect(trim, 10, 20, 37, 3, "bronze")
  rect(trim, 25, 4, 4, 2, "gold")
  disc(face, 28, 29, 8, "ink")
  disc(face, 28, 29, 7, "cream")
  rect(face, 28, 23, 1, 2, "shadow")
  rect(face, 28, 34, 1, 2, "shadow")
  rect(face, 22, 29, 2, 1, "shadow")
  rect(face, 33, 29, 2, 1, "shadow")
end

local function shop(base, trim, face)
  rect(base, 4, 29, 48, 26, "ink")
  rect(base, 6, 26, 44, 27, "shadow")
  rect(base, 6, 28, 33, 25, "stone")
  rect(trim, 4, 23, 48, 8, "dark")
  rect(trim, 7, 22, 43, 5, "red")
  rect(trim, 5, 31, 46, 5, "green")
  for x = 7, 48, 7 do rect(trim, x, 31, 3, 5, "cream") end
  rect(face, 9, 38, 16, 11, "ink")
  rect(face, 10, 39, 14, 8, "glass")
  rect(face, 16, 39, 2, 8, "stone")
  rect(face, 30, 37, 10, 16, "ink")
  rect(face, 32, 39, 6, 14, "blue")
  rect(face, 33, 40, 4, 4, "glass")
  rect(trim, 2, 53, 52, 3, "lit")
end

local function inspection(base, trim, face)
  rect(base, 26, 25, 5, 31, "ink")
  rect(base, 27, 26, 2, 28, "shadow")
  rect(base, 8, 20, 39, 23, "ink")
  rect(trim, 10, 22, 35, 19, "bronze")
  rect(face, 12, 24, 31, 15, "dark")
  triangle(face, 25, 12, 27, 9, "gold")
  rect(face, 26, 28, 3, 5, "ink")
  rect(face, 26, 34, 3, 2, "ink")
end

local function folio(base, trim, face, opened)
  rect(base, 8, 39, 41, 14, "ink")
  rect(base, 9, 40, 38, 10, "shadow")
  rect(base, 13, 51, 30, 4, "shadow")
  if opened then
    rect(trim, 12, 28, 32, 16, "ink")
    rect(trim, 13, 29, 30, 14, "cream")
    rect(face, 27, 29, 2, 15, "bronze")
    for y = 32, 38, 3 do
      rect(face, 16, y, 8, 1, "shadow")
      rect(face, 31, y, 8, 1, "shadow")
    end
    rect(face, 32, 40, 7, 2, "green")
  else
    rect(trim, 14, 32, 28, 12, "ink")
    rect(trim, 15, 33, 26, 10, "cream")
    rect(face, 21, 34, 7, 1, "bronze")
    rect(face, 21, 37, 11, 1, "bronze")
    disc(face, 32, 39, 3, "red")
  end
end

local sprite = Sprite(56, 60, ColorMode.RGB)
local base = sprite.layers[1]
base.name = "Masonry and mounts"
local trim = sprite:newLayer()
trim.name = "Roof, metalwork and paper"
local detail = sprite:newLayer()
detail.name = "Clock face, windows and stamp"
local names = {"clock_tower", "brassbell_shop", "slate_placard", "folio_sealed", "folio_open"}
for i = 1, #names do
  local frame = i == 1 and sprite.frames[1] or sprite:newEmptyFrame(i)
  local a, b, c = Image(56, 60), Image(56, 60), Image(56, 60)
  if i == 1 then clock(a, b, c)
  elseif i == 2 then shop(a, b, c)
  elseif i == 3 then inspection(a, b, c)
  else folio(a, b, c, i == 5) end
  sprite:newCel(base, frame, a, Point(0, 0))
  sprite:newCel(trim, frame, b, Point(0, 0))
  sprite:newCel(detail, frame, c, Point(0, 0))
  sprite:newTag(i, i).name = names[i]
end
sprite:saveAs(out .. "/brassbell_moments.aseprite")
