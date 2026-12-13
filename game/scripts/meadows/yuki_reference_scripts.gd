extends RefCounted

const CATS := "EVERY 1 MIN\n   THEN SPAWN CAT"
const SLEEP := "WHEN SELF.DROPPED\n   THEN SET FOX.IS_ASLEEP = ON"
const FLOATING := "WHEN ACTOR.JUMPED\n   THEN SET ACTOR.GRAVITY_SCALE = 0"
const INDEX := [
	{"id":"cats","title":"Котопокалипсис","source":CATS},
	{"id":"preset","title":"Сонная лисичка","source":SLEEP},
	{"id":"jump","title":"Невесомость","source":FLOATING},
]
