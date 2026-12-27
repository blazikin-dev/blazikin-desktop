extends Node2D

const GROUPS = {
	"Care": ["Adopt","EatChew","Sleeping","Pooping","Cleaning","BathTime","Bathing","BrushTeeth","Sick","Medicine","Evolution"],
	"Activities": ["IdleWalk","WalkSideways","RollAround","ToyPlay","MiniGame","Sitting","TimeOut","GiftGive","Fireworks","ChristmasTree","Departure"],
	"Feelings": ["HappyPraise","RefuseNo","SadCrying","AngryTantrum","Annoyed","Blushing","CloseUp","Confused","Dizzy","ExcitedSparkles","FacingAway","KissBlush","Laughing","Pleading","Shocked","Shouting","Smug","Tripping"],

	"Essentials": ["Show","Hide","RestPose","Greeting","GoodBye","Wave","Alert","GetAttention","Explain","Hearing_1"],
	"Work": ["Writing","Print","Save","SendMail","Searching","CheckingSomething","EmptyTrash","Processing","Thinking","Congratulate"],
	"Special": ["GetArtsy","GetTechy","GetWizardy"],
	"Idle": ["Idle1_1","IdleAtom","IdleEyeBrowRaise","IdleFingerTap","IdleHeadScratch","IdleRopePile","IdleSideToSide","IdleSnooze"],
	"Point": ["GestureUp","GestureDown","GestureLeft","GestureRight"],
	"Look": ["LookUp","LookUpLeft","LookUpRight","LookDown","LookDownLeft","LookDownRight","LookLeft","LookRight"]
}
const EXITS = ["Hide","GoodBye"]
const ENTRIES = ["Show","Greeting"]
const Pet = preload("res://pet.gd")
const CareWindow = preload("res://care_window.gd")
var pet
var care_window
var care_tick := 0
var director
var settings_window
var test_session := "--care-test" in OS.get_cmdline_user_args()
var options_extra := {"interact":true,"auto_care":false,"launch_hidden":false,"reminder_wake":true,"ai_care":true}
var registered_prompts := []
const SettingsWindow=preload("res://settings_window.gd")
const Caretaker=preload("res://caretaker.gd")
var states := []
var pending := []
var current := ""
var stowed := false
var random_idle := true
var idle_at := 0
var stream: PackedByteArray
var cursor := 0
var resident := {}
var slowest_decode := 0
var last_decode := 0
var count := 0
var frame := 0
var elapsed := 0.0
var playback_tick := 0
var longest_gap_us := 0
var previous_gap_us := 0
var previous_state := ""
var previous_duration_ms := 0
var started_us := 0
var half_speed := false
var fox := Sprite2D.new()
var previous := Sprite2D.new()
var tray := StatusIndicator.new()
var menu := PopupMenu.new()
var bubble := PanelContainer.new()
var caption := Label.new()
var state_label := Label.new()
var dismiss_at := 0
var alarm_at := 0
var reminder := ""
var prefs := ConfigFile.new()
var win: Window
var runtime
var registered := []
var last_rect := Rect2i()
var headless := DisplayServer.get_name() == "headless"

