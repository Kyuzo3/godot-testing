class_name BattleRequest
extends RefCounted
## What the overworld asks for when a battle starts. Passed to Battles.start().

enum Kind { WILD, TRAINER }

var kind: Kind = Kind.WILD
## The opposing creatures, in send-out order.
var foes: Array[Creature] = []
## Trainer battles: the trainer's name ("Bug Catcher Wes") and lines.
var trainer_name: String = ""
var intro_line: String = ""
var defeat_line: String = ""
## Money paid on a win: base payout x the level of the last foe creature (REFERENCE §9).
var prize_base: int = 0
## The trainer's picture in battle, if any.
var trainer_texture: Texture2D
## A battle the story needs to go on (the first rival battle): losing doesn't send the player home.
var loss_continues: bool = false


static func wild(creature: Creature) -> BattleRequest:
	var r := BattleRequest.new()
	r.kind = Kind.WILD
	r.foes = [creature]
	return r


static func trainer(name: String, team: Array[Creature], prize: int) -> BattleRequest:
	var r := BattleRequest.new()
	r.kind = Kind.TRAINER
	r.trainer_name = name
	r.foes = team
	r.prize_base = prize
	return r


func describe() -> String:
	var names := ", ".join(foes.map(func(c: Creature) -> String: return "%s Lv%d" % [c.display_name(), c.level]))
	return ("wild %s" % names) if kind == Kind.WILD else ("trainer %s with %s" % [trainer_name, names])
