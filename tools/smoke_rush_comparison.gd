extends SceneTree
## Exercise real charge paths and export only commands issued by the new painter.
class Trace:
	var ops := []
	func path(kind: int, pts: PackedVector2Array, tint: Color, width: float) -> void:
		var data := [kind,tint.to_html(),snappedf(width,0.01)]
		for pt in pts:
			data.append(snappedf(pt.x,0.01))
			data.append(snappedf(pt.y,0.01))
		ops.append(data)
	func draw_colored_polygon(p: PackedVector2Array,tint: Color) -> void:
		path(0,p,tint,0)
	func draw_polyline(p: PackedVector2Array,tint: Color,w: float) -> void:
		path(1,p,tint,w)
	func draw_multiline(p: PackedVector2Array,tint: Color,w: float) -> void:
		path(2,p,tint,w)
	func draw_line(a: Vector2,b: Vector2,tint: Color,w: float) -> void:
		path(2,PackedVector2Array([a,b]),tint,w)
	func draw_circle(at: Vector2,r: float,tint: Color) -> void:
		path(3,PackedVector2Array([at]),tint,r)

	func draw_arc(at: Vector2,r: float,start: float,end: float,_n: int,tint: Color,w: float) -> void:
		path(4,PackedVector2Array([at,Vector2(r,end-start)]),tint,w)

const DANGER_ART := preload("res://script/danger_art.gd")
var failures: Array[String] = []
var count := 0
var routes := []
var main: Node

func _init() -> void: call_deferred("_run")

func check(ok: bool, label: String) -> void:
	count += 1
	if not ok and failures.size() < 6: failures.append(label)

func shot(v: Node, a: Vector2, b: Vector2, base: PackedVector2Array) -> Array:
	var pen := Trace.new()
	var n: int = v.draw_warning(pen,a,b)
	var kinds: Array = [[2,2,2],[2,2,2,1,1,2,2,3,3],[2,2,2,2,2,2,2],[0,1,1,0,2]][v.preview_style-1]
	check(n == pen.ops.size() and n == kinds.size(),"inner effect draw count")
	check(pen.ops.map(func(op): return op[0]) == kinds,"no fill, outline or late perimeter flash")
	check(base == v._polygon,"unchanged collision hull")
	for op in pen.ops:
		check(op[0] != 0 or v.preview_style == 4,"only the arrow may have a solid fill")
		check(op[0] != 1 or op.size() in [53,19],"only the reticle and arrow have outlines")
	return pen.ops

func _case(index: int) -> void:
	var g: Node = main.game
	var boss: Node = g.spawner._active_bosses[0]
	boss.set_physics_process(false)
	boss.rush_timer.stop()
	g.player.set_physics_process(false)
	var v: Node = boss.rush_feedback
	var hero: Node = g.player
	check(v.preview_style == index+1,"selected style")
	var pos := [Vector2(111,154),Vector2(111,108),Vector2(462,160),Vector2(333,150)]
	var target := [Vector2(451,154),Vector2(451,200),Vector2(335,209),Vector2(333,150)]
	boss.global_position = pos[index]
	var delta := Vector2(0,-46) if index < 2 else Vector2.ZERO
	hero.global_position = target[index] + delta
	boss.start_charge_attack()
	var frames := []
	var locked_at := -1
	var anchor := Vector2.ZERO
	var aim := Vector2.ZERO
	for i in 54:
		if i > 0:
			if locked_at < 0:
				hero.global_position = target[index] + delta * (1.0-smoothstep(0.0,31.0,i))
			else:
				hero.global_position = target[index] - Vector2(0,112)*smoothstep(0.0,21.0,i-locked_at)
			boss._physics_process(1.0/60.0)
		if boss.charge_state != boss.ChargeState.WARN: break
		if boss.warning_locked:
			if locked_at < 0:
				locked_at = i
				anchor = boss.target_position
				aim = hero.global_position
			check(boss.target_position == anchor,"direction stays locked")
		var frame := []
		var shape: PackedVector2Array = v._polygon.duplicate()
		for j in 4:
			v.preview_style = j+1
			frame.append(shot(v,boss.global_position+v.center_offset,boss.target_position+v.center_offset,shape))
		frames.append(frame)
		v.preview_style = index+1
	check(locked_at==32 and frames.size()==52,"charge timing")
	check(boss.charge_state == boss.ChargeState.CHARGE and v._polygon.is_empty(),"no warning after release")
	check(not boss.line.visible,"standard warning hidden")
	check(v.sweep_hits(pos[index],anchor,aim),"hit on path")
	if index < 2:
		check(not v.sweep_hits(pos[index],anchor,aim-Vector2(0,112)),"dodge clear of sweep")
		routes.append({"frames":frames,"lock":locked_at,"start":[pos[index].x,pos[index].y],
			"end":[anchor.x,anchor.y],"player":[aim.x,aim.y],"speed":boss.charge_speed})
	var charges: int = boss.charges_started
	for i in 95:
		if not boss.is_charging: break
		boss._physics_process(1.0/60.0)
	check(boss.charges_started == charges and not boss.is_charging,"charge terminates")
	boss.charge_state = boss.ChargeState.WAIT
	boss.start_charge_attack()
	boss.stop_charge()
	v.clear_warning()
	check(v._polygon.is_empty() and v._outline.is_empty(),"no warning after cancel")

