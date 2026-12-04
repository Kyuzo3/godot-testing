@tool
class_name GridWalker
extends MapObject
## A person who walks tile by tile: the player and every NPC.
## Its look is an AnimatedSprite2D child named Sprite with animations walk_down/up/left/right
## (frame 0 standing). Without one it draws a simple placeholder figure.

signal step_finished(cell: Vector2i)

enum Facing { DOWN, UP, LEFT, RIGHT }

const DIRECTIONS := { Facing.DOWN: Vector2i.DOWN, Facing.UP: Vector2i.UP, Facing.LEFT: Vector2i.LEFT, Facing.RIGHT: Vector2i.RIGHT }
const ANIMATIONS := { Facing.DOWN: &"walk_down", Facing.UP: &"walk_up", Facing.LEFT: &"walk_left", Facing.RIGHT: &"walk_right" }

@export var facing: Facing = Facing.DOWN:
	set(value):
		facing = value
		_update_look(false)
		queue_redraw()
## Placeholder colors when there is no Sprite child.
@export var body_color: Color = Color("4870c8")
@export var hair_color: Color = Color("402818")

var moving: bool = false


func _ready() -> void:
	super()
	_update_look(false)


static func facing_of(direction: Vector2i) -> Facing:
	for f: Facing in DIRECTIONS:
		if DIRECTIONS[f] == direction:
			return f
	return Facing.DOWN


func facing_vector() -> Vector2i:
	return DIRECTIONS[facing]


func face_toward(other_cell: Vector2i) -> void:
	var d := other_cell - cell()
	if absi(d.x) > absi(d.y):
		facing = Facing.RIGHT if d.x > 0 else Facing.LEFT
	elif d != Vector2i.ZERO:
		facing = Facing.DOWN if d.y > 0 else Facing.UP


## Walks one tile toward `direction` over `seconds`. Returns false (after turning) if the tile is blocked.
## `hop` makes it a ledge jump: two tiles with a little arc.
func step(direction: Vector2i, seconds: float, hop: bool = false) -> bool:
	facing = facing_of(direction)
	var tiles := 2 if hop else 1
	var target := cell() + direction * tiles
	var map := World.map
	# A hop checks its landing tile; the ledge tile it jumps over is "blocked" by design.
	if map == null or map.is_blocked(target, self):
		return false
	moving = true
	var start := position
	var finish := Vector2(target * TILE)
	_update_look(true)
	var t := 0.0
	var duration := seconds * tiles
	while t < duration:
		await get_tree().process_frame
		t += get_process_delta_time()
		var k := minf(t / duration, 1.0)
		position = start.lerp(finish, k)
		if hop:
			position.y -= sin(k * PI) * 8.0
	position = finish
	moving = false
	_update_look(false)
	step_finished.emit(target)
	return true


func _update_look(walking: bool) -> void:
	var sprite := get_node_or_null(^"Sprite") as AnimatedSprite2D
	if sprite == null or sprite.sprite_frames == null:
		return
	var anim: StringName = ANIMATIONS[facing]
	if sprite.sprite_frames.has_animation(anim):
		if walking:
			sprite.play(anim)
		else:
			sprite.animation = anim
			sprite.stop()
			sprite.frame = 0


func _draw() -> void:
	if get_node_or_null(^"Sprite") != null:
		return
	# Placeholder: a small person in the tile, with a dot showing where it faces.
	draw_rect(Rect2(4, 6, 8, 9), body_color)
	draw_rect(Rect2(4, 1, 8, 6), Color("f0c8a0"))
	draw_rect(Rect2(4, 0, 8, 3), hair_color)
	var eye := Vector2(8, 4) + Vector2(DIRECTIONS[facing]) * 3.0
	draw_rect(Rect2(eye - Vector2(1, 1), Vector2(2, 2)), Color("202020"))
