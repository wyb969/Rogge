extends Node2D
@onready var label: Label = $Label
var _healing: = false
var _status: = false
var _critical := false
var _start_msec := 0
var _duration := 340
var _origin := Vector2.ZERO
var _travel := Vector2.ZERO
var _flash_scale := Vector2.ONE
var _gradient := false
# Cursor popup colors; poison retains its distinct purple channel.
const CRITICAL_GOLD := Color(1.0, 0.79, 0.32)
const STATUS_YELLOW: = Color(1.0, 0.84, 0.25)
const STATUS_RED: = Color(1.0, 0.23, 0.12)

static func is_status_hit(data: Dictionary) -> bool:
	var effect: String = data.get("effect", "")
	return data.get("from_status", false) or effect == "burn" or effect == "freeze" or effect == "poison_trail"

func _ready() -> void :
	process_mode = PROCESS_MODE_ALWAYS
	set_process(false)
	z_index = 18 # Damage numbers remain readable above the brief hit silhouette.
	add_to_group("damage_popup")
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_color_override("font_outline_color", GamePalette.BLACK)
	label.add_theme_color_override("font_color", GamePalette.PLAYER_DAMAGE_WHITE)

func show_heal(amount_text: String) -> void :
	_healing = true
	label.add_theme_color_override("font_color", GamePalette.HEAL_TEXT)
	show_damage(amount_text, Vector2.ZERO, 0, 0)

func show_damage(text: String, _start_pos: Vector2, _height: float, _spread: float, status_damage: bool = false, critical: bool = false, visual_effect: StringName = &"") -> void :
	_status = status_damage
	_critical = critical and not _healing
	_gradient = _status and visual_effect not in [&"poison_trail", &"holy_water"]
	var size := 16 if _critical else (10 if _status else 12)
	UiFonts.apply_to_label(label, size, not _status or _critical)
	label.add_theme_constant_override("outline_size", 3 if _critical else 2)
	if _status:
		_healing = false
		label.add_theme_color_override("font_color", GamePalette.PLAYER_CYAN if visual_effect == &"holy_water" else (GamePalette.POISON_TINT if visual_effect == &"poison_trail" else STATUS_YELLOW))
	elif not _healing: label.add_theme_color_override("font_color", CRITICAL_GOLD if _critical else GamePalette.PLAYER_DAMAGE_WHITE)
	label.text = text + "!" if _critical else text
	label.reset_size()
	label.pivot_offset = (label.size * 0.5).round()
	# Run-owned effects are children of Game/EffectContainer. Standalone
	# labels have neither a combat mixer nor nearby-number history.
	var game := get_parent().get_parent()
	var ref := game.get_meta(&"rogge_feedback") as WeakRef if game != null and game.has_meta(&"rogge_feedback") else null
	var feedback: Node = ref.get_ref() if ref != null else null
	var lane: int = feedback.register_popup(global_position, _critical) if feedback != null else 0
	var lift := 24 if _critical else (14 if _status else 18)
	_origin = Vector2(lane * (22 if _critical else 16), -lift) - label.pivot_offset
	_travel = Vector2(lane * 10, -30 if _critical else (-17 if _status or _healing else -23))
	_flash_scale = Vector2(1.36, 1.16) if _critical else (Vector2.ONE if _status else Vector2(1.16, 1.08))
	label.position = _origin
	label.scale = _flash_scale
	label.modulate.a = 1.0
	_duration = 390 if _critical else 340
	_start_msec = Time.get_ticks_msec()
	set_process(true)

func _process(_delta: float) -> void:
	# A long loading frame predating this hit must not age a new popup.
	var elapsed := Time.get_ticks_msec() - _start_msec
	if elapsed >= _duration:
		queue_free()
		return
	var remaining := 1.0 - float(elapsed) / _duration
	label.position = _origin + (_travel * (1.0 - remaining * remaining)).round()
	if label.scale != Vector2.ONE:
		var rebound := maxf(0.0, 1.0 - elapsed / (160.0 if _critical else 100.0))
		label.scale = Vector2.ONE.lerp(_flash_scale, rebound * rebound * (2.7 * rebound - 1.7))
	if _gradient:
		label.add_theme_color_override("font_color", STATUS_YELLOW.lerp(STATUS_RED, minf(1, elapsed / 240.0)))
		if elapsed >= 240: _gradient = false
	if elapsed > _duration - 130: label.modulate.a = (_duration - elapsed) / 130.0
