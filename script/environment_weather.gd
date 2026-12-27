extends Node

const HUD_LAYOUT := preload("res://script/boss_hud_layout.gd")


enum Hazard {MINES, ELECTRIC, SPIKES}
const HAZARD_NAMES := ["地雷", "电网", "尖刺"]
var hazard_kind := 0
var _hazard_profiles: Dictionary = {}
var _hazard_bag: Array[int] = []
var _hazard_rng := RandomNumberGenerator.new()

enum Weather{CLEAR, OVERCAST, RAIN, SNOW, WIND, ICE}
const NAMES: Array[String] = ["晴天", "阴天", "雨天", "雪天", "刮风", "冰面"]
const CYCLE_SECONDS: = 240.0
const TRANSITION_SECONDS: = 2.5
const MAX_RAIN: = 96
const MAX_SNOW: = 64
const SURFACE_LIMIT := 28
const SURFACE_CELL := 102.0
const FIELD_SHEET := preload("res://rogge_art/environment-ui/field.png")
static var _last_opening: = -1
var running: = false
var current_weather: = Weather.CLEAR
var stage: = 1
var elapsed: = 0.0
var solar_phase: = 0.0
var daylight: = 1.0
var ambient: = Color.WHITE
var sun_strength: = 0.0
var sun_direction := Vector2(0.65, 0.76).normalized()
var lighting: Node2D
var winter: Node2D
var surface: Node2D
var spikes: Node2D
var electric_grid: Node2D
var minefield: Node2D
var cloud_strength: = 0.0
var surface_marks := 0
var rain_count: = 0
var snow_count: = 0
var _start_phase: = 0.0
var _weights: = PackedFloat32Array([1, 0, 0, 0, 0, 0])
var _transition_start: = PackedFloat32Array([1, 0, 0, 0, 0, 0])
var _transition_left: = 0.0
var _stage_profiles: = {}
var _bag: Array[int] = []
var _rng: = RandomNumberGenerator.new()
var _rain: = PackedVector4Array()
var _rain_extent := Vector2.ZERO
var _rain_origins := PackedVector2Array()
var _rain_velocity := PackedVector2Array()
var _rain_tails := PackedVector2Array()
var _rain_alpha := PackedFloat32Array()
var _drops := PackedVector2Array()
var _drop_colors := PackedColorArray()
var _snow: = PackedVector4Array()
var _snow_stars: = PackedVector3Array()
var _motes := PackedVector3Array()
var _snow_positions: = PackedVector2Array()
var _snow_elapsed: = 0.0
var _snow_seeded: = false
var _background: Node
var _field: WeatherField
var _snow_field: WeatherField
var _surface_field: WeatherField
var _ui: CanvasLayer
var _caption: Label
var _redraw_left: = 0.0
var _lighting_left: = 0.0
var _caption_stamp: = -1
var _wind_offset: = Vector2.ZERO
var _previous_camera: = Vector2.ZERO
var _preview: CanvasLayer
var _buttons: HBoxContainer

class WeatherField:
	extends Node2D
	var weather: Node
	var world_snow: = false
	var world_surface := false
	func _draw() -> void :
		if world_surface: weather.draw_surface(self)
		elif world_snow: weather.draw_snow(self)
		else: weather.draw_weather(self)

