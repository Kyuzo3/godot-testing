class_name GemPop
extends Node2D
## A gem that pops out of a block, spins up and vanishes. Visual only.

const LIFE := 0.5

var _age: float = 0.0


func _init(at: Vector2) -> void:
	position = at
	z_index = 5


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var t := _age / LIFE
	var lift := -sin(t * PI) * 28.0
	draw_set_transform(Vector2(0, lift), 0.0, Vector2(cos(t * TAU * 2.0), 1.0))
	Tiles.draw_gem(self, Vector2.ZERO)
