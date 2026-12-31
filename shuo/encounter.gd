extends "res://script/boss.gd"
## One live ROGGE target. The rig owns per-swing marks and art, never a second health pool.
const STATS := preload("res://shuo/duel_stats.gd")
var duel := STATS.new()
const Rig := preload("res://shuo/actor.gd")
const Bridge := preload("res://shuo/bridge.gd")
const BoltZap := preload("res://script/electric_zap_visual.gd")
const STUN_SECONDS := 1.0
const DamageText := preload("res://script/demage_text.gd")
const SFX := [preload("res://shuo/sound/tide.wav"),preload("res://shuo/sound/bolt.wav"),
	preload("res://shuo/sound/scar.wav"),null,preload("res://shuo/sound/twins.wav"),
	preload("res://shuo/sound/rift.wav"),preload("res://shuo/sound/tempest.wav"),
	preload("res://shuo/sound/awaken.wav"),preload("res://shuo/sound/bolt.wav")]
const ROUTE := [[0,2,0,1,2,0,2],[4,5,6,4,8,5,4,6]]
# Local pixels per 60 Hz tick. Accelerate outside melee and ease off on contact.
const PURSUIT := [6.20,7.80]
const SPRINT := [9.6,10.8]
var _run := Vector2.ZERO
const MELEE_SCALE := preload("res://shuo/timing.gd").MELEE_SCALE
const REACH := [45.0,103.0,96.0,0.0,51.0,113.0,46.0,0.0,103.0]
const ACTIONS := ["浮舟飞度","雷箭","不死斩","追击","雷刀二连","不死斩","浮舟飞度","卸甲引雷","雷箭"]
const BREAK_HITS := 24
const COMBO_GRACE := 96
const FALL := 12
const EXPOSED := 120
const RECOVER := 18
const STEADY := 300
const NORMAL_RATE := 0.36
const RANGED_RATE := 0.17
const WEAK_RATE := 1.25
const WEAK_RANGED_RATE := 0.72
const RANGED_BONUS_SHARE := 0.18
const GHOST_MARK_BONUS := 2.0
enum Stance {FIGHT, BUCKLE, WEAK, RISE, DEFEAT}
var stance := Stance.FIGHT
var stance_tick := 0
var streak := 0
var ranged_bonus_used := 0.0
var decay_in := 0
var stable_left := 0
var phase := 0
var sequence := 0
var breaks := 0
var rest := 9
var intent := -1
var last_cast := -1
var _spent_cue := -1
var side := -1
var origin := Vector2(124,0)
var feet := origin
var director: Node
var rig := Rig.new()
var board := Bridge.new()
var voice := AudioStreamPlayer.new()
var _elapsed_ticks := 0.0
var _active := false
var _last_target := Vector2.INF
var _shock := Node2D.new()
var _zap := BoltZap.new()
var _zap_profile: Dictionary
var _sprite_was_visible := true

func configure_trial(_value: String, host: Node) -> void:
	director = host
	if host.game.diagnostic_mode=="trial_shuo_bolt": intent = Rig.MOVE_BOLT
	configure_stage(6)

func _ready() -> void:
	animation_player.stop()
	animation_player.active = false
	rush_timer.stop()
	sprite_2d.hide()
	health_bar.hide()
	add_to_group("trial_enemy")
	duel.configure(director.game)
	health_max_value = duel.health
	boss_current_health = health_max_value
	health_bar.init_health(health_max_value)
	add_child(board)
	board.attach(director.game,self)
	add_child(rig)
	rig.begin(Rig.IDLE)
	voice.volume_db = -6
	AudioManager.configure_sfx(voice)
	add_child(voice)
	# Stage hazards are inactive during trials. Lightning owns this visual.
	_shock.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_shock.top_level = true
	_shock.z_index = 11
	_shock.hide()
	add_child(_shock)
	_shock.global_transform = Transform2D.IDENTITY
	_zap_profile = _zap.profile(player)
	_shock.draw.connect(_draw_shock)
	_active = true
	_layout_pose()
	reset_physics_interpolation()

