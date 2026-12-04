class_name Layers
## Physics layer bits. Names match project.godot [layer_names].
## world: level geometry, doors, buttons. item: everything the grab beam can hold.
## trigger: areas only (extraction zones, the truck), never solid.

const WORLD := 1
const PLAYER := 2
const MONSTER := 4
const ITEM := 8
const TRIGGER := 16
