class_name WorldPartner
extends MapObject
## The lead creature walking one tile behind the player (HGSS). It steps onto the tile the player
## just left, at the player's pace, hopping ledges after it. A while facing it shows a mood line.
## Its picture is the species' 24x24 menu icon (two frames stacked = a little bob); without an icon
## it draws a round placeholder in its type's color. Spawned by WorldRuntime from partner.tscn.

@export_group("Look")
## Seconds per icon frame when the icon has two frames.
@export_range(0.05, 2.0, 0.05) var bob_seconds: float = 0.35
## Height of the hop arc in pixels when it follows over a ledge.
@export_range(0.0, 16.0, 1.0) var hop_height: float = 8.0

const TYPE_COLORS := {
	Types.Type.GRASS: Color("58b858"), Types.Type.FIRE: Color("f07838"), Types.Type.WATER: Color("4890e8"),
	Types.Type.BUG: Color("a8c030"), Types.Type.FLYING: Color("a0a8e8"), Types.Type.ELECTRIC: Color("f8d030"),
	Types.Type.NORMAL: Color("c8b890"), Types.Type.POISON: Color("a060c0"),
}

## The icon's resting height (set in partner.tscn: a 24x24 icon sits on the tile's bottom).
const ICON_Y := -8.0

var creature: Creature
var _player_was_moving: bool = false
## Where the player last stood still: the tile the partner moves to when the player steps off it.
var _rest_cell: Vector2i = Vector2i(-9999, -9999)
var _tween: Tween
var _bob_time: float = 0.0
var _flip: bool = false

@onready var _icon: Sprite2D = $Icon


func _init() -> void:
	blocks_movement = false


func can_interact() -> bool:
	return creature != null and visible


func show_creature(c: Creature) -> void:
	creature = c
	var tex := c.species.icon_texture if c.species != null else null
	_icon.texture = tex
	_icon.visible = tex != null
	if tex != null:
		_icon.vframes = maxi(1, tex.get_height() / maxi(tex.get_width(), 1))
	queue_redraw()
	Log.info("partner", "%s follows the player (%s)" % [c.display_name(), "icon" if tex != null else "placeholder"])


func _process(delta: float) -> void:
	var player := World.player
	if player == null or creature == null:
		return
	if not player.moving:
		_rest_cell = player.cell()
	elif not _player_was_moving:
		_follow(player)
	_player_was_moving = player.moving
	# Hidden while sharing the player's tile (just arrived on a map with no room behind).
	visible = player.moving or cell() != player.cell() or (_tween != null and _tween.is_running())
	_bob_time += delta
	if _icon.vframes > 1:
		_icon.frame = int(_bob_time / bob_seconds) % _icon.vframes
	else:
		# One-frame icons hop a pixel while walking.
		var hopping := player.moving and int(_bob_time / (bob_seconds * 0.5)) % 2 == 1
		_icon.position.y = ICON_Y - (1.0 if hopping else 0.0)


## The player just started a step: walk to the tile it is leaving, taking as long as it does.
func _follow(player: Player) -> void:
	var from := _rest_cell if _rest_cell.x > -9999 else Vector2i((player.position / TILE).round())
	if from == cell():
		return
	var map := World.map
	var ahead := from + player.facing_vector()
	var hop := map != null and map.ledge_facing(ahead) == int(player.facing)
	var seconds := player.hop_seconds * 2.0 if hop else (player.run_seconds if Input.is_action_pressed(&"b") else player.walk_seconds)
	var distance := absi(from.x - cell().x) + absi(from.y - cell().y)
	if distance > 2:
		set_cell(from)
		return
	var d := from - cell()
	if d.x != 0:
		_flip = d.x > 0
		_icon.flip_h = _flip
		queue_redraw()
	if _tween != null:
		_tween.kill()
	var start := position
	var finish := Vector2(from * TILE)
	var arc := hop_height if distance >= 2 else 0.0
	_tween = create_tween()
	_tween.tween_method(func(k: float) -> void:
		position = start.lerp(finish, k) - Vector2(0, sin(k * PI) * arc), 0.0, 1.0, seconds)


func interact(_player: Node) -> void:
	var line := _mood_line()
	Log.info("partner", "talked to %s: %s" % [creature.display_name(), line[1]])
	await Dialog.say([line[0]])


## [text, reason]
func _mood_line() -> Array:
	var who := creature.display_name()
	var ratio := float(creature.hp) / float(maxi(creature.max_hp(), 1))
	var hour := WorldRuntime.instance.hour() if WorldRuntime.instance != null else 12
	var map := World.map
	if ratio < 0.25:
		return ["%s is wobbling on its feet. It needs a rest." % who, "hp below a quarter"]
	if ratio < 0.5:
		return ["%s looks a little tired." % who, "hp below half"]
	if hour >= 20 or hour < 4:
		return ["%s gives a big sleepy yawn." % who, "night"]
	if map != null and map.encounters != null:
		return ["%s sniffs at the tall grass, eager to explore!" % who, "map has wild creatures"]
	if map != null and map.map_name.begins_with("Home"):
		return ["%s is looking around your home with curiosity." % who, "at home"]
	return ["%s is bouncing along happily beside you!" % who, "happy"]


func _draw() -> void:
	if creature == null or (_icon != null and _icon.texture != null):
		return
	# Placeholder: a round creature in its type's color with two eyes.
	var color: Color = TYPE_COLORS.get(creature.species.type_1, Color("c8b890")) if creature.species != null else Color.WHITE
	draw_circle(Vector2(8, 9), 6.5, Color("283040"))
	draw_circle(Vector2(8, 9), 5.5, color)
	draw_circle(Vector2(6, 7), 1.5, color.lightened(0.35))
	var eye_x := 1.0 if _flip else -1.0
	draw_rect(Rect2(Vector2(5.5 + eye_x, 8), Vector2(1, 2)), Color("283040"))
	draw_rect(Rect2(Vector2(9.5 + eye_x, 8), Vector2(1, 2)), Color("283040"))
