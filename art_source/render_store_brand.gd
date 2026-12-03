extends SceneTree

const COVER := preload("res://art/whistlewood_cover.png")
const OUTPUT := "res://release/media/"


func _initialize() -> void:
	_render.call_deferred()


func _render() -> void:
	if "--covers-only" not in OS.get_cmdline_user_args() and not _icons():
		quit(1)
		return
	if DisplayServer.get_name() == "headless":
		quit()
		return
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	var success := await _cover("cover-landscape", Vector2i(1920, 1080))
	success = await _cover("cover-portrait", Vector2i(1000, 1500)) and success
	quit(0 if success else 1)


func _icons() -> bool:
	var source := FileAccess.get_file_as_string("res://art/railway_mark.svg")
	var dimensions := [16, 24, 32, 48, 64, 128, 256]
	var entries: Array[PackedByteArray] = []
	for width: int in dimensions:
		var raster := Image.new()
		if raster.load_svg_from_string(source, float(width) / 256.0) != OK:
			return false
		if width == 256 and raster.save_png("res://art/railway_mark.png") != OK:
			return false
		entries.append(raster.save_png_to_buffer())
	var icon := FileAccess.open("res://art/railway_mark.ico", FileAccess.WRITE)
	if icon == null:
		return false
	icon.store_16(0)
	icon.store_16(1)
	icon.store_16(entries.size())
	var offset := 6 + entries.size() * 16
	for index in entries.size():
		var width: int = dimensions[index]
		var encoded_width := width % 256
		icon.store_8(encoded_width)
		icon.store_8(encoded_width)
		icon.store_16(0)
		icon.store_16(1)
		icon.store_16(32)
		icon.store_32(entries[index].size())
		icon.store_32(offset)
		offset += entries[index].size()
	for payload in entries:
		icon.store_buffer(payload)
	return icon.get_error() == OK


func _cover(name: String, pixels: Vector2i) -> bool:
	var view := SubViewport.new()
	view.size = pixels
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var portrait := pixels.x < pixels.y
	var illustration := TextureRect.new()
	illustration.texture = COVER
	illustration.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	illustration.size = Vector2(pixels)
	if portrait:
		var width := float(pixels.y) * COVER.get_width() / COVER.get_height()
		illustration.stretch_mode = TextureRect.STRETCH_SCALE
		illustration.size.x = width
		illustration.position.x = 0.83 * (pixels.x - width)
	view.add_child(illustration)
	var shade := GradientTexture2D.new()
	shade.gradient = Gradient.new()
	shade.gradient.offsets = PackedFloat32Array([0.0, 0.44, 0.76])
	shade.gradient.colors = PackedColorArray([Color("#142b2a"), Color(0.077, 0.17, 0.16, 0.80), Color(0.077, 0.17, 0.16, 0.0)])
	shade.fill_to = Vector2(0, 1) if portrait else Vector2(1, 0)
	var overlay := TextureRect.new()
	overlay.texture = shade
	overlay.size = Vector2(pixels)
	view.add_child(overlay)
	var stack := VBoxContainer.new()
	stack.position = Vector2(65, 72) if portrait else Vector2(100, 201)
	stack.custom_minimum_size.x = 640
	stack.add_theme_constant_override("separation", 15)
	view.add_child(stack)
	var mark := DeskStyle.mark(98)
	mark.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	stack.add_child(mark)
	var title := DeskStyle.label("Switchyard\nExpress", 120 if portrait else 142, DeskStyle.PALE, true)
	title.add_theme_constant_override("line_spacing", -19)
	stack.add_child(title)
	var subtitle := DeskStyle.label("THE LAST WHISTLE", 41, DeskStyle.GOLD)
	subtitle.add_theme_font_override("font", DeskStyle.body_font(false))
	stack.add_child(subtitle)
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	var saved := image != null and image.save_jpg(OUTPUT + name + ".jpg", 0.95) == OK
	if saved:
		print("STORE COVER %s %s" % [name, image.get_size()])
	view.queue_free()
	await process_frame
	return saved
