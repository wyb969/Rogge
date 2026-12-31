extends RefCounted
## Each encounter owns one clock. Every surviving boss shares that clock,
## so knocking out one falcon does not restart the 10-second interval.

const INTERVAL := 10.0
const SLOT := ^"BossOverdrive"
const AURA := preload("res://script/overdrive_aura.gd")
const CLOCK := preload("res://script/overdrive_clock.gd")

static func start(game: Node, bodies: Array) -> Encounter:
	clear(game)
	if bodies.is_empty(): return null
	var event := Encounter.new()
	event.name = "BossOverdrive"
	event.layer = 91
	event.process_physics_priority = -10
	game.add_child(event)
	event.begin(game, bodies)
	return event

static func clear(game: Node) -> void:
	var event := game.get_node_or_null(SLOT) as Encounter
	if event: event.finish()

class Encounter extends CanvasLayer:
	var game: Node
	var members: Array[Node2D] = []
	var rings: Array[Node2D] = []
	var clock := CLOCK.new()
	var elapsed := 0.0
	var tier := 0

	func begin(run: Node, bodies: Array) -> void:
		game = run
		add_child(clock)
		clock.present(0, 0)
		for boss: Node2D in bodies:
			members.append(boss)
			var ring := AURA.new()
			rings.append(ring)
			ring.anchor(boss)
			ring.present(0, 0)

	func _physics_process(delta: float) -> void:
		if is_queued_for_deletion() or get_tree().paused: return
		if game.player.player_health <= 0 or game._death_presented or game.spawner._run_closed or not game.spawner._boss_fight_active:
			finish()
			return
		# Count active seconds across short combat freezes.
		# A paused menu or a pending defeat cannot advance the clock.
		elapsed += delta / maxf(Engine.time_scale, 0.001)
		var next := floori((elapsed + 1e-06) / INTERVAL)
		var phase := maxf(0, elapsed - next * INTERVAL)
		var active := false
		for i in members.size():
			var boss := members[i]
			if not is_instance_valid(boss) or boss.is_queued_for_deletion(): continue
			if boss.is_dying or not game.spawner._active_bosses.has(boss):
				rings[i].hide()
				boss.overdrive_multiplier = 1.0
				continue
			active = true
			if next != tier:
				# Derive each multiplier from the encounter tier, without stacking
				# on the previous frame. Keep the result finite in extended tests.
				boss.overdrive_multiplier = minf(pow(2.0, next), 1e+300)
			rings[i].present(next, phase)
		if not active:
			finish()
			return
		if next != tier:
			tier = next
			game.get_node("/root/AudioManager").play_juice("storm")
		clock.present(tier, phase)

	func finish() -> void:
		if is_queued_for_deletion(): return
		hide()
		for boss in members:
			if is_instance_valid(boss):
				boss.overdrive_multiplier = 1.0
		for ring in rings:
			if is_instance_valid(ring):
				ring.hide()
				ring.queue_free()

		queue_free()
		get_parent().remove_child(self)
