extends SceneTree

var checks := 0
var errors: Array[String] = []
var game: Node
var sheet: Node
var claims := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, issue: String) -> void:
	checks += 1
	if not ok and not errors.has(issue): errors.append(issue)

func _open() -> void:
	if is_instance_valid(sheet): sheet.queue_free()
	sheet = load("res://script/reversal_reward.gd").new()
	game.add_child(sheet)
	sheet.claimed.connect(_on_claimed)
	claims = 0
	paused = true
	sheet.open_reward(game)
	check(sheet.visible and paused and claims == 0,"opens over a paused encounter")

func _on_claimed() -> void:
	check(not sheet.visible and paused,"hide before emitting and leave pause ownership to caller")
	claims += 1

func _select(id: String) -> void:
	var index: int = sheet.ids.find(id)
	check(index>=0,"card in owned options " + id)
	if index<0: return
	var page := floori(index/float(sheet.PAGE_SIZE))
	for _i in abs(page-sheet._page):
		if page>sheet._page: sheet.next.pressed.emit()
		else: sheet.previous.pressed.emit()
	var button: Button = sheet.cards[index % sheet.PAGE_SIZE]
	check(button.visible and button.get_meta(&"id")==id,"bound button " + id)
	button.pressed.emit()
	check(sheet.selected==id and not sheet.confirm.disabled and sheet.visible,"preview first " + id)

func _check_bounds(size: Vector2i) -> void:
	var screen := Rect2(Vector2.ZERO,root.get_visible_rect().size)
	var used: Array[Rect2] = []
	check(sheet._title.position.y >= 48*sheet.LAYOUT.display_scale(sheet), "title clears toolbar")
	for item in sheet.cards + [sheet.confirm,sheet.previous,sheet.next,sheet._title,sheet._hint,sheet._count]:
		if not item.visible: continue
		var box: Rect2 = item.get_global_rect()
		if item is Button and not item.text.is_empty():
			var font: Font = item.get_theme_font("font")
			var space: float = item.size.x - item.get_theme_stylebox("normal").get_minimum_size().x
			var text_width := font.get_string_size(item.text,HORIZONTAL_ALIGNMENT_LEFT,-1,item.get_theme_font_size("font_size")).x
			check(space>=text_width, "text clipped %s %s (%s/%s)" % [item.text,size,text_width,space])
		check(screen.grow(1).encloses(box),"off screen %s %s" % [item.name,size])
		for prior in used: check(not prior.grow(-1).intersects(box),"overlap %s %s" % [item.name,size])
		used.append(box)
		for child in item.get_children():
			check(box.grow(1).encloses(child.get_global_rect()),"child outside card %s %s" % [child.name,size])
			if child is TextureRect: check(child.texture!=null and child.size.x>0,"card has texture %s" % size)

