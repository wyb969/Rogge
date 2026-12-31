extends CanvasLayer

signal reward_claimed(ids: Array[String])
const STAGE := preload("res://script/slot_stage.gd")
const GROUPS := preload("res://script/equipment_combos.gd")
const CARD_POOL := preload("res://script/card_availability.gd")
var outcomes: Array = []
var bonus_levels: = 0
var spinning: = false
var revealed: = false
var claimed: = false
var spin_time: = 0.0
var _pool: Array = []
var _stage := STAGE.new()
var _panel: TextureRect
var _reels: Array[TextureRect] = []
var _reel_panels: Array[TextureRect] = []
var _title: Label
var _button: Button
var _reroll: Button
var _set_id := ""
var _skin := 2

static func bonus_for_roll(roll: int) -> int:
	# One empty, thirteen singles, seventy-one doubles and fifteen triples per 100.
	if roll == 0:
		return 0
	if roll < 14:
		return 1
	return 2 if roll < 85 else 3

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 130
	hide()
	set_process(false)
	add_child(_stage)
	_stage.build(reel_capacity())
	_panel = _stage.banner
	_title = _stage.title
	_reels = _stage.icons
	_reel_panels = _stage.frames
	_button = _stage.start
	_reroll = _stage.again
	_button.pressed.connect(_on_button)
	_stage.pulled.connect(_on_button)
	visibility_changed.connect(_visibility)
	get_viewport().size_changed.connect(_stage.fit)
	_stage.fit()

func _visibility() -> void:
	set_process(visible)
	if not visible: _stage.sleep()

func reel_capacity() -> int:
	return 3

func _draw_cards(pool: Array, equipment: Control, forged_run: bool, roll: int) -> void:
	# A rank reserved for one reel cannot be offered again to a later reel.
	var cap := "forge_max_level" if forged_run else "max_level"
	var remaining := {}
	_pool = []
	for card in pool:
		var id := str(card.id)
		if not CARD_POOL.is_active(id) or remaining.has(id): continue
		remaining[id] = int(card.get(cap, 2147483647)) - equipment.get_level(id)
		if remaining[id] > 0: _pool.append(card)
	var choices := _pool.duplicate()
	outcomes = [{}, {}, {}]
	bonus_levels = 0
	for i in bonus_for_roll(roll):
		if choices.is_empty(): break
		var card: Dictionary = choices.pick_random()
		outcomes[i] = card.duplicate()
		bonus_levels += 1
		remaining[card.id] -= 1
		if remaining[card.id] == 0: choices.erase(card)
	outcomes.shuffle()

func open_lottery(pool: Array, equipment: Control, forged_run := false, practice_roll := -1) -> void :
	_draw_cards(pool, equipment, forged_run, randi_range(0, 99) if practice_roll < 0 else practice_roll)
	_set_id = ""
	if bonus_levels == 3:
		var ids := outcomes.map(func(card): return card.id)
		for group in ["growth", "arsenal", "sky_atlas", "five_whips", "wildfire"]:
			if GROUPS.members_for(group).all(func(id): return id in ids):
				_set_id = group
				break
	_prepare_stage()
	_show_stage()

func _prepare_stage() -> void:
	claimed = false
	revealed = false
	spinning = false
	spin_time = 0.0
	_panel.material = null
	_stage.reset(_skin, _pool)
	for i in _reels.size():
		_set_reel(i, {} if _pool.is_empty() else _pool[(i * 7 + 3) % _pool.size()])

func _show_stage() -> void:
	get_tree().paused = true
	root_clear_movement()
	show()
	_button.grab_focus()

func root_clear_movement() -> void :
	var mobile: = get_node("/root/MobileInput")
	mobile.clear_move()
	mobile.clear_dash()

func _set_reel(i: int, data: Dictionary) -> void :
	if data.is_empty():
		_reels[i].texture = null
		_reels[i].material = null
		return
	_reels[i].texture = load(str(data.icon))
	preload("res://script/visual_style.gd").style_icon(_reels[i], str(data.id))

func _on_button() -> void:
	if not visible or claimed or spinning: return
	if not revealed:
		spinning = true
		_stage.spin(outcomes)
		return
	claimed = true
	hide()
	var ids: Array[String] = []
	for card in outcomes:
		if not card.is_empty(): ids.append(card.id)
	reward_claimed.emit(ids)

func _process(delta: float) -> void:
	if not visible: return
	if spinning:
		spin_time += delta
		if spin_time >= _stage.duration:
			_reveal()
	_stage.advance(delta, spin_time)

func _reveal() -> void:
	if revealed or claimed: return
	spinning = false
	revealed = true
	for i in outcomes.size(): _set_reel(i, outcomes[i])
	refresh_language()
	_stage.finish(outcomes, bonus_levels, _set_id)
	_button.grab_focus()

func refresh_language() -> void:
	if not revealed: return
	var names := {"growth": "生机套装！", "arsenal": "军械套装！", "sky_atlas": GROUPS.SUMMON_TITLE,
		"five_whips": GROUPS.WHIP_TITLE,
		"wildfire": GROUPS.WILDFIRE_TITLE,
		"crimson": GROUPS.CRIMSON_TITLE, "dragon": GROUPS.DRAGON_TITLE,
		"pocket": GROUPS.POCKET_TITLE, "dimension": GROUPS.DIMENSION_TITLE}
	_title.text = L10n.text(names[_set_id]) if names.has(_set_id) else ""
	_button.text = L10n.text("出发" if _skin != 2 else ("领取" if bonus_levels else "Continue"))
	_stage.captions(outcomes)
