extends RefCounted
## Run the normal prologue, damage and fall callbacks in campaign flow checks.
static func win(trial: Node) -> bool:
	if trial.kind != "demon" or not is_instance_valid(trial.demon_prologue): return false
	trial.demon_prologue.skip_intro()
	trial.demon_prologue.action_button.pressed.emit()
	if not trial.active_fight() or not is_instance_valid(trial.enemy): return false
	trial.enemy.apply_hit({"damage":10000000.0, "damage_is_final":true})
	trial.enemy._physics_process(1.0)
	return trial.flow == trial.TrialFlow.RESULT and trial._passed
