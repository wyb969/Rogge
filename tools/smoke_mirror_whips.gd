extends SceneTree
## Fix only which three of five cards are drawn. Use the real trial, inventory,
## equipment rig, target proxy and surrender path on both attempts.
var checks := 0
var failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)

func _advance(whips: Node, frames: int) -> void:
	# Advance only this equipment clock. Suppress ordinary recasts when
	# measuring the five-strike effect or one manually triggered attack.
	for id in whips.IDS: whips.cooldowns[id] = 20.0
	for frame in frames: whips._physics_process(1.0 / 60.0)

func _check_summon(arc: Node, rank: int, expected: Dictionary) -> void:
	var fighter: Dictionary = arc.whips.fighter
	check(arc.levels.lightning_whip == rank and fighter.get("level", 0) == rank, "performer uses borrowed Lv%d" % rank)
	check(is_equal_approx(fighter.get("damage", 0.0), expected.damage), "borrowed Lv%d keeps forged damage" % rank)
	check(is_equal_approx(fighter.get("reach", 0.0), expected.range), "borrowed Lv%d keeps forged reach" % rank)

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for frame in 4: await process_frame
	main.hero_index = 1
	await main._launch_run(&"", {"cards":["light_thorn","thorn_whip","thorn_whip",
		"lightning_whip","lightning_whip","lightning_whip","pickup_up"]})
	var g: Node = main.game
	var trial: Node = g.trials
	var hero: Node = g.player
	var draw: RefCounted = load("res://tools/mirror_whip_draw.gd").new()
	trial.demon_loadout = draw
	var original: Array = g.forge.cards.duplicate(true)
	var lightning: Dictionary = g.arcane_weapons.forged_stats.lightning_whip.duplicate()
	g.weather.stop()
	hero.set_physics_process(false)
	hero.apply_rest_max_hp(1200)
	check(original.size()==5 and g.arcane_weapons.levels.lightning_whip==3, "five actual card types before splitting")
	for partial in [true,false]:
		draw.partial = partial
		trial.begin("demon")
		check(g.forge.cards.size()==2 and draw.stolen.size()==3, "borrow three slots and retain two")
		trial.start_attempt()
		var boss: Node = trial.enemy
		var rig: Node = boss.arsenal
		var arc: Node = rig.arcane_weapons
		var target: Node = rig.target
		boss.set_physics_process(false)
		boss.global_position = hero.global_position - Vector2(90,0)
		rig.player.sync()
		check(rig.weather==g.weather and hero.mirror_status==target, "same terrain, separate hostile target")
		check(arc.levels.lightning_whip==3 and arc.levels.thorn_whip==2, "borrow exact forged ranks")
		check(g.arcane_weapons.levels.lightning_whip==0 and g.arcane_weapons.levels.thorn_whip==0, "no shared ranks")
		check(rig.light_thorn.level==(0 if partial else 1) and g.light_thorn.level==(1 if partial else 0), "one light whip owner")
		check(rig.equipment_panel.five_whips_active != partial and not g.equipment_panel.five_whips_active, "set flags follow the owner")
		var hp: float = hero.player_health
		hero.hurt_lock = 0.0
		if partial:
			check(arc.cast("thorn_whip") and hero.player_health==hp and hero.whip_root_left==0.0, "moving thorns do not hit first frame")
			_advance(arc,60)
			check(hero.player_health<hp and target.whip_root_left>0.0 and target.movement_scale==0.0, "wave binds opposing player after travelling")
			hero.reset_dash()
			hero.hurt_lock = 0.0
			hp = hero.player_health
			check(arc.cast("lightning_whip"), "single lightning whip acquired a target")
			_advance(arc,60)
			check(hero.player_health<hp and target.electric_stun_left>0.0 and target.electric_stun_left==hero.electric_stun_left, "damage precedes electrical protection")
			check(not hero.animated_sprite_2d.visible, "zap owns player art before launch")
			check(target.pocket_launch(false), "an air cannon may launch the electrified player")
			_advance(arc,30)
			check(not hero.animated_sprite_2d.visible, "roller stays hidden when the shock visual expires")
			target.pocket_land()
			check(hero.animated_sprite_2d.visible, "landing restores the original player sprite")
			hero.electric_stun_left = 0.11
			hp = hero.player_health
			target.apply_hit({"damage":20.0,"source":arc})
			target.apply_electric_stun(1.0)
			check(hero.player_health==hp and is_equal_approx(hero.electric_stun_left,0.11), "blocked strike cannot refresh a stun")
			check(arc.whips.summons==0 and g.arcane_weapons.whips.summons==0, "partial sets never combine across combatants")
		else:
			_advance(arc,80)
			_check_summon(arc,3,lightning)
			check(arc.whips.strikes==1 and not hero.animated_sprite_2d.visible, "first strike shows the zap")
			var grab = load("res://script/summon_control.gd")
			check(grab.try_grab(target,rig.summons), "a second stolen set may grab during the flash")
			check(hero.animated_sprite_2d.visible and hero.electric_stun_left>0.0, "capture restores the animated sprite without cancelling stun")
			if target.summon_grip != null: target.summon_grip.detach()
			_advance(arc,190)
			check(arc.whips.summons==1 and arc.whips.strikes==5, "one hostile summon, exactly five strikes")
			check(hero.player_health<hp and g.arcane_weapons.whips.summons==0, "the complete set belongs to the demon only")
		check(boss.boss_current_health==boss.health_max_value, "borrowed whips cannot target their caster")
		hero.reset_dash()
		hero.hurt_lock = 0.0
		hero.dash_grace_left = 0.2
		hp = hero.player_health
		target.apply_hit({"damage":20.0,"source":arc})
		target.apply_electric_stun(1.0)
		check(not target.apply_whip_root(0.7) and hero.electric_stun_left==0.0 and hero.player_health==hp, "dash grace blocks damage and both controls")
		hero.dash_grace_left = 0.0
		hero.arsenal_shield_active = true
		target.apply_electric_stun(1.0)
		check(not target.apply_whip_root(0.7) and hero.electric_stun_left==0.0, "shield rejects both controls")
		hero.arsenal_shield_active = false
		check(target.apply_whip_root(0.7), "live root before a trial exit")
		trial.reset()
		check(hero.whip_root_left==0.0 and hero.mirror_status==null and get_nodes_in_group("mirror_target").is_empty(), "no lingering control or proxy")
		check(hero.animated_sprite_2d.visible and hero.electric_stun_left==0.0, "retiring the rig restores the hero")
		check(g.forge.cards==original and g.arcane_weapons.levels.lightning_whip==3 and g.arcane_weapons.levels.thorn_whip==2 and g.light_thorn.level==1, "restore order, identity and all ranks")
		check(g.equipment_panel.five_whips_active, "return the complete set")
		await process_frame
		await process_frame
		check(not is_instance_valid(rig), "retire the hostile rig")
	# At Lv6 the forged weapon can acquire a target beyond the classic Lv5 cap.
	# Capture the player's actual stats before the loan removes their weapon.
	for i in 3: g._on_upgrade_selected("lightning_whip")
	original = g.forge.cards.duplicate(true)
	lightning = g.arcane_weapons.forged_stats.lightning_whip.duplicate()
	check(lightning.range > 250 and lightning.damage > 88, "forge milestone exceeds classic damage and reach")
	trial.begin("demon")
	trial.start_attempt()
	var final_boss: Node = trial.enemy
	var final_rig: Node = final_boss.arsenal
	final_boss.set_physics_process(false)
	final_boss.global_position = hero.global_position - Vector2(250,0)
	final_rig.player.sync()
	_advance(final_rig.arcane_weapons,40)
	check(g.arcane_weapons.levels.lightning_whip == 0, "performer cannot read the hero's unequipped slot")
	_check_summon(final_rig.arcane_weapons,6,lightning)
	# A lethal first lash tears down the rig during the hit callback. No
	# subsequent control, shock sprite or delayed strike may outlive the fight.
	hero.player_health = 1
	hero.hurt_lock = 0.0
	_advance(final_rig.arcane_weapons,50)
	check(trial.flow==trial.TrialFlow.FALLING and not paused, "a lethal summon closes combat while the hero falls")
	check(final_rig.arcane_weapons.whips.strikes==1 and final_rig.arcane_weapons.whips.fighter.is_empty(), "lethal hit cancels the remaining four whips")
	check(hero.mirror_status==null and hero.animated_sprite_2d.visible and hero.electric_stun_left==0, "no posthumous stun or hidden hero")
	await preload("res://tools/smoke_trials.gd").wait_for_fall(trial)
	check(trial.flow==trial.TrialFlow.RESULT and not trial._passed and paused, "a lethal summon ends the live trial")
	check(g.forge.cards==original and g.equipment_panel.five_whips_active, "loss restores the original set")
	check(g.arcane_weapons.forged_stats.get("lightning_whip", {}) == lightning, "loss returns the upgraded whip with identical stats")
	await process_frame
	await process_frame
	check(not is_instance_valid(final_rig), "retire the rig after lethal impact")
	g.end_game()
	main.queue_free()
	root.get_node("AudioManager").stop_bgm()
	# The fixed simulation clock can outrun the dummy mixer in headless runs.
	for voice in root.find_children("*", "AudioStreamPlayer", true, false): voice.stop()
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	for failure in failures: push_error(failure)
	if failures.is_empty(): print("MIRROR WHIPS OK: ",checks," checks")
	quit(0 if failures.is_empty() else 1)
