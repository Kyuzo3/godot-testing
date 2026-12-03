# Godot conventions

Rules for every script, scene and resource in this project.

## Engine

- Use the Godot version in `project.godot` (`config/features`). Do not upgrade a project's version unless asked.
- The scripts look for Godot in the `GODOT` environment variable first, then on `PATH`.
- Claude's own runs are headless (`--headless`). A visible editor opens only when it is handed to the developer, and the reply says so.

## Logs

- Every run writes `user://logs/godot.log`, and older runs are kept next to it with a timestamp. On Windows that folder is `%APPDATA%\Godot\app_userdata\<project name>\logs\`.
- `print` goes to the log. `push_error` and `push_warning` also go to the log, with the script and line.

## GDScript

- Static typing everywhere: typed variables, parameters and return values.
- File names are `snake_case`, `class_name` is `PascalCase`, and node names in scenes are `PascalCase`.
- Signals go up and calls go down: a child emits a signal, and the parent calls the child's functions.

## Levels and objects

- A level is a scene (`level/<name>.tscn`) that designers open and edit in the editor. Its ground is real nodes they can see: a tile layer in 2D, or meshes with static bodies in 3D. Objects, spawn points and pickups are scene instances or `Marker2D`/`Marker3D` nodes placed by hand.
- Every object that appears in a level is its own scene with its hitboxes as shape nodes, so a designer can see and resize them. Never build level content or hitboxes in code. Runtime spawns (enemies, projectiles, drops) instance those scenes.
- Name every shape node for what it does, never a bare `Shape`. The shape that collides with the world is `BodyShape`. An area is named for its job (`Hitbox`, `Pickup`, `Grab`), and its shape takes the same name plus `Shape` (`HitboxShape`, `PickupShape`, `GrabShape`).
- Scripts that draw themselves are `@tool` so they show in the editor, and they skip gameplay with `Engine.is_editor_hint()`.

## Files

- `.tscn` and `.tres` files are text and may be edited directly. Keep `ext_resource` ids and `uid://` paths consistent with what Godot writes.
- Commit the `.uid` files next to scripts and shaders.
- Never hand-edit `.import` files or anything under `.godot/`. Godot regenerates them, and `.godot/` is not committed.
