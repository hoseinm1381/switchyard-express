-- Trackside props for The Great Rain, in a muted stormwatch palette.
local out = assert(app.params.output, "Pass --script-param output=<art_source folder>")
local inks = {}
for name, hex in pairs({
  I="273b3f", S="5a6d68", C="dfce9d", G="e9ad69", Y="f3d898",
  W="d4e0ca", B="866a56", N="604f50", R="a95f59", H="d58366",
  T="59858a", A="84aaaa", P="796981", E="6b8267"
}) do
  inks[name] = app.pixelColor.rgba(tonumber(hex:sub(1,2),16), tonumber(hex:sub(3,4),16),
    tonumber(hex:sub(5,6),16), 255)
end

local function rect(image, x, y, w, h, ink)
  for row = y, y + h - 1 do
    for col = x, x + w - 1 do image:drawPixel(col, row, inks[ink]) end
  end
end

local function disc(image, x, y, rx, ry, ink)
  for row = -ry, ry do
    for col = -rx, rx do
      if (row / ry)^2 + (col / rx)^2 <= 1 then
        image:drawPixel(x + col, y + row, inks[ink])
      end
    end
  end
end

local function gauge(base, color, marks)
  rect(base, 23, 9, 11, 42, "I")
  rect(base, 25, 11, 7, 37, "C")
  rect(color, 27, 13, 5, 12, "R")
  rect(color, 27, 25, 5, 11, "G")
  rect(color, 27, 36, 5, 12, "T")
  for y = 15, 45, 7 do rect(marks, 25, y, 4, 1, "I") end
  rect(base, 16, 48, 23, 4, "I")
  rect(marks, 18, 48, 18, 2, "S")
end

local function medicine(base, color, marks)
  rect(base, 10, 27, 34, 19, "I")
  rect(base, 12, 29, 30, 14, "W")
  rect(color, 12, 29, 30, 4, "C")
  rect(color, 22, 24, 11, 4, "I")
  rect(color, 24, 25, 7, 2, "T")
  rect(marks, 24, 33, 5, 8, "R")
  rect(marks, 22, 35, 9, 4, "R")
  disc(base, 17, 46, 5, 5, "I")
  disc(base, 37, 46, 5, 5, "I")
  disc(marks, 17, 46, 2, 2, "A")
  disc(marks, 37, 46, 2, 2, "A")
end

local function hydrant(base, color, marks)
  rect(base, 21, 31, 11, 18, "I")
  rect(base, 16, 35, 21, 6, "I")
  rect(color, 23, 33, 7, 14, "R")
  rect(color, 19, 36, 15, 3, "H")
  disc(marks, 26, 31, 5, 3, "G")
  rect(base, 18, 47, 17, 3, "I")
  rect(marks, 25, 41, 2, 5, "H")
end

local function workshop(base, color, marks)
  rect(base, 5, 26, 43, 25, "I")
  rect(base, 8, 28, 38, 20, "B")
  rect(color, 5, 24, 44, 6, "N")
  rect(color, 10, 20, 34, 5, "N")
  rect(color, 16, 17, 23, 5, "S")
  rect(color, 32, 12, 7, 7, "N")
  rect(marks, 10, 34, 7, 8, "Y")
  rect(marks, 36, 34, 7, 8, "Y")
  rect(marks, 22, 35, 10, 13, "I")
  rect(marks, 24, 37, 6, 10, "T")
  rect(marks, 9, 43, 9, 2, "I")
  rect(marks, 35, 43, 9, 2, "I")
end

local function lantern(base, color, marks)
  rect(base, 27, 21, 4, 32, "I")
  rect(base, 21, 15, 16, 17, "I")
  rect(color, 23, 17, 12, 11, "G")
  rect(color, 26, 18, 7, 8, "Y")
  rect(marks, 21, 26, 16, 3, "N")
  rect(marks, 25, 13, 8, 3, "B")
end

local function person(base, color, marks, x, y, coat, arm)
  disc(base, x, y, 5, 6, "I")
  disc(color, x, y, 4, 4, "C")
  rect(marks, x - 4, y - 5, 8, 2, coat)
  rect(base, x - 5, y + 4, 11, 15, "I")
  rect(color, x - 4, y + 5, 9, 11, coat)
  rect(marks, x - 3, y + 18, 2, 3, "N")
  rect(marks, x + 2, y + 18, 2, 3, "N")
  if arm then
    rect(color, x + 5, y + 2, 4, 7, coat)
    rect(marks, x + 7, y - 1, 3, 4, "C")
  end
end

local function family(base, color, marks, wave)
  person(base, color, marks, 10, 26, "T", wave)
  person(base, color, marks, 25, 32, "R", wave)
  person(base, color, marks, 40, 23, "P", wave)
  rect(marks, 24, 37, 3, 5, "G")
end

local function case(base, color, marks)
  rect(base, 7, 34, 40, 16, "I")
  rect(color, 9, 36, 36, 11, "B")
  rect(color, 23, 31, 9, 5, "I")
  rect(marks, 14, 35, 3, 13, "G")
  rect(marks, 36, 35, 3, 13, "G")
  rect(marks, 21, 38, 10, 6, "C")
  rect(marks, 23, 40, 6, 1, "I")
end

local names = {"river_gauge", "medicine_cart", "hydrant", "workshop", "lantern_post",
  "families_waiting", "families_reunited", "survey_case"}
local draw = {gauge, medicine, hydrant, workshop, lantern, family, family, case}
local sprite = Sprite(54, 56, ColorMode.RGB)
local structure = sprite.layers[1]
structure.name = "Props and silhouettes"
local color = sprite:newLayer()
color.name = "Paint, glass and coats"
local detail = sprite:newLayer()
detail.name = "Markings and highlights"
for i = 1, #names do
  local frame = i == 1 and sprite.frames[1] or sprite:newEmptyFrame(i)
  local a, b, c = Image(54, 56), Image(54, 56), Image(54, 56)
  draw[i](a, b, c, i == 7)
  sprite:newCel(structure, frame, a, Point(0, 0))
  sprite:newCel(color, frame, b, Point(0, 0))
  sprite:newCel(detail, frame, c, Point(0, 0))
  sprite:newTag(i, i).name = names[i]
end
sprite:saveAs(out .. "/stormwatch_moments.aseprite")
