extends Node
## Autoload `Battles`: starts a battle and waits for its result.
##   var result := await Battles.start(BattleRequest.wild(creature))
## The battle itself is the scene at BATTLE_SCENE (owned by battle/); its root has
##   func run(request: BattleRequest) -> Result   (a coroutine)
## While a battle runs the overworld is paused for input (Battles.active).

enum Result { WON, LOST, RAN, CAUGHT }

signal battle_started(request: BattleRequest)
signal battle_ended(request: BattleRequest, result: Result)

const BATTLE_SCENE := "res://battle/battle_scene.tscn"

var active: bool = false


func start(request: BattleRequest) -> Result:
	if active:
		push_error("[battle] a battle was started while another runs")
		return Result.RAN
	active = true
	Log.info("battle", "start: %s" % request.describe())
	battle_started.emit(request)
	var scene := load(BATTLE_SCENE) as PackedScene
	var battle := scene.instantiate()
	get_tree().root.add_child(battle)
	var result: Result = await battle.run(request)
	battle.queue_free()
	active = false
	Log.info("battle", "end: %s -> %s" % [request.describe(), Result.keys()[result]])
	battle_ended.emit(request, result)
	return result
