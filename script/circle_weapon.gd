extends Node2D

@export var weapon_scene: PackedScene
@export var num_weapons: = 3
@export var radius: = 40.0
@export var rotation_speed: = 1.0
@export var player: CharacterBody2D
const MAX_WEAPONS: = 12
const MAX_ROTATION_SPEED: = 5.0
var current_level: = 0
var card_level: = 1
var _base_count: = 3
var _base_rotation: = 1.0

func _ready() -> void :
	if get_parent().has_meta(&"mirror_target") and is_instance_valid(player):
		global_position = player.global_position
	_base_count = clampi(num_weapons, 1, MAX_WEAPONS)
	_base_rotation = rotation_speed * 1.18
	rotation_speed = rotation_for(card_level)
	spawn_weapons()

func spawn_weapons() -> void :
	num_weapons = clampi(num_weapons, 1, MAX_WEAPONS)
	while get_child_count() > num_weapons:
		var excess: = get_child(get_child_count() - 1)
		remove_child(excess)
		excess.queue_free()
	while get_child_count() < num_weapons:
		add_child(weapon_scene.instantiate())
	for i in range(get_child_count()):
		var book: = get_child(i) as Node2D
		book.position = Vector2.RIGHT.rotated(TAU * i / num_weapons) * radius
		book.setLevel(current_level, card_level)
	queue_redraw()

func _draw() -> void:
	# These trails rotate with the ring. Only rebuild when the book count changes.
	for i in num_weapons:
		var end := TAU * i / num_weapons - 0.13
		var start := end - minf(0.65, TAU * 0.58 / num_weapons)
		draw_arc(Vector2.ZERO, radius, start, end, 8, Color(GamePalette.BOOK_TAN, 0.24), 4.0)
		draw_arc(Vector2.ZERO, radius, lerpf(start, end, 0.3), end, 6, Color(GamePalette.WEATHER_SUN, 0.8), 1.6)
		draw_arc(Vector2.ZERO, radius + 5.0, start - 0.05, lerpf(start, end, 0.36), 4, Color(GamePalette.BOOK_TAN, 0.56), 1.2)

func _process(delta: float) -> void :
	if not is_instance_valid(player):
		return
	rotation = fposmod(rotation + rotation_speed * delta, TAU)
	global_position = player.global_position

func start_unequipped() -> void:
	card_level = 0
	num_weapons = 0
	queue_redraw()
	set_process(false)
	for book in get_children():
		remove_child(book)
		book.queue_free()

func handle_level_up(character_level: int) -> void :
	set_process(true)
	card_level += 1
	current_level = maxi(current_level, character_level)
	num_weapons = count_for(card_level)
	rotation_speed = rotation_for(card_level)
	spawn_weapons()

func count_for(rank: int) -> int:
	return mini(_base_count + rank - 1, MAX_WEAPONS)

func rotation_for(rank: int) -> float:
	return minf(_base_rotation * (1.0 + 0.1 * (rank - 1)), MAX_ROTATION_SPEED)