func _ready():
	pet = Pet.new("" if "--care-test" in OS.get_cmdline_user_args() else Pet.PATH)
	director=Caretaker.new(pet)
	for group in GROUPS.values():
		states.append_array(group)
	win = get_window()
	win.transparent_bg = true
	get_tree().auto_accept_quit = false
	fox.centered = false
	add_child(fox)
	previous.centered = false
	add_child(previous)
	build_bubble()
	build_state_label()
	if not headless:
		if not test_session: prefs.load("user://desktop.cfg")
		for option in options_extra:
			options_extra[option]=prefs.get_value("desk",option,options_extra[option])
		half_speed=prefs.get_value("desk","half_speed",false)
		state_label.visible=prefs.get_value("desk","labels",false)
		win.mouse_passthrough=not options_extra.interact
		random_idle = prefs.get_value("desk","idle",true)
		win.always_on_top = prefs.get_value("desk","pin",true)
		win.size = Vector2i(640,470) * float(prefs.get_value("desk","scale",0.7))
		var pos = prefs.get_value("desk","position",false)
		if pos is Vector2i and on_screen(pos):
			win.position = pos
		else:
			home()
		care_window = CareWindow.new()
		care_window.setup(pet)
		add_child(care_window)
		care_window.chosen.connect(care_action,CONNECT_DEFERRED)
		care_window.title_selected.connect(equip_title,CONNECT_DEFERRED)
		settings_window=SettingsWindow.new()
		settings_window.init_settings(self)
		add_child(settings_window)
		build_menu()
		tray.icon = preload("res://icon.png")
		tray.tooltip = "Blazikin Desktop"
		add_child(tray)
		# StatusIndicator.menu suppresses pressed, so route both buttons here.
		tray.pressed.connect(tray_pressed)
		win.close_requested.connect(func(): play("Hide"))
	if Engine.has_singleton("JustAMCPRuntime"):
		runtime = Engine.get_singleton("JustAMCPRuntime")
		register_mcp()
	reset_idle()
	play("RestPose" if "--rest" in OS.get_cmdline_user_args() else "Show")
	if "--tray" in OS.get_cmdline_user_args() or (options_extra.launch_hidden and not "--rest" in OS.get_cmdline_user_args()):
		stow()

	if "--care" in OS.get_cmdline_user_args(): open_care.call_deferred()

func tray_pressed(button,position_on_screen):
	match button:
		MOUSE_BUTTON_LEFT: tray_summon()
		MOUSE_BUTTON_RIGHT: popup_at(Vector2i(position_on_screen))
		MOUSE_BUTTON_MIDDLE: open_care()

func popup_at(point:Vector2i):
	menu.reset_size()
	var area=DisplayServer.screen_get_usable_rect(DisplayServer.get_screen_from_rect(Rect2i(point,Vector2i(2,2))))
	var pos=point.clamp(area.position,(area.end-menu.size).max(area.position))
	menu.popup(Rect2i(pos,menu.size))

func tray_summon():
	# Idempotent for the pair of press events from a tray double-click.
	if current!="Show": play("Show")

func options():
	var result=options_extra.duplicate()
	result.merge({"pin":win.always_on_top,"idle":random_idle,"labels":state_label.visible,"half_speed":half_speed,"scale":win.size.x/640.0})
	return result

func set_option(key,value):
	match key:
		"pin": win.always_on_top=value
		"idle":
			random_idle=value
			reset_idle()
		"labels":
			state_label.visible=value
			last_rect=Rect2i()
		"half_speed": half_speed=value
		"interact":
			options_extra.interact=value
			win.mouse_passthrough=not value
			last_rect=Rect2i()
		_:
			if key in options_extra: options_extra[key]=value
	if not headless:
		menu.set_item_checked(menu.get_item_index(23),win.always_on_top)
		menu.set_item_checked(menu.get_item_index(29),options_extra.interact)
		menu.set_item_checked(menu.get_item_index(22),random_idle)
	save_settings()

func open_settings():
	if headless: return
	care_window.dismiss()
	settings_window.present(win)

func equip_title(item):
	var result=pet.equip(item,pet.now(),"You")
	if result.ok: play(result.clips[0])
	care_window.notify_action(result.text)

func open_care():
	if headless: return
	if stowed or current in EXITS: play("Show")
	settings_window.dismiss()
	care_window.present(win)

func care_action(key:String, score:int=-1, source:String="You"):
	var result=pet.act(key,pet.now(),score,source)
	result["pet"]=pet.status()
	if stowed or current in EXITS: return result
	if not headless and not alarm_at: tray.tooltip="Blazikin • "+pet.hint()
	if result.clips:
		play(result.clips[0])
		pending=result.clips.slice(1)
	if care_window and care_window.visible: care_window.notify_action(result.text)
	else: say(result.text,4)
	result["pet"]=pet.status()
	return result

func on_screen(pos: Vector2i):
	for i in DisplayServer.get_screen_count():
		if DisplayServer.screen_get_usable_rect(i).has_point(pos + win.size / 2):
			return true
	return false

