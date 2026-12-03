extends TextureRect

const VALLEY := preload("res://art/campaign_valley.webp")
const LANDMARKS := [0.13, 0.27, 0.42, 0.59, 0.74, 0.89]


func configure(region: int, minimum_height: float) -> void:
	var dimensions := VALLEY.get_size()
	var view := AtlasTexture.new()
	view.atlas = VALLEY
	var width := dimensions.x * 0.32
	var left := clampf(dimensions.x * float(LANDMARKS[region]) - width * 0.5, 0.0, dimensions.x - width)
	view.region = Rect2(left, dimensions.y * 0.07, width, dimensions.y * 0.88)
	view.filter_clip = true
	texture = view
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	custom_minimum_size.y = minimum_height
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
