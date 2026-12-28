extends SceneTree
## Load the live game and exercise the fight without drafting or granting rewards.
class Host extends Node:
	var game: Node
	var demon_loadout := {"stolen":[]}
	var live := true
	func active_fight() -> bool:
		return live

var failures: Array[String] = []
var checks := 0
var host := Host.new()
var main: Node
var game: Node
var p: Node
var scene: PackedScene

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok: failures.append(description)

func spawn(cards: Array) -> Node:
	host.demon_loadout.stolen = cards
	var boss: Node = scene.instantiate()
	boss.configure_trial("demon",host)
	boss.set_player(p)
	boss.add_to_group("EnemyGroup")
	game.add_child(boss)
	boss.set_physics_process(false)
	return boss

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	root.add_child(host)
	for i in 4: await process_frame
	await main._launch_run(&"",{"cards":["speed_up"]})
	game = main.game
	host.game = game
	p = game.player
	game.spawner.timer.stop()
	game.spawner.get_node("Elite").stop()
	p.set_physics_process(false)
	p.reset_dash()
	scene = load("res://inner_demon/boss.tscn")
	_cards()
	await _fight()
	_counter_only()
	main.queue_free()
	host.queue_free()
	await process_frame
	root.get_node("AudioManager").stop_bgm()
	for failure in failures: push_error(failure)
	print("INNER DEMON BOSS ", checks, " checks, failures=",failures.size())
	quit(0 if failures.is_empty() else 1)

func _cards() -> void:
	var move_script = load("res://inner_demon/mirror_move.gd")
	var origin := Vector2(162,-193)
	for dash in [false,true]:
		var move = move_script.new(dash)
		var target: Vector2 = origin + Vector2.RIGHT * move.preferred_distance()
		move.lock(origin,target)
		check(move.windup>=0.5 and move.contains(target),"readable warning contains target")
		check(not move.contains(origin+Vector2.LEFT*4) and not move.contains(target+Vector2.DOWN*105),"escape the warning")
		if dash:
			move.lock(origin,target,182.0)
			check(move.end==origin+Vector2.RIGHT*182 and not move.contains(move.end+Vector2.RIGHT),"dash range matches equipment")
	var b: Node = spawn([{"id":"speed_up","level":9},{"id":"regen_up","level":5},{"id":"pickup_up","level":1},{"id":"lifesteal_up","level":3},{"id":"critical_glasses","level":3}])
	var caster: Node = b.arsenal.player
	check(caster.SPEED>caster.initial_speed and caster.dash_base_cooldown()<caster.DASH_COOLDOWN,"speed awakening")
	check(caster.growth_move_multiplier>1 and caster.growth_heal_multiplier>1,"stolen growth set")
	b.boss_current_health *= 0.5
	var hp: float = b.boss_current_health
	b.arsenal._physics_process(caster.regen_interval()+0.01)
	check(is_equal_approx(b.boss_current_health-hp,caster.effective_heal_amount(caster.regen_amount())),"regen heals the real boss")
	hp = b.boss_current_health
	p.full_heal()
	p.hurt_lock = 0.0
	var before: float = p.player_health
	p.global_position = b.global_position + Vector2.RIGHT*40
	b._lock()
	b._release()
	check(before-p.player_health > roundf(b._base_damage), "stolen glasses apply to a real melee hit")
	check(b.boss_current_health>hp,"lifesteal heals the real boss")
	p.full_heal()
	b.close_arena()
	b.queue_free()

