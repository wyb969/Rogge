extends Control

const LIFT := preload("res://assest/sounds/forge_lift.ogg")
const SEAT := preload("res://assest/sounds/forge_seat.ogg")
const TAP := preload("res://assest/sounds/forge_tap.ogg")
const WORK := preload("res://assest/sounds/forge_work.ogg")
const UPGRADE := preload("res://assest/sounds/forge_upgrade.ogg")
const PINK_CHIME := preload("res://assest/sounds/forge_pink.ogg")
const ORANGE_CHIME := preload("res://assest/sounds/forge_orange.ogg")
const HOLD := preload("res://assest/sounds/forge_hold.ogg")
const DOWNGRADE := preload("res://assest/sounds/forge_downgrade.ogg")
const GOLD := Color("#ffc750")
const AMBER := Color("#ff8538")
const MOLTEN := Color("#ff5628")
const IVORY := Color("#fff5cb")
const ROSE := Color("#ff82c6")
const ORCHID := Color("#c089ed")
const PEARL := Color("#fff0fd")

# Match tools/generate_forge_audio.py. Work and the hearth recoil run on the
# same unscaled UI tween, including when audio is muted or the viewport turns.
const CONTACT := 0.10
const PERIOD := 0.50
const WORK_SECONDS := 1.50
const STEEL := GamePalette.ICE
const SLAG := GamePalette.TELEGRAPH_EDGE
const CHARCOAL := GamePalette.INK
const TINT := preload("res://script/card_quality_style.gd").COLORS

var _phase := ""
var _card_voice := AudioStreamPlayer.new()
var _voice := AudioStreamPlayer.new()
var _frame := Control.new()
var _ink := Control.new()
var _tier := 1
var _elapsed := 0.0
var _duration := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	AudioManager.configure_sfx(_voice)
	_voice.volume_db = -6.5
	add_child(_voice)
	AudioManager.configure_sfx(_card_voice)
	_card_voice.volume_db = -11.0
	add_child(_card_voice)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.clip_contents = true
	add_child(_frame)
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_ink)
	_ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ink.draw.connect(_paint)
	_frame.hide()
	set_process(false)

func reveal_seconds(tier: int) -> float:
	return _success_chime(tier).get_length()

func _success_chime(tier: int) -> AudioStream:
	if tier >= 3: return ORANGE_CHIME
	return PINK_CHIME if tier == 2 else UPGRADE

func card_cue(stream: AudioStream, target := Rect2()) -> void:
	_card_voice.stream = stream
	_card_voice.play()
	if target.has_area():
		_begin("seat",target,stream.get_length())
	elif _phase == "seat":
		_end_paint()

func start_work(target: Rect2) -> void:
	cancel_fx()
	_play(WORK)
	_begin("work",target,WORK_SECONDS)

func work_step(seconds: float) -> void:
	if _phase != "work": return
	_elapsed = seconds
	_ink.queue_redraw()

func reveal(outcome: String, target: Rect2, tier := 1) -> void:
	cancel_fx()
	_tier = tier
	match outcome:
		"up": _play(_success_chime(tier))
		"down": _play(DOWNGRADE)
		"stay": _play(HOLD)
		_: return
	_begin(outcome,target,_voice.stream.get_length())

func _begin(phase: String, target: Rect2, duration: float) -> void:
	_phase = phase
	_elapsed = 0.0
	_duration = duration
	move_target(target)
	_frame.visible = target.has_area()
	set_process(phase != "work")
	_ink.queue_redraw()

func move_target(target: Rect2) -> void:
	# Clip to the art aperture even on the narrowest layout. Labels lie outside it.
	_frame.position = target.position - Vector2(2,2)
	_frame.size = target.size + Vector2(4,4)

func _play(stream: AudioStream) -> void:
	# Let the score breathe again during a long chime's decay.
	AudioManager.focus_sfx(minf(1.4,stream.get_length()))
	_voice.stream = stream
	_voice.play()

func cancel_fx() -> void:
	_card_voice.stop()
	_voice.stop()
	_end_paint()

func _end_paint() -> void:
	_phase = ""
	_elapsed = _duration
	_frame.hide()
	set_process(false)

func _process(_delta: float) -> void:
	var player := _card_voice if _phase == "seat" else _voice
	_elapsed = player.get_playback_position() if player.playing else _duration
	if _elapsed >= _duration:
		_end_paint()
	else:
		_ink.queue_redraw()

