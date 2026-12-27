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

## Run the campaign duel through the final frame so all normal cleanup applies.
static func through_shuo(trial: Node) -> bool:
	if trial.kind != "shuo" or trial.flow != trial.TrialFlow.INTRO: return false
	if not trial.results.has("wooden") or trial.results.has("shuo"): return false
	var tree := trial.get_tree()
	if not tree.paused or trial.demon_prologue != null: return false
	trial.start_button.pressed.emit()
	if not trial.active_fight() or not is_instance_valid(trial.enemy): return false
	var boss: Node = trial.enemy
	boss.set_physics_process(false)
	boss.apply_hit({"damage":10000000.0, "damage_is_final":true})
	for frame in 44: boss._physics_process(1.0/60.0)
	if not trial._passed or trial.flow != trial.TrialFlow.RESULT or not tree.paused: return false
	if trial.settle_button != null or trial.lantern_button != null: return false
	trial.continue_button.pressed.emit()
	await tree.process_frame
	await tree.process_frame
	return trial.kind == "demon" and trial.results.shuo.passed and is_instance_valid(trial.demon_prologue)
