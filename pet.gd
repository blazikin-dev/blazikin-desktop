extends RefCounted

const METERS = ["Food","Joy","Energy","Hygiene","Health","Bond"]
const ACTIONS = ["adopt","feed","snack","play","walk","game","bath","brush","clean","nap","wake","medicine","praise","cuddle","gift","pause","resume"]
const DAILY = ["Meal","Fun","Care"]
const RANKS = ["New friend","Little scout","Companion","Best friend"]
const POINTS = [0,30,90,180]
const PATH = "user://blazikin-care.cfg"
var file_path := PATH
var active := false
var paused := false
var sleeping := false
var mess := false
var food_count := 0
var xp := 0
var days := 0
var birthday := 0
var last := 0
var last_day := ""
var done := []
var scores := [55.0,65.0,78.0,85.0,100.0,5.0]
var cooldowns := {}
var best := 0
var coins := 0
var streak := 0
var last_reward_day := -1
var journal := []
var collection := []
var title := ""
const SHOP={"Stargazer":8,"Explorer":12,"Firecracker":18,"Winter spirit":24}
const SHOP_CLIPS={"Stargazer":"IdleAtom","Explorer":"WalkSideways","Firecracker":"Fireworks","Winter spirit":"ChristmasTree"}
var rng := RandomNumberGenerator.new()

func _init(path := PATH):
	file_path = path
	rng.randomize()
	var cfg := ConfigFile.new()
	if file_path != "" and cfg.load(file_path)==OK:
		for k in cfg.get_section_keys("pet"):
			if k in fields(): set(k,cfg.get_value("pet",k))
		advance(now())
		save()

func fields():
	return ["active","paused","sleeping","mess","food_count","xp","days","birthday","last","last_day","done","scores","cooldowns","best","coins","streak","last_reward_day","journal","collection","title"]

func now():
	return int(Time.get_unix_time_from_system())

func save():
	if file_path.is_empty(): return
	var cfg := ConfigFile.new()
	for k in fields(): cfg.set_value("pet",k,get(k))
	if cfg.save(file_path)!=OK: push_error("Could not save pet care")

func change(idx:int,amount:float):
	scores[idx]=clampf(scores[idx]+amount,0,100)

func advance(t:int):
	if not active or t<=last: return
	# Absence costs at most eight hours per check-in. No death or bond decay.
	var hours := minf(8.0,(t-last)/3600.0)
	last=t
	if paused: return
	var day=Time.get_date_string_from_unix_time(t+int(Time.get_time_zone_from_system().bias)*60)
	if day!=last_day:
		last_day=day
		done.clear()
		days+=1
	var rest := minf(hours,(100.0-scores[2])/40.0) if sleeping else 0.0
	if sleeping and (rest<hours or scores[2]+rest*40>=99.999): sleeping=false
	var awake := hours-rest
	change(0,-5.5*awake-2*rest)
	change(1,-3.5*awake)
	change(2,40*rest-4*awake)
	change(3,-(8 if mess else 3)*hours)
	if scores[0]<15 or scores[3]<20 or scores[2]<10:
		change(4,-6*hours)
	elif scores[0]>35 and scores[3]>40:
		change(4,hours*2)
	if scores[4]<10: scores[4]=10.0

func rank_id():
	var level=0
	for i in POINTS.size():
		if xp>=POINTS[i]: level=i
	return level

func hint():
	if not active: return "Adopt your fox to start caring for Blazikin."
	if paused: return "Care paused. Your assistant is still available."
	if sleeping: return "Napping. Wake me now or let me rest until full."
	if scores[4]<60: return "I feel sick. Medicine will help."
	if mess: return "A little mess! Please clean my space."
	if scores[0]<35: return "I could use a meal."
	if scores[2]<30: return "I'm tired. Time for a nap?"
	if scores[3]<45: return "Some bubbles would be nice. Bath time?"
	if scores[1]<45: return "Let's play a game together!"
	if done.size()==3: return "All three daily goals complete. Thank you!"
	return "Feeling good! Let's finish today's goals."

func status():
	var values={}
	for i in METERS.size(): values[METERS[i]]=roundi(scores[i])
	var id=rank_id()
	return {"adopted":active,"coins":coins,"streak":streak,"collection":collection.duplicate(),"title":title,"shop":SHOP,"cooldowns_until":cooldowns.duplicate(),"paused":paused,"sleeping":sleeping,"mess":mess,"needs":values,"hint":hint(),"rank":RANKS[id] if active else "Awaiting adoption","xp":xp,"next_xp":POINTS[id+1] if id<3 else 0,"days":days,"goals":done.duplicate(),"best":best,"actions":ACTIONS}

func response(clip,text,ok=false):
	return {"clips":[clip] if clip else [],"text":text,"ok":ok}

func remember(key,t,source,note):
	journal.push_front({"action":key,"time":t,"by":source,"note":note})
	if journal.size()>32: journal.pop_back()
	save()

func equip(item:String,t:int,source:String):
	if not active or paused or sleeping or not SHOP.has(item): return response("","Unavailable right now.")
	if not item in collection:
		if coins<SHOP[item]: return response("","Earn more stars by completing daily goals.")
		coins-=SHOP[item]
		collection.append(item)
	title=item
	remember("title",t,source,item)
	return response(SHOP_CLIPS[item],item+" equipped!",true)

