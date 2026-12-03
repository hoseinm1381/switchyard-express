extends RefCounted

const PREP_BLEND_SECONDS := 1.15
const BANK_TURN_SECONDS := 2.4

var track := ""
var events: Array = []


func _init(model: RailDispatch) -> void:
	for block: String in model.hazards:
		for event: Dictionary in model.hazards[block]:
			if event["type"] == "ducks":
				track = block
				events.append(event)
		if not events.is_empty():
			break


func bank_profile(seconds: float) -> Vector2:
	var last_end := -BANK_TURN_SECONDS
	var next_start := INF
	for event: Dictionary in events:
		var start := float(event["start"])
		var duration := float(event["duration"])
		var cycle := float(event.get("cycle", 0))
		if start > seconds:
			next_start = minf(next_start, start)
			continue
		if cycle > 0.0:
			start += floorf((seconds - start) / cycle) * cycle
			next_start = minf(next_start, start + cycle)
		last_end = maxf(last_end, start + duration)
	var released := smoothstep(0.0, BANK_TURN_SECONDS, seconds - last_end)
	var departure := smoothstep(0.0, BANK_TURN_SECONDS, next_start - seconds)
	return Vector2(released * departure, 1.0 - departure if last_end >= 0.0 else 0.0)


# Across and along the rails in board units, then facing angle and gait weight.
static func pose(index: int, passage: Vector2, crossing: bool, bank: Vector2, clock: float,
		preparation: float, preparing: bool, motion: bool) -> Vector4:
	var across := RailDispatch.duck_offset(index, passage.x)
	var lane := (float(index % 2) - 0.5) * 6.8
	var forward := 0.0 if passage.y > 0.0 else PI
	if not motion:
		return Vector4(across, lane, forward, 0.0)

	var clock_on_bank := preparation if preparing or crossing else clock
	var blend := 1.0 if preparing else bank.x
	var phase := clock_on_bank * (0.50 + index * 0.043) + index * 1.63
	var side := signf(across)
	var stride := sin(phase)
	var sweep := sin(phase * 0.77 + index * 0.81)
	var stagger := (float(index % 2) - 0.5) * 38.0
	var step := Vector2(side * (14.0 + 6.0 * stride), stagger + 12.0 * sweep)
	var travel := Vector2(side * 6.0 * cos(phase), 9.24 * cos(phase * 0.77 + index * 0.81))
	var gait := clampf(travel.length() * 0.083, 0.12, 0.86)
	if crossing and not preparing:
		# Fold the initial wandering positions back into the line while it is still on the bank.
		return Vector4(across + step.x * blend, lane + step.y * blend, lerp_angle(forward, travel.angle(), blend), 1.0)

	var facing := lerp_angle(forward + bank.y * PI, travel.angle(), blend)
	return Vector4(across + step.x * blend, lane + step.y * blend, facing, gait * blend)
