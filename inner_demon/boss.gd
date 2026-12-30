extends "res://script/boss.gd"
## One actor, one health pool. Trial cleanup owns the instance and the loadout.
const ARSENAL := preload("res://inner_demon/arsenal.tscn")
const MOVE := preload("res://inner_demon/mirror_move.gd")
const HUD := preload("res://script/boss_hud_layout.gd")
const REFLECTION := preload("res://inner_demon/mirror.gdshader")
const STATS := preload("res://shuo/duel_stats.gd")
const COUNTER_SHARE := 0.10
const TRAIL_COUNT := 5
const STRIKE_SECONDS := 0.17
const FALL_SECONDS := 0.60
enum State { HUNT, LOCK, STRIKE, RECOVER, FALL }
var state := State.HUNT
var left := 0.85
var phase := 1
var director: Node
var game: Node
var arsenal: Node2D
var cards: Array = []
var _dash_cooldown := 0.0
var move: MOVE
var attacks := 0
var counters := 0
var _badge_index := -1
var _active := false
var _base_damage := 0.0
var _guard := STATS.new()
var _facing_left := true
var _walk_phase := 0.25
var _walk_step := false
var _last_player: Vector2
var _counter_ready := false
var _countered_move := false
var _dodged_tell := false
var _was_dashing := false
var _counter_left := 0.0
var _sample_at: Vector2
var _trails: Array[Dictionary] = []
var _had_caption := false
var _overlay := CanvasLayer.new()
var _panel := Control.new()
var _title := Label.new()
var _badge := TextureRect.new()
var _tint := ShaderMaterial.new()
@onready var mirror: AnimatedSprite2D = $Mirror

func configure_trial(_value: String, host: Node) -> void:
	director = host
	game = host.game
	set_player(game.player)
	configure_stage(game.spawner.stage)
	cards = host.demon_loadout.stolen.duplicate(true)

func _ready() -> void:
	animation_player.stop()
	animation_player.active = false
	rush_timer.stop()
	add_to_group("trial_enemy")
	# The player's pickup circle is larger than either body. Let a dash pass
	# through the echo while leaving the weapon collision layer intact.
	player.add_collision_exception_with(self)
	var camera := get_viewport().get_camera_2d()
	var viewport_width := get_viewport_rect().size.x / maxf(camera.zoom.x if camera else 1.0,0.01)
	global_position = player.global_position + Vector2(clampf(viewport_width*0.30,65,140),-30)
	_sample_at = global_position
	_last_player = player.global_position
	player.dash_started.connect(_on_dash)
	reset_physics_interpolation()
	mirror.sprite_frames = player.animated_sprite_2d.sprite_frames
	mirror.scale = player._visual_base_scale
	_tint.shader = REFLECTION
	mirror.material = _tint
	mirror.frame_changed.connect(_frame_changed)
	mirror.animation_changed.connect(_frame_changed)
	mirror.play(_clip("idle"))
	_frame_changed()
	# Snapshot only the player's remaining equipment. The trial director applies
	# the run difficulty once after insertion, just like the other trials.
	_guard.configure_inner_demon(game)
	health_max_value = 1200.0 + 3.25 * _guard.health
	_guard.guard = health_max_value * 0.055
	boss_current_health = health_max_value
	_base_damage = 112.0 * _guard.force / 0.13
	health_bar.init_health(health_max_value)
	_setup_overlay()
	_active = true
	arsenal = ARSENAL.instantiate()
	arsenal.configure(self)
	add_child(arsenal)
	_choose()

func _setup_overlay() -> void:
	_had_caption = game.weather._caption.visible
	game.weather._caption.hide()
	_overlay.layer = 79
	add_child(_overlay)
	_overlay.add_child(_panel)
	_panel.add_child(_title)
	_panel.add_child(_badge)
	health_bar.reparent(_panel,false)
	health_bar.show_percentage = false
	health_bar.show()
	for control in [_panel,_title,_badge,health_bar,health_bar.demage_bar]:
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_theme_constant_override("outline_size",3)
	_title.add_theme_color_override("font_outline_color",DANGER_ART.INK)
	_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	get_viewport().size_changed.connect(_fit)
	_fit()

func _fit() -> void:
	var ui := HUD.fit(_panel,health_bar,_title,null,0,MOVE.HOT)
	_badge.size = Vector2.ONE*20*ui
	_badge.position = Vector2(0,15)*ui
	_title.position = Vector2(24,16)*ui
	_title.size.x = _panel.size.x-24*ui
	_title.show()

