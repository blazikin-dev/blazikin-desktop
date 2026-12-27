extends SceneTree
func _initialize():
	test.call_deferred()

func test():
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.open_care()
	print("size ", scene.care_window.size, " scale ",scene.care_window.content_scale_factor," screen ",DisplayServer.screen_get_usable_rect(root.current_screen))
	var w=scene.care_window
	for k in ["welcome","adopt","feed","game","win","brush","nap","wake","pause","resume"]:
		if k=="game": w.trigger(k)
		elif k=="win":
			w.showing=false
			w.step=0
			for n in w.pattern.duplicate(): w.guess(n)
		elif k!="welcome": w.trigger(k)
		await create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		w.get_texture().get_image().save_png("res://.work/ui-"+k+".png")
		print(k," ",scene.current," ",scene.pet.xp)
	for page in ["shop","journal"]:
		w.page(page)
		await create_timer(0.15).timeout
		w.get_texture().get_image().save_png("res://.work/ui-"+page+".png")
	scene.equip_title("Stargazer")
	assert(scene.pet.title=="Stargazer" and scene.pet.coins==3)
	scene.open_settings()
	await create_timer(0.2).timeout
	scene.settings_window.get_texture().get_image().save_png("res://.work/ui-settings.png")
	scene.settings_window.toggle_option("interact")
	assert(root.mouse_passthrough)
	scene.menu_action(29)
	assert(not root.mouse_passthrough)
	scene.settings_window.toggle_option("ai_care")
	assert("error" in scene.dispatch({"action":"feed"},"pet_care"))
	scene.pet.scores[0]=10
	assert(scene.director.plan().next=="")
	scene.pet.cooldowns.erase("feed")
	assert(scene.director.plan().next=="feed")
	scene.settings_window.toggle_option("auto_care")
	scene.play("RestPose")
	await create_timer(0.3).timeout
	assert(scene.pet.journal[0].by=="Auto")
	print("Settings, mouse passthrough and automatic care passed")
	scene.stow()
	await create_timer(0.2).timeout
	scene.tray.pressed.emit(MOUSE_BUTTON_RIGHT,Vector2i(root.position+Vector2i(50,80)))
	await create_timer(0.2).timeout
	assert(scene.menu.visible and scene.stowed)
	print("Tray menu visible ",scene.menu.position," ",scene.menu.size)
	scene.menu.get_texture().get_image().save_png("res://.work/ui-tray.png")
	scene.menu.hide()
	scene.menu.id_pressed.emit(28)
	await create_timer(0.2).timeout
	assert(scene.settings_window.visible and scene.stowed)
	scene.settings_window.dismiss()
	scene.tray.pressed.emit(MOUSE_BUTTON_LEFT,Vector2i.ZERO)
	scene.tray.pressed.emit(MOUSE_BUTTON_LEFT,Vector2i.ZERO)
	assert(scene.current=="Show" and not scene.stowed)
	scene.menu.id_pressed.emit(1)
	assert(scene.current=="Hide")
	print("Tray button routing passed")
	quit()