func home():
	win.position = DisplayServer.screen_get_usable_rect(DisplayServer.get_primary_screen()).end - win.size - Vector2i(12,12)

func save_settings():
	if headless or test_session: return
	for k in options_extra: prefs.set_value("desk",k,options_extra[k])
	prefs.set_value("desk","half_speed",half_speed)
	prefs.set_value("desk","labels",state_label.visible)
	prefs.set_value("desk","idle",random_idle)
	prefs.set_value("desk","pin",win.always_on_top)
	prefs.set_value("desk","position",win.position)
	prefs.set_value("desk","scale",win.size.x/640.0)
	prefs.save("user://desktop.cfg")

func build_state_label():
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#38231f")
	box.border_color = Color("#ffad64")
	box.set_border_width_all(2)
	box.set_corner_radius_all(24)
	state_label.add_theme_stylebox_override("normal",box)
	state_label.add_theme_color_override("font_color",Color("#fff5df"))
	state_label.add_theme_font_size_override("font_size",31)
	state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	state_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	state_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	state_label.hide()
	add_child(state_label)

func label_state():
	state_label.text = current
	var width := maxf(190,state_label.get_minimum_size().x+52)
	state_label.size = Vector2(width,58)
	state_label.position = Vector2(round(320-width/2),46)

func build_bubble():
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#fff6e6")
	box.border_color = Color("#693323")
	box.set_border_width_all(3)
	box.set_corner_radius_all(22)
	box.content_margin_left = 20
	box.content_margin_right = 20
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	bubble.add_theme_stylebox_override("panel",box)
	bubble.position = Vector2(48,8)
	bubble.size = Vector2(544,102)
	caption.add_theme_color_override("font_color",Color("#41251e"))
	caption.add_theme_font_size_override("font_size",21)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.max_lines_visible = 3
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_child(caption)
	add_child(bubble)
	bubble.hide()
	bubble.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed: bubble.hide()
	)

func say(message: String, seconds: float):
	caption.text = message
	dismiss_at = Time.get_ticks_msec() + int(seconds*1000)
	bubble.show()

func build_menu():
	menu.force_native=true
	add_child(menu)
	menu.prefer_native_menu = false
	menu.add_item("Show Blazikin",0)
	menu.add_item("Hide Blazikin",1)
	menu.add_item("Pet care...",27)
	menu.add_item("Settings...",28)
	menu.add_separator()
	menu.add_check_item("Mouse interaction",29)
	menu.add_check_item("Always above other apps",23)
	menu.add_check_item("Random idle animations",22)
	menu.set_item_checked(menu.get_item_index(23),win.always_on_top)
	menu.set_item_checked(menu.get_item_index(29),options_extra.interact)
	menu.set_item_checked(menu.get_item_index(22),random_idle)
	menu.add_separator()
	for group in GROUPS:
		var sub := PopupMenu.new()
		sub.force_native=true
		menu.add_child(sub)
		for action in GROUPS[group]:
			sub.add_item(action,states.find(action))
		sub.id_pressed.connect(func(id): play(states[id]))
		menu.add_submenu_node_item(group,sub)
	menu.add_separator()
	menu.add_item("Start 25-minute focus timer",20)
	menu.add_item("Cancel timer",21)
	menu.add_item("Change size",24)
	menu.add_item("Center on primary screen",25)
	menu.add_separator()
	menu.add_item("Quit Blazikin",26)
	menu.id_pressed.connect(menu_action)

func menu_action(id):
	match id:
		0: play("Show")
		1: play("Hide")
		20:
			set_timer(1500,"Focus session complete. Time for a stretch!")
			play("Writing")
			say("Focus timer started for 25 minutes.",5)
		21:
			alarm_at = 0
			tray.tooltip = "Blazikin Desktop"
		22: set_option("idle",not random_idle)
		23: set_option("pin",not win.always_on_top)
		28: open_settings()
		29: set_option("interact",not options_extra.interact)
		24: resize(1.0 if win.size.x < 500 else (0.5 if win.size.x >= 640 else 0.7))
		25:
			win.position = DisplayServer.screen_get_usable_rect(DisplayServer.get_primary_screen()).get_center() - win.size/2
			play("Show")
		27: open_care()
		26: get_tree().quit()
	save_settings()

