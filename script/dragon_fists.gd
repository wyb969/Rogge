extends Node2D

# One live swing per hand. Follow the player until contact, then leave the
# impact in world space. No timers, tweens or retained target references.
const ART := preload("res://script/dragon_fist_art.gd")
const FISTS := ["left_fist", "right_fist"]
const IDS := ["left_fist", "right_fist", "dragon_amp"]
const MIN_INTERVAL := {"left_fist":0.28, "right_fist":0.57, "dragon_amp":12.0}
const BURST_PERIOD := 6.0
const BURST_COUNT := 12
const STEP := 0.09
const SONG_LENGTH := 6.0
const AMP := "dragon_amp"
const MAX_LEVEL := 5
var levels := {"left_fist":0, "right_fist":0, "dragon_amp":0}
var forged_stats := {}
var cooldowns := {"left_fist":0.0, "right_fist":0.0}
var burst_left := 0
var burst_cooldown := 0.0
var burst_strikes := 0
var song_left := 0.0
var song_cooldown := 0.0
var songs := 0
var hits := 0
var casts := 0
var _clock := 0.0
var _generation := 0
var _next_punch := 0.0
var _probe := 0.0
var _aim := Vector2.RIGHT
var _attacks := {}
var _targets: Array[Node2D] = []
var _beat := 0.0
var _back := Node2D.new()
@onready var game: Node = get_parent()

static func stats_for(id: String, rank: int) -> Dictionary:
	var n := clampi(rank, 1, MAX_LEVEL)-1
	match id:
		"left_fist": return {"damage":14.0+5*n, "range":60.0+4*n, "interval":0.38-0.025*n}
		"right_fist": return {"damage":34.0+12*n, "range":52.0+4*n, "interval":0.85-0.07*n}
		"dragon_amp": return {"bonus":0.30, "interval":clampf(19.0-rank,12.0,18.0), "duration":SONG_LENGTH}
	return {}

func _stats(id: String) -> Dictionary:
	var data: Dictionary = forged_stats[id] if forged_stats.has(id) else stats_for(id, levels[id])
	# A permanent orange profile already includes this 20% bonus.
	if id != AMP and levels[id] < 9 and game.player.awakened.has(id):
		data = data.duplicate()
		data.damage *= 1.20
	return data

func _ready() -> void:
	z_index = 11
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_back.name = "DragonBehind"
	_back.z_index = -8
	add_child(_back)
	_back.draw.connect(_draw_behind)
	reset()

func _notification(what: int) -> void:
	if song_left <= 0: return
	if what == NOTIFICATION_PAUSED: AudioManager.pause_dragon_song(true)
	if what == NOTIFICATION_UNPAUSED: AudioManager.pause_dragon_song(false)

func _exit_tree() -> void:
	if song_left > 0: AudioManager.stop_dragon_song()

func has_gloves() -> bool:
	return levels.left_fist > 0 or levels.right_fist > 0

func paired() -> bool:
	return levels.left_fist > 0 and levels.right_fist > 0

func upgrade(id: String) -> void:
	if not levels.has(id): return
	var rank := mini(1 if id == AMP else MAX_LEVEL, levels[id]+1)
	_set_level(id, rank)

func set_forged_stats(id: String, rank: int, stats: Dictionary) -> void:
	if not levels.has(id): return
	if rank > 0: forged_stats[id] = stats
	else: forged_stats.erase(id)
	_set_level(id, maxi(rank,0))

func _set_level(id: String, rank: int) -> void:
	var old: int = levels[id]
	var both := paired()
	levels[id] = rank
	if id == AMP:
		if rank == 0:
			_stop_song()
			song_cooldown = 0.0
		else:
			var interval: float = _stats(AMP).interval
			if old == 0: song_cooldown = 1.0
			else: song_cooldown = minf(song_cooldown, interval)
			_refresh_bonus()
	else:
		if rank == 0:
			_attacks.erase(id)
			cooldowns[id] = 0.0
		if paired() and not both:
			burst_cooldown = 1.15
		elif both and not paired():
			_cancel_burst()
			AudioManager.stop_fist_audio()
	set_physics_process(levels.left_fist+levels.right_fist+levels.dragon_amp>0)
	queue_redraw()
	_back.queue_redraw()

func _refresh_bonus() -> void:
	var bonus := 0.0
	if levels.dragon_amp: bonus = 0.5 if song_left > 0 else float(_stats(AMP).bonus)
	game.player.melee_multiplier = 1.0 + bonus

