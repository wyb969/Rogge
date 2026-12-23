extends Node2D

const FX_ATLAS := preload("res://script/combat_fx_atlas.gd")
const CLEAVE := preload("res://rogge_art/combat-fx/cleave.png")

const ARC := preload("res://script/arc_motion.gd")
const MAX_ATTACKS := 12
const CAPS := {&"cleave":3,&"boomerang":4,&"mortar":3}
const SLASH_RADIUS := 84.0
const SLASH_HALF_ANGLE := 0.72
const MORTAR_RADIUS := 44.0
const BLADE_SPEED := 145.0
const BLADE_RADIUS := 12.0
const WARNINGS := preload("res://script/danger_art.gd")
const CUES := preload("res://script/enemy_cues.gd")
const MORTAR_HOLD := 0.25
const IMPACT_SECONDS := 0.18
class Slot:
	extends RefCounted
	var active := false
	var source: WeakRef
	var source_id := 0
	var kind: StringName
	var origin := Vector2.ZERO
	var target := Vector2.ZERO
	var heading := Vector2.RIGHT
	var age := 0.0
	var previous_age := 0.0
	var windup := 0.75
	var duration := 1.0
	var leg := 1.2
	var damage := 0.0
	var hit := false
	var released := false
var slots: Array[Slot] = []
var casts := 0
var cancelled := 0
var attempted_hits := 0
var _running := false
var _generation := 0
var _telegraphs := Node2D.new()
var _warn_audio: AudioStreamPlayer
var _impact_audio: AudioStreamPlayer
var _last_warning := -1000
@onready var game: Node = get_parent()

func _ready() -> void:
	z_index = 13
	# Share one ground canvas. Warnings go below the player's silhouette,
	# while projectiles and impact sprites stay above the player.
	_telegraphs.z_as_relative = false
	_telegraphs.z_index = 3
	_telegraphs.draw.connect(_draw_telegraphs)
	add_child(_telegraphs)
	for _i in MAX_ATTACKS: slots.append(Slot.new())
	_warn_audio = AudioStreamPlayer.new()
	_warn_audio.stream = preload("res://assest/sounds/trial_lock.wav")
	_warn_audio.volume_db = -24
	AudioManager.configure_sfx(_warn_audio)
	add_child(_warn_audio)
	_impact_audio = AudioStreamPlayer.new()
	_impact_audio.stream = preload("res://assest/sounds/bomb_burst.wav")
	_impact_audio.volume_db = -14
	AudioManager.configure_sfx(_impact_audio)
	add_child(_impact_audio)
	reset()

func reset() -> void:
	_running = false
	casts = 0
	cancelled = 0
	attempted_hits = 0
	clear_combat_effects()

func begin_run() -> void:
	reset()
	_running = true

func clear_combat_effects() -> void:
	_generation += 1
	for slot in slots:
		slot.active = false
		slot.source = null
	if _warn_audio!=null: _warn_audio.stop()
	if _impact_audio!=null: _impact_audio.stop()
	set_physics_process(false)
	set_process(false)
	_refresh_visuals()

func cast(actor: Node2D, kind: StringName) -> Slot:
	if not _running or not CAPS.has(kind) or not game.variety._battle_active() or not _source_ready(actor): return null
	var used := 0
	var free: Slot
	for slot in slots:
		if slot.active and slot.source_id==actor.get_instance_id(): return null
		if slot.active and slot.kind==kind: used += 1
		if not slot.active and free==null: free = slot
	if free==null or used>=int(CAPS[kind]): return null
	var direction: Vector2 = game.player.global_position-actor.global_position
	if direction.is_zero_approx(): direction = Vector2.RIGHT
	free.active = true
	free.source = weakref(actor)
	free.source_id = actor.get_instance_id()
	free.kind = kind
	free.origin = actor.global_position
	free.heading = direction.normalized()
	free.target = game.player.global_position
	if kind==&"boomerang": free.target = free.origin+free.heading*clampf(direction.length()+45.0,140.0,210.0)
	free.leg = free.origin.distance_to(free.target)/BLADE_SPEED
	free.windup = 1.1 if kind==&"mortar" else 0.75
	free.duration = free.windup+(free.leg*2 if kind==&"boomerang" else IMPACT_SECONDS)
	free.age = 0
	free.previous_age = 0
	free.damage = actor.projectile_damage
	free.hit = false
	free.released = false
	casts += 1
	var now := Time.get_ticks_msec()
	if now-_last_warning>160:
		_last_warning = now
		_warn_audio.play()
	set_physics_process(true)
	set_process(true)
	_refresh_visuals()
	return free

func _source_ready(actor: Node2D) -> bool:
	return is_instance_valid(actor) and not actor.is_queued_for_deletion() and not actor._death_started and not actor.is_frozen() and actor.electric_stun_left<=0 and actor.terrain_impulse.left<=0 and actor._airflow_left<=0 and actor._blast_left<=0

func cancel(slot: Slot, owner_actor: Node2D) -> void:
	if slot.active and slot.source_id==owner_actor.get_instance_id():
		slot.active = false
		slot.source = null
		cancelled += 1
		_refresh_visuals()

static func blade_position(slot: Slot, age: float) -> Vector2:
	var t := clampf((age-slot.windup)/maxf(slot.leg,0.001),0,2)
	return slot.origin.lerp(slot.target,t if t<=1 else 2-t)

static func _near_segment(point: Vector2, a: Vector2, b: Vector2) -> bool:
	return point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point,a,b))<=BLADE_RADIUS*BLADE_RADIUS

