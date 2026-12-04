class_name Level
extends Node2D
## A level scene. Paint ground, stone and pillars in the Ground tile layer; drag blocks, gems,
## walkers, the PlayerStart marker, the GoalPole and the Fort where you want them.
## The level's size is the painted area of Ground.

const TILE := 16

var width_px: float = 0.0
var height_px: float = 0.0
var start_position: Vector2 = Vector2.ZERO
var pole: GoalPole
var fort: Fort

@onready var ground: TileMapLayer = $Ground


func _ready() -> void:
	var used := ground.get_used_rect()
	width_px = used.end.x * TILE
	height_px = used.end.y * TILE
	var start := get_node_or_null("PlayerStart") as Node2D
	if start == null:
		push_error("[level] %s has no PlayerStart marker" % name)
	else:
		start_position = start.global_position
	pole = _find_one(GoalPole) as GoalPole
	fort = _find_one(Fort) as Fort
	if pole == null:
		push_error("[level] %s has no GoalPole" % name)
	if fort == null:
		push_error("[level] %s has no Fort" % name)
	Log.info("level", "%s ready: %.0f x %.0f px, %d blocks, %d gems, %d walkers" % [
		name, width_px, height_px, _count(Block), _count(Gem), _count(Walker)])


func _find_one(type: Variant) -> Node:
	for node in find_children("*", "", true, false):
		if is_instance_of(node, type):
			return node
	return null


func _count(type: Variant) -> int:
	var n := 0
	for node in find_children("*", "", true, false):
		if is_instance_of(node, type):
			n += 1
	return n
