extends Node2D
## One reusable can per owner. The cooldown exceeds the flight and splash
## combined. Only Wildfire advances the physics clock or ignites a target.
const ARC := preload("res://script/arc_motion.gd")
const ICON := preload("res://rogge_art/icons/skills-equipment/A038.png")
const FLIGHT := 0.46
const SPLASH := 0.32
const SPLASH_RADIUS := 26.0
const TRACK_SPEED := 600.0
const HONEY := Color("ffb12d")
const PALE := Color("fff4b4")
const OIL := Color("432239")
var landing := Vector2.ZERO
var age := 0.0
var _previous := 0.0
var _last_landing := Vector2.ZERO
var _origin := Vector2.ZERO
var _height := 0.0
var _spin := 1.0
var _mark := HONEY

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	reset()

func reset() -> void:
	hide()
	set_process(false)
	age = 0.0
	_previous = 0.0

func launch(origin: Vector2, at: Vector2, hostile: bool) -> void:
	reset()
	_origin = origin
	landing = at
	_last_landing = at
	_spin = -1.0 if at.x < origin.x else 1.0
	_height = 57.0 + clampf(origin.distance_to(at) * 0.11, 0, 32)
	_mark = GamePalette.HURT_FLASH_RED if hostile else HONEY
	z_index = 11
	show()
	set_process(true)
	queue_redraw()

func advance(delta: float, goal: Vector2) -> bool:
	_previous = age
	age += delta
	if _previous < FLIGHT:
		_last_landing = landing
		# Follow normal movement but never teleport after a blink.
		landing = landing.move_toward(goal, TRACK_SPEED * minf(delta, FLIGHT - _previous))
		if age >= FLIGHT:
			_previous = FLIGHT
			z_index = 7
			queue_redraw()
			return true
	elif age >= FLIGHT + SPLASH:
		reset()
	return false

func _process(_delta: float) -> void:
	if not get_tree().paused: queue_redraw()

func _draw() -> void:
	var f := Engine.get_physics_interpolation_fraction()
	var elapsed := ARC.render_age(_previous, age, f)
	if elapsed >= FLIGHT:
		_splash(to_local(landing), clampf((elapsed - FLIGHT) / SPLASH, 0, 1))
		return
	var at := to_local(_last_landing.lerp(landing, f))
	var start := to_local(_origin)
	var hand := start + Vector2(15 * _spin, -8)
	var u := elapsed / FLIGHT
	var rise := 4.0 * u * (1.0 - u)
	var center := ARC.position_at(hand, at, elapsed, FLIGHT, _height)
	# Shadow follows the ground projection, independently of the tumbling art.
	draw_set_transform(start.lerp(at, u), 0, Vector2(1, 0.32))
	draw_circle(Vector2.ZERO, 13 - 5 * rise, Color(GamePalette.INK, 0.65 - 0.28 * rise))
	draw_set_transform(at, 0, Vector2(1, 0.56))
	for side in [0.0, PI]:
		draw_arc(Vector2.ZERO, 17 - 7 * u, side - 0.96, side + 0.96, 10, Color(_mark, 0.8), 2)
	draw_set_transform(Vector2.ZERO)
	# Bright oil escaping from the rotating spout breaks into falling beads.
	for i in range(7, 0, -1):
		var delay := 0.017 * i
		if elapsed < delay: continue
		var past := elapsed - delay
		var p := ARC.position_at(hand, at, past, FLIGHT, _height)
		p += Vector2(-8, -9).rotated(_spin * (TAU * past / FLIGHT - 0.37))
		p.y += 580 * delay * delay
		var span := 4.0 - i * 0.36
		draw_rect(Rect2(p.round(), Vector2.ONE * (span + 2)), OIL)
		draw_rect(Rect2(p.round() + Vector2.ONE, Vector2.ONE * span), _mark if i > 2 else PALE)
	# Grow out of the throwing hand without covering the player's face.
	var art_scale := 0.76 + 0.28 * smoothstep(0, 0.2, u) + 0.14 * rise
	draw_set_transform(center, _spin * (TAU * u - 0.37), Vector2.ONE * art_scale)
	draw_texture(ICON, Vector2(-16, -16))

func _splash(at: Vector2, u: float) -> void:
	var fade := 1.0 - smoothstep(0.35, 1, u)
	var reach := 1.0 - pow(1.0 - u, 3)
	draw_set_transform(at, 0.0, Vector2(1, 0.45))
	draw_circle(Vector2.ZERO, SPLASH_RADIUS * reach, Color(OIL, 0.62 * fade))
	draw_set_transform(at)
	for i in 11:
		var dir := Vector2.from_angle(i * 2.4)
		var t := minf(1.0, u * (1.0 + i % 3 * 0.15))
		var p := dir * (10 + (SPLASH_RADIUS - 10) * reach)
		p.y = p.y * 0.5 - 4 * t * (1 - t) * (12 + i % 4 * 6)
		var span := (3 + i % 3) * fade
		draw_circle(p, span, Color(OIL, fade))
		draw_circle(p + Vector2.UP * span * 0.45, span * 0.65, Color(_mark, fade))
		if i % 2 == 0: draw_rect(Rect2(p.round() - Vector2(1, span), Vector2.ONE * 2), Color(PALE, fade))