func _stop_song() -> void:
	if song_left > 0: AudioManager.stop_dragon_song()
	song_left = 0.0
	queue_redraw()
	_refresh_bonus()
	_back.queue_redraw()

func _cancel_burst() -> void:
	burst_left = 0
	burst_cooldown = 0.0
	_next_punch = 0.0
	_probe = 0.0
	for id in FISTS:
		if _attacks.has(id) and _attacks[id].burst: _attacks.erase(id)

func clear_combat_effects() -> void:
	_generation += 1
	_attacks.clear()
	_targets.clear()
	_cancel_burst()
	_stop_song()
	AudioManager.stop_fist_audio()
	_beat = 0
	for id in FISTS: cooldowns[id] = 0.0
	burst_cooldown = 1.15 if paired() else 0.0
	song_cooldown = 1.0 if levels.dragon_amp else 0.0
	queue_redraw()

func reset() -> void:
	for id in IDS: levels[id] = 0
	forged_stats.clear()
	_clock = 0
	songs = 0
	hits = 0
	casts = 0
	burst_strikes = 0
	_aim = Vector2.RIGHT
	clear_combat_effects()
	set_physics_process(false)

func _tick_song(delta: float) -> void:
	if song_left > 0:
		if song_left <= delta+0.000001: _stop_song()
		else: song_left -= delta
	song_cooldown -= delta
	if song_cooldown <= 0.000001:
		songs += 1
		song_cooldown = _stats(AMP).interval
		song_left = SONG_LENGTH
		RunDiagnostics.mark_transition("dragon_song", {"count":songs})
		_refresh_bonus()
		AudioManager.start_dragon_song()
	if song_left > 0: _back.queue_redraw()

static func _size(actor: Node2D) -> float:
	return 22.0 if "boss_current_health" in actor else 8.0

static func _can_hit(actor: Node2D) -> bool:
	return is_instance_valid(actor) and not actor.is_queued_for_deletion() and actor.has_method("apply_hit") and (not actor.has_method("vulnerable") or actor.vulnerable())

func _acquire(reach: float) -> bool:
	var origin: Vector2 = game.player.global_position
	_targets.clear()
	CombatTargets.fill_in_radius(origin,(reach+22)*(reach+22),game,_targets)
	var found := false
	var nearest := reach
	for actor in _targets:
		if not _can_hit(actor): continue
		var offset := actor.global_position-origin
		var edge := offset.length()-_size(actor)
		if edge > nearest or (found and edge == nearest): continue
		found = true
		nearest = edge
		if not offset.is_zero_approx(): _aim = offset.normalized()
	_targets.clear()
	return found

func cast(id: String) -> bool:
	if id not in FISTS or levels[id] <= 0 or burst_left or cooldowns[id]>0 or _attacks.has(id): return false
	if not game.variety._battle_active() or game.player.electric_stun_left > 0: return false
	var stats := _stats(id)
	if not _acquire(stats.range): return false
	_begin(id, stats, false, false)
	return true

func _begin(id: String, stats: Dictionary, burst: bool, final: bool) -> void:
	var heavy := id == "right_fist"
	var windup := 0.12 if heavy else 0.06
	if burst: windup = 0.06 if final else 0.033
	var strength := (1.6 if final else 0.65) if burst else 1.0
	var reach: float = stats.range
	if burst: reach = _burst_range()
	var duration := 0.33 if heavy else 0.23
	if burst: duration = 0.34 if final else 0.158
	_attacks[id] = {
		"dir":_aim,"center":game.player.global_position,"reach":reach,
		"age":0.0,"windup":windup,"duration":duration,"heavy":heavy,"burst":burst,
		"final":final,"damage":float(stats.damage)*strength,"step":BURST_COUNT-burst_left,
		"done":false,"landed":false,"impact":Vector2.ZERO
	}
	casts += 1
	cooldowns[id] = stats.interval if not burst else (0.45 if final else 0.22)

func _burst_range() -> float:
	return maxf(_stats("left_fist").range,_stats("right_fist").range)+8

