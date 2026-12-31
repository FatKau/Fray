extends "res://tools/make_neon_pixels.gd"
## Redraws only the bullets, leaving all other art alone.
func run() -> void:
	shots()
	rock()
	quit()