func refresh_language() -> void:
	_title.text = L10n.text("心魔") + ("  II" if phase == 2 else "  I")
	if not cards.is_empty():
		var card: Dictionary = cards[_badge_index]
		var item: Dictionary = game.equipment_panel.EQUIP_DEFS[card.id]
		_title.text += "   ·   %s  +%d" % [L10n.text(item.title),card.level]

func _choose() -> void:
	_countered_move = false
	move = MOVE.new(attacks % 2 == 1 and _dash_cooldown <= 0)
	# The badge cycles through the loadout. Weapons run on their own clocks.
	if not cards.is_empty():
		_badge_index = (_badge_index+1)%cards.size()
		_badge.texture = load(game.equipment_panel.EQUIP_DEFS[cards[_badge_index].id].icon)
	refresh_language()

func _frame_changed() -> void:
	var frames := mirror.sprite_frames
	var texture := frames.get_frame_texture(mirror.animation,mirror.frame) as AtlasTexture
	if texture:
		var size := texture.atlas.get_size()
		var a := texture.region.position / size
		var b := texture.region.end / size
		_tint.set_shader_parameter("frame_uv",Vector4(a.x,a.y,b.x,b.y))

func _clip(action: String) -> StringName:
	return StringName(action+("_left" if _facing_left else "_right"))

func _walk(displacement: Vector2,delta: float) -> void:
	if displacement.length()<=player.WALK_STOP_SPEED*delta:
		mirror.play(_clip("idle"))
		_walk_step = false
		return
	if absf(displacement.x)>0.02: _facing_left = displacement.x<0
	if not _walk_step: _walk_phase = 0.25
	_walk_step = true
	var cycles := minf(displacement.length()/player.WALK_CYCLE_DISTANCE,player.MAX_WALK_FPS*delta/player.WALK_FRAME_COUNT)
	_walk_phase = fposmod(_walk_phase+cycles,1.0)
	mirror.animation = _clip("walk")
	mirror.pause()
	var pose: float = _walk_phase*player.WALK_FRAME_COUNT
	mirror.set_frame_and_progress(int(pose),fposmod(pose,1.0))

func _trail(delta: float) -> void:
	for i in range(_trails.size()-1,-1,-1):
		_trails[i].life -= delta
		if _trails[i].life<=0: _trails.remove_at(i)
	if is_dying or global_position.distance_squared_to(_sample_at)<144: return
	if _trails.size()==TRAIL_COUNT: _trails.pop_front()
	_trails.append({"at":_sample_at,"life":0.18,"frame":mirror.sprite_frames.get_frame_texture(mirror.animation,mirror.frame)})
	_sample_at = global_position

func _hunt(delta: float) -> void:
	var before := global_position
	var offset := _prey_position()-global_position
	var distance := offset.length()
	var reach := move.preferred_distance()
	var speed := maxf(176.0,player.effective_move_speed()+48.0)
	speed += arsenal.player.SPEED - arsenal.player.initial_speed
	speed *= arsenal.player.growth_move_multiplier
	speed *= (1.16 if phase==2 else 1.0)*poison_slow
	var direction := offset.normalized()
	if distance > reach:
		global_position += direction*minf(distance-reach,speed*delta)
	elif distance>32.0 and left>0:
		global_position += direction.orthogonal()*speed*delta*0.38*(-1.0 if attacks%2 else 1.0)
	_walk(global_position-before,delta)
	if left<=0 and distance<=reach+7:
		_lock()

func _lock() -> void:
	var target: Vector2 = _prey_position()
	# A short lead is sampled once. No turning or extending after the red tell.
	if not _drawn_to_bastion() and not player.dashing and move.shape == MOVE.Shape.DASH:
		target += (player.velocity*0.16).limit_length(23.0)
	var pass_distance := 0.0
	if move.shape == MOVE.Shape.DASH and arsenal.ghost_dash.level > 0:
		arsenal.ghost_dash.begin_pass()
		pass_distance = arsenal.ghost_dash.pass_distance
	if move.shape == MOVE.Shape.DASH and arsenal.summons.piloting:
		pass_distance = 170.0
		move.landing = 120.0 if arsenal.summons.rank >= 9 else 80.0
	move.lock(global_position,target,pass_distance)
	_dodged_tell = false
	_facing_left = move.aim.x<0
	_walk_step = false
	mirror.play(_clip("cast"),0.65)
	state = State.LOCK
	left = move.windup
	AudioManager.attacks.warn(2)

