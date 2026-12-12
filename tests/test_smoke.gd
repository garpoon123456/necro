extends GutTest
## Proves TEST works: one pure function, no scene.


func test_integer_scale_fits_whole_pixels() -> void:
	var base := Vector2i(640, 360)
	assert_eq(PixelMath.integer_scale(Vector2i(1280, 720), base), 2)
	assert_eq(PixelMath.integer_scale(Vector2i(1920, 1080), base), 3)
	assert_eq(PixelMath.integer_scale(Vector2i(1366, 768), base), 2)
	assert_eq(PixelMath.integer_scale(Vector2i(500, 300), base), 1)
