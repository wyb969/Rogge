extends SceneTree

# Run with a private XDG_DATA_HOME. Preserve any existing test state byte-for-byte.
const STARTER := preload("res://script/starter_lottery.gd")
const CHEST := preload("res://script/treasure_lottery.gd")
const STATE := "user://slot_theme.cfg"
const PERK := "pickup_up"
var failures: Array[String] = []

class EmptyInventory extends Control:
	func get_level(_id: String) -> int:
		return 0

func _init() -> void:
	call_deferred("_run")

func _expect(ok: bool, message: String) -> void:
	if not ok: failures.append(message)

func _next() -> int:
	var config := ConfigFile.new()
	if config.load(STATE) != OK: return -1
	var next: Variant = config.get_value("slots", "next", null)
	return next if next is int else -1

func _claim(machine: Node) -> void:
	if not machine.spinning: machine._on_button()
	machine._reveal()
	machine._on_button()
	_expect(not machine.visible and not machine.is_processing(), "claimed machine stops processing")
	paused = false

func _pull(machine: Node, distance: float) -> void:
	var stage = machine._stage
	var start_point: Vector2 = stage.position + stage._knob() * stage.scale
	for n in 3:
		var event: InputEventMouse
		if n == 1:
			event = InputEventMouseMotion.new()
		else:
			event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = n == 0
		event.position = start_point + Vector2.DOWN * distance * stage.scale.y * mini(1,n)
		stage._input(event)

func _check_cycle() -> bool:
	var machine: Node = STARTER.new()
	root.add_child(machine)
	machine.open_for(PERK)
	_expect(machine._stage.skin == 0 and _next() == 1, "first opening uses A and remembers B")
	_pull(machine, 12)
	_expect(not machine.spinning, "partial pull cancels")
	_pull(machine, 95)
	_expect(machine.spinning, "dragging the A lever starts a spin")
	machine._reveal()
	machine._on_reroll_pressed()
	machine._process(1.12)
	_expect(machine._stage._labels[0].text == L10n.text(machine.outcomes[0].title), "first stop already has the new name")
	_expect(machine.spinning and machine.rerolls_left == STARTER.MAX_REROLLS - 1, "reroll took effect")
	_expect(machine._stage.skin == 0 and _next() == 1, "reroll preserves A without consuming B")
	_claim(machine)

	machine.open_for(PERK, 99)
	_claim(machine)
	_expect(_next() == 1, "forced roll does not advance the next opening")
	machine.open_preset(PERK, "growth")
	_claim(machine)
	_expect(_next() == 1, "named preset does not advance the next opening")

	var inventory := EmptyInventory.new()
	var chest: Node = CHEST.new()
	root.add_child(chest)
	var card: Dictionary = STARTER.EQUIPMENT[PERK].duplicate()
	card.id = PERK
	for roll in [0, 99]:
		chest.open_lottery([card], inventory, false, roll)
		_expect(chest._stage.skin == 2, "treasure uses C for empty and full rolls")
		_pull(chest, 24)
		_expect(chest.spinning, "pulling the tongue spins C")
		_claim(chest)
		_expect(_next() == 1, "treasure does not consume a starter skin")
	chest.free()
	inventory.free()

	machine.open_for(PERK)
	_expect(machine._stage.skin == 1 and _next() == 0, "second normal opening uses B")
	_pull(machine, 52)
	_expect(machine.spinning, "pulling the crystal spins B")
	_claim(machine)
	machine.free()
	for expected in [0, 1]:
		machine = STARTER.new()
		root.add_child(machine)
		machine.open_for(PERK)
		_expect(machine._stage.skin == expected and _next() == 1 - expected, "fresh instance resumes skin %d" % expected)
		_claim(machine)
		machine.free()
	return true

func _run() -> void:
	var path := ProjectSettings.globalize_path(STATE)
	var backup := path + ".smoke-backup"
	var existed := FileAccess.file_exists(path)
	if FileAccess.file_exists(backup) or (existed and DirAccess.rename_absolute(path, backup) != OK):
		push_error("Cannot prepare an isolated slot cycle")
		quit(1)
		return
	_expect(_check_cycle(), "slot cycle completed")
	paused = false
	if FileAccess.file_exists(path):
		_expect(DirAccess.remove_absolute(path) == OK, "remove temporary slot settings")
	if existed:
		_expect(DirAccess.rename_absolute(backup, path) == OK, "restore prior slot settings")
	for message in failures: push_error(message)
	if failures.is_empty():
		print("SLOT CYCLE OK: A/B persistence, independent rerolls, presets, C chests and hidden processing")
	quit(0 if failures.is_empty() else 1)