func resize(factor):
	var anchor = win.position + Vector2i(win.size.x/2,win.size.y)
	win.size = Vector2i(Vector2(640,470)*factor)
	win.position = anchor - Vector2i(win.size.x/2,win.size.y)
	last_rect = Rect2i()

func _unhandled_input(e):
	if not options_extra.interact: return
	if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		save_settings()
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_RIGHT:
			popup_at(DisplayServer.mouse_get_position())
		elif e.button_index == MOUSE_BUTTON_MIDDLE: open_care()
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.double_click: play("Show")
			else: win.start_drag()

func reset_idle():
	idle_at = Time.get_ticks_msec() + randi_range(18000,42000)

func native_visibility(show_window: bool):
	if headless: return
	var path = OS.get_executable_path().get_base_dir().path_join("TrayWindow.exe")
	if OS.has_feature("editor"):
		path = ProjectSettings.globalize_path("res://output/TrayWindow.exe")
	var hwnd = DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE)
	var args = [str(hwnd),str(OS.get_process_id()),"show" if show_window else "hide"]
	if not FileAccess.file_exists(path) or OS.execute(path,args) != 0:
		win.mode = Window.MODE_WINDOWED if show_window else Window.MODE_MINIMIZED

func stow():
	if settings_window: settings_window.dismiss()
	if care_window: care_window.dismiss()
	pending.clear()
	bubble.hide()
	stowed = true
	current = "Hidden"
	stream = PackedByteArray()
	if not headless:
		save_settings()
		native_visibility(false)

func play(action: String, interrupt := true):
	if interrupt:
		pending.clear()
		reset_idle()
	if (stowed or current in EXITS) and action in EXITS: return
	# Keep the rest loop and frequently repeated reactions resident (about 6 MB).
	var file:PackedByteArray = resident.get(action,PackedByteArray())
	if file.is_empty():
		file=FileAccess.get_file_as_bytes("res://clips/"+("Wave" if action=="Adopt" else action)+".frames")
		if action in ["RestPose","Blushing","CloseUp"]: resident[action]=file
	if file.is_empty():
		push_error("Missing animation "+action)
		return
	# Interrupted actions have not reached the shared RestPose frame yet.
	if interrupt and not stowed and fox.texture and frame < count:
		previous.texture = fox.texture
		previous.position = fox.position
		previous.modulate.a = 1
		fox.modulate.a = 0
		stream = PackedByteArray()
	else:
		previous.texture = null
		fox.modulate.a = 1
	stream = file
	count = stream.decode_u32(0)
	cursor = 4
	last_decode=slowest_decode
	slowest_decode=0
	frame = 0
	elapsed = 0
	var tick := Time.get_ticks_usec()
	previous_state = current
	previous_gap_us = longest_gap_us
	previous_duration_ms = roundi((tick - started_us) / 1000.0) if started_us else 0
	started_us = tick
	playback_tick = tick
	longest_gap_us = 0
	current = action
	label_state()
	if action in EXITS or action in ENTRIES: bubble.hide()
	var was_stowed = stowed
	stowed = false
	draw_frame(0)
	if was_stowed: native_visibility(true)

func draw_frame(target):
	while frame <= target and frame < count:
		var origin := Vector2i(stream.decode_u16(cursor),stream.decode_u16(cursor+2))
		var length := stream.decode_u32(cursor+4)
		cursor += 8+length
		frame += 1
		if frame <= target: continue
		var began := Time.get_ticks_usec()
		var img := Image.new()
		if img.load_webp_from_buffer(stream.slice(cursor-length,cursor)) != OK:
			push_error("Damaged animation "+current)
			return
		fox.texture = ImageTexture.create_from_image(img)
		fox.position = origin
		slowest_decode=maxi(slowest_decode,Time.get_ticks_usec()-began)
		if not headless: hit_area(Rect2i(origin,img.get_size()))

