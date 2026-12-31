extends Area2D

var velocity: Vector2 = Vector2.ZERO
var burn_stacks: int = 2
var burn_dps: float = 3.0
var explode_radius: float = 70.0
var life: float = 1.1
var _exploded: = false
var _targets: Array[Node2D] = []
var _feedback: Node2D
@onready var _run: Node = get_parent().get_parent()

func _ready() -> void :
	var mirror := _run != null and _run.has_meta(&"mirror_target")
	_feedback = preload("res://script/combat_feedback.gd").find(self)
	collision_layer = 0 if mirror else 4
	collision_mask = CombatTargets.target_mask(_run, 8)
	monitoring = true
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void :
	global_position += velocity * delta
	rotation += delta * 10.0
	life -= delta
	if life <= 0.0:
		_explode()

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
