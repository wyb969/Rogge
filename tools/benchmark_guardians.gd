extends SceneTree
# Godot 4.7, --fixed-fps 60 --script res://tools/benchmark_guardians.gd -- orbit whips 730
# Modes: stand, orbit, react, dodge, kite, flee, weave. Kits: whips or mixed.
# A standalone kit lets this same file test a pre-change pack via --main-pack.
# Isolate the actual stage guard(s) from weather, terrain, card picks, and
# real-time hitstop. Run normal forge stats, inputs, collision and damage.
const KIT := {"pickup_up":1,"light_thorn":3,"thorn_whip":3,"lightning_whip":3,"gun_up":3,"drone_up":2,"speed_up":1,"critical_glasses":3}
const MIX := {"pickup_up":1,"light_thorn":3,"draw_slash":3,"bomb":3,"gun_up":3,"drone_up":2,"speed_up":1,"critical_glasses":3}
# GUARDIAN_STRICT=1 treats a phase-II control leak as a failed run.
# Off by default so an unmodified old pack can serve as a control group.
var strict := OS.get_environment("GUARDIAN_STRICT") == "1"
var main: Node
var stick: Node
var hits := 0
var injury := 0.0
var motion := "orbit"
var build := "whips"
var trial_seed := 730
var failed := false
var dashes := 0
var trace := OS.get_environment('GUARDIAN_TRACE') != ''

func _init() -> void: call_deferred("_run")
func _hurt(amount: float) -> void:
	hits += 1
	injury += amount

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: motion = args[0]
	if args.size() > 1: build = args[1]
	if args.size() > 2: trial_seed = int(args[2])
	if not motion in ["stand","orbit","react","dodge","kite","flee","weave"] or not build in ["whips","mixed"]:
		push_error("Unknown movement or kit")
		quit(2)
		return
	stick = root.get_node("MobileInput")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for n in 5: await process_frame
	print("SIM version=", ProjectSettings.get_setting('application/config/version')," motion=",motion," kit=",build, " seed=",trial_seed)
	for stage in range(3,7):
		await _fight(stage)
		await main._on_game_end_ui_main_menu_pressed()
		for n in 4: await process_frame
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	for n in 12:
		OS.delay_msec(10)
		await process_frame
	quit(1 if failed else 0)

func _loadout(g: Node,stage: int) -> void:
	g.forge.training = true
	g.current_level = 15
	g.player.apply_level_growth(15)
	g.spawner.handle_level_up(15)
	g.level_manager.level = 15
	var kit := MIX if build == "mixed" else KIT
	for id in kit:
		for n in kit[id]: g._on_upgrade_selected(id,0)
	for n in stage - 3: g.beast_powers.unlock(n)
	g.player.full_heal()
	g.spawner.debug_start_beast(stage)
	g.weather.stop()
	g.level_manager.signal_level_up.disconnect(g.on_level_up)
	g.combat_feedback.impact_feedback.reset()
	assert(g.forge.enabled and g.equipment_panel.get_level("gun_up")==3)
	assert((build=="mixed") == (not g.equipment_panel.five_whips_active))

# Optional comparison pilot: respond to visible warnings, ordinary mobile input.
func _step_away(hero: Node, members: Array, move: Vector2) -> void:
	for boss in members:
		if not is_instance_valid(boss) or boss.is_dying or boss.state != boss.State.WARN: continue
		if boss.state_left > 0.36: continue
		var distance: float = hero.effective_move_speed() * boss.state_left
		if not boss.attack_contains(hero.global_position + move * distance): continue
		var roll: bool = hero.can_dash and not hero.is_dash_invulnerable() and boss.state_left <= 0.26
		if roll: distance = hero.DASH_SPEED * hero.DASH_DURATION
		for n in 16:
			var dir := move.rotated((1 if n%2==0 else -1) * floori((n+1)*0.5) * TAU / 16.0)
			var to: Vector2 = hero.global_position + dir * distance
			if boss.attack_contains(to) or boss.attack_contains(to - dir*10): continue
			stick.set_move_vector(dir)
			if roll:
				stick.request_dash()
				dashes += 1
			return
		if roll:
			stick.request_dash()
			dashes += 1
			return