func close_arena(restore_world := true) -> void:
	_reset_control_guard()
	if not _active: return
	_active = false
	set_physics_process(false)
	voice.stop()
	_clear_shock()
	board.detach(restore_world)
	rig.hide()
	remove_from_group("EnemyGroup")
	remove_from_group("trial_enemy")
	collision_shape_2d.set_deferred("disabled",true)

func _exit_tree() -> void:
	if _active and is_instance_valid(board) and board.is_inside_tree(): close_arena(false)
	super._exit_tree()

func suspend_feedback() -> void:
	super.suspend_feedback()
	if is_instance_valid(board.overlay): board.overlay.hide()

func _process(_delta: float) -> void:
	# All animation advances on the same clock as strike tests.
	pass

func _apply_phase2_outline() -> void:
	# The 50% threshold changes the entire costume, with its own animation.
	pass

func _on_rush_timer_timeout() -> void:
	pass

func is_control_immune() -> bool:
	# Ordinary control never interrupts the duel. The Atlas arm explicitly
	# cancels the rig and transfers its local feet instead of freezing its AI.
	return true

func _summon_can_grab() -> bool:
	return vulnerable() and control_immunity_left <= 0.0 and rig.ability != Rig.AWAKEN \
		and (stance == Stance.FIGHT or stance == Stance.WEAK)

func _summon_capture() -> Node2D:
	voice.stop()
	intent = -1
	origin = feet
	_run = Vector2.ZERO
	_last_target = Vector2.INF
	if stance == Stance.FIGHT:
		rig.begin(Rig.IDLE)
		rig.stride = 0
		rest = 18
	_layout_pose()
	return rig

func _summon_place(pos: Vector2) -> void:
	feet = (pos - board.anchor) / Bridge.UNIT
	origin = feet
	_layout_pose()

func exposed() -> bool:
	return stance == Stance.WEAK

func vulnerable() -> bool:
	return _active and not is_dying and director.active_fight()

func meter() -> float:
	if exposed(): return float(EXPOSED-stance_tick)/EXPOSED
	if stance==Stance.BUCKLE: return 1.0
	return float(streak)/BREAK_HITS

func meter_text() -> String:
	match stance:
		Stance.BUCKLE: return L10n.text("破防")
		Stance.WEAK: return L10n.text("虚弱 %.1f 秒") % (ceilf((EXPOSED-stance_tick)/6.0)*.1)
		Stance.RISE: return L10n.text("起身")
		Stance.DEFEAT: return L10n.text("击破")
	if stable_left>0: return L10n.text("稳身 %.1f 秒") % (ceilf(stable_left/6.0)*.1)
	return L10n.text("破防值 %d/%d") % [streak,BREAK_HITS]

func action_name() -> String:
	if stance!=Stance.FIGHT: return ""
	if rig.has_opening(): return L10n.text("收招")
	return L10n.text(ACTIONS[rig.ability])

func ranged_bonus_available() -> bool:
	return exposed() and ranged_bonus_used < health_max_value * RANGED_BONUS_SHARE

func _guard_damage(amount: float) -> float:
	return duel.absorb(amount,exposed())

func apply_hit(data: Dictionary) -> void:
	if not vulnerable() or float(data.get("damage",0)) <= 0.0: return
	var effect := String(data.get("effect",""))
	var source: Variant = data.get("source")
	var laser := effect == "drone_laser"
	# The mark belongs to the melee pass even if its delayed hit lands at range.
	var mark: bool = source != null and source == director.game.ghost_dash and data.get("from_status",false)
	var ranged := not mark and (laser or effect in ["aws","gun","drone"] or feet.distance_to(board.player_on_bridge()) > 86.0)
	var boosted := ranged and ranged_bonus_available()
	var rate := (WEAK_RANGED_RATE if boosted else RANGED_RATE) if ranged else (WEAK_RATE if exposed() else NORMAL_RATE)
	var hit := data.duplicate()
	if not data.get("damage_is_final",false):
		hit.damage = float(data.damage) * rate * (GHOST_MARK_BONUS if mark else 1.0)
	var before := boss_current_health
	super.apply_hit(hit)
	health_bar.hide()
	if is_dying or data.get("damage_is_final",false): return
	if boosted:
		# Count the post-crit bonus only. The threshold-crossing hit keeps its full reward.
		ranged_bonus_used += (before - boss_current_health) * (WEAK_RANGED_RATE - RANGED_RATE) / WEAK_RANGED_RATE
	if stance != Stance.FIGHT or stable_left > 0: return
	if DamageText.is_status_hit(data): return
	if laser and not data.get("first_laser_tick",false): return
	var gain := 3 if source != null and source == director.game.draw_slash else 1
	streak = mini(streak + gain, BREAK_HITS)
	decay_in = COMBO_GRACE
	if streak == BREAK_HITS and rig.ability != Rig.AWAKEN: _fall()

