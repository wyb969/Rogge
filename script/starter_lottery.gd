extends "res://script/treasure_lottery.gd"

signal loadout_claimed(loadout: Dictionary)

const MAX_REROLLS := 3
const JACKPOT_CHANCE := 30.0
const JACKPOTS := ["growth", "arsenal", "crimson", "wildfire", "five_whips", "sky_atlas"]
const EQUIPMENT := preload("res://script/equipment_panel.gd").EQUIP_DEFS
const COMBOS := preload("res://script/equipment_combos.gd")
const FOIL := preload("res://shaders/starter_foil.gdshader")
# Ghost Dash is valid as a weapon, but requires player input.
const WEAPONS := ["axe_up", "circle_up", "gun_up", "drone_up", "bomb", "rune_bolt",
	"twin_fangs", "star_maul", "cloud_pike", "left_fist", "right_fist",
	"silver_knife", "cross_blade", "holy_water", "pulse_aura", "thorn_whip", "lightning_whip", "light_thorn", "ice_wave", "ghost_dash", "blood_vortex", "draw_slash", "lightning_ring", "summon_lance"]
var loadout: Dictionary = {}
var rerolls_left := MAX_REROLLS
var foil := ShaderMaterial.new()
const THEME_STATE := "user://slot_theme.cfg"
static var _next_skin := 0

func reel_capacity() -> int:
	return 4

static func draw_loadout(perk: String, percentile := -1.0) -> Dictionary:
	# Keep the advertised 30% jackpot chance, shared equally by the live sets.
	var group := ""
	if percentile < 0.0: percentile = randi_range(0, 399) * 0.25
	if percentile < JACKPOT_CHANCE:
		group = JACKPOTS[floori(percentile * JACKPOTS.size() / JACKPOT_CHANCE)]
	return _make_loadout(perk, group)

static func has_auto_attack(id: String) -> bool:
	return (id in WEAPONS and id != "ghost_dash") or id in ["molotov_up", "echo_ember", "black_hole", "poison_trail"]

static func _make_loadout(perk: String, group: String) -> Dictionary:
	var cards: Array[String] = []
	var backup := ""
	var weapons := WEAPONS.duplicate()
	weapons.erase(perk)
	if not group.is_empty():
		cards.assign(COMBOS.members_for(group))
		if group == "growth" and perk not in WEAPONS:
			backup = weapons.pick_random()
	else:
		cards.append(weapons.pick_random())
		var candidates := EQUIPMENT.keys().filter(CARD_POOL.is_active)
		candidates.shuffle()
		for id: String in candidates:
			if id == perk or id in cards: continue
			var owned := cards + [perk, id]
			if JACKPOTS.any(func(key): return COMBOS.members_for(key).all(func(item): return item in owned)): continue
			cards.append(id)
			if cards.size() == 3: break
	# Repair only the guaranteed slot, after the set and all other cards are fixed.
	# Two non-attacking summons and Ghost Dash may have rolled together.
	if not has_auto_attack(perk) and not has_auto_attack(backup) and not cards.any(has_auto_attack):
		weapons.erase("ghost_dash")
		if group == "growth":
			backup = weapons.pick_random()
		elif group.is_empty():
			var others := cards.slice(1) + [perk]
			weapons = weapons.filter(func(id):
				if id in others: return false
				var family := COMBOS.group_for(id)
				return family not in JACKPOTS or not COMBOS.members_for(family).all(func(member): return member == id or member in others))
			cards[0] = weapons.pick_random()
	return {"cards": cards, "group": group, "backup": backup, "perk": perk, "tiers": {}}

func _ready() -> void:
	super._ready()
	_skin = 0
	_reroll.pressed.connect(_on_reroll_pressed)
	foil.shader = FOIL
	for id: String in EQUIPMENT:
		if not CARD_POOL.is_active(id): continue
		var card: Dictionary = EQUIPMENT[id].duplicate()
		card.id = id
		_pool.append(card)

func open_for(perk: String, practice_roll := -1) -> void:
	# Consume a theme only on entering a real run. Retain a session fallback
	# for browsers which deny persistent storage.
	if practice_roll < 0:
		var config := ConfigFile.new()
		if config.load(THEME_STATE) == OK:
			_next_skin = 1 if config.get_value("slots", "next", 0) == 1 else 0
		_skin = _next_skin
		_next_skin = 1 - _skin
		config.set_value("slots", "next", _next_skin)
		config.save(THEME_STATE)
	_open(draw_loadout(perk, float(practice_roll)))

# Named practice presets are separate from the player-facing percentile table.
func open_preset(perk: String, group: String) -> void:
	if group not in JACKPOTS and group not in ["dragon", "dimension", "pocket"]: return
	_open(_make_loadout(perk, group))

func _open(rolled: Dictionary) -> void:
	rerolls_left = MAX_REROLLS
	_prepare_roll(rolled)
	_show_stage()

func _prepare_roll(rolled: Dictionary) -> void:
	loadout = rolled
	_prepare_stage()
	_reroll.text = L10n.text("重摇（%d）") % rerolls_left

func _sync_cards() -> void:
	outcomes.clear()
	for id: String in loadout.cards:
		var card: Dictionary = EQUIPMENT[id].duplicate()
		card.id = id
		outcomes.append(card)
	_set_id = loadout.group
	bonus_levels = outcomes.size()

func _on_reroll_pressed() -> void:
	if not visible or claimed or not revealed or spinning or rerolls_left <= 0: return
	rerolls_left -= 1
	_prepare_roll(draw_loadout(loadout.perk))
	_on_button()

func _reveal() -> void:
	if revealed or claimed: return
	_sync_cards()
	super._reveal()
	if not _set_id.is_empty():
		foil.set_shader_parameter("crimson", _set_id == "crimson")
		foil.set_shader_parameter("dimension", _set_id == "dimension")
		foil.set_shader_parameter("toon", _set_id in ["dragon", "pocket", "sky_atlas", "five_whips", "wildfire"])
		foil.set_shader_parameter("toon_tint", COMBOS.color_for(_set_id))
		_panel.material = foil
	_reroll.show()
	_reroll.disabled = rerolls_left <= 0

func _on_button() -> void:
	if spinning or claimed or not visible: return
	if not revealed:
		_sync_cards()
		super._on_button()
		return
	claimed = true
	hide()
	loadout_claimed.emit(loadout)
