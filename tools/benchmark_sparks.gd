extends SceneTree
## Compare identical hit-spark submissions on two exported packs. Use this file's
## absolute path with --script, --headless --fixed-fps 60. No GPU time is measured.
const N := 180
const REPEATS := 8
var _costs: Array[float] = []
var _fx: Node2D

func _init() -> void: call_deferred("_run")

func _draw_sample() -> void:
	var start := Time.get_ticks_usec()
	for i in REPEATS: _fx._draw()
	_costs.append((Time.get_ticks_usec()-start)/float(REPEATS))

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 4: await process_frame
	await main._launch_run(&"",{"cards":["speed_up"]})
	var game: Node = main.game
	game.spawner.stop_run()
	game.weather.stop()
	_fx = game.combat_feedback
	_fx.reset()
	_fx._rng.seed = 2867
	_fx._burst(game.player.global_position,Vector2.RIGHT,Color.GOLD,_fx.MAX_SHARDS,182.0,true)
	_fx.draw.connect(_draw_sample)
	var ticks: Array[float] = []
	for frame in N+1:
		var start := Time.get_ticks_usec()
		for j in REPEATS:
			_fx._stamp = Time.get_ticks_msec()
			_fx._process(0.0)
		ticks.append((Time.get_ticks_usec()-start)/float(REPEATS))
		_fx.queue_redraw()
		await process_frame
	_fx.draw.disconnect(_draw_sample)
	print("samples=",_costs.size()," particles=",_fx.shards.size())
	var ok: bool = _costs.size()>=N and _fx.shards.size()==_fx.MAX_SHARDS
	if ok:
		_report("draw",_costs)
		_report("tick",ticks)
	game.end_game()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	for i in 4: await process_frame
	quit(0 if ok else 1)

func _report(label: String, values: Array[float]) -> void:
	values.sort()
	print("SPARK ",label," median_us=",values[N/2]," p95_us=",values[int(N*0.95)])
