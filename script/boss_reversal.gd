extends Node


enum Mode {OFF, SPIN, DUEL, WON, LOST, PICK, SWAP, FORGE, LUCK}
const EXCHANGE := preload("res://script/soul_exchange.gd")
const WHEEL := preload("res://script/reversal_coin.gd")
const REWARD := preload("res://script/reversal_reward.gd")
const HUD := preload("res://script/reversal_controls.gd")
const SPEED := [176.0, 186.0, 150.0, 203.0, 192.0, 142.0]
const COOLDOWNS := [[1.24,3.9],[1.65,3.5],[1.72,3.3],[1.55,3.0],[1.95,2.2],[1.85,3.2]]
var mode := Mode.OFF
var stage := 0
var practice := false
var rng := RandomNumberGenerator.new()
var hero := preload("res://script/reversal_hero.gd").new()
var pilot: Node2D
var reel: CanvasLayer
var exchange: CanvasLayer
var reward: CanvasLayer
var ui: CanvasLayer
var _entry: Dictionary
var _buttons: Node
var _show_controls := false
const RULE := preload("res://script/fate_symbols.gd")
var blessing := preload("res://script/fate_blessing.gd").new()
var wager := preload("res://script/wager.gd").new()
var current_rule := -1
var practice_rule := RULE.SWAP
var _slot := -1
var _buffer := 0.0
var cooldown := [0.0,0.0]
var _beat := 0.0
var guard_left := 0.0
var guarded: Node2D
const BREAKOUT := 1.75
var _suspended := false
var _look := Vector2.ZERO
@onready var game := get_parent()

func _ready() -> void:
	add_child(blessing)
	add_child(wager)
	wager.finished.connect(_fused)
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -10
	# Read keyboard/touch requests before either side's movement.
	process_physics_priority = -10
	set_process(false)
	set_physics_process(false)

func busy() -> bool: return mode != Mode.OFF
func flipping() -> bool: return mode in [Mode.SPIN, Mode.SWAP, Mode.FORGE, Mode.LUCK]
func fighting() -> bool: return mode == Mode.DUEL

func choices(value: int) -> Array:
	var deck := [RULE.SWAP, RULE.TIME]
	if wager.eligible(game): deck.append(RULE.ALL_IN)
	if blessing.RAGNAROK.eligible(game): deck.append(RULE.RAGNAROK)
	deck.append(RULE.MUTUAL)
	if value >= 3 and value <= 6:
		deck.append_array([RULE.SUMMON, RULE.ELEMENT, RULE.CONTROL, RULE.DISTANCE])
	# Interleave rewards around the rim. Every eligible sector gets one entry.
	var rewards := RULE.REWARDS.duplicate()
	if not blessing.orange.eligible(game): rewards.erase(RULE.ORANGE)
	if blessing.speed_steps() <= 0: rewards.erase(RULE.SPEED)
	var result := []
	var count := maxi(deck.size(), rewards.size())
	for i in count:
		if i < deck.size(): result.append(deck[i])
		if i < rewards.size(): result.append(rewards[i])
	return result

func spin(value: int) -> void:
	if busy() or game.spawner._run_closed or game._death_presented or game.player.player_health <= 0: return
	stage = value
	mode = Mode.SPIN
	var deck := choices(stage)
	# Both members of a pair share this single draw.
	current_rule = practice_rule if practice and practice_rule in deck else deck[rng.randi_range(0, deck.size() - 1)]
	if current_rule == RULE.ELEMENT: game.counters.immunity = rng.randi_range(0, 2)
	_buttons = get_tree().get_first_node_in_group(&"run_touch_controls")
	_show_controls = is_instance_valid(_buttons) and _buttons.visible
	_mute_touch()
	get_tree().paused = true
	reel = WHEEL.new()
	add_child(reel)
	reel.landed.connect(_landed, CONNECT_ONE_SHOT)
	reel.play(stage, current_rule, game.counters.immunity, deck)

