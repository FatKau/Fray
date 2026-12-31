@tool
class_name ArenaItem extends ArenaCrate
## A piece of office furniture: a loose block that breaks when it has been shot enough. Tall ones can be knocked over,
## chairs roll, and lamps hang until their cord is shot. The position is its top-left corner.
## kind -> [size, shot damage it takes]. A standard shot does 35.
const KINDS := {"desk": [Vector2(240, 84), 100.0], "computer": [Vector2(70, 64), 30.0], "chair": [Vector2(62, 100), 60.0], "cabinet": [Vector2(64, 170), 130.0],
	"printer": [Vector2(120, 110), 90.0], "lamp": [Vector2(110, 70), 30.0], "cooler": [Vector2(50, 124), 60.0], "plant": [Vector2(54, 96), 30.0],
	"bin": [Vector2(44, 54), 20.0], "vending": [Vector2(100, 190), 180.0], "sofa": [Vector2(220, 80), 120.0], "paper": [Vector2(70, 48), 20.0], "coffee": [Vector2(60, 70), 30.0], "books": [Vector2(90, 56), 40.0]}
@export_enum("desk", "computer", "chair", "cabinet", "printer", "lamp", "cooler", "plant", "bin", "vending", "sofa", "paper", "coffee", "books") var kind := "desk":
	set(v):
		kind = v
		size = KINDS[v][0]
