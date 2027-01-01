extends CanvasLayer
## The spinner and reveal card share one preselected result.
## The encounter already owns the result. This view never rolls or unpauses.
signal landed
const ART := preload("res://script/fate_table.gd")
const MARK := preload("res://script/fate_symbols.gd")
const LAYOUT := preload("res://script/boss_hud_layout.gd")
const CONTACT := 1.5
const LIFT := 1.61
const READY := 2.12
const EXIT := 0.16
const RAIL := 130.0
const POCKET := 109.0
const OFFSET := Vector2(0, 13)
const GOLD := ART.BRASS
const LIGHT := ART.HIGH
const INK := ART.BLACK
const FREE := -2

var _panel := Control.new()
var _dial := Node2D.new()
var _veil := ColorRect.new()
var _card := preload("res://script/fate_card.gd").new()
var _audio := preload("res://script/slot_sound.gd").new()
var _icons: Array[Texture2D] = []
var _deck: Array = []
var _captions: Array[String] = []
var _stage := 1
var _rule := 0
var _element := 0
var _age := 0.0
var _waiting := false
var _closing := false
var _exit_age := 0.0
var _pointer := FREE
var _start := Vector2.ZERO
var _unit := 1.0
var _card_unit := 1.0
var _center := Vector2.ZERO
var _index := 0
var _end := 0.0
var _tick := -1
var _last_tick := 0.0
var suspended := false:
	set(value):
		suspended = value
		if value:
			_audio.hush()
			_reset_press()

func _ready() -> void:
	layer = 115
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	set_process_input(false)
	hide()
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.draw.connect(_table)
	_panel.gui_input.connect(_tap)
	_panel.resized.connect(_fit)
	_panel.add_child(_dial)
	_dial.draw.connect(_paint)
	_panel.add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_card)
	add_child(_audio)
	for i in MARK.NAMES.size(): _icons.append(MARK.stamp(i))
	get_node("/root/SettingsStore").language_changed.connect(_translate.unbind(1))
	_fit()

func play(stage: int, rule: int, element := 0, deck: Array = []) -> void:
	_stage = stage
	_rule = rule
	_element = element
	_deck = deck.duplicate() if not deck.is_empty() else range(MARK.NAMES.size())
	_index = _deck.find(_rule)
	assert(_index >= 0)
	# Randomize the physical stop location independently of combat RNG.
	_end = RandomNumberGenerator.new().randf_range(-PI, PI)
	_age = 0.0
	_last_tick = 0.0
	_tick = -1
	_waiting = false
	_closing = false
	_exit_age = 0.0
	_card.stage = stage
	_card.rule = rule
	_card.element = element
	_card.icon = _icons[rule]
	_reset_press()
	show()
	set_process(true)
	set_process_input(true)
	_translate()
	_layout()
	_audio.play(0, "release")

func _translate() -> void:
	# Resolve compact wheel text once per spin / language change. The card
	# always uses the full name, including on narrow portrait screens.
	_captions.clear()
	var face := UiFonts.ui_bold()
	for n in _deck:
		var title := L10n.text(MARK.NAMES[n])
		if face.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x > _caption_width():
			title = L10n.text(MARK.COMPACT[n])
		_captions.append(title)
	_dial.queue_redraw()
	_card.queue_redraw()

func _reset_press() -> void:
	_pointer = FREE
	_card.pressed = false

func _tap(event: InputEvent) -> void:
	if not _waiting or suspended: return
	var touch := event is InputEventScreenTouch
	if not touch and not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT): return
	if event.device == InputEvent.DEVICE_ID_EMULATION: return
	var key: int = event.index if touch else -1
	if event.pressed:
		if _pointer != FREE: return
		_pointer = key
		_start = event.position
		_card.pressed = true
	elif _pointer == key:
		_reset_press()
		if not event.canceled and _start.distance_to(event.position) <= 22 * LAYOUT.display_scale(self):
			confirm()
	_panel.accept_event()

