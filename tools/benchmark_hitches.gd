extends SceneTree

# Run this same external script on both packs. Measures GDScript + draw
# submission only. No GPU, browser or display latency is included.
const SAMPLES := 120
const REPEAT := 6
var _times := {}
var _tick := 0
var _calls := 0

func _init() -> void:
	call_deferred("_run")

func _draw_cost(label: String, node: Node2D, action: Callable) -> void:
	_times[label] = []
	node.draw.connect(func():
		if _tick <= 0 or _tick > SAMPLES: return
		var start := Time.get_ticks_usec()
		for i in REPEAT: action.call()
		_times[label].append((Time.get_ticks_usec()-start)/float(REPEAT)))

func _run() -> void:
	seed(47)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 3: await process_frame
	await main._launch_run(&"minefield")
	var g: Node = main.game
	var w: Node = g.weather
	root.get_node("SettingsStore").weather_intensity = 1.0
	w.set_preview(2,0.35)
	var mines: Node2D = w.minefield
	mines._physics_process(0.01)
	g.process_mode = Node.PROCESS_MODE_DISABLED
	var dragon: Node2D = g.dragon_fists
	dragon.upgrade("dragon_amp")
	dragon.show()
	var center: Vector2 = mines.mines[4].at
	var scene := load("res://scenes/enemy_shell.tscn") as PackedScene
	var data := load("res://resource/Enemy_1.tres")
	for i in 180:
		var actor: Node2D = scene.instantiate()
		actor.set_enemy_data(data)
		actor.set_player_ref(g.player)
		actor.add_to_group("EnemyGroup")
		g.add_child(actor)
		actor.global_position = center + Vector2((i%15)*20-140,(i/15)*23-126) - mines.FOOT
		actor.health = 999999.0
	mines._snapshot()
	print("BENCH targets=",mines._targets.size()," rain=",w.rain_count," mines=",mines.mines.size())
	_draw_cost("rain",w._field,func(): w.draw_weather(w._field))
	_draw_cost("surface",w._surface_field,func(): w.draw_surface(w._surface_field))
	_draw_cost("mines",mines,mines._draw)
	_draw_cost("dragon_back",dragon._back,dragon._draw_behind)
	_draw_cost("dragon_front",dragon,dragon._draw)
	_times["contacts"] = []
	_times["layout"] = []
	for i in SAMPLES:
		w.elapsed = i/30.0
		dragon.song_left = 6.0 - (i+0.5)*6.0/SAMPLES
		dragon._beat = float(i%7)/7
		mines._clock = 1.5+i/60.0
		var start := Time.get_ticks_usec()
		mines._layout()
		_times["layout"].append(Time.get_ticks_usec()-start)
		for m in mines.mines: m.ready = 0.0
		start = Time.get_ticks_usec()
		mines._snapshot()
		mines._trigger_contacts()
		_times["contacts"].append(Time.get_ticks_usec()-start)
		_calls += mines.mines.filter(func(m): return m.fuse >= 0).size()
		for m in mines.mines: m.fuse = -1.0; m.ready = 0.0
		_tick = i+1
		for n in [w._field,w._surface_field,mines,dragon,dragon._back]: n.queue_redraw()
		await process_frame
	_tick = 0
	var ok: bool = mines._targets.size() == 180 and w.rain_count == 96 and _calls > 0
	print("BENCH contacts armed=",_calls)
	for key in _times:
		var times: Array = _times[key]
		times.sort()
		if times.size() != SAMPLES: ok = false
		if not times.is_empty():
			print("BENCH ",key," n=",times.size()," median_us=",snappedf(times[times.size()/2],0.01)," p95_us=",snappedf(times[int(times.size()*0.95)],0.01))
	main.queue_free()
	for i in 3: await process_frame
	quit(0 if ok else 1)
