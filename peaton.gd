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

var reproductor
var ultima = Vector3.ZERO
var caminando = false


func _ready():
	var cuerpo = modelo.instantiate()
	add_child(cuerpo)
	for mi in cuerpo.find_children("*", "MeshInstance3D", true, false):
		var nombre = String(mi.name)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if nombre in ocultar:
			mi.visible = false
			continue
		if ropa != null or texturas.has(nombre) or colores.has(nombre):
			var mt = mi.mesh.surface_get_material(0).duplicate()
			if ropa != null:
				mt.albedo_texture = ropa
			if texturas.has(nombre):
				mt.albedo_texture = texturas[nombre]
			if colores.has(nombre):
				mt.albedo_color = colores[nombre]
			mi.set_surface_override_material(0, mt)
	reproductor = AnimationPlayer.new()
	cuerpo.add_child(reproductor)
	reproductor.root_node = NodePath("..")
	reproductor.add_animation_library("gente", animaciones)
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
