## Runs a scenario script when the game is started with `-- --scenario=<path>`.
## Used by .claude/scripts/play.ps1 so Claude can drive the game headless. Does nothing otherwise.
extends Node

const ARG_PREFIX := "--scenario="


func _ready() -> void:
	var path := _scenario_path()
	if path.is_empty():
		return
	var script := load(path) as GDScript
	if script == null or not script.can_instantiate():
		push_error("[scenario] could not load %s" % path)
		get_tree().quit(1)
		return
	print("[scenario] starting %s" % path)
	var scenario: Node = script.new()
	scenario.name = "Scenario"
	# Added after the main scene so the scenario sees the game as the player would.
	get_tree().root.add_child.call_deferred(scenario)


func _scenario_path() -> String:
	if not OS.is_debug_build():
		return ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(ARG_PREFIX):
			return arg.trim_prefix(ARG_PREFIX)
	return ""
