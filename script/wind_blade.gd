extends "res://script/enemy_projectile.gd"

var bastion: Node2D
var _swirl: = 0.0
var _redraw_left: = 0.0

func _physics_process(delta: float) -> void :
	if live and is_instance_valid(bastion) and bastion.bastion_alive():
		var at: Vector2 = bastion.bastion_position()
		var near := Geometry2D.get_closest_point_to_segment(at, global_position, global_position + velocity * delta)
		if near.distance_squared_to(at) <= 18.0 * 18.0:
			bastion.hurt_bastion(damage)
			queue_free()
			return
	super._physics_process(delta)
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
