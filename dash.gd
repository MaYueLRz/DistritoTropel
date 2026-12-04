extends Node

@export var anim_frente = "Sprint/mixamo_com"
@export var anim_atras = "Backflip/mixamo_com"
@export var anim_atras2 = "Backflip/mixamo_com"
@export var anim_izq = "EsquivaIzq/mixamo_com"
@export var anim_der = "EsquivaDer/mixamo_com"
@export var anim_izq2 = "RodadaIzq/mixamo_com"
@export var anim_der2 = "RodadaDer/mixamo_com"

@export var factor_velocidad = 1.0
@export var cuadros_dash = 18
@export var cuadros_dash2 = 28
@export var cuadros_dash_atras = 30
@export var cuadros_recuperacion = 8
@export var cuadros_enfriamiento = 34
@export var ventana_segundo = 26
@export var deslizamiento_salida = 0.3

@export var distancia_frente_max = 8.0
@export var distancia_frente_min = 1.5
@export var distancia_lado = 3.0
@export var distancia_lado2 = 4.2
@export var distancia_atras = 5.5
@export var distancia_atras2 = 7.0
@export var brinco_lado = 3.0
@export var brinco_lado2 = 4.5
@export var brinco_atras = 5.0
@export var brinco_atras2 = 6.5

@export var costo_frente = 20.0          # la embestida con armadura gasta poder (ver poder.gd)
@export var radio_embestida = 1.2
@export var danio_embestida = 5
@export var aturdimiento_embestida = 14
@export var separacion_bloqueo = 7.0
@export var ventana_golpe_dash = 24
@export var velocidad_frente = 16.0
@export var cuadros_max_frente = 45
@export var velocidad_anim_frente = 1.3
var reloj_golpe = 0
var reloj = 0
var reloj_recuperacion = 0
var reloj_enfriamiento = 0
var reloj_segundo = 0
var direccion = Vector3.ZERO
var rapidez = 0.0
var es_frente = false
var ya_embistio = false
@export var cuadros_min_cancelar = 6
var dur_actual = 0

@onready var pj = get_parent()
@onready var anim = pj.get_node("Modelo").find_child("AnimationPlayer", true, false)
var suf = ""


func _ready():
	suf = pj.sufijo


func _physics_process(_delta):
	if Input.is_action_just_pressed("golpe" + suf):
		reloj_golpe = ventana_golpe_dash
	elif reloj_golpe > 0:
		reloj_golpe -= 1
	if reloj_enfriamiento > 0:
		reloj_enfriamiento -= 1
	if reloj_segundo > 0:
		reloj_segundo -= 1

	if reloj > 0:
		if Input.is_action_just_pressed("golpe" + suf) \
			and reloj <= dur_actual - cuadros_min_cancelar:
			terminar(false)
			return
		reloj -= 1
		if es_frente:
			if not rival_alcanzable():
				terminar(true)
				return
			apuntar_al_rival()
		pj.empuje = direccion * rapidez
		if es_frente and not ya_embistio:
			revisar_embestida()
		if reloj == 0:
			terminar(true)
		return

	if reloj_recuperacion > 0:
		reloj_recuperacion -= 1
		return

	if Input.is_action_just_pressed("dash" + suf):
		intentar()


func intentar():
	if reloj_enfriamiento > 0:
		return
	if pj.bloqueando or pj.derribado or pj.levantandose:
		return
	if pj.reloj_reaccion > 0:
		return
	if not pj.is_on_floor():
		return
	var hacia = leer_direccion()
	if hacia == "":
		return
	if hacia == "frente" and not rival_alcanzable():
		return
	lanzar(hacia)


func leer_direccion():
	if reloj_golpe > 0:
		var poder = pj.get("poder")
		if poder == null or poder.puede(costo_frente):
			return "frente"
		poder.avisar_fallo()     # sin poder no hay embestida: queda el dash normal
	var ent = Input.get_vector("move_left" + suf, "move_right" + suf,
		"move_up" + suf, "move_down" + suf)
	var mundo = Vector3(ent.x, 0.0, ent.y)
	if mundo.length() < 0.25:
		return ""
	var cam = pj.get_viewport().get_camera_3d()
	if cam != null:
		mundo = mundo.rotated(Vector3.UP, cam.global_rotation.y)
	mundo = mundo.normalized()
	var adelante = mundo.dot(-pj.global_transform.basis.z)
	var lado = mundo.dot(pj.global_transform.basis.x)
	if absf(lado) > absf(adelante):
		return "der" if lado > 0.0 else "izq"
	if adelante < 0.0:
		return "atras"
	return ""


