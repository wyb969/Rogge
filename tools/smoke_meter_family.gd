extends SceneTree

const METER := preload("res://script/meter_paint.gd")
const LAYOUT := preload("res://script/boss_hud_layout.gd")
const HEALTH := preload("res://scenes/health_bar.tscn")
var failures: Array[String] = []
var count := 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, detail: String) -> void:
	count += 1
	if not ok: failures.append(detail)

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 4: await process_frame
	await main._launch_run(&"")
	var game: Node = main.game
	var player: Node = game.player
	var hp: ProgressBar = player.health_bar
	var xp: ProgressBar = game.level_manager.progress_bar
	paused = true
	_check(hp._player and hp._boss_gem.a == 0, "local pilot is marked")
	var normal := hp.position
	_check(normal.y + hp.size.y < -15, "clear the character silhouette")
	_check(player._health_position(32) == normal + Vector2.UP*32, "follow jump")
	player.atlas = game.summons
	_check(player._health_position(32) == player._health_position(0) and player._health_position(0).y > 0, "fixed rail below suit")
	player.atlas = null
	_check(player._health_position(0) == normal, "dismount restores anchor")
	hp.set_max_health(100,83)
	hp.set_health(24)
	_check(hp.value == 24 and hp.demage_bar.value == 83, "hold previous health during damage")
	hp.set_shield(30,100)
	_check(is_equal_approx(hp.shield_fill.size.x,hp.size.x*0.3), "shield uses full track")
	_check(is_equal_approx(hp.shield_fill.position.x+hp.shield_fill.size.x,hp.size.x), "shield anchored to right")
	hp._on_timer_timeout()
	_check(hp.demage_bar.value == 24, "damage catches up")
	_check(not hp.is_processing(), "partial shield has no animation loop")
	for w in [5.0, 28.0, 160.0]:
		_check(METER._width(w,0)==0,"empty")
		_check(METER._width(w,0.00001)==1,"last hit remains visible")
		_check(METER._width(w,1.25)==w,"overheal stays inside")
	# Exercise the same two-row layout used by the wind duo.
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var panels: Array[Control] = []
	for index in 2:
		var panel := Control.new()
		layer.add_child(panel)
		panel.add_child(HEALTH.instantiate())
		panel.add_child(Label.new())
		panels.append(panel)
	for viewport in [Vector2i(900,600), Vector2i(320,568), Vector2i(390,844), Vector2i(844,390), Vector2i(1280,720)]:
		root.size = viewport
		for i in 3: await process_frame
		var ui := LAYOUT.display_scale(xp)
		_check(xp.custom_minimum_size.is_equal_approx(Vector2(200,30)*ui),"XP footprint %s" % viewport)
		_check(xp.get_theme_font_size("font_size")==int(16*ui),"XP type %s" % viewport)
		var previous := Rect2()
		for i in 2:
			var panel := panels[i]
			var bar: ProgressBar = panel.get_child(0)
			var gem: Color = [Color("ffe082"), Color("ae92fa")][i]
			LAYOUT.fit(panel,bar,panel.get_child(1),null,i,gem)
			bar.init_health(100)
			bar.set_health(57)
			var frame := bar.get_global_rect().grow_individual(14*ui,2*ui,14*ui,2*ui)
			_check(root.get_visible_rect().encloses(frame),"endcaps fit %s" % viewport)
			_check(not frame.intersects(xp.get_global_rect()),"boss clear of XP %s" % viewport)
			_check(i==0 or not frame.intersects(previous),"no double boss overlap")
			_check(bar._boss_gem == gem and not bar._player,"role marker")
			_check(not panel.get_child(1).visible and not bar.show_percentage,"quiet boss HUD")
			previous=frame
	layer.queue_free()
	game.end_game()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	paused = false
	for i in 4: await process_frame
	for detail in failures: push_error(detail)
	if failures.is_empty(): print("METER FAMILY OK checks=",count)
	quit(0 if failures.is_empty() else 1)
