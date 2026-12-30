extends SceneTree

const COIN := preload("res://script/reversal_coin.gd")
var flips := 0
var checks := 0
var failures: Array[String] = []

func _init() -> void: call_deferred("_run")

func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures.append(what)

func _run() -> void:
	var audio := root.get_node("SettingsStore")
	var gain: float = audio.sfx_linear
	audio.sfx_linear = 0.0
	paused = true
	var coin := COIN.new()
	root.add_child(coin)
	coin.landed.connect(func(): flips += 1)
	_check(coin.can_process() and not coin.visible,"starts hidden with pause-safe clock")
	_check(COIN._mint(false).get_data()!=COIN._mint(true).get_data(),"distinct embossed faces")
	_check(coin._faces.size()==2 and coin._rim!=null,"two faces and one shared rim")
	# Use the same clocks in headless fixed-fps development and real-time Web pack checks.
	for i in 2:
		root.size = Vector2i(340,770) if i else Vector2i(812,375)
		coin.play(1+i*5,i==1)
		coin.suspended = true
		await process_frame
		coin._process(3.0)
		_check(coin.visible and coin._age==0 and flips==i,"nested pause holds animation")
		_check(coin._unit>0 and coin._unit*320<=coin._panel.size.x+0.01 and coin._unit*280<=coin._panel.size.y+0.01,"fits viewport")
		coin.suspended = false
		coin._process(0.44)
		coin.suspended = true
		await process_frame
		coin.suspended = false
		coin._process(COIN.CONTACT-0.44+0.02)
		coin.suspended = true
		await process_frame
		coin._process(4.0)
		_check(coin.visible and flips==i and coin._tails==(i==1),"hold correct result until resumed")
		coin.suspended = false
		coin._process(COIN.END-coin._age+0.001)
		coin._process(3.0)
		_check(not coin.visible and flips==i+1 and paused,"exactly once, leave pause to owner")
	coin.queue_free()
	await process_frame
	audio.sfx_linear = gain
	paused = false
	if failures.is_empty(): print("REVERSAL COIN OK: %d checks" % checks)
	else: push_error(str(failures))
	quit(0 if failures.is_empty() else 1)