func play_hit_feedback(dir: Vector2, impact: bool=true, _hitstop: bool=true) -> void:
	if not impact: return
	rig.damage_flash = 3
	rig.queue_redraw()
	var now := Time.get_ticks_msec()
	if now-_last_particle_msec<66: return
	_last_particle_msec = now
	var fx := preload("res://script/combat_feedback.gd").find(self)
	if fx: fx.hit(global_position,dir,exposed())

func _fall() -> void:
	intent = -1
	breaks += 1
	streak = 0
	decay_in = 0
	stance = Stance.BUCKLE
	stance_tick = 0
	origin = feet
	rig.break_stance()
	voice.stop()
	board.impact(2.2)
	if DisplayServer.get_name()!="headless": AudioManager.play_enemy_hurt(&"steel")
	_layout_pose()

func start_defeat_sequence() -> void:
	if is_dying: return
	is_dying = true
	_reset_control_guard()
	remove_from_group("EnemyGroup")
	collision_shape_2d.set_deferred("disabled",true)
	voice.stop()
	stance = Stance.DEFEAT
	stance_tick = 0
	origin = feet
	if rig.stagger_frame<0: rig.break_stance()
	rig.damage_flash = 5
	board.impact(2.5)
	_layout_pose()

func _layout_pose() -> void:
	global_position = board.to_world(feet)
	rig.position = Bridge.FOOT - Vector2(side*rig.root_x()*Bridge.UNIT,0)
	rig.scale = Vector2(side,1)*Bridge.UNIT
	rig.z_index = 12 if summon_grip != null else (3 if feet.y<=board.player_on_bridge().y+6 else 5)
	rig.queue_redraw()

func _cast(move: int) -> void:
	rig.stride = 0
	rig.begin(move)
	_spent_cue = -1
	_last_target = Vector2.INF
	last_cast = move
	intent = -1
	if DisplayServer.get_name()!="headless":
		voice.stream = SFX[move]
		voice.pitch_scale = 1.0 if rig.is_bolt() else rig.tempo() # Bolt audio was time-compressed offline.
		voice.play()

func _choose(p: Vector2) -> int:
	var order: Array = ROUTE[phase]
	var move: int = order[sequence%order.size()]
	var far_cut := Rig.RIFT if phase else Rig.MOVE_SCAR
	# Punish long retreats with a lunging cut. Commit to the choice for the
	# whole approach. No rerolling or flickering between tells on the boundary.
	if sequence>0 and p.distance_to(feet)>116 and move in Rig.SWEEPS and last_cast!=far_cut:
		return far_cut
	if move==last_cast and move==far_cut:
		return Rig.TWINS if phase else Rig.MOVE_TIDE
	return move

func _chase_step(distance: float) -> float:
	# Use sustained walking speed only. A dash never boosts Shuo.
	var run_speed: float = player.effective_move_speed() / (60.0 * Bridge.UNIT)
	var close_step := maxf(PURSUIT[phase],run_speed+1.6)
	var far_step := maxf(SPRINT[phase],run_speed+4.0)
	return lerpf(close_step,far_step,smoothstep(54.0,160.0,distance))

# The side-facing attack animation needs a transverse intercept. A short lead
# uses the observed run, never the input vector or a dash. Turning still evades it.
func _cross_lead(move: int) -> float:
	var seconds := 0.37 if move in Rig.CUTS else 0.27
	return clampf(_run.y*seconds/Bridge.UNIT,-64.0,64.0)

