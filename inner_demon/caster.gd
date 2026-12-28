extends "res://script/player.gd"
## Supplies stats and combat signals to stolen equipment without input or collisions.
## The boss owns movement and the only HP bar.
var boss: CharacterBody2D
var initial_speed: float

func _enter_tree() -> void:
	if is_in_group("player"): remove_from_group("player")
	collision_layer = 0
	collision_mask = 0
	$Area2D.monitoring = false
	$Area2D.monitorable = false
	$Area2D.collision_layer = 0
	$Area2D.collision_mask = 0
	hide()

func _ready() -> void:
	initial_speed = SPEED
	_critical_rng.randomize()
	pick_shape.shape = pick_shape.shape.duplicate()
	pickup_range = pick_shape.shape.radius
	animated_sprite_2d.sprite_frames = boss.mirror.sprite_frames
	sync()
	set_physics_process(false)
	set_process(false)

func sync() -> void:
	global_position = boss.global_position
	player_health = boss.boss_current_health
	max_player_health = boss.health_max_value
	_facing_left = boss._facing_left
	if not dashing: last_move_direction = global_position.direction_to(boss.player.global_position)
	animated_sprite_2d.animation = boss.mirror.animation
	animated_sprite_2d.frame = boss.mirror.frame

func heal(amount: float) -> float:
	if amount <= 0 or not boss.vulnerable(): return 0.0
	sync()
	var gained := minf(max_player_health - player_health, effective_heal_amount(amount))
	if gained > 0:
		player_health += gained
		boss.boss_current_health = player_health
		boss.health_bar.set_health(player_health)
		_spawn_heal_popup(gained)
	return gained

func notify_damage_dealt(amount: float) -> void:
	sync()
	super.notify_damage_dealt(amount)

func begin_mirror_dash(direction: Vector2) -> void:
	sync()
	dashing = true
	dash_direction = direction
	last_move_direction = direction
	_emit_dash_skills()

func end_mirror_dash(completed: bool) -> void:
	if not dashing: return
	sync()
	dashing = false
	if completed: dash_completed.emit(global_position)
