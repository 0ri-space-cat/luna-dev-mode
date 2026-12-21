extends RefCounted

const CATS := "EVERY 1 MIN\n   THEN SPAWN CAT"
const SLEEP := "WHEN SELF.DROPPED\n   THEN SET FOX.IS_ASLEEP = ON"
const FLOATING := "WHEN ACTOR.JUMPED\n   THEN SET ACTOR.GRAVITY_SCALE = 0"
const INDEX := [
	{"id":"cats","title":"Котопокалипсис","source":CATS},
	{"id":"preset","title":"Сонная лисичка","source":SLEEP},
	{"id":"jump","title":"Невесомость","source":FLOATING},
]

# Opened as drafts. Nothing runs until the player creates the script.
const EXAMPLES := [
	{"id":"fox_heals","title":"Лисья аптечка","target":"fox",
		"source":"WHEN ACTOR.HURT IF ACTOR.HP < 35 THEN HEAL ACTOR BY 8"},
	{"id":"luna_lands","title":"Цветное приземление","target":"luna",
		"source":"WHEN ACTOR.LANDS IF ACTOR.IS_ALIVE = ON THEN SET ACTOR.COLOR = 0.4"},
	{"id":"fox_timer","title":"Пора гулять","target":"fox",
		"source":"EVERY 5 MIN THEN SET ACTOR.IS_ASLEEP = OFF AND SET ACTOR.BEHAVIOR_MODE = WANDER"},
	{"id":"donut_two_rules","title":"Пончик с двумя правилами","target":"fox","host":"DONUT",
		"source":"WHEN SELF.DROPPED THEN SET FOX.IS_ASLEEP = ON",
		"extra":["WHEN SELF.PICKED_UP THEN SET ACTOR.IS_ASLEEP = OFF"]},
]