func _approach(p: Vector2) -> void:
	if not phase and boss_current_health<=health_max_value*.5:
		phase = 1
		sequence = 0
		rest = 0
		rig.storm = true
		origin = feet
		side = -1 if p.x<feet.x else 1
		_cast(Rig.AWAKEN)
		return
	if rest>0:
		rest -= 1
		rig.stride = 0
		return
	if intent<0: intent = _choose(p)
	var move := intent
	if absf(p.x-feet.x)>1.0: side = -1 if p.x<feet.x else 1
	var gap: float = REACH[move]
	if move in Rig.CUTS:
		# A point-blank draw cut should not first retreat a hundred pixels.
		gap = clampf(absf(p.x-feet.x),20.0,gap)
	elif move in Rig.SWEEPS:
		gap = clampf(absf(p.x-feet.x),32.0,gap)
	var target := Vector2(p.x-side*gap,p.y)
	if move in Rig.SWEEPS or move in Rig.CUTS:
		target.y += _cross_lead(move)
	# Finish stepping into the lane even if we cross the runner's Y first.
	var remaining := feet.distance_to(target)
	var speed := _chase_step(maxf(remaining,feet.distance_to(p)))
	if remaining>speed:
		rig.stride += 1
		feet = feet.move_toward(target,speed)
		origin = feet
		return
	feet = target
	origin = target
	sequence += 1
	_cast(move)

func _pursue_between_cuts(p: Vector2, arrow: bool) -> void:
	# Only called before a red tell locks. Keep the planted foot continuous
	# while turning, even after crossing the old arena's left or right edge.
	var root := rig.root_x()
	var planted := origin+Vector2(side*root,0)
	if not arrow and (p.x-planted.x)*side < -3.0:
		side = -side
	var desired := 103.0 if arrow else (91.0 if rig.ability in Rig.CUTS else 40.0)
	var gap := (p.x-planted.x)*side
	var target := Vector2(planted.x,p.y)
	if arrow or gap>desired:
		target.x = p.x-side*desired
	# A runner can cross the whole lane vertically in one windup. Lead their
	# observed run briefly, without reading inputs or tracking after the lock.
	if not arrow:
		target.y += _cross_lead(rig.ability)
		var retreat := clampf(_run.x*side*0.16/Bridge.UNIT,0.0,24.0)
		target.x += side * minf(retreat,maxf(0.0,gap-29.0))
	else:
		target.x = move_toward(planted.x,target.x,1.9)
	var step := 5.2 if phase else 4.1
	if not arrow:
		var separation := planted.distance_to(p)
		step = lerpf(step,_chase_step(separation),smoothstep(72,148,separation))
	planted = planted.move_toward(target,step)
	origin = planted-Vector2(side*root,0)

func _attack(p: Vector2) -> void:
	if rig.ended:
		origin = feet
		rig.begin(Rig.IDLE)
		rest = 0 if phase else 2
		if streak>=BREAK_HITS: _fall()
		return
	if rig.ability==Rig.AWAKEN: return
	var arrow := rig.is_bolt()
	var tracking := rig.tracking_group()
	if tracking>0 and rig.ability in Rig.SWEEPS:
		# Drop only an unannounced follow-up if the player has already run
		# clear. Never move or cancel a marked strike or the echo of a cut.
		var reach: Vector3 = Rig.SWEEPS[rig.ability][tracking]
		var distance := (p-feet)/Vector2(reach.x,reach.y)
		if distance.length_squared()>1.21:
			voice.stop()
			origin = feet
			rig.begin(Rig.IDLE)
			rest = 2
			return
	if tracking>=0: _pursue_between_cuts(p,arrow)
	feet = origin+Vector2(side*rig.root_x(),0)
	var swing := rig._active_group()
	if swing>=0 and swing!=_spent_cue:
		_spent_cue = swing
		if not arrow: board.impact(1.1 if rig.ability in Rig.CUTS else .55)
	var drawn := _drawn_to_bastion()
	var blocked: bool = not drawn and (player.is_dash_invulnerable() or player.arsenal_shield_active)
	# A direct arrow can leave 0.45s of hurt immunity. Do not let it suppress
	# the later control pulse, or use that pulse to bypass the damage timer.
	if not drawn and player.hurt_lock>0.0 and not rig.follows_arrow(swing): blocked = true
	var target := (p-origin)*Vector2(side,1)
	var raw := rig.try_hit(target,blocked,_last_target)
	_last_target = target
	if raw<=0: return
	var discharge := arrow and swing==1
	board.impact(1.65 if discharge else (.9 if arrow else 2.2))
	if drawn or player.hurt_lock<=0.0:
		_strike_prey(STATS.strike(raw,MELEE_SCALE[phase],arrow,duel.force))
	if discharge and not drawn and _active and player.player_health>0:
		player.apply_electric_stun(STUN_SECONDS)
		if player.electric_stun_left>0 and not _shock.visible:
			_sprite_was_visible = player.animated_sprite_2d.visible
			player.animated_sprite_2d.hide()
			_shock.show()
			_shock.queue_redraw()

