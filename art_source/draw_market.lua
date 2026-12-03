-- Aseprite batch source. Two stalls followed by two four-frame walk cycles.
local width, height = 42, 30
local output = assert(app.params.output, "Pass --script-param output=<file.aseprite>")

local function color(hex)
  return app.pixelColor.rgba(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16),
    tonumber(hex:sub(5, 6), 16), 255)
end

local ink, timber, oak, straw = color("293031"), color("593d34"), color("9d6349"), color("f2ce8a")
local shade, cream, honey = color("772f40"), color("ffe1a0"), color("e3a04e")
local white, red, jade = color("f6d9a8"), color("c67467"), color("7f9e86")

local function fill(image, x, y, w, h, paint)
  for row = y, y + h - 1 do
    for col = x, x + w - 1 do image:drawPixel(col, row, paint) end
  end
end

local function stall(base, cloth, detail, herbs)
  local canopy = herbs and jade or red
  local deep = herbs and color("42655e") or shade
  fill(base, 3, 26, 37, 3, ink)
  fill(base, 6, 12, 31, 16, timber)
  fill(base, 9, 13, 24, 7, oak)
  fill(base, 9, 16, 24, 3, color("ca8b5c"))
  fill(base, 5, 11, 3, 16, ink)
  fill(base, 34, 11, 3, 16, ink)
  fill(base, 7, 13, 1, 14, straw)
  fill(base, 34, 13, 1, 14, oak)
  fill(base, 6, 21, 31, 3, oak)
  fill(base, 7, 21, 27, 1, straw)
  fill(base, 8, 24, 23, 3, color("794b3c"))
  fill(base, 32, 24, 4, 3, timber)
  for x = 12, 28, 5 do fill(base, x, 24, 1, 3, timber) end

  for y = 4, 12 do
    local edge = math.floor((12 - y) / 2)
    fill(cloth, 3 + edge, y, 36 - edge * 2, 1, ink)
    if y > 4 then
      for x = 4 + edge, 37 - edge do
        local stripe = math.floor((x - 4) / 5) % 2 == 0
        local fabric = stripe and canopy or white
        if y > 10 then fabric = stripe and deep or straw end
        if x > 32 then fabric = stripe and deep or honey end
        cloth:drawPixel(x, y, fabric)
      end
    end
  end
  for x = 4, 35, 5 do
    fill(cloth, x, 13, 4, 2, math.floor((x - 4) / 5) % 2 == 0 and deep or honey)
  end
  fill(cloth, 8, 5, 25, 1, straw)

  for i, x in ipairs({10, 18, 26}) do
    local pile = herbs and (i == 2 and red or jade) or (i == 2 and cream or honey)
    fill(detail, x, 19, 6, 2, timber)
    fill(detail, x + 1, 17, 4, 3, pile)
    detail:drawPixel(x + 1, 17, cream)
    detail:drawPixel(x + 4, 19, oak)
  end
  fill(detail, 14, 15, 2, 2, honey)
  fill(detail, 29, 15, 2, 2, honey)
end

local function walker(legs, torso, face, variant, phase)
  local other = variant == 2
  local shirt = other and color("719b96") or color("b9685d")
  local shirt_shadow = other and color("42646d") or shade
  local cap = other and color("daba7d") or color("80664c")
  local flesh = other and color("a97556") or color("e4ab7a")
  local bob = phase % 2 == 0 and 1 or 0
  local near = ({3, 1, -2, 0})[phase]
  local far = ({-2, 0, 3, 1})[phase]
  local far_y = phase == 2 and 24 or 25
  local near_y = phase == 4 and 24 or 25
  fill(legs, 17, 21 + bob, 6, 3, ink)
  fill(legs, 18 + far, 23, 2, far_y - 22, color("43504d"))
  fill(legs, 18 + far, far_y, 4, 2, ink)
  fill(legs, 20 + near, 23, 2, near_y - 22, color("52635c"))
  fill(legs, 20 + near, near_y, 4, 2, ink)
  fill(torso, 17, 16 + bob, 6, 7, ink)
  fill(torso, 18, 16 + bob, 5, 5, shirt)
  fill(torso, 18, 20 + bob, 5, 2, shirt_shadow)
  local swing = ({-1, 1, 3, 1})[phase]
  fill(torso, 19 + swing, 18 + bob, 2, 4, shirt_shadow)
  fill(torso, 19 + swing, 21 + bob, 2, 2, flesh)
  fill(face, 17, 10 + bob, 7, 7, ink)
  fill(face, 19, 12 + bob, 5, 4, flesh)
  fill(face, 17, 10 + bob, 7, 3, cap)
  fill(face, 18, 9 + bob, other and 5 or 4, 2, cap)
  fill(face, 21, 12 + bob, 4, 1, cap)
  face:drawPixel(23, 13 + bob, ink)
  face:drawPixel(24, 14 + bob, flesh)
  if other then fill(face, 18, 16 + bob, 5, 1, straw) end
end

local sprite = Sprite(width, height, ColorMode.RGB)
local base = sprite.layers[1]
base.name = "Timber and walking legs"
local primary = sprite:newLayer()
primary.name = "Canopies and coats"
local detail = sprite:newLayer()
detail.name = "Produce, faces and hats"

for index = 1, 10 do
  local frame = index == 1 and sprite.frames[1] or sprite:newEmptyFrame(index)
  local a, b, c = Image(width, height), Image(width, height), Image(width, height)
  if index <= 2 then
    stall(a, b, c, index == 2)
  else
    local phase = (index - 3) % 4 + 1
    frame.duration = phase % 2 == 0 and 0.10 or 0.14
    walker(a, b, c, index < 7 and 1 or 2, phase)
  end
  sprite:newCel(base, frame, a, Point(0, 0))
  sprite:newCel(primary, frame, b, Point(0, 0))
  sprite:newCel(detail, frame, c, Point(0, 0))
end
sprite:newTag(1, 1).name = "spice_stall"
sprite:newTag(2, 2).name = "herb_stall"
sprite:newTag(3, 6).name = "walker_coat"
sprite:newTag(7, 10).name = "walker_scarf"
sprite:saveAs(output)
assert(#sprite.frames == 10 and #sprite.tags == 4)
print("Aseprite market source written: 2 stalls and 8 walking frames")
