-- Restored Heartline props and the first Far Hearth reunion.
local out = assert(app.params.output, "Pass --script-param output=<art_source folder>")
local palette = {}
for key, value in pairs({
  I="283838", S="647872", L="a4b8a0", E="6c8058", T="537878",
  B="826456", N="b89264", O="d2a76f", Y="f2d99d", W="e3ddbd",
  R="ac625c", P="8d7190", G="afcab1", D="557d98", U="da9990"
}) do
  palette[key] = app.pixelColor.rgba(tonumber(value:sub(1,2),16), tonumber(value:sub(3,4),16),
    tonumber(value:sub(5,6),16), 255)
end

local function rect(image, x, y, width, height, name)
  for row = y, y + height - 1 do
    for col = x, x + width - 1 do image:drawPixel(col, row, palette[name]) end
  end
end

local function oval(image, x, y, rx, ry, name)
  for row = -ry, ry do
    for col = -rx, rx do
      if (row / ry)^2 + (col / rx)^2 <= 1 then
        image:drawPixel(x + col, y + row, palette[name])
      end
    end
  end
end

local function marker(shape, paint, trim)
  oval(shape, 30, 50, 22, 6, "I")
  rect(shape, 17, 20, 27, 30, "I")
  rect(paint, 19, 22, 23, 26, "S")
  oval(shape, 30, 20, 14, 7, "I")
  oval(paint, 30, 21, 11, 6, "L")
  rect(paint, 20, 42, 21, 5, "E")
  oval(trim, 26, 30, 4, 4, "Y")
  oval(trim, 34, 30, 4, 4, "Y")
  for row = 32, 39 do
    local n = 39 - row
    rect(trim, 30-n, row, 2*n+1, 1, "Y")
  end
  rect(trim, 24, 43, 11, 1, "L")
end

local function lantern(shape, paint, trim, lit)
  rect(shape, 28, 22, 6, 35, "I")
  rect(paint, 30, 23, 2, 30, "B")
  rect(shape, 20, 16, 22, 22, "I")
  rect(paint, 23, 19, 16, 15, lit and "N" or "S")
  rect(trim, 26, 20, 10, 11, lit and "Y" or "T")
  rect(trim, 29, 20, 2, 11, "B")
  rect(shape, 18, 14, 26, 5, "I")
  rect(paint, 22, 13, 18, 3, "N")
  rect(shape, 25, 53, 12, 4, "I")
end

local function envelope(shape, paint, trim, opened)
  rect(shape, 7, 21, 46, 27, "I")
  rect(paint, 9, 23, 42, 23, "W")
  if opened then
    rect(paint, 14, 16, 33, 18, "Y")
    for row = 21, 30, 4 do rect(trim, 19, row, 22, 1, "B") end
    rect(trim, 37, 33, 8, 8, "D")
    rect(trim, 39, 35, 4, 2, "W")
  else
    for i = 0, 11 do
      rect(trim, 10+i*2, 23+i, 2, 1, "N")
      rect(trim, 49-i*2, 23+i, 2, 1, "N")
    end
    oval(trim, 30, 34, 5, 5, "R")
    rect(trim, 28, 32, 3, 1, "U")
  end
end

local function waist(shape, paint, trim, jacket)
  oval(shape, 30, 42, 14, 15, "I")
  oval(paint, 30, 42, 11, 13, jacket)
  rect(trim, 24, 53, 7, 5, "B")
  rect(trim, 33, 53, 7, 5, "B")
  rect(trim, 28, 43, 4, 6, "O")
end

local function wren(shape, paint, trim)
  waist(shape, paint, trim, "P")
  oval(shape, 30, 24, 16, 16, "I")
  oval(paint, 30, 24, 13, 13, "N")
  oval(trim, 25, 25, 5, 6, "W")
  oval(trim, 35, 25, 5, 6, "W")
  rect(trim, 24, 24, 2, 3, "I")
  rect(trim, 34, 24, 2, 3, "I")
  rect(trim, 29, 28, 3, 4, "O")
  rect(trim, 18, 12, 24, 6, "B")
  rect(trim, 22, 11, 16, 3, "P")
  rect(trim, 20, 37, 19, 4, "R")
  rect(trim, 17, 42, 4, 7, "W")
end

local function elio(shape, paint, trim)
  waist(shape, paint, trim, "E")
  oval(shape, 24, 13, 5, 11, "I")
  oval(shape, 35, 13, 5, 11, "I")
  oval(paint, 24, 13, 3, 9, "W")
  oval(paint, 35, 13, 3, 9, "W")
  rect(trim, 23, 8, 2, 8, "U")
  rect(trim, 34, 8, 2, 8, "U")
  oval(shape, 30, 28, 14, 13, "I")
  oval(paint, 30, 28, 11, 11, "W")
  rect(trim, 24, 26, 2, 3, "I")
  rect(trim, 35, 26, 2, 3, "I")
  rect(trim, 29, 30, 3, 2, "R")
  rect(trim, 19, 18, 22, 4, "T")
  rect(trim, 18, 38, 24, 4, "D")
end

local function approval(shape, paint, trim)
  rect(shape, 16, 17, 28, 36, "I")
  rect(paint, 18, 19, 24, 31, "W")
  for y = 23, 34, 5 do rect(trim, 21, y, 17, 2, "B") end
  oval(trim, 31, 41, 6, 6, "E")
  rect(trim, 28, 41, 2, 2, "Y")
  rect(trim, 30, 40, 2, 2, "Y")
  rect(trim, 32, 39, 2, 2, "Y")
end

local names = {"survey_waystone", "lantern_unlit", "lantern_powered", "sealed_post", "stamped_post",
  "aunt_wren", "elio", "approval_notice"}
local recipes = {marker, lantern, lantern, envelope, envelope, wren, elio, approval}
local sprite = Sprite(60, 60, ColorMode.RGB)
local shape = sprite.layers[1]
shape.name = "Silhouettes and outlines"
local paint = sprite:newLayer()
paint.name = "Stone, fabric and paper"
local trim = sprite:newLayer()
trim.name = "Faces, light and railway markings"
for i = 1, #names do
  local frame = i == 1 and sprite.frames[1] or sprite:newEmptyFrame(i)
  local a, b, c = Image(60, 60, ColorMode.RGB), Image(60, 60), Image(60, 60)
  recipes[i](a, b, c, i == 3 or i == 5)
  sprite:newCel(shape, frame, a, Point(0, 0))
  sprite:newCel(paint, frame, b, Point(0, 0))
  sprite:newCel(trim, frame, c, Point(0, 0))
  sprite:newTag(i, i).name = names[i]
end
sprite:saveAs(out .. "/heartline_moments.aseprite")
