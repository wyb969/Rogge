extends Button

const COOLDOWN := preload("res://script/guardian_cooldown.gdshader")

var remaining := 0.0
var total := 1.0
var accent := Color.WHITE
var _mask: CooldownMask
var _selected := false
var _mark: Control

class CooldownMask:
	extends ShaderMaterial
	var fraction := 0.0:
		set(value):
			fraction = value
			set_shader_parameter("remaining", value)

func _make_custom_tooltip(for_text: String) -> Object:
	return L10n.tooltip(for_text, self)

func configure(texture: AtlasTexture, color: Color) -> void:
	icon = texture
	accent = color
	expand_icon = true
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	text = ""
	var clear := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, clear)
		add_theme_color_override("icon_" + state + "_color", Color.WHITE)
	_mask = CooldownMask.new()
	_mask.shader = COOLDOWN
	var bounds := Vector2(texture.region.position.y, texture.region.end.y)
	_mask.set_shader_parameter("vertical_bounds", bounds / texture.atlas.get_height())
	material = _mask
	# The small keyboard selection marks must stay visible during cooldown.
	_mark = Control.new()
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mark)
	_mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mark.draw.connect(_draw_mark)
	_mark.resized.connect(_mark.queue_redraw)
	focus_entered.connect(_mark.queue_redraw)
	focus_exited.connect(_mark.queue_redraw)
	_set_opacity()

func _draw_mark() -> void:
	if not _selected and not has_focus(): return
	var unit := maxf(1.0, roundf(size.x / 48.0))
	var y := roundf(size.y * 0.5)
	for side in [-1, 1]:
		var x := unit if side < 0 else size.x - unit * 3
		_mark.draw_rect(Rect2(x - unit, y - unit * 5, unit * 4, unit * 10), Color("101628bd"))
		_mark.draw_rect(Rect2(x, y - unit * 4, unit * 2, unit * 8), accent if _selected else Color.WHITE)

func _set_opacity() -> void:
	self_modulate.a = 0.98 if _selected else 0.82

func set_state(cooldown: float, duration: float, keyboard_selected: bool) -> void:
	remaining = maxf(0, cooldown)
	total = maxf(duration, 0.001)
	disabled = remaining > 0
	var fraction := clampf(remaining / total, 0, 1)
	if absf(_mask.fraction - fraction) > 0.001 or (_mask.fraction > 0 and fraction == 0):
		_mask.fraction = fraction
	if _selected == keyboard_selected: return
	_selected = keyboard_selected
	_set_opacity()
	_mark.queue_redraw()
