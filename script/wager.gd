extends "res://script/reversal_reward.gd"
## The combat gate stays closed through selection and fusion.
## Use the forge equipment snapshot to return the cards after the duel.
signal finished

const FORGE := preload("res://script/forge_inventory.gd")
const FUSION := preload("res://script/wager_fusion.gd")
const CUES := preload("res://script/forge_feedback.gd")
const PURPLE := Color("#241832")
var _loadout := preload("res://script/wager_loadout.gd").new()
var _fusion := FUSION.new()
var _voice := AudioStreamPlayer.new()
var _age := 0.0
var _picked: Tween

func _ready() -> void:
	super()
	set_process(false)
	_shade.color = Color("#140c21f0")
	_shade.add_child(_fusion)
	get_node("/root/AudioManager").configure_sfx(_voice)
	_voice.volume_db = -8.0
	add_child(_voice)
	for state in ["normal", "hover", "pressed"]:
		var amber := Color("#ffbe53") if state == "normal" else GOLD
		confirm.add_theme_stylebox_override(state, SKIN.frame(amber, Color("#ffefb9")))
	for state in ["", "_focus", "_hover", "_pressed"]:
		confirm.add_theme_color_override("font" + state + "_color", PURPLE)

func _sound(clip: AudioStream, rate := 1.0) -> void:
	set_process(true)
	_voice.stream = clip
	_voice.pitch_scale = rate
	_voice.play()
	_voice.stream_paused = suspended

func eligible(game: Node) -> bool:
	return game.forge.enabled and game.forge.cards.size() >= 2 and game.forge.cards.any(func(item): return _weapon(item.id))

func _weapon(id: String) -> bool:
	return id in FORGE.STARTER.WEAPONS or id in FORGE.OTHER_ATTACKS

func _eligible() -> Array[String]:
	var out: Array[String] = []
	for item in _game.forge.cards: out.append(item.id)
	return out

func _target(id: String) -> int:
	var rank := 0
	for item in _game.forge.cards: rank += int(item.level)
	var cap := FORGE.rank_cap(id)
	return mini(rank, cap) if cap > 0 else rank

func open(game: Node) -> void:
	if active(): return
	if not eligible(game):
		finished.emit()
		return
	_age = 0
	_finished = false
	_game = game
	show()
	_reload()

func active() -> bool:
	return is_instance_valid(_game)

func _refresh() -> void:
	if not visible or _finished or not is_instance_valid(_game): return
	super()
	_title.text = L10n.text("孤注一掷")
	_hint.text = L10n.text("选一张卡继承全部等级，战后归还原卡")
	_hint.modulate = Color("#e8d8ff")
	confirm.text = L10n.text("锻造开战")
	confirm.disabled = not _weapon(selected)
	if not selected.is_empty():
		if confirm.disabled:
			_hint.text = L10n.text("纯辅助卡无法独立攻击，请选择武器")
			_hint.modulate = Color("#ffa898")
		elif FORGE.rank_cap(selected) > 0 and _target(selected) >= FORGE.rank_cap(selected):
			_hint.text = L10n.text("等级上限 %d · 战后归还原卡") % FORGE.rank_cap(selected)
		else:
			_hint.text = L10n.text("战后归还原卡")
	for card in cards:
		if not card.visible: continue
		var id: String = card.get_meta(&"id")
		var target := _target(id)
		var chosen := id == selected
		var tint: Color = QUALITY.COLORS[QUALITY.tier_for(target)]
		var fill := Color("#593534") if chosen else PURPLE
		var edge := GOLD if chosen else Color("#7b6095")
		card.add_theme_stylebox_override("normal", SKIN.frame(fill, edge))
		card.add_theme_stylebox_override("hover", SKIN.frame(fill.lightened(0.09), GOLD))
		card.modulate = Color.WHITE if _weapon(id) or chosen else Color("#9894a9")
		card.get_child(2).text = "Lv.%d → %d" % [_game.equipment_panel.get_level(id), target] if _weapon(id) else "Lv.%d" % _game.equipment_panel.get_level(id)
		card.get_child(2).modulate = tint if _weapon(id) else Color("#c3b4d6")
	_fit()

func _pick(index: int) -> void:
	if not _can_choose() or index < 0 or index >= cards.size() or not cards[index].visible: return
	super(index)
	_sound(CUES.TAP)
	if _picked and _picked.is_valid(): _picked.kill()
	for button in cards: button.scale = Vector2.ONE
	var card := cards[index]
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.96, 0.96)
	_picked = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_picked.tween_property(card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _claim() -> void:
	if not _can_choose() or not _weapon(selected): return
	if ids != _eligible():
		_reload()
		return
	_finished = true
	var card := cards[ids.find(selected) % PAGE_SIZE]
	var from := card.get_global_rect().get_center()
	for child in _shade.get_children(): child.hide()
	_fusion.play(_game, selected, from, _target(selected))
	_sound(CUES.WORK, 1.25)
	set_process(true)

func _process(delta: float) -> void:
	if _voice.stream_paused != suspended:
		_voice.stream_paused = suspended
		if _picked and _picked.is_valid():
			if suspended: _picked.pause()
			else: _picked.play()
	if suspended: return
	if not _fusion.visible:
		if not _voice.playing: set_process(false)
		return
	var before := _age
	_age += delta
	if before < FUSION.IMPACT and _age >= FUSION.IMPACT:
		_sound(CUES.ORANGE_CHIME if _target(selected) >= 9 else CUES.UPGRADE)
	_fusion.age = _age
	_fusion.queue_redraw()
	if _age >= FUSION.DURATION:
		_loadout.fuse(_game, selected, _target(selected))
		_fusion.clear()
		hide()
		finished.emit()

func restore(game: Node) -> void:
	if _game != game: return
	_loadout.restore(game)
	if _picked and _picked.is_valid(): _picked.kill()
	for card in cards: card.scale = Vector2.ONE
	_voice.stop()
	set_process(false)
	hide()
	_fusion.clear()
	for child in _shade.get_children():
		if child != _fusion: child.show()
	_game = null
	_finished = false
	selected = ""
	ids.clear()

func cancel(game: Node) -> void:
	restore(game)
