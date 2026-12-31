extends SceneTree
## --script res://tools/smoke_shuo_adaptive.gd -- --zh --practice-shuo-27
var errors: Array[String] = []
var checks := 0

func _init() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value: errors.append(message)

func _run() -> void:
	if "--zh" in OS.get_cmdline_user_args():
		root.get_node("SettingsStore").set_language("zh_CN")
	var stats = load("res://shuo/duel_stats.gd")
	var kits = load("res://shuo/practice_27.gd")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 6: await process_frame
	if main.game.diagnostic_mode!="balance_random": await main._launch_run(&"balance_random")
	var g: Node = main.game
	var t: Node = g.trials
	var p: Node = g.player
	var mobile := root.get_node("MobileInput")
	check(g.forge.training and g.current_level==27 and p.growth_level==27, "level and isolated training inventory")
	check(t.kind=="shuo" and paused and t._title.text.contains("27"), "random duel waits for input")
	check(p.max_player_health>=1175 and g.beast_powers.unlocked.size()==4,"level health and all powers")
	for key in 96:
		var kit: Dictionary = kits.roll(key)
		var count := 0
		for id in kit.ranks:
			check(g.equipment_panel.EQUIP_DEFS.has(id),"unknown item "+id)
			count += kit.ranks[id]
		check(count==30 and kit.rest.size()==5 and kit==kits.roll(key),"stable kit budget")
	var font: Font = load("res://script/ui_fonts.gd").ui().base_font
	var missing := ""
	for c in "朔的生命随装备提升连击时防御增强你的减伤攻击自动对战手动挑战换一套装备月桥决斗级战斗用时秒等红区锁定再绕背破防后有可以全力剩余次":
		if not font.has_char(c.unicode_at(0)) and not missing.contains(c): missing+=c
	check(missing.is_empty(),"missing glyphs "+missing)
	for size in [Vector2i(390,844),Vector2i(844,390),Vector2i(900,600)]:
		root.size=size
		t._fit()
		for i in 5: await process_frame
		var rect: Rect2 = t._panel.get_global_rect()
		var view: Rect2 = root.get_visible_rect()
		print("DUEL PANEL ",size," ",rect," viewport ",view)
		check(view.grow(2).encloses(rect),"practice panel fits "+str(size))
	var saved: Array = g.forge.cards.duplicate(true)
	t.start_button.pressed.emit()
	var b: Node=t.enemy
	check(t._pilot==null and not paused and b.duel.guard>0 and b.health_max_value>5800,"live player starts with guard")
	var max_hp: float=b.health_max_value
	var start_force: float=b.duel.force
	var sample = stats.new()
	sample.configure(g)
	check(is_equal_approx(max_hp,sample.health*g.run_difficulty.health_scale),"difficulty applied once")
	var chunk: float=sample.absorb(12000,false)
	sample.configure(g)
	var split := 0.0
	for i in 120: split+=sample.absorb(100,false)
	check(is_equal_approx(chunk,split) and chunk>0.0 and chunk<max_hp*0.3,"burst compression independent of packet count")
	var hot: float=sample.absorb(300,false)
	for i in 250: sample.tick()
	check(sample.absorb(300,false)>hot,"guard fades after disengagement")
	sample.configure(g)
	check(sample.absorb(12000,true)>chunk,"exposure rewards burst")
	var plain: float=stats.attack_scale(1175.0,0.0)
	var tank: float=stats.attack_scale(1535.0,0.45)
	check(tank>plain and tank*0.55/1535<plain/1175,"defense retains value")
	check(stats.strike(32,6,true,tank)<stats.strike(48,6,false,tank),"bolt remains lighter")
	p.beast_damage_scale=0.1
	p.player_health=100
	sample.configure(g)
	check(is_equal_approx(sample.force,start_force),"temporary barrier and current HP excluded")
	p.beast_damage_scale=1
	p.full_heal()
	var hit:={"damage":14000.0,"effect":"gun","can_crit":false}
	b.apply_hit(hit)
	check(hit.damage==14000.0 and b.boss_current_health>max_hp*0.7 and b.boss_current_health<max_hp,"shared damage preserved, no opening wipeout")
	var pressure:float=b.duel.pressure
	paused=true
	for i in 4:await physics_frame
	check(b.duel.pressure==pressure,"pause freezes guard")
	paused=false
	p.receive_attack(1000000,b)
	await preload("res://tools/smoke_trials.gd").wait_for_fall(t)
	check(paused and t.enemy==null and t.retry_button!=null,"real death")
	t.retry_button.pressed.emit()
	b=t.enemy
	check(g.forge.cards==saved and b.health_max_value==max_hp and b.boss_current_health==max_hp and b.duel.pressure==0.0 and b.phase==0,"retry keeps kit, resets enemy")
	check(p.player_health==p.max_player_health and g.beast_powers.cooldowns[3]==0,"retry restores player")
	t.fail("test")
	t._watch_button.pressed.emit()
	for i in 180: await physics_frame
	check(t.active_fight() and t._pilot!=null and t.elapsed>1.5 and t.enemy.boss_current_health<max_hp,"auto duel uses live simulation")
	t.fail("test")
	check(not mobile.controls_enabled and not mobile.has_move_input() and not mobile.dash_just_pressed and t._pilot==null,"no leftover commands")
	var prev:WeakRef=weakref(g)
	t._reroll_button.pressed.emit()
	for i in 8: await process_frame
	check(prev.get_ref()==null and main.game.forge.cards!=saved and main.game.trials.enemy==null and paused,"fresh reroll")
	await main._on_game_end_ui_main_menu_pressed()
	await main._launch_run(&"",{"cards":["gun_up"]})
	g=main.game
	check(g.current_level<27 and not g.forge.training and g.beast_powers.unlocked.is_empty() and g.trials._pilot==null,"training cannot leak into campaign")
	g.current_level=27
	g.player.apply_level_growth(27)
	for i in 9:g._on_upgrade_selected("gun_up")
	g.trials.begin("shuo")
	g.trials.start_attempt()
	var before: float=g.trials.enemy.health_max_value
	g.trials.fail("test")
	for i in 6:g._on_upgrade_selected("critical_glasses")
	g.trials.start_attempt()
	check(g.trials.enemy.health_max_value>before and g.trials._pilot==null,"campaign applies gear and critical scaling")
	main.queue_free()
	await process_frame
	root.get_node("AudioManager").stop_bgm()
	for audio in root.find_children("*","AudioStreamPlayer",true,false): audio.stop()
	var end := Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<end: await process_frame
	for error in errors: push_error(error)
	print("SHUO ADAPTIVE ", checks, " checks, failures=",errors.size())
	quit(0 if errors.is_empty() else 1)