func suspend(value: bool) -> void:
	_suspended = value
	wager.suspended = value
	if value:
		_slot = -1
		_buffer = 0.0
	if is_instance_valid(reel): reel.suspended = value
	if is_instance_valid(exchange): exchange.suspended = value
	if is_instance_valid(reward): reward.suspended = value
	if is_instance_valid(ui): ui.release_inputs()

func _mute_touch() -> void:
	if is_instance_valid(_buttons): _buttons.hide_controls()
	MobileInput.clear_move()
	MobileInput.clear_dash()

func _resume_touch() -> void:
	if is_instance_valid(_buttons):
		_buttons.dash_button.visible = not fighting()
		if _show_controls: _buttons.show_controls()

func _landed() -> void:
	if mode != Mode.SPIN: return
	reel.queue_free()
	reel = null
	if not _encounter_live():
		cancel()
		return
	if current_rule == RULE.LUCK:
		# Settle through the normal rest/guardian gate without spawning a boss,
		# counting a fake kill, or triggering kill-dependent drops.
		mode = Mode.LUCK
		if not game.spawner.clear_lucky_stage():
			cancel()
			return
		blessing.begin(RULE.LUCK)
		game.level_manager.grant_bonus_levels(blessing.LUCK_LEVELS)
		_beat = blessing.LUCK_TIME
		set_process(true)
		return
	if current_rule == RULE.ALL_IN:
		mode = Mode.FORGE
		wager.open(game)
		return
	if current_rule == RULE.SWAP:
		# Keep the spawn gate and the world pause held through the entire cut.
		mode = Mode.SWAP
		game.counter_ui.clear()
		exchange = EXCHANGE.new()
		add_child(exchange)
		exchange.finished.connect(_swapped.bind(exchange), CONNECT_ONE_SHOT)
		exchange.play(stage, game.player.animated_sprite_2d.sprite_frames)
		return
	_enter_battle()

func _fused() -> void:
	if mode == Mode.FORGE: _enter_battle()

func _encounter_live() -> bool:
	return not game.spawner._run_closed and game.spawner.stage == stage and not game._death_presented

func _swapped(view: CanvasLayer) -> void:
	if mode != Mode.SWAP or view != exchange: return
	exchange.queue_free()
	exchange = null
	_enter_battle()

func _enter_battle() -> void:
	if not _encounter_live():
		cancel()
		return
	mode = Mode.DUEL if current_rule == RULE.SWAP else Mode.OFF
	game.spawner.spawn_boss(current_rule)
	if fighting(): _take_over()
	_resume_touch()
	get_tree().paused = false
	if not fighting(): game.call_deferred("_show_next_reward")

func _take_over() -> void:
	var p: Node = game.player
	var camera: Camera2D = p.get_node("Camera2D")
	_entry = {"hp":p.player_health, "max":p.max_player_health, "shield":p.shield,
		"grace":p._shield_grace_left, "zoom":camera.zoom, "powers":game.beast_powers._canvas.visible}
	game.beast_powers._canvas.hide()
	# Hitting the AI should never turn the human's screen red.
	game.damage_flash.reset()
	p.health_damaged.disconnect(game.damage_flash.flash)
	# Starting a reversal at 1 HP must not turn it into a free kill. Restore
	# the real HP and shield before awarding the extra rank or any boss loot.
	p.player_health = p.max_player_health
	p.health_bar.set_health(p.player_health)
	p.hurt_lock = 0.0
	p.reversal = self
	hero.setup(game)
	pilot = game.spawner._active_bosses[0]
	for b in game.spawner._active_bosses:
		b.reversal = self
		b.rush_timer.stop()
	_look = pilot.global_position
	camera.zoom *= 0.79
	cooldown = [0.0,0.0]
	_slot = -1
	_buffer = 0
	ui = HUD.new()
	add_child(ui)
	ui.bind(self)
	set_physics_process(true)

func health_factor(difficulty: float) -> float:
	# The difficulty setting still favors the human on Easy. Give the
	# tide guardian room to miss a return wave against the hero's roll.
	return (1.0 + 0.4*(1.0-difficulty)) * (1.16 if stage == 3 else 1.0)

