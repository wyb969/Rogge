extends "res://script/weapon_rig.gd"
@onready var level_manager: Node2D = $LevelManager
@onready var pause_menu: CanvasLayer = $Node2D
@onready var level_ui = $LevelManager / UI
@onready var spawner_ui = $Spawner / UI
@onready var spawner: Node2D = $Spawner
@onready var pickup_container: Node2D = $PickupContainer
@onready var hud_layer: CanvasLayer = $HudLayer
@onready var equipment_panel: Control = $HudLayer / EquipmentPanel


const TRIALS: = preload("res://script/trials.gd")
const RUN_DIFFICULTY: = preload("res://script/run_difficulty.gd")
var run_difficulty: RefCounted = RUN_DIFFICULTY.new()
const SPEED_TRIAL_ENABLED: = true
var _trial_pending: = ""
const DAMAGE_FLASH: = preload("res://script/damage_flash.gd")
var damage_flash: CanvasLayer
const COMBAT_FEEDBACK: = preload("res://script/combat_feedback.gd")
const COMBAT_LIGHTING: = preload("res://script/combat_lighting.gd")
var burn_spread: Node
const ENVIRONMENT_WEATHER: = preload("res://script/environment_weather.gd")
var weather: Node
const INK_SURF := preload("res://script/ink_surf.gd")
var ink_surf: Node2D
const ENEMY_ATTACKS := preload("res://script/enemy_attack_field.gd")
var enemy_attacks: Node2D
const METEOR_SHOWER: = preload("res://script/meteor_shower.gd")
var meteors: Node2D
var star_chain: Node2D
var growth_combo_active := false
var _growth_xp_tenths := 0
const BEAST_POWERS: = preload("res://script/beast_powers.gd")
var beast_powers: Node2D
var _blessing_pending: = -1

var diagnostic_mode: = "normal"
var counters := preload("res://script/guardian_counters.gd").new()
var counter_ui := preload("res://script/guardian_counter_ui.gd").new()
var reversal := preload("res://script/boss_reversal.gd").new()


const DEATH_SLOWMO_SCALE := 0.15
const DEATH_SLOWMO_SEC := 1.5
var _death_veil: CanvasLayer
var _death_presented: bool = false
const HEALING_ORB_SCENE: = preload("res://scenes/healing_orb.tscn")
const XP_COIN_SCENE: = preload("res://scenes/coin.tscn")
const XP_COIN_SCRIPT: = preload("res://script/coin.gd")
const HEALING_ORB_SCRIPT: = preload("res://script/healing_orb.gd")
const CHAIN_SCENE: = preload("res://scenes/chain_lightning_effect.tscn")
const MAX_IDLE_CHAINS: = 32
var _xp_actors: Array[Node2D] = []
var _healing_actors: Array[Node2D] = []
var _idle_chains: Array[Node2D] = []
var chains_created: = 0
var chains_reused: = 0
const MAX_XP_COINS: = 256
const MAX_HEALING_ORBS: = 96
const REST_HUB_SCENE: = preload("res://scenes/rest_hub.tscn")
const TREASURE_LOTTERY: = preload("res://script/treasure_lottery.gd")
var treasure_lottery: CanvasLayer
var _lottery_pending: = false
var _rest_pending: = false
var _level_reward_queue: Array[int] = []
var rest_hub: CanvasLayer
var forge := preload("res://script/forge_inventory.gd").new()
var forge_screen: CanvasLayer
var _forge_collecting := false
var _forge_due := false
var _forge_stage_seen := 0
signal game_over(stats: Dictionary)

func _ready() -> void :
	counter_ui.name = "GuardianCounterUI"
	add_child(counter_ui)
	reversal.name = "BossReversal"
	add_child(reversal)
	pickup_container.child_entered_tree.connect(_pickup_entered)
	pickup_container.child_exiting_tree.connect(_pickup_exited)
	_capture_difficulty()
	weather = ENVIRONMENT_WEATHER.new()
	weather.name = "EnvironmentWeather"
	add_child(weather)
	player.environment = weather
	combat_feedback = COMBAT_FEEDBACK.new()
	combat_feedback.name = "CombatFeedback"
	add_child(combat_feedback)
	set_meta(&"rogge_feedback", weakref(combat_feedback))
	combat_lighting = COMBAT_LIGHTING.new()
	combat_lighting.name = "CombatLighting"
	add_child(combat_lighting)
	burn_spread = preload("res://script/burn_spread.gd").new()
	burn_spread.name = "BurnSpread"
	add_child(burn_spread)
	damage_flash = DAMAGE_FLASH.new()
	damage_flash.name = "DamageFlash"
	add_child(damage_flash)
	player.health_damaged.connect(damage_flash.flash)
	beast_powers = BEAST_POWERS.new()
	beast_powers.name = "BeastPowers"
	add_child(beast_powers)
	beast_powers.blessing_claimed.connect(_on_blessing_claimed)
	trials = TRIALS.new()
	trials.name = "Trials"
	add_child(trials)
	trials.completed.connect(_on_trial_completed)
	_create_weapon_support()
	ink_surf = INK_SURF.new()
	ink_surf.name = "InkSurf"
	add_child(ink_surf)
	enemy_attacks = ENEMY_ATTACKS.new()
	enemy_attacks.name = "EnemyAttackField"
	add_child(enemy_attacks)
	meteors = METEOR_SHOWER.new()
	meteors.name = "MeteorShower"
	add_child(meteors)
	_create_weapon_controllers()
	star_chain = preload("res://script/star_chain.gd").new()
	star_chain.name = "StarChain"
	add_child(star_chain)
	spawner.beast_defeated.connect(_on_beast_defeated)
	level_manager.signal_level_up.connect(on_level_up)
	pause_menu.upgrade_selected.connect(_on_upgrade_selected)
	pause_menu.upgrade_selected.connect( func(_id: String): call_deferred("_show_next_reward"))
	spawner.treasure_earned.connect(_on_treasure_earned)
	player.player_died.connect(on_player_died)
	spawner.boss_defeated.connect(on_boss_defeated)
	if spawner.has_signal("stage_advanced"):
		spawner.stage_advanced.connect(_on_stage_advanced)
	if spawner.has_signal("rest_requested"):
		spawner.rest_requested.connect(_on_rest_requested)
	if equipment_panel and equipment_panel.has_method("reset_equipment"):
		equipment_panel.reset_equipment()
	_reset_skill_controllers()

func prepare_game() -> void :
	player.reset_dash()
	weather.stop()
	combat_feedback.reset()
	RunDiagnostics.finish("return_to_menu")
	trials.reset()
	damage_flash.reset()
	reversal.cancel()
	spawner.stop_run()
	beast_powers.set_hud_visible(false)
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED
	if level_ui:
		level_ui.hide()
	else:
		print(" level ui null")
	if spawner_ui:
		spawner_ui.hide()
	if hud_layer:
		hud_layer.hide()
	_reset_skill_controllers()

func start_game(rolled_start := false) -> void :
	combat_feedback.start()
	_capture_difficulty()
	spawner.start_run()
	beast_powers.set_hud_visible(true)
	$InfiniteBackground.begin_run()
	weather.begin_run()
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	if level_ui:
		level_ui.show()
	if spawner_ui:
		spawner_ui.show()
	if hud_layer:
		hud_layer.show()
	if equipment_panel and equipment_panel.has_method("reset_equipment"):
		equipment_panel.reset_equipment(not rolled_start)
	if rolled_start:
		forge.begin(self,diagnostic_mode == "forge" or StringName(diagnostic_mode) in BALANCE_BUILDS or StringName(diagnostic_mode) in GUARDIAN_BUILDS or StringName(diagnostic_mode) in REVERSAL_BUILDS)
		level_manager.level = current_level
		level_manager.level_need_coin_number = level_manager.get_need_exp(current_level)
		level_manager.label.text = L10n.text("等级 %d") % current_level
		hand_weapon.start_unequipped()
		circle_weapon.start_unequipped()
	_reset_skill_controllers()
	RunDiagnostics.begin(self, diagnostic_mode)
	variety.begin_run()
	ink_surf.begin_run()
	star_chain.begin_run()
	enemy_attacks.begin_run()
	combat_lighting.begin_run()
	meteors.begin_run()
	pause_menu.reset_draft()