# Replan at 12 Hz using only current telegraphs and live projectiles. No
# future combo/target lookup. Project stick input including turn/brake time.
const LOOKAHEAD := 0.85
func _forecast(hero: Node, heading: Vector2, seconds: float) -> Vector2:
	var want: Vector2 = heading * hero.effective_move_speed()
	var braking: float = hero.friction if heading.is_zero_approx() else hero.acceleration
	var turn := minf(seconds, hero.velocity.distance_to(want) / braking)
	var end: Vector2 = hero.velocity.move_toward(want, braking * turn)
	return hero.global_position + (hero.velocity + end) * (turn * 0.5) + want * (seconds - turn)

# Signed clearance. Keep walking out through the nearest side of a ring,
# but also check the next part of the path to avoid walking back into it.
func _gap(point: Vector2, zone: Dictionary) -> float:
	if zone.kind == "lane":
		return point.distance_to(Geometry2D.get_closest_point_to_segment(point,zone.a,zone.b)) - zone.width
	var radius: float = point.distance_to(zone.center)
	if zone.kind == "ring": return maxf(zone.inner - radius, radius - zone.radius)
	return radius - zone.radius

func _dodge(hero: Node, nearest: Node, members: Array, orbit: Vector2) -> void:
	var threats := []
	var blades := []
	for b in members:
		if not is_instance_valid(b) or b.is_dying: continue
		var wind: bool = b.element == 2 and "_blades" in b
		if wind:
			for blade in b._blades:
				if is_instance_valid(blade) and blade.live: blades.append(blade)
		if b.state != b.State.WARN and b.state != b.State.ACTIVE: continue
		if wind and not b.dive and b.state == b.State.ACTIVE: continue
		var delay: float = b.state_left if b.state == b.State.WARN else 0.0
		if delay > LOOKAHEAD: continue
		# A rush is dangerous at the passing body, not its entire old wake.
		if b.dive:
			var on_path := Geometry2D.get_closest_point_to_segment(hero.global_position,b.global_position,b.dive_end)
			delay += b.global_position.distance_to(on_path) / b.dive_speed()
		var span: float = 0.12 if b.dive else (minf(0.30,b.state_left) if b.state == b.State.ACTIVE else 0.30)
		threats.append([b.shapes,delay,span])
	if threats.is_empty() and blades.is_empty():
		stick.set_move_vector(orbit)
		return
	var best := -INF
	var steer := orbit
	var safest := -INF
	for i in 17:
		var heading := orbit.rotated(i*TAU/16.0) if i<16 else Vector2.ZERO
		var margin := 12.0
		var urgent := 12.0
		for hazard in threats:
			for j in 3:
				var time: float = hazard[1]+hazard[2]*(j*0.5)
				if time < hero.dash_grace_left: continue
				var point := _forecast(hero,heading,time)
				for zone in hazard[0]:
					var room := _gap(point,zone)
					margin = minf(margin,room)
					if time < 0.27: urgent = minf(urgent,room)
		for blade in blades:
			var previous: Vector2 = blade.global_position - hero.global_position
			for j in range(1,8):
				var time := minf(j*0.1,blade.life)
				var delta: Vector2 = blade.global_position + blade.velocity*time - _forecast(hero,heading,time)
				var room := Geometry2D.get_closest_point_to_segment(Vector2.ZERO,previous,delta).length()-18.0
				if time >= hero.dash_grace_left:
					margin = minf(margin,room)
					if time <= 0.3: urgent = minf(urgent,room)
				previous = delta
				if time >= blade.life: break
		safest = maxf(safest,urgent)
		var distance: float = _forecast(hero,heading,0.52).distance_to(nearest.global_position)
		var score := margin + minf(0,urgent-4.0)*3.0 - absf(distance-119.0)*0.025 + heading.dot(orbit)
		if score > best:
			best = score
			steer = heading
	if safest < 3.0 and hero.can_dash and not hero.is_dash_invulnerable():
		stick.set_move_vector(orbit if steer.is_zero_approx() else steer)
		stick.request_dash()
		dashes += 1
	else:
		stick.set_move_vector(steer)