func _release() -> void:
	attacks += 1
	state = State.STRIKE
	left = STRIKE_SECONDS
	mirror.play(_clip("dash" if move.shape==MOVE.Shape.DASH else "cast"),1.65)
	AudioManager.attacks.release(2 if move.shape==MOVE.Shape.SWEEP else 4)
	# Innate hit once at release. Ghost Dash separately scans the actual pass.
	var distracted := _drawn_to_bastion()
	var inside := move.contains(_prey_position())
	if not distracted and player.is_dash_invulnerable() and (inside or _dodged_tell):
		_counter()
		return
	if move.shape == MOVE.Shape.DASH:
		if arsenal.summons.piloting:
			left = 0.72
			arsenal.summons.echo_flight = true
		_dash_cooldown = arsenal.player.dash_base_cooldown()
		arsenal.player.begin_mirror_dash(move.aim)
		if not vulnerable() or arsenal.summons.echo_flight: return
	if not inside: return
	if distracted:
		summon_taunter.hurt_bastion(roundf(_base_damage))
		return
	var old_hp: float = player.player_health
	# Direct attacks also benefit from stolen on-hit passives, even when
	# the draw contained no weapon. The counter remains fixed damage.
	arsenal.target.apply_hit({"damage":roundf(_base_damage),"direction":move.aim,"source":self})
	if not vulnerable() or old_hp<=player.player_health: return
	game.combat_feedback.camera_impulse(1.5,move.aim)

func _on_dash(at: Vector2) -> void:
	_last_player = at
	_counter_ready = true
	_dodged_tell = state == State.LOCK and move.contains(at)

func _counter() -> void:
	if not _counter_ready or _countered_move or not vulnerable(): return
	_counter_ready = false
	_countered_move = true
	counters += 1
	_counter_left = 0.28
	_recover(0.64)
	game.combat_feedback.camera_impulse(2.4,-move.aim)
	game.combat_feedback.spray(global_position,-move.aim,GamePalette.PLAYER_CYAN,12,180)
	# A complete pass counters even if the last attack card was taken. Already
	# resolved here, so it must not crit, lifesteal or feed the burst guard.
	var damage := health_max_value*COUNTER_SHARE
	if is_equal_approx(boss_current_health,damage): damage = boss_current_health
	apply_hit({"damage":damage,"damage_is_final":true,"direction":-move.aim})

func _recover(seconds: float) -> void:
	arsenal.summons.echo_flight = false
	arsenal.player.end_mirror_dash(false)
	state = State.RECOVER
	left = seconds
	mirror.play(_clip("hurt" if _counter_left>0 else "idle"))

func atlas_arm_available() -> bool:
	return vulnerable() and state in [State.HUNT, State.RECOVER] and summon_grip==null and not ghost_bound \
		and blade_ice==null and not is_instance_valid(blood_vortex_source) and electric_stun_left<=0 and terrain_impulse.left<=0

func _summon_can_grab() -> bool:
	return vulnerable() and not arsenal.summons.echo_flight and not arsenal.summons.grabbing() and super._summon_can_grab()

func _summon_capture() -> Node2D:
	super._summon_capture()
	return mirror

func _whip_holds_motion() -> bool:
	# The stolen weapons and a stationary sweep keep their own clocks.
	if state == State.HUNT:
		_walk(Vector2.ZERO, 0.0)
		return true
	if (state == State.LOCK or state == State.STRIKE) and move.shape == MOVE.Shape.DASH:
		_cancel_controlled_attack()
		return true
	return false

func _cancel_controlled_attack() -> void:
	super._cancel_controlled_attack()
	if _active and not is_dying:
		_recover(0.38)
		queue_redraw()

