extends RefCounted

# A continuous stroll with slower browsing at one end and a quicker return.
static func offset(age: float, visitor: int, span: Vector2) -> Vector2:
	var phase := age * (0.63 + visitor * 0.026) + visitor * 2.19
	var turn := phase + 0.68 * sin(phase + visitor * 0.82)
	return Vector2(cos(turn), sin(turn)) * span


static func pace(age: float, visitor: int, span: Vector2) -> Vector2:
	return (offset(age + 0.04, visitor, span) - offset(age - 0.04, visitor, span)) / 0.08
