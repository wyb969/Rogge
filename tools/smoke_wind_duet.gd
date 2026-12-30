extends SceneTree

var checks := 0
var failures: Array[String] = []
var main: Node
var game: Node
var ranged: Node
var hunter: Node

func _init() -> void: call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)

func _setup() -> void:
	await main._launch_run(&"beast_5")
	game = main.game
	game.weather.stop()
	game.spawner.set_process(false)
	game.player.set_physics_process(false)
	game.player.player_health = 50000
	game.player.max_player_health = 50000
	game.player.global_position = Vector2.ZERO
	for member in game.spawner._active_bosses:
		member.set_physics_process(false)
		if member.role == 0: ranged = member
		else: hunter = member
	ranged.global_position = Vector2(-195, 0)
	hunter.global_position = Vector2(130, 60)

func _formation() -> void:
	ranged.global_position = Vector2(-550, 0)
	ranged.state_left = 0
	ranged._physics_process(0.02)
	check(ranged.velocity.x > game.player.effective_move_speed() and ranged.state == ranged.State.APPROACH and game.spawner._wind_attacker == null, "catch up without spending a turn out of range")
	ranged.global_position = Vector2(-195, 0)
	check(game.spawner.request_wind_attack(ranged, 0), "mage opens")
	ranged.begin_attack()
	for i in 43: # 0.60s warning + 0.12s windblade release at 60 Hz
		hunter._move_in_role()
	check(absf(hunter.global_position.x) < 9 and absf(hunter.global_position.y) > 110, "hunter flies to a flank across the fan")
	check(not game.spawner.request_wind_attack(hunter, 1), "no simultaneous warnings")
	ranged._physics_process(ranged.state_left + 0.001)
	check(is_equal_approx(ranged.state_left, 0.12), "crossing dive gets a fast handoff")
	ranged._physics_process(0.121)
	check(ranged.state == ranged.State.RECOVER and ranged._blades.size() == 3, "fan travels during the handoff")
	hunter.state_left = 0
	hunter._physics_process(0.01)
	check(hunter.state == hunter.State.WARN and hunter.dive and game.spawner._wind_attacker == hunter, "hunter inherits the turn")
	var heading: Vector2 = hunter.dive_start.direction_to(hunter.dive_end)
	check(absf(heading.dot(ranged._fan_axis)) < 0.12, "dive crosses the fan")
	# Walk diagonally in the attack plane. Both moves have a common exit.
	var escape := Vector2(34, 23)
	var speed: float = game.player.SPEED
	var walk: float = speed * (hunter.warning_seconds() - 0.17) - speed * speed / (2.0 * 900.0)
	check(escape.length() < walk and not hunter.attack_contains(escape), "unmodified walk clears dive with reaction time")
	game.player.global_position = escape
	var hp: float = game.player.player_health
	for shot in ranged._blades: shot._physics_process(3.0)
	check(game.player.player_health == hp, "the same escape is between travelling windblades")
	hunter._cancel_controlled_attack()
	check(game.spawner._wind_attacker == null and not hunter.attack_visual.visible and hunter.state == hunter.State.RECOVER, "control releases the turn and clears the dive")

func _lead_lock() -> void:
	var player: Node = game.player
	player.velocity = Vector2(120, 0)
	hunter.global_position = Vector2(-180, 0)
	hunter.begin_attack()
	var lane: Dictionary = hunter.shapes[0].duplicate()
	var expected: float = 120.0 * (hunter.warning_seconds() + 180.0 / hunter.dive_speed()) / (1.0 - 120.0 / hunter.dive_speed())
	check(absf(hunter.dive_end.x - expected - 65.0) < 2.0 and hunter.dive_start.distance_to(hunter.dive_end) <= 575, "straight-run intercept uses the actual tell and dive speed")
	player.velocity = Vector2(0, 120)
	player.global_position = Vector2(0, 39)
	hunter._physics_process(hunter.state_left + 0.001)
	check(hunter.shapes[0] == lane and not hunter.attack_contains(player.global_position), "direction reversal never re-aims a locked dive")
	var hp: float = player.player_health
	hunter._physics_process(hunter.state_left + 0.001)
	check(player.player_health == hp, "ordinary walking side-step clears the sweep")
	hunter.global_position = Vector2(-120, 0)
	player.global_position = Vector2.ZERO
	hunter.begin_attack()
	var orbit: Vector2 = hunter.global_position + Vector2(120, 0).rotated(hunter.warning_seconds() + 120.0 / hunter.dive_speed())
	check(hunter.attack_contains(orbit) and not hunter.attack_contains(player.global_position), "a circling runner can brake instead of following the predicted arc")
	player.dashing = true
	hunter.begin_attack()
	check(hunter.attack_contains(player.global_position), "dash speed is never extrapolated")
	player.dashing = false

