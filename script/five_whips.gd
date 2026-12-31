extends Node2D
## One controller per equipment owner. The rig advances all three timelines in
## physics. No per-hit timers, scene nodes or deferred hits across transitions.
const Rules := preload("res://script/whip_rules.gd")
const ZAP := preload("res://script/electric_zap_visual.gd")
const FIGHTER := preload("res://assest/five_whips/fighter.png")
const COIL := preload("res://assest/five_whips/coil.png")
const VINES := preload("res://assest/five_whips/vines.png")
const CAGE := preload("res://assest/five_whips/cage.png")
const BOLT := preload("res://assest/five_whips/bolt.png")
const CHARGED := preload("res://assest/five_whips/charged.png")
const PALMS := preload("res://script/whip_hands.gd").DATA
const IMPACTS := [
	preload("res://assest/five_whips/hit1.wav"), preload("res://assest/five_whips/hit2.wav"),
	preload("res://assest/five_whips/hit3.wav"), preload("res://assest/five_whips/hit4.wav"),
	preload("res://assest/five_whips/hit5.wav")
]
const FIGURE_SCALE := 0.58 * 1.20
const FIRST_SUMMON := 0.45
const MAX_CAGES := 32
var game: Node
var wave := {}
var bolt := {}
var fighter := {}
var summon_left := FIRST_SUMMON
var summons := 0
var strikes := 0
var voices: Array[AudioStreamPlayer] = []
var _voice := 0
var _clock := 0.0
var _generation := 0
var _actors: Array[Node2D] = []
var _positions := PackedVector2Array()
# Track actual controls even after all 32 drawable cages have been used.
# Prune this set once per cast, never once per target per physics step.
var _bound := {}
var _roots: Array[Dictionary] = []
var _shocks: Array[Dictionary] = []
var _visual := ZAP.new()

func setup(rig: Node) -> void:
	game = rig
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in 4:
		var voice := AudioStreamPlayer.new()
		AudioManager.configure_sfx(voice)
		add_child(voice)
		voice.volume_db = -7.0
		voices.append(voice)

func _sound(stream: AudioStream) -> void:
	var voice := voices[_voice]
	_voice = (_voice + 1) % voices.size()
	voice.stream = stream
	voice.play()

func reset_counts() -> void:
	summons = 0
	strikes = 0

func _exit_tree() -> void:
	_unbind()
	for shock in _shocks: _release(shock)

func _unbind() -> void:
	for actor in _bound.values():
		if is_instance_valid(actor): actor.whip_root_left = 0.0
	_bound.clear()
	_roots.clear()

func clear() -> void:
	_generation += 1
	wave = {}
	bolt = {}
	fighter = {}
	summon_left = FIRST_SUMMON
	_clock = 0.0
	_actors.clear()
	_positions.clear()
	_unbind()
	for shock in _shocks:
		_release(shock)
		var actor = shock.actor
		# The grid can take over a stun, and the mirror handles hero teardown.
		if not is_instance_valid(actor) or actor != shock.body: continue
		if _clock < shock.until and not game.weather.electric_grid.owns_stun(actor):
			actor.electric_stun_left = 0.0
	_shocks.clear()
	for voice in voices: voice.stop()
	queue_redraw()

func cancel_skill(id: String) -> void:
	if id == "thorn_whip":
		wave = {}
		_unbind()
	if id == "lightning_whip": bolt = {}
	fighter = {}
	summon_left = FIRST_SUMMON
	queue_redraw()

func _aim(origin: Vector2, reach: float) -> Vector2:
	var target := CombatTargets.nearest_hittable(origin, reach * reach, game)
	if target == null: return Vector2.ZERO
	var axis := origin.direction_to(target.global_position)
	return Vector2.RIGHT if axis.is_zero_approx() else axis