func _input(event: InputEvent) -> void:
	if suspended or not visible or not _waiting: return
	if event is InputEventKey and (event.echo or not event.pressed): return
	if event.is_action_pressed("ui_accept") or (event is InputEventKey and event.keycode == KEY_SPACE):
		get_viewport().set_input_as_handled()
		confirm()

func confirm() -> void:
	if not _waiting or suspended or _closing: return
	_waiting = false
	_closing = true
	_reset_press()
	_audio.play(0, "press")
	set_process_input(false)
	set_process(true)

func _process(delta: float) -> void:
	if suspended or not is_processing() or _waiting: return
	if _closing:
		_exit_age += delta
		if _exit_age >= EXIT:
			set_process(false)
			hide()
			landed.emit()
			return
		_layout()
		return
	var prev := _age
	_age = minf(READY, _age + delta)
	if prev < CONTACT and _age >= CONTACT: _audio.play(0, "stop", 2)
	if prev < LIFT and _age >= LIFT: _audio.play(2, "win", 1)
	if _age < CONTACT:
		var tick := floori((_ball_angle() - _wheel_angle()) * _deck.size() / TAU + 0.5)
		if tick != _tick and _age - _last_tick >= 0.063:
			_tick = tick
			_last_tick = _age
			_audio.play(0, "tick", posmod(tick, 3))
	_layout()
	if _age >= READY:
		_waiting = true
		# Nothing polls or animates while the player reads the card.
		set_process(false)

func _fit() -> void:
	var ui := LAYOUT.display_scale(self)
	var inset := minf(54 * ui, _panel.size.y * 0.25)
	var usable := _panel.size.y - inset
	_unit = maxf(0.01, minf(2.1 * ui, minf(_panel.size.x / 368, usable / 366)))
	_card_unit = maxf(0.01, minf(1.7 * ui, minf(_panel.size.x / 282, usable / 326)))
	_center = ((_panel.size + Vector2.DOWN * inset) * 0.5).round()
	_panel.queue_redraw()
	if not _deck.is_empty(): _layout()

func _wheel_angle() -> float:
	var left := clampf(1.0 - _age / CONTACT, 0, 1)
	return _end - TAU * 1.14 * left * left

func _ball_angle() -> float:
	return _ball_at(_age)

func _ball_at(t: float) -> float:
	var left := clampf(1.0 - t / CONTACT, 0, 1)
	return _end + TAU * _index / _deck.size() + TAU * 2.58 * left * left

func _ball_pos(t: float) -> Vector2:
	var u := smoothstep(1.15, CONTACT, t)
	# Drop from the outer raceway and bounce once inside the pocket.
	var r := lerpf(RAIL, POCKET, u) + sin(u * TAU * 1.75) * sin(PI * u) * 4.2
	return Vector2.from_angle(_ball_at(t)) * r

func _layout() -> void:
	var t := clampf((_age - LIFT) / (READY - LIFT), 0, 1)
	var fade := smoothstep(0.0, EXIT, _exit_age)
	_panel.modulate.a = smoothstep(0, 0.075, _age) * (1 - fade)
	var impact := maxf(0.0, _age - CONTACT)
	var bump := sin(42 * impact) * exp(-impact * 14)
	_dial.position = _center + Vector2.DOWN * (OFFSET.y + 3 * bump) * _unit
	_dial.scale = Vector2.ONE * _unit * (1 + 0.026 * bump)
	_dial.queue_redraw()
	_veil.color = Color(INK, 0.78 * smoothstep(0, 0.87, t))
	_card.visible = _age >= LIFT
	if not _card.visible: return
	var launch := _center + (OFFSET + _ball_pos(CONTACT)) * _unit
	var glide := 1.0 - pow(1.0 - t, 3.0)
	var arc := sin(PI * t)
	var drift := Vector2((1 if launch.x < _center.x else -1) * 12, -9) * arc
	_card.position = launch.lerp(_center, glide) + drift * _unit - Vector2.UP * fade * 22 * _card_unit
	_card.rotation = -TAU * (1.0 - glide) + 0.12 * sin(PI * t * 3) * (1.0 - t) + 0.09 * fade
	# Leave room for the diagonal corners until the card is nearly upright.
	var z := t * t - 1
	var zoom := (1.0 + 2.2 * z * z * z + 1.2 * z * z) * (1 - 0.23 * arc * arc)
	var size := lerpf(0.06, 1.0, zoom) * (1 - 0.27 * fade)
	_card.scale = Vector2.ONE * size * _card_unit
	_card.modulate.a = smoothstep(0, 0.115, t) * (1 - fade)