func _ready() -> void :
	_rng.randomize()
	_hazard_rng.randomize()
	_background = get_parent().get_node("InfiniteBackground")
	for i in MAX_RAIN:
		_rain.append(Vector4(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()))
	_rain_origins.resize(MAX_RAIN)
	for seed in _rain:
		_rain_velocity.append(Vector2(-55-seed.z*35,460+seed.z*300))
		_rain_tails.append(Vector2(-2,9+seed.z*9))
		_rain_alpha.append((0.12+seed.w*0.1)*(0.8+seed.w*0.4))
	for i in MAX_SNOW:
		_snow.append(Vector4(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()))
	_snow_stars.resize(MAX_SNOW / 4)
	_snow_positions.resize(MAX_SNOW)
	_motes.resize(SURFACE_LIMIT)
	_field = WeatherField.new()
	_field.name = "WeatherField"
	_drops.resize(MAX_RAIN*2)
	_drop_colors.resize(MAX_RAIN)
	_field.weather = self
	_field.top_level = true
	_field.z_index = -5
	add_child(_field)
	_surface_field = WeatherField.new()
	_surface_field.name = "SurfaceWeather"
	_surface_field.weather = self
	_surface_field.world_surface = true
	_surface_field.top_level = true
	_surface_field.z_index = -26 # Above grass, below hazards, actors and drops.
	add_child(_surface_field)
	_snow_field = WeatherField.new()
	_snow_field.name = "WorldSnowField"
	_snow_field.weather = self
	_snow_field.world_snow = true
	_snow_field.top_level = true
	_snow_field.z_index = 3
	add_child(_snow_field)
	_snow_field.global_transform = Transform2D.IDENTITY
	_ui = CanvasLayer.new()
	_ui.layer = 50
	add_child(_ui)
	_caption = Label.new()
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_color_override("font_color", Color(0.8, 0.88, 0.94))
	_caption.add_theme_color_override("font_outline_color", Color(0.02, 0.035, 0.05))
	_caption.add_theme_constant_override("outline_size", 3)
	_ui.add_child(_caption)
	get_viewport().size_changed.connect(_fit)
	_fit()
	lighting = preload("res://script/weather_lighting.gd").new()
	lighting.name = "WeatherLighting"
	add_child(lighting)
	winter = preload("res://script/winter_tracks.gd").new()
	winter.name = "WinterTracks"
	add_child(winter)
	surface = preload("res://script/environment_surface.gd").new()
	surface.name = "EnvironmentSurface"
	add_child(surface)
	spikes = preload("res://script/ice_spikes.gd").new()
	spikes.name = "IceSpikes"
	add_child(spikes)
	electric_grid = preload("res://script/electric_grid.gd").new()
	electric_grid.name = "ElectricGrid"
	add_child(electric_grid)
	minefield = preload("res://script/minefield.gd").new()
	minefield.name = "Minefield"
	add_child(minefield)
	stop()

func begin_run() -> void :
	spikes.reset_run()
	electric_grid.reset_run()
	minefield.reset_run()
	winter.clear()
	winter.stamped = 0
	_hazard_profiles.clear()
	_hazard_bag.clear()
	_stage_profiles.clear()
	_bag.clear()
	elapsed = 0
	_snow_elapsed = 0
	_snow_seeded = false
	_start_phase = _rng.randf()
	_wind_offset = Vector2.ZERO
	_previous_camera = _camera_center()
	running = true
	set_process(true)
	_field.show()
	_snow_field.show()
	_surface_field.show()
	_caption.show()
	apply_stage(1, true)
	AudioManager.weather_audio.bind_environment(self, current_weather, daylight)

func apply_stage(value: int, immediate: bool = false) -> void :
	if not running: return
	stage = maxi(1, value)
	_select_stage_hazard()
	if not _stage_profiles.has(stage):
		var previous: int = _last_opening if stage == 1 else current_weather
		if _bag.is_empty():
			_bag.assign([0, 1, 2, 3, 4, 5])
			for i in range(_bag.size() - 1, 0, -1):
				var other: = _rng.randi_range(0, i)
				var temp: = _bag[i]
				_bag[i] = _bag[other]
				_bag[other] = temp
		if _bag.size() > 1 and _bag.back() == previous:
			var temp: = _bag[0]
			_bag[0] = _bag.back()
			_bag[_bag.size() - 1] = temp
		_stage_profiles[stage] = _bag.pop_back()
		if stage == 1: _last_opening = int(_stage_profiles[stage])
	var selected: int = _stage_profiles[stage]
	if current_weather == selected and not immediate: return
	_select(selected, immediate)

func _select(kind: int, immediate: bool) -> void :
	if kind != current_weather or immediate:
		RunDiagnostics.mark_transition("weather",{"stage":stage,"kind":kind})
	current_weather = kind as Weather
	_transition_start = _weights.duplicate()
	_transition_left = 0.0 if immediate else TRANSITION_SECONDS
	if immediate:
		_weights.fill(0)
		_weights[kind] = 1
	_update_environment()
	_advance_snow()
	_field.queue_redraw()
	_snow_field.queue_redraw()
	_surface_field.queue_redraw()

