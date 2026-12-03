extends CanvasLayer
## The battle. Not built yet: the battle agent fills this in. For now every battle is won at once.


func run(request: BattleRequest) -> Battles.Result:
	await get_tree().process_frame
	Log.info("battle", "placeholder battle: %s counts as won" % request.describe())
	return Battles.Result.WON
