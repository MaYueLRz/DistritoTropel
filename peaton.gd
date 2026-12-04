extends Node3D

# Una persona de la arena: carga su modelo con textura, le cambia la ropa y la anima.
# Si está dentro de un flujo (trafico.gd), el flujo la mueve; aquí solo se mira cuánto avanzó:
# si avanza camina al ritmo de sus pasos, y si se queda quieta (semáforo, fila) pasa a esperar.

@export var modelo: PackedScene
@export var animaciones: AnimationLibrary
@export var ropa: Texture2D              # textura completa nueva (para modelos de una sola pieza)
@export var texturas = {}                # nombre de la malla -> textura (chaqueta, pantalón, sombrero...)
@export var colores = {}                 # nombre de la malla -> tinte de esa pieza
@export var ocultar = []                # mallas que no se ven (ojos y dientes de lejos no se notan)
@export var paso = 1.35                  # metros por segundo que avanza la animación de caminar
@export var quieta = false               # true = nunca camina (gente parada esperando)
@export var mate = true                  # quita el brillo de plástico del modelo (la ropa se veía metálica)
@export var estatura = 1.0               # 0.95 = un poco más bajita, 1.06 = más alto
@export var piel = Color.WHITE           # tinte de la piel (cara, cuello y manos) para que no sean todos iguales

# Biblioteca de animaciones ya filtrada por tipo de modelo (se arma una vez y la comparten todos)
static var bibliotecas = {}

var reproductor
var ultima = Vector3.ZERO
var caminando = false


func _ready():
	var cuerpo = modelo.instantiate()
	add_child(cuerpo)
	cuerpo.scale *= estatura
	# Michelle sin ropa elegida: sale con la primera ropa bogotana, no con el pantalón amarillo original
	if ropa == null and modelo.resource_path.get_file() == "Michelle.glb":
		ropa = load("res://arenas/portal_suba/gente/michelle_bogota_0.png")
	for mi in cuerpo.find_children("*", "MeshInstance3D", true, false):
		var nombre = String(mi.name)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if nombre in ocultar:
			mi.visible = false
			continue
		var es_piel = nombre in ["Wolf3D_Head", "Wolf3D_Body"]
		if ropa != null or texturas.has(nombre) or colores.has(nombre) or (es_piel and piel != Color.WHITE):
			var mt = mi.mesh.surface_get_material(0).duplicate()
			if ropa != null:
				mt.albedo_texture = ropa
			if texturas.has(nombre):
				mt.albedo_texture = texturas[nombre]
			if colores.has(nombre):
				mt.albedo_color = colores[nombre]
			if es_piel:
				mt.albedo_color = mt.albedo_color * piel
			elif mate:
				mt.metallic = 0.0
				mt.metallic_texture = null
				mt.roughness = 0.9
				mt.roughness_texture = null
				mt.emission_enabled = false          # Michelle traía un brillo rojo en los lentes
			mi.set_surface_override_material(0, mt)
	reproductor = AnimationPlayer.new()
	cuerpo.add_child(reproductor)
	reproductor.root_node = NodePath("..")
	reproductor.add_animation_library("gente", animaciones_de(cuerpo))
	poner("Idle")
	# Cada persona arranca en un punto distinto del ciclo para que no se muevan todas igual
	reproductor.seek(randf() * reproductor.current_animation_length, true)
	ultima = global_position


func _physics_process(delta):
	if quieta:
		return
	var rapidez = (global_position - ultima).length() / maxf(delta, 0.0001)
	ultima = global_position
	# Al volver al otro extremo de la calle el salto es enorme: no cuenta
	if rapidez > 8.0:
		return
	if rapidez > 0.25:
		if not caminando:
			poner("Walk")
		reproductor.speed_scale = clampf(rapidez / paso, 0.6, 1.5)
	elif caminando:
		poner("Idle")
		reproductor.speed_scale = 1.0


func poner(nombre):
	caminando = nombre == "Walk"
	reproductor.play("gente/" + nombre, 0.25)


# Las animaciones (Soldier.glb) traen pistas de dedos que estos modelos no tienen y Godot avisaba
# cientos de veces. Aquí se quitan una sola vez por tipo de modelo; el movimiento no cambia.
func animaciones_de(cuerpo):
	var clave = modelo.resource_path
	if bibliotecas.has(clave):
		return bibliotecas[clave]
	var lib = AnimationLibrary.new()
	for nombre in animaciones.get_animation_list():
		var a = animaciones.get_animation(nombre).duplicate()
		for i in range(a.get_track_count() - 1, -1, -1):
			var ruta = a.track_get_path(i)
			var nodo = cuerpo.get_node_or_null(NodePath(ruta.get_concatenated_names()))
			var existe = nodo != null
			if existe and nodo is Skeleton3D and ruta.get_subname_count() > 0:
				existe = nodo.find_bone(ruta.get_concatenated_subnames()) != -1
			if not existe:
				a.remove_track(i)
		lib.add_animation(nombre, a)
	bibliotecas[clave] = lib
	return lib
