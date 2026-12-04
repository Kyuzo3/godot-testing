## Example scenario: waits a few frames, logs what the main scene holds, then quits.
## Copy it to drive the game: call the game's own functions, await frames or signals, then quit.
extends Node


func _ready() -> void:
	await get_tree().process_frame
	var main := get_tree().current_scene
	print("[scenario] main scene: %s with %d children" % [main.name, main.get_child_count()])
	await get_tree().create_timer(0.5).timeout
	print("[scenario] done")
	get_tree().quit()
