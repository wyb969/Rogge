extends SceneTree

var checks := 0
var errors := 0

func _init() -> void: call_deferred("run")

func expect(value: bool, description: String) -> void:
	checks += 1
	if not value:
		push_error(description)
		errors += 1

func frames(count: int) -> void:
	for i in count: await process_frame

func fits(ui: CanvasLayer, target: Control) -> bool:
	var frame: Control = ui.feedback._frame
	return frame.visible and frame.clip_contents and frame.get_rect().is_equal_approx(ui._effect_rect(target).grow(2))

func run() -> void:
	root.size = Vector2i(900,600)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await frames(6)
	main.find_child("DebugButton").pressed.emit()
	main.find_child("DebugForgeButton").pressed.emit()
	await frames(25)
	var ui: CanvasLayer = main.game.forge_screen
	var forge: Variant = main.game.forge
	var fx: Control = ui.feedback
	var cues := [fx.LIFT,fx.SEAT,fx.TAP,fx.WORK,fx.HOLD,fx.DOWNGRADE,fx.UPGRADE,fx.PINK_CHIME,fx.ORANGE_CHIME]
	var seconds := [0.12,0.16,0.237,1.48,0.66,1.00,2.04,2.52,3.30]
	for i in cues.size():
		var cue: AudioStreamOggVorbis = cues[i]
		expect(not cue.loop and absf(cue.get_length()-seconds[i])<0.01,"one-shot length for "+cue.resource_path)
	for voice in [fx._voice,fx._card_voice]:
		expect(voice.bus == &"SFX" and voice.max_polyphony == 1,"bounded SFX voices")
	for layer in [fx,fx._frame,fx._ink]:
		expect(layer.mouse_filter == Control.MOUSE_FILTER_IGNORE,"no overlay consumes input")

	ui._pick(ui.groups[0])
	expect(fx._phase == "seat" and fits(ui,ui.slot_icons[0]) and fx._card_voice.stream == fx.TAP,"tap highlights the chosen card")
	ui._drop_group(ui.groups[1],1)
	expect(fits(ui,ui.slot_icons[1]) and fx._card_voice.stream == fx.SEAT,"drop highlights the offering")
	ui._remove_slot(1)
	expect(not fx._frame.visible,"no flash on a removed card")
	ui._drop_group(ui.groups[1],1)
	var balance: int = forge.wallet
	var plan: Dictionary = forge.preview(ui.main_uid,ui._subs())
	ui._attempt()
	ui.work_tween.pause()
	expect(fx._phase == "work" and fits(ui,ui.hearth) and fx._voice.stream == fx.WORK,"work begins over the hearth")
	# The actual work tween must remain the clock for the blows, even in silence.
	fx._voice.stop()
	for step in [0.132,0.5,0.5]:
		ui.work_tween.custom_step(step)
		expect(is_equal_approx(fx._elapsed,ui.work_tween.get_total_elapsed_time()) and absf(ui.hearth.rotation)>0.01,"impact and recoil stay in phase")
	root.size = Vector2i(390,844)
	await frames(4)
	expect(ui.working and forge.wallet == balance and fits(ui,ui.hearth),"rotation preserves work on the new hearth")
	ui.work_tween.custom_step(0.38)
	expect(not ui.working and ui.result_visible and forge.wallet == balance-plan.cost,"settlement still occurs once at 1.5 s")
	expect(fx._phase in ["up","down","stay"] and fits(ui,ui.result_plate),"the actual result gets its own response")
	ui.result_tween.pause()
	fx.set_process(false)
	root.size = Vector2i(844,390)
	await frames(4)
	expect(fits(ui,ui.result_plate),"reveal follows the resized result")
	for tier in 4:
		fx.reveal("up",ui._effect_rect(ui.result_plate),tier)
		expect(fx._tier == tier and fx._voice.stream == [fx.UPGRADE,fx.UPGRADE,fx.PINK_CHIME,fx.ORANGE_CHIME][tier],"tier-specific reveal")
	for outcome in ["stay","down"]:
		fx.reveal(outcome,ui._effect_rect(ui.result_plate))
		expect(fx._phase == outcome and is_equal_approx(fx._duration,fx._voice.stream.get_length()),"answer follows "+outcome)
	ui.hide()
	expect(not fx._voice.playing and not fx._card_voice.playing,"no stray sound")
	expect(not fx._frame.visible and fx._phase.is_empty() and not fx.is_processing(),"no stray animation")
	main.show_main_menu()
	paused = false
	root.get_node("AudioManager").stop_bgm()
	await create_timer(0.35,true,false,true).timeout
	if errors == 0: print("FORGE JUICE OK: %d checks" % checks)
	quit(int(errors > 0))