func cast(id: String, level: int, stats: Dictionary) -> bool:
	var origin: Vector2 = game.player.global_position
	var vine := id == "thorn_whip"
	var source: Variant = null
	if not vine: source = game.weather.electric_grid.whip_source(origin)
	var charged := source != null
	var reach: float = roundf(stats.range * Rules.CHARGE_REACH) if charged else stats.range
	var axis := _aim(origin, reach)
	if axis.is_zero_approx(): return false
	if vine:
		for key in _bound.keys():
			var held = _bound[key]
			if not is_instance_valid(held) or held.whip_root_left <= 0: _bound.erase(key)
		wave = {"at":origin, "axis":axis, "reach":reach, "level":level, "damage":stats.damage,
			"width":stats.half_width, "duration":stats.root_seconds, "seen":{}, "age":0.0, "front":0.0}
		_sound(preload("res://assest/five_whips/root.wav"))
	else:
		bolt = {"at":origin, "axis":axis, "reach":reach, "level":level, "age":0.0, "source":source,
			"damage":stats.damage * (Rules.CHARGE_DAMAGE if charged else 1.0), "charged":charged,
			"impact":0.56 if charged else 0.30, "landed":false}
		if charged: _sound(preload("res://assest/five_whips/charge.wav"))
	queue_redraw()
	return true

func advance(delta: float, complete: bool) -> void:
	if wave.is_empty() and bolt.is_empty() and fighter.is_empty() and _roots.is_empty() and _shocks.is_empty() and not complete:
		summon_left = FIRST_SUMMON
		return
	var stamp := _generation
	_clock += delta
	_expire()
	if not wave.is_empty():
		wave.age += delta
		if wave.front < wave.reach: _roll()
		if stamp != _generation: return
		if wave.age >= 1.2: wave = {}
	if not bolt.is_empty():
		bolt.age += delta
		if not bolt.landed:
			bolt.at = game.player.global_position
			if bolt.age >= bolt.impact:
				bolt.landed = true
				_sound(preload("res://assest/five_whips/power.wav") if bolt.charged else preload("res://assest/five_whips/zap.wav"))
				_strike(bolt, false)
				if stamp != _generation: return
		if bolt.age >= bolt.impact + 0.4: bolt = {}
	if complete:
		summon_left -= delta
		if summon_left <= 0.0 and fighter.is_empty(): _summon()
		if not fighter.is_empty(): _perform(delta)
	else:
		fighter = {}
		summon_left = FIRST_SUMMON
	queue_redraw()

func _summon() -> void:
	var origin: Vector2 = game.player.global_position
	var data: Dictionary = get_parent().current_stats("lightning_whip")
	var axis := _aim(origin, data.range)
	if axis.is_zero_approx():
		summon_left = 0.20
		return
	var side := 1 if axis.x >= 0 else -1
	var at := origin + axis * 24 + axis.orthogonal() * 21 * side
	fighter = {"at":at, "axis":axis, "face":side, "age":0.0, "next":0, "leaving":false,
		"charged":false}
	sync_level(data)
	summons += 1
	summon_left = Rules.SUMMON_PERIOD
	_sound(preload("res://assest/five_whips/enter.wav"))

# An upgrade during the combo changes the remaining lashes without rewinding
# the pose, the hit counter or the eight-second summon clock.
func sync_level(data: Dictionary = {}) -> void:
	if fighter.is_empty(): return
	var rig := get_parent()
	if data.is_empty(): data = rig.current_stats("lightning_whip")
	fighter.level = rig.levels.lightning_whip
	fighter.damage = data.damage
	fighter.reach = data.range
	queue_redraw()

func _perform(delta: float) -> void:
	var stamp := _generation
	fighter.age += delta
	while fighter.next < Rules.SUMMON_HITS.size() and fighter.age >= Rules.SUMMON_HITS[fighter.next]:
		_sound(IMPACTS[fighter.next])
		fighter.next += 1
		strikes += 1
		_strike(fighter, true)
		if stamp != _generation: return
	if fighter.age >= 4.08 and not fighter.leaving:
		fighter.leaving = true
		_sound(preload("res://assest/five_whips/leave.wav"))
	if fighter.age >= 4.52: fighter = {}

func _snapshot(at: Vector2, radius: float) -> void:
	_actors.clear()
	_positions.clear()
	CombatTargets.fill_in_radius(at, radius * radius, game, _actors)
	var n := 0
	for actor in _actors:
		if not get_parent()._live(actor): continue
		_actors[n] = actor
		_positions.append(actor.global_position)
		n += 1
	_actors.resize(n)