# Sample actor state once per physics tick. Each body, including the second
# falcon, has its own phase clock. Overlapping effects count once. Ignore
# decorative shock sprites and airborne offsets after an impulse ends.
func _phase_sample(b: Node, dt: float, phase_stats: Array) -> bool:
	var row: Dictionary = phase_stats[b.phase-1]
	row.frames += 1
	row.seconds += dt
	var controlled: bool = (
		b.electric_stun_left > 0 or b.whip_root_left > 0 or b.blade_ice != null
		or b.summon_grip != null or b.ghost_bound or is_instance_valid(b.blood_vortex_source)
		or b.terrain_impulse.left > 0
	)
	if controlled:
		row.cc_frames += 1
		row.cc_sec += dt
	return controlled

func _phase_report(rows: Array) -> void:
	for body in rows:
		for row in body.phases:
			row.cc_pct = snappedf(100.0*row.cc_sec/maxf(row.seconds,0.000001),0.01)
			row.seconds = snappedf(row.seconds,0.001)
			row.cc_sec = snappedf(row.cc_sec,0.001)
		if strict and body.phases[1].cc_frames > 0:
			push_error("Phase II control detected on %s" % body.id)
			failed = true

func _drive(hero: Node, nearest: Node, frame: int, members: Array) -> void:
	stick.controls_enabled = true
	if motion == "dodge" and (frame%5 != 0 or hero.dashing): return
	var move := Vector2.ZERO
	if motion != "stand":
		var offset: Vector2 = nearest.global_position - hero.global_position
		var dir := offset.normalized()
		var side := 1.0 if motion in ["orbit","react","dodge"] or frame%330 < 165 else -1.0
		if motion == "dodge" and dir.is_zero_approx(): dir = Vector2.RIGHT
		move = (side * dir.orthogonal() + dir * clampf((offset.length()-119.0)/26.0,-1.8,2.2)).normalized()
		if motion == "weave" and frame%150 < 27: move = Vector2.ZERO
		if motion == "kite": move = -dir if offset.length() < 330.0 else dir.orthogonal()
		if motion == "flee": move = Vector2.RIGHT
	stick.set_move_vector(move)
	if motion == "react": _step_away(hero,members,move)
	if motion == "dodge": _dodge(hero,nearest,members,move)

