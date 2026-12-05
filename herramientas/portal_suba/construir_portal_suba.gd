extends "res://herramientas/portal_suba/portal_suba_calles.gd"

# Constructor de la arena Portal de Suba (herramienta, no va dentro del juego).
# Uso (sin --headless: los árboles usan MultiMesh y sus copias solo se guardan con el render encendido):
#   godot --rendering-driver opengl3 --path . -s res://herramientas/portal_suba/construir_portal_suba.gd
# Guarda res://arenas/portal_suba.tscn
#
# La cámara de pelea arranca mirando hacia -z (norte): al frente el SuperCADE (cúpula azul) y a la
# derecha el edificio de acceso del Portal con sus cubiertas largas; alrededor, plaza de ladrillo,
# prados con árboles y las calles de asfalto.
#
# Los archivos, de abajo hacia arriba (cada uno hereda del anterior con "extends"):
#   utilidades_3d.gd           herramientas básicas (nodos, triángulos, polígonos, fusionar)
#   portal_suba_materiales.gd  materiales
#   portal_suba_arboles.gd     árboles con MultiMesh
#   portal_suba_mobiliario.gd  farolas, bancas, ventas, carpas
#   portal_suba_formas.gd      suelo, SuperCADE, Portal, barrio, cielo
#   portal_suba_calles.gd      lado sur: Calle 145, Av. Ciudad de Cali, Alpaso Plaza, Plaza Imperial, casas, carros
#   construir_portal_suba.gd   este: lee el plano, arma todo y guarda la escena


# Lee plano_v7.json (polígonos en metros de la plaza, los prados, la cúpula y la lista de árboles) y los guarda en las listas 'ladrillo', 'verdes', 'cupula' y 'arboles_plano'.
func cargar_plano():
	var f = FileAccess.open("res://herramientas/portal_suba/plano_v7.json", FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	for b in d.brick:
		ladrillo.append(pts2(b))
	for v in d.green:
		verdes.append(pts2(v))
	for c in d.dome:
		cupula.append(pts2(c))
	arboles_plano = d.trees


# Punto de entrada del script. Orden: semilla del dado -> plano -> materiales -> formas -> árboles repetidos -> fusionar -> guardar el .tscn.
# Godot llama a _initialize() solo, porque este script extiende SceneTree y se corre con -s.
func _initialize():
	rnd.seed = 145
	cargar_plano()
	raiz = Node3D.new()
	raiz.name = "PortalSuba"
	raiz.set_script(load("res://portal_suba.gd"))
	root.add_child(raiz)
	crear_materiales()
	construir_suelo()
	construir_supercade()
	construir_portal()
	construir_mobiliario()
	construir_verde()
	construir_entorno()
	construir_calles()
	construir_horizonte()
	crear_repetidas(raiz.get_node("Verde"))
	for nombre in ["Suelo", "Mobiliario", "Ventas", "Entorno", "Supercade", "Estaciones", "Calles"]:
		fusionar(raiz.get_node(nombre))
	root.remove_child(raiz)
	var paquete = PackedScene.new()
	var res = paquete.pack(raiz)
	print("pack: ", res)
	var guardado = ResourceSaver.save(paquete, "res://arenas/portal_suba.tscn")
	print("guardado: ", guardado)
	var cuenta = 0
	var pila = [raiz]
	while pila.size() > 0:
		var n = pila.pop_back()
		cuenta += 1
		for h in n.get_children():
			pila.push_back(h)
	print("nodos en la arena: ", cuenta)
	quit()