func _layout() -> void:
	for size in [Vector2i(320,240),Vector2i(320,568),Vector2i(568,320),Vector2i(640,360),Vector2i(390,844),Vector2i(844,390),Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = size
		for i in 3: await process_frame
		_check_bounds(size)
		sheet.next.pressed.emit()
		check(sheet.selected.is_empty() and sheet.confirm.disabled,"page clears previous selection")
		_check_bounds(size)
		sheet.previous.pressed.emit()

func _run() -> void:
	game=load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	game.add_to_group("game")
	await process_frame
	var panel: Control = game.equipment_panel
	paused=true
	# Classic mode has different rank caps and uses ordinary weapon upgrades.
	for i in 4: game._on_upgrade_selected("lightning_whip")
	game._on_upgrade_selected("dragon_amp")
	_open()
	check("dragon_amp" not in sheet.ids and "axe_up" in sheet.ids and "gun_up" not in sheet.ids,"only owned and non-capped cards")
	sheet.selected = "gun_up"
	sheet.confirm.pressed.emit()
	check(claims==0 and panel.get_level("gun_up")==0,"injected id rejected")
	_select("lightning_whip")
	sheet.suspended = true
	sheet.confirm.pressed.emit()
	check(claims==0 and sheet.visible,"nested pause blocks claims")
	sheet.suspended = false
	sheet.confirm.pressed.emit()
	sheet.confirm.pressed.emit()
	check(claims==1 and panel.get_level("lightning_whip")==5 and game.arcane_weapons.levels.lightning_whip==5,"single classic level and real weapon effect")
	_open()
	check("lightning_whip" not in sheet.ids,"classic cap")
	game.queue_free()
	await process_frame
	game=load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	game.add_to_group("game")
	await process_frame
	panel = game.equipment_panel
	var menu: Node = game.pause_menu
	panel.reset_equipment(false)
	game.forge.begin(game,true)
	_open()
	check(sheet.ids.is_empty() and not sheet.confirm.disabled,"nothing to upgrade still offers continue")
	sheet.confirm.pressed.emit()
	check(claims==1 and game.forge.cards.is_empty(),"no fabricated items on empty build")
	for id in ["dragon_amp","summon_bastion"]:
		var cap: int = game.forge.STATS.AMP_MAX_LEVEL if id=="dragon_amp" else game.forge.STATS.SUMMONS.MAX_RANK
		for i in cap: game._on_upgrade_selected(id,0)
	_open()
	check(sheet.ids.is_empty(),"forged caps exclude fully ranked cards")
	sheet.confirm.pressed.emit()
	check(claims==1,"all capped can continue")
	for id in ["speed_up","lightning_whip","gun_up","pickup_up","bomb","rune_bolt","drone_up","regen_up"]:
		for i in (8 if id=="drone_up" else 1): game._on_upgrade_selected(id,0)
	menu.pending_quality={"gun_up":2}
	var before: Array = game.forge.cards.duplicate(true)
	var before_wallet: int = game.forge.wallet
	var before_rng: int = menu._draft_rng.state
	_open()
	check(sheet.ids.size()==8,"no three-card lottery limit")
	var previous_locale := TranslationServer.get_locale()
	for lang in ["zh_CN","en"]:
		_select("lightning_whip")
		TranslationServer.set_locale(lang)
		root.get_node("SettingsStore").language_changed.emit(lang)
		check(sheet.selected=="lightning_whip" and sheet._title.text==L10n.text("反转胜利"),"language preserves selection")
		await _layout()
	TranslationServer.set_locale(previous_locale)
	root.get_node("SettingsStore").language_changed.emit(previous_locale)
	_select("drone_up")
	check(sheet._page>0,"second page selection")
	check(before==game.forge.cards and menu._draft_rng.state==before_rng,"preview is read-only")
	sheet.confirm.pressed.emit()
	sheet.confirm.pressed.emit()
	check(claims==1 and game.forge.wallet==before_wallet and before.size()==game.forge.cards.size(),"one free level")
	check(menu.pending_quality=={"gun_up":2} and menu._draft_rng.state==before_rng,"draft state preserved")
	for old in before:
		var now: Dictionary = game.forge._card(old.uid)
		if old.id=="drone_up":
			check(now.level==9 and now.tier==3 and game.drone_controller.level==9,"real awakened rank")
		else: check(old==now,"unselected card unchanged " + old.id)
	_open()
	_select("speed_up")
	panel.set_card_count("speed_up",0)
	sheet.confirm.pressed.emit()
	check(claims==0 and sheet.visible and "speed_up" not in sheet.ids,"revalidate current ownership on confirmation")
	_select("lightning_whip")
	sheet.confirm.pressed.emit()
	check(claims==1 and panel.get_level("lightning_whip")==2,"claim after ownership change")
	game.queue_free()
	paused=false
	for voice in root.find_children("*","AudioStreamPlayer",true,false): voice.stop()
	for i in 10:
		OS.delay_msec(10)
		await process_frame
	for message in errors: push_error(message)
	if errors.is_empty(): print("REVERSAL REWARD OK: %d checks" % checks)
	quit(0 if errors.is_empty() else 1)
