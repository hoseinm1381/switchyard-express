-- Fogbrook props, lit from the upper left to match the station sprites.
local out = assert(app.params.output, "Pass --script-param output=<art_source folder>")
local function color(hex)
  return app.pixelColor.rgba(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16),
    tonumber(hex:sub(5, 6), 16), 255)
end

local palette = {}
for key, hex in pairs({
  I="263932", S="4b5444", W="eae0bf", B="a07150", N="725140",
  R="9f5756", P="d88c70", H="f4b278", G="677c50", L="a9a46c",
  D="3b5c62", T="62858a", A="c3d5c4", E="eab85f", F="f6d58b"
}) do
  palette[key] = color(hex)
end

local function rect(image, x, y, width, height, tint)
  for row = y, y + height - 1 do
    for col = x, x + width - 1 do image:drawPixel(col, row, palette[tint]) end
  end
end

local function grid(image, x, y, lines)
  for row, line in ipairs(lines) do
    for col = 1, #line do
      local tint = palette[line:sub(col, col)]
      if tint then image:drawPixel(x + col - 1, y + row - 1, tint) end
    end
  end
end

local function boat(hull, actor, trim, pose)
  grid(hull, 3, 18, {
    ".......IIIIIIIIIIIIII........",
    "......IWAAAAAAAAAAAAWI.......",
    ".....IWTWWWWTWWWWWTWWTI......",
    "..IIIIIBBBBIWTTIIBBBBBIII....",
    "IWWWWWWWWWWWWWWWWWWWWWWWWIIII",
    ".IBBBBBBBBBBBBBBBBBBBBBBBBBBNI",
    "..IPPRRRRRRRRRRRRRRRRRRRRRRRNI",
    "...IRRRPPPRRRRPPPRRRRPPPRRNNI",
    "....INNNNNNNNNNNNNNNNNNNNNI..",
    ".....IIIIIIIIIIIIIIIIIIIII..."
  })
  rect(hull, 27, 15, 3, 7, "I")
  rect(hull, 26, 15, 4, 2, "D")
  rect(hull, 22, 24, 4, 2, "E")
  grid(actor, 14, 7, {
    "...III.........",
    "..IWAAII.......",
    ".IWWAAIIII.....",
    "...IDDDI.......",
    "...IHPPPI......",
    "...IHIPI.......",
    "....IHHI.......",
    "...IDTTDI......",
    "..IATTTDDI.....",
    "..IDDDDDDI.....",
    "...IIIIII......"
  })
  local salutes = {
    {"DDI..", ".DDI.", "..DHI"},
    {"..HHI", ".HII.", "DDI.."},
    {"..IHH", "..HI.", ".DI..", "DDI.."},
    {"...HI", "..HH.", ".DI..", "DDI.."}
  }
  grid(actor, 21, pose == 1 and 15 or 12, salutes[pose])
  rect(trim, 9, 28, 14, 1, "T")
  rect(trim, 6 + pose, 30, 8, 1, "A")
  rect(trim, 28, 30 + pose % 2, 7, 1, "T")
  rect(trim, 28, 13 - pose % 3, 3, 1, "W")
end

local function clock(body, actor, trim, revealed)
  rect(body, 16, 17, 5, 16, "I")
  rect(body, 17, 19, 2, 13, "N")
  grid(body, 7, 3, {
    "......IIIIIIII......", "....IINBBBBBNII....", "...INNBBBBBBBNNI...",
    "..INBEEEFFFFEBNNI..", ".INBEWWWWWWWEEBNNI.", "INBEWWWWWWWWWEEBNNI",
    "INBEWWWWWWWWWEEBNNI", "INBEWWWWWWWWAEEBNNI", "INBEAWWWWWWWAEENNNI",
    ".INBEAWWWWWAAEENNI.", "..INBEAAAAAAEENNI..", "...INNNNNNNNNNNI...",
    "....IINNNNNNNII....", "......IIIIIIII......"
  })
  if revealed then
    rect(trim, 16, 8, 1, 5, "I")
    rect(trim, 13, 12, 4, 1, "I")
    grid(trim, 13, 22, {"IIIIIIIIIII", "IFNNNFNFFFI", "IFNNNFNFNNI", "IFFNNFNFFNI", "IFNNNFNFNNI", "IFFNNFNFFFI", "IIIIIIIIIII"})
  else
    grid(actor, 7, 5, {"...GGLLGG..", "..GLLGGGLGG.", ".GLGGGGGGLG.", "GLGGGGGGGLGG", "GGGLGGGGGGG.", ".GGGGGGLLG..", "..GGLGGGG...", "...GGGLGG...", "....GGGLG...", ".....GGG....", "......GGL...", ".......LG..."})
    grid(trim, 22, 9, {"..GLG.", ".GLGG.", "GGGGLG", "GGGGLG", ".GGGG.", "GLGG..", "GGGG..", ".GLG.."})
  end
end

local function crate(body, _, trim)
  grid(body, 7, 12, {
    "...........IIIIII............", ".....IIIIIIIPPHHPIIIII.......",
    "....IPPHHPPPPHPPPHHPPPI.....", "...IIPPHPPPIIPPPPHHHHPPI....",
    "..INIPPHHHHPPPPPHPPHHHPPNI..", ".INBBBBBBBBBBBBBBBBBBBBBNNI.",
    "INBEEEEEEEEEEEEEEEEEEEBBNNNI", "INBEBNBBBBBBBBBBBBBNBEBBNNNI",
    "INBEBNBNBBBBBBBBBNBNBEBBNNNI", "INBEBNBBNBBBBBBBNBBNBEBBNNNI",
    "INBEBNBBBNBBBBBNBBBNBEBBNNNI", "INBEEEEEEEEEEEEEEEEEEEBBNNNI",
    ".INNNNNNNNNNNNNNNNNNNNNNNNI.", "..IIIIIIIIIIIIIIIIIIIIIIII.."
  })
  grid(trim, 14, 17, {"..GL.", ".GL..", "GG...", ".....", "..L.."})
end

local sprite = Sprite(40, 34, ColorMode.RGB)
local body = sprite.layers[1]
body.name = "Boat hull, platform clock and orchard crate"
local actor = sprite:newLayer()
actor.name = "Captain and ivy"
local trim = sprite:newLayer()
trim.name = "Wake, clock hands and fruit highlights"
for index = 1, 7 do
  local frame = index == 1 and sprite.frames[1] or sprite:newEmptyFrame(index)
  local a, b, c = Image(40, 34), Image(40, 34), Image(40, 34)
  frame.duration = ({0.24, 0.17, 0.26, 0.21, 0.12, 0.12, 0.12})[index]
  if index <= 4 then boat(a, b, c, index)
  elseif index <= 6 then clock(a, b, c, index == 6)
  else crate(a, b, c) end
  sprite:newCel(body, frame, a, Point(0, 0))
  sprite:newCel(actor, frame, b, Point(0, 0))
  sprite:newCel(trim, frame, c, Point(0, 0))
end
sprite:newTag(1, 4).name = "captain_salute"
sprite:newTag(5, 5).name = "ivy_clock_covered"
sprite:newTag(6, 6).name = "ivy_clock_revealed"
sprite:newTag(7, 7).name = "orchard_crate"
sprite:saveAs(out .. "/fogbrook_moments.aseprite")