func _paint() -> void:
	if _duration <= 0 or _elapsed >= _duration or _frame.size.x <= 0 or _frame.size.y <= 0: return
	# Design in a common 100-unit aperture, resolving to the card's own physical pixels.
	_ink.draw_set_transform(Vector2.ZERO, 0, _frame.size / 100.0)
	var t := clampf(_elapsed / _duration, 0, 1)
	match _phase:
		"work":
			_paint_work()
			return
		"seat":
			_paint_seat()
			return
		"stay", "down":
			_paint_temper(t)
			return
	var rim: Color = TINT[clampi(_tier,0,3)]
	var white := PEARL if _tier == 2 else IVORY
	var flash := 1.0 - smoothstep(0.015, 0.32, t)
	var fade := 1.0 - smoothstep(0.43, 1.0, t)
	_ink.draw_rect(Rect2(1,1,98,98), Color(rim, 0.23 * flash))
	_ink.draw_rect(Rect2(1,1,98,98), Color(rim, fade * 0.86), false, 3)
	_ink.draw_rect(Rect2(4,4,92,92), Color(white, flash * 0.86), false, 2)
	if _tier >= 3:
		_molten_reveal(t, fade)
	elif _tier == 2:
		_crystal_reveal(t, fade)
	else:
		_strike_rays(t, fade, rim)
	_sweep(t, white, fade)
	# A second glint answers the cadence; the last rim fades with the ringing chord.
	var final_note := 1.875 if _tier >= 3 else (1.375 if _tier == 2 else 1.125)
	var coda := smoothstep(final_note-0.032, final_note+0.06, _elapsed) * (1.0 - smoothstep(0.7,1.0,t))
	var glint := Vector2(lerpf(18.0, 81.0, smoothstep(0.5, 0.91, t)), 22)
	_star(glint, 11 * coda, 18 * coda, white, coda)
	_ink.draw_rect(Rect2(2,2,96,96), Color(rim, 0.6 * coda), false, 2)

func _paint_seat() -> void:
	# The combined tap cue begins with a paper flick before the socket clicks.
	var at := 0.077 if _card_voice.stream == TAP else 0.0
	var progress := clampf((_elapsed-at)/0.16,0,1)
	var fade := 1.0-progress
	var inset := roundf(fade*fade*15)
	_ink.draw_rect(Rect2(3,3,94,94).grow(-inset), Color(GOLD,0.86*fade),false,4)
	for corner in [Vector2(13,13),Vector2(87,87)]:
		_star(corner,9*fade,16*fade,IVORY,fade)

func _paint_work() -> void:
	var strike := clampi(floori((_elapsed-CONTACT)/PERIOD),0,2)
	var age := _elapsed - (CONTACT+PERIOD*strike)
	var force := exp(-maxf(age,0.0)*12.0) if age >= 0 else 0.0
	var hot := 0.32 + 0.18*strike + 0.32*force
	# Anvil silhouette and glowing billet over the open mouth of the forge.
	_ink.draw_rect(Rect2(0,0,100,100),Color(CHARCOAL,0.35))
	_ink.draw_rect(Rect2(43,77,23,14),CHARCOAL)
	_ink.draw_rect(Rect2(35,88,39,5),CHARCOAL)
	_ink.draw_rect(Rect2(25,73,57,8),CHARCOAL)
	_ink.draw_rect(Rect2(26,73,55,2),GamePalette.UI_GREY_BORDER)
	_ink.draw_rect(Rect2(34,67,40,6),CHARCOAL)
	_ink.draw_rect(Rect2(35,68,38,4),MOLTEN.lerp(IVORY,hot))
	_ink.draw_rect(Rect2(29,63,49,14),Color(AMBER,0.28*hot))

	# The hammer pivots around the handle. It lifts for the next strike and
	# accelerates into the anvil. Contact is frame-independent.
	var raised := smoothstep(0.0,0.24,age)
	if strike < 2: raised *= 1.0-smoothstep(0.35,0.50,age)
	if age < 0.0: raised = 1.0-smoothstep(-CONTACT,0.0,age)
	var scale_xy := _frame.size/100.0
	var angle := -1.06*raised
	var position := Vector2(15,56) + Vector2(39,0).rotated(angle)
	_ink.draw_set_transform((position*scale_xy).round(),angle,scale_xy)
	_ink.draw_rect(Rect2(-50,-4,47,8),CHARCOAL)
	_ink.draw_rect(Rect2(-50,-2,45,4),Color("b8683e"))
	_ink.draw_rect(Rect2(-36,-2,24,1),GOLD)
	for i in 4: _ink.draw_rect(Rect2(-41+i*4,-3,2,6),CHARCOAL)
	_ink.draw_rect(Rect2(-14,-12,28,24),CHARCOAL)
	_ink.draw_rect(Rect2(-12,-10,24,20),Color("55708b"))
	_ink.draw_rect(Rect2(-12,-10,24,4),STEEL)
	_ink.draw_rect(Rect2(-9,-6,4,14),Color("89a6bc"))
	_ink.draw_rect(Rect2(-11,6,22,4),Color("314158"))
	_ink.draw_rect(Rect2(-4,-12,8,24),CHARCOAL)
	_ink.draw_rect(Rect2(-2,-11,4,22),AMBER)
	_ink.draw_rect(Rect2(-3,-1,6,3),IVORY)
	_ink.draw_set_transform(Vector2.ZERO,0,scale_xy)
	if age < 0: return
	var hit := Vector2(54,67)
	_ink.draw_rect(Rect2(4,66,94,3),Color(IVORY,force))
	_star(hit,30*force,24*force,IVORY,force)
	# Ballistic sparks have fixed trajectories; no nodes or gameplay RNG.
	for i in 12+3*strike:
		var flight := age - 0.006*(i%4)
		if flight < 0 or flight >= 0.37: continue
		var side := 1.0 if i%2 else -1.0
		var speed := Vector2(side*(69+(i*53)%160),-90-(i*41)%172)
		var spark := hit+speed*flight+Vector2(0,525*flight*flight)
		var tail := Vector2(speed.x,speed.y+1050*flight)*0.026
		var fade := 1.0-smoothstep(0.09,0.37,flight)
		_ink.draw_line((spark-tail).round(),spark.round(),Color(AMBER,fade),2.0)
		_ink.draw_rect(Rect2(spark.round(),Vector2(2,2)), Color(IVORY,fade))