func end_game() -> void :
	_cancel_death_beat()
	_forge_collecting = false
	_forge_due = false
	if forge_screen: forge_screen.hide()
	player.reset_dash()
	weather.stop()
	combat_feedback.reset()
	RunDiagnostics.finish("game_ended")
	_trial_pending = ""
	trials.reset()
	damage_flash.reset()
	reversal.cancel()
	spawner.stop_run()
	beast_powers.reset_effects()
	_lottery_pending = false
	_rest_pending = false
	_level_reward_queue.clear()
	if is_instance_valid(treasure_lottery):
		treasure_lottery.hide()
	clear_run_objects()
	_reset_skill_controllers()
	if rest_hub and rest_hub.has_method("close_hub"):
		rest_hub.close_hub()
	process_mode = Node.PROCESS_MODE_DISABLED
	if level_ui:
		level_ui.hide()
	if spawner_ui:
		spawner_ui.hide()
	if hud_layer:
		hud_layer.hide()
	clear_enemies()
	hide()

func _reset_skill_controllers() -> void :
	player.reset_critical_glasses()
	growth_combo_active = false
	_growth_xp_tenths = 0
	player.growth_move_multiplier = 1.0
	player.growth_heal_multiplier = 1.0
	equipment_panel.reset_combo_effects()
	equipment_panel.set_growth_status(0, false)

	for entry in CombatTargets._entries:
		var actor: Node = entry.actor
		if is_instance_valid(actor) and is_ancestor_of(actor) and actor.has_method("suspend_feedback"):
			actor.suspend_feedback()
	var playground: = get_node_or_null("FeedbackPlayground")
	if playground != null: playground.stop()
	var motion_debug := get_node_or_null("MotionVfxDebug")
	if motion_debug != null: motion_debug.stop()
	AudioManager.stop_gun_audio()
	if burn_spread: burn_spread.reset()
	if combat_lighting: combat_lighting.reset()
	if level_manager: level_manager.reset_feedback()
	if meteors: meteors.reset()
	if poison_trail: poison_trail.reset()
	if banana_fan: banana_fan.reset()
	if light_thorn: light_thorn.reset()
	if ghost_dash: ghost_dash.reset()
	if turtle_school: turtle_school.reset()
	if pocket_school: pocket_school.reset()
	if summons: summons.reset()
	if dimension_lab: dimension_lab.reset()
	if blood_vortex: blood_vortex.reset()
	if draw_slash: draw_slash.reset()
	if ice_wave: ice_wave.reset()
	if black_hole: black_hole.reset()
	if arcane_weapons: arcane_weapons.reset()
	if melee_weapons: melee_weapons.reset()
	if dragon_fists: dragon_fists.reset()
	if skill_pairs: skill_pairs.clear_combat_effects()
	if star_chain: star_chain.reset()
	if relic_weapons: relic_weapons.reset()
	if bomb_controller: bomb_controller.reset()
	if arsenal_combo: arsenal_combo.reset()
	if variety: variety.reset()
	if ink_surf: ink_surf.reset()
	if enemy_attacks: enemy_attacks.reset()
	if lightning_ring:
		lightning_ring.reset()
	if drone_controller and drone_controller.has_method("reset"):
		drone_controller.reset()
	if molotov_controller and molotov_controller.has_method("reset"):
		molotov_controller.reset()
	if freeze_controller and freeze_controller.has_method("reset"):
		freeze_controller.reset()

func _capture_difficulty() -> void :
	run_difficulty = RUN_DIFFICULTY.new(SettingsStore.difficulty)
	player.healing_multiplier = run_difficulty.healing_scale

func clear_enemies() -> void :
	if variety: variety.wildfire.clear_combat_effects()
	if burn_spread: burn_spread.reset()
	for enemy in get_tree().get_nodes_in_group("EnemyGroup"):
		if is_instance_valid(enemy):
			enemy.queue_free()

func _process(_delta: float) -> void :
	pass

func on_level_up(level: int) -> void :
	current_level = level
	player.apply_level_growth(level)
	if forge.enabled: forge.refresh_level_stats()
	RunDiagnostics.mark("level_up", {"level": level}, true)
	spawner.handle_level_up(current_level)
	_level_reward_queue.append(level)
	_show_next_reward()

func _on_timer_timeout() -> void :
	pass

func _on_upgrade_selected(upgrade_id: String, tier := -1):
	if forge.enabled:
		if tier < 0: tier = int(pause_menu.pending_quality.get(upgrade_id,0))
		if forge.add_card(upgrade_id,tier) >= 0:
			if upgrade_id in preload("res://script/starter_lottery.gd").WEAPONS or upgrade_id in forge.OTHER_ATTACKS:
				spawner.note_offense_card()
			combat_feedback.reward(player.global_position)
		return
	if equipment_panel.EQUIP_DEFS.has(upgrade_id):
		var max_rank: int = equipment_panel.EQUIP_DEFS[upgrade_id].get("max_level", 2147483647)
		if equipment_panel.get_level(upgrade_id) >= max_rank: return
	RunDiagnostics.mark("before_card", {"id": upgrade_id}, true)
	match upgrade_id:
		"axe_up":
			hand_weapon.handle_level_up(current_level)
		"circle_up":
			circle_weapon.handle_level_up(current_level)
		"speed_up":
			player.speed_up(player.SPEED_CARD_BONUS)
		"gun_up":
			gun_weapon.upgrade()
		"pickup_up":
			player.pick_up_upgrade(player.PICKUP_CARD_SCALE)
		"left_fist", "right_fist", "dragon_amp":
			dragon_fists.upgrade(upgrade_id)
		"drone_up":
			drone_controller.upgrade()
		"molotov_up":
			molotov_controller.upgrade()
		"freeze_up":
			freeze_controller.upgrade()
		"regen_up":
			player.add_regen_level()
		"lifesteal_up":
			player.add_lifesteal_level()
		"shield_up":
			player.add_shield_level()
		"monster_necklace":
			player.add_monster_necklace_level()
		"critical_glasses":
			player.add_critical_glasses_level()
		"lightning_ring":
			lightning_ring.upgrade()
		"wind_emblem", "echo_ember":
			variety.upgrade(upgrade_id)
		"poison_trail":
			poison_trail.upgrade()
		"banana_fan":
			banana_fan.upgrade()
		"ghost_dash":
			ghost_dash.upgrade()
		"solar_flare", "kienzan", "kamehameha":
			var rank := int(equipment_panel.get_level(upgrade_id))+1
			turtle_school.set_forged_stats(upgrade_id,rank,turtle_school.stats_for(upgrade_id,rank))
		"small_light", "air_cannon", "big_light":
			var rank := int(equipment_panel.get_level(upgrade_id))+1
			pocket_school.set_forged_stats(upgrade_id,rank,pocket_school.stats_for(upgrade_id,rank))
		"summon_bastion", "summon_lance", "summon_halo":
			var rank := int(equipment_panel.get_level(upgrade_id)) + 1
			summons.set_forged_stats(upgrade_id,rank,summons.stats_for(upgrade_id,rank))
		"portal_gun", "errand_box", "micro_cell":
			var rank := int(equipment_panel.get_level(upgrade_id)) + 1
			dimension_lab.set_forged_stats(upgrade_id,rank,dimension_lab.stats_for(upgrade_id,rank))
		"blood_vortex":
			blood_vortex.upgrade()
		"draw_slash":
			draw_slash.upgrade()
		"ice_wave":
			ice_wave.upgrade()
		"light_thorn":
			light_thorn.upgrade()
		"black_hole":
			black_hole.upgrade()
		"thorn_whip", "lightning_whip", "rune_bolt", "pulse_aura":
			arcane_weapons.upgrade(upgrade_id)
		"twin_fangs", "star_maul", "cloud_pike":
			melee_weapons.upgrade(upgrade_id)
		"silver_knife", "cross_blade", "holy_water":
			relic_weapons.upgrade(upgrade_id)
		"bomb":
			bomb_controller.upgrade()

	if spawner and spawner.has_method("note_offense_card") and upgrade_id in [
		"axe_up", "circle_up", "gun_up", "left_fist", "right_fist", 
		"drone_up", "molotov_up", "freeze_up", "lightning_ring", 
		"wind_emblem", "echo_ember", 
		"poison_trail", 
		"summon_lance",
		"portal_gun", "errand_box", "micro_cell", "solar_flare", "kienzan", "kamehameha", "small_light", "air_cannon", "big_light", "banana_fan", "black_hole", "ice_wave", "ghost_dash", "blood_vortex", "draw_slash", "light_thorn", "critical_glasses", "bomb", "silver_knife", "cross_blade", "holy_water", "thorn_whip", "lightning_whip", "rune_bolt", "pulse_aura",
		"twin_fangs", "star_maul", "cloud_pike",
	]:
		spawner.note_offense_card()

	if equipment_panel and equipment_panel.has_method("apply_upgrade"):
		equipment_panel.apply_upgrade(upgrade_id)
	arsenal_combo.refresh_equipment()
	_refresh_growth_combo()
	combat_feedback.reward(player.global_position)
	RunDiagnostics.mark("after_card", {"id": upgrade_id}, true)

