extends "res://tools/make_neon_pixels.gd"
## Redraws only the dolphin, leaving all other art alone.
func run() -> void:
	dolphin()
	dolphin_turn()
	quit()
