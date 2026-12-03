@tool
class_name BattleBackground
extends Control
## The battle field: a soft sky, a grassy ground and the two platforms the creatures stand on.

@export var sky_top: Color = Color("a8d8f8")
@export var sky_bottom: Color = Color("e8f4f0")
@export var ground: Color = Color("b8e0a0")
@export var platform: Color = Color("88c070")
@export var platform_rim: Color = Color("609850")
## Platform centres and radii (foe at the top right, player at the bottom left).
@export var foe_platform: Rect2 = Rect2(188, 78, 46, 11)
@export var player_platform: Rect2 = Rect2(70, 140, 58, 13)


func _draw() -> void:
	var bands := 12
	var horizon := 58.0
	for i in bands:
		var t := float(i) / bands
		draw_rect(Rect2(0, horizon * t, size.x, horizon / bands + 1), sky_top.lerp(sky_bottom, t))
	draw_rect(Rect2(0, horizon, size.x, size.y - horizon), ground)
	# Faint stripes in the grass give it depth.
	for y in range(int(horizon) + 6, int(size.y), 9):
		draw_rect(Rect2(0, y, size.x, 1), ground.darkened(0.06))
	_platform(foe_platform)
	_platform(player_platform)


func _platform(r: Rect2) -> void:
	var c := r.position
	_ellipse(c + Vector2(0, 2), r.size + Vector2(2, 2), platform_rim)
	_ellipse(c, r.size, platform)
	_ellipse(c + Vector2(-r.size.x * 0.2, -r.size.y * 0.25), r.size * Vector2(0.5, 0.4), platform.lightened(0.12))


func _ellipse(c: Vector2, r: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		points.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_colored_polygon(points, color)
