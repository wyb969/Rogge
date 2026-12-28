extends SceneTree
## --headless --fixed-fps 60 --script res://tools/benchmark_summons.gd
## Times one full summon controller physics step, including real damage callbacks.
## Rendering, browser, enemy AI and the rest of the frame are outside the timer.
const ACTORS := 180
const FRAMES := 2400
const DT := 1.0 / 60.0
const HP := 1000000.0
const CARDS := preload("res://script/summon_stats.gd").IDS
var _enemies: Array[Node2D] = []
var _spawn := PackedVector2Array()
var _failures: Array[String] = []
var _registry: Node

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, issue: String) -> void:
	if not ok and issue not in _failures: _failures.append(issue)

func _run() -> void:
	seed(94815)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	_registry = root.get_node("CombatTargets")
	for i in 4: await process_frame
	# A rolled start suppresses the default axe and books.
	await main._launch_run(&"", {"cards":[]})
	var g: Node = main.game
	g.spawner.stop_run()
	g.spawner.process_mode = Node.PROCESS_MODE_DISABLED
	g.spawner.set_process(false)
	g.variety.set_process(false)
	g.weather.stop()
	g.meteors.process_mode = Node.PROCESS_MODE_DISABLED
	g.player.set_physics_process(false)
	g.clear_enemies()
	for i in 3: await process_frame
	var scene: PackedScene = load("res://scenes/enemy_shell.tscn")
	var data := load("res://resource/Enemy_1.tres")
	for i in ACTORS:
		var e: Node2D = scene.instantiate()
		e.set_enemy_data(data)
		e.set_player_ref(g.player)
		e.add_to_group("EnemyGroup")
		g.add_child(e)
		e.process_mode = Node.PROCESS_MODE_DISABLED
		e.health = HP
		e.global_position = g.player.global_position + Vector2((i % 15 - 7) * 28, (floori(i / 15.0) - 5.5) * 28)
		_enemies.append(e)
		_spawn.append(e.global_position)
	_check(g.variety._battle_active(), "battle must be active")
	_check(get_node_count_in_group("EnemyGroup") == ACTORS, "unexpected baseline enemy count")
	for rank in [0,7,12]:
		await _sample(g, rank)
	g.summons.reset()
	for e in _enemies:
		_check(e.summon_grabber == null and e.summon_taunter == null and e.summon_shred == 0, "unreleased state")
	_enemies.clear()
	g.end_game()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	for i in 5: await process_frame
	for message in _failures: push_error(message)
	if _failures.is_empty(): print("SUMMON BENCH OK")
	quit(0 if _failures.is_empty() else 1)

func _sample(g: Node, rank: int) -> void:
	var s: Node = g.summons
	s.reset()
	for j in ACTORS:
		_enemies[j].health = HP
		_enemies[j].global_position = _spawn[j]
	if rank > 0:
		for id in CARDS: s.set_forged_stats(id,rank,s.stats_for(id,rank))
	_check(s.is_physics_processing() == (rank > 0), "idle controller should be disabled")
	# We own the stepping, but yield a real process frame for every sample to
	# advance the shared impact budget and flush effects. Never double step.
	s.set_physics_process(false)
	var costs := PackedInt64Array()
	costs.resize(FRAMES)
	var queries := 0
	var candidates := 0
	var peak_queries := 0
	var peak_rockets := 0
	var peak_fx := 0
	var active_bots := 0
	var peak_bots := 0
	var tree_nodes: int = s.find_children("*","",true,false).size()
	var max_us := -1
	var max_kind := ""
	var over4 := 0
	var over8 := 0
	var over16 := 0
	var entries := 0
	for frame in FRAMES:
		if rank > 0 and not s.piloting and s.ready_in <= 0: s.request_board()
		var before: int = _registry.queries
		var nearby: int = _registry.candidates_examined
		var was_piloting: bool = s.piloting
		var held: Node2D = s._caught
		var beams: int = s.beams
		var slams: int = s.slams
		var fired: int = s.launched
		var landed: int = s.landed
		# The zero-card case mimics an actual idle frame: no controller call.
		var start := Time.get_ticks_usec()
		if rank > 0: s._physics_process(DT)
		var usec := Time.get_ticks_usec() - start
		costs[frame] = usec
		# Allow full motion in a grab, then restore the same test grid.
		if is_instance_valid(held) and held != s._caught:
			var original := _enemies.find(held)
			_check(original >= 0, "unexpected target")
			if original >= 0: held.global_position = _spawn[original]
		queries += _registry.queries - before
		candidates += _registry.candidates_examined - nearby
		peak_queries = maxi(peak_queries,_registry.queries-before)
		if s.piloting and not was_piloting: entries += 1
		if usec > max_us:
			max_us = usec
			max_kind = "frame=%d beams=%d launched=%d landed=%d slams=%d queries=%d" % [frame,s.beams-beams,s.launched-fired,s.landed-landed,s.slams-slams,_registry.queries-before]
		if usec > 4000: over4 += 1
		if usec > 8000: over8 += 1
		if usec > 16000: over16 += 1
		var rockets := 0
		var fx := 0
		active_bots = 0
		for r in s._pool:
			if r.flying: rockets += 1
		for p in s._fx:
			if p.left > 0: fx += 1
		for b in s.bots:
			if b.hp > 0: active_bots += 1
		_check(rockets == s.launched - s.landed, "rockets vanished or accumulated")
		peak_rockets = maxi(peak_rockets,rockets)
		peak_fx = maxi(peak_fx,fx)
		peak_bots = maxi(peak_bots,active_bots)
		if frame % 120 == 0:
			_check(s.find_children("*","",true,false).size() == tree_nodes, "controller grew extra nodes")
			_check(get_node_count_in_group("EnemyGroup") == ACTORS, "enemy count changed")
		await process_frame
	_check(get_node_count_in_group("EnemyGroup") == ACTORS, "unexpected final enemy count")
	_check(s.find_children("*","",true,false).size() == tree_nodes, "controller grew extra nodes")
	var damaged := 0
	for enemy in _enemies:
		if enemy.health < HP: damaged += 1
		_check(enemy.health > 0, "benchmark enemy died")
	costs.sort()
	print("SUMMON rank=",rank," frames=",FRAMES," enemies=",get_node_count_in_group("EnemyGroup"),
		" median_us=",costs[FRAMES/2]," p95_us=",costs[int(FRAMES*0.95)]," p99_us=",costs[int(FRAMES*0.99)],
		" max_us=",max_us," >4/8/16ms=",over4,"/",over8,"/",over16," worst ",max_kind)
	print("COUNTS rank=",rank," queries=",queries," candidates=",candidates," peak_queries=",peak_queries,
		" shots=",s.beams," launched=",s.launched," landed=",s.landed," boards=",entries," catches=",s.catches,
		" slams=",s.slams," targets_damaged=",damaged," bots_peak=",peak_bots," rocket_peak/pool=",peak_rockets,"/",s._pool.size(),
		" fx_peak/pool=",peak_fx,"/",s._fx.size()," child_nodes=",tree_nodes)
	if rank == 0:
		_check(queries == 0 and peak_bots == 0 and damaged == 0, "baseline must have no automatic attacks")
	else:
		_check(entries >= 2 and s.catches >= 2 and s.slams >= 8, "multiple Atlas deployments and slams required")
		_check(s.beams > 0 and s.launched >= 8 and s.landed > 0 and damaged > 0, "actual damage, beams and missiles required")
		_check(peak_bots == 3 and s.bots.size() == 3 and s._pool.size() <= 8 and s._fx.size() <= 28, "fixed pools exceeded")