func camera_shift() -> Vector2:
	var to_hero: Vector2 = game.player.global_position - _look
	return to_hero.limit_length(206.0)*0.44 - to_hero

func request(slot: int) -> void:
	if not fighting() or get_tree().paused or slot < 0 or slot > 1: return
	_slot = slot
	_buffer = 0.38

func _physics_process(delta: float) -> void:
	if get_tree().paused or not fighting(): return
	guard_left = maxf(0.0,guard_left-delta)
	_look = _look.lerp(pilot.global_position,1.0-exp(-delta*20.0))
	for i in 2: cooldown[i] = maxf(0.0,cooldown[i]-delta)
	_buffer -= delta
	if _buffer <= 0: _slot = -1
	if _slot < 0:
		if ui.held(1) and cooldown[1] <= 0: request(1)
		elif ui.held(0) and cooldown[0] <= 0: request(0)

	# E doubles as an escape. Commit the command and its cooldown together,
	# prior to the body's stun tick. Never interrupt a live attack or phase.
	if _slot == 1 and cooldown[1] <= 0:
		var b := _wing_for(1)
		var held: bool = b.electric_stun_left > 0 or b.whip_root_left > 0 or b.terrain_impulse.left > 0 or b.ghost_bound or b.blade_ice != null or b.summon_grip != null or is_instance_valid(b.blood_vortex_source)
		if not held: return
		match stage:
			1:
				if b.charge_state not in [b.ChargeState.WAIT,b.ChargeState.RECOVER]: return
				b.charge_state = b.ChargeState.WAIT
			2:
				if b.attack_state not in [b.AttackState.APPROACH,b.AttackState.RECOVER]: return
			_:
				if b.state not in [b.State.APPROACH,b.State.RECOVER]: return
		command(b)

func braced(body: Node2D) -> bool:
	return guard_left > 0 and body == guarded

func _wing_for(slot: int) -> Node2D:
	if stage == 5:
		for b in game.spawner._active_bosses:
			if not b.is_dying and b.role == slot: return b
	return pilot

func command(b: Node2D) -> void:
	if not fighting(): return
	# Only called from a free approach state AFTER control timers. Both
	# falcons receive commands. A cast transfers the stick to its caster.
	if _slot >= 0 and cooldown[_slot] <= 0 and _wing_for(_slot) == b:
		var order := _slot
		_slot = -1
		cooldown[order] = COOLDOWNS[stage-1][order]
		pilot = b
		if order == 1:
			b._reset_control_guard()
			guard_left = BREAKOUT
			guarded = b
		b.velocity = Vector2.ZERO
		match stage:
			1:
				b.start_charge_attack()
				b._combo_left = order
			2:
				if order == 0: b._begin_slash()
				else: b._begin_dash()
			5:
				b._wind_move(order == 1,false)
			_:
				b.pattern_index = 1 if order == 0 else 2
				b.begin_attack()
		return
	if b != pilot:
		b._move_in_role()
		return
	walk(b)

func walk(b: Node2D, scale := 1.0) -> void:
	if not fighting() or b != pilot or b.whip_root_left > 0: return
	var axis := Input.get_vector("left","right","up","down")
	if MobileInput.controls_enabled: axis = (axis+MobileInput.move_vector).limit_length(1.0)
	b.velocity = axis*SPEED[stage-1]*b.poison_slow*scale
	if is_instance_valid(game.player.environment): b.velocity += game.player.environment.surface.wind_velocity(0.3)
	b.move_and_slide()
	b.poses.pilot_travel = b.get_position_delta()

func body_hurt(body: Node2D, damage: float) -> void:
	if body != pilot or not fighting(): return
	# Small hits count immediately. Share one real-time cooldown for the
	# screen and camera, even when many projectiles arrive on the same tick.
	if game.damage_flash.flash(damage, 500):
		game.combat_feedback.camera_impulse(3.2, (body.global_position-game.player.global_position).normalized())

