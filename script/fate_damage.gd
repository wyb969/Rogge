extends RefCounted
## The hero, stage bosses and surviving wave enemies are direct children
## of their own run; never search for another run's player.
const RULE := preload("res://script/fate_symbols.gd")
const EXECUTE_FRACTION := 0.08
const SCALED := [RULE.LAST_STAND, RULE.SPEED, RULE.RAGNAROK]

static func _blessing(actor: Node2D) -> Node:
	var run := actor.get_parent()
	if run == null: return null
	var reversal: Node = run.get(&"reversal")
	return reversal.get(&"blessing") if reversal != null else null

static func mutual(actor: Node2D) -> bool:
	var blessing := _blessing(actor)
	return blessing != null and blessing.rule == RULE.MUTUAL

# A fan echoes the already mitigated tick. Snapshot its damage bonus here;
# the final hit must not roll a second bonus or execute during this preview.
static func echo(actor: Node2D, amount: float) -> float:
	var blessing := _blessing(actor)
	if blessing != null and blessing.rule in SCALED:
		return amount * blessing.damage_scale()
	return amount

static func resolve(actor: Node2D, amount: float, hp: float, maximum: float, final_hit := false) -> float:
	if amount <= 0.0 or hp <= 0.0: return amount
	var blessing := _blessing(actor)
	if blessing == null: return amount
	if not final_hit and blessing.rule in SCALED:
		return amount * blessing.damage_scale()
	match blessing.rule:
		RULE.MUTUAL:
			# A positive hit has already passed vulnerability and immunity checks.
			return hp
		RULE.DRAGON:
			# Use the post-hit fraction. Tolerate only roundoff from the
			# subtraction at exactly 8%, including difficulty-scaled bosses.
			if amount < hp and hp - amount < maximum * (EXECUTE_FRACTION - 1e-12):
				blessing.execution(actor.global_position)
				return hp
	return amount
