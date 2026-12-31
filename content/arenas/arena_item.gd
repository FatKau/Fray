@tool
class_name ArenaItem extends ArenaCrate
## A piece of office furniture: a loose block that breaks when it has been shot enough. Tall ones can be knocked over,
## chairs roll, and lamps hang until their cord is shot. The position is its top-left corner.
## kind -> [size, shot damage it takes]. A standard shot does 35, so everything stands at least one and shows the cracks.
const KINDS := {"desk": [Vector2(240, 84), 100.0], "computer": [Vector2(70, 64), 40.0], "chair": [Vector2(62, 100), 60.0], "cabinet": [Vector2(64, 170), 130.0],
	"printer": [Vector2(120, 110), 90.0], "lamp": [Vector2(110, 70), 40.0], "cooler": [Vector2(50, 124), 60.0], "plant": [Vector2(54, 96), 40.0],
	"bin": [Vector2(44, 54), 40.0], "vending": [Vector2(100, 190), 180.0], "sofa": [Vector2(220, 80), 120.0], "paper": [Vector2(70, 48), 40.0],
	"coffee": [Vector2(60, 70), 40.0], "books": [Vector2(90, 56), 40.0], "whiteboard": [Vector2(150, 124), 60.0], "boxes": [Vector2(80, 70), 40.0],
	"fan": [Vector2(60, 104), 40.0], "phone": [Vector2(48, 32), 40.0], "tank": [Vector2(120, 78), 60.0], "shredder": [Vector2(56, 74), 60.0],
	"extinguisher": [Vector2(34, 64), 40.0], "trophy": [Vector2(42, 58), 40.0]}
@export_enum("desk", "computer", "chair", "cabinet", "printer", "lamp", "cooler", "plant", "bin", "vending", "sofa", "paper", "coffee", "books", "whiteboard", "boxes", "fan", "phone", "tank", "shredder", "extinguisher", "trophy") var kind := "desk":
	set(v):
		kind = v
		size = KINDS[v][0]
