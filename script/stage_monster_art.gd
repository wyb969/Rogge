extends RefCounted

# Each row is a species from the baked atlas; five consecutive strips hold four poses each.
const SHEETS: Array[Texture2D] = [
	preload("res://rogge_art/pixel-monsters/kitchen.png"),
	preload("res://rogge_art/pixel-monsters/stationery.png"),
	preload("res://rogge_art/pixel-monsters/fastfood.png"),
	preload("res://rogge_art/pixel-monsters/appliances.png"),
	preload("res://rogge_art/pixel-monsters/furniture.png"),
	preload("res://rogge_art/pixel-monsters/zoo.png"),
	preload("res://rogge_art/pixel-monsters/dino.png"),
	preload("res://rogge_art/pixel-monsters/vegetables.png"),
]
# One-based row in the approved four-character family for each ROLE_SLOT.
# Each stage keeps a single theme. Heavy and fast profiles stay recognizable.
const SPECIES = [
	[1, 4, 4, 2, 3, 3, 1, 2], # pan / kettle / cleaver / hotpot
	[2, 4, 4, 1, 3, 3, 2, 1], # pencil / eraser / scissors / stapler
	[2, 1, 1, 4, 3, 3, 2, 4], # burger / fries / pizza / soda
	[1, 2, 2, 4, 3, 3, 1, 4], # TV / washer / fan / toaster
	[4, 1, 1, 2, 3, 4, 2, 1], # armchair / lamp / clock / drawers
	[4, 2, 2, 1, 3, 3, 1, 4], # fox / elephant / rhino / penguin
	[1, 3, 3, 4, 2, 1, 4, 3], # rex / triceratops / stego / pterosaur
	[2, 3, 3, 4, 1, 1, 4, 2], # carrot / radish / broccoli / eggplant
]
const ROLE_SLOT = {
	"chaser": 0, "chaser_brute": 1, "tank": 2, "ranged": 3,
	"dasher": 4, "blade_mantis": 5, "boomerang_imp": 6, "spore_bomber": 7,
}

var _rng := RandomNumberGenerator.new()
var _series: Array[int] = []

func _init() -> void:
	# This draw belongs only to art. Never advance combat or spawn RNG.
	var remaining := range(SHEETS.size())
	while not remaining.is_empty():
		_series.append(remaining.pop_at(_rng.randi_range(0, remaining.size() - 1)))

func apply(actor: Node, stage: int, data: EnemyData) -> void:
	var series := _series[clampi(stage, 1, _series.size()) - 1]
	var slot: int = ROLE_SLOT.get(data.title, 0)
	var row: int = SPECIES[series][slot] - 1
	actor.set_walk_sheet(SHEETS[series], row, 1, _rng.randf_range(0.0, TAU))
