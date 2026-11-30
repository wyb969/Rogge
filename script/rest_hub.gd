extends "res://script/pasue_menu.gd"

signal reward_picked(reward_id: String)
signal next_stage_pressed

@onready var next_button: Button = $Panel/Button
var _selected_id := ""

func _draft_source() -> Node:
	return get_parent().pause_menu

func _ready() -> void:
	super._ready()
	layer = 125
	next_button.show()
	next_button.text = L10n.text("确认并继续")
	JuicyHover.bind(next_button)

func open_hub() -> void:
	show_upgrade_options()

func close_hub() -> void:
	hide()
	_selected_id = ""

func _display_options(excluded: Array) -> void:
	_selected_id = ""
	next_button.disabled = true
	super._display_options(excluded)

func on_card_selected(id: String) -> void:
	if not visible or not id in _offered: return
	_selected_id = id
	next_button.disabled = false
	for card in h_box_container.get_children():
		if card.upgrade_id == id:
			var frame := StyleBoxFlat.new()
			frame.bg_color = GamePalette.UI_GREY_BASE
			frame.border_color = GamePalette.PLAYER_CYAN
			frame.set_border_width_all(3)
			card.add_theme_stylebox_override("panel", frame)
		else:
			card.remove_theme_stylebox_override("panel")

func _on_button_pressed() -> void:
	if not visible or _selected_id.is_empty() or not _selected_id in _offered: return
	var chosen := _selected_id
	close_hub()
	AudioManager.play_upgrade()
	reward_picked.emit(chosen)
	next_stage_pressed.emit()

func _fit_cards() -> void:
	super._fit_cards()
	if h_box_container.get_child_count() == 0: return
	var ui := reroll_button.size.y / 40.0
	var vp := get_viewport().get_visible_rect().size
	var gap := 12.0 * ui
	var width := minf(220.0 * ui, (vp.x - 36.0 * ui - gap) * 0.5)
	reroll_button.size.x = width
	reroll_button.position.x = vp.x * 0.5 - width - gap * 0.5
	next_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	UiFonts.apply_to_button(next_button, int(14 * ui))
	next_button.size = reroll_button.size
	next_button.position = reroll_button.position + Vector2(width + gap, 0)

func refresh_language() -> void:
	super.refresh_language()
	next_button.text = L10n.text("确认并继续")
