extends PanelContainer

const ICON := preload("res://art/ui/rail_coin.svg")


func configure(amount: int, points: int, gain := false, framed := false) -> void:
	var rim := Color("#946942") if framed else Color.TRANSPARENT
	var fill := Color("#322820") if framed else Color.TRANSPARENT
	add_theme_stylebox_override("panel", DeskStyle.box(fill, rim, 16, 11 if framed else 0, 4 if framed else 0))
	var localized := Strap.count("count.coins", amount)
	accessibility_name = localized
	tooltip_text = localized
	mouse_filter = Control.MOUSE_FILTER_PASS
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	var coin := TextureRect.new()
	coin.texture = ICON
	coin.custom_minimum_size = Vector2.ONE * (points + 7)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(coin)
	var copy := ("+" if gain and amount > 0 else "") + Strap.number(amount)
	row.add_child(DeskStyle.label(copy, points, DeskStyle.GOLD, true))