static func hits_point(slot: Slot, point: Vector2, before: float, after: float) -> bool:
	if after<slot.windup or before>slot.duration: return false
	if slot.kind==&"cleave":
		var offset := point-slot.origin
		var d := offset.length()
		return d<=SLASH_RADIUS and (d<0.001 or offset.dot(slot.heading)>=d*cos(SLASH_HALF_ANGLE))
	if slot.kind==&"mortar": return point.distance_squared_to(slot.target)<=MORTAR_RADIUS*MORTAR_RADIUS
	var a := blade_position(slot,before)
	var b := blade_position(slot,after)
	if before<slot.windup+slot.leg and after>=slot.windup+slot.leg:
		return _near_segment(point,a,slot.target) or _near_segment(point,slot.target,b)
	return _near_segment(point,a,b)

func _physics_process(delta: float) -> void:
	if get_tree().paused or not _running or not game.variety._battle_active(): return
	var active := false
	var generation := _generation
	for slot in slots:
		if not slot.active: continue
		var actor: Node2D = slot.source.get_ref() if slot.source!=null else null
		if not _source_ready(actor) or actor.global_position.distance_squared_to(slot.origin)>18.0*18.0:
			slot.active = false
			slot.source = null
			cancelled += 1
			continue
		var before := slot.age
		slot.previous_age = before
		slot.age = minf(slot.duration,slot.age+maxf(delta,0))
		if slot.age>=slot.windup and not slot.released:
			slot.released = true
			if slot.kind==&"mortar":
				if not _impact_audio.playing: _impact_audio.play()
			else:
				AudioManager.attacks.hostile()
		if not slot.hit and hits_point(slot,game.player.global_position,before,slot.age):
			slot.hit = true
			attempted_hits += 1
			game.player.receive_attack(slot.damage,actor)
			if generation!=_generation: return
		if slot.age>=slot.duration:
			slot.active = false
			slot.source = null
		else: active = true
	_refresh_visuals()
	if not active:
		set_physics_process(false)
		set_process(false)

func _process(_delta: float) -> void:
	if not get_tree().paused: _refresh_visuals()

func _refresh_visuals() -> void:
	_telegraphs.queue_redraw()
	queue_redraw()

func _draw_telegraphs() -> void:
	for slot in slots:
		if not slot.active: continue
		var warning := slot.age < slot.windup
		var progress := ARC.render_age(slot.previous_age, slot.age) / slot.windup if warning else 1.0
		var origin := to_local(slot.origin)
		var target := to_local(slot.target)
		if slot.kind == &"cleave":
			WARNINGS.sector(_telegraphs, origin, SLASH_RADIUS, slot.heading.angle(), SLASH_HALF_ANGLE, progress)
		elif slot.kind == &"boomerang":
			if warning: WARNINGS.lane(_telegraphs, origin, target, BLADE_RADIUS, progress, true, true)
		else:
			WARNINGS.circle(_telegraphs, target, MORTAR_RADIUS, progress)

func _draw() -> void:
	for slot in slots:
		if not slot.active: continue
		var age := ARC.render_age(slot.previous_age, slot.age)
		if slot.age < slot.windup:
			if slot.kind == &"mortar":
				_draw_seed(to_local(slot.origin), to_local(slot.target), age - MORTAR_HOLD, slot.windup - MORTAR_HOLD)
			continue
		var impact := clampf((age - slot.windup) / IMPACT_SECONDS, 0.0, 1.0)
		if slot.kind == &"cleave":
			FX_ATLAS.sweep(self, CLEAVE, to_local(slot.origin), slot.heading.angle(), SLASH_RADIUS, impact)
		elif slot.kind == &"boomerang":
			_draw_blade(slot, maxf(age, slot.windup))
		else:
			_draw_burst(to_local(slot.target), impact)

func _draw_blade(slot: Slot, age: float) -> void:
	# Afterimages sample the real return curve, even at the turnaround.
	var spin := (age - slot.windup) * 14.0
	for i in [2, 1, 0]:
		var lag := float(i) * 0.042
		if age - lag < slot.windup: continue
		var at := to_local(blade_position(slot, age - lag))
		draw_set_transform(at, spin - lag * 14.0)
		var tint := Color.WHITE if i == 0 else Color(WARNINGS.HOT, 0.42 / i)
		draw_texture(CUES.blade, Vector2(-10.5, -10.5), tint)
	draw_set_transform(Vector2.ZERO)

func _draw_seed(origin: Vector2, target: Vector2, age: float, flight: float) -> void:
	# Keep the shell and its three trailing sparks on the same ballistic clock.
	for i in range(3, 0, -1):
		var previous := age - 0.025 * i
		if previous < 0: continue
		var point := ARC.position_at(origin, target, previous, flight, 45.0)
		var side := 5.0 - i
		draw_rect(Rect2(point - Vector2.ONE * side * 0.5, Vector2.ONE * side), Color(WARNINGS.HOT, 1.0 / i))
	var at := ARC.position_at(origin, target, age, flight, 45.0)
	draw_texture(CUES.seed_orb, at - Vector2(6.5, 6.5))

func _draw_burst(at: Vector2, burst: float) -> void:
	var reach := MORTAR_RADIUS * (0.3 + 0.7 * burst)
	draw_arc(at, reach, 0, TAU, 24, Color(WARNINGS.LIGHT, 1.0 - burst), 3.0)
	for i in 6:
		var dir := Vector2.from_angle((i + 0.17) * TAU / 6.0)
		var end := at + dir * (15 + 20 * burst)
		draw_line(end - dir * 9, end, Color(WARNINGS.HOT, 1.0 - burst), 2.0)
		draw_texture(CUES.star, end - Vector2(4.5, 4.5), Color(Color.WHITE, 1.0 - burst))
