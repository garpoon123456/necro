class_name PixelMath
## Pure helpers for the pixel-art screen.


## Largest whole-number scale at which `base` fits into `window` (at least 1).
static func integer_scale(window: Vector2i, base: Vector2i) -> int:
	if base.x <= 0 or base.y <= 0:
		return 1
	return maxi(1, mini(window.x / base.x, window.y / base.y))
