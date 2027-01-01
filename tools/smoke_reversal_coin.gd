extends SceneTree

const WHEEL := preload("res://script/reversal_coin.gd")
const RULE := preload("res://script/fate_symbols.gd")
const SIZES := [Vector2i(568, 320), Vector2i(390, 844), Vector2i(320, 568), Vector2i(1280, 720)]
var flips := 0
var checks := 0
var failures: Array[String] = []

func _init() -> void: call_deferred("_run")

func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures.append(what)


func _pointer(point: Vector2, down: bool, touch := false) -> void:
	if touch:
		var finger := InputEventScreenTouch.new()
		finger.position = point
		finger.index = 1
		finger.pressed = down
		root.push_input(finger, true)
	else:
		var mouse := InputEventMouseButton.new()
		mouse.position = point
		mouse.global_position = point
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		root.push_input(mouse, true)

func _key(code: Key, echo := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		event.echo = down and echo
		root.push_input(event, true)

func _spin(wheel: Node, deck: Array, rule: int, n: int) -> void:
	var label := "%d sectors, rule %d: " % [deck.size(), rule]
	root.size = SIZES[n % SIZES.size()]
	wheel.play(1 if deck.size() < 4 else 3, rule, rule % 3, deck)
	wheel.suspended = true
	await process_frame
	wheel._process(3.0)
	_check(wheel.visible and wheel._age == 0 and flips == n, label + "nested pause holds animation")
	_check(wheel._unit > 0 and wheel._unit * 368 <= wheel._panel.size.x + 0.01 and wheel._unit * 366 <= wheel._panel.size.y + 0.01, label + "wheel fits")
	wheel.suspended = false
	wheel._process(0.3)
	var ball: float = wheel._ball_angle()
	var rim: float = wheel._wheel_angle()
	wheel._process(0.02)
	_check(angle_difference(ball, wheel._ball_angle()) * angle_difference(rim, wheel._wheel_angle()) < 0, label + "ball counter-rotates")
	var center: Vector2 = wheel._panel.size * 0.5
	_pointer(center, true)
	_pointer(center, false)
	_key(KEY_SPACE)
	wheel._process(1.5 - wheel._age)
	var pocket: float = wheel._wheel_angle() + deck.find(rule) * TAU / deck.size()
	_check(absf(angle_difference(pocket, wheel._ball_angle())) < 0.001, label + "ball in winning pocket at 1.50s")
	_check(not wheel._waiting and wheel.visible and flips == n, label + "early input ignored")
	var origin: Vector2 = wheel._center + (WHEEL.OFFSET + Vector2.from_angle(pocket) * WHEEL.POCKET) * wheel._unit
	var card: Node2D = wheel._card
	_check(not card.visible, label + "ball settles before card")
	wheel._process(WHEEL.LIFT - wheel._age)
	_check(card.visible and card.position.distance_to(origin) < 0.01, label + "card rises from winning pocket")
	var start_scale := card.scale.x
	var start_angle := card.rotation
	wheel._process(0.1)
	_check(start_scale < card.scale.x and card.scale.x < wheel._card_unit and absf(card.rotation - start_angle) > 1.0, label + "card spins and grows")
	var bounds := Rect2(Vector2.ZERO, wheel._panel.size)
	var toolbar: float = wheel._center.y * 2 - bounds.size.y
	var face := Rect2(-121, -152, 242, 304)
	for frame in 23:
		var next_age: float = wheel._age + 1.0 / 60
		var last_spark := WHEEL.CONTACT + 0.42 - 0.001
		if rule in RULE.REWARDS and wheel._age < last_spark and next_age >= last_spark:
			# Render the last burst frame without skipping any of the layout checks.
			wheel._process(last_spark - wheel._age)
			wheel.suspended = true
			await process_frame
			wheel.suspended = false
		wheel._process(next_age - wheel._age)
		var projected := card.transform * face
		_check(bounds.encloses(projected) and projected.position.y >= toolbar - 1, label + "card clears toolbar and screen edges")
	wheel._process(WHEEL.READY - 0.01 - wheel._age)
	_check(not wheel._waiting, label + "cannot skip the reveal")
	_pointer(center, true)
	wheel._process(0.02)
	_pointer(center, false)
	_key(KEY_ENTER, true)
	wheel._process(60.0)
	_check(wheel._waiting and wheel.visible and flips == n, label + "waits for a fresh press indefinitely")

	wheel.suspended = true
	root.size = SIZES[(n + 1) % SIZES.size()]
	await process_frame
	center = wheel._panel.size * 0.5
	_check(wheel._card_unit > 0 and wheel._card_unit * 282 <= wheel._panel.size.x + 0.01 and wheel._card_unit * 326 <= wheel._panel.size.y + 0.01, label + "card fits after resize")
	_check(wheel._deck == deck and card.rule == rule and card.element == rule % 3, label + "result survives resize")
	_check(card.position.is_equal_approx(wheel._center) and is_zero_approx(card.rotation) and is_equal_approx(card.scale.x, wheel._card_unit), label + "upright card settles in center")
	_pointer(center, true, true)
	_pointer(center, false, true)
	_key(KEY_ENTER)
	wheel.confirm()
	wheel.suspended = false
	wheel._process(1.0)
	_check(wheel._waiting and wheel.visible and flips == n, label + "pause blocks confirmations")

	_pointer(center, true)
	_pointer(center + Vector2(120, 0), false)
	_check(wheel._waiting and not card.pressed, label + "drag is not confirmation")
	match n % 4:
		0, 1:
			var touch := n % 4 == 1
			var pos := Vector2(9, center.y) if touch else center
			_pointer(pos, true, touch)
			wheel._process(0.25)
			_check(flips == n and wheel._waiting and card.pressed, label + "shows feedback until release")
			_pointer(pos, false, touch)
		2: _key(KEY_ENTER)
		3: _key(KEY_SPACE)
	_check(flips == n and paused, label + "waits for dismissal animation")
	wheel._process(0.2)
	_check(not wheel.visible and flips == n + 1 and paused, label + "input dismisses once and leaves pause to owner")
	wheel.confirm()
	wheel._process(3.0)
	_check(flips == n + 1, label + "stale confirmation cannot start another battle")

func _run() -> void:
	var audio := root.get_node("SettingsStore")
	var gain: float = audio.sfx_linear
	audio.sfx_linear = 0.0
	paused = true
	var wheel := WHEEL.new()
	root.add_child(wheel)
	wheel.landed.connect(func(): flips += 1)
	_check(wheel.can_process() and not wheel.visible, "starts hidden with pause-safe clock")
	_check(WHEEL.CONTACT == 1.5 and WHEEL.READY > WHEEL.CONTACT, "1.50s spin before reveal")
	_check(wheel._icons.size() == 14, "one stamp per rule")
	var marks: Array = []
	for icon in wheel._icons:
		var data: PackedByteArray = icon.get_image().get_data()
		_check(not marks.has(data), "unique stamp")
		marks.append(data)
	var n := 0
	# All legal campaign sizes, plus the small legacy fixture decks.
	var ids := [RULE.SWAP,RULE.LAST_STAND,RULE.TIME,RULE.LUCK,RULE.DRAGON,RULE.ORANGE,
		RULE.ALL_IN,RULE.SPEED,RULE.CONTROL,RULE.ELEMENT,RULE.SUMMON,RULE.DISTANCE,RULE.RAGNAROK,RULE.MUTUAL]
	for count in range(2,ids.size()+1):
		var deck := ids.slice(0,count)
		for rule in deck:
			await _spin(wheel, deck, rule, n)
			n += 1
	wheel.queue_free()
	await process_frame
	audio.sfx_linear = gain
	paused = false
	if failures.is_empty(): print("REVERSAL WHEEL OK: %d checks" % checks)
	else: push_error(str(failures))
	quit(0 if failures.is_empty() else 1)
