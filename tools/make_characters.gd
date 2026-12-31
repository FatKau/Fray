extends "res://tools/make_neon_pixels.gd"
## Redraws only the four characters, leaving all other art alone.
func run() -> void:
	characters()
	dolphin_turn()
	quit()
