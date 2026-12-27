extends SceneTree
const Pet=preload("res://pet.gd")
func _initialize():
	var path="user://test-care-"+str(OS.get_process_id())+".cfg"
	var p=Pet.new(path)
	var t=p.now()
	assert(not p.active)
	assert(not p.act("feed",t).ok)
	assert(p.act("adopt",t).ok)
	assert(not p.act("adopt",t).ok)
	assert(p.act("feed",t).ok)
	assert(not p.act("feed",t).ok)
	assert(p.act("game",t,3).ok)
	var care=p.act("brush",t)
	assert("Fireworks" in care.clips and "Evolution" in care.clips)
	assert(p.streak==1 and p.coins==11)
	assert(p.equip("Stargazer",t,"You").ok and p.coins==3)
	var restored=Pet.new(path)
	assert(restored.title=="Stargazer" and restored.coins==3 and restored.journal.size()==5)
	assert(restored.active and restored.xp==p.xp and restored.best==3 and restored.done.size()==3)
	assert(p.act("nap",t).ok)
	assert(not p.act("play",t).ok)
	t+=3600
	p.advance(t)
	assert(not p.sleeping and p.scores[2]>95)
	p.act("pause",t)
	var before=p.scores.duplicate()
	t+=86400
	p.advance(t)
	assert(p.scores==before)
	p.act("resume",t)
	t+=60
	p.advance(t)
	assert(p.done.is_empty())
	t+=86400*3
	before=p.scores.duplicate()
	p.advance(t)
	assert(abs(before[0]-p.scores[0]-44)<0.1)
	p.act("feed",t)
	t+=3600
	p.act("snack",t)
	assert(p.mess)
	assert(p.act("clean",t).ok and not p.mess)
	for i in 4:
		t+=3600*8
		p.advance(t)
	assert(p.scores[4]<60 and p.idle()=="Sick")
	assert(p.act("medicine",t).ok and p.scores[4]>=55)
	assert(p.active)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Passed care lifecycle and save tests")
	quit()
