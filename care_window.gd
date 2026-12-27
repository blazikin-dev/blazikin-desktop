extends Window
signal chosen(key:String, score:int)
var pet
var extra_page := ""
signal title_selected(item:String)
var body := Control.new()
var message := ""
var message_until := 0

var pattern := []
var step := 0
var game_tick := 0
var showing := false
var last_refresh := 0
const TIPS = ["Feed a filling meal","A little food and extra joy","Play with a toy","Go for a walk","Repeat a pattern to earn XP","Recover energy until full","Wash up","Improve hygiene and health","Remove a mess","Cheer up Blazikin","Build your bond","Offer a present"]
var labels := ["Sun","Leaf","Moon"]
const DARK = "#382634"
const LIGHT = "#fff8eb"
const CORAL = "#e3653c"
const PALETTE = ["#de7040","#e29828","#3d9187","#458bb1","#ca5776","#9060b3"]

func setup(model):
	pet=model
	title="Blazikin  •  Pet care"
	visible=false
	force_native=true
	transient=false
	always_on_top=true
	unresizable=true
	size=Vector2i(428,598)
	content_scale_size=size
	content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	close_requested.connect(dismiss)
	add_child(body)
	body.size=Vector2(428,598)
	visible=false

func present(host):
	var area=DisplayServer.screen_get_usable_rect(host.current_screen)
	var factor=minf(1.0,minf((area.size.y-56)/598.0,(area.size.x-20)/428.0))
	size=Vector2i(Vector2(428,598)*factor)
	var x=host.position.x-size.x+20
	if x<area.position.x: x=host.position.x+host.size.x-20
	position=Vector2i(clampi(x,area.position.x,area.end.x-size.x),clampi(host.position.y,area.position.y+36,area.end.y-size.y-6))
	pet.advance(pet.now())
	refresh()
	show()
	grab_focus()

func dismiss():
	extra_page=""
	pattern.clear()
	message=""
	message_until=0
	hide()

func _input(event):
	if event.is_action_pressed("ui_cancel"):
		if extra_page: page("")
		elif pattern: cancel_game()
		else: dismiss()

func style(color,radius=12):
	var b=StyleBoxFlat.new()
	b.bg_color=Color(color)
	b.set_corner_radius_all(radius)
	return b

func box(x,y,w,h,color,r=12):
	var node=Panel.new()
	node.add_theme_stylebox_override("panel",style(color,r))
	place(node,x,y,w,h)
	return node

func place(node,x,y,w,h):
	body.add_child(node)
	node.position=Vector2(x,y)
	node.size=Vector2(w,h)

func label(txt,x,y,w,h,sz,color=DARK,align=HORIZONTAL_ALIGNMENT_LEFT):
	var node=Label.new()
	node.add_theme_font_size_override("font_size",sz)
	node.add_theme_color_override("font_color",Color(color))
	node.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	node.horizontal_alignment=align
	place(node,x,y,w,h)
	node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART if h>=50 else TextServer.AUTOWRAP_OFF
	node.text=txt
	node.size=Vector2(w,h)
	return node

func button(txt,x,y,w,h,cb,accent=false):
	var node=Button.new()
	node.text=txt
	node.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	node.add_theme_font_size_override("font_size",15)
	for state in ["normal","pressed","hover","hover_pressed","disabled"]:
		var color=("#ad4126" if accent else "#ffe1bd") if state!="normal" else ("#be4726" if accent else "#f4e6d6")
		node.add_theme_stylebox_override(state,style(color,11))
		node.add_theme_color_override("font_"+("" if state=="normal" else state+"_")+"color",Color(LIGHT if accent else DARK))
	node.pressed.connect(cb)
	place(node,x,y,w,h)
	return node

func notify_action(text):
	message=text
	message_until=Time.get_ticks_msec()+4200
	if visible: refresh()

func _process(_dt):
	if not visible: return
	var t=Time.get_ticks_msec()
	if pattern and showing and t>=game_tick:
		step+=1
		if step>=pattern.size():
			showing=false
			step=0
		game_tick=t+900
		refresh()
	elif not pattern and (t-last_refresh>15000 or (message_until and t>=message_until)):
		if t>=message_until:
			message_until=0
			message=""
		refresh()

func trigger(key):
	if key=="game":
		if pet.cooldowns.get("game",0)>pet.now() or pet.scores[2]<14 or pet.scores[4]<45 or pet.scores[0]<10:
			chosen.emit("game",-1)
			return
		pattern.clear()
		for i in mini(6,3+pet.rank_id()):
			pattern.append(randi_range(0,2))
		step=0
		showing=true
		game_tick=Time.get_ticks_msec()+900
		refresh()
	else: chosen.emit(key,-1)

func cancel_game():
	pattern.clear()
	refresh()

func guess(idx):
	if showing or not pattern: return
	if pattern[step]!=idx:
		pattern.clear()
		chosen.emit("game",0)
		return
	step+=1
	if step==pattern.size():
		pattern.clear()
		chosen.emit("game",step)
	else: refresh()