func on_coin_collected(amount: int = 2) -> void :
	_award_prepared_experience(run_difficulty.experience_for(amount))

func _refresh_growth_combo() -> void:
	var owned := EQUIPMENT_COMBOS.owned_count(equipment_panel, EQUIPMENT_COMBOS.GROWTH_MEMBERS)
	var active := owned == EQUIPMENT_COMBOS.GROWTH_MEMBERS.size()
	if active != growth_combo_active:
		_growth_xp_tenths = 0
		if active: variety.notify(L10n.text("生机组合已激活\n经验 +30% · 移动速度与回复效果 +20%"))
	growth_combo_active = active
	player.growth_move_multiplier = EQUIPMENT_COMBOS.MOVE_MULTIPLIER if active else 1.0
	player.growth_heal_multiplier = EQUIPMENT_COMBOS.HEAL_MULTIPLIER if active else 1.0
	equipment_panel.set_growth_status(owned, active)
	beast_powers.refresh_healing_description()

func _award_prepared_experience(base_amount: int) -> int:
	if base_amount <= 0: return 0
	var earned := base_amount
	if growth_combo_active:
		# Coins already contain the difficulty adjustment. Apply this bonus at collection only.
		var tenths := base_amount * EQUIPMENT_COMBOS.XP_BONUS_TENTHS + _growth_xp_tenths
		@warning_ignore("integer_division")
		var bonus: int = tenths / 10
		earned += bonus
		_growth_xp_tenths = tenths % 10
	if forge.enabled: forge.earn(earned)
	level_manager.add_coin(earned)
	return earned

func spawn_xp_coin(at: Vector2, raw_xp: int) -> void :


	call_deferred("_spawn_xp_coin_now", at, raw_xp)

func _spawn_xp_coin_now(at: Vector2, raw_xp: int) -> void :
	if not is_inside_tree() or is_queued_for_deletion() or process_mode == Node.PROCESS_MODE_DISABLED:
		return
	var prepared: int = run_difficulty.experience_for(raw_xp)
	var nearest: Node2D
	if _xp_actors.size() >= MAX_XP_COINS:
		var candidate: = _nearest_pickup(_xp_actors, at)
		if _xp_actors.size() >= MAX_XP_COINS: nearest = candidate
	if nearest != null:
		if nearest.prepared_xp < 0:
			nearest.prepared_xp = run_difficulty.experience_for(nearest.xp_value)
		nearest.xp_value += raw_xp
		nearest.prepared_xp += prepared
		return
	var coin: = XP_COIN_SCENE.instantiate()
	coin.xp_value = raw_xp
	coin.prepared_xp = prepared
	coin.coin_collected.connect(_on_prepared_coin_collected.bind(coin))
	pickup_container.add_child(coin)
	coin.global_position = at

func _on_prepared_coin_collected(_raw: int, coin: Node) -> void :
	var prepared: int = coin.prepared_xp if coin.prepared_xp >= 0 else run_difficulty.experience_for(_raw)
	_award_prepared_experience(prepared)

func on_player_died() -> void:
	if _death_presented or reversal.hero_down(): return
	if trials.active_fight():
		trials.player_fell()
		return
	if await play_death_beat():
		game_over.emit(_build_run_stats(false))

# One real-time clock for the hero, trial attempts and the last piloted body.
# The world keeps moving. Each caller retains its own settlement or retry UI.
func play_death_beat() -> bool:
	if _death_presented or not is_inside_tree(): return false
	_death_presented = true
	var tree := get_tree()
	tree.set_meta(&"player_death_slowmo", get_instance_id())
	Engine.time_scale = DEATH_SLOWMO_SCALE
	var subject: Node2D = reversal.pilot if reversal.pilot != null else player
	var layer := CanvasLayer.new()
	_death_veil = layer
	layer.name = "DeathSlowmoVeil"
	layer.layer = 90
	add_child(layer)
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade := ShaderMaterial.new()
	shade.shader = DAMAGE_FLASH.VEIL
	shade.set_shader_parameter(&"defeat", true)
	rect.material = shade
	layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var start := Time.get_ticks_usec()
	var duration := DEATH_SLOWMO_SEC * 1e6
	while true:
		var t := (Time.get_ticks_usec() - start) / duration
		if t >= 1.0: break
		if is_instance_valid(subject):
			shade.set_shader_parameter(&"focus", subject.get_global_transform_with_canvas().origin / get_viewport_rect().size)
		rect.color = Color(GamePalette.ENEMY_CRIMSON, 0.42).lerp(Color(GamePalette.INK, 0.88), smoothstep(0.0, 0.95, t))
		await tree.process_frame
		if _death_veil != layer or not is_inside_tree() or is_queued_for_deletion(): return false
	_cancel_death_beat()
	return true

func _cancel_death_beat() -> void:
	if not _death_presented: return
	_death_presented = false
	if is_instance_valid(_death_veil):
		_death_veil.hide()
		_death_veil.queue_free()
	_death_veil = null
	if get_tree().get_meta(&"player_death_slowmo", 0) == get_instance_id():
		get_tree().remove_meta(&"player_death_slowmo")
		Engine.time_scale = 1.0

func _exit_tree() -> void:
	_cancel_death_beat()

func on_boss_defeated() -> void :
	if forge.enabled: forge.award_victory()
	Engine.time_scale = 1.0
	clear_enemies()
	var stats: = _build_run_stats(true)
	game_over.emit(stats)

func _on_rest_requested() -> void :
	Engine.time_scale = 1.0
	_rest_pending = true
	if forge.enabled: _start_forge_settlement()
	call_deferred("_show_next_reward")

func _start_forge_settlement() -> void:
	if _forge_stage_seen >= spawner.stage: return
	_forge_stage_seen = spawner.stage
	_forge_collecting = true
	get_tree().paused = true
	MobileInput.clear_move()
	MobileInput.clear_dash()
	# Enemies may have deferred a coin spawn earlier in the same physics tick.
	call_deferred("_absorb_boss_drops")