func _impact(id: String, strike: Dictionary) -> void:
	var gen := _generation
	strike.done = true
	var at: Vector2 = game.player.global_position
	strike.center = at
	var aim: Vector2 = strike.dir
	var reach: float = strike.reach
	var strong: bool = strike.final or (strike.heavy and not strike.burst)
	var width := 32.0 if strike.final else (22.0 if strong else 12.0)
	var damage: float = game.player.melee_damage(strike.damage)
	_targets.clear()
	CombatTargets.fill_in_radius(at,(reach+22)*(reach+22),game,_targets)
	for actor in _targets:
		if not _can_hit(actor): continue
		var offset := actor.global_position-at
		var radius := _size(actor)
		if offset.dot(aim)<0 or absf(offset.cross(aim))>width+radius: continue
		if offset.length_squared()>(reach+radius)*(reach+radius): continue
		var first: bool = not strike.landed
		if first: strike.impact = actor.global_position
		actor.apply_hit({"attack":id, "damage":damage,"direction":aim,"source":self,
			"impact_sound":&"silent","hitstop":first and strong,"budget_impact":true})
		if gen!=_generation or not _attacks.has(id) or not game.variety._battle_active(): return
		hits += 1
		strike.landed = true
		if strong and is_instance_valid(actor) and not actor.is_queued_for_deletion() and actor.has_method("apply_blast_impulse") and not "boss_current_health" in actor:
			actor.apply_blast_impulse(aim*(330.0 if strike.final else 175.0),0.16 if strike.final else 0.11)
	_targets.clear()
	if strike.landed:
		AudioManager.play_fist(id,strike.burst,strike.final)
		_beat = 1.0
		game.player.melee_kick(aim,4.0 if strong else 1.8)
		if strong: game.combat_feedback.camera_impulse(2.25 if strike.final else 0.85, aim)

func _tick_flurry(delta: float) -> bool:
	burst_cooldown = maxf(0.0,burst_cooldown-delta)
	_probe = maxf(0,_probe-delta)
	if burst_left == 0:
		if burst_cooldown>0.00001: return false
		if _probe>0: return true
		for punch in _attacks.values():
			if not punch.done: return true
		if not _acquire(_burst_range()):
			_probe = 0.08
			return true
		burst_cooldown = BURST_PERIOD
		burst_left = BURST_COUNT
		_next_punch = 0.0
	else:
		_next_punch -= delta
	if _next_punch <= 0.00001:
		var id: String = FISTS[(BURST_COUNT-burst_left)%2]
		if burst_left < BURST_COUNT: _acquire(_burst_range())
		_begin(id,_stats(id),true,burst_left == 1)
		burst_left -= 1
		burst_strikes += 1
		_next_punch += STEP
	return true

func _physics_process(delta: float) -> void:
	if not game.variety._battle_active(): return
	_clock += delta
	_beat = maxf(0,_beat-delta*8)
	if levels.dragon_amp: _tick_song(delta)
	if song_left>0 or has_gloves(): queue_redraw()
	if not levels.left_fist and not levels.right_fist: return
	if game.player.electric_stun_left > 0:
		if _attacks.size() or burst_left:
			_attacks.clear()
			burst_left = 0
			AudioManager.stop_fist_audio()
		return
	var gen := _generation
	for id in FISTS:
		cooldowns[id] = maxf(0,cooldowns[id]-delta)
		if not _attacks.has(id): continue
		var strike: Dictionary = _attacks[id]
		strike.age += delta
		if not strike.done and strike.age+0.000001 >= strike.windup:
			_impact(id,strike)
			if gen != _generation or not game.variety._battle_active(): return
		if strike.age >= strike.duration: _attacks.erase(id)
	if paired() and _tick_flurry(delta): return
	for id in FISTS:
		if levels[id] and cooldowns[id]<=0.000001 and not _attacks.has(id):
			cooldowns[id] = 0.0
			if not cast(id): cooldowns[id] = 0.08

func _hand() -> Vector2:
	return game.player.global_position - Vector2(0,game.player.terrain_impulse.height())

func _draw_behind() -> void:
	if song_left>0: ART.dragon(_back,_hand(),SONG_LENGTH-song_left,true,_beat)

func _draw() -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.player): return
	var at := _hand()
	if song_left>0:
		ART.dragon(self,at,SONG_LENGTH-song_left,false,_beat)
		ART.music(self,at,SONG_LENGTH-song_left)
	if game.player.electric_stun_left > 0: return
	for id in FISTS:
		if not levels[id]: continue
		if _attacks.has(id): ART.punch(self,at,id,_attacks[id],song_left>0)
		else: ART.idle(self,at,id,_clock)
	if paired(): ART.meter(self,at,burst_cooldown,burst_left,_clock)
