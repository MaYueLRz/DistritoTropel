extends Node3D

# Arena del Chorro de Quevedo (localidad La Candelaria).
# Se instancia dentro de main.tscn. Al entrar a la escena hace tres cosas:
# quita lo de la arena vieja, le pone el cielo nublado de Bogotá y su luz a la escena,
# y le dice a la cámara hasta dónde puede alejarse.

# Nodos de la arena vieja (Plaza Imperial) que esta arena reemplaza.
@export var quitar = ["Suelo", "MuroArena", "AvenidaSuba", "Plaza Imperial"]

# --- Cielo nublado (imagen 360° con nubes) ---
@export var textura_cielo = preload("res://arenas/portal_suba/cielo_nublado.png")
@export var energia_cielo = 1.1
@export var color_niebla = Color(0.74, 0.79, 0.84)
@export var densidad_niebla = 0.0046
@export var niebla_en_cielo = 0.0     # el cielo ya trae su bruma

# --- Sol: suave, como cuando está nublado ---
@export var color_sol = Color(1.0, 0.94, 0.83)
@export var energia_sol = 1.15
@export var energia_ambiente = 0.85
@export var giro_sol = 48.0
@export var altura_sol = -44.0        # más bajo = sombras más largas
@export var opacidad_sombras = 0.78   # menos de 1 = sombras más claras, de día nublado
@export var desenfoque_sombras = 2.0
@export var distancia_sombras = 80.0

# --- Color de la imagen: gris bogotano, sin quedar apagado ---
@export var contraste = 1.08
@export var saturacion = 0.98
@export var brillo = 1.0

# --- Cámara ---
@export var radio_camara = 10.8       # las fachadas quedan a 15 m del centro: la cámara nunca se mete en ellas
@export var altura_camara = 2.3       # un poco más baja que la normal para que se vea la ermita y las casas (0 = no tocar)
@export var altura_mirada = 2.2       # mira un poco más arriba: los peleadores abajo y la ermita de fondo


func _ready():
	var escena = get_parent()
	limpiar(escena)
	preparar_cielo(escena)
	preparar_sol(escena)
	preparar_camara(escena)
	print("arena Chorro de Quevedo lista")


func limpiar(escena):
	for nombre in quitar:
		var viejo = escena.get_node_or_null(nombre)
		if viejo != null and viejo != self:
			viejo.queue_free()


func preparar_cielo(escena):
	var mundo = escena.get_node_or_null("WorldEnvironment")
	if mundo == null or mundo.environment == null:
		print("no encontré WorldEnvironment, dejo el cielo como está")
		return
	var entorno = mundo.environment
	var material = PanoramaSkyMaterial.new()
	material.panorama = textura_cielo
	material.energy_multiplier = energia_cielo
	var cielo = Sky.new()
	cielo.sky_material = material
	entorno.background_mode = Environment.BG_SKY
	entorno.sky = cielo
	entorno.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	entorno.ambient_light_energy = energia_ambiente
	entorno.fog_enabled = true
	entorno.fog_light_color = color_niebla
	entorno.fog_density = densidad_niebla
	entorno.fog_sky_affect = niebla_en_cielo
	entorno.tonemap_mode = Environment.TONE_MAPPER_AGX
	entorno.adjustment_enabled = true
	entorno.adjustment_contrast = contraste
	entorno.adjustment_saturation = saturacion
	entorno.adjustment_brightness = brillo


func preparar_sol(escena):
	var sol = escena.get_node_or_null("Sol")
	if sol == null:
		return
	sol.light_color = color_sol
	sol.light_energy = energia_sol
	sol.rotation_degrees = Vector3(altura_sol, giro_sol, 0.0)
	sol.shadow_enabled = true
	sol.shadow_opacity = opacidad_sombras
	sol.shadow_blur = desenfoque_sombras
	sol.directional_shadow_max_distance = distancia_sombras


func preparar_camara(escena):
	var camara = escena.get_node_or_null("CamaraCombate")
	if camara == null:
		return
	camara.centro_arena = global_position
	camara.radio_arena = radio_camara
	if altura_camara > 0.0:
		camara.altura = altura_camara
		camara.altura_mirada = altura_mirada