func lanzar(hacia):
	var base = pj.global_transform.basis
	var nivel2 = hacia != "frente" and reloj_segundo > 0
	var dur = cuadros_dash2 if nivel2 else cuadros_dash
	var dist = 0.0
	var brinco = 0.0
	var pista = ""
	es_frente = false
	ya_embistio = false

	match hacia:
		"frente":
			reloj_golpe = 0
			var poder = pj.get("poder")
			if poder != null:
				poder.gastar(costo_frente)
			var g = pj.get_node_or_null("Golpe")
			if g != null:
				var hb = pj.get_node_or_null("Hitbox")
				if hb != null:
					hb.apagar()
				g.cambiar_a(0)
				g.guardado = false
			direccion = -base.z
			pista = anim_frente
			dur = cuadros_max_frente
			es_frente = true
			pj.armadura = true
		"atras":
			direccion = base.z
			dist = distancia_atras2 if nivel2 else distancia_atras
			brinco = brinco_atras2 if nivel2 else brinco_atras
			pista = anim_atras2 if nivel2 else anim_atras
			dur = cuadros_dash_atras
		"izq":
			direccion = -base.x
			dist = distancia_lado2 if nivel2 else distancia_lado
			brinco = brinco_lado2 if nivel2 else brinco_lado
			pista = anim_izq2 if nivel2 else anim_izq
		"der":
			direccion = base.x
			dist = distancia_lado2 if nivel2 else distancia_lado
			brinco = brinco_lado2 if nivel2 else brinco_lado
			pista = anim_der2 if nivel2 else anim_der

	direccion.y = 0.0
	direccion = direccion.normalized()
	reloj = dur
	dur_actual = dur
	reloj_recuperacion = 0
	if es_frente:
		rapidez = velocidad_frente
	else:
		rapidez = dist / (float(dur) / 60.0)
	pj.reloj_reaccion = dur + cuadros_recuperacion + 1
	if brinco > 0.0:
		pj.velocity.y = brinco

	if hacia != "frente":
		reloj_segundo = 0 if nivel2 else ventana_segundo + dur

	if es_frente:
		if anim.has_animation(pista):
			anim.speed_scale = velocidad_anim_frente
			anim.play(pista)
			anim.seek(0.0, true)
	else:
		poner_animacion(pista, dur)


func poner_animacion(pista, dur):
	if not anim.has_animation(pista):
		return
	var largo = anim.get_animation(pista).length
	var ventana = float(dur + cuadros_recuperacion) / 60.0
	var vel = 1.0
	if ventana > 0.01 and largo > 0.01:
		vel = largo / ventana
	anim.speed_scale = clampf(vel * factor_velocidad, 0.2, 6.0)
	anim.play(pista)
	anim.seek(0.0, true)


func apuntar_al_rival():
	var r = pj.rival
	if r == null or not is_instance_valid(r):
		return
	var h = r.global_position - pj.global_position
	h.y = 0.0
	if h.length() > 0.05:
		direccion = h.normalized()


func revisar_embestida():
	var r = pj.rival
	if r == null or not is_instance_valid(r):
		return
	if pj.global_position.distance_to(r.global_position) > radio_embestida:
		return
	ya_embistio = true

	if r.bloqueando:
		var fuera = pj.global_position - r.global_position
		fuera.y = 0.0
		terminar(true)
		if fuera.length() > 0.01:
			fuera = fuera.normalized()
			pj.empuje = fuera * separacion_bloqueo
			if r.has_method("recibir_empuje"):
				r.recibir_empuje(-fuera * separacion_bloqueo)
		return

	if r.has_method("recibir_golpe"):
		r.recibir_golpe({
			"danio": danio_embestida,
			"empuje": 1.5,
			"aturdimiento": aturdimiento_embestida,
			"reaccion": "GolpeCuerpo/mixamo_com",
			"desde": pj.global_position,
			"punto": r.global_position,
		})
	terminar(false)


func terminar(con_recuperacion):
	reloj = 0
	pj.armadura = false
	pj.empuje = direccion * rapidez * deslizamiento_salida
	reloj_enfriamiento = cuadros_enfriamiento
	if con_recuperacion:
		reloj_recuperacion = cuadros_recuperacion
		pj.reloj_reaccion = cuadros_recuperacion + 1
	else:
		reloj_recuperacion = 0
		pj.reloj_reaccion = 0

func rival_alcanzable():
	var r = pj.rival
	if r == null or not is_instance_valid(r):
		return false
	if r.derribado or r.levantandose:
		return false
	if not r.is_on_floor():
		return false
	return true
