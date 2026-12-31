extends Node2D
## One controller per side. No RigidBodies, per-projectile nodes, global timers
## or scene-tree polls. Sprite poses come from one immutable, preloaded atlas.
const STATS := preload("res://script/summon_stats.gd")
const ART := preload("res://script/summon_art.gd")
const CONTROL := preload("res://script/summon_control.gd")
const LAYOUT := preload("res://script/boss_hud_layout.gd")
const ATLAS_ICON := preload("res://assest/summon/atlas.png")
const BOARDING_ART := preload("res://script/atlas_boarding.gd")
const BOARDING_CUE := preload("res://assest/sounds/atlas_boarding.wav")
const BOARD_TIME := 3.30
const TOUCHDOWN := 1.10
const GOLD := Color("ffad42")
const CYAN := Color("45d6ff")
const MINT := Color("4ef9c0")
const LIME := Color("ccff64")
const HOT := Color("ff465f")
const ORBIT := [Vector2(57,14),Vector2(-57,-38),Vector2(-54,48)]
const ANGLES := 128
const ARM := Vector2(0,11)

class Bot:
	var data := {}
	var lv := 0
	var pos := Vector2.ZERO
	var aim := Vector2.RIGHT
	var hp := 0.0
	var life := 0.0
	var cooldown := 0.0
	var walking := false
	var shield := 0.0
	var saved := false
	var hurt := 0.0

class Rocket:
	var target: Node2D
	var pos: Vector2
	var dir: Vector2
	var age := 0.0
	var seek_at := 0.0
	var height := 0.0
	var radius: float
	var dmg: float
	var flying := false

class Pulse:
	var left := 0.0
	var duration: float
	var at: Vector2
	var end: Vector2
	var radius: float
	var kind: StringName
	var color: Color

@onready var game: Node = get_parent()
var hostile := false
var levels := {}
var profiles := {}
var bots: Array[Bot] = [Bot.new(), Bot.new(), Bot.new()]
var rank := 0
var mech := {}
var piloting := false
var ready_in := 0.0
var remaining := 0.0
var echo_flight := false
var slams := 0
var launched := 0
var landed := 0
var beams := 0
var heals := 0.0
var catches := 0
var _origin := Vector2.ZERO
var _now := 0.0
var _running := false
var _board := false
var board_age := -1.0
var board_art: RefCounted
var _board_voice: AudioStreamPlayer
var _tank_goal: Node2D
var _drawn: Array[Node2D] = []
var _linked_ids := {}
var _taunt_cd := 0.0
var _scan_cd := 0.0
var _lance_cd := 0.0
var _aim_left := 0.0
var _echo_left := 0.0
var _salvo_cd := 0.0
var _heal_cd := 2.0
var _cannon_cd := 0.0
var _arm_cd := 0.0
var _age := -1.0
var _hits := 0
var _caught: Node2D
# Counter guardians are linked to the arm's contacts, never physically held.
var _counter_target: Node2D
var _from := Vector2.ZERO
var _facing := Vector2.RIGHT
var _body_layer := 1
var _walking := false
var _flight := 0.0
var _hud: CanvasLayer
var _button: Button
var _display := ""
var _ui_cd := 0.0
var _pool: Array[Rocket] = []
var _fx: Array[Pulse] = []
var _next := 0
var _bins := PackedInt32Array()
var _warned := false

func _ready() -> void:
	hostile = game.has_meta(&"mirror_target")
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_physics_process(false)
	set_process_unhandled_key_input(false)

static func stats_for(id: String, n: int) -> Dictionary:
	return STATS.spec(STATS.IDS.find(id),n)

