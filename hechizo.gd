extends Node

@export var tecla = "hechizo"
@export var proyectil: PackedScene

@export var animaciones: Array[String] = [
	"Hechizo1/mixamo_com",
	"Hechizo2/mixamo_com",
	"Hechizo3/mixamo_com",
]

@export var velocidad_hechizo: Array[float] = [1.6, 1.6, 1.4]
@export var cuadros_salida: Array[int] = [14, 16, 20]
@export var cuadros_total: Array[int] = [32, 34, 46]
@export var ventana_cadena = 30

@export var escala: Array[float] = [0.5, 0.5, 1.0]
@export var radio_golpe: Array[float] = [0.25, 0.25, 0.5]
@export var velocidad: Array[float] = [16.0, 16.0, 12.0]
@export var danio: Array[int] = [8, 8, 20]
@export var fuerza: Array[float] = [4.0, 4.0, 10.0]

# ---- poder (ver poder.gd): los hechizos gastan la barra de abajo de la vida ----
@export var costo: Array[float] = [10.0, 10.0, 30.0]   # un costo por hechizo de la cadena
@export var danio_cargado = 1.6          # multiplicador del hechizo 3 con la barra llena
@export var escala_cargado = 1.5

var cargado = false

@export var altura_salida = 1.2
@export var adelanto_salida = 0.9

var paso = 0
var reloj = 0
var cuadro_salida = 0
var reloj_cadena = 0
var ya_solto = false
var buffer = false

@onready var pj = get_parent()
@onready var anim = pj.get_node("Modelo/AnimationPlayer")


func _physics_process(_delta):
	if reloj > 0:
		var i = paso - 1
		if anim.is_playing() and anim.current_animation != animaciones[i]:
			cancelar()
		else:
			reloj -= 1
			if not ya_solto and reloj <= cuadro_salida:
				soltar()
			if reloj == 0:
				reloj_cadena = ventana_cadena
	elif reloj_cadena > 0:
		reloj_cadena -= 1
		if reloj_cadena == 0:
			paso = 0
			buffer = false

	if Input.is_action_just_pressed(tecla):
		if reloj > 0:
			buffer = true
		else:
			intentar()
	elif reloj == 0 and buffer:
		buffer = false
		intentar()


func intentar():
	if pj.bloqueando or pj.derribado or pj.levantandose:
		return
	if pj.reloj_reaccion > 0:
		return
	var g = pj.get_node_or_null("Golpe")
	if g != null and g.esta_golpeando:
		return
	# ¿Alcanza la barra de poder para el siguiente hechizo de la cadena?
	var poder = pj.get("poder")
	if poder != null:
		var siguiente = paso + 1
		if siguiente > animaciones.size():
			siguiente = 1
		if not poder.puede(costo[siguiente - 1]):
			poder.avisar_fallo()
			return
	lanzar()


func lanzar():
	paso += 1
	if paso > animaciones.size():
		paso = 1
	var i = paso - 1
	cargado = false
	var poder = pj.get("poder")
	if poder != null:
		# El último hechizo con la barra llena sale CARGADO: gasta todo, más fuerte y rompe guardia
		if i == animaciones.size() - 1 and poder.esta_lleno():
			cargado = true
			poder.gastar_todo()
		else:
			poder.gastar(costo[i])
	var vel = maxf(velocidad_hechizo[i], 0.1)
	reloj = maxi(int(cuadros_total[i] / vel), 2)
	cuadro_salida = maxi(reloj - int(cuadros_salida[i] / vel), 0)
	reloj_cadena = 0
	ya_solto = false
	pj.reloj_reaccion = reloj + 1
	if anim.has_animation(animaciones[i]):
		anim.speed_scale = vel
		anim.play(animaciones[i])
		anim.seek(0.0, true)


func soltar():
	ya_solto = true
	if proyectil == null:
		return
	var i = paso - 1
	var p = proyectil.instantiate()
	p.duenio = pj
	p.velocidad = velocidad[i]
	p.escala_fuego = escala[i] * (escala_cargado if cargado else 1.0)
	p.radio = radio_golpe[i] * (1.3 if cargado else 1.0)
	p.datos = {
		"danio": int(danio[i] * (danio_cargado if cargado else 1.0)),
		"imparable": cargado,
		"empuje": fuerza[i],
		"aturdimiento": 20 if paso < 3 else 40,
		"reaccion": "GolpeCuerpo/mixamo_com" if paso < 3 else "Volar/mixamo_com",
		"alzado": 0.0 if paso < 3 else 7.0,
		"distancia": true,
	}
	pj.get_tree().current_scene.add_child(p)
	p.global_transform = pj.global_transform
	p.global_position = pj.global_position \
		+ Vector3.UP * altura_salida \
		- pj.global_transform.basis.z * adelanto_salida


func cancelar():
	cargado = false
	reloj = 0
	reloj_cadena = 0
	paso = 0
	ya_solto = false
	buffer = false