func _table() -> void:
	ART.felt(_panel, _center, _unit)
	_panel.draw_set_transform(_center + OFFSET * _unit, 0, Vector2.ONE * _unit)
	ART.rail(_panel)

func _paint() -> void:
	if _deck.is_empty(): return
	var dt := _age - CONTACT
	var angle := _wheel_angle()
	var step := TAU / _deck.size()
	ART.label(_dial, L10n.text("第 %d 关 · 命运转盘") % _stage, Vector2(0, -181), 302, 16, LIGHT)
	for side in [-1, 1]:
		ART.diamond(_dial, Vector2(116 * side, -181), 3.5, GOLD)
		_dial.draw_line(Vector2(124 * side, -181), Vector2(150 * side, -181), GOLD, 1.0)
	for i in 60:
		var v := Vector2.from_angle(TAU * (i + 0.5) / 60)
		var power := 0.5 + 0.5 * cos(5 * (TAU * i / 60 + _age * 2.5))
		var lit := LIGHT if dt >= 0 else GOLD.lerp(LIGHT, power)
		if dt >= 0 or power > 0.55:
			_dial.draw_circle(v * 150, 5.6, Color(GOLD, 0.18 * power))
			_dial.draw_circle(v * 150, 2.5, lit)
	for i in _deck.size():
		_sector(i, angle + step * i, step, dt)
	ART.hub(_dial, angle)
	var at := _ball_pos(_age)
	if dt < 0:
		for i in range(11, 0, -1):
			var t := maxf(0, _age - i * 0.007)
			var f := (1.0 - i / 12.0) * (1 - smoothstep(1.15, CONTACT, _age))
			_dial.draw_circle(_ball_pos(t), 5.6 * f, Color(LIGHT, 0.56 * f))
	else:
		_burst(at, dt)
	_dial.draw_circle(at + Vector2(1, 2), 8, Color("130e19"))
	_dial.draw_circle(at, 7.1, Color("b8bce0"))
	_dial.draw_circle(at - Vector2(0.7, 1.1), 5.9, Color("fffcec"))
	_dial.draw_circle(at - Vector2(1.7, 2.3), 2.9, Color.WHITE)
	if dt >= 0: ART.spark(_dial, at - Vector2(3, 4), 7, Color.WHITE)

func _caption_width() -> float:
	if _deck.size() <= 4: return 74.0
	if _deck.size() <= 5: return 55.0
	# Chord at the label's inner edge, less the two brass separators.
	return minf(52.0, floorf(158.0 * tan(PI / _deck.size()) - 4.0))

