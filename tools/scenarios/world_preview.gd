## Draws every map in world/maps/ to a PNG (tiles, people standing, object pictures) in
## user://map_previews/, for looking at maps without opening the editor. Headless-safe: it composes the
## images from the tile atlases, no rendering needed.
##   powershell -File .claude/scripts/play.ps1 -Scene res://tools/arena/arena_main.tscn -Scenario res://tools/scenarios/world_preview.gd
extends Node

const MAP_DIR := "res://world/maps/"
const OUT := "user://map_previews/"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for file in DirAccess.get_files_at(MAP_DIR):
		if file.ends_with(".tscn"):
			_preview(file)
	print("world_preview: wrote %s" % ProjectSettings.globalize_path(OUT))
	get_tree().quit()


func _preview(file: String) -> void:
	var map := (load(MAP_DIR + file) as PackedScene).instantiate()
	var rect := Rect2i()
	var layers: Array[TileMapLayer] = []
	for node in map.find_children("*", "TileMapLayer", true, false):
		var layer := node as TileMapLayer
		layers.append(layer)
		rect = rect.merge(layer.get_used_rect()) if rect.has_area() else layer.get_used_rect()
	var img := Image.create(rect.size.x * 16, rect.size.y * 16 + 16, false, Image.FORMAT_RGBA8)
	img.fill(Color.BLACK)
	var atlases := {}
	for layer in layers:
		for c in layer.get_used_cells():
			var source_id := layer.get_cell_source_id(c)
			if not atlases.has(source_id):
				var src := layer.tile_set.get_source(source_id) as TileSetAtlasSource
				atlases[source_id] = src.texture.get_image()
				(atlases[source_id] as Image).convert(Image.FORMAT_RGBA8)
			var coord := layer.get_cell_atlas_coords(c)
			var dst := (c - rect.position) * 16 + Vector2i(0, 16)
			img.blend_rect(atlases[source_id], Rect2i(coord * 16, Vector2i(16, 16)), dst)
	for node in map.find_children("*", "", true, false):
		var at := Vector2i(-1, -1)
		var tex: Texture2D
		var region := Rect2i()
		if node is GridWalker:
			var sprite := node.get_node_or_null(^"Sprite") as AnimatedSprite2D
			if sprite != null and sprite.sprite_frames != null:
				var anim: StringName = GridWalker.ANIMATIONS[(node as GridWalker).facing]
				var frame := sprite.sprite_frames.get_frame_texture(anim, 0) as AtlasTexture
				tex = frame.atlas
				region = Rect2i(frame.region)
				at = Vector2i((node as Node2D).position) + Vector2i(0, -8)
		elif node is Sprite2D and node.get_parent() is MapObject and not node.get_parent() is GridWalker:
			tex = (node as Sprite2D).texture
			if tex != null:
				region = Rect2i(Vector2i.ZERO, tex.get_size())
				at = Vector2i((node.get_parent() as Node2D).position)
		if tex != null and at.x >= 0:
			var src := tex.get_image()
			src.convert(Image.FORMAT_RGBA8)
			img.blend_rect(src, region, at - rect.position * 16 + Vector2i(0, 16))
	var out := OUT + file.get_basename() + ".png"
	img.save_png(out)
	print("world_preview: %s %s" % [file, rect])
	map.free()