func _hit(actor: Node2D, axis: Vector2, amount: float, attack: StringName) -> bool:
	var stamp := _generation
	actor.apply_hit({"attack":attack, "damage":amount, "direction":axis, "source":get_parent(),
		"budget_impact":true, "hitstop":false, "impact_sound":&"wood"})
	# A final hit can synchronously stop a trial and retire this equipment.
	if stamp != _generation: return false
	get_parent().hits += 1
	return true

func _roll() -> void:
	var front: float = wave.reach * smoothstep(0.0, 0.60, wave.age)
	# Only snapshot the moving band, including the whole swept distance on a hitch.
	var mid: Vector2 = wave.at + wave.axis * ((front + wave.front) * 0.5)
	_snapshot(mid, (front - wave.front) * 0.5 + wave.width + 24.0)
	var picked := Rules.thorn_targets(wave.at, wave.axis, _positions, wave.level, wave.front, front, wave.reach)
	wave.front = front
	for i in picked:
		var actor := _actors[i]
		if not get_parent()._live(actor) or wave.seen.has(actor): continue
		if wave.seen.is_empty(): _sound(preload("res://assest/five_whips/bind.wav"))
		wave.seen[actor] = true
		if not _hit(actor, wave.axis, game.player.melee_damage(wave.damage), &"thorn_whip"): return
		if not get_parent()._live(actor) or not actor.has_method("apply_whip_root"): continue
		if not actor.apply_whip_root(wave.duration): continue
		_bound[actor.get_instance_id()] = actor
		if _roots.size() < MAX_CAGES:
			_roots.append({"actor":actor, "start":_clock, "end":_clock + wave.duration})

func _strike(swing: Dictionary, summoned: bool) -> void:
	var origin: Vector2 = swing.at
	_snapshot(origin, swing.reach + 40.0)
	var best := INF
	for point in _positions:
		var d := origin.distance_squared_to(point)
		if d < best and d > 0.001:
			best = d
			swing.axis = origin.direction_to(point)
	if summoned: swing.face = 1 if swing.axis.x >= 0 else -1
	var picked := Rules.lightning_targets(origin, swing.axis, _positions, swing.level, swing.charged, swing.reach)
	var links := PackedVector2Array()
	swing.last_arc = _clock
	for i in picked:
		var actor := _actors[i]
		if not get_parent()._live(actor): continue
		links.append(_positions[i])
		var amount: float = swing.damage if summoned else game.player.melee_damage(swing.damage)
		if not _hit(actor, swing.axis, amount, &"fighter_whip" if summoned else &"lightning_whip"): return
		if get_parent()._live(actor) and actor.has_method("apply_electric_stun"): _shock(actor)
	swing.links = links

# Each rig owns its stun recovery and only restores sprites it actually hid.
# Grid pulses, rolling pockets and grabs retain their own visual ownership.
func _shock(actor: Node2D) -> void:
	for shock in _shocks:
		if shock.actor == actor: return
	if actor.electric_stun_left > 0.0: return
	actor.apply_electric_stun(Rules.STUN_SECONDS)
	if actor.electric_stun_left <= 0.0: return
	var body: Node2D = actor.victim if actor.is_in_group(&"mirror_target") else actor
	var entry := {"actor":actor, "body":body, "until":_clock + Rules.STUN_SECONDS, "profile":{}}
	_shocks.append(entry)
	if not (body is ZAP.ENEMY or body is ZAP.BOSS or actor != body): return
	if game.weather.electric_grid._art_busy(body): return
	var profile := _visual.profile(body)
	if not is_instance_valid(profile.sprite) or not profile.sprite.visible: return
	profile.sprite.hide()
	entry.profile = profile

# Yield the sprite before a grab or pocket launch records its visibility.
func release_zap_art(actor: Node2D) -> void:
	for shock in _shocks:
		if shock.actor == actor:
			_release(shock)
			queue_redraw()
			return

