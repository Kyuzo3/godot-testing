@tool
class_name CreatureSprite
extends Control
## A creature's battle picture: its species texture (front for foes, back for the player),
## or a placeholder blob in its type's colour while the species has no art yet.

## Placeholder body colours by type.
const TYPE_COLORS := {
	Types.Type.NORMAL: Color("b8a888"), Types.Type.FIRE: Color("f07838"), Types.Type.WATER: Color("4890e0"),
	Types.Type.GRASS: Color("58b850"), Types.Type.ELECTRIC: Color("f0d038"), Types.Type.ICE: Color("90d8e0"),
	Types.Type.FIGHTING: Color("c04830"), Types.Type.POISON: Color("a050b0"), Types.Type.GROUND: Color("d0b060"),
	Types.Type.FLYING: Color("a0a8f0"), Types.Type.PSYCHIC: Color("f06890"), Types.Type.BUG: Color("a8b820"),
	Types.Type.ROCK: Color("b8a038"), Types.Type.GHOST: Color("705898"), Types.Type.DRAGON: Color("7038f8"),
	Types.Type.DARK: Color("705848"), Types.Type.STEEL: Color("b8b8d0"), Types.Type.NONE: Color("a0a0a0"),
}

@export var back_view: bool = false:
	set(value):
		back_view = value
		queue_redraw()

var species: Species:
	set(value):
		species = value
		queue_redraw()


func _draw() -> void:
	if species == null:
		return
	var tex := species.back_texture if back_view else species.front_texture
	if tex != null:
		var s := tex.get_size()
		draw_texture(tex, Vector2((size.x - s.x) / 2.0, size.y - s.y).floor())
		return
	_draw_placeholder()


func _draw_placeholder() -> void:
	var body: Color = TYPE_COLORS.get(species.type_1, Color("a0a0a0"))
	var accent: Color = TYPE_COLORS.get(species.type_2, body.lightened(0.35)) if species.type_2 != Types.Type.NONE else body.lightened(0.35)
	var outline := body.darkened(0.55)
	var w := size.x
	var h := size.y
	var center := Vector2(w / 2.0, h * 0.62)
	var radius := Vector2(w * 0.36, h * 0.34)
	# Ears or fins, behind the body.
	_ellipse(center + Vector2(-radius.x * 0.6, -radius.y * 0.95), Vector2(w * 0.1, h * 0.14), outline)
	_ellipse(center + Vector2(radius.x * 0.6, -radius.y * 0.95), Vector2(w * 0.1, h * 0.14), outline)
	_ellipse(center + Vector2(-radius.x * 0.6, -radius.y * 0.95), Vector2(w * 0.08, h * 0.12), accent)
	_ellipse(center + Vector2(radius.x * 0.6, -radius.y * 0.95), Vector2(w * 0.08, h * 0.12), accent)
	_ellipse(center, radius + Vector2(1.5, 1.5), outline)
	_ellipse(center, radius, body)
	if back_view:
		# The back: a darker stripe and a tail.
		_ellipse(center + Vector2(0, -radius.y * 0.2), Vector2(radius.x * 0.25, radius.y * 0.6), body.darkened(0.15))
		_ellipse(center + Vector2(radius.x * 0.9, radius.y * 0.35), Vector2(w * 0.1, h * 0.07), accent)
		return
	_ellipse(center + Vector2(0, radius.y * 0.35), Vector2(radius.x * 0.6, radius.y * 0.5), body.lightened(0.4))
	for side in [-1.0, 1.0]:
		var eye := center + Vector2(side * radius.x * 0.38, -radius.y * 0.25)
		_ellipse(eye, Vector2(w * 0.065, h * 0.08), Color.WHITE)
		_ellipse(eye + Vector2(side * 0.5, 0.5), Vector2(w * 0.035, h * 0.05), Color("202028"))
	draw_line(center + Vector2(-2, radius.y * 0.08), center + Vector2(2, radius.y * 0.08), outline, 1.0)


func _ellipse(c: Vector2, r: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		points.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_colored_polygon(points, color)