func _absorb_boss_drops() -> void:
	if not _forge_collecting: return
	var previous_level: int = level_manager.level
	var flights := create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	var animated := 0
	var pickups := pickup_container.get_children()
	for drop in pickups:
		if drop.is_queued_for_deletion(): continue
		if drop is XP_COIN_SCRIPT or drop is HEALING_ORB_SCRIPT:
			if animated < 48:
				flights.tween_property(drop,"global_position",player.global_position,0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				animated += 1
			else:
				_collect_stage_drop(drop)
	if animated:
		await flights.finished
	else:
		flights.kill()
	if not _forge_collecting: return
	for drop in pickup_container.get_children():
		if not drop.is_queued_for_deletion(): _collect_stage_drop(drop)
	if level_manager.level == previous_level:
		# Grant one real level while retaining progress already earned toward the next one.
		level_manager.add_coin(level_manager.level_need_coin_number)
	forge.seal_stage()
	_forge_due = true
	_forge_collecting = false
	_show_next_reward()

func _collect_stage_drop(drop: Node) -> void:
	if drop is XP_COIN_SCRIPT: drop.credit_once()
	elif drop is HEALING_ORB_SCRIPT: drop.collect()

func _open_forge() -> void:
	if not is_instance_valid(forge_screen):
		forge_screen = preload("res://script/forge_screen.gd").new()
		add_child(forge_screen)
		forge_screen.finished.connect(_on_forge_finished)
	forge_screen.open_for(self)
	AudioManager.play_forge_bgm()

func _on_forge_finished() -> void:
	if not _forge_due: return
	if forge.settle_stage().is_empty():
		forge_screen.show()
		forge_screen.message = L10n.text("材料保存失败，请重新结算")
		forge_screen._build()
		return
	forge_screen.hide()
	_forge_due = false
	get_tree().paused = false
	if forge.training:
		get_tree().current_scene._on_game_end_ui_main_menu_pressed()
		return
	AudioManager.play_game_bgm(spawner.stage)
	_show_next_reward()

func _open_rest_hub() -> void :
	variety.clear_combat_effects()
	if player and player.has_method("full_heal"):
		player.full_heal()
	_ensure_rest_hub()
	rest_hub.open_hub()
	get_tree().paused = true

func _ensure_rest_hub() -> void:
	if rest_hub == null or not is_instance_valid(rest_hub):
		rest_hub = REST_HUB_SCENE.instantiate()
		rest_hub.reward_picked.connect(_on_rest_reward)
		rest_hub.next_stage_pressed.connect(_on_rest_next_stage)
		add_child(rest_hub)

func _on_rest_reward(reward_id: String) -> void :
	if player == null or rest_hub == null:
		return
	match reward_id:
		"max_hp":
			player.apply_rest_max_hp(rest_hub.MAX_HP_BONUS)
		"defense":
			player.apply_rest_defense(rest_hub.DEFENSE_BONUS)
		"move_speed":
			player.apply_rest_move_speed(rest_hub.MOVE_SPEED_BONUS)
		"cooldown":
			var scale: float = player.apply_rest_cooldown(rest_hub.COOLDOWN_SCALE)
			if gun_weapon and gun_weapon.has_method("apply_cooldown_scale"):
				gun_weapon.apply_cooldown_scale(scale)
		"regen_up", "lifesteal_up", "shield_up", "monster_necklace":
			_on_upgrade_selected(reward_id,0)

func _on_rest_next_stage() -> void :
	if rest_hub and rest_hub.has_method("close_hub"):
		rest_hub.close_hub()
	get_tree().paused = false
	Engine.time_scale = 1.0
	if spawner and spawner.has_method("begin_next_stage"):
		spawner.begin_next_stage()

func _on_stage_advanced(next_stage: int) -> void :
	player.clear_jade_shield()
	if forge.enabled: forge.begin_stage()
	variety.clear_combat_effects()
	Engine.time_scale = 1.0
	var bg: = get_node_or_null("InfiniteBackground")
	if bg != null and bg.has_method("apply_stage"):
		bg.apply_stage(next_stage)
	weather.apply_stage(next_stage)
	RunDiagnostics.mark("stage_enter", {"stage": next_stage})
	if AudioManager.has_method("play_game_bgm"):
		AudioManager.play_game_bgm(next_stage)

func _build_run_stats(victory: bool) -> Dictionary:
	var stage_num: = 1
	if spawner != null and "stage" in spawner:
		stage_num = int(spawner.stage)
	return {
		"minutes": spawner.minute, 
		"seconds": spawner.second, 
		"kills": spawner.enemy_killed_num, 
		"level": current_level, 
		"stage": stage_num, 
		"victory": victory,
		"forge_earned": forge.run_materials if forge.enabled and not forge.training else -1,
		"forge_bonus": forge.victory_materials,
		"difficulty": run_difficulty.index, 
		"trials": trials.results.duplicate(true)
	}

func clear_container(container: Node) -> void :
	for child in container.get_children():
		child.queue_free()

func clear_run_objects() -> void :
	player.clear_jade_shield()
	_idle_chains.clear()
	clear_container(pickup_container)
	clear_container(effect_container)

func _pickup_entered(node: Node) -> void :

	if node is XP_COIN_SCRIPT: _xp_actors.append(node)
	elif node is HEALING_ORB_SCRIPT: _healing_actors.append(node)

func _pickup_exited(node: Node) -> void :
	if node is XP_COIN_SCRIPT: _xp_actors.erase(node)
	elif node is HEALING_ORB_SCRIPT: _healing_actors.erase(node)

func _nearest_pickup(actors: Array[Node2D], at: Vector2, healing: bool = false) -> Node2D:
	var nearest: Node2D
	var distance: = INF
	var i: = actors.size() - 1
	while i >= 0:
		var actor: = actors[i]


		if actor.is_queued_for_deletion() or (healing and actor.collected):
			actors.remove_at(i)
			i -= 1
			continue
		var next: = actor.global_position.distance_squared_to(at)
		if next < distance:
			distance = next
			nearest = actor
		i -= 1
	return nearest

func acquire_chain_lightning() -> Node2D:
	if not is_inside_tree() or process_mode == Node.PROCESS_MODE_DISABLED: return null
	while not _idle_chains.is_empty():
		var cached: = _idle_chains.pop_back() as Node2D
		if is_instance_valid(cached) and not cached.is_queued_for_deletion():
			chains_reused += 1
			return cached
	var chain: = CHAIN_SCENE.instantiate() as Node2D
	chain.pool_owner = weakref(self)
	effect_container.add_child(chain)
	chains_created += 1
	return chain

func recycle_chain_lightning(chain: Node2D) -> void :
	if process_mode == Node.PROCESS_MODE_DISABLED or _idle_chains.size() >= MAX_IDLE_CHAINS:
		chain.queue_free()
	else:
		_idle_chains.append(chain)


func prepare_lighting_debug() -> void :
	prepare_blessing_debug()
	level_manager.level_need_coin_number = 240
	level_manager.coin_number = 80
	for _rank in 3:
		_on_upgrade_selected("gun_up")
		_on_upgrade_selected("drone_up")
	for i in 8:
		spawn_healing_orb(player.global_position + Vector2(-100 + i * 28, 95), 5)
	variety.upgrade("wind_emblem")
	variety.upgrade("echo_ember")
	for i in 24:
		_spawn_xp_coin_now(player.global_position + Vector2(-190 + i * 12, -95 + float(i % 3) * 12), 2)
	variety.notify(L10n.text("光影测试：观察光束、枪火与回血球；连续拾币会点亮经验条"))

func prepare_feedback_debug() -> void :
	prepare_lighting_debug()
	for _i in 5: _on_upgrade_selected("gun_up")
	for entry in CombatTargets._entries:
		if CombatTargets._live(entry, &"EnemyGroup") and is_ancestor_of(entry.actor) and "health" in entry.actor:
			entry.actor.health = 1000000000
	var fixture: = preload("res://script/feedback_playground.gd").new()
	fixture.name = "FeedbackPlayground"
	add_child(fixture)
	variety.notify(L10n.text("连拾金币点燃经验条；体验轻巧连射，点击下方可重播"))

func prepare_rush_comparison(mode: StringName) -> void:
	# Overrides are scoped to this practice boss.
	weather.stop()
	spawner.spawn_boss()
	if spawner._active_bosses.is_empty(): return
	var lizard: Node2D = spawner._active_bosses[0]
	lizard.rush_feedback.preview_style = [&"rush_a", &"rush_b", &"rush_c", &"rush_d"].find(mode) + 1
	lizard.global_position = player.global_position + Vector2(-245.0, -12.0)
	lizard.reset_physics_interpolation()
	lizard.rush_timer.start(1.25)

func prepare_first_boss_debug() -> void :
	player.apply_rest_max_hp(500)
	spawner.spawn_boss()
	if not spawner._active_bosses.is_empty():
		var boss: Node2D = spawner._active_bosses[0]
		boss.global_position = player.global_position
		boss.reset_physics_interpolation()
		boss.rush_timer.stop()
		boss.start_charge_attack()
	variety.notify(L10n.text("第一关 Boss 重合测试：Shift 冲刺脱离，观察下一轮冲刺"))

func prepare_blessing_debug() -> void :
	player.apply_rest_max_hp(500)
	player.player_health = player.max_player_health - 300
	spawner.timer.stop()
	spawner.get_node("Elite").stop()
	for i in 4: beast_powers.unlock(i)
	_spawn_xp_coin_now(player.global_position + Vector2(1200, 0), 4)
	spawn_healing_orb(player.global_position + Vector2(-1400, 100), 5)
	for offset in [Vector2(-120, -40), Vector2(110, -35), Vector2(90, 75)]:
		var target: Node = load("res://scenes/enemy_shell.tscn").instantiate()
		spawner.prepare_mob(target, load("res://resource/Enemy_1.tres"))
		target.add_to_group("EnemyGroup")
		target.health = 2000
		target.death_signal.connect(spawner.on_enemy_killed.bind(target))
		add_child(target)
		spawner.place_mob(target, player.global_position + offset)
		target.set_physics_process(false)
	variety.notify(L10n.text("点击左侧四个图标：体验祝福特效、音效与全图拾取"))

func prepare_summon_debug() -> void:
	prepare_knight_debug_fight()
	for id in preload("res://script/summon_stats.gd").IDS:
		for i in 7: _on_upgrade_selected(id)
	summons.request_board()

func prepare_knight_debug_fight() -> void :
	current_level = 5
	player.apply_level_growth(current_level)
	spawner.handle_level_up(current_level)
	level_manager.level = current_level
	level_manager.label.text = L10n.text("Level: 5 (Boss test)")
	_on_upgrade_selected("axe_up")
	_on_upgrade_selected("gun_up")
	_on_upgrade_selected("gun_up")
	player.apply_rest_max_hp(100.0)
	player.apply_rest_move_speed(20.0)
	player.full_heal()
	spawner.debug_start_stage2_boss()

func prepare_meteor_debug() -> void :
	weather.set_preview(1, 0.5)
	beast_powers.unlock(2)
	player.player_health = player.max_player_health - 50
	for i in 6:
		_spawn_xp_coin_now(player.global_position + Vector2(600 + i * 90, 180), 2)
	spawn_healing_orb(player.global_position + Vector2(-950, -120), 5)
	var center: Vector2 = player.global_position + Vector2(90, -35)
	meteors.start_shower(center)
	for i in 3: spawner.spawn(center + Vector2(i * 18 - 18, 8), false)

func prepare_weather_debug() -> void :
	player.max_player_health = 50000
	player.player_health = 50000
	player.health_bar.set_max_health(50000, 50000)
	weather.set_preview(0, 0.0)
	weather.enable_preview()

func spawn_necklace_orb(world_position: Vector2) -> Node2D:
	if player.monster_necklace_level <= 0 or player.player_health <= 0.0:
		return null
	return spawn_healing_orb(world_position + Vector2(0, -18), player.monster_necklace_heal_for(player.monster_necklace_level))

func spawn_healing_orb(world_position: Vector2, amount: float = 5.0) -> Node2D:
	if player.player_health <= 0 or amount <= 0 or process_mode == Node.PROCESS_MODE_DISABLED:
		return null
	var nearest: Node2D
	if _healing_actors.size() >= MAX_HEALING_ORBS:
		var candidate: = _nearest_pickup(_healing_actors, world_position, true)
		if _healing_actors.size() >= MAX_HEALING_ORBS: nearest = candidate
	if nearest != null:
		nearest.heal_amount += amount
		nearest.age = 0.0
		return nearest
	var orb: = HEALING_ORB_SCENE.instantiate() as Node2D

	orb.configure(amount, player)
	pickup_container.add_child(orb)
	orb.global_position = world_position
	return orb

func prepare_necklace_debug_run() -> void :
	_on_upgrade_selected("monster_necklace")

	player.player_health = maxf(1.0, player.max_player_health - 50.0)
	player.health_bar.set_health(player.player_health)
	level_manager.label.text = L10n.text("Level: 0 (Necklace test)")
	for offset in [Vector2(-90, -45), Vector2(90, -45), Vector2(0, 85)]:
		spawner.spawn(player.global_position + offset, false)

func prepare_lightning_debug_run() -> void :
	player.apply_level_growth(current_level)
	level_manager.level = current_level
	spawner.handle_level_up(current_level)
	_on_upgrade_selected("lightning_ring")
	beast_powers.unlock(1)
	level_manager.label.text = L10n.text("Level: 1 (Lightning test)")
	for offset in [Vector2(-130, 35), Vector2(70, -45), Vector2(140, 70), Vector2(-65, 105)]:
		spawner.spawn(player.global_position + offset, false)

func prepare_variety_debug() -> void :
	_on_upgrade_selected("wind_emblem")
	_on_upgrade_selected("echo_ember")
	variety._courier_left = 999
	variety.spawn_courier()
	variety.notify(L10n.text("已装备踏风徽记和汽油罐"))

func prepare_motion_vfx_debug() -> void:
	var sandbox := preload("res://script/motion_vfx_debug.gd").new()
	sandbox.name = "MotionVfxDebug"
	add_child(sandbox)

func prepare_hitstop_debug() -> void:
	var sandbox := preload("res://script/hitstop_debug.gd").new()
	sandbox.name = "MotionVfxDebug"
	add_child(sandbox)

func prepare_ink_surf_debug() -> void:
	variety.notify(L10n.text("彩墨冲浪：向右冲刺，掠过3处溅痕\n终点60伤害+击退 · 6秒冷却 · 无需选卡"))
	ink_surf.enable_debug_training()
	for offset in [Vector2(118,-22),Vector2(135,20),Vector2(160,-5)]:
		var actor: Node2D = load("res://scenes/enemy_shell.tscn").instantiate()
		spawner.prepare_mob(actor, load("res://resource/Enemy_1.tres"))
		actor.health = 240
		actor.add_to_group("EnemyGroup")
		actor.death_signal.connect(spawner.on_enemy_killed.bind(actor))
		add_child(actor)
		spawner.place_mob(actor, player.global_position+offset)

func prepare_tactical_enemy_debug() -> void:
	spawner.timer.stop()
	spawner.get_node("Elite").stop()
	spawner.set_process(false)
	variety._courier_left = 99999
	variety.notify(L10n.text("新怪物：刃螳扇形斩 / 回旋镖妖 / 孢子炮击\n红区锁定后走开；风、冰冻与击退可打断"))
	var data = [load("res://resource/BladeMantis.tres"),load("res://resource/BoomerangImp.tres"),load("res://resource/SporeBomber.tres")]
	var offsets = [Vector2(-82,30),Vector2(170,-65),Vector2(-170,-95)]
	for i in data.size():
		var actor: Node2D = spawner.enemy.instantiate()
		spawner.prepare_mob(actor, data[i])
		actor.health = 320*run_difficulty.health_scale
		actor.add_to_group("EnemyGroup")
		actor.death_signal.connect(spawner.on_enemy_killed.bind(actor))
		add_child(actor)
		spawner.place_mob(actor, player.global_position+offsets[i])

func _on_treasure_earned() -> void :

	_lottery_pending = true

	call_deferred("_show_next_reward")

func prepare_poison_debug(rank: int) -> void :
	for _i in clampi(rank, 1, 5): _on_upgrade_selected("poison_trail")
	variety.notify(L10n.text("剧毒踪迹 %d 级 · 移动留下毒雾\n%s") % [poison_trail.level, L10n.text("每秒 25 点伤害 · 移速降低 25%") if rank >= 5 else L10n.text("每秒 5 点伤害 · 5 级解锁减速")])
	for at in [Vector2(-100, 0), Vector2(100, 0), Vector2(0, 110)]:
		var actor: Node2D = load("res://scenes/enemy_shell.tscn").instantiate()
		spawner.prepare_mob(actor, load("res://resource/Enemy_1.tres"))
		actor.health = 150 * run_difficulty.health_scale
		actor.add_to_group("EnemyGroup")
		actor.death_signal.connect(spawner.on_enemy_killed.bind(actor))
		add_child(actor)
		spawner.place_mob(actor, player.global_position + at)

func prepare_critical_debug(rank: int) -> void:
	for _i in clampi(rank, 1, 5): _on_upgrade_selected("critical_glasses")
	_on_upgrade_selected("gun_up")
	variety.notify(L10n.text("暴击眼镜 %d 级 · 暴击率 %d%%\n大号金色伤害字与 ! 表示暴击") % [player.critical_glasses_level, roundi(player.CRITICAL_GLASSES.chance_for(player.critical_glasses_level) * 100.0)])
	for offset in [Vector2(95, -28), Vector2(125, 22), Vector2(-100, -45)]:
		var actor: Node2D = load("res://scenes/enemy_shell.tscn").instantiate()
		spawner.prepare_mob(actor, load("res://resource/Enemy_1.tres"))
		actor.health = 600.0 * run_difficulty.health_scale
		actor.add_to_group("EnemyGroup")
		actor.death_signal.connect(spawner.on_enemy_killed.bind(actor))
		add_child(actor)
		spawner.place_mob(actor, player.global_position + offset)

func prepare_fan_status_debug() -> void:
	prepare_control_debug(&"fan5")
	_on_upgrade_selected("molotov_up")
	_on_upgrade_selected("poison_trail")
	var targets: Array[Node2D] = CombatTargets.in_radius(player.global_position, 240.0 * 240.0, self)
	for actor in targets:
		if actor.has_method("apply_burn"): actor.apply_burn({"burn_stacks": 3, "burn_dps": 4.0})
	if not targets.is_empty():
		poison_trail._clouds[0].at = targets[0].global_position
		poison_trail._clouds[0].left = poison_trail.CLOUD_LIFE
		poison_trail._scan(0.0)
	variety.notify(L10n.text("芭蕉扇5级 + 汽油瓶 / 剧毒\n异常追加一跳 · 顺风点燃最多3名敌人"))

func prepare_control_debug(mode: StringName) -> void:
	var rank := 5 if mode in [&"fan5", &"black_hole5", &"control_cards"] else 1
	var ids: Array[String] = []
	if mode in [&"fan", &"fan5", &"control_cards"]: ids.append("banana_fan")
	if mode in [&"black_hole", &"black_hole5", &"control_cards"]: ids.append("black_hole")
	if mode == &"control_cards": ids.append("thorn_whip")
	for id in ids:
		for _i in rank: _on_upgrade_selected(id)
	variety.notify(L10n.text("控场卡片 %d 级\n芭蕉扇沿移动方向吹风 · 黑洞自动聚怪") % rank)
	_spawn_control_targets()

func prepare_ghost_dash_debug() -> void:
	hand_weapon.start_unequipped()
	circle_weapon.start_unequipped()
	equipment_panel.reset_equipment(false)
	for i in 3: _on_upgrade_selected("ghost_dash")
	_spawn_control_targets([Vector2(42, -3), Vector2(92, 7), Vector2(139, -5), Vector2(-71, -40), Vector2(95, 61)])

func prepare_blood_vortex_debug() -> void:
	hand_weapon.start_unequipped()
	circle_weapon.start_unequipped()
	equipment_panel.reset_equipment(false)
	for i in 3: _on_upgrade_selected("blood_vortex")
	_spawn_control_targets([Vector2(77, 0), Vector2(122, -51), Vector2(140, 41), Vector2(84, 65), Vector2(192, 68)])

func prepare_fist_practice(mode: String) -> void:
	hand_weapon.start_unequipped()
	circle_weapon.start_unequipped()
	equipment_panel.reset_equipment(false)
	for id in DRAGON_FISTS.FISTS:
		if mode == "dragon" or mode == id:
			for i in 3: _on_upgrade_selected(id)
	if mode == "dragon": _on_upgrade_selected("dragon_amp")
	# The first training group lasts into the opening flurry. A second wave
	# approaches from the other side while the normal spawn director runs.
	_spawn_control_targets([Vector2(57,0),Vector2(85,-22),Vector2(91,20),
		Vector2(134,3),Vector2(-142,-20),Vector2(-175,6),Vector2(-190,32),
		Vector2(218,-66),Vector2(277,-50)], 290 if mode == "dragon" else 115, 0.74)

func prepare_melee_practice(id: String) -> void:
	if id not in MELEE_WEAPONS.IDS: return
	hand_weapon.start_unequipped()
	circle_weapon.start_unequipped()
	equipment_panel.reset_equipment(false)
	for i in 3: _on_upgrade_selected(id)
	# Put each weapon's special hit in reach before the regular waves arrive.
	match id:
		"twin_fangs":
			_spawn_control_targets([Vector2(64,0), Vector2(45,52), Vector2(52,-44),
				Vector2(-84,-32), Vector2(-90,54), Vector2(-165,80), Vector2(72,-170)], 88, 0.72)
		"star_maul":
			_spawn_control_targets([Vector2(79,0), Vector2(95,37), Vector2(92,-42), Vector2(124,-8),
				Vector2(158,44), Vector2(-166,-44), Vector2(161,-75)], 155, 0.85)
		"cloud_pike":
			_spawn_control_targets([Vector2(76,0), Vector2(114,5), Vector2(151,-3), Vector2(186,4),
				Vector2(224,-5), Vector2(266,0), Vector2(-80,165)], 90)



func prepare_crimson_debug(mode: StringName) -> void:
	hand_weapon.start_unequipped()
	circle_weapon.start_unequipped()
	equipment_panel.reset_equipment(false)
	forge.begin(self, true)
	for id in DRAW_SLASH.COMBOS.CRIMSON_MEMBERS:
		if mode == &"slash" and id != "draw_slash": continue
		var ranks := 5 if mode == &"crimson" else 1
		if mode == &"slash_max" and id == "draw_slash": ranks = 18
		for i in ranks: forge.add_card(id)

	draw_slash._cooldown = 0.55
	ice_wave._cooldown = 2.65 if mode == &"slash_max" else 1.02
	blood_vortex._cooldown = 3.15 if mode == &"slash_max" else 1.78
	_spawn_control_targets([Vector2(68, 0), Vector2(112, 4), Vector2(153, -17),
		Vector2(202, 28), Vector2(239, -42), Vector2(-77, 31), Vector2(-156, -92),
		Vector2(45, -145), Vector2(-223, 140), Vector2(-40, 217), Vector2(272, 89)],
		7200 if mode == &"slash_max" else (380 if mode == &"slash" else 2100), 0.42)

func prepare_draw_slash_debug() -> void:
	hand_weapon.start_unequipped()
	circle_weapon.start_unequipped()
	equipment_panel.reset_equipment(false)
	for i in 3: _on_upgrade_selected("draw_slash")
	_spawn_control_targets([Vector2(-71, -38), Vector2(24, -91), Vector2(89, 24), Vector2(-18, 81), Vector2(147, 57)])

func prepare_ice_wave_debug() -> void:
	hand_weapon.start_unequipped()
	circle_weapon.start_unequipped()
	equipment_panel.reset_equipment(false)
	for i in 3: _on_upgrade_selected("ice_wave")
	_spawn_control_targets()

func prepare_wildfire_debug() -> void:
	hand_weapon.start_unequipped()
	circle_weapon.start_unequipped()
	equipment_panel.reset_equipment(false)
	for id in EQUIPMENT_COMBOS.WILDFIRE_MEMBERS:
		for i in 3: _on_upgrade_selected(id)
	# A burning front row, then two unlit rows. Only normal status damage
	# can set off the chain. Leave time to see the first tick before the gust.
	banana_fan._cooldown = 1.55
	molotov_controller.throw_timer = 1.8
	_spawn_control_targets([Vector2(89, 0), Vector2(95,-30), Vector2(95,30)], 18, 0.15)
	for actor in CombatTargets.in_radius(player.global_position, 105.0 * 105.0, self):
		if actor.has_method("apply_burn"):
			actor.apply_burn({"burn_stacks": 4, "burn_dps": molotov_controller.get_burn_dps()})
	_spawn_control_targets([Vector2(145,0),Vector2(148,-36),Vector2(148,36),
		Vector2(199,-16),Vector2(199,24),Vector2(219,56),Vector2(220,-56)], 35, 0.18)
	variety.notify(L10n.text("星火燎原 · 顺风传火，灼烧击杀引爆"))

func prepare_five_whips_debug() -> void:
	hand_weapon.start_unequipped()
	circle_weapon.start_unequipped()
	equipment_panel.reset_equipment(false)
	for id in EQUIPMENT_COMBOS.WHIP_MEMBERS:
		for i in 3: _on_upgrade_selected(id)
	weather.set_hazard(weather.Hazard.ELECTRIC)
	var grid: Node = weather.electric_grid
	grid.practice_zone(player.global_position)
	arcane_weapons.cooldowns.lightning_whip = 1.0
	_spawn_control_targets([Vector2(83,0),Vector2(126,-29),Vector2(145,19),Vector2(175,-5),
		Vector2(202,36),Vector2(222,-42),Vector2(248,19)], 850, 0.36)
	variety.notify(L10n.text("电网充能 · 滚动禁锢 · 召唤五连鞭"))

func prepare_light_thorn_debug() -> void:
	hand_weapon.start_unequipped()
	circle_weapon.start_unequipped()
	equipment_panel.reset_equipment(false)
	for i in 3: _on_upgrade_selected("light_thorn")
	_spawn_control_targets()

func _spawn_control_targets(offsets := [Vector2(95, -28), Vector2(125, 22), Vector2(165, 0), Vector2(-100, -45), Vector2(65, 105)], hp := 240.0, pace := 1.0) -> void:
	for offset in offsets:
		var actor: Node2D = load("res://scenes/enemy_shell.tscn").instantiate()
		spawner.prepare_mob(actor, load("res://resource/Enemy_1.tres"))
		actor.health = hp * run_difficulty.health_scale
		actor.speed *= pace
		actor.add_to_group("EnemyGroup")
		actor.death_signal.connect(spawner.on_enemy_killed.bind(actor))
		add_child(actor)
		spawner.place_mob(actor, player.global_position + offset)

func prepare_bomb_debug(mode: StringName) -> void:
	var rank := 5 if mode in [&"bomb5", &"arsenal"] else 1
	for _i in rank: _on_upgrade_selected("bomb")
	if mode == &"arsenal":
		_on_upgrade_selected("gun_up")
		_on_upgrade_selected("drone_up")
	player.apply_rest_max_hp(250)
	player.full_heal()
	variety.notify(L10n.text("炸弹 %d 级 · 自动抛投、范围爆破与击飞\n%s") % [rank, L10n.text("军械组合：每3秒获得1秒无敌") if mode == &"arsenal" else L10n.text("集齐无人机 + 枪支 + 炸弹可激活军械护盾")])
	for offset in [Vector2(125, -28), Vector2(145, 24), Vector2(175, 0), Vector2(-145, -35), Vector2(85, 130)]:
		var actor: Node2D = load("res://scenes/enemy_shell.tscn").instantiate()
		spawner.prepare_mob(actor, load("res://resource/Enemy_1.tres"))
		actor.health = 400.0 * run_difficulty.health_scale
		actor.add_to_group("EnemyGroup")
		actor.death_signal.connect(spawner.on_enemy_killed.bind(actor))
		add_child(actor)
		spawner.place_mob(actor, player.global_position + offset)

func prepare_growth_debug(both: bool = false) -> void:
	for id in EQUIPMENT_COMBOS.GROWTH_MEMBERS: _on_upgrade_selected(id)
	if both:
		for id in EQUIPMENT_COMBOS.ARSENAL_MEMBERS: _on_upgrade_selected(id)
	player.player_health = player.max_player_health - 60.0
	player.health_bar.set_health(player.player_health)
	variety.notify(L10n.text("生机组合：经验+30%% · 移速/回复+20%%\n%s") % (L10n.text("两组图标已激活：荧光绿 / 金色同步流光") if both else L10n.text("右侧拾取、移速、回复图标：荧光绿同步流光")))

func _show_next_reward() -> void :
	if reversal.busy() or reversal.wager.active(): return
	if _forge_collecting or (forge_screen and forge_screen.visible): return
	if _death_presented or player.player_health <= 0.0 or process_mode == Node.PROCESS_MODE_DISABLED:
		return
	if trials.blocks_rewards():
		return
	if beast_powers._pending_reward >= 0:
		return
	if pause_menu.visible or (is_instance_valid(treasure_lottery) and treasure_lottery.visible) or (is_instance_valid(rest_hub) and rest_hub.visible):
		return
	if _forge_due:
		if _level_reward_queue.is_empty():
			_open_forge()
		else:
			_level_reward_queue.pop_front()
			pause_menu.show_upgrade_options()
		return
	if _lottery_pending:
		_lottery_pending = false
		if not is_instance_valid(treasure_lottery):
			treasure_lottery = TREASURE_LOTTERY.new()
			treasure_lottery.reward_claimed.connect(_on_treasure_batch_claimed)
			add_child(treasure_lottery)
		treasure_lottery.open_lottery(pause_menu.available_upgrades(), equipment_panel, forge.enabled)
	elif _blessing_pending >= 0:
		var defeated_stage: = _blessing_pending
		_blessing_pending = -1
		beast_powers.open_reward(defeated_stage, defeated_stage == spawner.FINAL_STAGE and not SPEED_TRIAL_ENABLED)
	elif not _level_reward_queue.is_empty():
		_level_reward_queue.pop_front()
		pause_menu.show_upgrade_options()
	elif not _trial_pending.is_empty():
		var trial_kind: = _trial_pending
		_trial_pending = ""
		trials.begin(trial_kind)
	elif _rest_pending:
		_rest_pending = false
		_open_rest_hub()

func _on_treasure_claimed(upgrade_id: String, levels: int) -> void:
	# Single-card practice presets also settle through the same batch path.
	var ids: Array[String] = []
	for _i in levels: ids.append(upgrade_id)
	_on_treasure_batch_claimed(ids)

func _on_treasure_batch_claimed(ids: Array[String]) -> void:
	for id in ids:
		_on_upgrade_selected(id, 0)
	# Even an empty chest releases the guardian gate and queued rewards once.
	spawner.complete_treasure_reward()
	get_tree().paused = false
	call_deferred("_show_next_reward")

func prepare_treasure_debug_run() -> void :
	current_level = 6
	player.apply_level_growth(current_level)
	spawner.handle_level_up(current_level)
	level_manager.level = current_level
	level_manager.label.text = L10n.text("Level: 6 (Treasure test)")
	_on_upgrade_selected("axe_up")
	_on_upgrade_selected("gun_up")
	_on_upgrade_selected("gun_up")
	player.full_heal()
	spawner.debug_start_treasure_guardian()

func _on_beast_defeated(stage_num: int) -> void :
	variety.clear_combat_effects()
	_blessing_pending = stage_num
	if forge.enabled: _start_forge_settlement()
	call_deferred("_show_next_reward")

func _on_blessing_claimed(stage_num: int, settle: bool) -> void :
	get_tree().paused = false
	if stage_num == 4 and not trials.results.has("power"):
		_trial_pending = "power"
		call_deferred("_show_next_reward")
	elif stage_num == 6 and SPEED_TRIAL_ENABLED and not trials.results.has("speed"):
		_trial_pending = "speed"
		call_deferred("_show_next_reward")
	elif settle:
		on_boss_defeated()
	elif stage_num == spawner.FINAL_STAGE:
		spawner.begin_free_trial()
		beast_powers.finish_button.show()
		call_deferred("_show_next_reward")
	else:
		_rest_pending = true
		call_deferred("_show_next_reward")

const REVERSAL_BUILDS := [&"reversal_1",&"reversal_2",&"reversal_3",&"reversal_4",&"reversal_5",&"reversal_6"]

func prepare_reversal_sparring(stage_num: int, rule := preload("res://script/fate_symbols.gd").SWAP) -> void:
	# A fixed practice build per chapter, never the campaign wallet or random draw.
	current_level = 2 + stage_num*2
	player.apply_level_growth(current_level)
	spawner.handle_level_up(current_level)
	level_manager.level = current_level
	level_manager.level_need_coin_number = level_manager.get_need_exp(current_level)
	level_manager.label.text = L10n.text("等级 %d") % current_level
	var kit := {"gun_up":mini(3,stage_num), "pickup_up":1, "axe_up":1, "speed_up":1}
	if stage_num >= 2: kit["drone_up"] = 1
	if stage_num >= 3: kit["lightning_whip"] = stage_num-2
	if stage_num >= 4: kit["critical_glasses"] = 2
	for id in kit:
		for i in kit[id]: _on_upgrade_selected(id,0)
	player.full_heal()
	spawner.stage = stage_num
	spawner._ensure_stage_theme()
	spawner._refresh_stage_label()
	spawner.stage_advanced.emit(stage_num)
	weather.stop()
	reversal.practice = true
	reversal.practice_rule = rule
	spawner.boss_show_up()

const GUARDIAN_BUILDS := [&"guardian_3",&"guardian_4",&"guardian_5",&"guardian_6"]
const GUARDIAN_KIT := {"pickup_up":1,"gun_up":3,"drone_up":2,"speed_up":1,"critical_glasses":3}
const PRACTICE_SETS := [
	["light_thorn","thorn_whip","lightning_whip"],
	preload("res://script/summon_stats.gd").IDS,
	EQUIPMENT_COMBOS.WILDFIRE_MEMBERS,
]

func prepare_guardian_sparring(stage_num: int, kit := 0) -> void:
	current_level = 15
	player.apply_level_growth(current_level)
	spawner.handle_level_up(current_level)
	level_manager.level = current_level
	level_manager.level_need_coin_number = level_manager.get_need_exp(current_level)
	level_manager.label.text = L10n.text("Level: %d (Guardian test)") % current_level
	for id in GUARDIAN_KIT:
		for i in GUARDIAN_KIT[id]: _on_upgrade_selected(id,0)
	for id in PRACTICE_SETS[kit]:
		for i in 3: _on_upgrade_selected(id,0)
	for i in stage_num-3: beast_powers.unlock(i)
	player.full_heal()
	spawner.preview_counter(stage_num)
	spawner.debug_start_beast(stage_num)
	weather.stop()
	if kit == 1: summons.request_board()

func prepare_beast_debug(stage_num: int) -> void :
	current_level = 6 + (stage_num - 3) * 2
	player.apply_level_growth(current_level)
	spawner.handle_level_up(current_level)
	level_manager.level = current_level
	level_manager.label.text = L10n.text("Level: %d (Guardian test)") % current_level
	_on_upgrade_selected("axe_up")
	for _i in 3 + (stage_num - 3):
		_on_upgrade_selected("gun_up")
	player.apply_rest_max_hp(100 + (stage_num - 3) * 80)
	player.full_heal()
	for i in stage_num - 3:
		beast_powers.unlock(i)
	spawner.debug_start_beast(stage_num)

func _on_trial_completed(kind: String, _passed: bool, settle: bool) -> void :
	var following: String = trials.next_trial(kind)
	if kind == "power":
		_rest_pending = true
		call_deferred("_show_next_reward")
	elif not following.is_empty():
		_trial_pending = following
		call_deferred("_show_next_reward")
	elif settle:
		on_boss_defeated()
	else:
		spawner.begin_free_trial()
		beast_powers.finish_button.show()
		call_deferred("_show_next_reward")

# Menu shortcuts and practice links use the campaign forge math
# and a practice wallet, with a fresh hero and real damage in every preset.
const BALANCE_BUILDS := {
	&"balance_random": {},
	&"balance_demon": {},
	&"balance_drone": {"drone_up":9, "critical_glasses":9},
	&"balance_mid": {"drone_up":6, "critical_glasses":6},
	&"balance_gun": {"gun_up":9, "critical_glasses":9},
	&"balance_mixed": {"gun_up":6, "drone_up":3, "bomb":3, "critical_glasses":3, "draw_slash":3},
	&"balance_sword": {"ice_wave":3, "draw_slash":6, "ghost_dash":3, "blood_vortex":3, "critical_glasses":3},
}

func prepare_balance_duel(mode: StringName,duel_seed: int = -1) -> void:
	var random_kit := mode in [&"balance_random", &"balance_demon"]
	current_level = 27 if random_kit else 20
	player.apply_level_growth(current_level)
	level_manager.level = current_level
	spawner.handle_level_up(current_level)
	level_manager.label.text = L10n.text("Level: %d (Trial test)") % current_level
	_on_upgrade_selected("pickup_up", 0)
	if random_kit:
		_ensure_rest_hub()
		preload("res://shuo/practice_27.gd").equip(self,duel_seed if duel_seed>=0 else randi())
	var build: Dictionary = BALANCE_BUILDS[mode]
	for id in build:
		for i in int(build[id]): _on_upgrade_selected(id)
	player.full_heal()
	_open_trial_practice("demon" if mode == &"balance_demon" else "shuo", 6)

func prepare_trial_debug(kind: String) -> void :
	var stage_num: = 4 if kind == "power" else 6
	current_level = 8 if kind == "power" else 12
	player.apply_level_growth(current_level)
	level_manager.level = current_level
	spawner.handle_level_up(current_level)
	level_manager.label.text = L10n.text("Level: %d (Trial test)") % current_level
	_on_upgrade_selected("axe_up")
	for _i in (4 if kind == "power" else 6):
		_on_upgrade_selected("gun_up")
	if kind == "shuo":
		# These cards only seed the practice button, never a surviving campaign.
		for id in ["left_fist","right_fist","speed_up"]: _on_upgrade_selected(id)
	player.apply_rest_max_hp(180 if kind == "power" else 300)
	player.full_heal()
	for i in (2 if kind == "power" else 4):
		beast_powers.unlock(i)
	_open_trial_practice(kind, stage_num)

func _open_trial_practice(kind: String, stage_num: int) -> void:
	spawner._clear_minions()
	spawner.stage = stage_num
	spawner._ensure_stage_theme()
	spawner._bosses_cleared[stage_num] = true
	spawner._rest_open = true
	spawner.timer.stop()
	spawner.get_node("Elite").stop()
	spawner._refresh_stage_label()
	spawner.stage_advanced.emit(stage_num)
	_trial_pending = kind
	_show_next_reward()

func prepare_relic_debug() -> void:
	for id in RELIC_WEAPONS.IDS: _on_upgrade_selected(id)
	player.apply_rest_max_hp(500)
	player.full_heal()
	variety.notify(L10n.text("三武器1级 · 飞刀自动瞄准 / 十字往返 / 圣水净化\n正常刷怪练习 · 升级卡可继续强化到5级"))

func prepare_arcane_debug() -> void:
	for id in ARCANE_WEAPONS.IDS: _on_upgrade_selected(id)
	for id in ["silver_knife","holy_water"]: _on_upgrade_selected(id)
	player.apply_rest_max_hp(500)
	player.full_heal()
	variety.notify(L10n.text("四种武器 + 自动飞刀 / 圣水伤害表现\n闪电麻痹 · 荆棘滚动禁锢 · 符文反弹 · 法阵脉冲"))

func prepare_star_chain_debug() -> void:
	player.max_player_health += 500
	player.player_health = player.max_player_health
	player.health_bar.set_max_health(player.max_player_health, player.player_health)
	for i in 18:
		spawn_xp_coin(player.global_position + Vector2.from_angle(TAU*i/18)*110, 2)
	star_chain.enable_debug()
	star_chain.start_route()

func prepare_surface_debug(kind: int) -> void:
	prepare_weather_debug()
	weather.set_preview(kind,0)
	for i in 3:
		_on_upgrade_selected("banana_fan")
		_on_upgrade_selected("black_hole")
	variety.notify(L10n.text("阵风会推偏普通移动") if kind==4 else L10n.text("冰面有惯性：松开后滑行，反向输入刹车\n位移 +30%；红尖刺伤玩家12 / 怪物36，每秒一次"))

func refresh_language() -> void:
	# Presentation-only refresh, including currently paused reward screens.
	pause_menu.refresh_language()
	level_manager.label.text=L10n.text("等级 %d")%level_manager.level
	spawner._stage_label.text=L10n.text("STAGE %d")%spawner.stage
	weather._caption_stamp=-1
	weather._caption.text=L10n.text(weather.NAMES[weather.current_weather])+" · "+weather.time_name()+" · "+L10n.text(weather.HAZARD_NAMES[weather.hazard_kind])
	beast_powers.refresh_language()
	counter_ui.refresh_language()
	equipment_panel.refresh_language()
	if is_instance_valid(rest_hub) and rest_hub.visible:
		rest_hub._refresh_reward_numbers()
		rest_hub._refresh_selection()
	trials.refresh_language()
	if is_instance_valid(treasure_lottery):treasure_lottery.refresh_language()
	for boss in spawner._active_bosses:
		if is_instance_valid(boss) and boss.has_method("refresh_language"):boss.refresh_language()