func boss_down(body: Node2D) -> void:
	if not fighting(): return
	body.velocity = Vector2.ZERO
	body.rush_timer.stop()
	body.collision_shape_2d.set_deferred("disabled",true)
	body.remove_from_group("EnemyGroup")
	game.combat_feedback.spray(body.global_position,Vector2.UP,GamePalette.COIN_GOLD,16,130)
	for b in game.spawner._active_bosses:
		if not b.is_dying:
			body.hide()
			pilot = b
			return
	# Keep the last body and its camera alive through the fall.
	body.animation_player.pause()
	body.sprite_2d.material = null
	_look = body.global_position
	_end(false)

func hero_down() -> bool:
	if fighting(): _end(true)
	return mode in [Mode.WON,Mode.LOST,Mode.PICK]

func _end(won: bool) -> void:
	mode = Mode.WON if won else Mode.LOST
	set_physics_process(false)
	_mute_touch()
	ui.release_inputs()
	if not won:
		if await game.play_death_beat() and mode == Mode.LOST:
			_return_hero()
			game.game_over.emit(game._build_run_stats(false))
		return
	_beat = 0.46
	get_tree().paused = true
	set_process(true)

func _process(delta: float) -> void:
	if _suspended: return
	if mode == Mode.LUCK:
		_beat = maxf(0.0, _beat - delta)
		blessing.show_luck(1.0 - _beat / blessing.LUCK_TIME)
		if _beat > 0.0: return
		set_process(false)
		blessing.finish()
		mode = Mode.OFF
		_resume_touch()
		game._show_next_reward()
		return
	if mode != Mode.WON: return
	_beat -= delta
	if _beat > 0: return
	set_process(false)
	_return_hero()
	mode = Mode.PICK
	reward = REWARD.new()
	add_child(reward)
	reward.claimed.connect(_claim, CONNECT_ONE_SHOT)
	reward.open_reward(game)

func _return_hero() -> void:
	if is_instance_valid(ui):
		ui.hide()
		ui.queue_free()
		ui = null
	pilot = null
	guarded = null
	guard_left = 0.0
	if _entry.is_empty(): return
	var p: Node = game.player
	p.reversal = null
	p.health_damaged.connect(game.damage_flash.flash)
	game.damage_flash.reset()
	p.get_node("Camera2D").zoom = _entry.zoom
	game.combat_feedback._camera_motion.reset()
	game.beast_powers._canvas.visible = _entry.powers
	p.reset_dash()
	p.hurt_lock = 0
	p.player_health = clampf(_entry.hp + p.max_player_health - _entry.max,1,p.max_player_health)
	p.shield = _entry.shield
	p._shield_grace_left = _entry.grace
	p.health_bar.set_max_health(p.max_player_health,p.player_health)
	p._sync_shield_visuals()
	p._action_left = 0.0
	p.animated_sprite_2d.play(p._clip("idle"))
	_entry.clear()
	if is_instance_valid(_buttons): _buttons.dash_button.show()

func _claim() -> void:
	if mode != Mode.PICK: return
	reward.queue_free()
	reward = null
	mode = Mode.OFF
	_resume_touch()
	get_tree().paused = false
	# Resolve both bodies exactly once through the same rest/blessing gate.
	for b in game.spawner._active_bosses.duplicate():
		b.reversal = null
		b.is_dying = true
		b.suspend_feedback()
		if b.is_in_group("EnemyGroup"): b.remove_from_group("EnemyGroup")
		b.queue_free()
		game.spawner._on_boss_defeated(b)

func cancel() -> void:
	mode = Mode.OFF
	current_rule = -1
	blessing.finish()
	wager.cancel(game)
	wager.suspended = false
	_suspended = false
	set_process(false)
	set_physics_process(false)
	if is_instance_valid(exchange): exchange.stop()
	for popup in [reel, exchange, reward]:
		if is_instance_valid(popup):
			popup.hide()
			popup.queue_free()
	reel = null
	exchange = null
	reward = null
	_return_hero()
