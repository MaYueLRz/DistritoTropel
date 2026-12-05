extends SceneTree
var f = 0
var pref = ""
var escena = ""
func _initialize():
	var a = OS.get_cmdline_user_args()
	pref = a[0]
	escena = a[1]
	root.size = Vector2i(1600, 800)
	var e = load(escena).instantiate()
	root.add_child(e)
func _process(_d):
	f += 1
	if f == 60 or f == 120:
		root.get_texture().get_image().save_png(pref + "_" + str(f) + ".png")
	if f > 125:
		quit()
	return false
