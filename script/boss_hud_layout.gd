extends RefCounted

const SIDE_MARGIN := 12.0
const STATUS_ROW_HEIGHT := 26.0
const SIDE_COLUMN_OFFSET := 148.0
# Screen-space HUD, independent of card containers and world-camera zoom.
static func fit(panel: Control, bar: ProgressBar, title: Label, action: Label=null, slot: int=0, gem: Color=GamePalette.ENEMY_RED) -> float:
	var viewport:=panel.get_viewport()
	var ui:=display_scale(panel)
	var vp:=viewport.get_visible_rect().size
	# On wide layouts use the open space below the toolbar and beside XP.
	var wide := vp.x >= 832.0 * ui
	var width := minf(420 * ui, vp.x - (616 if wide else 32) * ui)
	var top := 60.0 if wide else header_top(panel) + 112.0
	panel.size=Vector2(width,12*ui)
	panel.position=Vector2((vp.x-width)*0.5,(top+20*slot)*ui)
	title.position=Vector2.ZERO
	title.custom_minimum_size=Vector2.ZERO
	title.size=Vector2(width,18*ui)
	title.clip_text=true
	title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	UiFonts.apply_to_label(title,int(13*ui),true)
	bar.position=Vector2.ZERO
	bar.size=Vector2(width,12*ui)
	bar.set_boss_gem(gem)
	if action!=null:
		action.position=Vector2(0,36*ui)
		action.size=Vector2(width,16*ui)
		action.clip_text=true
		UiFonts.apply_to_label(action,int(10*ui),true)
	title.hide()
	if action!=null: action.hide()
	return ui

static func display_scale(owner: Node) -> float:
	var viewport:=owner.get_viewport()
	var transform:=viewport.get_final_transform()
	var ratio:=1.0
	if OS.has_feature("web"):
		var css: Variant=JavaScriptBridge.eval("document.getElementById('canvas').getBoundingClientRect().width",true)
		if (css is float or css is int) and float(css)>0: ratio=float(viewport.get_tree().root.size.x)/float(css)
	var ui:=ratio/maxf((transform*Vector2.RIGHT-transform*Vector2.ZERO).length(),0.1)
	# Tiny/minimized and headless windows must still fit the logical viewport.
	var vp:=viewport.get_visible_rect().size
	return minf(ui,minf(vp.x/320.0,vp.y/240.0))

static func header_top(owner: Node) -> float:
	return 54.0 if owner.get_viewport().get_visible_rect().size.x/display_scale(owner)<600 else 14.0

# CSS pixels per virtual control, independent of browser pixel density.
static func control_scale_for(ui: float, user_scale: float) -> float:
	if not OS.has_feature("web"): return user_scale
	return maxf(1.0, 0.76 * ui) * user_scale

static func bottom_clearance(owner: Node, ui: float) -> float:
	if not OS.has_feature("web"): return 0.0
	# Allow a player-defined position to override the default safe area.
	var settings := owner.get_node("/root/SettingsStore")
	if settings.has_custom_dash(): return 0.0
	return 28.0 + 92.0 * control_scale_for(ui, settings.control_scale) + 6.0 * ui