func _fan() -> void:
	ranged.phase = 2
	ranged.begin_attack()
	check(is_equal_approx(ranged.state_left, 0.48), "phase II fan shows a full 480 ms warning")
	check(ranged.shapes.size() == 5 and ranged.attack_contains(Vector2.ZERO), "phase II has five lanes and threatens the center")
	for side in [-1, 1]:
		var gap: Vector2 = ranged.global_position + Vector2.RIGHT.rotated(0.20 * side) * 165
		check(not ranged.attack_contains(gap), "phase II keeps two safe inner lanes")
	ranged._physics_process(ranged.state_left + 0.001)
	var center: Node = ranged._blades[2]
	check(is_equal_approx(center.velocity.length(), 290.0) and is_equal_approx(ranged.state_left, 0.10), "phase II faster blades and follow-up")
	var edge: Node = ranged._blades[0]
	var hp: float = game.player.player_health
	center._physics_process(3.0)
	check(is_equal_approx(hp - game.player.player_health, ranged._strike_power(58)) and not center.live, "hitch cannot tunnel through a player or skip adaptive damage")
	game.player.hurt_lock = 0
	hp = game.player.player_health
	center._physics_process(1.0)
	var lane: Dictionary = ranged.shapes[0]
	game.player.global_position = lane.b + lane.a.direction_to(lane.b) * 19.0
	edge._physics_process(4.0)
	check(game.player.player_health == hp and edge.global_position.is_equal_approx(lane.b), "single hit and no travel beyond the endpoint")
	var third: Node = ranged._blades[1]
	ranged.suspend_feedback()
	check(not third.live and third.is_queued_for_deletion() and ranged._blades.is_empty(), "suspension removes this caster's live blades")

func _inheritance(survivor: Node, partner: Node) -> void:
	var native_dive: bool = survivor == hunter
	partner.is_dying = true # The real death animation leaves the actor in the pair temporarily.
	check(game.spawner.request_wind_attack(survivor, survivor.role), "survivor may claim either turn")
	survivor.begin_attack()
	check(survivor.dive == native_dive, "normal opener")
	survivor._physics_process(survivor.state_left + 0.001)
	survivor._physics_process(survivor.state_left + 0.001)
	check(survivor.state == survivor.State.WARN and survivor.dive != native_dive and survivor._echo, "inherits partner move with fresh windup")
	check(game.spawner._wind_attacker == survivor and survivor.attack_visual.mode == ("projectile" if native_dive else "dive"), "echo keeps the turn and uses the right telegraph")
	check(survivor.is_control_immune(), "inherited beat has the same commitment as a normal follow-up")
	check(is_equal_approx(survivor.state_left, 0.60 if native_dive else 0.64), "the borrowed attack comes out at the same pace")
	var geometry: Array = survivor.shapes.duplicate(true)
	paused = true
	survivor._physics_process(4.0)
	paused = false
	game.player.global_position = Vector2(0, 200)
	survivor._physics_process(0.50)
	check(survivor.shapes == geometry and survivor.state == survivor.State.WARN, "echo geometry locked across pause and movement")
	survivor._physics_process(survivor.state_left + 0.001)
	check(survivor.state == survivor.State.ACTIVE and survivor._shots_fired == 3, "both orders use real blades")
	survivor._physics_process(survivor.state_left + 0.001)
	check(survivor.state == survivor.State.RECOVER and is_equal_approx(survivor.state_left, 0.78) and survivor._counter_open() and game.spawner._wind_attacker == null, "single inherited move, then a punish window")
	survivor.apply_hit({"damage": survivor.health_max_value * 0.55, "damage_is_final": true, "from_status": true})
	check(survivor.state == survivor.State.PHASE and survivor._blades.is_empty() and not survivor._echo, "phase cancels the echo and its blades")
	partner.is_dying = false

