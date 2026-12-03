class_name Block
extends StaticBody2D
## A block the hero can bump from below: a brick, a gem block or a power block.
## The origin is the block's centre.

enum Kind { BRICK, GEM, POWER, USED }

const SIZE := 16.0
const BOUNCE_TIME := 0.15

var kind: Kind = Kind.BRICK
var _bounce_left: float = 0.0


func _init(start_kind: Kind = Kind.BRICK) -> void:
	kind = start_kind


func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
	var rect := RectangleShape2D.new()
	rect.size = Vector2(SIZE, SIZE)
	var shape := CollisionShape2D.new()
	shape.shape = rect
	add_child(shape)


func bump(player: Player) -> void:
	var where := "block at (%.0f, %.0f)" % [global_position.x, global_position.y]
	match kind:
		Kind.USED:
			Log.info("block", "%s bumped: already used, nothing happens" % where)
			return
		Kind.GEM:
			kind = Kind.USED
			Log.info("block", "%s bumped: gives a gem" % where)
			get_parent().add_child(GemPop.new(global_position + Vector2(0, -SIZE)))
			Game.add_gem()
		Kind.POWER:
			kind = Kind.USED
			Log.info("block", "%s bumped: a sprout grows out" % where)
			var sprout := Sprout.new()
			sprout.position = position
			get_parent().add_child(sprout)
		Kind.BRICK:
			if player.is_big:
				Log.info("block", "%s bumped by the big hero: brick breaks" % where)
				_knock_walkers_on_top()
				get_parent().add_child(Debris.new(global_position))
				Game.add_score(Game.RULES.brick_score, "brick")
				queue_free()
				return
			Log.info("block", "%s bumped by the small hero: brick only bounces" % where)
	_bounce_left = BOUNCE_TIME
	_knock_walkers_on_top()


func _knock_walkers_on_top() -> void:
	var top := global_position.y - SIZE * 0.5
	for node in get_tree().get_nodes_in_group("walkers"):
		var walker := node as Walker
		if walker.is_alive() and absf(walker.global_position.x - global_position.x) < 14.0 and absf(walker.global_position.y - top) < 3.0:
			walker.squash("knocked by a bumped block")
			Game.add_score(Game.RULES.stomp_score, "knock")


func _process(delta: float) -> void:
	if _bounce_left > 0.0:
		_bounce_left = maxf(_bounce_left - delta, 0.0)
		queue_redraw()
	elif kind == Kind.GEM or kind == Kind.POWER:
		queue_redraw()


func _draw() -> void:
	var lift := -sin((1.0 - _bounce_left / BOUNCE_TIME) * PI) * 5.0 if _bounce_left > 0.0 else 0.0
	var r := Rect2(-8, -8 + lift, 16, 16)
	match kind:
		Kind.BRICK:
			Tiles.draw_brick(self, r)
		Kind.GEM, Kind.POWER:
			Tiles.draw_gem_block(self, r, Time.get_ticks_msec() / 1000.0)
		Kind.USED:
			Tiles.draw_used_block(self, r)