func hit_area(rect: Rect2i):
	if not options_extra.interact: return
	if state_label.visible: rect = rect.merge(Rect2i(state_label.get_rect()))
	if bubble.visible: rect = rect.merge(Rect2i(48,8,544,102))
	if rect == last_rect: return
	last_rect = rect
	var a = Vector2(rect.position)*Vector2(win.size)/Vector2(640,470)
	var b = Vector2(rect.end)*Vector2(win.size)/Vector2(640,470)
	win.mouse_passthrough_polygon = PackedVector2Array([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)])

func set_timer(seconds, message):
	alarm_at = Time.get_ticks_msec()+int(seconds*1000)
	reminder = message
	tray.tooltip = "Blazikin Desktop • Timer running"

func _process(_delta):
	var now = Time.get_ticks_msec()
	if now>=care_tick:
		care_tick=now+15000
		if pet.active and not pet.paused:
			var was_asleep=pet.sleeping
			pet.advance(pet.now())
			if not headless and not alarm_at: tray.tooltip="Blazikin • "+pet.hint()
			if was_asleep and not pet.sleeping and not stowed and current in ["RestPose","Sleeping"] and not pending and random_idle:
				play("ExcitedSparkles")
	if options_extra.auto_care and pet.active and not pet.paused and not pending and (stowed or (current=="RestPose" and not bubble.visible)) and (not care_window or not care_window.visible):
		var auto_action=director.due()
		if auto_action: care_action(auto_action,-1,"Auto")
	if alarm_at and now >= alarm_at and (options_extra.reminder_wake or (not stowed and not current in EXITS)):
		alarm_at = 0
		tray.tooltip = "Blazikin Desktop"
		play("Alert")
		say(reminder,15)
	if stowed: return
	if bubble.visible and now >= dismiss_at: bubble.hide()
	# Engine deltas can be capped after a slow frame. Keep video on a
	# monotonic clock and let draw_frame skip obsolete compressed frames.
	var tick := Time.get_ticks_usec()
	var gap := tick - playback_tick
	longest_gap_us = maxi(longest_gap_us, gap)
	playback_tick = tick
	elapsed += gap / 1000000.0 * (0.5 if half_speed and current != "RestPose" else 1.0)
	if previous.texture:
		var progress := smoothstep(0.0,0.14,elapsed)
		previous.modulate.a = 1.0-progress
		fox.modulate.a = progress
		if progress >= 1.0: previous.texture = null
	# Settle on the asleep pose between interactions. Assistant commands still interrupt.
	if current=="Sleeping" and pet.sleeping and not pet.paused and not pending and random_idle:
		elapsed=minf(elapsed,2.5)
	var target := int(elapsed*24)
	if target < count:
		draw_frame(target)
	elif current in EXITS:
		stow()
	elif pending:
		play(pending.pop_front(),false)
	elif random_idle and current == "RestPose" and now >= idle_at:
		reset_idle()
		if pet.active and not pet.paused and (pet.sleeping or pet.mess or pet.scores[4]<60 or randf()<0.55):
			play(pet.idle())
		else: play(GROUPS.Idle.pick_random())
	else:
		play("RestPose",false)

func _exit_tree():
	if pet and pet.active: pet.save()
	if not tray.is_inside_tree(): tray.free()
	if not menu.is_inside_tree(): menu.free()
	save_settings()
	if runtime:
		for tool in registered: runtime.unregister_tool(tool)
		for id in registered_prompts: runtime.unregister_prompt(id)

