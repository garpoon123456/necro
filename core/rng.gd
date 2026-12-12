extends Node
## The one seeded RNG for gameplay. Never use the global randf()/randi() in systems.
## Seed: `--seed N` after `--` on the command line, otherwise random.

var gen := RandomNumberGenerator.new()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--seed")
	if i >= 0 and i + 1 < args.size():
		set_seed(int(args[i + 1]))
	else:
		gen.randomize()


func set_seed(value: int) -> void:
	gen.seed = value


func randf() -> float:
	return gen.randf()


func randf_range(a: float, b: float) -> float:
	return gen.randf_range(a, b)


func randi_range(a: int, b: int) -> int:
	return gen.randi_range(a, b)
