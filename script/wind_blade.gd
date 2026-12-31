extends "res://script/enemy_projectile.gd"

var bastion: Node2D
var target: Node2D
var caster: Node2D
var _swirl: = 0.0
var _redraw_left: = 0.0

func _ready() -> void:
	super._ready()
	if target == null: target = get_tree().get_first_node_in_group("player")

func _crosses(point: Vector2, previous: Vector2) -> bool:
	var near := Geometry2D.get_closest_point_to_segment(point, previous, global_position)
	return near.distance_squared_to(point) <= 18.0 * 18.0

# A blade already in flight uses the damage tier at the instant it hits.
# Legacy projectiles without a living caster keep their base damage.
func _impact_damage() -> float:
	return damage * caster.overdrive_multiplier if is_instance_valid(caster) else damage

func _physics_process(delta: float) -> void :
	if not live or is_queued_for_deletion(): return
	# Match the warning capsule, even on a hitch and on the last short step.
	var previous := global_position
	global_position += velocity * minf(delta, life)
	life -= delta
	if is_instance_valid(bastion) and bastion.bastion_alive() and _crosses(bastion.bastion_position(), previous):
		bastion.hurt_bastion(_impact_damage())
		live = false
	elif is_instance_valid(target) and _crosses(target.global_position, previous):
		target.receive_attack(_impact_damage(), self)
		live = false
	if not live or life <= 0.0:
		live = false
		queue_free()
		return
	_swirl += delta * 19
	_redraw_left -= delta
	if _redraw_left <= 0:
		_redraw_left = 1.0 / 30.0
		queue_redraw()

func _draw() -> void:
	if not live: return
	# The crescent stays centered on the projectile. Only its wake ripples.
	var wave := sin(_swirl)
	for signum in [-1, 1]:
		var ripple := wave * float(signum)
		var y := roundf(signum * (7.0 + ripple))
		var x := roundf(-22.0 - 4.0 * ripple)
		draw_rect(Rect2(x, y, -x - 6.0, 1), Color(GamePalette.ICE_GROUND, 0.60))
		draw_rect(Rect2(x - 5, y + signum, 3, 1), Color(GamePalette.PLAYER_CYAN, 0.45))
	draw_texture(CUES.wind, Vector2(-11.5, -12.5))
	draw_rect(Rect2(-8.0 + roundf(wave * 2.0), -1, 4, 2), GamePalette.TELEGRAPH_EDGE)
