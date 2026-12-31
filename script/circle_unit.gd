extends Node2D

var self_rotate_degree: float = 2.0
var weapon_demage: float = damage_for(0, 1)
var current_level: int = 0
var _recoil := 0.0
@onready var _run: Node = get_parent().get_parent()
@onready var _mirror := _run != null and _run.has_meta(&"mirror_target")

func _ready() -> void :
	$Area2D.collision_mask = CombatTargets.target_mask(_run, $Area2D.collision_mask)
	if _mirror: $Area2D.collision_layer = 0
	$Sprite2D.material = preload("res://script/visual_style.gd").book_material()
	$Sprite2D.scale = Vector2.ONE * 0.75


func _process(delta: float) -> void :
	rotation = rotation + self_rotate_degree * delta
	if _recoil > 0.0:
		_recoil = maxf(0.0, _recoil - delta * 7.5)
		$Sprite2D.scale = Vector2.ONE * (0.75 + 0.17 * _recoil)
		$Sprite2D.rotation = -0.38 * _recoil

func set_rotate_degree(degree: float):
	self_rotate_degree = degree

func setLevel(lev: int, cards: int = 1) -> void :
	current_level = maxi(0, lev)


	weapon_demage = damage_for(current_level, cards)

static func damage_for(character_level: int, cards: int) -> float:
	# Lift the opening orbit without multiplying the late quadratic growth.
	return (8.0 + 0.60 * character_level + 0.075 * character_level * character_level) * (1.0 + 0.15 * maxi(cards - 1, 0))

func _on_area_2d_body_entered(body: Node2D) -> void :
	# Normal books also hit stage objects outside EnemyGroup.
	if _mirror or body.is_in_group(&"mirror_target"):
		if not CombatTargets.accepts(body, _run): return
	if body.has_method("apply_hit"):
		_recoil = 1.0
		var player: Node = get_parent().get("player") if get_parent() else null
		AudioManager.attacks.cast("circle")
		body.apply_hit({
			"attack": &"circle_up",
			"impact_sound": &"wood",
			"hitstop": false,
			"damage": player.melee_damage(weapon_demage) if is_instance_valid(player) and player.has_method("melee_damage") else weapon_demage,
			"direction": (body.global_position - global_position).normalized(), 
			"source": self
	})
