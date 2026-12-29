extends ProgressBar

const METER := preload("res://script/meter_paint.gd")
var _player := false
var _boss_gem := Color.TRANSPARENT

@onready var timer: Timer = $Timer
@onready var demage_bar: ProgressBar = $DemageBar

var health = 0.0
var _shield: float = 0.0
var _max_hp: float = 0.0
var shield_fill: ColorRect
var _shield_light: ColorRect
var _pulse_time := 0.0
const SHIELD_GOLD := Color("ffd13b")
const SHIELD_BRIGHT := Color("fff592")

func set_health(new_health) -> void :
	var pre_health = health
	health = new_health
	if health <= 0:
		visible = false
	if health < pre_health:
		timer.start()
	else:
		demage_bar.value = health
	_apply_shield_layout()

func set_shield(amount: float, max_hp: float) -> void :
	_shield = maxf(0.0, amount)
	if max_hp > 0.0:
		_max_hp = max_hp
	if _shield > 0.0 and shield_fill == null:
		_create_shield_fill()
	_apply_shield_layout()

func init_health(health_val) -> void :
	health = health_val
	_max_hp = float(health_val)
	max_value = health
	value = health
	demage_bar.max_value = health
	demage_bar.value = health
	_apply_shield_layout()

func set_max_health(maximum: float, current: float) -> void :


	_max_hp = maximum
	max_value = maximum
	health = clampf(current, 0.0, maximum)
	value = health
	demage_bar.max_value = maximum
	demage_bar.value = health
	timer.stop()
	_apply_shield_layout()

func _apply_shield_layout() -> void :
	if demage_bar == null:
		return
	var max_hp: = _max_hp if _max_hp > 0.0 else float(max_value)
	var hp: = maxf(0.0, float(health))
	if max_hp > 0.0:
		max_value = max_hp
		demage_bar.max_value = max_hp
		value = minf(hp, max_hp)
	if shield_fill == null:
		return
	# Pin the right edge. HP, delayed damage and the shield share one track.
	var active := _shield > 0.0 and hp > 0.0 and max_hp > 0.0
	var full := active and _shield >= max_hp
	shield_fill.visible = active
	var shield_ratio := minf(_shield / max_hp, 1.0) if active else 0.0
	shield_fill.set_anchor(SIDE_LEFT, 1.0 - shield_ratio, true)
	if full != _shield_light.visible:
		_shield_light.visible = full
		_pulse_time = 0.0
		shield_fill.color = SHIELD_BRIGHT if full else SHIELD_GOLD
		set_process(full)

func mark_player() -> void:
	_player = true
	queue_redraw()

func set_boss_gem(tint: Color) -> void:
	if _boss_gem == tint: return
	_boss_gem = tint
	queue_redraw()

func _draw() -> void:
	if _boss_gem.a > 0:
		METER.draw_boss(self, Rect2(Vector2.ZERO,size), ratio, _boss_gem, size.y/12.0)
	else:
		METER.draw_health(self, size, ratio, _player)

func _ready() -> void :
	set_process(false)

func _create_shield_fill() -> void:
	# This bar is also used by enemies, which never need these controls.
	shield_fill = ColorRect.new()
	shield_fill.name = "ShieldFill"
	shield_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shield_fill.color = SHIELD_GOLD
	shield_fill.z_index = 1
	shield_fill.draw.connect(METER.draw_shield.bind(shield_fill))
	add_child(shield_fill)
	shield_fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shield_light = ColorRect.new()
	_shield_light.name = "FullGlow"
	_shield_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shield_light.color = Color("fffde1")
	_shield_light.hide()
	shield_fill.add_child(_shield_light)
	_shield_light.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_shield_light.offset_bottom = 1.0

func _process(delta: float) -> void :
	_pulse_time = fmod(_pulse_time + delta, 1.2)
	var pulse := 0.5 + 0.5 * cos(TAU * _pulse_time / 1.2)
	shield_fill.color = SHIELD_GOLD.lerp(SHIELD_BRIGHT, 0.25 + 0.75 * pulse)
	_shield_light.color.a = 0.55 + 0.45 * pulse

func _on_timer_timeout() -> void :
	demage_bar.value = health
	_apply_shield_layout()