func _draw_shock() -> void:
	if _active and is_instance_valid(player) and player.electric_stun_left>0:
		_zap.draw(_shock,player,_zap_profile,board.clock/60.0)

func _clear_shock() -> void:
	if not _shock.visible: return
	_shock.hide()
	if is_instance_valid(player):
		player.electric_stun_left = 0
		if is_instance_valid(player.animated_sprite_2d):
			player.animated_sprite_2d.visible = _sprite_was_visible

func _posture_tick() -> void:
	stance_tick += 1
	match stance:
		Stance.BUCKLE:
			rig.stagger_frame = stance_tick
			if stance_tick==FALL:
				ranged_bonus_used = 0.0
				stance = Stance.WEAK
				stance_tick = 0
		Stance.WEAK:
			rig.stagger_frame = FALL+stance_tick
			if stance_tick==EXPOSED:
				stance = Stance.RISE
				stance_tick = 0
		Stance.RISE:
			rig.stagger_frame = FALL+EXPOSED+stance_tick
			if stance_tick==RECOVER:
				stance = Stance.FIGHT
				stable_left = STEADY
				stance_tick = 0
				rest = 3
				rig.regain_stance()
		Stance.DEFEAT:
			rig.stagger_frame = mini(26,rig.stagger_frame+1)
			rig.modulate.a = 1.0-smoothstep(18.0,43.0,float(stance_tick))
			if stance_tick==44: boss_defeated.emit()

var _was_drawn := false

func _tick() -> void:
	if _tick_burn(1.0 / 60.0): return
	duel.tick()
	# Duel clocks are fixed at 60 Hz, including the control-break timer.
	if summon_grip != null:
		control_time += 1.0 / 60.0
		if control_time >= CONTROL_LIMIT - 0.000001:
			summon_grip.detach()
			control_immunity_left = CONTROL_IMMUNITY
			control_time = 0.0
		else:
			if _shock.visible:
				if player.electric_stun_left <= 0: _clear_shock()
				else: _shock.queue_redraw()
			board.advance()
			return
	else:
		control_time = 0.0
		control_immunity_left = maxf(0.0, control_immunity_left - 1.0 / 60.0)
	var drawn := _drawn_to_bastion()
	# A sweep may not interpolate from the player to an unrelated decoy.
	if _was_drawn != drawn:
		_last_target = Vector2.INF
		_was_drawn = drawn
	if drawn or player.dashing or player.electric_stun_left>0:
		_run = Vector2.ZERO
	else:
		_run = _run.lerp(player.velocity.limit_length(player.effective_move_speed()),0.18)
	rig.advance_one()
	if stance!=Stance.FIGHT:
		_posture_tick()
	else:
		if stable_left>0: stable_left -= 1
		if decay_in>0: decay_in -= 1
		elif streak>0 and rig.ability!=Rig.AWAKEN:
			streak -= 1
			decay_in = 10
		var p := (_prey_position() - board.anchor) / Bridge.UNIT if drawn else board.player_on_bridge()
		if rig.ability==Rig.IDLE: _approach(p)
		else: _attack(p)
	if not _active: return # A lethal hit can close this arena synchronously.
	if _shock.visible:
		if player.electric_stun_left<=0: _clear_shock()
		else: _shock.queue_redraw()
	_layout_pose()
	board.advance()

func _physics_process(delta: float) -> void:
	if not _active or not director.active_fight() or get_tree().paused: return
	_elapsed_ticks += minf(.1,delta)*60.0
	while _elapsed_ticks>=.99999 and _active:
		_elapsed_ticks -= 1.0
		_tick()
