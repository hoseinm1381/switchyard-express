-- Four ribbon duck cycles and a miniature stationmaster for Whistlewood.
local out = assert(app.params.output, "Pass --script-param output=<art_source folder>")

local function color(hex)
  return app.pixelColor.rgba(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16),
    tonumber(hex:sub(5, 6), 16), 255)
end

local function rect(image, x, y, w, h, tint)
  for row = y, y + h - 1 do
    for col = x, x + w - 1 do image:drawPixel(col, row, tint) end
  end
end

local function oval(image, x, y, rx, ry, tint)
  for row = y - ry, y + ry do
    for col = x - rx, x + rx do
      if ((col - x) / rx)^2 + ((row - y) / ry)^2 <= 1 then
        image:drawPixel(col, row, tint)
      end
    end
  end
end

local function ducks()
  local outline, cream = color("4e4539"), color("f7e8bf")
  local palette = {A=outline, B=color("eea44e"), C=cream, D=color("bfab8a"),
    E=color("fff3d6"), F=cream, G=color("303437")}
  local base = {"........AAA..", ".......ACECA.", ".......ACGCBBA", "......AACCCBBA",
    "..A..ACCFCCA..", ".ACAACCFFCA...", ".ACCCCCCCDA...", "..ACCCECDA....", "...AAADAA....."}
  local feet = {{".....BB.......", "....BB........"}, {"....B.B.......", "...B...B......"},
    {"....BB........", ".....BBB......"}, {"......BB......", ".....B.B......"}}
  local ribbons = {{"4f8eb6", "a6d1df"}, {"ad5c74", "e3919c"},
    {"75875a", "b9c88a"}, {"9974b2", "cfaddf"}}
  local sprite = Sprite(56, 64, ColorMode.RGB)
  local body = sprite.layers[1]
  body.name = "Ducks and four walk poses"
  local trim = sprite:newLayer()
  trim.name = "Edna's blue ribbon and the parade ribbons"
  local body_image, ribbon_image = Image(56, 64, ColorMode.RGB), Image(56, 64, ColorMode.RGB)
  for row, shades in ipairs(ribbons) do
    for frame, legs in ipairs(feet) do
      local x, y = (frame - 1) * 14, (row - 1) * 16
      local function draw_grid(values, top)
        for j, line in ipairs(values) do
          for i = 1, #line do
            local tint = palette[line:sub(i, i)]
            if tint then body_image:drawPixel(x + i - 1, y + top + j - 1, tint) end
          end
        end
      end
      draw_grid(base, 2)
      draw_grid(legs, 11)
      local knot, light = color(shades[1]), color(shades[2])
      rect(ribbon_image, x + 6, y + 6, 4, 1, knot)
      rect(ribbon_image, x + 8, y + 7, 2, 1, knot)
      ribbon_image:drawPixel(x + 7, y + 7, light)
      ribbon_image:drawPixel(x + 6, y + 8, knot)
      ribbon_image:drawPixel(x + 7, y + 7 + frame % 2, knot)
    end
  end
  sprite:newCel(body, 1, body_image, Point(0, 0))
  sprite:newCel(trim, 1, ribbon_image, Point(0, 0))
  sprite:saveAs(out .. "/duck_parade.aseprite")
end

local function stationmaster(body, uniform, detail, pose)
  local ink, brass = color("28302c"), color("e4b56b")
  local olive, pale = color("a2aa71"), color("cbd089")
  local wood, oak = color("644638"), color("a87851")
  local green, navy = color("536450"), color("344c49")
  rect(body, 2, 27, 34, 3, ink)
  rect(body, 4, 25, 27, 3, oak)
  rect(body, 6, 28, 3, 4, wood)
  rect(body, 27, 28, 3, 4, wood)
  oval(body, 14, 21, 10, 8, ink)
  oval(body, 14, 20, 9, 7, green)
  oval(body, 13, 19, 7, 5, olive)
  rect(body, 7, 24, 12, 3, green)
  rect(uniform, 19, 18, 9, 10, ink)
  rect(uniform, 20, 18, 7, 9, navy)
  rect(uniform, 24, 20, 2, 4, brass)
  rect(uniform, 24, 27, 9, 3, ink)
  rect(uniform, 23, 27, 7, 1, olive)
  local rise = ({0, 2, 6, 7})[pose]
  local head_y = 17 - rise
  oval(body, 27, head_y, 7, 6, ink)
  oval(body, 27, head_y, 6, 5, olive)
  oval(body, 29, head_y + 1, 4, 3, pale)
  rect(uniform, 21, head_y - 8, 11, 5, ink)
  rect(uniform, 22, head_y - 7, 9, 3, navy)
  rect(uniform, 22, head_y - 4, 10, 1, brass)
  rect(uniform, 27, head_y - 3, 8, 2, ink)
  if pose <= 2 then
    rect(detail, 28, head_y + 1, 3, 1, ink)
  else
    rect(detail, 28, head_y, 2, 2, ink)
    detail:drawPixel(31, head_y + 3, ink)
    detail:drawPixel(32, head_y + 3, ink)
  end
  if pose == 4 then
    rect(uniform, 27, 18, 7, 4, navy)
    rect(uniform, 32, 14, 4, 6, navy)
    rect(body, 33, 12, 3, 4, pale)
  else
    rect(uniform, 24, 20, 6, 3, navy)
    rect(body, 28, 22, 4, 2, pale)
  end
end

local function postbag(body, paper, detail)
  local ink, oak = color("594137"), color("b78556")
  local dark, pale = color("705d48"), color("ecd4a4")
  oval(body, 17, 22, 11, 9, ink)
  oval(body, 17, 21, 10, 8, oak)
  rect(body, 11, 13, 12, 4, dark)
  rect(body, 12, 14, 10, 1, pale)
  rect(body, 12, 12, 11, 2, ink)
  rect(paper, 17, 5, 19, 15, ink)
  rect(paper, 18, 6, 17, 13, pale)
  rect(detail, 19, 7, 15, 9, color("aa9166"))
  rect(detail, 19, 15, 15, 1, dark)
  rect(detail, 21, 10, 4, 4, ink)
  rect(detail, 24, 11, 7, 3, ink)
  rect(detail, 29, 8, 2, 3, ink)
  detail:drawPixel(22, 11, pale)
  detail:drawPixel(23, 14, ink)
  detail:drawPixel(29, 14, ink)
  rect(detail, 21, 17, 8, 1, color("9d805f"))
end

local function moments()
  local sprite = Sprite(40, 34, ColorMode.RGB)
  local body = sprite.layers[1]
  body.name = "Shell, face, bench and postbag"
  local primary = sprite:newLayer()
  primary.name = "Uniform, cap and photo paper"
  local detail = sprite:newLayer()
  detail.name = "Eyes and image details"
  for index = 1, 5 do
    local frame = index == 1 and sprite.frames[1] or sprite:newEmptyFrame(index)
    frame.duration = ({0.38, 0.22, 0.20, 0.45, 0.10})[index]
    local a, b, c = Image(40, 34), Image(40, 34), Image(40, 34)
    if index < 5 then stationmaster(a, b, c, index) else postbag(a, b, c) end
    sprite:newCel(body, frame, a, Point(0, 0))
    sprite:newCel(primary, frame, b, Point(0, 0))
    sprite:newCel(detail, frame, c, Point(0, 0))
  end
  sprite:newTag(1, 2).name = "sleeping"
  sprite:newTag(3, 4).name = "wake_up"
  sprite:newTag(5, 5).name = "postbag_photo"
  sprite:saveAs(out .. "/whistlewood_moments.aseprite")
end

ducks()
moments()
