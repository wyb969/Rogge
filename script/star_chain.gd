extends Node2D

const HUD_LAYOUT := preload("res://script/boss_hud_layout.gd")
# An optional movement reward, independent of weapons, damage and card balance.
const ENEMY := preload("res://script/enemy_shell.gd")
const COIN := preload("res://script/coin.gd")
const ORB := preload("res://script/healing_orb.gd")
const REQUIRED := 18
const ROUTE_SECONDS := 8.0
const FEVER_SECONDS := 5.0
const REST_SECONDS := 35.0
const PICK_RADIUS := 28.0
const MAX_MAGNET_BATCH := 12
var _star_unit := PackedVector2Array([Vector2(0,-1),Vector2(0.226,-0.226),Vector2(1,0),Vector2(0.226,0.226),Vector2(0,1),Vector2(-0.226,0.226),Vector2(-1,0),Vector2(-0.226,-0.226)])
var _draw_visible := false
var charge := 0
var step := 0
var route_left := 0.0
var fever_left := 0.0
var cooldown := 0.0
var completed := 0
var stars_collected := 0
var magnet_started := 0
var _running := false
var _points := PackedVector2Array()
var _seen: Dictionary = {}
var _last_at := Vector2.ZERO
var _clock := 0.0
var _burst_at := Vector2.ZERO
var _burst_left := 0.0
var _pending: Array[Node2D] = []
var _rng := RandomNumberGenerator.new()
var _hud: CanvasLayer
var _badge: Control
var _status: Label
var _badge_state := -1
var _label: Label
var _bar: ProgressBar
var _notes: Array[float] = []
var _note_left := 0.0
var _audio: AudioStreamPlayer
var _debug_button: Button
var debug_training := false
@onready var game: Node = get_parent()

func _ready() -> void:
	z_index = 9
	_rng.randomize()
	_points.resize(3)
	_audio = AudioStreamPlayer.new()
	AudioManager.configure_sfx(_audio)
	_audio.stream = AudioManager.pick_coin_audio_player.stream
	_audio.volume_db = -21
	_audio.max_polyphony = 1
	add_child(_audio)
	_hud = CanvasLayer.new()
	_hud.layer = 52
	add_child(_hud)
	_badge = Control.new()
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.draw.connect(_draw_badge)
	_hud.add_child(_badge)
	_status = Label.new()
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.add_theme_color_override("font_color", GamePalette.HIT_FLASH_WHITE)
	_hud.add_child(_status)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_color_override("font_color", GamePalette.PLAYER_CYAN)
	_label.add_theme_color_override("font_outline_color", GamePalette.BLACK)
	_label.add_theme_constant_override("outline_size", 3)
	_hud.add_child(_label)
	_bar = ProgressBar.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.step = 0.001
	var track := StyleBoxFlat.new()
	track.bg_color = Color(GamePalette.UI_GREY_DARK, 0.8)
	var fill := StyleBoxFlat.new()
	fill.bg_color = GamePalette.PLAYER_CYAN
	_bar.add_theme_stylebox_override("background", track)
	_bar.add_theme_stylebox_override("fill", fill)
	_hud.add_child(_bar)
	game.pickup_container.child_entered_tree.connect(_on_drop)
	SettingsStore.language_changed.connect(_refresh_language)
	get_viewport().size_changed.connect(_fit)
	_fit()
	reset()

func _fit() -> void:
	var vp := get_viewport().get_visible_rect().size
	var ui: float=HUD_LAYOUT.display_scale(self)
	UiFonts.apply_to_label(_label, int(15 * ui), true)
	UiFonts.apply_to_label(_status, int(14 * ui), true)
	_label.position = Vector2(vp.x-(HUD_LAYOUT.SIDE_MARGIN+48)*ui,(HUD_LAYOUT.header_top(self)+106)*ui)
	_label.size = Vector2(48*ui,HUD_LAYOUT.STATUS_ROW_HEIGHT*ui)
	_label.pivot_offset = _label.size * Vector2(1, 0.5)
	_fit_badge()
	var width := minf(vp.x * 0.4, 200 * ui)
	_bar.position = Vector2((vp.x - width) * 0.5, 198 * ui)
	_bar.size = Vector2(width, 3 * ui)
	if _debug_button != null:
		_debug_button.position = Vector2((vp.x - 180 * ui) * 0.5, vp.y - 72 * ui)
		_debug_button.size = Vector2(180 * ui, 48 * ui)
		UiFonts.apply_to_button(_debug_button, int(14 * ui))

func _fit_badge() -> void:
	var ui := _label.size.x / 48.0
	_status.size = Vector2(_status.get_combined_minimum_size().x, _label.size.y)
	_status.position = _label.position + Vector2(11 * ui - _status.size.x, 0)
	_badge.position = _status.position - Vector2(49 * ui, 0)
	_badge.size = Vector2(_status.size.x + 92 * ui, _label.size.y)
	_badge.queue_redraw()

