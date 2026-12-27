extends SceneTree

func _initialize():
	var actor = preload("res://main.gd").new()
	for child in [actor.fox, actor.previous, actor.bubble, actor.caption, actor.state_label, actor.tray, actor.menu]:
		actor.add_child(child)
	actor.pet = preload("res://pet.gd").new("")
	actor.bubble.hide()
	actor.random_idle = false
	for action in ["GetTechy","LookUp"]:
		actor.play(action,false)
		# Simulate a two-second gap with only one engine tick delivered.
		actor.playback_tick -= 2000000
		actor._process(0.02)
		if actor.frame < 49 or actor.frame > 52 or actor.current != action:
			push_error("Failed to catch up " + action)
			quit(1)
			return
		print(action," after 2s gap: frame ",actor.frame)
		actor.playback_tick -= 3100000
		actor._process(0.02)
		if actor.current != "RestPose" or actor.frame != 1:
			push_error("Did not recover to rest")
			quit(1)
			return
	actor.free()
	print("Timing test passed")
	quit()