func _paint_temper(t: float) -> void:
	var falling := _phase == "down"
	var tint := SLAG if falling else STEEL
	var fade := 1.0-smoothstep(0.40,1.0,t)
	_ink.draw_rect(Rect2(1,1,98,98),Color(tint,0.84*fade),false,3)
	if falling:
		# A descending chevron follows the five-note fall.
		var y := 68.0 + 14.0*smoothstep(0,0.34,t)
		for i in 6:
			for side in [-1,1]:
				_ink.draw_rect(Rect2(48+side*i*3,y-i*2,5,4),Color(tint,fade))
		for i in 12:
			var drop := maxf(0.0,t-(i%4)*0.043)
			var x := 5.0 + float((i*37)%90)
			_ink.draw_rect(Rect2(x,12+138*drop*drop,3,6),Color(SLAG,fade))
	else:
		# The second horizontal bar lands on the answering note.
		for i in 2:
			var w := 15.0*smoothstep(i*0.16,i*0.16+0.09,_elapsed)
			_ink.draw_rect(Rect2(50-w,75+i*7,w*2,4),Color(tint,fade))
			_star(Vector2(50+w,77+i*7),5*fade,7*fade,IVORY,fade)

func _sweep(t: float, color: Color, fade: float) -> void:
	var head := lerpf(-18,160,t / 0.54)
	for y in range(0,100,4):
		var x := head - float(y) * 0.45
		_ink.draw_rect(Rect2(x-9,y,14,4), Color(color, fade * 0.38))
		_ink.draw_rect(Rect2(x+5,y,3,4), Color(color, fade * 0.85))

func _star(at: Vector2, width: float, height: float, color: Color, alpha: float) -> void:
	if alpha <= 0.01 or width < 1.0 or height < 1.0: return
	var core := maxf(1.0, minf(width, height) * 0.20)
	var points := PackedVector2Array([
		at + Vector2(0,-height), at + Vector2(core,-core), at + Vector2(width,0),
		at + Vector2(core,core), at + Vector2(0,height), at + Vector2(-core,core),
		at + Vector2(-width,0), at + Vector2(-core,-core)
	])
	_ink.draw_colored_polygon(points, Color(color,alpha))
	_ink.draw_rect(Rect2(at-Vector2.ONE*core,Vector2.ONE*core*2.0), Color(Color.WHITE,alpha))

