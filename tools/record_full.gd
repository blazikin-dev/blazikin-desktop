extends SceneTree
class DemoActor extends "res://main.gd":
	# Replay entrance immediately after the transparent exit without closing the recorder.
	func stow():
		if current in EXITS and pending:
			play("Show",false)
		else: super.stow()

var original
var actor
var folder=ProjectSettings.globalize_path("res://.work/full83")
var log_file:FileAccess
var epoch:int
var idx:=0
var key:=""
var last_start:=0
var block:=0
var worker := Thread.new()
var guard := Mutex.new()
var ready := Semaphore.new()
var jobs := []
var failed := false
var short_test := "--timing-probe" in OS.get_cmdline_user_args()
func write_images():
	while true:
		ready.wait()
		guard.lock()
		var task=jobs.pop_front()
		guard.unlock()
		if task==null: break
		var bytes=task[1].save_png_to_buffer()
		var saved=false
		for attempt in 3:
			var f=FileAccess.open(task[0],FileAccess.WRITE)
			if f:
				f.store_buffer(bytes)
				f.close()
				if FileAccess.get_file_as_bytes(task[0]).size()==bytes.size():
					saved=true
					break
		if not saved: failed=true

func enqueue(task):
	guard.lock()
	# Limit raw images to about 115 MB if the disk is saturated.
	if jobs.size()<96 or task==null:
		jobs.append(task)
		ready.post()
	else: failed=true
	guard.unlock()

func _finalize():
	if worker.is_started():
		enqueue(null)
		worker.wait_to_finish()

func _initialize():
	if short_test: folder=OS.get_environment("TEMP").path_join("BlazikinProbe"+str(OS.get_process_id()))
	begin.call_deferred()

func begin():
	if not "--care-test" in OS.get_cmdline_user_args() or DirAccess.dir_exists_absolute(folder):
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	worker.start(write_images)
	print(folder)
	actor=DemoActor.new()
	root.add_child(actor)
	original=[root.size,root.position,actor.random_idle,root.always_on_top]
	actor.random_idle=false
	actor.half_speed=false
	root.position=DisplayServer.screen_get_usable_rect(root.current_screen).get_center()-root.size/2
	actor.resize(1.0)
	root.always_on_top=true
	await create_timer(1.4).timeout
	log_file=FileAccess.open(folder.path_join("live.csv"),FileAccess.WRITE)
	log_file.store_line("us,state,frame,index,started,prev_ms,prev_gap_ms,gap_ms,block")
	var order=[]
	var actions=["Show","Greeting","Wave","Alert","GetAttention","Explain","Hearing_1"]
	for group in ["Work","Special","Idle","Point","Look"]:
		actions.append_array(actor.GROUPS[group])
	actions.append_array(["GoodBye","Hide"])
	for group in ["Care","Activities","Feelings"]:
		actions.append_array(actor.GROUPS[group])
	for state in actions:
		order.append(state)
		order.append("RestPose")
	assert(order.size()==164)
	actor.state_label.show()
	actor.play(order.pop_front(),false)
	actor.pending=order
	epoch=actor.started_us
	RenderingServer.frame_post_draw.connect(capture)

func capture():
	var t=Time.get_ticks_usec()
	if last_start!=actor.started_us:
		block+=1
		last_start=actor.started_us
		print(block," ",actor.current," previous ms ",actor.previous_duration_ms," gap ",actor.previous_gap_us/1000.0," decode ",actor.last_decode/1000.0)
	if block>166:
		log_file.store_line("%d,End,0,0,%d,%d,%f,0,167"%[t-epoch,last_start-epoch,actor.previous_duration_ms,actor.previous_gap_us/1000.0])
		log_file.close()
		root.size=original[0]
		root.position=original[1]
		actor.random_idle=original[2]
		root.always_on_top=original[3]
		RenderingServer.frame_post_draw.disconnect(capture)
		enqueue(null)
		worker.wait_to_finish()
		if failed:
			push_error("Recording incomplete")
			quit(1)
			return
		FileAccess.open(folder.path_join("done"),FileAccess.WRITE).store_line("Complete")
		quit()
		return
	var next_key=str(block)+"-"+str(actor.frame)
	if key==next_key: return
	key=next_key
	idx+=1
	var path=folder.path_join(str(idx)+".png")
	var img=root.get_texture().get_image()
	enqueue([path,img])
	log_file.store_line("%d,%s,%d,%d,%d,%d,%f,%f,%d"%[t-epoch,actor.current,actor.frame,idx,last_start-epoch,actor.previous_duration_ms,actor.previous_gap_us/1000.0,actor.longest_gap_us/1000.0,block])
	if idx%24==0: log_file.flush()
