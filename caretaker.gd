extends RefCounted
# Shared by local routines and the MCP caretaker. Planning has no side effects.
const ROUTINES = ["essentials","companionship","daily"]
var model
var next_check := 0

func _init(pet):
	model=pet

func plan(routine="essentials"):
	var p=model
	var t=p.now()
	p.advance(t)
	var actions=[]
	var wait=""
	if not p.active: wait="Waiting for adoption."
	elif p.paused: wait="Care is paused."
	elif p.sleeping: wait="Let Blazikin finish resting."
	else:
		var food=p.scores[0]
		var joy=p.scores[1]
		var energy=p.scores[2]
		var hygiene=p.scores[3]
		var health=p.scores[4]
		if health<60: actions.append(["medicine","Health is below 60."])
		if p.mess: actions.append(["clean","The play space needs tidying."])
		if food<40: actions.append(["feed","Food is below 40."])
		if hygiene<45: actions.append(["bath","Hygiene is below 45."])
		if energy<25: actions.append(["nap","Energy is below 25."])
		if joy<40: actions.append(["cuddle","Joy is below 40."])
		if actions.is_empty() and routine=="daily":
			if not "Meal" in p.done and food<85: actions.append(["feed","Work toward the meal goal."])
			if not "Care" in p.done: actions.append(["brush","Work toward the care goal."])
			if not "Fun" in p.done and energy>35: actions.append(["walk","Work toward the fun goal."])
		if actions.is_empty() and routine=="companionship" and joy<80:
			actions.append(["play" if energy>=40 and food>50 else "praise","Spend time together."])
		if actions.is_empty(): wait="All set for now."
	var candidates=[]
	for item in actions:
		var seconds=maxi(0,int(p.cooldowns.get(item[0],0))-t)
		candidates.append({"action":item[0],"why":item[1],"wait_seconds":seconds})
	var first="" if candidates.is_empty() else candidates[0].action
	if first and candidates[0].wait_seconds>0:
		first=""
		wait="Let the current care action settle."
	return {"routine":routine,"next":first,"reason":wait if wait else candidates[0].why,"priorities":candidates}

func due():
	if Time.get_ticks_msec()<next_check: return ""
	next_check=Time.get_ticks_msec()+60000
	return plan().next