func stop() -> void :
	AudioManager.weather_audio.detach(self)
	running = false
	if lighting != null: lighting.stop()
	if winter != null: winter.sync(0)
	if surface != null: surface.stop()
	if spikes != null: spikes.stop()
	if electric_grid != null: electric_grid.stop()
	if minefield != null: minefield.stop()
	_background.set_breeze(0)
	_background.set_ice_cover(0)
	_background.set_snow_cover(0)
	rain_count = 0
	snow_count = 0
	surface_marks = 0
	set_process(false)
	if _field != null:
		_field.hide()
		_field.queue_redraw()
	if _snow_field != null:
		_snow_field.hide()
		_snow_field.queue_redraw()
	if _surface_field != null:
		_surface_field.hide()
		_surface_field.queue_redraw()
	if _caption != null: _caption.hide()
	if _preview != null: _preview.hide()
	if _background != null:
		_background.set_environment_light(Color.WHITE, 0, Vector2(0.9, 0.35), 0, 0)

func _process(delta: float) -> void :
	if not running: return
	elapsed += delta
	_lighting_left -= delta
	if _transition_left > 0:
		_transition_left = maxf(0, _transition_left - delta)
		var blend: = smoothstep(0, 1, 1.0 - _transition_left / TRANSITION_SECONDS)
		for i in NAMES.size():
			_weights[i] = lerpf(_transition_start[i], 1.0 if i == current_weather else 0.0, blend)
	if surface != null: surface.sync()
	_field.global_transform = get_viewport().get_canvas_transform().affine_inverse()
	_redraw_left -= delta
	if _redraw_left > 0: return
	_redraw_left = 1.0 / 30.0
	var center: = _camera_center()
	var camera: = get_viewport().get_camera_2d()
	var zoom: = camera.zoom if camera != null else Vector2.ONE
	_wind_offset -= (center - _previous_camera) * zoom * 0.25
	_previous_camera = center
	var vp: = get_viewport().get_visible_rect().size
	_wind_offset = Vector2(fposmod(_wind_offset.x, vp.x + 64), fposmod(_wind_offset.y, vp.y + 64))
	_advance_snow()
	if _lighting_left <= 0:
		_lighting_left = 0.1
		_update_environment()
	if rain_count>0: _field.queue_redraw()
	if snow_count>0: _snow_field.queue_redraw()
	if _surface_field.visible: _surface_field.queue_redraw()

func _snow_bounds() -> Rect2:


	var inverse: = get_viewport().get_canvas_transform().affine_inverse()
	return (inverse * get_viewport().get_visible_rect()).grow(48)

func _advance_snow() -> void :
	var dt: = elapsed - _snow_elapsed
	var previous: = _snow_elapsed
	_snow_elapsed = elapsed
	if snow_count <= 0: return
	var bounds: = _snow_bounds()
	var zoom: = get_viewport().get_canvas_transform().get_scale().abs()
	for i in MAX_SNOW:
		var seed: Vector4 = _snow[i]
		var point: = _snow_positions[i] if _snow_seeded else bounds.position + Vector2(seed.x, seed.y) * bounds.size

		point += Vector2((10 + seed.z * 12) * dt + (sin(elapsed * 0.7 + seed.w * TAU) - sin(previous * 0.7 + seed.w * TAU)) * 14, (32 + seed.z * 42) * dt) / zoom

		point = bounds.position + (point - bounds.position).posmodv(bounds.size)
		_snow_positions[i] = point
	_snow_seeded = true

func _camera_center() -> Vector2:
	var camera: = get_viewport().get_camera_2d()
	return camera.get_screen_center_position() if camera != null else Vector2.ZERO

