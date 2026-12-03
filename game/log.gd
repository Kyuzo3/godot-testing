class_name Log
## Writes tagged lines to the game log, with the frame number, so a run can be read back later.


static func info(tag: String, message: String) -> void:
	print("[f%d][%s] %s" % [Engine.get_physics_frames(), tag, message])
