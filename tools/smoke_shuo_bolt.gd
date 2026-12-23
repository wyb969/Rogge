extends SceneTree
## Use the live bridge, real Player and the actual 60 Hz clock. No elapsed-time skips.
var errors: Array[String] = []
var checks := 0
var game: Node
var t: Node
var p: Node
var a: Node
var rig: Node
const DT := 1.0/60.0

func _init() -> void: call_deferred("_run")

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok: errors.append(message)

func tick(count: int) -> void:
	for i in count: a._physics_process(DT)

func put(local: Vector2) -> void:
	p.global_position = a.board.to_world(a.origin+local*Vector2(a.side,1))

func launch(move: int) -> void:
	a._clear_shock()
	p.reset_dash()
	p.hurt_lock=0
	p.arsenal_shield_active=false
	p.player_health=p.max_player_health
	a.phase=1 if move==8 else 0
	rig.storm=move==8
	a.side=1 if move==1 else -1
	a.origin=Vector2(84 if move==1 else 236,0)
	a.feet=a.origin
	a._cast(move)
	rig.cooldown=0
	put(Vector2(103,0))
	tick(18)
	expect(rig.warned_group()==0 and rig.frame==36,"draw tell locks at frame 36")
	expect(rig.tracking_group()==-1,"no new tracking once the marker is shown")

func flight(move: int) -> void:
	launch(move)
	var lock: Vector2 = a.origin
	put(Vector2(110,0))
	tick(15)
	expect(rig.frame==66 and rig._active_group()<0,"no premature contact")
	tick(1)
	expect(rig.frame==68 and rig._active_group()==0,"release in 34 ticks")
	tick(9)
	expect(rig.frame==86 and a.origin.is_equal_approx(lock),"land in 43 ticks with a fixed center")
	expect(p.max_player_health-p.player_health==32 and not a._shock.visible,"direct hit costs 32, no instant stun")
	tick(13)
	expect(rig.frame==112 and p.electric_stun_left==0,"no early discharge")
	p.hurt_lock=0.45-14*DT
	tick(1)
	expect(rig.frame==114 and rig.paid.has(1) and p.electric_stun_left==1.0,"zap in 57 ticks under same-arrow immunity")
	expect(p.max_player_health-p.player_health==32,"same arrow never double charges health")
	expect(a._shock.visible and not p.animated_sprite_2d.visible,"zap owns the temporary skeleton")
	paused=true
	tick(5)
	expect(rig.frame==114 and p.electric_stun_left==1.0,"pause freezes shock")
	paused=false
	var start: Vector2 = p.global_position
	Input.action_press("right")
	p._start_dash(Vector2.RIGHT)
	p._physics_process(DT)
	tick(1)
	expect(not p.dashing and p.global_position==start and is_equal_approx(p.electric_stun_left,1.0-DT),"no repeat stun, drift or dash")
	for n in 58: p._physics_process(DT)
	expect(p.electric_stun_left>0.0 and p.global_position==start,"frozen until tick 60")
	p._physics_process(DT)
	tick(1)
	expect(p.electric_stun_left<=0 and p.hurt_lock>0 and not a._shock.visible and p.animated_sprite_2d.visible,"recover sprite with escape grace")
	p._physics_process(DT)
	Input.action_release("right")
	expect(p.global_position.x>start.x,"controls returned")

func geometry(move: int) -> void:
	launch(move)
	var all_covered := true
	for offset in range(-6,111):
		var seen := false
		for f in range(68,87,2):
			rig.frame=f
			if rig._contains_ground(Vector2(offset,13.5),0): seen=true
			if rig._contains_ground(Vector2(offset,13.51),0): all_covered=false
		if not seen: all_covered=false
	expect(all_covered,"every point across the two-frame sweep at the full 27 width")
	rig.frame=78
	expect(rig._contains_ground(Vector2(44,0),0,Vector2(47,0)),"moving player crossing the interval cannot slip through")
	for i in 8:
		var v := Vector2.from_angle(TAU*i/8.0)
		expect(rig._contains_ground(Vector2(110,0)+v*22.5,1) and not rig._contains_ground(Vector2(110,0)+v*22.52,1),"circle edge %d"%i)
	launch(move)
	put(Vector2(110,21))
	tick(39)
	expect(p.electric_stun_left==1.0 and p.max_player_health-p.player_health==18,"outer circle zap, no shaft hit")
	launch(move)
	put(Vector2(110,22.55))
	tick(40)
	expect(p.electric_stun_left==0 and p.player_health==p.max_player_health,"outside stays safe")
	launch(move)
	put(Vector2(110,0))
	tick(25)
	put(Vector2(110,24))
	tick(15)
	expect(p.electric_stun_left==0 and p.max_player_health-p.player_health==32,"exit after direct impact prevents paralysis")
	launch(move)
	put(Vector2(110,18))
	tick(38)
	p._start_dash(Vector2.UP)
	tick(2)
	expect(p.electric_stun_left==0 and p.player_health==p.max_player_health,"dash through lightning")
	launch(move)
	put(Vector2(110,18))
	p.arsenal_shield_active=true
	tick(40)
	expect(p.electric_stun_left==0 and p.player_health==p.max_player_health,"arsenal immunity")
	launch(move)
	put(Vector2(110,18))
	tick(38)
	p.hurt_lock=.1
	tick(2)
	expect(p.electric_stun_left==0 and p.player_health==p.max_player_health,"unrelated hurt protection")
	launch(move)
	put(Vector2(110,18))
	tick(38)
	for i in 24: a.apply_hit({"damage":1.0})
	tick(4)
	expect(not rig.warn and p.electric_stun_left==0 and not a._shock.visible,"guard break cancels pending lightning")
	a.stance=a.Stance.FIGHT
	a.stance_tick=0
	rig.regain_stance()

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	for i in 6: await process_frame
	if not OS.get_cmdline_user_args().has("--practice-shuo-bolt"): await main._launch_run(&"trial_shuo_bolt")
	game=main.game
	t=game.trials
	p=game.player
	expect(t.kind=="shuo" and paused and game.diagnostic_mode=="trial_shuo_bolt","bolt practice opens real intro")
	t.start_button.pressed.emit()
	t.set_process(false)
	a=t.enemy
	rig=a.rig
	p.set_physics_process(false)
	a.set_physics_process(false)
	tick(21)
	expect(rig.ability==1,"practice opens with bow")
	for move in [1,8]:
		flight(move)
		geometry(move)
	launch(1)
	put(Vector2(110,21))
	tick(39)
	t.fail("retry")
	expect(p.animated_sprite_2d.visible and p.electric_stun_left==0,"failure clears skeleton and paralysis")
	t.retry_button.pressed.emit()
	expect(t.enemy.intent==1 and p.hurt_lock==0 and p.can_dash,"retry restores player and bow opener")
	game.end_game()
	root.get_node("AudioManager").stop_bgm()
	paused=false
	await create_timer(.2,true,false,true).timeout
	for reason in errors: push_error(reason)
	if errors.is_empty(): print("SHUO BOLT OK ",checks," checks, both phases, 34/43/57 ticks, geometry, recovery, retry")
	quit(0 if errors.is_empty() else 1)