func _update_environment() -> void :
	solar_phase = fposmod(_start_phase + elapsed / CYCLE_SECONDS, 1)
	daylight = smoothstep(0.18, 0.82, 0.5 + cos(solar_phase * TAU) * 0.5)
	ambient = Color(0.7, 0.77, 0.86).lerp(Color(0.92, 0.94, 0.96), daylight)
	var horizon: = pow(1.0 - absf(daylight * 2 - 1), 3) * 0.18
	ambient = ambient.lerp(Color(0.94, 0.86, 0.76), horizon)
	var overcast: float = _weights[1] * 0.06 + _weights[2] * 0.1 + _weights[3] * 0.05
	ambient *= 1.0 - overcast
	var intensity: float = SettingsStore.weather_intensity
	sun_strength = daylight * (_weights[0] * 0.14 + _weights[1] * 0.02 + _weights[3] * 0.03) * intensity
	cloud_strength = (_weights[0] * 0.12 + _weights[1] * 0.45 + _weights[2] * 0.6 + _weights[3] * 0.35) * intensity
	sun_direction = Vector2(0.65, 0.76).rotated(sin(solar_phase * TAU) * 0.25).normalized()
	_background.set_environment_light(ambient, sun_strength, sun_direction, elapsed, cloud_strength)
	var boss_factor: = 0.72 if get_parent().spawner._boss_fight_active else 1.0
	var had_rain := rain_count>0
	var had_snow := snow_count>0
	rain_count = int(MAX_RAIN * _weights[Weather.RAIN] * intensity * boss_factor)
	snow_count = int(MAX_SNOW * _weights[Weather.SNOW] * intensity * boss_factor)
	if had_rain and rain_count==0: _field.queue_redraw()
	if had_snow and snow_count==0: _snow_field.queue_redraw()
	_surface_field.visible = intensity > 0.0 and (_weights[0] + _weights[1] + _weights[2]) > 0.01
	if not _surface_field.visible: surface_marks = 0
	var period: = 0 if daylight > 0.72 else (1 if daylight < 0.18 else (2 if solar_phase < 0.5 else 3))
	var stamp: = (int(current_weather) * 4 + period)*3+hazard_kind
	if stamp != _caption_stamp:
		_caption_stamp = stamp
		_caption.text = L10n.text(NAMES[current_weather]) + " · " + time_name() + " · " + L10n.text(HAZARD_NAMES[hazard_kind])
	_background.set_breeze((0.48 + _weights[Weather.WIND] * 1.85) * intensity)
	_background.set_snow_cover(_weights[Weather.SNOW] * intensity)
	if winter != null: winter.sync(_weights[Weather.SNOW] * intensity)
	_background.set_ice_cover(_weights[Weather.ICE]) # Gameplay surface stays identifiable at zero cosmetic FX.
	if surface != null: surface.sync()
	if lighting != null: lighting.sync()
	AudioManager.weather_audio.sync(self, current_weather, daylight)

func _exit_tree() -> void :
	if is_instance_valid(AudioManager.weather_audio): AudioManager.weather_audio.detach(self)

func time_name() -> String:
	if daylight > 0.72: return L10n.text("日间")
	if daylight < 0.18: return L10n.text("夜间")
	return L10n.text("黄昏") if solar_phase < 0.5 else L10n.text("黎明")

func draw_weather(canvas: Node2D) -> void :
	if not running or rain_count==0: return
	if _drop_colors.size()!=rain_count:
		_drops.resize(rain_count*2)
		_drop_colors.resize(rain_count)
	var vp: = get_viewport().get_visible_rect().size
	if _rain_extent!=vp:
		_rain_extent = vp
		for i in MAX_RAIN:
			_rain_origins[i] = Vector2(_rain[i].x,_rain[i].y)*vp
	var hero: Vector2 = get_parent().player.get_global_transform_with_canvas().origin
	var wrap := vp+Vector2(64,64)
	for i in rain_count:
		var point := (_rain_origins[i]+_rain_velocity[i]*elapsed+_wind_offset).posmodv(wrap)-Vector2(32,32)
		var opacity := _rain_alpha[i]
		var distance := point.distance_squared_to(hero)
		if distance<85*85: opacity *= lerpf(0.25,1,smoothstep(20,85,sqrt(distance)))
		_drops[2*i] = point
		_drops[2*i+1] = point+_rain_tails[i]
		_drop_colors[i] = Color(0.64,0.79,0.95,opacity)
	canvas.draw_multiline_colors(_drops,_drop_colors,1.0,false)