func reset() -> void:
	_running = false
	debug_training = false
	if is_in_group("diagnostic_ui"): remove_from_group("diagnostic_ui")
	if _debug_button: _debug_button.hide()
	completed = 0
	stars_collected = 0
	magnet_started = 0
	_clock = 0
	clear_combat_effects()
	cooldown = 0
	set_physics_process(false)
	set_process(false)

func begin_run() -> void:
	reset()
	_running = true
	_last_at = game.player.global_position
	set_physics_process(true)
	set_process(true)

func clear_combat_effects() -> void:
	if route_left > 0 or fever_left > 0: cooldown = maxf(cooldown, REST_SECONDS)
	charge = 0
	step = 0
	route_left = 0
	fever_left = 0
	_burst_left = 0
	_badge_state = -1
	_pending.clear()
	_seen.clear()
	if is_instance_valid(game.player): _last_at = game.player.global_position
	_notes.clear()
	_note_left = 0
	if _audio: _audio.stop()
	if _hud: _hud.hide()
	queue_redraw()

func _eligible() -> bool:
	return (_running and game.diagnostic_mode in ["normal", "star_chain"]
		and not game.spawner._run_closed and not game._death_presented
		and game.variety._battle_active() and not game.trials.blocks_rewards()
		and not game.spawner._boss_fight_active and not game.spawner._endless_trial
		and not game.player.movement_locked)

func enable_debug() -> void:
	debug_training = true
	add_to_group("diagnostic_ui")
	if _debug_button == null:
		_debug_button = Button.new()
		_debug_button.name = "ReplayStarRoute"
		_debug_button.text = L10n.text("重放星轨")
		_hud.add_child(_debug_button)
		_debug_button.pressed.connect(func():
			clear_combat_effects()
			cooldown = 0
			start_route())
	_debug_button.show()
	_fit()

func owns_pointer(point: Vector2) -> bool:
	return debug_training and _hud.visible and _debug_button != null and _debug_button.get_global_rect().has_point(point)

func note_kill(actor: Node2D) -> void:
	if not _eligible() or cooldown > 0 or route_left > 0 or fever_left > 0 or charge >= REQUIRED: return
	if not is_instance_valid(actor) or not game.is_ancestor_of(actor) or not (actor is ENEMY) or not actor._death_started or actor.has_signal("boss_defeated"): return
	var id := actor.get_instance_id()
	if _seen.has(id): return
	_seen[id] = true
	charge += 1

func start_route() -> bool:
	if not _eligible() or route_left > 0 or fever_left > 0 or cooldown > 0: return false
	charge = 0
	_seen.clear()
	step = 0
	route_left = ROUTE_SECONDS
	_last_at = game.player.global_position
	var bounds: Rect2 = (get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()).grow(-28)
	var heading: Vector2 = game.player.last_move_direction.normalized()
	if heading.is_zero_approx(): heading = Vector2.RIGHT
	if not bounds.has_point(_last_at + heading * 140):
		heading = _last_at.direction_to(bounds.get_center())
		if heading.length_squared() < 0.1: heading = Vector2.RIGHT if bounds.size.x > bounds.size.y else Vector2.DOWN
	var side := heading.orthogonal() * (1.0 if _rng.randf() > 0.5 else -1.0)
	for i in 3:
		# A straight run between the end stars should also touch the middle one.
		var at := _last_at + heading * (42 + 48 * i) + side * (12 if i == 1 else 0)
		_points[i] = at.clamp(bounds.position, bounds.end)
	_audio.pitch_scale = 0.9
	_audio.play()
	if debug_training: _seed_training_drops()
	_update_hud()
	return true

func _seed_training_drops() -> void:
	# Start beyond normal pickup range so even an empty practice arena shows the effect.
	var center: Vector2 = game.player.global_position
	for i in range(game._xp_actors.size(), 18):
		game._spawn_xp_coin_now(center + Vector2.from_angle(TAU * i / 18) * (260 + 35 * (i % 4)), 2)
	if game._healing_actors.is_empty():
		game.spawn_healing_orb(center + Vector2(-360, 160))
		game.spawn_healing_orb(center + Vector2(360, -160))

