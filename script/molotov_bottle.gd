extends Area2D

const SPIN := 10.0
const WICK := Vector2(1.4, -10)

var velocity: Vector2 = Vector2.ZERO
var burn_stacks: int = 2
var burn_dps: float = 3.0
var explode_radius: float = 70.0
var life: float = 1.1
var _exploded: = false
var _targets: Array[Node2D] = []
var _feedback: Node2D
var _elapsed := 0.0
var _flame := GamePalette.ENEMY_ORANGE
@onready var _run: Node = get_parent().get_parent()

func _ready() -> void :
	var mirror := _run != null and _run.has_meta(&"mirror_target")
	z_index = 9
	if mirror: _flame = Color("ff5262")
	_feedback = preload("res://script/combat_feedback.gd").find(self)
	collision_layer = 0 if mirror else 4
	collision_mask = CombatTargets.target_mask(_run, 8)
	monitoring = true
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void :
	global_position += velocity * delta
	rotation += delta * SPIN
	_elapsed += delta
	queue_redraw()
	life -= delta
	if life <= 0.0:
		_explode()

func _draw() -> void:
	# Trace the wick, including the bottle's spin. Sparks drift upwards
	# in world space even while the sprite is upside down.
	var up := Vector2.UP.rotated(-rotation)
	var travel := velocity.rotated(-rotation)
	for i in range(5, 0, -1):
		var delay := i * 0.018
		if _elapsed < delay: continue
		var at := WICK.rotated(-SPIN * delay) - travel * delay + up * (delay * 92)
		var size := Vector2.ONE * (4.0 - 0.5 * i)
		draw_rect(Rect2(at - size * 0.5, size), Color(_flame, 1.0 - i * 0.14))
	var pulse := sin(_elapsed * 47.0)
	draw_circle(WICK, 7.0 + pulse, Color(_flame, 0.25))
	draw_circle(WICK + up * (2.0 + pulse), 3.4, _flame)
	draw_circle(WICK, 2.2, Color("fff4b4"))

func _on_body_entered(body: Node2D) -> void :
	if CombatTargets.accepts(body, _run):
		_explode()

func _explode() -> void :
	if _exploded or not is_inside_tree() or is_queued_for_deletion():
		return
	_exploded = true
	set_physics_process(false)
	set_deferred("monitoring", false)
	_spawn_burst_fx()
	_targets.clear()
	CombatTargets.fill_in_radius(global_position, explode_radius * explode_radius, _run, _targets)
	for enemy in _targets:
		if not CombatTargets.accepts(enemy, _run):
			continue
		if enemy.has_method("apply_hit"):
			enemy.apply_hit({
				"attack": &"molotov",
				"damage": burn_dps * 1.5, 
				"direction": (enemy.global_position - global_position).normalized(), 
				"effect": "burn", 
				"burn_stacks": burn_stacks, 
				"burn_dps": burn_dps, 
				"source": self
			})
		elif enemy.has_method("apply_burn"):
			enemy.apply_burn({
				"burn_stacks": burn_stacks, 
				"burn_dps": burn_dps
			})
	queue_free()

func _spawn_burst_fx() -> void :
	if not is_instance_valid(_feedback): return
	var tint := Color("#ff5262") if _run.has_meta(&"mirror_target") else Color(1,0.45,0.15)
	_feedback.spray(global_position,Vector2.ZERO,tint,18,140)
