extends SceneTree
# uso: -- prefijo ; 4 direcciones desde el centro + una vista aerea
var f = 0
var cam
var paso = 0
var pref = ""
func _initialize():
	pref = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1200, 600)
	var esc = load("res://arenas/portal_suba.tscn").instantiate()
	root.add_child(esc)
	var sol = DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-45, 30, 0)
	root.add_child(sol)
	var we = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.6, 0.72, 0.9)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.85, 0.9)
	env.ambient_light_energy = 0.8
	we.environment = env
	root.add_child(we)
	cam = Camera3D.new()
	cam.fov = 70
	root.add_child(cam)
	cam.current = true
func _process(_d):
	f += 1
	var dirs = [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]
	var nom = ["N", "E", "S", "O"]
	if f > 8 and f % 6 == 0 and paso < 5:
		if paso < 4:
			cam.global_position = Vector3(0, 2.5, 12.0) if paso == 0 else Vector3(0, 2.5, 0)
			cam.look_at(cam.global_position + dirs[paso] * 10.0 + Vector3(0, 1.0, 0))
		else:
			cam.fov = 60
			cam.global_position = Vector3(-10, 150, 60)
			cam.look_at(Vector3(40, 0, -20))
	if f > 8 and f % 6 == 3 and paso < 5:
		root.get_texture().get_image().save_png(pref + "_" + (nom[paso] if paso < 4 else "aerea") + ".png")
		paso += 1
	if paso >= 5:
		quit()
	return false