func _shared_cues() -> void:
	for half in [5.0, 13.5, 23.0, 41.0, 72.5]:
		for length in [7.0, 110.0, 500.0]:
			var end := Vector2(length, 0)
			for t in [0.0, 0.4, 0.96, 1.0]:
				var pen := Trace.new()
				var draws := DANGER_ART.lane(pen, Vector2.ZERO, end, half, t, t >= 0.4, half < 25)
				check(draws == pen.ops.size() and draws in [5, 7],"bounded narrow and wide lanes")
				var inside := true
				for op in pen.ops:
					check(op[0] == 2,"directional cues use only open strokes, including on release")
					for j in range(3, op.size(), 2):
						inside = inside and op[j] >= 0 and op[j] <= length and absf(op[j+1]) <= half
				check(inside,"scaled tips and teeth inside attack")
				var slow := Trace.new()
				DANGER_ART.lane(slow, Vector2.ZERO, end, half, t, t >= 0.4, half < 25, 0.2)
				check(slow.ops[0] == pen.ops[0],"slows preserve maximum reach")
	for t in [0.0, 0.7, 1.0]:
		var pen := Trace.new()
		check(DANGER_ART.sector(pen, Vector2.ZERO, 95.0, -0.41, 1.16, t) == 4,"open arc draw count")
		check(pen.ops.map(func(op): return op[0]) == [4,4,4,2],"no sector fill or radial sides")
		for i in 3: check(pen.ops[i][-1] < TAU,"open slash")
	var empty := Trace.new()
	check(DANGER_ART.lane(empty,Vector2.ZERO,Vector2.ZERO,18,1) == 0,"degenerate lane draws nothing")

func _run() -> void:
	_shared_cues()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 4: await process_frame
	var modes := [&"rush_a",&"rush_b",&"rush_c",&"rush_d"]
	for index in 4:
		await main._launch_run(modes[index])
		_case(index)
		await main._on_game_end_ui_main_menu_pressed()
	await main._launch_run(&"")
	var g: Node = main.game
	g.spawner.spawn_boss()
	var live: Node = g.spawner._active_bosses[0]
	check(live.rush_feedback.preview_style == 3,"normal run defaults to C after practice")
	live.start_charge_attack()
	check(not live.line.visible and live.charge_state == live.ChargeState.WARN,"no legacy center line")
	var v: Node = live.rush_feedback
	var a: Vector2 = live.global_position + v.center_offset
	var b: Vector2 = live.target_position + v.center_offset
	var regular := shot(v, a, b, v._polygon.duplicate())
	v.preview_style = 3
	check(regular == shot(v, a, b, v._polygon.duplicate()),"normal warning matches C")
	for error in failures: push_error(error)
	if failures.is_empty():
		var path := OS.get_environment("ROGGE_RUSH_PREVIEW")
		if not path.is_empty():
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_string(JSON.stringify(routes))
			file.close()
		print("RUSH COMPARISON OK ",count," checks")
	main.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))