func set_forged_stats(id: String, n: int, stats: Dictionary) -> void:
	var i := STATS.IDS.find(id)
	if i < 0: return
	if _pool.is_empty() and n > 0:
		for k in 8: _pool.append(Rocket.new())
		for k in 28: _fx.append(Pulse.new())
		_bins.resize(ANGLES + 1)
	var b := bots[i]
	if n <= 0:
		levels.erase(id)
		profiles.erase(id)
		_retire(i)
		b.lv = 0
		b.cooldown = 0
		b.data = {}
		if i == 1: _clear_rockets()
	else:
		levels[id] = n
		profiles[id] = stats
		# A live upgrade preserves damage and time spent, not a free resummon.
		if b.hp > 0:
			b.hp = maxf(1,b.hp+float(stats.hp)-float(b.data.hp))
			b.life = maxf(0.01,b.life+float(stats.life)-float(b.data.life))
		b.lv = n
		b.data = stats
	var old := rank
	rank = mini(bots[0].lv,mini(bots[1].lv,bots[2].lv))
	if rank != old:
		if rank == 0:
			_disembark(false)
			ready_in = 0
			_board = false
			if _hud: _hud.hide()
		elif not hostile and not _hud: _make_hud()
		if piloting: remaining += float(STATS.spec(3,rank).life)-float(mech.life)
		mech = STATS.spec(3,rank)
		set_process_unhandled_key_input(rank>0 and not hostile)
	if levels.is_empty(): clear_combat_effects()
	set_physics_process(not levels.is_empty())

func reset() -> void:
	clear_combat_effects()
	levels.clear()
	profiles.clear()
	for b in bots:
		b.lv = 0
		b.data = {}
	rank = 0
	mech = {}
	set_physics_process(false)
	set_process_unhandled_key_input(false)
	slams = 0
	catches = 0
	launched = 0
	landed = 0
	beams = 0
	heals = 0

func clear_combat_effects() -> void:
	_running = false
	_disembark(false)
	_clear_taunt()
	_clear_rockets()
	for b in bots:
		b.life = 0
		b.hp = 0
		b.cooldown = 0
		b.hurt = 0
	for p in _fx: p.left = 0
	_tank_goal = null
	_board = false
	ready_in = 0
	_aim_left = 0
	_echo_left = 0
	_taunt_cd = 0
	_scan_cd = 0
	_ui_cd = 0
	_now = 0
	if _hud: _hud.hide()
	queue_redraw()

func _clear_rockets() -> void:
	for r in _pool:
		r.target = null
		r.flying = false

func _make_hud() -> void:
	# One voice and one renderer, allocated once for a complete player set.
	board_art = BOARDING_ART.new()
	_board_voice = AudioStreamPlayer.new()
	_board_voice.name = "AtlasIgnition"
	_board_voice.stream = BOARDING_CUE
	_board_voice.volume_db = -7.0
	AudioManager.configure_sfx(_board_voice)
	add_child(_board_voice)
	_hud = CanvasLayer.new()
	_hud.layer = 8
	_hud.hide()
	add_child(_hud)
	_button = Button.new()
	_button.name = "PilotAtlas"
	_button.focus_mode = Control.FOCUS_NONE
	_button.icon = ATLAS_ICON
	_button.expand_icon = true
	_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_button.pressed.connect(request_board)
	_hud.add_child(_button)
	_button.add_to_group(&"atlas_pilot_button")
	get_viewport().size_changed.connect(_fit)
	_fit()

func _fit() -> void:
	var scale_ui := LAYOUT.display_scale(self)
	var vp := get_viewport_rect().size
	UiFonts.apply_to_button(_button,roundi(14*scale_ui),true)
	_button.add_theme_constant_override("icon_max_width",roundi(31*scale_ui))
	_button.size = Vector2(102,44)*scale_ui
	_button.position = Vector2((vp.x-_button.size.x)*0.5,vp.y-_button.size.y-13*scale_ui)
	_button.pivot_offset = _button.size*0.5

func _update_button() -> void:
	if not _hud or rank<=0: return
	_hud.visible = _running and game.visible and _may_board()
	var time := maxf(0,remaining)*_life_scale(3) if piloting else ready_in
	var caption := "%.1fs" % time if piloting or time>0 else L10n.text("登机")+" F"
	if caption != _display:
		_display = caption
		_button.text = caption
		_button.disabled = piloting or ready_in>0
		_button.self_modulate = LIME if ready_in<=0 else Color.WHITE

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed and event.pressed and not event.echo and (event.physical_keycode==KEY_F or event.keycode==KEY_F):
		request_board()