func _phase_relay() -> void:
	check(game.spawner.request_wind_attack(ranged, 0), "mage owns the first warning")
	ranged.begin_attack()
	ranged._physics_process(ranged.state_left + 0.001)
	var blade: Node = ranged._blades[1]
	check(ranged.apply_whip_root(1.0) and blade.live, "phase I fan can be rooted without cancelling its projectiles")
	ranged.apply_hit({"damage": ranged.health_max_value * 0.55, "damage_is_final": true, "from_status": true})
	check(ranged.state == ranged.State.PHASE and ranged.whip_root_left == 0 and not blade.live, "phase change sheds control and clears old shots")
	check(game.spawner._wind_attacker == null and game.spawner.request_wind_attack(hunter, 1), "hunter immediately takes a released turn")
	hunter.begin_attack()
	hunter.apply_electric_stun(1)
	check(game.spawner._wind_attacker == null and hunter.shapes.is_empty(), "first-phase interruption hands back control")
	hunter.apply_hit({"damage": hunter.health_max_value * 0.55, "damage_is_final": true, "from_status": true})
	check(hunter.state == hunter.State.PHASE and hunter.electric_stun_left == 0, "phase change frees the shocked hunter")
	for bird in [hunter, ranged]:
		bird.apply_electric_stun(1)
		check(bird.is_control_immune() and not bird.apply_whip_root(1.0) and bird.electric_stun_left == 0, "neither bird can be controlled again in phase II")
		bird._physics_process(bird.state_left + 0.001)
		check(bird.state == bird.State.APPROACH, "no stale control delays second-phase pursuit")

func _return_dive() -> void:
	hunter.phase = 2
	hunter.global_position = Vector2(-140, 0)
	hunter.begin_attack()
	for n in 2:
		check(hunter.state == hunter.State.WARN and hunter.dive and is_equal_approx(hunter.state_left, 0.54), "each dive has its own 540 ms lock")
		# Walk from rest with 170 ms of reaction time on ordinary ground.
		var speed: float = game.player.SPEED
		var walk: float = speed * (hunter.state_left - 0.17) - speed * speed / (2.0 * 900.0)
		var exit: Vector2 = game.player.global_position + hunter.dive_start.direction_to(hunter.dive_end).orthogonal() * walk
		check(not hunter.attack_contains(exit), "even the return dive leaves a walking exit")
		game.player.global_position = exit
		hunter._physics_process(hunter.state_left + 0.001)
		hunter._physics_process(hunter.state_left + 0.001)
	check(game.player.player_health == 50000 and hunter._counter_open() and is_equal_approx(hunter.state_left, 0.52), "two sidesteps then a guaranteed opening")

	check(hunter.is_control_immune(), "open second-phase recovery admits damage and resists control")
	var hp: float = hunter.boss_current_health
	hunter.apply_hit({"damage": 80, "from_status": true})
	check(is_equal_approx(hp - hunter.boss_current_health, 100.0), "the punish bonus survives control immunity")

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame
	await _setup()
	await physics_frame # move_and_slide uses the engine frame delta.
	_formation()
	await _setup()
	_lead_lock()
	await _setup()
	_fan()
	await _setup()
	_return_dive()
	await _setup()
	_phase_relay()
	await _setup()
	_inheritance(ranged, hunter)
	await _setup()
	_inheritance(hunter, ranged)
	main.show_main_menu()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	for voice in root.find_children("*", "AudioStreamPlayer", true, false): voice.stop()
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	if failures.is_empty(): print("WIND DUET OK: %d checks" % checks)
	else:
		for message in failures: push_error(message)
	quit(0 if failures.is_empty() else 1)