# Ground splashes in rain, drifting pollen in sun and fireflies at dusk.
# Each motion is a function of world position and the pausable weather clock.
# The camera only determines which cells to draw. No particle nodes or combat RNG.
func draw_surface(canvas: Node2D) -> void:
	surface_marks = 0
	if not running or not _surface_field.visible: return
	var bounds := _snow_bounds()
	var low := Vector2i((bounds.position / SURFACE_CELL).floor())
	var high := Vector2i((bounds.end / SURFACE_CELL).ceil())
	var light: float = (_weights[0] + 0.55 * _weights[1]) * SettingsStore.weather_intensity
	var rain := float(rain_count) / MAX_RAIN
	var mote_count := 0
	var warm := GamePalette.WEATHER_SUN
	for y in range(low.y,high.y):
		if surface_marks >= SURFACE_LIMIT: break
		for x in range(low.x,high.x):
			if surface_marks >= SURFACE_LIMIT: break
			var hash_i: int = _background.cell_hash(x, y)
			var seed: Vector4 = _rain[hash_i % MAX_RAIN]
			var at := (Vector2(x,y) + Vector2(seed.x,seed.y)) * SURFACE_CELL
			if not bounds.has_point(at): continue
			var phase := seed.z * TAU
			if rain > 0.01:
				var t := fposmod(elapsed * (1.35 + seed.w) + phase, 1.0)
				var r := roundi(t * 7.0) + 1
				var water := Color(GamePalette.ICE_REFLECTION, rain * (1.0 - t) * 0.35)
				canvas.draw_texture_rect_region(FIELD_SHEET,Rect2(at-Vector2(10,6),Vector2(20,12)),
					Rect2(14+r*24,114,20,12),water)
			if light > 0.01:
				var time := elapsed * (0.7 + seed.w * 0.45) + phase
				var point := at + Vector2(cos(time) * 13, sin(time * 1.4) * 7)
				var pulse := light * (0.46 + 0.42 * sin(time * 2.2))
				_motes[mote_count] = Vector3(point.x,point.y,pulse)
				mote_count += 1
			surface_marks += 1
	# Keep each texture in one contiguous batch, including during rain transitions.
	var core_alpha: float = 0.8 - daylight * 0.39
	for i in mote_count:
		var mote := _motes[i]
		canvas.draw_rect(Rect2(Vector2(mote.x,mote.y) - Vector2.ONE, Vector2(2,2)), Color(warm,mote.z * core_alpha))
	if daylight >= 0.95 or mote_count == 0: return
	var glow: Texture2D = preload("res://script/combat_lighting.gd").glow_texture()
	var halo_alpha: float = 0.28 * (1.0 - daylight)
	for i in mote_count:
		var mote := _motes[i]
		canvas.draw_texture_rect(glow, Rect2(Vector2(mote.x,mote.y) - Vector2(9,9),Vector2(18,18)), false, Color(warm,mote.z * halo_alpha))

func draw_snow(canvas: Node2D) -> void :
	if not running or not _snow_seeded: return
	var hero: Vector2 = get_parent().player.global_position
	var zoom: = get_viewport().get_canvas_transform().get_scale().abs()
	for i in snow_count:
		var seed: Vector4 = _snow[i]
		var point: = _snow_positions[i]
		var alpha: = (0.32 + seed.w * 0.2) * lerpf(0.25, 1, smoothstep(20, 85, ((point - hero) * zoom).length()))


		var size: = Vector2.ONE * ((3.0 + seed.z * 2.5) if i % 4 == 0 else (1.8 + seed.z * 2.2)) / zoom
		canvas.draw_rect(Rect2(point - size * 0.5 + Vector2(0.7, 1.0) / zoom, size), Color(GamePalette.SNOW_TRACK, alpha * 0.5))
		canvas.draw_rect(Rect2(point - size * 0.5, size), Color(GamePalette.SNOW_FLAKE, alpha))
		if i % 4 == 0:
			_snow_stars[i / 4] = Vector3(point.x, point.y, alpha)

	for i in (snow_count + 3) / 4:
		var star: Vector3 = _snow_stars[i]
		var point: = Vector2(star.x, star.y)
		canvas.draw_line(point - Vector2(4.0, 0) / zoom, point + Vector2(4.0, 0) / zoom, Color(GamePalette.SNOW_FLAKE, star.z * 0.9), 1.0 / zoom.x, false)
		canvas.draw_line(point - Vector2(0, 4.0) / zoom, point + Vector2(0, 4.0) / zoom, Color(GamePalette.SNOW_FLAKE, star.z * 0.9), 1.0 / zoom.y, false)

func describe() -> Dictionary:
	return {"running": running, "stage": stage, "weather": NAMES[current_weather], "solar_phase": snappedf(solar_phase, 0.001), "daylight": snappedf(daylight, 0.001), "rain": rain_count, "snow": snow_count, "intensity": SettingsStore.weather_intensity, "audio": AudioManager.weather_audio.describe()}