func _physics_process(delta: float) -> void:
	if not _active or get_tree().paused or not director.active_fight(): return
	if is_dying:
		left -= delta
		mirror.modulate.a = smoothstep(0.0,0.38,left)
		if left<=0:
			close_arena()
			boss_defeated.emit()
		return
	_guard.tick()
	_dash_cooldown = maxf(0.0,_dash_cooldown-delta)
	_counter_left = maxf(0,_counter_left-delta)
	_trail(delta)
	queue_redraw()
	if phase==1 and boss_current_health<=health_max_value*0.5:
		phase = 2
		refresh_language()
		game.combat_feedback.spray(global_position,Vector2.UP,MOVE.HOT,10,135)
	if _counter_ready and (_was_dashing or player.dashing):
		var near := Geometry2D.get_closest_point_to_segment(global_position,_last_player,player.global_position)
		if near.distance_squared_to(global_position)<=24.0*24.0: _counter()
	_last_player = player.global_position
	_was_dashing = player.dashing
	if is_dying or _tick_environment_control(delta): return
	# Keep the warning centered where the arm will actually reach.
	if arsenal.summons._warned: return
	if arsenal.summons.grabbing():
		if state != State.RECOVER: _recover(0.38)
		return
	left -= delta
	match state:
		State.HUNT: _hunt(delta)
		State.LOCK:
			if left<=0: _release()
		State.STRIKE:
			if move.shape==MOVE.Shape.DASH:
				var before := global_position
				global_position = move.origin.lerp(move.end,1.0-pow(maxf(0,left/(0.72 if arsenal.summons.echo_flight else STRIKE_SECONDS)),2))
				if arsenal.player.dashing and arsenal.ghost_dash.level > 0:
					arsenal.ghost_dash.sweep(before,global_position)
				if left<=0:
					arsenal.player.end_mirror_dash(true)
					if arsenal.summons.echo_flight: arsenal.summons.land(global_position)
			if left<=0: _recover(0.33 if phase==2 else 0.53)
		State.RECOVER:
			if left<=0:
				_choose()
				state = State.HUNT
				left = 0.19 if phase==2 else 0.37

func _guard_damage(amount: float) -> float:
	if arsenal.player.arsenal_shield_active: return 0.0
	return _guard.absorb(arsenal.summons.pilot_hit(amount),_counter_left>0)

func vulnerable() -> bool:
	return _active and not is_dying and director.active_fight()

func apply_hit(hit_data: Dictionary) -> void:
	if vulnerable(): super.apply_hit(hit_data)

func play_hit_feedback(dir: Vector2,impact := true,_hitstop := true) -> void:
	if not impact: return
	game.combat_feedback.impact_feedback.pulse(self,mirror,false,false)
	var now := Time.get_ticks_msec()
	if now-_last_particle_msec>=80:
		_last_particle_msec = now
		game.combat_feedback.hit(global_position,dir,true)

func _process(_delta: float) -> void:
	pass

func _apply_phase2_outline() -> void:
	pass

func _on_rush_timer_timeout() -> void:
	pass

func start_defeat_sequence() -> void:
	if is_dying: return
	is_dying = true
	arsenal.close()
	state = State.FALL
	left = FALL_SECONDS
	_reset_control_guard()
	remove_from_group("EnemyGroup")
	collision_shape_2d.set_deferred("disabled",true)
	_trails.clear()
	mirror.play(_clip("defeat"))
	game.combat_feedback.spray(global_position,Vector2.UP,MOVE.HOT,16,190)
	queue_redraw()

func close_arena(restore_world := true) -> void:
	_reset_control_guard()
	if not _active: return
	_active = false
	if is_instance_valid(arsenal): arsenal.close()
	_reset_control_guard()
	set_physics_process(false)
	if is_instance_valid(player):
		player.remove_collision_exception_with(self)
		if player.dash_started.is_connected(_on_dash): player.dash_started.disconnect(_on_dash)
	get_viewport().size_changed.disconnect(_fit)
	_overlay.hide()
	if restore_world and _had_caption and game.weather.running: game.weather._caption.show()
	collision_shape_2d.set_deferred("disabled",true)
	remove_from_group("EnemyGroup")
	remove_from_group("trial_enemy")
	hide()

func _draw() -> void:
	if not _active or is_dying: return
	for trail in _trails:
		var size: Vector2 = trail.frame.get_size()*mirror.scale
		draw_texture_rect(trail.frame,Rect2(to_local(trail.at)-size*0.5,size),false,Color(1,0.22,0.31,trail.life*1.85))
	draw_set_transform(Vector2(0,16),0,Vector2(1,0.33))
	draw_circle(Vector2.ZERO,17,Color("280e22bb"))
	draw_arc(Vector2.ZERO,17,0,TAU,24,MOVE.HOT,2.5)
	draw_set_transform(Vector2.ZERO)
	if state==State.LOCK: move.paint(self,clampf(1.0-left/move.windup,0,1),false)
	elif state==State.STRIKE: move.paint(self,clampf(1.0-left/STRIKE_SECONDS,0,1),true)
	if _counter_left>0:
		var t := _counter_left/0.28
		for axis in [Vector2(1,1),Vector2(-1,1)]:
			draw_line(-axis*26,axis*26,Color(GamePalette.PLAYER_CYAN,t),7*t)
			draw_line(-axis*28,axis*28,Color(Color.WHITE,t),2*t)
