class_name WalkerTuning
extends Resource
## How the beetle walker moves.

## Walk speed in pixels per second.
@export_range(5, 200) var speed: float = 32.0
@export_range(100, 3000) var gravity: float = 1000.0
## Starts walking once it is this many pixels past the right edge of the screen, or closer.
@export_range(0, 200) var wake_margin: float = 24.0
## Seconds the flattened body stays before it disappears.
@export_range(0.0, 3.0, 0.1) var squash_time: float = 0.5