func _may_board() -> bool:
	if not hostile and game.player.reversal != null: return false
	# The stationary siege prevents movement, but permits all weapon skills.
	return not game.player.movement_locked or game.trials.kind=="wooden"

func request_board() -> void:
	if not hostile and rank>0 and not piloting and ready_in<=0 and _may_board() and game.variety._battle_active():
		_board = true

func _deploy(i: int) -> void:
	var b := bots[i]
	b.pos = _origin + ORBIT[i]
	b.hp = b.data.hp
	b.life = b.data.life
	b.saved = false
	b.shield = 0
	b.hurt = 0
	b.walking = false
	if i==1:
		_lance_cd = 0.5
		_salvo_cd = 0.36
		_aim_left = 0
		_echo_left = 0
	elif i==2: _heal_cd = 2
	_pulse(&"spawn",b.pos,32,[GOLD,CYAN,MINT][i])

func _retire(i: int) -> void:
	var b := bots[i]
	if b.hp>0: _pulse(&"spawn",b.pos,26,GOLD)
	b.hp = 0
	b.life = 0
	b.cooldown = b.data.get("cd",0)
	if i==0:
		_clear_taunt()
		_tank_goal = null
		_taunt_cd = 0
	elif i==1:
		_aim_left = 0
		_echo_left = 0

func bastion_position() -> Vector2: return bots[0].pos
func bastion_alive() -> bool: return _running and bots[0].hp>0
func hurt_bastion(amount: float) -> void: _hurt_bot(0,amount)
func grabbing() -> bool: return _age>=0.0
func pilot_speed() -> float: return mech.speed

func _linked(i: int) -> bool:
	var h := bots[2]
	return h.hp>0 and h.pos.distance_squared_to(_origin if i==3 else bots[i].pos)<=float(h.data.range)*float(h.data.range)

func _life_scale(i: int) -> float:
	if not _linked(i): return 1
	return 1.0 + float(bots[2].data.extra)/float(mech.life if i==3 else bots[i].data.life)

func _power(d: float, i: int) -> float:
	return roundf(d*(1.0+float(bots[2].data.buff))) if _linked(i) else roundf(d)

func _defense(i: int) -> float:
	var base: float = mech.dr if i==3 else bots[i].data.dr
	return (1.0-base)*(1.0-float(bots[2].data.armor) if _linked(i) else 1.0)

func _awakened(i: int) -> bool:
	return bots[i].lv >= 9 or game.player.awakened.has(STATS.IDS[i])

func _hurt_bot(i: int, amount: float) -> void:
	var b := bots[i]
	if b.hp<=0 or b.shield>0 or amount<=0: return
	b.hp -= amount*_defense(i)
	b.hurt = 0.12
	if i==0 and _awakened(0) and not b.saved and b.hp<=0.30*float(b.data.hp):
		b.saved = true
		b.shield = 2
		b.hp = maxf(1,b.hp)
	if b.hp<=0: _retire(i)

func pilot_hit(amount: float) -> float:
	if hostile and bastion_alive() and game.target.summon_taunter==self:
		# The hero remains player-controlled. During taunt the Bastion intercepts
		# part of the blow instead of redirecting the user's manual inputs.
		var redirected := minf(amount*0.5,bots[0].hp/_defense(0))
		hurt_bastion(redirected)
		amount -= redirected
	return amount*_defense(3) if piloting else amount

func _active(a: Node2D) -> bool:
	if not is_instance_valid(a) or not CombatTargets.accepts(a,game): return false
	if a.has_method("vulnerable") and not a.vulnerable(): return false
	if "boss_current_health" in a: return a.boss_current_health>0 and not a.is_dying
	return not ("health" in a) or a.health>0

func _strike(a: Node2D,amount: float,direction: Vector2, attack: StringName = &"atlas_slam") -> void:
	if _running and _active(a):
		a.apply_hit({"attack":attack,"damage":amount,"direction":direction,"source":self,"hitstop":false,"budget_impact":true})

func _blast(center: Vector2,radius: float,amount: float,skip: Node2D=null, knock := 0.0, attack: StringName = &"atlas_cannon") -> void:
	for a in CombatTargets.in_radius(center,radius*radius,game):
		if not _running: return
		if not is_instance_valid(a) or a==skip: continue
		var direction := center.direction_to(a.global_position)
		_strike(a,amount,direction,attack)
		if knock>0 and _running and is_instance_valid(a) and a.has_method("apply_blast_impulse") and _active(a):
			a.apply_blast_impulse(direction*knock,0.24)

func _clear_taunt() -> void:
	for a in _drawn:
		if is_instance_valid(a): CONTROL.clear_taunt(a,self)
	_drawn.clear()

func _taunt() -> void:
	var b := bots[0]
	var radius: float = b.data.range
	var covered := CombatTargets.in_radius(b.pos,radius*radius,game)
	# A staying enemy must not reacquire aggro/cancel attacks every poll.
	_linked_ids.clear()
	for a in covered: _linked_ids[a.get_instance_id()] = true
	for a in _drawn:
		if is_instance_valid(a) and not _linked_ids.has(a.get_instance_id()):
			CONTROL.clear_taunt(a,self)
	_drawn = covered
	var distance := INF
	_tank_goal = null
	for a in _drawn:
		if a.get(&"summon_taunter")!=self or a.get(&"summon_shred")!=b.data.shred:
			CONTROL.taunt(a,self,b.data.shred)
		var d := a.global_position.distance_squared_to(b.pos)
		if d<distance:
			distance = d
			_tank_goal = a
	if not _tank_goal: _tank_goal = CombatTargets.nearest_hittable(b.pos,360*360,game)

func _move(b: Bot, goal: Vector2, dt: float, stop: float) -> void:
	var shift := goal-b.pos
	b.walking = shift.length_squared()>stop*stop
	if not b.walking: return
	var dir := shift.normalized()
	b.pos += dir*minf(shift.length()-stop,float(b.data.speed)*dt)
	b.aim = dir

func _heal() -> void:
	var h := bots[2]
	_pulse(&"heal",h.pos,h.data.range,MINT,0.61)
	for i in 4:
		if i!=3 and bots[i].hp<=0: continue
		if not _linked(i): continue
		var cap: float = game.player.max_player_health if i==3 else bots[i].data.hp
		var amount: float = h.data.heal
		if _awakened(2) and (i!=3 or piloting): amount+=roundf(cap*0.08)
		if i==3:
			heals+=game.player.heal(amount)
		else:
			var gain := minf(cap-bots[i].hp,amount)
			if gain>0:
				bots[i].hp+=gain
				heals+=gain
				_pulse(&"plus",bots[i].pos-Vector2(0,33),6,MINT,0.46)

func _tick_bots(dt: float) -> void:
	for i in 3:
		var b := bots[i]
		if b.lv==0: continue
		if b.hp<=0:
			b.cooldown -= dt
			if b.cooldown<=0: _deploy(i)
	for i in 3:
		var b := bots[i]
		if b.hp<=0: continue
		b.life -= dt/_life_scale(i)
		if b.life<=0:
			_retire(i)
			continue
		b.shield = maxf(0,b.shield-dt)
		b.hurt = maxf(0,b.hurt-dt)
		if b.pos.distance_squared_to(_origin)>690*690: b.pos = _origin+ORBIT[i]
		if i==0:
			_taunt_cd-=dt
			if _taunt_cd<=0:
				_taunt_cd+=0.16
				_taunt()
			var follow := not is_instance_valid(_tank_goal) or b.pos.distance_squared_to(_origin)>pow(float(b.data.range)+100,2)
			_move(b,_origin if follow else _tank_goal.global_position,dt,65 if follow else 24)
		elif i==1:
			_tick_lance(b,dt)
			if not _running: return
		else:
			_move(b,_origin+ORBIT[2],dt,7)
			_heal_cd-=dt
			if _heal_cd<=0:
				_heal_cd+=2
				_heal()
	# No extra physics bodies. Contact wounds only affect exposed supports.
	_scan_cd-=dt
	if not hostile and _scan_cd<=0:
		_scan_cd = 0.52
		for i in [1,2]:
			var b := bots[i]
			if b.hp<=0: continue
			var near := CombatTargets.nearest_hittable(b.pos,25*25,game)
			if near and near.get("summon_taunter")!=self and near!=_caught:
				_hurt_bot(i,near.get_touch_damage() if near.has_method("get_touch_damage") else 32)

# Difference array of angular intervals: all targets contribute to the lanes
# they overlap. Linear in the number of enemies, even in a dense horde.
func _lane(at: Vector2, reach: float, width: float) -> Vector2:
	_bins.fill(0)
	var best := 0
	var unit := TAU/ANGLES
	for a in CombatTargets.in_radius(at,reach*reach,game):
		if a==_caught or (a.has_method("vulnerable") and not a.vulnerable()): continue
		var d := a.global_position-at
		var body := 16.0 if "boss_current_health" in a else 9.0
		var theta := d.angle()
		var alpha := asin(minf(1,(width*0.5+body)/maxf(1,d.length())))
		var lo := posmod(ceili((theta-alpha)/unit),ANGLES)
		var hi := posmod(floori((theta+alpha)/unit),ANGLES)
		_bins[lo]+=1
		_bins[hi+1]-=1
		if lo>hi: _bins[0]+=1
	var count := 0
	var run := 0
	var longest := 0
	var middle := 0.0
	# Pick the center of the widest best-angle interval. This also keeps
	# a single moving target inside the beam during the locked telegraph.
	for j in ANGLES:
		count+=_bins[j]
		if count>best:
			best = count
			longest = 0
			run = 0
		if count==best and best>0:
			run+=1
			if run>longest:
				longest = run
				middle = j-(run-1)*0.5
		else: run = 0
	if best==0: return Vector2.ZERO
	# The best interval can straddle angle zero.
	if count==best and _bins[0]==best and run<ANGLES:
		var front := 1
		while front<ANGLES-run and _bins[front]==0: front+=1
		if front+run>longest: middle = (front-run-1)*0.5
	return Vector2.from_angle(middle*unit)

func _beam(b: Bot,echo: bool) -> void:
	var at := b.pos
	var reach: float = b.data.range
	var width: float = b.data.width
	var damage := _power(float(b.data.dmg)*(0.5 if echo else 1.0),1)
	var start := at+ART.lance_muzzle(b.lv,b.aim,_now)
	_pulse(&"beam",start,width,CYAN,0.20,at+b.aim*reach-ARM)
	beams+=1
	AudioManager.attacks.cast("rune_bolt")
	for a in CombatTargets.in_radius(at,reach*reach,game):
		if not _running: return
		if not is_instance_valid(a): continue
		var d := a.global_position-at
		var body := 16.0 if "boss_current_health" in a else 9.0
		if a!=_caught and d.dot(b.aim)>=0 and absf(d.cross(b.aim))<=width*0.5+body:
			_strike(a,damage,b.aim,&"bot_laser")

func _tick_lance(b: Bot,dt: float) -> void:
	_lance_cd -= dt
	_salvo_cd -= dt
	if b.data.missiles>0 and _salvo_cd<=0:
		_salvo_cd = float(b.data.rocketCd) if _salvo(b) else 0.17
	if _echo_left>0:
		_echo_left-=dt
		if _echo_left<=0: _beam(b,true)
		return
	if _aim_left>0:
		_aim_left-=dt
		if _aim_left<=0:
			_lance_cd = float(b.data.rate)-0.35
			_echo_left = 0.22 if _awakened(1) else 0.0
			_beam(b,false)
		return
	_move(b,_origin+ORBIT[1],dt,4)
	if _lance_cd<=0:
		var dir := _lane(b.pos,b.data.range,b.data.width)
		if dir==Vector2.ZERO:
			_lance_cd = 0.14
		else:
			b.aim = dir
			_aim_left = 0.35
			b.walking = false

func _salvo(b: Bot) -> bool:
	var reach: float = b.data.range
	var targets := CombatTargets.in_radius(b.pos,reach*reach,game)
	var first := -1
	var best := -INF
	for j in targets.size():
		var a := targets[j]
		if a==_caught or not _active(a): continue
		var offset := a.global_position-b.pos
		var score := b.aim.dot(offset.normalized())-offset.length()/reach
		if "boss_current_health" in a: score+=3
		if score>best:
			first = j
			best = score
	if first<0: return false
	var total: int = b.data.missiles
	var i := 0
	for r in _pool:
		if r.flying: continue
		var t := targets[(first+i)%targets.size()]
		if t==_caught or not _active(t): t = targets[first]
		r.target = t
		r.age = 0
		r.seek_at = 0
		r.height = 27
		r.flying = true
		r.radius = b.data.rocketRadius
		r.dmg = _power(b.data.rocketDmg,1)
		var lane := i-(total-1)*0.5
		r.pos = b.pos+Vector2(lane*6,0)
		r.dir = Vector2.from_angle((t.global_position-r.pos).angle()+(0.76 if lane==0 else lane*0.82))
		i+=1
		launched+=1
		if i>=total: break
	return true

func _rockets(dt: float) -> void:
	for r in _pool:
		if not r.flying: continue
		r.age+=dt
		if not is_instance_valid(r.target) or not _active(r.target) or r.target==_caught:
			# Search immediately after a kill, then throttle empty searches between waves.
			r.target = null
			if r.age>=r.seek_at:
				r.target = CombatTargets.nearest_hittable(r.pos,480*480,game,{_caught:true} if is_instance_valid(_caught) else {})
				r.seek_at = 0.0 if r.target else r.age+0.12
		var delta := Vector2.ZERO
		if is_instance_valid(r.target):
			delta = r.target.global_position-r.pos
			var turn := (5.0+minf(9,r.age*14))*dt
			r.dir = r.dir.rotated(clampf(r.dir.angle_to(delta),-turn,turn))
		var step := minf(330,135+r.age*275)*dt
		r.pos += r.dir*step
		r.height = (24.0+24.0*minf(1,r.age*4))*minf(1,maxf(delta.length()/90,1-r.age*4))
		if (r.target and r.age>0.12 and delta.length_squared()<pow(step+10,2)) or r.age>=2.7 or (not r.target and r.age>0.4):
			r.flying = false
			r.target = null
			landed+=1
			_pulse(&"blast",r.pos,r.radius,GOLD,0.34)
			_blast(r.pos,r.radius,r.dmg,null,0.0,&"bot_rocket")
			if not _running: return

func _body() -> Node2D:
	return game.boss.mirror if hostile else game.player.animated_sprite_2d

func _embark() -> void:
	_board = false
	piloting = true
	remaining = mech.life
	_arm_cd = 0.60 if hostile else 0.18
	_cannon_cd = 0.46
	# Stuns and pocket rolls own the sprite's visible flag. Hide only its
	# canvas layer so either effect can finish before or after disembarking.
	_body_layer = _body().visibility_layer
	_body().visibility_layer = 0
	if not hostile:
		game.player.atlas = self
		if not game.player.movement_locked:
			game.player.can_dasing_timer.stop()
			game.player.can_dash = true
		board_age = 0.0
		_board_voice.play()
	else:
		# The mirror keeps its own telegraphed attack and warning schedule.
		_pulse(&"spawn",_origin,68,LIME,0.48)
		AudioManager.attacks.cast("pulse_aura")
	_ui_cd = 0

func _tick_boarding(dt: float) -> bool:
	# Animation is local to the player. Both world movement and weapons stay
	# live. An actual dash takes precedence, even before the hatch closes.
	if game.player.atlas_air > 0.0:
		board_age = -1.0
		_board_voice.stop()
		return false
	var previous := board_age
	board_age += dt
	if previous < TOUCHDOWN and board_age >= TOUCHDOWN:
		game.combat_feedback.camera_impulse(2.65,Vector2.DOWN)
	if board_age < BOARD_TIME: return true
	board_age = -1.0
	_facing = Vector2.DOWN
	return false

func _release() -> void:
	if is_instance_valid(_caught): CONTROL.release(_caught,self)
	_caught = null
	_counter_target = null
	_age = -1
	_hits = 0

func _disembark(recharge: bool) -> void:
	board_age = -1.0
	if _board_voice: _board_voice.stop()
	_release()
	echo_flight = false
	_flight = 0
	_warned = false
	if not piloting: return
	piloting = false
	remaining = 0
	if is_instance_valid(game) and is_instance_valid(game.player):
		if not hostile:
			game.player.exit_atlas()
			if recharge: game.player.hurt_lock = maxf(game.player.hurt_lock,0.50)
		if (not hostile or is_instance_valid(game.boss)) and is_instance_valid(_body()): _body().visibility_layer = _body_layer
	if recharge:
		ready_in = mech.cd
		_pulse(&"spawn",_origin,65,LIME)
	_ui_cd = 0

func land(at: Vector2) -> void:
	echo_flight = false
	if not piloting: return
	var empowered := _awakened(0) and _awakened(1) and _awakened(2)
	var radius := 120.0 if empowered else 80.0
	_pulse(&"land",at,radius,LIME,0.42)
	game.combat_feedback.camera_impulse(2.5,Vector2.DOWN)
	_blast(at,radius,_power(float(mech.dmg)*(2.0 if empowered else 1.0),3),null,450.0,&"atlas_slam")

func _grab() -> void:
	var reach: float = mech.grabRange
	var winner: Node2D
	var resisted := false
	var score := INF
	for t in CombatTargets.in_radius(_origin,reach*reach,game):
		var d := _origin.distance_squared_to(t.global_position)
		if "boss_current_health" in t: d-=150000
		elif t.get(&"is_elite"): d-=60000
		if d >= score: continue
		var counter: bool = t.has_method("counters_control") and t.counters_control()
		if counter or CONTROL.can_grab(t):
			score = d
			winner = t
			resisted = counter
	if winner and (resisted or CONTROL.try_grab(winner,self)):
		_age = 0
		_hits = 0
		_from = winner.global_position
		_counter_target = winner if resisted else null
		_caught = null if resisted else winner
		_arm_cd = mech.grabCd
		if not resisted: catches+=1
	else: _arm_cd = 0.70 if hostile else 0.14

func _pose_captive(age: float) -> void:
	if not is_instance_valid(_caught) or not CONTROL.is_held(_caught,self):
		_caught = null
		return
	var hand := _origin + ART.grip_offset(age)
	var pose := ART.load_pose(age)
	# Bend the loose ends toward the pivot as the wrist sweeps past it.
	var curve := hand.direction_to(_origin).dot(Vector2.from_angle(pose.z).orthogonal())
	CONTROL.move_held(_caught, _from.lerp(hand, ART.pull(age)), pose.x, pose.y, pose.z, ART.looking(age), curve, age)


func _swing(dt: float) -> void:
	_age += dt
	# Sample each crossed contact before applying damage. Even a long step
	# must not skip a hit or strike while the captive is already on the rise.
	while _hits < STATS.SLAM_COUNT and _age >= ART.impact_age(_hits + 1):
		_hits += 1
		_pose_captive(ART.impact_age(_hits))
		_slam()
		if not _running or not grabbing(): return
	if _age >= STATS.GRAB_TIME:
		_release()
	else:
		_pose_captive(_age)


func _slam() -> void:
	slams += 1
	var last := _hits == STATS.SLAM_COUNT
	var at := _origin + ART.contact(_hits)
	var held := _caught
	# A wall can constrain a carried boss or the mirror's player. Keep
	# sparks, the crack and the damage disc on that same ground contact.
	if is_instance_valid(held) and CONTROL.is_held(held,self):
		at += held.global_position - (_origin + ART.grip_offset(ART.impact_age(_hits)))
	elif is_instance_valid(_counter_target) and _active(_counter_target) and _counter_target.counters_control():
		# The ward steals energy at each contact. Keep the blast at the
		# fist and exclude the linked body from a second hit by the disc.
		held = _counter_target
	else:
		held = null
	var amount := _power(float(mech.slamDmg)*(1.5 if last else 0.75),3)
	_pulse(&"final" if last else &"slam",at,mech.slamRadius,LIME,0.46 if last else 0.32)
	game.combat_feedback.camera_impulse(2.9 if last else 1.4,Vector2.DOWN)
	game.combat_feedback.spray(at,Vector2.UP,GOLD,8 if last else 4,86)
	AudioManager.attacks.cast("axe" if last else "cross_blade")
	if held != null: _strike(held,amount,Vector2.DOWN)
	# A fatal hit finishes as ground strikes, without double hitting the captive.
	if not _running or not grabbing(): return
	if is_instance_valid(held) and held == _counter_target and held.counter_control():
		_pulse(&"siphon",at,4,GamePalette.HEAL_GREEN,0.22,held.global_position-Vector2(0,24))
	_blast(at,mech.slamRadius,amount,held if is_instance_valid(held) else null,112.0,&"atlas_slam")

func _tick_pilot(dt: float) -> void:
	if rank<=0: return
	if not piloting:
		ready_in = maxf(0,ready_in-dt)
		if ready_in<=0 and (hostile or _board) and not game.player.dashing and _may_board():
			_embark()
		else: return
	# Never spend the playable battery or start a grab during a landing.
	if board_age>=0.0 and _tick_boarding(dt): return
	remaining -= dt/_life_scale(3)
	_arm_cd -= dt
	_cannon_cd -= dt
	var air: float = game.boss.left if hostile and echo_flight else (0.0 if hostile else game.player.atlas_air)
	var u := clampf(air/0.72,0,1)
	_flight = 4.0*u*(1-u)
	if air>0:
		_warned = false
		return
	if grabbing():
		_swing(dt)
		return
	if remaining<=0:
		_disembark(true)
		return
	if hostile and not game.boss.atlas_arm_available():
		_warned = false
		return
	if _arm_cd<=0:
		# Each hostile attempt consumes its own warning, including a whiff.
		if _warned or (not hostile and remaining*_life_scale(3)>=STATS.GRAB_TIME):
			_warned = false
			_grab()
			if grabbing(): return
		elif hostile and remaining*_life_scale(3)>=STATS.GRAB_TIME+0.42 and _origin.distance_squared_to(game.target.global_position)<=mech.grabRange*mech.grabRange:
			_pulse(&"warn",_origin,mech.grabRange,HOT,0.42)
			_warned = true
			_arm_cd = 0.42
	if _cannon_cd<=0:
		var reach: float = mech.range
		var target := CombatTargets.nearest_hittable(_origin,reach*reach,game)
		if target:
			var at := target.global_position
			_facing = _origin.direction_to(at)
			_pulse(&"cannon",_origin+Vector2(0,-38),7,LIME,0.15,at-ARM)
			_pulse(&"blast",at,48,LIME,0.28)
			_cannon_cd = mech.rate
			_blast(at,48,_power(mech.dmg,3))
		else: _cannon_cd = 0.14

func _pulse(kind: StringName, at: Vector2, radius: float, color: Color, duration := 0.3, end := Vector2.ZERO) -> void:
	if _fx.is_empty(): return
	var p := _fx[_next]
	_next = (_next+1)%_fx.size()
	p.at = at
	p.end = end
	p.kind = kind
	p.radius = radius
	p.color = HOT if hostile else color
	p.left = duration
	p.duration = duration

func _physics_process(dt: float) -> void:
	if not game.variety._battle_active():
		if _running: clear_combat_effects()
		return
	var pos: Vector2 = game.player.global_position
	_walking = _running and _origin.distance_squared_to(pos)>0.02
	if _walking: _facing = _origin.direction_to(pos)
	_origin = pos
	_running = true
	_now += dt
	for p in _fx:
		if p.left>0: p.left-=dt
	_tick_bots(dt)
	if not _running: return
	_tick_pilot(dt)
	if not _running: return
	_rockets(dt)
	if not _running: return
	if _hud and rank>0:
		_ui_cd-=dt
		if _ui_cd<=0:
			_ui_cd = 0.10
			_update_button()
	queue_redraw()

func _draw() -> void:
	if _running: preload("res://script/summon_fx.gd").paint(self)
