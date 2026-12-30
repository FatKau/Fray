extends "res://tools/make_neon_pixels.gd"
## Redraws only the city skylines. Signs need a window, so run without --headless.
func run() -> void:
	await cities()
	quit()
