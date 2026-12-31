extends Node2D

# A single in-flight swing per slot. Nothing here owns enemy lifetime or hit stop.
const ART := preload("res://script/melee_art.gd")
const IDS := ["twin_fangs", "star_maul", "cloud_pike"]
const MAX_LEVEL := 5
const MIN_INTERVAL := {"twin_fangs":0.25, "star_maul":0.72, "cloud_pike":0.39}
const WINDUP := {"twin_fangs":0.076, "star_maul":0.28, "cloud_pike":0.112}
const LENGTH := {"twin_fangs":0.24, "star_maul":0.64, "cloud_pike":0.36}
const SOUNDS := {
	"twin_fangs":[preload("res://assest/sounds/melee/twin_fangs.wav"), -10],
	"crescent":[preload("res://assest/sounds/melee/crescent.wav"), -8],
	"windup":[preload("res://assest/sounds/melee/windup.wav"), -13],
	"star_maul":[preload("res://assest/sounds/melee/star_maul.wav"), -6],
	"cloud_pike":[preload("res://assest/sounds/melee/cloud_pike.wav"), -9],
	"sweet":[preload("res://assest/sounds/melee/sweet.wav"), -12],
}
var levels := {"twin_fangs":0, "star_maul":0, "cloud_pike":0}
var cooldowns := {"twin_fangs":0.0, "star_maul":0.0, "cloud_pike":0.0}
var forged_stats: Dictionary = {}
var casts := 0
var hits := 0
var chain := 0
var _chain_left := 0.0
var _clock := 0.0
var _generation := 0
var _voices := {}
var _swings := {}
var _targets: Array[Node2D] = []
@onready var game: Node = get_parent()

static func stats_for(id: String, rank: int) -> Dictionary:
	var step := clampi(rank, 1, MAX_LEVEL) - 1
	match id:
		"twin_fangs": return {"damage":14.0+6*step, "range":56.0+4*step, "interval":0.40-0.03*step}
		"star_maul": return {"damage":66.0+23*step, "radius":56.0+4*step, "interval":1.80-0.14*step}
		"cloud_pike": return {"damage":25.0+10*step, "range":126.0+10*step, "interval":0.94-0.085*step}
	return {}

func _ready() -> void:
	z_index = 11
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for key in SOUNDS:
		var voice := AudioStreamPlayer.new()
		AudioManager.configure_sfx(voice)
		voice.stream = SOUNDS[key][0]
		voice.volume_db = SOUNDS[key][1]
		voice.max_polyphony = 1
		_voices[key] = voice
		add_child(voice)
	reset()

func _play(key: String, pitch := 1.0) -> void:
	var voice: AudioStreamPlayer = _voices[key]
	voice.pitch_scale = pitch
	voice.play()

func upgrade(id: String) -> void:
	if id not in IDS: return
	levels[id] = mini(MAX_LEVEL, levels[id]+1)
	cooldowns[id] = minf(cooldowns[id], 0.3)
	set_physics_process(true)

func set_forged_stats(id: String, rank: int, stats: Dictionary) -> void:
	if id not in IDS: return
	if levels[id] == 0: cooldowns[id] = 0.15
	levels[id] = maxi(0, rank)
	if rank > 0:
		forged_stats[id] = stats
		set_physics_process(true)
	else:
		forged_stats.erase(id)
		_swings.erase(id)
		_voices[id].stop()
		match id:
			"twin_fangs":
				chain = 0
				_chain_left = 0
				_voices.crescent.stop()
			"star_maul": _voices.windup.stop()
			"cloud_pike": _voices.sweet.stop()
		if levels.twin_fangs + levels.star_maul + levels.cloud_pike == 0:
			clear_combat_effects()
			set_physics_process(false)
	queue_redraw()

func reset() -> void:
	for id in IDS: levels[id] = 0
	forged_stats.clear()
	casts = 0
	hits = 0
	_clock = 0
	clear_combat_effects()
	set_physics_process(false)

func clear_combat_effects() -> void:
	_generation += 1
	for id in IDS: cooldowns[id] = 0.0
	for voice in _voices.values(): voice.stop()
	_swings.clear()
	_targets.clear()
	chain = 0
	_chain_left = 0
	queue_redraw()

static func _body(actor: Node2D) -> float:
	return 22.0 if "boss_current_health" in actor else 8.0

# Compare the near edge so a small enemy outside the swing cannot hide a
# larger boss that is already within reach. Keep stable order on ties.
func _acquire(origin: Vector2, reach: float) -> Node2D:
	var target: Node2D
	_targets.clear()
	CombatTargets.fill_in_radius(origin, (reach+22.0)*(reach+22.0), game, _targets)
	var best := reach
	for actor in _targets:
		if not actor.has_method("apply_hit") or (actor.has_method("vulnerable") and not actor.vulnerable()): continue
		var distance := origin.distance_to(actor.global_position)-_body(actor)
		if distance < best or (distance == best and not target):
			target = actor
			best = distance
	_targets.clear()
	return target

