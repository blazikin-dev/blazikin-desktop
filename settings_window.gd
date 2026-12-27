extends "res://care_window.gd"

var host_app
const ITEMS = {
	"pin":"Always above other apps",
	"interact":"Mouse interaction",
	"idle":"Random idle animations",
	"labels":"Animation names",
	"half_speed":"Half speed",
	"launch_hidden":"Start in tray",
	"reminder_wake":"Reminders can summon",
	"auto_care":"Automatic essentials",
	"ai_care":"Allow MCP pet changes"
}
func init_settings(app):
	host_app=app
	setup(app.pet)
	title="Blazikin  •  Settings"

func toggle_option(key):
	host_app.set_option(key,not host_app.options()[key])
	refresh.call_deferred()

func pick_size(scale_value):
	host_app.resize(scale_value)
	host_app.save_settings()
	refresh.call_deferred()

func refresh():
	last_refresh=Time.get_ticks_msec()
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	box(0,0,428,598,LIGHT,0)
	box(0,0,428,74,DARK,0)
	label("Settings",20,4,280,40,24,LIGHT)
	label("Changes save automatically",21,40,350,22,14,"#ffcc98")
	var opts=host_app.options()
	var y=82
	for key in ITEMS:
		label(ITEMS[key],22,y,293,35,15)
		var enabled=opts[key]
		button("On" if enabled else "Off",320,y+2,86,31,toggle_option.bind(key),enabled)
		y+=37
	label("Size",22,424,80,36,15)
	for i in 3:
		var value=[0.5,0.7,1.0][i]
		button(str(roundi(value*100))+"%",110+101*i,424,94,36,pick_size.bind(value),abs(opts.scale-value)<0.01)
	box(20,473,387,57,"#fae7ce")
	var tip="Automatic care checks needs once a minute, even in the tray. No cloud service required."
	if not opts.interact: tip="Clicks pass through the fox. Right-click the tray icon to restore mouse interaction."
	label(tip,32,475,365,52,14,DARK,1)
	button("Recenter fox",20,542,180,39,host_app.menu_action.bind(25))
	button("Done",210,542,197,39,dismiss,true)