func register_mcp():
	var action = {"type":"string","enum":states}
	var message = {"type":"string","minLength":1,"maxLength":120}
	var routine={"routine":{"type":"string","enum":Caretaker.ROUTINES}}
	tool("pet_plan","Read ranked needs, cooldowns and next action. Choose essentials, companionship or daily.",routine)
	tool("pet_tend","Recheck needs and perform at most one recommended care action. No adoption, waking, spending or resuming.",routine)
	tool("pet_journal","Read the latest 32 care events and who performed them.",{})
	tool("settings","Read desktop, interaction, reminder and care preferences.",{})
	tool("settings_panel","Open settings on this computer.",{})
	tool("pet_status","Read local pet needs, bond, goals and progression.",{})
	tool("pet_care","Change pet care. Adopt only at the user’s request. Works silently when hidden. Use desktop_pet_panel for the memory game.",{"action":{"type":"string","enum":Pet.ACTIONS}},["action"])
	tool("pet_panel","Open the interactive pet care window.",{})
	tool("status","Inspect playback, queue, timer and window.",{})
	tool("catalog","List all animations by category.",{})
	tool("summon","Bring the assistant out of the tray.",{})
	tool("banish","Clear queue and hide in the tray.",{})
	tool("play","Interrupt with one state. Show or Greeting summons. Hide or GoodBye exits.",{"state":action},["state"])
	tool("sequence","Play up to 12 states in order. Only the last may exit.",{"states":{"type":"array","items":action,"minItems":1,"maxItems":12}},["states"])
	tool("say","Display a short plain-text tip. Defaults to Explain for eight seconds.",{"text":message,"seconds":{"type":"number","minimum":1,"maximum":60},"state":action},["text"])
	tool("remind","Set one local reminder. When due it summons the assistant even if stowed.",{"text":message,"seconds":{"type":"number","minimum":1,"maximum":86400}},["text","seconds"])
	tool("cancel","Cancel the pending reminder.",{})
	tool("configure","Set half speed for actions, animation labels, random idles, pinning, size or desktop window coordinates.",{"half_speed":{"type":"boolean"},"labels":{"type":"boolean"},"interact":{"type":"boolean"},"idle":{"type":"boolean"},"pin":{"type":"boolean"},"scale":{"type":"number","minimum":0.5,"maximum":1.0},"x":{"type":"integer"},"y":{"type":"integer"}})
	add_guide("blazikin_caretaker","Check needs and help Blazikin safely.","Read desktop_settings, desktop_pet_status and desktop_pet_plan with routine essentials. If care is authorized, enabled and unpaused, use desktop_pet_tend once. Respect cooldowns. Do not adopt, wake, summon or spend. Report what changed and the next need.")
	add_guide("blazikin_daily","Plan a daily care session.","Read desktop_pet_status and desktop_pet_journal. Use desktop_pet_plan with routine daily. Summarize the streak, missing goals and one recommended action. If asked to help, call desktop_pet_tend with routine daily once and verify the result.")
	add_guide("blazikin_play","Choose a bonding activity.","Check desktop_pet_plan with routine companionship. Respect sleep and pause. Suggest a walk, play or a cuddle if available. The memory game belongs to the user. Offer desktop_pet_panel for it.")
	add_guide("blazikin_focus","Set up a quiet work session.","Read desktop_settings and desktop_status. If requested, disable mouse interaction using desktop_configure with interact false, then set a desktop_remind timer. Explain how the tray restores input. Do not replace an active reminder without asking.")
	registered_prompts.append("desktop_guide")
	runtime.register_prompt("desktop_guide","How to use Blazikin Desktop",func(_args):
		return "Use desktop_status and desktop_catalog. Read desktop_pet_status before desktop_pet_care. Ordinary animation playback never changes pet needs. Ask before summoning a stowed assistant. Show concise tips via desktop_say. Gestures are visual only. Never put sensitive content on screen."
	)

func add_guide(id,description,content):
	registered_prompts.append(id)
	runtime.register_prompt(id,description,func(_args): return content)

func tool(key, description, properties, required=[]):
	var id = "desktop_"+key
	registered.append(id)
	runtime.register_tool(id,description,{"type":"object","properties":properties,"required":required,"additionalProperties":false},dispatch.bind(key))

func status():
	return {"interact":options_extra.interact,"labels":state_label.visible,"half_speed":half_speed,"label":state_label.text if state_label.visible and not stowed else "","state":current,"hidden":stowed,"queue":pending.duplicate(),"idle":random_idle,"pin":win.always_on_top,"scale":win.size.x/640.0,"x":win.position.x,"y":win.position.y,"timer_seconds":maxi(0,ceili((alarm_at-Time.get_ticks_msec())/1000.0)),"frame":frame,
		"previous_decode_ms":last_decode/1000.0,"previous_state":previous_state,"previous_duration_ms":previous_duration_ms,
		"previous_max_gap_ms":previous_gap_us / 1000.0,"max_gap_ms":longest_gap_us / 1000.0}