func _sector(i: int, a: float, step: float, dt: float) -> void:
	var v := Vector2.from_angle(a)
	var start := a - step * 0.5
	var stop := a + step * 0.5
	var n: int = _deck[i]
	var active := dt >= 0 and _index == i
	var bonus := n in MARK.REWARDS
	var base := Color("a62338") if n % 2 == 0 else Color("1c2033")
	if bonus: base = Color("047052") if n % 2 else Color("035454")
	if active: base = Color("b36317")
	var segments := ceili(step * 26)
	_dial.draw_arc(Vector2.ZERO, 82, start, stop, segments, base, 76)
	_dial.draw_arc(Vector2.ZERO, 109, start, stop, segments, base.darkened(0.52), 20)
	_dial.draw_arc(Vector2.ZERO, 98, start, stop, segments, GOLD, 1.4)
	_dial.draw_arc(Vector2.ZERO, 119, start, stop, segments, GOLD, 1.6)
	var line := Vector2.from_angle(start)
	_dial.draw_line(line * 43, line * 120, INK, 5)
	_dial.draw_line(line * 43, line * 120, GOLD, 2.2)
	_dial.draw_line(line * 99, line * 120, LIGHT, 3)
	_dial.draw_circle(line * 98, 2.8, GOLD)
	if bonus:
		# Crown the outer pocket with a diamond. A silhouette in addition
		# to the color keeps the reward sectors readable in grayscale.
		ART.diamond(_dial, v * POCKET, 5.0, GOLD)
		ART.diamond(_dial, v * POCKET, 2.8, LIGHT)
		for side in [-1, 1]:
			_dial.draw_circle(v * POCKET + v.orthogonal() * 9 * side, 1.4, GOLD)
	if active:
		_dial.draw_arc(Vector2.ZERO, 82, start, stop, segments, Color(LIGHT, 0.3 * maxf(0, 1 - 6 * dt)), 76)
		_dial.draw_arc(Vector2.ZERO, 117, start, stop, segments, LIGHT, 3)
		for pos in [start, stop]:
			var e := Vector2.from_angle(pos)
			_dial.draw_line(e * 44, e * 118, LIGHT, 3)
	# In a crowded wheel keep the pixel stamp upright and the name on
	# the tangent, outside the stamp but inside the ball's raceway.
	var dense := _deck.size() >= 6
	var p := v * 61 if dense else v * 72 - Vector2.DOWN * 6
	var w := 35.0 if _deck.size() <= 4 else 29.0
	if dense: w = 23.0 if _deck.size() >= 10 else 25.0
	if _deck.size() >= 13: w = 19.0
	var tile := Rect2(p - Vector2.ONE * w * 0.5, Vector2.ONE * w)
	_dial.draw_texture_rect(_icons[n], Rect2(tile.position + Vector2(1, 2), tile.size), false, INK)
	_dial.draw_texture_rect(_icons[n], tile, false)
	var color := LIGHT if active or bonus else Color.WHITE
	if dense:
		# Pick one upright orientation for the settled position. This
		# prevents a label flipping 180 degrees during deceleration.
		var stop_angle := _end + i * step
		var tilt := wrapf(stop_angle, 0.0, PI) - PI / 2 + a - stop_angle
		_dial.draw_set_transform(v * 86, tilt)
		ART.label(_dial, _captions[i], Vector2.ZERO, _caption_width(), 11, color, 1)
		_dial.draw_set_transform_matrix(Transform2D.IDENTITY)
	else:
		ART.label(_dial, _captions[i], p + Vector2.DOWN * 19.5, _caption_width(), 11, color)

func _burst(at: Vector2, dt: float) -> void:
	var t := clampf(dt / 0.42, 0, 1)
	if t >= 1: return
	if _rule in MARK.REWARDS:
		var pulse := 1.0 - pow(1 - t, 3)
		for i in 18:
			var dir := Vector2.from_angle(TAU * i / 18 + t * 0.6)
			var pos := at + dir * (9 + (35 + i % 3 * 9) * pulse) + Vector2.DOWN * t * t * 23
			var r := (3.0 + i % 5) * (1 - t)
			if i % 3: ART.diamond(_dial, pos, r, GOLD if i % 2 else LIGHT)
			else: ART.spark(_dial, pos, r * 1.7, Color.WHITE)
		return
	var radius := 8 + 44 * (1.0 - pow(1 - t, 3))
	_dial.draw_arc(at, radius * 0.74, 0, TAU, 44, Color(LIGHT, 1 - t), 2.7 * (1 - t))
	for k in 16:
		var v := Vector2.from_angle(k * TAU / 16 + 0.13)
		var p := at + v * (radius * (0.72 + 0.17 * (k % 3)))
		_dial.draw_line(p, p + v * 14 * (1 - t), Color(LIGHT, 1 - t), 2.2)
		if k % 3 == 0: ART.spark(_dial, p, 6 * (1 - t), Color.WHITE)
