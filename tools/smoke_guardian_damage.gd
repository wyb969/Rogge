extends SceneTree
const RULE := preload("res://script/guardian_counters.gd")
const DAMAGE := preload("res://script/guardian_damage.gd")

class Target extends Node2D:
	var packet := {}
	func apply_hit(hit: Dictionary) -> void: packet = hit

class Rig extends Node2D:
	var hits := 0
	var player: Node2D = self
	func melee_damage(amount: float) -> float: return amount
	func _live(_actor: Node2D) -> bool: return true

var failures: Array[String] = []
var checks := 0

func _init() -> void: call_deferred("_run")

func _expect(hit: Dictionary, kind: int, scale: float, immune := -1) -> void:
	checks += 1
	var got := DAMAGE.multiplier(hit, kind, immune)
	if not is_equal_approx(got, scale):
		failures.append("%s rule %s immunity %s produced %s, expected %s" % [hit,kind,immune,got,scale])

func _matrix() -> void:
	for id in ["twin_fangs","star_maul","cloud_pike","draw_slash","light_thorn","thorn_whip","lightning_whip","left_fist","right_fist","ghost_dash","blood_vortex"]:
		_expect({"attack":id}, RULE.SUMMON, 1.3)
		_expect({"attack":id}, RULE.DISTANCE, 1.3)
	for id in ["silver_knife","cross_blade","axe_up"]:
		_expect({"attack":id}, RULE.SUMMON, 1.3)
		_expect({"attack":id}, RULE.DISTANCE, 0.7)
	for id in ["bot_laser","bot_rocket","atlas_cannon","drone","drone_laser"]:
		_expect({"effect":id}, RULE.SUMMON, 0.7)
		_expect({"effect":id}, RULE.DISTANCE, 0.7)
	for id in ["fighter_whip","atlas_slam","errand_box"]:
		_expect({"attack":id}, RULE.SUMMON, 0.7)
		_expect({"attack":id}, RULE.DISTANCE, 1.3)
	for id in ["aws","lightning","molotov","banana_fan","ice_wave","projectile","bomb","rune_bolt","pulse_aura","portal_gun"]:
		_expect({"effect":id}, RULE.DISTANCE, 0.7)
	_expect({"visual_effect":&"pulse_aura"}, RULE.DISTANCE, 1.0)
	_expect({"attack":&"circle_up"}, RULE.DISTANCE, 1.3)
	_expect({"effect":"burn","from_status":true}, RULE.DISTANCE, 1.0)
	var elements := [
		["molotov","burn","burn_tick"],
		["ice_wave","ice_spikes"],
		["lightning_whip","fighter_whip","thunder_blessing","electric_grid","lightning","lightning_ring","micro_cell","worker_zap"]
	]
	for immunity in 3:
		for i in 3:
			for id in elements[i]:
				var packet := {"effect":id,"from_status":true}
				_expect(packet, RULE.ELEMENT, 0.0 if i == immunity else 1.0, immunity)
				_expect(packet, RULE.CONTROL, 1.0, immunity)
				_expect(packet, -1, 1.0, immunity)
		_expect({"effect":"poison_trail","from_status":true}, RULE.ELEMENT, 1.0, immunity)
		_expect({"effect":"aws"}, RULE.ELEMENT, 2.0, immunity)
		_expect({"damage":10}, RULE.ELEMENT, 2.0, immunity)
		_expect({"effect":"fan_status_bonus","damage_is_final":true}, RULE.ELEMENT, 1.0, immunity)
	_expect({"effect":"electric_grid","damage_is_final":true}, RULE.ELEMENT, 0.0, RULE.ELECTRIC)
	_expect({"effect":"ice_spikes","damage_is_final":true}, RULE.ELEMENT, 0.0, RULE.ICE)
	_expect({"attack":&"molotov","effect":"burn"}, RULE.DISTANCE, 0.7)
	_expect({"attack":&"fighter_whip","damage_is_final":true}, RULE.SUMMON, 1.0)

func _producers() -> void:
	# One arc controller sends the hero and the visiting fighter's attacks.
	# Another controller sends both ranged and contact mech hits.
	var rig := Rig.new()
	root.add_child(rig)
	var target := Target.new()
	target.add_to_group("EnemyGroup")
	rig.add_child(target)
	target.position = Vector2(74,0)
	var whips: Node = load("res://script/five_whips.gd").new()
	rig.add_child(whips)
	whips.game = rig
	for summoned in [false,true]:
		target.packet = {}
		whips._strike({"at":Vector2.ZERO,"axis":Vector2.RIGHT,"reach":150.0,
			"level":1,"charged":false,"damage":40.0},summoned)
		_expect(target.packet, RULE.SUMMON, 0.7 if summoned else 1.3)
		_expect(target.packet, RULE.ELEMENT, 0.0, RULE.ELECTRIC)
	var squad: Node = load("res://script/summon_squad.gd").new()
	rig.add_child(squad)
	squad._running = true
	var bot = squad.bots[1]
	bot.lv = 1
	bot.data = {"range":180.0, "width":25.0, "dmg":60.0}
	squad._beam(bot,false)
	_expect(target.packet, RULE.DISTANCE, 0.7)
	_expect(target.packet, RULE.SUMMON, 0.7)
	squad._strike(target,30.0,Vector2.DOWN)
	_expect(target.packet, RULE.DISTANCE, 1.3)
	_expect(target.packet, RULE.SUMMON, 0.7)
	rig.free()

func _run() -> void:
	_matrix()
	_producers()
	# The real bot beam starts an audio voice. Allow its mix fence to retire.
	for voice in root.find_children("*","AudioStreamPlayer",true,false): voice.stop()
	for i in 8:
		OS.delay_msec(10)
		await process_frame
	for failure in failures: push_error(failure)
	if failures.is_empty(): print("GUARDIAN DAMAGE OK: %s checks" % checks)
	quit(0 if failures.is_empty() else 1)
