extends SceneTree
## Use the same absolute --script path against each --main-pack, --fixed-fps 60.
## Includes real hit callbacks and CPU draw submission, not GPU or browser time.
const ACTORS := 180
const SAMPLES := 120
const REPEATS := 5
const HP := 1000000.0
var _grid: Node
var _draws: Array[float] = []

func _init() -> void: call_deferred("_run")

func _sample_draw() -> void:
	var start := Time.get_ticks_usec()
	for i in REPEATS: _grid.draw_zaps(_grid._overlay)
	_draws.append((Time.get_ticks_usec()-start)/float(REPEATS))

func _report(label: String, values: Array[float]) -> void:
	values.sort()
	print("ZAP ",label," samples=",values.size()," median_us=",values[values.size()/2]," p95_us=",values[int(values.size()*0.95)]," max_us=",values[-1])

func _run() -> void:
	seed(761)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 3: await process_frame
	await main._launch_run(&"electric_grid")
	var g: Node = main.game
	g.spawner.timer.stop()
	g.spawner.get_node("Elite").stop()
	g.spawner.set_process(false)
	g.player.set_physics_process(false)
	g.weather.set_process(false)
	g.variety.set_process(false)
	g.meteors.set_process(false)
	_grid = g.weather.electric_grid
	_grid.set_physics_process(false)
	_grid._physics_process(0.016)
	g.clear_enemies()
	await process_frame
	var center: Vector2 = g.player.global_position
	_grid.zones.assign([_grid.make_zone(Rect2(center-Vector2(32,32),Vector2(64,64)),false)])
	var actors: Array[Node2D] = []
	var scene: PackedScene = load("res://scenes/enemy_shell.tscn")
	var data := load("res://resource/Enemy_1.tres")
	for i in ACTORS:
		var actor: Node2D = scene.instantiate()
		actor.set_enemy_data(data)
		actor.set_player_ref(g.player)
		actor.add_to_group("EnemyGroup")
		g.add_child(actor)
		actor.process_mode = Node.PROCESS_MODE_DISABLED
		actor.health = HP
		actor.global_position = center+Vector2(i%15-7,floori(i/15.0)-5.5)*15-_grid.FOOT
		actors.append(actor)
	# Each half-second pulse still stuns and damages all 180. Sample the
	# initial admission separately from the repeated refresh of active zaps.
	var ok := true
	var scans: Array[float] = []
	for i in 41:
		_grid._clock = 0.75+i*0.5
		_grid._cycle = i
		_grid._hit_ids.clear()
		_grid._links.clear()
		if "_link_until" in _grid: _grid._link_until.clear()
		var start := Time.get_ticks_usec()
		_grid._scan_enemies()
		var elapsed := Time.get_ticks_usec()-start
		if i==0: print("ZAP first_batch_us=",elapsed)
		else: scans.append(elapsed)
		if _grid.last_batch!=ACTORS: ok = false
	for actor in actors:
		if actor.electric_stun_left!=1 or actor.health!=HP-41*_grid.enemy_damage(): ok = false
	g.process_mode = Node.PROCESS_MODE_DISABLED
	_grid._overlay.draw.connect(_sample_draw)
	for i in SAMPLES:
		_grid._clock += 1.0/60
		_grid._overlay.queue_redraw()
		await process_frame
	_grid._overlay.draw.disconnect(_sample_draw)
	print("ZAP actors=",actors.size()," visuals=",_grid._zaps.size()," links=",_grid._links.size())
	ok = ok and _draws.size()>=SAMPLES and _grid._zaps.size()==64 and _grid._links.size()==128
	_report("refresh",scans)
	if not _draws.is_empty(): _report("submit",_draws)
	_grid.stop()
	for actor in actors:
		if actor.electric_stun_left!=0 or not actor.sprite_2d.visible: ok = false
	g.end_game()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	for i in 4: await process_frame
	if ok: print("ZAP BENCH OK")
	else: push_error("The expected actors, contacts, drawings or cleanup did not match")
	quit(0 if ok else 1)