func _strike_rays(t: float, fade: float, rim: Color) -> void:
	var burst := ease(clampf(t / 0.40,0,1),0.27)
	for i in 8:
		var dir := Vector2.from_angle(PI * (i/4.0 + 0.125))
		var tip := Vector2(50,50) + dir * lerpf(24,64,burst)
		var heel := Vector2(50,50) + dir * lerpf(13,60,smoothstep(0.03,0.69,t))
		var edge := dir.orthogonal() * (3.0 * fade)
		if heel.distance_to(tip) > 2 and edge.length() > 0.45:
			_ink.draw_colored_polygon(PackedVector2Array([tip,heel-edge,heel+edge]), Color(rim, fade))
	var spark := sin(PI * clampf(t / 0.76,0,1))
	_star(Vector2(61,33), 17*spark, 32*spark, IVORY, spark)

func _crystal_reveal(t: float, fade: float) -> void:
	var lift := ease(clampf(t / 0.68,0,1),0.42)
	# Rose glass splits into six faceted shards. The central icon stays legible.
	for i in 6:
		var angle := TAU * i / 6.0 - 1.18
		var dir := Vector2.from_angle(angle)
		var at := Vector2(50,50) + dir * lerpf(26,43,lift)
		var axial := dir.rotated(-0.19) * (11.0 if i%2 else 14.0)
		var across := axial.orthogonal() * 0.34
		var tip := at + axial
		var heel := at - axial * 0.55
		_ink.draw_colored_polygon(PackedVector2Array([tip,at-across,heel]), Color(ORCHID,fade))
		_ink.draw_colored_polygon(PackedVector2Array([tip,heel,at+across]), Color(ROSE,fade))
		_ink.draw_line(tip,at+across,Color(PEARL,fade),1.8)
	for i in 3:
		var phase := clampf((t - i * 0.10) / 0.57,0,1)
		var glint := sin(PI * phase)
		var anchor := [Vector2(68,26),Vector2(20,69),Vector2(77,80)]
		_star(anchor[i],(14-i*2)*glint,(23-i*3)*glint,PEARL,glint)

func _molten_reveal(t: float, fade: float) -> void:
	# The column and its ground halo share one impact, followed by drifting embers.
	var swell := sin(PI * pow(clampf(t/0.72,0,1),0.60))
	var beam_width := 2.0 + 12.0 * swell
	var bottom := Vector2(50,80)
	var left := Vector2(47-beam_width,0)
	var right := Vector2(53+beam_width,0)
	_ink.draw_colored_polygon(PackedVector2Array([left,right,bottom+Vector2(4,0),bottom-Vector2(4,0)]),Color(GOLD,0.30*swell))
	_ink.draw_colored_polygon(PackedVector2Array([Vector2(49,0),Vector2(53,0),bottom]),Color(IVORY,0.82*swell))
	# Orange-edged flame tongues rise behind the halo, framing the weapon.
	for i in 6:
		var side := -1.0 if i%2 == 0 else 1.0
		var row := floori(i/2.0)
		var x := 50.0 + side*(23.0+7.0*row)
		var foot := Vector2(x,79.0-row*2.0)
		var lift := (23.0 + 10.0*row) * swell
		var tip := foot + Vector2(side*(7.0+row*2), -lift)
		if lift > 2.0:
			_ink.draw_colored_polygon(PackedVector2Array([foot-Vector2(3,0),tip,foot+Vector2(4,0)]),Color(MOLTEN,0.78*swell))
			_ink.draw_line(foot,tip,Color(AMBER,0.92*swell),1.7)
	var ring := ease(clampf(t/0.44,0,1),0.33)
	var span := Vector2(15+30*ring,4+5*ring)
	for i in 24:
		var a := TAU * i / 24.0
		var b := a + TAU * 0.86 / 24.0
		var p := bottom + Vector2(cos(a),sin(a))*span
		var q := bottom + Vector2(cos(b),sin(b))*span
		_ink.draw_line(p,q,Color(IVORY if i%4 == 0 else GOLD,fade),3)
	for i in 12:
		var start := 0.015 * (i%5)
		var travel := clampf((t-start) / (0.83+0.06*(i%3)),0,1)
		if travel <= 0 or travel >= 1: continue
		var x := 7.0 + float((i*37)%84)
		var y := 84.0 - travel*(48.0+(i*19)%37)
		x += sin(travel * PI * 1.2 + i) * 4.0
		var ember := sin(travel*PI)
		_ink.draw_rect(Rect2(roundf(x),roundf(y),2+i%2,3+i%5),Color(GOLD if i%3 else AMBER,ember))
	var glint := sin(PI*clampf(t/0.58,0,1))
	_star(Vector2(55,32),27*glint,37*glint,IVORY,glint)
	if _tier > 3:
		var echo := sin(PI*clampf((t-0.24)/0.65,0,1))
		_star(Vector2(26,62),8*echo,16*echo,GOLD,echo)