func dispatch(args: Dictionary, key: String):
	var action = args.get("state","Explain")
	var seconds = args.get("seconds",8)
	var message = args.get("text","")
	if key in ["say","remind"]:
		if not message is String or message.strip_edges().is_empty() or message.length()>120:
			return {"error":"Use 1 to 120 characters"}
		if not (seconds is float or seconds is int) or seconds<1 or seconds>(60 if key=="say" else 86400):
			return {"error":"Invalid duration"}
	match key:
		"settings": return options()
		"settings_panel":
			if headless: return {"error":"Desktop window required"}
			open_settings()
			return options()
		"pet_journal": return {"events":pet.journal.duplicate(true)}
		"pet_plan","pet_tend":
			var routine=args.get("routine","essentials")
			if not routine in Caretaker.ROUTINES: return {"error":"Unknown routine"}
			var plan=director.plan(routine)
			if key=="pet_plan": return plan
			if not options_extra.ai_care: return {"error":"MCP care is disabled in Settings"}
			if not plan.next: return {"ok":false,"text":plan.reason,"plan":plan}
			if not stowed and (current!="RestPose" or pending or bubble.visible or (care_window and care_window.pattern)):
				return {"ok":false,"text":"Busy. Wait for RestPose.","plan":plan}
			return care_action(plan.next,-1,"MCP")
		"pet_status":
			pet.advance(pet.now())
			return pet.status()
		"pet_panel":
			if stowed or current in EXITS: return {"error":"Summon first"}
			if headless: return {"error":"Panel requires the desktop app"}
			open_care()
			return pet.status()
		"pet_care":
			if not options_extra.ai_care: return {"error":"MCP care is disabled in Settings"}
			if not args.get("action","") in Pet.ACTIONS: return {"error":"Unknown care action"}
			return care_action(args.action,-1,"MCP")
		"catalog": return GROUPS
		"summon": play("Show")
		"banish": play("Hide")
		"play","sequence","say":
			var items = args.get("states",[]) if key=="sequence" else [action]
			if not items is Array or items.is_empty() or items.size()>12 or (key=="play" and not args.has("state")):
				return {"error":"Provide 1 to 12 states"}
			for i in items.size():
				if not items[i] in states or (items[i] in EXITS and (i<items.size()-1 or key=="say")):
					return {"error":"Invalid animation or exit order"}
			if (stowed or current in EXITS) and not items[0] in ENTRIES and not items[0] in EXITS:
				return {"error":"Summon first"}
			play(items[0])
			pending = items.slice(1)
			if key=="say": say(message,seconds)
		"remind":
			if not args.has("seconds"): return {"error":"Missing duration"}
			set_timer(seconds,message)
		"cancel": menu_action(21)
		"configure":
			for k in args:
				var value = args[k]
				if k in ["idle","pin","labels","half_speed","interact"]:
					if not value is bool: return {"error":"Expected boolean"}
				elif not (value is int or value is float) or abs(value)>100000:
					return {"error":"Invalid value"}
			var pos = Vector2i(args.get("x",win.position.x),args.get("y",win.position.y))
			if (args.has("x") or args.has("y")) and not on_screen(pos): return {"error":"Outside desktop"}
			if args.has("scale"):
				if args.scale<0.5 or args.scale>1: return {"error":"Scale must be 0.5 to 1"}
				resize(args.scale)
			if args.has("x") or args.has("y"): win.position = pos
			half_speed = args.get("half_speed",half_speed)
			state_label.visible = args.get("labels",state_label.visible)
			random_idle = args.get("idle",random_idle)
			set_option("pin",args.get("pin",win.always_on_top))
			if "interact" in args: set_option("interact",args.interact)
			if settings_window and settings_window.visible: settings_window.refresh()
			save_settings()
	return status()
