extends SceneTree
var f = 0
var cam
var pref = ""
func _initialize():
	pref = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1827, 900)
	var esc = load("res://arenas/portal_suba.tscn").instantiate()
	root.add_child(esc)
	var sol = DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-60, 30, 0)
	root.add_child(sol)
	var we = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.6, 0.72, 0.9)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.9, 0.95)
	env.ambient_light_energy = 0.9
	we.environment = env
	root.add_child(we)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = 362.0
	cam.far = 500
	root.add_child(cam)
	cam.current = true
func _process(_d):
	f += 1
	if f == 3:
		cam.global_position = Vector3(-21, 300, -16)
		cam.look_at(Vector3(-21, 0, -16), Vector3(0, 0, -1))
	if f == 12:
		root.get_texture().get_image().save_png(pref + "_cenital.png")
		quit()
	return false