func set_preview(kind: int, phase: float = -1) -> void :
	if phase >= 0: _start_phase = fposmod(phase - elapsed / CYCLE_SECONDS, 1)
	_select(clampi(kind, 0, NAMES.size()-1), true)

func enable_preview() -> void :
	if _preview != null: return
	add_to_group("diagnostic_ui")
	_preview = CanvasLayer.new()
	_preview.layer = 95
	_preview.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_preview)
	_buttons = HBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 10)
	_preview.add_child(_buttons)
	for title in [L10n.text("下个天气"), L10n.text("切换昼夜"), L10n.text("返回主页")]:
		var button: = Button.new()
		button.text = title
		_buttons.add_child(button)
	_buttons.get_child(0).pressed.connect( func(): set_preview((current_weather + 1) % NAMES.size()))
	_buttons.get_child(1).pressed.connect( func(): set_preview(current_weather, 0.0 if daylight < 0.5 else 0.5))
	_buttons.get_child(2).pressed.connect( func():
		get_parent().end_game()
		get_tree().current_scene.show_main_menu())
	_fit()

func owns_pointer(point: Vector2) -> bool:
	if _preview == null or not _preview.visible: return false
	for button in _buttons.get_children():
		if button.get_global_rect().has_point(point): return true
	return false

func _fit() -> void :
	var vp: = get_viewport().get_visible_rect().size
	var scale: = 2.0 if vp.y > vp.x else 1.0
	var hud_ui: float=HUD_LAYOUT.display_scale(self)
	UiFonts.apply_to_label(_caption, int(16*hud_ui))
	_caption.position = Vector2(HUD_LAYOUT.SIDE_MARGIN*hud_ui,(HUD_LAYOUT.header_top(self)+80)*hud_ui)
	_caption.size = Vector2(vp.x-88*hud_ui,HUD_LAYOUT.STATUS_ROW_HEIGHT*hud_ui)
	_caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	_caption.clip_text=true
	_caption.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	if _buttons == null: return
	var width: = minf(780, vp.x - 40)
	_buttons.position = Vector2((vp.x - width) * 0.5, vp.y - 76 * scale)
	for button in _buttons.get_children():
		button.custom_minimum_size = Vector2((width - 20) / 3, 56 * scale)
		UiFonts.apply_to_button(button, int(16 * scale))
	_buttons.set_deferred("size", Vector2(width, 56 * scale))

# Independent shuffled bag: every stage has exactly one hazard, regardless of weather.
func _select_stage_hazard() -> void:
	if not _hazard_profiles.has(stage):
		if _hazard_bag.is_empty():
			_hazard_bag.assign([0,1,2])
			for i in range(2,0,-1):
				var j := _hazard_rng.randi_range(0,i)
				var temp := _hazard_bag[i]
				_hazard_bag[i] = _hazard_bag[j]
				_hazard_bag[j] = temp
			if _hazard_profiles.size()>0 and _hazard_bag.back()==hazard_kind:
				var temp := _hazard_bag[0]
				_hazard_bag[0] = _hazard_bag[2]
				_hazard_bag[2] = temp
		_hazard_profiles[stage] = _hazard_bag.pop_back()
	set_hazard(_hazard_profiles[stage])

func set_hazard(kind: int) -> void:
	# Explicit override for Debug; weather preview never silently changes hazards.
	if hazard_kind!=kind:
		spikes.stop()
		electric_grid.stop()
		minefield.stop()
	hazard_kind = clampi(kind,0,2)
	_caption_stamp = -1

func hazard_enabled(kind: int) -> bool:
	# The duel owns its lightning stun and telegraphs. Keep the stage's weather.
	return hazard_kind==kind and surface.active() and not is_instance_valid(get_parent().spawner.stage_duelist)

# A separate arena can hide the world temporarily. Reuse the active profile,
# timers and the existing stage bags, including the chosen floor hazard.
func resume_after_duel() -> void:
	if running: return
	running = true
	set_process(true)
	_previous_camera = _camera_center()
	_field.show()
	_snow_field.show()
	_caption.show()
	_update_environment()
	AudioManager.weather_audio.bind_environment(self, current_weather, daylight)
