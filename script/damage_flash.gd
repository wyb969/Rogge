extends CanvasLayer

const VEIL := preload("res://shaders/impact_veil.gdshader")
const PEAK_ALPHA := 0.68
const DURATION := 0.24
const MIN_INTERVAL_MSEC: = 300
var _rect: ColorRect
var _tween: Tween
var _last_flash_msec: = -1000

func _ready() -> void :
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.color = Color(GamePalette.ENEMY_RED, 0)
	var veil := ShaderMaterial.new()
	veil.shader = VEIL
	_rect.material = veil
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.hide()

func flash(amount: float, interval_msec := MIN_INTERVAL_MSEC) -> bool:
	if amount <= 0:
		return false
	var now: = Time.get_ticks_msec()
	if now - _last_flash_msec < interval_msec:
		return false
	_last_flash_msec = now
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_rect.color.a = PEAK_ALPHA
	_rect.show()

	_tween = create_tween().set_ignore_time_scale(true)
	_tween.tween_interval(0.05)
	_tween.tween_property(_rect, "color:a", 0.0, DURATION - 0.05)
	_tween.tween_callback(_rect.hide)
	return true

func reset() -> void :
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_rect.color.a = 0
	_rect.hide()
	_last_flash_msec = -1000
