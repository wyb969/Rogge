extends Area2D
const SPEED = 1200
const PIERCE_LIFETIME := 0.6
const IMPACT_TINT := Color(0.9066228, 0.3632029, 0.21004057)
var bullet_damage: int = 100
var has_lightning: bool = true:
	set(value):
		has_lightning = value

@onready var sprite_2d: Sprite2D = $Sprite2D
@onready var collision_shape_2d: CollisionShape2D = $CollisionShape2D

@export var chain_lightning_scene: PackedScene
var lightning_damage: = 10.0
var lightning_chain_count: = 3
var lightning_range: = 160.0

var pierce: = 0
var hit_enemies: = {}
var life_left: = 3.0
var _light_owner: Node
var _impact_tint := IMPACT_TINT
@onready var _run: Node = get_parent().get_parent()

var velocity: Vector2 = Vector2(10, 0)

func _ready() -> void :
	collision_mask = CombatTargets.target_mask(_run, collision_mask)
	if _run != null and _run.has_meta(&"mirror_target"):
		_impact_tint = GamePalette.HURT_FLASH_RED
		collision_layer = 0
		return
	add_to_group("player_projectile")
	_light_owner = preload("res://script/combat_lighting.gd").find(self)
	if _light_owner != null: _light_owner.register_bullet(self)



func _exit_tree() -> void :
	if is_instance_valid(_light_owner): _light_owner.unregister(self)

func _physics_process(delta: float) -> void :
	life_left -= delta
	if life_left <= 0.0:
		queue_free()
		return
	global_position = global_position + velocity.normalized() * SPEED * delta

func setVelocity(v: Vector2) -> void :
	velocity = v
	global_rotation = velocity.angle()

func setBulletDemage(d: int) -> void :
	bullet_damage = d


func _on_visible_on_screen_notifier_2d_screen_exited() -> void :
	queue_free()


func _on_body_entered(body: Node2D) -> void :
	if not CombatTargets.accepts(body, _run):
		return

	if hit_enemies.has(body):
		return
	hit_enemies[body] = true
	if pierce <= 0:
		queue_free()
	else:
		pierce -= 1
		# The former one-shot emitter retired the bullet 0.6 s after first
		# contact. Subsequent hits must not extend that deadline.
		life_left = minf(life_left, PIERCE_LIFETIME)
	var feedback: Node = _run.get("combat_feedback") if _run != null else null
	if feedback != null:
		feedback.spray(to_global(Vector2(-7.5, 0)), velocity, _impact_tint, 6, 240.0)

	if body.has_method("apply_hit"):
		body.apply_hit({
			"hitstop": false,
			"damage": bullet_damage, 
			"direction": velocity.normalized(), 
			"effect": "aws", 
			"lightning_damage": bullet_damage * 0.5, 
			"chain_count": 3, 
			"chain_range": 180.0, 
			"duration": 3.0, 
			"source": self
	})

	if has_lightning:
		spawn_chain_lightning(body)

func spawn_chain_lightning(first_enemy: Node2D) -> void :
	# Lightning cannot jump twice to the same target. A mirror has no second opponent.
	if chain_lightning_scene == null or _run == null or _run.has_meta(&"mirror_target"):
		return
	var container := _run.get_node_or_null("EffectContainer")
	if container == null: return
	var owner: = container.get_parent()
	var effect: Node2D
	if owner.has_method("acquire_chain_lightning"):
		effect = owner.acquire_chain_lightning()
	else:
		effect = chain_lightning_scene.instantiate()
		container.add_child(effect)
	if effect == null: return

	effect.start_chain(first_enemy, {
		"damage": lightning_damage, 
		"chain_count": lightning_chain_count, 
		"chain_range": lightning_range, 
		"enemy_group": "EnemyGroup"
	})
