extends Node2D
## All equipment instances belong to one combatant. Only the main game owns
## the stage, reward system and player input.
@onready var player: CharacterBody2D = $Player
@onready var hand_weapon: Node2D = $HandWeapon
@onready var circle_weapon: Node2D = $CircleWeapon
@onready var gun_weapon: Node2D = $Weapon
@onready var effect_container: Node2D = $EffectContainer
@onready var drone_controller: Node2D = $DroneController
@onready var molotov_controller: Node2D = $MolotovController
@onready var freeze_controller: Node2D = $FreezeController
var trials: Node
var combat_feedback: Node2D
var combat_lighting: Node2D
const RUN_VARIETY: = preload("res://script/run_variety.gd")
var variety: Node2D
const POISON_TRAIL: = preload("res://script/poison_trail.gd")
var poison_trail: Node2D
const BANANA_FAN := preload("res://script/banana_fan.gd")
const GHOST_DASH := preload("res://script/ghost_dash.gd")
const BLOOD_VORTEX := preload("res://script/blood_vortex.gd")
const DRAW_SLASH := preload("res://script/draw_slash.gd")
const ICE_WAVE := preload("res://script/ice_wave.gd")
const LIGHT_THORN := preload("res://script/light_thorn.gd")
const BLACK_HOLE := preload("res://script/black_hole.gd")
const BOMB := preload("res://script/bomb_controller.gd")
const ARSENAL_COMBO := preload("res://script/arsenal_combo.gd")
var banana_fan: Node2D
var light_thorn: Node2D
var ghost_dash: Node2D
var turtle_school: Node2D
var pocket_school: Node2D
var summons: Node2D
var dimension_lab: Node2D
var blood_vortex: Node2D
var draw_slash: Node2D
var ice_wave: Node2D
var black_hole: Node2D
const RELIC_WEAPONS := preload("res://script/relic_weapons.gd")
var relic_weapons: Node2D
const ARCANE_WEAPONS := preload("res://script/arcane_weapons.gd")
var arcane_weapons: Node2D
const MELEE_WEAPONS := preload("res://script/melee_weapons.gd")
var melee_weapons: Node2D
const DRAGON_FISTS := preload("res://script/dragon_fists.gd")
var dragon_fists: Node2D
var skill_pairs: Node2D
var bomb_controller: Node2D
var arsenal_combo: Node2D
const EQUIPMENT_COMBOS := preload("res://script/equipment_combos.gd")
const LIGHTNING_FX: = preload("res://script/lightning_strike.gd")
const LIGHTNING_RING: = preload("res://script/lightning_ring.gd")
var lightning_ring: Node2D
var current_level: int = 1

func _create_weapon_support() -> void:
	lightning_ring = LIGHTNING_RING.new()
	lightning_ring.name = "LightningRing"
	add_child(lightning_ring)
	variety = RUN_VARIETY.new()
	variety.name = "RunVariety"
	add_child(variety)
	player.dash_completed.connect(variety.on_dash_completed)

func _create_weapon_controllers() -> void:
	poison_trail = POISON_TRAIL.new()
	poison_trail.name = "PoisonTrail"
	add_child(poison_trail)
	banana_fan = BANANA_FAN.new()
	banana_fan.name = "BananaFan"
	add_child(banana_fan)
	ghost_dash = GHOST_DASH.new()
	ghost_dash.name = "GhostDash"
	add_child(ghost_dash)
	turtle_school = preload("res://script/turtle_school.gd").new()
	add_child(turtle_school)
	pocket_school = preload("res://script/pocket_school.gd").new()
	add_child(pocket_school)
	summons = preload("res://script/summon_squad.gd").new()
	summons.name = "SummonSquad"
	add_child(summons)
	dimension_lab = preload("res://script/dimension_lab.gd").new()
	dimension_lab.name = "DimensionLab"
	add_child(dimension_lab)
	blood_vortex = BLOOD_VORTEX.new()
	blood_vortex.name = "BloodVortex"
	add_child(blood_vortex)
	draw_slash = DRAW_SLASH.new()
	draw_slash.name = "DrawSlash"
	add_child(draw_slash)
	ice_wave = ICE_WAVE.new()
	ice_wave.name = "IceWave"
	add_child(ice_wave)
	light_thorn = LIGHT_THORN.new()
	light_thorn.name = "LightThorn"
	add_child(light_thorn)
	black_hole = BLACK_HOLE.new()
	black_hole.name = "BlackHole"
	add_child(black_hole)
	arcane_weapons = ARCANE_WEAPONS.new()
	arcane_weapons.name = "ArcaneWeapons"
	add_child(arcane_weapons)
	melee_weapons = MELEE_WEAPONS.new()
	melee_weapons.name = "MeleeWeapons"
	add_child(melee_weapons)
	dragon_fists = DRAGON_FISTS.new()
	dragon_fists.name = "DragonFists"
	add_child(dragon_fists)
	skill_pairs = preload("res://script/skill_pairs.gd").new()
	skill_pairs.name = "SkillPairs"
	add_child(skill_pairs)
	relic_weapons = RELIC_WEAPONS.new()
	relic_weapons.name = "RelicWeapons"
	add_child(relic_weapons)
	bomb_controller = BOMB.new()
	bomb_controller.name = "BombController"
	add_child(bomb_controller)
	arsenal_combo = ARSENAL_COMBO.new()
	arsenal_combo.name = "ArsenalCombo"
	add_child(arsenal_combo)

func show_lightning_strikes(targets: Array[Vector2], color: Color) -> Node2D:
	var effect: = LIGHTNING_FX.new()
	effect.setup(targets, color)
	effect_container.add_child(effect)
	return effect
