extends SceneTree
## Verify the compact guardian rules in both languages, without rolling the
## deck or waiting for the campaign. The duels smoke covers live encounters.
const LAYOUT := preload("res://script/boss_hud_layout.gd")
var checks := 0
var errors: Array[String] = []

func _init() -> void: call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: errors.append(message)

func _label(label: Label, bounds: Rect2) -> void:
	check(bounds.grow(1).encloses(label.get_global_rect()),"label outside panel: "+label.text)
	var font := label.get_theme_font("font")
	var px := label.get_theme_font_size("font_size")
	check(font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x <= label.size.x+1,"clipped: "+label.text)
	check(label.mouse_filter == Control.MOUSE_FILTER_IGNORE,"text must not block inputs")

func _change_kits(menu: Control, screen: Rect2, ui: float, lang: String) -> void:
	var selector: Button = menu.loadout
	var bounds := selector.get_global_rect()
	check(screen.encloses(bounds) and bounds.size.y >= 39*ui,"touch target fits")
	for card in menu.cards:
		check(not bounds.intersects(card.get_global_rect()),"switching cannot select an opponent")
	# A pointer tap cycles forward. A keyboard user can cycle both ways.
	for step in 3:
		check(menu.selected_kit == step,"expected kit %d" % step)
		var kits := ["五连鞭","天穹机甲","星火燎原"] if lang == "zh_CN" else ["Five Whips","Atlas","Wildfire"]
		check(selector.text.contains(kits[step]),"localized kit "+selector.text)
		var font := selector.get_theme_font("font")
		check(font.get_string_size(selector.text,HORIZONTAL_ALIGNMENT_LEFT,-1,selector.get_theme_font_size("font_size")).x <= bounds.size.x-4,"loadout fits")
		for down in [true,false]:
			var tap := InputEventMouseButton.new()
			tap.position = bounds.get_center()
			tap.button_index = MOUSE_BUTTON_LEFT
			tap.pressed = down
			root.push_input(tap,true)
		await process_frame
	selector.grab_focus()
	for key in [KEY_LEFT,KEY_RIGHT]:
		for down in [true,false]:
			var event := InputEventKey.new()
			event.keycode = key
			event.pressed = down
			root.push_input(event,true)
		await process_frame
		check(menu.selected_kit == (2 if key == KEY_LEFT else 0) and selector.has_focus(),"kit wraps without losing focus")
	check(menu.visible and menu.selected_kit == 0,"cycling preserves picker")

func _run() -> void:
	var view := load("res://script/guardian_counter_ui.gd").new() as CanvasLayer
	var menu := load("res://script/guardian_practice.gd").new() as Control
	root.add_child(view)
	root.add_child(menu)
	var deck := [1,3,0,2]
	menu.set_counters(deck,2)
	menu.open()
	check(not view.visible,"hidden until announced")
	var settings := root.get_node("SettingsStore")
	var initial: String = settings.language
	for lang in ["en","zh_CN"]:
		settings.set_language(lang)
		for resolution in [Vector2i(320,568),Vector2i(568,320),Vector2i(600,340),Vector2i(844,390),Vector2i(1280,720)]:
			root.size = resolution
			for i in 3: await process_frame
			var screen := root.get_visible_rect()
			var ui := LAYOUT.display_scale(view)
			await _change_kits(menu,screen,ui,lang)
			var width := screen.size.x/ui
			var toolbar := Rect2(screen.size.x/2-64*ui,8*ui,128*ui,40*ui)
			var xp := Rect2(12*ui,(LAYOUT.header_top(view)+40)*ui,276*ui,30*ui)
			var wide := width >= 832
			var w := minf(420*ui,screen.size.x-(616 if wide else 32)*ui)
			var top := 60.0 if wide else LAYOUT.header_top(view)+112.0
			var bars := Rect2((screen.size.x-w)/2,top*ui,w,32*ui)
			for i in deck.size():
				var card: Button = menu.cards[i]
				var kind: int = deck[i]
				for line in [0,1,-2,-1]: _label(card.get_child(line),card.get_global_rect())
				check(card.get_child(1).text == L10n.text(view.NAMES[kind]),"selected rule matches the deck")
				if i == 0:
					check(card.get_child(-2).text == ("雷电免疫" if lang == "zh_CN" else "Shock immune"),"immunity before selection")
				for mode in 3:
					view.present(3+i,kind,2,mode!=2,mode==1)
					var panel: Rect2 = view.panel.get_global_rect()
					check(view.visible and screen.encloses(panel),"panel fits "+str(resolution))
					check(view.panel.mouse_filter == Control.MOUSE_FILTER_IGNORE,"no pointer capture")
					check(not panel.intersects(toolbar) and not panel.intersects(xp),"clear toolbar and XP")
					if mode==1:
						var unit := minf(1.55*ui,minf(screen.size.x/320.0,(screen.size.y-50*ui)/280.0))
						check(view.layer > 115 and panel.position.y > (screen.size.y+50*ui)/2+115*unit,"coin caption unobstructed")
					if mode==2: check(not panel.intersects(bars),"clear both falcon health bars")
					for child in view.panel.get_children():
						if child.visible: _label(child,panel)
					if mode==0:
						check(view.resist.text == card.get_child(-2).text and view.effect.text == card.get_child(-1).text,"picker and announcement agree")
	for element in 3:
		view.present(5,1,element,false)
		check(view.resist.text == L10n.text(view.IMMUNITY[element]),"element %d" % element)
	settings.set_language(initial)
	view.refresh_language()
	check(view.resist.text == L10n.text(view.IMMUNITY[2]),"translation never redraws a rule")
	view.clear()
	check(not view.visible,"clear on exit")
	view.present(2,0,-1,true)
	check(not view.visible,"not a guardian stage")
	menu.queue_free()
	view.queue_free()
	for i in 5: await process_frame
	if errors.is_empty(): print("GUARDIAN COUNTER UI OK: %d checks" % checks)
	for error in errors: push_error(error)
	quit(0 if errors.is_empty() else 1)
