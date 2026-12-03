extends RefCounted

const ART := {
	"back": preload("res://art/ui/storybook/back.svg"),
	"board": preload("res://art/ui/storybook/board.svg"),
	"brief": preload("res://art/ui/storybook/brief.svg"),
	"cargo": preload("res://art/ui/storybook/cargo.svg"),
	"clock": preload("res://art/ui/storybook/clock.svg"),
	"dead_end": preload("res://art/ui/storybook/dead_end.svg"),
	"duck": preload("res://art/ui/storybook/duck.svg"),
	"emergency": preload("res://art/ui/storybook/emergency.svg"),
	"endless": preload("res://art/ui/storybook/endless.svg"),
	"garage": preload("res://art/ui/storybook/garage.svg"),
	"hint": preload("res://art/ui/storybook/hint.svg"),
	"impact": preload("res://art/ui/storybook/impact.svg"),
	"locked": preload("res://art/ui/storybook/locked.svg"),
	"medal": preload("res://art/ui/storybook/medal.svg"),
	"passenger": preload("res://art/ui/storybook/passenger.svg"),
	"pause": preload("res://art/ui/storybook/pause.svg"),
	"pennant": preload("res://art/ui/storybook/pennant.svg"),
	"trophy": preload("res://art/ui/storybook/trophy.svg"),
	"play": preload("res://art/ui/storybook/play.svg"),
	"repair": preload("res://art/ui/storybook/repair.svg"),
	"report": preload("res://art/ui/storybook/report.svg"),
	"reset": preload("res://art/ui/storybook/reset.svg"),
	"route": preload("res://art/ui/storybook/route.svg"),
	"runaway": preload("res://art/ui/storybook/runaway.svg"),
	"settings": preload("res://art/ui/storybook/settings.svg"),
	"shop": preload("res://art/ui/storybook/shop.svg"),
	"signal": preload("res://art/ui/storybook/signal.svg"),
	"signal_hold": preload("res://art/ui/storybook/signal_hold.svg"),
	"speed": preload("res://art/ui/storybook/speed.svg"),
}


static func decorate(button: Button, id: String) -> Button:
	button.icon = ART[id]
	button.add_theme_constant_override("icon_max_width", 19 if DeskStyle.compact else 23)
	button.tooltip_text = button.text
	button.accessibility_name = button.text
	return button


static func stamp(id: String, width: float) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = ART[id]
	icon.custom_minimum_size = Vector2.ONE * width
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon
