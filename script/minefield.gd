extends Node2D
# One fixed nine-slot array, shared actor snapshot; no proximity Areas or particle nodes.
const FIELD_SHEET := preload("res://rogge_art/environment-ui/field.png")
const CASE_SIZE := Vector2(36,28)
const COUNT := 9
const GAP := 96.0
const TOUCH := 16.0
const RADIUS := 44.0
const FUSE := 0.16
const FUSE_SOUND := preload("res://assest/sounds/terrain_mine_fuse.wav")
const EMPTY_SOUND := preload("res://assest/sounds/terrain_mine_empty.wav")
const RESPAWN := 3.0
const ARM := 1.0
const FOOT := Vector2(0,12)
const MAX_ACTORS := 512
var mines: Array[Dictionary] = []
var _clock := 0.0
var _stage := -1
var _running := false
var _scan_left := 0.0
var _player_at := Vector2.ZERO
var _previous: Dictionary = {}
var _next_positions: Dictionary = {}
var _due: Array[int] = []
var _indices := PackedInt32Array()
var _directions := PackedVector2Array()
var _redraw_left := 0.0
var _last_blast := -1.0
var _active_until := -1.0
var _animated := false
var _targets: Array[Node2D] = []
var _positions := PackedVector2Array()
var _pushed: Dictionary = {}
var _audio := preload("res://script/terrain_audio.gd").new(
	preload("res://assest/sounds/terrain_mine.wav"),
	preload("res://assest/sounds/terrain_mine_player.wav"), -10.0)
var detonations := 0
var hits := 0
var _bounds := Rect2()
@onready var weather: Node = get_parent()
@onready var game: Node = weather.get_parent()

func _ready() -> void:
	z_index = -6
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_indices.resize(MAX_ACTORS)
	_directions.resize(MAX_ACTORS)
	add_child(_audio)
	stop()

func reset_run() -> void:
	stop()
	mines.clear()
	_stage = -1
	detonations = 0
	hits = 0

func stop() -> void:
	for reference in _pushed.values():
		var actor = reference.get_ref()
		if is_instance_valid(actor): actor.clear_terrain_impulse()
	_pushed.clear()
	_running = false
	_clock = 0
	_previous.clear()
	_next_positions.clear()
	_redraw_left = 0.0
	_last_blast = -1.0
	_active_until = -1.0
	_animated = false
	_targets.clear()
	_positions.clear()
	_scan_left = 0
	for mine in mines:
		mine.fuse = -1.0
		mine.ready = ARM
		mine.blast = -1.0
	_audio.reset()
	hide()
	queue_redraw()

func player_damage() -> float: return 24.0+3.0*maxi(0,weather.stage-1)
func enemy_damage() -> float: return player_damage()*3.0

func _layout() -> void:
	var view: Rect2 = get_viewport().get_canvas_transform().affine_inverse()*get_viewport().get_visible_rect()
	var center := view.get_center()
	# The array remains central, but the opening position sits between rows/columns.
	var p: Vector2 = game.player.global_position+FOOT
	var near := ((p-center)/GAP).round().clamp(Vector2(-1,-1),Vector2.ONE)
	if (center+near*GAP).distance_squared_to(p)<(TOUCH+20)*(TOUCH+20):
		center += Vector2(GAP*0.5,GAP*0.5)
	if mines.is_empty():
		for i in COUNT:
			mines.append({"at":Vector2.ZERO,"ready":0.0,"fuse":-1.0,"blast":-1.0})
	for i in COUNT:
		var mine := mines[i]
		mine.at = center+Vector2(i%3-1,i/3-1)*GAP
		mine.ready = _clock+ARM
		mine.fuse = -1.0
		mine.blast = -1.0
	_bounds = Rect2(center-Vector2.ONE*(GAP+80),Vector2.ONE*(GAP+80)*2)
	_previous.clear()
	_redraw_left = 0.0
	_active_until = -1.0
	_animated = false
	RunDiagnostics.mark_transition("mine_layout",{"stage":weather.stage})

# The grid is fixed in world space. Test just the cells intersecting the
# segment's dilated bounding box, then use the original swept circle test.
func _sweep(before: Vector2, after: Vector2) -> void:
	if before.distance_squared_to(after)>300*300: before = after
	var origin: Vector2 = mines[0].at
	var b := (after-origin)/GAP
	if before.distance_squared_to(after)<(GAP*0.5-TOUCH)*(GAP*0.5-TOUCH):
		# Any center that can be touched is strictly within half a cell of
		# the endpoint. Check that candidate only, including tangential hits.
		var x := roundi(b.x)
		var y := roundi(b.y)
		if x<0 or x>2 or y<0 or y>2: return
		var index := y*3+x
		var mine := mines[index]
		if _clock>=float(mine.ready) and _touch(before,after,mine.at): _trigger(index)
		return
	var a := (before-origin)/GAP
	var pad := Vector2.ONE*(TOUCH/GAP+0.00001)
	var lo := (a.min(b)-pad).ceil()
	var hi := (a.max(b)+pad).floor()
	var x0 := maxi(0,int(lo.x))
	var x1 := mini(2,int(hi.x))
	if x0>x1: return
	for y in range(maxi(0,int(lo.y)),mini(2,int(hi.y))+1):
		for x in range(x0,x1+1):
			var index := y*3+x
			var mine := mines[index]
			if _clock>=float(mine.ready) and _touch(before,after,mine.at): _trigger(index)

func _touch(before: Vector2, after: Vector2, point: Vector2) -> bool:
	if before.distance_squared_to(after)>300*300: before = after
	return Geometry2D.get_closest_point_to_segment(point,before,after).distance_squared_to(point)<=TOUCH*TOUCH

func _trigger(index: int) -> void:
	var mine := mines[index]
	if _clock<float(mine.ready) or float(mine.fuse)>=0: return
	_audio.warn(_clock,FUSE_SOUND)
	mine.fuse = _clock+FUSE
	_active_until = maxf(_active_until,float(mine.fuse))
	_redraw_left = 0.0
	mine.ready = _clock+RESPAWN # Measured from trigger, not from end of the blast animation.

func _snapshot() -> void:
	_targets.clear()
	CombatTargets.fill_in_bounds(_bounds,game,_targets)
	if _targets.size()>MAX_ACTORS: _targets.resize(MAX_ACTORS)
	_positions.resize(_targets.size())
	for i in _targets.size(): _positions[i] = _targets[i].global_position+FOOT

func _trigger_contacts() -> void:
	_next_positions.clear()
	for i in _targets.size():
		var id := _targets[i].get_instance_id()
		var at := _positions[i]
		var before: Vector2 = _previous.get(id,at)
		_next_positions[id] = at
		_sweep(before,at)
	var swap := _previous
	_previous = _next_positions
	_next_positions = swap

func _blast_batch(indices: Array[int]) -> void:
	# Freeze every hit target before any death/reward callbacks; no explosion-to-mine chain.
	var count := 0
	_active_until = _clock+0.36
	for index in indices:
		mines[index].fuse = -1.0
		mines[index].blast = _clock+0.36
		detonations += 1
	for i in _targets.size():
		for index in indices:
			var offset: Vector2 = _positions[i]-mines[index].at
			if offset.length_squared()>RADIUS*RADIUS: continue
			_indices[count] = i
			_directions[count] = offset.normalized() if not offset.is_zero_approx() else Vector2.UP
			count += 1
			break # At most one hit/impulse for simultaneous overlapping blasts.
	if _clock-_last_blast>=1.0 or count>=12:
		RunDiagnostics.mark_transition("mine_blast",{"mines":indices.size(),"hits":count})
		_last_blast = _clock
	var player_hit := false
	var p: Node = game.player
	if p.player_health>0 and not p.movement_locked and not p.is_dash_invulnerable() and not p.arsenal_shield_active and p.hurt_lock<=0:
		for index in indices:
			var offset: Vector2 = p.global_position+FOOT-mines[index].at
			if offset.length_squared()>RADIUS*RADIUS: continue
			player_hit = true
			_audio.impact(_clock,true,count)
			p.receive_attack(player_damage())
			if p.player_health>0:
				p.apply_terrain_impulse((offset.normalized() if not offset.is_zero_approx() else Vector2.UP)*260)
				_pushed[p.get_instance_id()] = weakref(p)
			break
	if not player_hit:
		if count==0: _audio.miss(_clock,EMPTY_SOUND)
		else: _audio.impact(_clock,false,count)
	for i in count:
		if not _running or not weather.surface.active(): return
		var actor := _targets[_indices[i]]
		var direction := _directions[i]
		if not is_instance_valid(actor) or actor.is_queued_for_deletion(): continue
		actor.apply_hit({"damage":enemy_damage(),"direction":direction,"effect":"landmine","from_status":true,"damage_is_final":true,"terrain_feedback":true,"source":self})
		hits += 1
		if not weather.surface.active(): return
		if is_instance_valid(actor) and actor.has_method("apply_terrain_impulse"):
			actor.apply_terrain_impulse(direction*360)
			_pushed[actor.get_instance_id()] = weakref(actor)

func _physics_process(delta: float) -> void:
	if get_tree().paused: return
	if not weather.hazard_enabled(weather.Hazard.MINES):
		if _running: stop()
		return
	if not _running or _stage!=weather.stage:
		stop()
		_running = true
		if mines.is_empty() or _stage!=weather.stage: _layout()
		_stage = weather.stage
		_player_at = game.player.global_position+FOOT
		show()
	_clock += maxf(delta,0)
	var p: Vector2 = game.player.global_position+FOOT
	if p.distance_squared_to(_bounds.get_center())>650*650:
		var view: Rect2 = get_viewport().get_canvas_transform().affine_inverse()*get_viewport().get_visible_rect()
		if not view.grow(100).intersects(_bounds):
			_layout()
			_player_at = p
	_due.clear()
	for i in mines.size():
		if float(mines[i].fuse)>=0 and _clock>=float(mines[i].fuse): _due.append(i)
	_sweep(_player_at,p)
	_player_at = p
	_scan_left -= delta
	if _scan_left<=0 or not _due.is_empty():
		_scan_left = 0.1
		_snapshot()
		_trigger_contacts()
		if not _due.is_empty(): _blast_batch(_due)
	for id in _pushed.keys():
		var actor = _pushed[id].get_ref()
		if not is_instance_valid(actor) or not actor.terrain_impulse.is_active(): _pushed.erase(id)
	# Active warnings and blasts run at physics cadence. Track the final
	# clear frame so the canvas never retains an expired ring.
	var active := _clock<=_active_until
	_redraw_left -= delta
	if active or _animated or _redraw_left<=0:
		queue_redraw()
		_redraw_left = 1.0/24.0
	_animated = active

func _draw() -> void:
	if not _running: return
	for i in mines.size():
		var mine := mines[i]
		var at: Vector2 = mine.at
		var armed := _clock>=float(mine.ready)
		var fuse := float(mine.fuse)>=0
		var reform := not armed and not fuse and float(mine.ready)-_clock<0.55
		var alpha := 1.0 if armed or fuse else (0.55 if reform else 0.18)
		var frame := int((_clock*0.7+i*0.65)*32/TAU)%32
		var region := Rect2(Vector2(frame%8,frame/8)*CASE_SIZE,CASE_SIZE)
		draw_texture_rect_region(FIELD_SHEET,Rect2(at-CASE_SIZE/2,CASE_SIZE),region,Color(1,1,1,alpha))
		if armed or fuse or reform:
			var blink := 0.45+0.55*(0.5+0.5*sin(_clock*(36 if fuse else 9)+i*0.4))
			draw_texture_rect_region(FIELD_SHEET,Rect2(at-Vector2(6,9),Vector2(12,12)),Rect2(12,120,12,12),Color(1,1,1,blink))
		if fuse:
			draw_circle(at,RADIUS,Color(GamePalette.ENEMY_RED,0.1))
			draw_arc(at,RADIUS,0,TAU,32,Color(GamePalette.ENEMY_ORANGE,0.8),1.5)
		var left := float(mine.blast)-_clock
		if left>0:
			var progress := 1-left/0.36
			var radius := lerpf(8,RADIUS,1-pow(1-progress,3))
			if progress<0.25: draw_circle(at,radius*0.65,Color(GamePalette.HIT_FLASH_WHITE,left))
			draw_arc(at,radius,0,TAU,32,Color(GamePalette.ENEMY_ORANGE,left/0.36),2.5)
			for j in 8:
				var dir := Vector2.from_angle(j*TAU/8+i*0.3)
				draw_line(at+dir*radius*0.55,at+dir*radius,Color(GamePalette.HIT_FLASH_WHITE,left/0.36),1.5)