func _fight(stage: int) -> void:
	var key := trial_seed + stage
	seed(key)
	await main._launch_run(&"guardian_bench", {"cards":[]})
	var g: Node = main.game
	var p: Node = g.player
	seed(key)
	p._critical_rng.seed = key
	_loadout(g,stage)
	injury = 0.0
	hits = 0
	dashes = 0
	p.health_damaged.connect(_hurt)
	var members: Array = g.spawner._active_bosses.duplicate()
	assert(members.size()==(2 if stage==5 else 1))
	var previous := [-1,-1]
	var left := 0.0
	var max_hp := 0.0
	var bodies := []
	for boss in members:
		max_hp += boss.health_max_value
		var phases := []
		for index in 2:
			phases.append({"phase":index+1,"frames":0,"seconds":0.0,"cc_frames":0,"cc_sec":0.0})
		bodies.append({"id":boss.boss_art_id(),"phases":phases})
	var warnings := 0
	var attacks := 0
	var disarmed := 0
	var stopped := 0
	var immunity := 0
	var vulnerable := 0
	var vulnerable_cc := 0
	var control_recover := 0
	var any_recover := 0
	var max_cc := 0.0
	var cc := [0.0,0.0]
	var shocked := 0
	var rooted := 0
	var alive := 0
	var phase_two := [-1.0,-1.0]
	var phase_two_attacks := 0
	var elapsed := 0.0
	var distance := 0.0
	var patterns := []
	var win := false
	var total_frames := 0
	for frame in (1080 if motion == 'flee' else 5401):
		var nearest: Node
		var spacing := INF
		left = 0.0
		for n in members.size():
			var b: Node = members[n] if is_instance_valid(members[n]) else null
			if b == null or b.is_dying or b.boss_current_health<=0.0: continue
			alive += 1
			left += b.boss_current_health
			var separation: float = b.global_position.distance_to(p.global_position)
			if spacing > separation:
				nearest = b
				spacing = separation
			if b.state == b.State.RECOVER: any_recover += 1
			if b.electric_stun_left>0: shocked += 1
			if b.whip_root_left>0: rooted += 1
			var controlled := _phase_sample(b,g.get_physics_process_delta_time(),bodies[n].phases)
			if controlled:
				stopped += 1
				cc[n] += g.get_physics_process_delta_time()
				max_cc = maxf(max_cc,cc[n])
				if b.state == b.State.RECOVER: control_recover += 1
			else:
				cc[n] = 0.0
			if b.is_control_immune(): immunity += 1
			if b.has_method("_counter_open") and b._counter_open():
				vulnerable += 1
				if controlled: vulnerable_cc += 1
			if b.phase == 2 and phase_two[n] < 0: phase_two[n] = snappedf(elapsed,0.01)
			if b.state != previous[n]:
				if trace: print('TRACE stage=',stage,' role=',n,' sec=',snappedf(elapsed,0.01),' state=',b.state,' hp=',roundi(b.boss_current_health),' cc=',snappedf(maxf(b.electric_stun_left,b.whip_root_left),0.01),' immune=',b.is_control_immune(),' open=',b.has_method('_counter_open') and b._counter_open(),' move=',b._move_name)
				if b.state == b.State.WARN: warnings += 1
				if b.state == b.State.ACTIVE:
					attacks += 1
					if b.phase == 2: phase_two_attacks += 1
					if not patterns.has(b._move_name): patterns.append(b._move_name)
				if previous[n] == b.State.WARN and b.state == b.State.RECOVER: disarmed += 1
				previous[n] = b.state
		if nearest == null:
			win = true
			break
		if p.player_health <= 0: break
		if paused:
			print("INVALID paused=",paused," scale=",Engine.time_scale," frame=",frame)
			failed = true
			break
		_drive(p,nearest,frame,members)
		distance += spacing
		total_frames = frame+1
		await physics_frame
		elapsed += g.get_physics_process_delta_time()
	stick.clear_move()
	stick.clear_dash()
	stick.controls_enabled = false
	_phase_report(bodies)
	print("GUARD ",JSON.stringify({
		"bodies":bodies,
		"stage":stage,
		"win":win,
		"sec":snappedf(elapsed,0.01),
		"hp":roundi(p.max_player_health),
		"max":roundi(max_hp),
		"left":roundi(left),
		"hits":hits,
		"dashes":dashes,
		"injury":roundi(injury),
		"warnings":warnings,
		"active":attacks,
		"p2":phase_two.slice(0,members.size()),
		"active2":phase_two_attacks,
		"avg_dist":roundi(distance/maxi(total_frames,1)),
		"cancel":disarmed,
		"max_cc":snappedf(max_cc,0.01),
		"root_pct":roundi(100.0*rooted/maxi(alive,1)),
		"shock_pct":roundi(100.0*shocked/maxi(alive,1)),
		"recover_pct":roundi(100.0*any_recover/maxi(alive,1)),
		"cc_recover_pct":roundi(100.0*control_recover/maxi(alive,1)),
		"status_pct":roundi(100.0*stopped/maxi(alive,1)),
		"vuln_pct":roundi(100.0*vulnerable/maxi(alive,1)),
		"vuln_cc_pct":roundi(100.0*vulnerable_cc/maxi(alive,1)),
		"immune_pct":roundi(100.0*immunity/maxi(alive,1)),
		"summons":g.arcane_weapons.whips.summons,
		"moves":patterns
	}))

	# Let deferred defeat and reward transitions clean up before menu teardown.
	for n in 95:
		if paused: break
		await physics_frame