func _fight() -> void:
	var cards := [{"id":"gun_up","level":3},{"id":"ghost_dash","level":4},{"id":"bomb","level":2},{"id":"shield_up","level":6}]
	for index in 4:
		p.set_hero(index)
		var b: Node = spawn(cards)
		check(b.mirror.sprite_frames==p.animated_sprite_2d.sprite_frames and b.mirror.scale.is_equal_approx(p._visual_base_scale),"hero %d silhouette"%index)
		check(b.cards==cards and b.arsenal.gun_weapon.level==3 and b.arsenal.ghost_dash.level==4,"stolen weapons retain rank")
		check(b.arsenal.bomb_controller.level==2 and b.arsenal.player.shield_level==6,"passive and active equipment")
		check(b.arsenal.target.is_in_group("mirror_target") and not b.arsenal.target.is_in_group("EnemyGroup"),"independent target")
		check(not game.weather._caption.visible and b.health_bar.is_visible_in_tree(),"visible health HUD")
		var hp: float = b.health_max_value
		b.apply_difficulty_health(1.5)
		b.apply_difficulty_health(0.5)
		check(b.health_max_value==hp*1.5 and b.health_bar.max_value==b.health_max_value,"single difficulty multiplier")
		p.global_position = Vector2(40,40)
		b.global_position = Vector2(255,40)
		b._physics_process(1.0/60)
		check(b.mirror.animation==&"walk_left","foot displacement plays hero walk")
		b._lock()
		var initial: Vector2 = b.move.origin
		p.global_position += Vector2.DOWN*180
		var life: float = p.player_health
		for i in 38: b._physics_process(1.0/60)
		check(b.move.origin==initial and b.attacks==1 and life==p.player_health,"side step after lock")
		for i in 120:
			b._physics_process(1.0/60)
			if b.state==b.State.LOCK: break
		check(b.move.shape==b.MOVE.Shape.DASH and b.state==b.State.LOCK,"rotates into stolen dash")
		p.hurt_lock = 0.0
		for i in 55: b._physics_process(1.0/60)
		check(p.player_health<life and b.global_position.is_equal_approx(b.move.end),"dash lands on promised endpoint")
		check(b._trails.size()<=b.TRAIL_COUNT,"trail cap")
		p.full_heal()
		b._lock()
		b.apply_electric_stun(1.0)
		for i in 65: b._physics_process(1.0/60)
		check(b.attacks==2 and b.state!=b.State.LOCK,"control cancels pending attack")
		b.boss_current_health = b.health_max_value*0.5
		b._physics_process(1.0/60)
		check(b.phase==2,"half health speeds up recovery")
		for size in [Vector2i(390,844),Vector2i(844,390)]:
			root.size = size
			await process_frame
			b._fit()
			check(root.get_visible_rect().encloses(b.health_bar.get_global_rect()),"portrait and landscape HP")
		b.close_arena()
		check(p.mirror_status==null and get_nodes_in_group("mirror_target").is_empty(),"retire mirror statuses")
		check(not b.vulnerable() and not b._overlay.visible and not b.is_in_group("EnemyGroup"),"no remaining target or HUD")
		b.queue_free()
		await process_frame

func _counter_only() -> void:
	var b: Node = spawn([])
	var defeats := []
	b.boss_defeated.connect(func(): defeats.append(true))
	var hp: float = b.boss_current_health
	var life: float = p.player_health
	p.global_position = b.global_position+Vector2.RIGHT*40
	b._lock()
	p._start_dash(Vector2.RIGHT)
	b._release()
	check(p.player_health==life and b.counters==1 and is_equal_approx(b.boss_current_health,hp*0.9),"dodge counter")
	b._counter()
	check(b.counters==1,"one counter per dash")
	p.reset_dash()
	p._start_dash(Vector2.RIGHT)
	b._counter()
	check(b.counters==1,"a second dash cannot counter the same attack")
	p.reset_dash()
	for frame in 40: b._physics_process(1.0/60)
	b._lock()
	p._start_dash(Vector2.UP)
	p.global_position += Vector2.UP*100
	b._release()
	check(p.player_health==life and b.counters==2,"dash out of a locked zone during grace")
	for i in 8:
		p.reset_dash()
		for frame in 40: b._physics_process(1.0/60)
		p.global_position = b.global_position+Vector2.LEFT*50
		p._start_dash(Vector2.RIGHT)
		p.global_position += Vector2.RIGHT*100
		b._physics_process(1.0/60)
	check(b.is_dying and b.counters==10 and not b.is_in_group("EnemyGroup"),"support-only pass-through win")
	for i in 90: b._physics_process(1.0/60)
	check(defeats.size()==1 and not b._active,"single defeat and cleanup")
	b.close_arena()
	b.queue_free()