func act(key:String,t:int,won:int=-1,source:String="You"):
	advance(t)
	if not key in ACTIONS: return response("Confused","Unknown care action.")
	if not active:
		if key!="adopt": return response("","Adopt Blazikin first.")
		active=true
		birthday=t
		last=t-1
		advance(t)
		remember(key,t,source,"Welcome home!")
		return {"ok":true,"clips":["Adopt","KissBlush"],"text":"Welcome home! Let’s share a meal."}
	if key=="adopt": return response("Confused","Already adopted!")
	if key=="pause" or key=="resume":
		paused=key=="pause"
		last=t
		remember(key,t,source,key.capitalize())
		return response("Sitting" if paused else ("Sleeping" if sleeping else "HappyPraise"),"Care paused." if paused else "Welcome back!",true)
	if paused: return response("","Resume care first.")
	if sleeping and key!="wake": return response("Sleeping","I'm asleep. Wake me first.")
	if int(cooldowns.get(key,0))>t and key!="wake":
		return response("TimeOut" if key=="game" else "Annoyed","Try again in %d seconds." % (cooldowns[key]-t))
	if key in ["play","walk","game"] and (scores[2]<14 or scores[4]<45 or scores[0]<10):
		return response("Dizzy","I need food, rest or medicine before playing.")
	var clips=[]
	var goal=""
	var text=""
	var points=3
	var old_rank=rank_id()
	match key:
		"feed","snack":
			if scores[0]>=94: return response("RefuseNo","I'm full, thanks!")
			change(0,34 if key=="feed" else 13)
			change(1,3 if key=="feed" else 8)
			change(3,-5 if key=="feed" else -9)
			food_count+=1
			clips=["EatChew"]
			goal="Meal"
			text="Yum! Thank you."
			if food_count%3==0 and not mess:
				mess=true
				change(3,-20)
				clips.append("Pooping")
				text="Time to clean up after the meal."
		"play","walk","game":
			if key=="game" and won<0: return response("","Open Care to play the memory game.")
			change(2,-10)
			change(0,-6)
			change(3,-5)
			change(1,25 if won!=0 else 8)
			goal="Fun"
			if key=="game":
				clips=["MiniGame","Smug" if won else "Shocked"]
				best=maxi(best,won)
				points=2+won*2
				text="You remembered all %d steps!"%won if won else "Nice try! Watch the order next time."
			elif key=="walk":
				clips=[["IdleWalk","WalkSideways"].pick_random()]
				text="Fresh air feels good!"
			else:
				clips=[["ToyPlay","RollAround","Laughing"].pick_random()]
				text="That was fun!"
		"clean","bath","brush":
			if key=="clean":
				if not mess and scores[3]>=95: return response("Smug","Everything is clean already.")
				mess=false
				change(3,28)
				clips=["Cleaning"]
			elif key=="bath":
				change(3,45)
				clips=[["BathTime","Bathing"].pick_random()]
			else:
				change(3,15)
				change(4,4)
				clips=["BrushTeeth"]
			goal="Care"
			text="Much better!"
		"medicine":
			if scores[4]>=80: return response("RefuseNo","I'm healthy. No medicine needed.")
			change(4,45)
			goal="Care"
			clips=["Medicine"]
			text="Feeling better. Thank you!"
		"nap":
			if scores[2]>=99: return response("RefuseNo","I'm wide awake!")
			sleeping=true
			clips=["Sleeping"]
			text="I'll wake up when my energy is full."
			points=0
		"wake":
			if not sleeping: return response("CloseUp","I'm already awake.")
			sleeping=false
			clips=["ExcitedSparkles"]
			text="Good morning!"
			points=0
		"praise","cuddle","gift":
			change(1,10)
			change(5,4)
			clips=[{"praise":"HappyPraise","cuddle":["KissBlush","Blushing"].pick_random(),"gift":"GiftGive"}[key]]
			text="I love spending time with you!"
	if points:
		cooldowns[key]=t+(120 if key in ["praise","gift","cuddle"] else 12)
		change(5,2)
	if goal and not goal in done:
		done.append(goal)
		coins+=2
		points+=4
		if done.size()==3:
			clips.append("Fireworks")
			var day_index=int(Time.get_unix_time_from_datetime_string(last_day+"T00:00:00")/86400)
			streak=streak+1 if day_index==last_reward_day+1 else 1
			last_reward_day=day_index
			coins+=2+mini(5,streak)
			points+=10
			text="Daily goals complete! 10 bonus XP."
	if key=="game" and won>0: coins+=2
	xp+=points
	if rank_id()>old_rank:
		clips.append("Evolution")
		text="New rank! "+RANKS[rank_id()]
	remember(key,t,source,text)
	return {"clips":clips,"text":text,"ok":true}

func idle():
	if sleeping: return "Sleeping"
	if scores[4]<60: return "Sick"
	if mess: return "Pleading"
	if scores[0]<20: return "SadCrying"
	if scores[2]<15: return "Tripping"
	if scores[1]<15: return ["AngryTantrum","Shouting","FacingAway"].pick_random()
	if scores[1]<30: return "Pleading"
	if Time.get_date_dict_from_system().month==12 and rng.randf()<0.12: return "ChristmasTree"
	return ["Sitting","IdleWalk","CloseUp","WalkSideways","ExcitedSparkles"].pick_random()