func _release(shock: Dictionary) -> void:
	if shock.profile.is_empty(): return
	var body = shock.body
	if is_instance_valid(body) and body is ZAP.ENEMY and body.pocket_rolling:
		body.pocket_sprite_visible = true
	elif is_instance_valid(shock.profile.sprite):
		shock.profile.sprite.show()
	shock.profile = {}

func _expire() -> void:
	for i in range(_roots.size()-1, -1, -1):
		var root := _roots[i]
		if _clock >= root.end or not is_instance_valid(root.actor) or root.actor.whip_root_left <= 0:
			_roots.remove_at(i)
	for i in range(_shocks.size()-1, -1, -1):
		var shock := _shocks[i]
		var gone := not is_instance_valid(shock.actor) or not is_instance_valid(shock.body)
		if gone or _clock >= shock.until or shock.actor.electric_stun_left <= 0 or not get_parent()._live(shock.actor) or game.weather.electric_grid._art_busy(shock.body):
			_release(shock)
		if gone or _clock >= shock.until + Rules.SHOCK_GRACE: _shocks.remove_at(i)

func _frame(tex: Texture2D, cell: Vector2, cols: int, index: int, pivot: Vector2,
		anchor: Vector2, factor: Vector2, angle := 0.0, opacity := 1.0) -> void:
	var src := Vector2(index % cols, floori(float(index) / cols)) * cell
	draw_set_transform(anchor, angle, factor)
	draw_texture_rect_region(tex, Rect2(-pivot, cell), Rect2(src, cell), Color(1, 1, 1, opacity))
	draw_set_transform(Vector2.ZERO)

func _lash(t: float, hand: Vector2, swing: Dictionary, flip: int) -> void:
	var frame := floori((t + 0.30) * 30.0)
	if frame < 0 or frame >= 20: return
	var ratio: float = 2.0 * swing.reach / (334.0 if swing.charged else 230.0)
	_frame(CHARGED if swing.charged else BOLT, Vector2(256,192), 5, frame,
		Vector2(41.5,96), hand, Vector2(ratio, flip * ratio), swing.axis.angle())

func _arc(a: Vector2, b: Vector2) -> void:
	if a.distance_squared_to(b) < 1.0: return
	var pts := PackedVector2Array([a])
	var norm := a.direction_to(b).orthogonal()
	for i in range(1, 9):
		pts.append(a.lerp(b, i * 0.11) + norm * sin(13.7 * i + floor(_clock * 26)) * 4.0)
	pts.append(b)
	draw_polyline(pts, Color("1e9af9"), 3.2)
	draw_polyline(pts, Color("ddffff"), 1.2)

func _links(swing: Dictionary) -> void:
	if not swing.has("links") or _clock - swing.last_arc >= 0.19: return
	var points: PackedVector2Array = swing.links
	var radius := Rules.CHARGED_RADIUS if swing.charged else Rules.CHAIN_RADIUS
	for i in range(1, points.size()):
		var nearest := -1
		var best := float(radius * radius)
		for j in i:
			var d := points[i].distance_squared_to(points[j])
			if d <= best:
				nearest = j
				best = d
		if nearest >= 0: _arc(points[nearest], points[i])

# The same short vertical glints bookend the five-hit animation. These draw
# commands belong to the performer, use no gameplay RNG and spawn no particles.
func _entrance(feet: Vector2, age: float, alpha: float) -> void:
	draw_set_transform(feet, 0, Vector2(1,0.30))
	draw_circle(Vector2.ZERO, 14, Color(0.06, 0.08, 0.14, 0.42 * alpha))
	for i in 3:
		var u := i * TAU / 3.0 + age * 3.0
		draw_arc(Vector2.ZERO, 19, u, u + 1.52, 9, Color(1.0,0.75,0.24,alpha), 1.6)
		draw_arc(Vector2.ZERO, 22, -u, -u + 0.81, 6, Color(1.0,0.94,0.70,alpha), 1.0)
	draw_set_transform(Vector2.ZERO)
	var phase := age if age < 0.35 else age - 4.04
	if phase < 0.0 or phase >= 0.35: return
	var pulse := sin(PI * phase / 0.35)
	for i in range(-6,7):
		var start := feet + Vector2(i * 2.5,0)
		var top := start - Vector2(0,(20 + (i * i * 17) % 26) * pulse)
		draw_line(start, top, Color(1.0,0.74 + 0.17 * (i & 1),0.38,0.75 * pulse),1.0)