func cast(id: String) -> bool:
	if id not in IDS or levels[id] <= 0 or cooldowns[id] > 0 or _swings.has(id): return false
	if not game.variety._battle_active() or game.player.electric_stun_left > 0: return false
	var origin: Vector2 = game.player.global_position
	var stats: Dictionary = forged_stats[id] if forged_stats.has(id) else stats_for(id, levels[id])
	var finish := id == "twin_fangs" and chain == 2
	var reach := float(stats.get("range",stats.get("radius",0.0))) * (1.35 if finish else 1.0)
	var lock_range := 62.0 + reach * 0.65 if id == "star_maul" else reach
	var target := _acquire(origin, lock_range)
	if target == null: return false
	var offset := target.global_position - origin
	var direction := Vector2.RIGHT if offset.is_zero_approx() else offset.normalized()
	_swings[id] = {
		"age":0.0, "windup":WINDUP[id], "length":LENGTH[id], "done":false,
		"dir":direction, "center":origin+offset.limit_length(62) if id == "star_maul" else origin,
		"damage":float(stats.damage)*(1.75 if finish else 1.0), "reach":reach,
		"finish":finish, "side":-1 if chain == 1 else 1, "sweet":false, "landed":false
	}
	cooldowns[id] = maxf(MIN_INTERVAL[id], stats.interval)
	casts += 1
	match id:
		"star_maul": _play("windup")
		"twin_fangs":
			if finish: _play("crescent")
			else: _play(id, 1.04 if chain == 0 else 0.96)
		_: _play(id)
	return true

func _impact(id: String, swing: Dictionary) -> void:
	var generation := _generation
	var stop_used := false
	swing.done = true
	if id != "star_maul": swing.center = game.player.global_position
	else: _play(id)
	var origin: Vector2 = swing.center
	var aim: Vector2 = swing.dir
	var reach: float = swing.reach
	var scan := reach + (28.0 if id == "cloud_pike" else 22.0)
	var base_damage: float = game.player.melee_damage(swing.damage)
	_targets.clear()
	CombatTargets.fill_in_radius(origin, scan*scan, game, _targets)
	for actor in _targets:
		if not is_instance_valid(actor) or actor.is_queued_for_deletion() or not actor.has_method("apply_hit"): continue
		if actor.has_method("vulnerable") and not actor.vulnerable(): continue
		var offset := actor.global_position-origin
		var forward := offset.dot(aim)
		var damage := base_damage
		var body := _body(actor)
		if id != "cloud_pike" and offset.length_squared() > (reach+body)*(reach+body): continue
		if id == "twin_fangs" and not swing.finish:
			if forward < 0 or forward + body < offset.length()*cos(deg_to_rad(75)): continue
		if id == "cloud_pike":
			# 11 px of steel plus the near edge of a typical enemy's body.
			var tip_gap := maxf(0,forward-reach)
			var edge_gap := maxf(0,absf(offset.cross(aim))-11.0)
			if forward < 0 or tip_gap*tip_gap + edge_gap*edge_gap > body*body: continue
			if forward >= reach*2.0/3.0:
				damage *= 2.0
				swing.sweet = true
		var direction := aim if offset.is_zero_approx() or id == "cloud_pike" else offset.normalized()
		var heavy: bool = id == "star_maul" or swing.finish or swing.sweet
		actor.apply_hit({"attack":id, "damage":damage, "direction":direction, "source":self,
			"impact_sound":&"wood" if id == "star_maul" else &"steel",
			"hitstop":heavy and not stop_used, "budget_impact":true})
		stop_used = stop_used or heavy
		# apply_hit may synchronously end a trial or transition the entire run.
		if generation != _generation or not _swings.has(id) or not game.variety._battle_active(): return
		swing.landed = true
		hits += 1
		if id == "star_maul" and is_instance_valid(actor) and not actor.is_queued_for_deletion() and actor.has_method("apply_blast_impulse") and not "boss_current_health" in actor:
			actor.apply_blast_impulse(direction*280.0, 0.16)
	_targets.clear()
	if id == "twin_fangs":
		chain = chain + 1 if swing.landed and not swing.finish else 0
		_chain_left = 1.5 if chain else 0.0
	if not swing.landed: return
	if id == "star_maul":
		game.player.melee_kick(Vector2.DOWN, 4.0)
	else:
		game.player.melee_kick(aim, 4.0 if id == "cloud_pike" else 2.0)
	if swing.sweet:
		_play("sweet")
		game.combat_feedback.camera_impulse(0.65, aim)
	elif id == "star_maul":
		game.combat_feedback.camera_impulse(2.4, Vector2.DOWN)
	elif swing.finish:
		game.combat_feedback.camera_impulse(1.15, aim)

func _physics_process(delta: float) -> void:
	if not game.variety._battle_active(): return
	_clock += delta
	_chain_left = maxf(0, _chain_left-delta)
	if _chain_left == 0: chain = 0
	var generation := _generation
	for id in IDS:
		if levels[id] == 0: continue
		cooldowns[id] = maxf(0, cooldowns[id]-delta)
		if _swings.has(id):
			var swing: Dictionary = _swings[id]
			swing.age += delta
			if not swing.done and swing.age >= swing.windup:
				_impact(id, swing)
				if generation != _generation or not game.variety._battle_active(): return
			if swing.age >= swing.length: _swings.erase(id)
		elif cooldowns[id] <= 0 and not cast(id):
			cooldowns[id] = 0.08
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.player): return
	var origin: Vector2 = game.player.global_position
	var hand := origin - Vector2(0, game.player.terrain_impulse.height())
	# Draw active cuts as usual. Keep the guard pose legible when a fist owns the hands.
	var guarding: bool = game.get("dragon_fists") != null and game.dragon_fists.has_gloves()
	var slot := 0
	for id in IDS:
		if levels[id] < 1: continue
		if _swings.has(id): ART.attack(self, id, _swings[id], hand)
		elif not guarding and game.player.electric_stun_left <= 0: ART.idle(self, id, slot, hand, _clock)
		slot += 1
	if chain: ART.combo(self, hand, chain, _chain_left)
