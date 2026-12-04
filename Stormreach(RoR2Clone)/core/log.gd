class_name Log
## One line per decision: `[f<physics frame>][<tag>] <message>`. See RULES.md, "Code that explains itself".


static func info(tag: String, message: String) -> void:
	print("[f%d][%s] %s" % [Engine.get_physics_frames(), tag, message])