func refresh():
	last_refresh=Time.get_ticks_msec()
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	var info=pet.status()
	if pet.paused or pet.sleeping: pattern.clear()
	box(0,0,428,598,LIGHT,0)
	box(0,0,428,106,DARK,0)
	box(20,16,74,74,"#ffcf95",37)
	var icon=TextureRect.new()
	icon.texture=preload("res://icon.png")
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	place(icon,22,18,70,70)
	label("Blazikin",110,12,176,36,26,LIGHT)
	label((info.title if info.title else info.rank)+"   /   Day "+str(info.days) if pet.active else "Your desktop companion",111,49,270,22,15,"#ffcc98")
	if pet.active:
		var ratio=float(info.xp)/info.next_xp if info.next_xp else 1.0
		box(111,80,186,6,"#69485b",3)
		box(111,80,maxf(1,186*ratio),6,"#ffae65",3)
		label(str(info.xp)+("/"+str(info.next_xp) if info.next_xp else "")+" XP",303,69,106,26,13,LIGHT,HORIZONTAL_ALIGNMENT_RIGHT)
		button("Resume" if pet.paused else "Pause",319,16,90,32,trigger.bind("resume" if pet.paused else "pause"))
	if not pet.active or pet.paused:
		label("Ready to adopt?" if not pet.active else "Taking a break",24,147,380,46,28,DARK,1)
		label("Feed your fox, play together and watch your friendship grow." if not pet.active else "Blazikin’s needs are frozen. Desktop help and reminders keep working.",42,202,344,82,18,DARK,1)
		box(26,308,376,108,"#fae7ce")
		label("Care is saved on this PC. Pause whenever you like. Blazikin is always here when you return.",47,318,334,88,16,DARK,1)
		button("Adopt Blazikin" if not pet.active else "Resume care",26,452,376,52,trigger.bind("adopt" if not pet.active else "resume"),true)
		button("Back to desktop",26,520,376,43,dismiss)
		return
	if extra_page and not pet.sleeping:
		extras()
		return
	for i in 6:
		var x=20+(i%2)*202
		var y=116+int(i/2)*44
		var key=pet.METERS[i]
		var value=info.needs[key]
		label(key,x,y,108,24,15)
		label(str(value),x+118,y,66,24,15,DARK,2)
		box(x,y+27,184,8,"#eddecd",4)
		if value: box(x,y+27,maxf(4,1.84*value),8,PALETTE[i],4)
	box(19,254,390,54,"#fae7ce")
	label(("Watch the order, then tap the matching buttons." if pattern else (message if message else info.hint)),30,255,368,52,15,DARK,1)
	if pattern:
		label("Memory trail",20,318,388,32,22,DARK,1)
		label(("Remember" if showing else "Repeat")+"   "+str(step+1)+" / "+str(pattern.size()),20,360,388,24,16,DARK,1)
		label(labels[pattern[step]] if showing else "Your turn",20,395,388,40,26,CORAL,1)
		for i in 3:
			var b=button(labels[i],20+132*i,450,124,48,guess.bind(i),showing and pattern[step]==i)
			b.disabled=showing
		button("Cancel game",20,522,388,42,cancel_game)
		return
	label("TODAY",20,312,72,36,13)
	for i in 3:
		var goal=pet.DAILY[i]
		var complete=goal in pet.done
		box(97+i*105,318,100,26,"#cce9d9" if complete else "#f1e6d7",13)
		label(("✓  " if complete else "")+goal,97+i*105,318,100,26,14,DARK,1)
	if pet.sleeping:
		label("Resting   •   +40 energy per hour",20,384,388,60,18,DARK,1)
		button("Wake up",20,460,388,50,trigger.bind("wake"),true)
	else:
		var keys=["feed","snack","play","walk","game","nap","bath","brush","clean","praise","cuddle","gift"]
		var names=["Meal","Snack","Toys","Walk","Memory","Nap","Bath","Brush teeth","Clean up","Praise","Cuddle","Gift"]
		for i in keys.size():
			var urgent=(keys[i]=="clean" and pet.mess) or (keys[i]=="nap" and pet.scores[2]<30) or (keys[i]=="feed" and pet.scores[0]<35)
			button(names[i],20+132*(i%3),356+45*int(i/3),124,39,trigger.bind(keys[i]),urgent).tooltip_text=TIPS[i]
		button("Medicine",20,536,124,39,trigger.bind("medicine"),pet.scores[4]<60)
		button("Journal",152,536,124,39,page.bind("journal"))
		button("Stars  "+str(pet.coins),284,536,124,39,page.bind("shop"),true)

func page(value):
	extra_page=value
	message=""
	refresh.call_deferred()

func extras():
	label("Care journal" if extra_page=="journal" else "Title shop",20,118,250,36,22)
	label(str(pet.coins)+" stars",277,118,130,36,17,CORAL,2)
	label("Goal streak  "+str(pet.streak)+(" day" if pet.streak==1 else " days")+"     /     Memory best  "+str(pet.best)+" of 6",20,154,385,25,15)
	if extra_page=="journal":
		for i in mini(7,pet.journal.size()):
			var entry=pet.journal[i]
			var stamp=Time.get_datetime_string_from_unix_time(entry.time+int(Time.get_time_zone_from_system().bias)*60,true)
			box(20,191+i*47,388,42,"#f4e6d6")
			label(entry.action.capitalize()+"   /   "+entry.by,30,193+i*47,226,38,14)
			label(stamp.substr(5,11),255,193+i*47,143,38,14,DARK,2)
	else:
		box(20,193,388,76,"#fae7ce")
		label(message if message else "Earn stars with daily goals and memory wins. Unlock a title to wear it on your profile.",32,197,364,68,15,DARK,1)
		var i=0
		for item in pet.SHOP:
			var owned=item in pet.collection
			var txt="Equipped" if pet.title==item else ("Equip" if owned else str(pet.SHOP[item])+" stars")
			label(item,22,286+57*i,211,42,17)
			button(txt,250,286+57*i,158,42,title_selected.emit.bind(item),not owned).disabled=pet.title==item
			i+=1
	button("Back to care",20,536,388,40,page.bind(""),true)