func _finisher(swing: Dictionary) -> void:
	if not swing.has("last_arc"): return
	var q: float = (_clock - swing.last_arc) / 0.29
	if q < 0 or q >= 1.0: return
	var center: Vector2 = swing.at + swing.axis * (swing.reach + Rules.GRIP_OFFSET)
	var radius := 3.0 + 28.0 * (1.0 - (1.0 - q) * (1.0 - q))
	draw_arc(center, radius, 0, TAU, 20, Color(1.0,0.81,0.34,1.0-q),2.0)
	for i in 7:
		var axis := Vector2.from_angle(i * TAU / 7 + 0.35)
		draw_line(center + axis * radius * 0.6, center + axis * (radius + 7),
			Color(0.92,1.0,1.0,1.0-q),1.6)

func _draw_fighter() -> void:
	var age: float = fighter.age
	var face: int = fighter.face
	var t := maxf(0.0, age - 0.16)
	var frame := clampi(roundi(t * 25.0), 0, 96)
	var enter := smoothstep(0.0,0.21,age)
	var leave := smoothstep(4.08,4.39,age)
	var alpha := enter * (1.0 - leave)
	var feet: Vector2 = fighter.at + Vector2.DOWN * 15.0
	var floor_pos := feet + Vector2(20.0 * FIGURE_SCALE * face * smoothstep(2.45, 3.23, t), 0)
	_entrance(floor_pos, age, alpha)
	feet.y -= (25.0 * (1.0-enter) + 18.0 * leave) * FIGURE_SCALE
	var pose := Vector2(-face * (0.76 + 0.24 * enter) * (1.0 - 0.6 * leave),
		1.0 + 0.26 * (1.0 - enter) + 0.35 * leave) * FIGURE_SCALE
	_frame(FIGHTER, Vector2(96,64), 10, frame, Vector2(48,56), feet, pose, 0, alpha)
	var hand := feet + Vector2(PALMS[frame][0], PALMS[frame][1]) * pose
	for i in Rules.SUMMON_HITS.size():
		var d := age - float(Rules.SUMMON_HITS[i])
		if d > -0.19 and d < 0.32:
			_lash(d * 1.17, hand, fighter, -1 if i in [1,3,4] else 1)
	if age >= 2.54 and age < 3.36:
		_frame(COIL, Vector2(160,160), 5, floori((age - 2.54) * 24), Vector2(80,80),
			hand, Vector2(face,1) * FIGURE_SCALE)
	_links(fighter)
	if fighter.next == Rules.SUMMON_HITS.size(): _finisher(fighter)

func _draw() -> void:
	if not wave.is_empty():
		_frame(VINES, Vector2(192,112), 6, mini(35, floori(wave.age * 30)), Vector2(12,56),
			wave.at, Vector2(wave.reach / 141.0, wave.width / 33.0), wave.axis.angle())
	for entry in _roots:
		if not is_instance_valid(entry.actor): continue
		var index := mini(11, floori((_clock - entry.start) * 30.0))
		_frame(CAGE, Vector2(72,72), 4, index, Vector2(36,59), entry.actor.global_position + Vector2.DOWN * 11,
			Vector2.ONE * 0.72, 0, smoothstep(0.0, 0.15, entry.end - _clock))
	for shock in _shocks:
		if not shock.profile.is_empty() and is_instance_valid(shock.body):
			_visual.draw(self, shock.body, shock.profile, _clock)
	if not fighter.is_empty(): _draw_fighter()
	if not bolt.is_empty():
		var hand: Vector2 = bolt.at + bolt.axis * Rules.GRIP_OFFSET
		if bolt.charged and bolt.age < bolt.impact:
			for sign_y in [-1,1]: _arc(bolt.source + Vector2(0, sign_y * 24), hand)
			draw_circle(hand, 3 + bolt.age * 11, Color("aafaff"))
		_lash(bolt.age - bolt.impact, hand, bolt, 1)
		_links(bolt)
		if bolt.charged: _finisher(bolt)