func _collect_path(from: Vector2, to: Vector2) -> void:
	var travel := to - from
	if travel.length_squared() > 220 * 220: return # Teleports are not route completion.
	var previous_t := -1.0
	for _i in 3:
		if route_left <= 0 or step >= 3: break
		var t := clampf((_points[step] - from).dot(travel) / maxf(travel.length_squared(), 0.001), 0, 1)
		if t < previous_t or from.lerp(to, t).distance_squared_to(_points[step]) > PICK_RADIUS * PICK_RADIUS: break
		previous_t = t
		_burst_at = _points[step]
		_burst_left = 0.32
		step += 1
		stars_collected += 1
		if _notes.size() < 3: _notes.append([1.0, 1.25, 1.5][step - 1])
		game.combat_feedback.spray(_burst_at, Vector2.UP, GamePalette.PLAYER_CYAN, 6, 55)
		if step == 3: _finish_route()

func _finish_route() -> void:
	# Gate before deferred XP creation so callbacks cannot reward the same route twice.
	route_left = 0
	fever_left = FEVER_SECONDS
	cooldown = REST_SECONDS
	completed += 1
	# Snapshot once. Drops created during the five seconds join the same queue.
	_pending.assign(game._xp_actors)
	_pending.append_array(game._healing_actors)
	_magnet_batch()
	game.spawn_xp_coin(game.player.global_position, 8 + 2 * game.spawner.stage)
	game.combat_feedback.reward(game.player.global_position, true)
	AudioManager.play_juice("ready")
	RunDiagnostics.mark("star_chain", {"completed": completed})

func _on_drop(node: Node) -> void:
	# child_entered_tree runs before _ready and the final spawn position.
	if fever_left > 0 and (node is COIN or node is ORB):
		_pending.append(node)

func _magnet_batch() -> void:
	for _i in mini(MAX_MAGNET_BATCH, _pending.size()):
		var drop: Variant = _pending.pop_back()
		if not is_instance_valid(drop) or drop.is_queued_for_deletion() or drop.get_parent() != game.pickup_container: continue
		if drop is ORB:
			if drop.collected: continue
			drop.start_global_pickup()
		else:
			if drop.is_collecting or drop.start_pick: continue
			drop.player_body = game.player
			drop.start_pickup()
		magnet_started += 1

func _physics_process(delta: float) -> void:
	if not _running or get_tree().paused: return
	if not _eligible():
		if charge > 0 or route_left > 0 or fever_left > 0 or _burst_left > 0 or not _pending.is_empty(): clear_combat_effects()
		_last_at = game.player.global_position
		return
	cooldown = maxf(0, cooldown - delta)
	_clock += delta
	if charge >= REQUIRED and cooldown <= 0: start_route()
	if route_left > 0:
		# Only the active portion of a long frame may collect; expiry cannot grant a late reward.
		var before: Vector2 = _last_at
		var after: Vector2 = game.player.global_position
		var fraction := minf(1.0, route_left / maxf(delta, 0.001))
		_collect_path(before, before.lerp(after, fraction))
		if route_left > 0:
			route_left = maxf(0, route_left - delta)
			if route_left <= 0:
				cooldown = REST_SECONDS
	elif fever_left > 0 or not _pending.is_empty():
		var before := ceilf(fever_left)
		fever_left = maxf(0, fever_left - delta)
		if debug_training and fever_left > 0 and ceilf(fever_left) < before:
			var spread := Vector2.from_angle(_clock * 2) * 360
			game.spawn_xp_coin(game.player.global_position + spread, 2)
			game.spawn_xp_coin(game.player.global_position - spread, 2)
		# Finish the last admitted batch even if its flight ends after the timer.
		_magnet_batch()
	_last_at = game.player.global_position
	_update_hud()

func _update_hud() -> void:
	var activity := route_left > 0 or fever_left > 0
	_hud.visible = (activity or debug_training) and _eligible()
	_label.visible = activity
	_status.visible = activity
	_badge.visible = activity
	_bar.visible = false
	if not activity: return
	var state := 3 if fever_left > 0 else step
	if _badge_state != state:
		_badge_state = state
		_refresh_language()
		_label.add_theme_color_override("font_color", GamePalette.COIN_GOLD if state == 3 else GamePalette.PLAYER_CYAN)
	var seconds := route_left if route_left > 0 else fever_left
	_label.text = "%.1f" % (ceilf(seconds * 10.0) / 10.0)

func _refresh_language(_language: String = "") -> void:
	_status.text = L10n.text("全场拾取") if fever_left > 0 else L10n.text("星轨")
	_fit_badge()
	if _debug_button: _debug_button.text = L10n.text("重放星轨")

func _draw_badge() -> void:
	var ui := _badge.size.y / HUD_LAYOUT.STATUS_ROW_HEIGHT
	var color := GamePalette.COIN_GOLD if _badge_state == 3 else GamePalette.PLAYER_CYAN
	_badge.draw_rect(Rect2(Vector2.ZERO, _badge.size), Color(GamePalette.INK, 0.85))
	_badge.draw_rect(Rect2(0, 0, 2 * ui, _badge.size.y), color)
	for i in 3:
		var lit := i < _badge_state
		var next := i == _badge_state
		var point := Vector2(12 + 12 * i, HUD_LAYOUT.STATUS_ROW_HEIGHT * 0.5) * ui
		_badge.draw_set_transform(point, 0.0, Vector2.ONE * (6.0 if lit or next else 4.0) * ui)
		_badge.draw_colored_polygon(_star_unit, GamePalette.COIN_GOLD if lit else Color(GamePalette.PLAYER_CYAN, 1.0 if next else 0.35))
	_badge.draw_set_transform(Vector2.ZERO)

func _process(delta: float) -> void:
	_note_left = maxf(0, _note_left - delta)
	if not _notes.is_empty() and _note_left <= 0:
		_audio.pitch_scale = _notes.pop_front()
		_audio.play()
		_note_left = 0.075
	_burst_left = maxf(0, _burst_left - delta)
	_label.scale = Vector2.ONE * (1.0 + 0.2 * _burst_left)
	var active := route_left > 0 or fever_left > 0 or _burst_left > 0
	if active or _draw_visible: queue_redraw()
	_draw_visible = active

func _draw_star(at: Vector2, radius: float, color: Color) -> void:
	draw_set_transform(at, 0.0, Vector2.ONE * radius)
	draw_colored_polygon(_star_unit, color)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if not _running: return
	if route_left > 0:
		for i in range(step, 3):
			var at: Vector2 = to_local(_points[i])
			var active := i == step
			var color := GamePalette.COIN_GOLD if active else GamePalette.PLAYER_CYAN
			var size := (13.0 + sin(_clock * 6) * 1.5) if active else 8.0
			if i < 2:
				var end := to_local(_points[i + 1])
				draw_dashed_line(at, end, Color(GamePalette.PLAYER_CYAN, 0.45), 1.5, 4)
				_draw_star(at.lerp(end, fposmod(_clock * 1.6, 1.0)), 3, GamePalette.HIT_FLASH_WHITE)
			draw_circle(at, size * 1.5, Color(color, 0.14))
			_draw_star(at, size + 3, Color(GamePalette.INK, 0.84))
			_draw_star(at, size, color)
			_draw_star(at, size * 0.48, GamePalette.HIT_FLASH_WHITE)
			if active:
				draw_arc(at, 18, -PI/2, -PI/2 + TAU * route_left / ROUTE_SECONDS, 36, Color(color, 0.85), 1.8, true)
	if _burst_left > 0:
		var t := 1.0 - _burst_left / 0.32
		var origin := to_local(_burst_at)
		var radius := 12 + 32 * (1 - (1 - t) * (1 - t))
		draw_circle(origin, radius, Color(GamePalette.COIN_GOLD, 0.6 * (1 - t)), false, 1.5, true)
		for i in 7:
			var direction := Vector2.UP.rotated(TAU * i / 7 + t * 0.6)
			var tip := origin + direction * radius * (0.85 + (i % 3) * 0.21)
			_draw_star(tip, (1 - t) * 6, Color(GamePalette.PLAYER_CYAN if i % 2 else GamePalette.COIN_GOLD, 1 - t))
	if fever_left > 0:
		_draw_fever(to_local(game.player.global_position))

func _draw_fever(at: Vector2) -> void:
	# Keep the centre transparent so attack wind-ups and the hero remain readable.
	var opacity := minf(1, fever_left * 4)
	var center := at + Vector2(0, 11)
	var angle := _clock * 3.4
	var orbit := Vector2(34, 14)
	for i in 3:
		var theta := angle + TAU * i / 3
		var color := GamePalette.PLAYER_CYAN if i == 1 else GamePalette.COIN_GOLD
		draw_set_transform(center, 0, Vector2(1, orbit.y / orbit.x))
		draw_arc(Vector2.ZERO, orbit.x, theta - 1.3, theta, 16, Color(color, 0.6 * opacity), 2, true)
		draw_set_transform(Vector2.ZERO)
		var star := center + Vector2.from_angle(theta) * orbit
		draw_circle(star, 8, Color(color, 0.22 * opacity))
		_draw_star(star, 7, Color(color, opacity))
		_draw_star(star, 3, Color(GamePalette.HIT_FLASH_WHITE, opacity))
	for i in 8:
		var t := fposmod(_clock * 1.45 + i * 0.375, 1.0)
		var theta := i * TAU / 8 + t * 0.9 + _clock
		var tip := at + Vector2.from_angle(theta) * lerpf(84, 17, t * t)
		_draw_star(tip, 2.5 + t * 2, Color(GamePalette.COIN_GOLD if i % 2 else GamePalette.PLAYER_CYAN, sin(PI * t) * opacity))
