extends Area3D

@export var velocidad = 16.0
@export var vida = 1.0
@export var radio = 0.35
@export var escala_fuego = 1.0
@export var impacto: PackedScene

var datos = {}
var duenio: Node3D = null
var ya_golpeo = false

@onready var forma: CollisionShape3D = $CollisionShape3D
@onready var fuego: Node3D = $Fuego


func _ready():
	add_to_group("proyectil")
	if forma.shape != null:
		forma.shape = forma.shape.duplicate()
		if forma.shape is SphereShape3D:
			forma.shape.radius = radio
	if fuego != null:
		fuego.scale = Vector3.ONE * escala_fuego


func _physics_process(delta):
	vida -= delta
	if vida <= 0.0:
		apagar()
		return
	global_position += -global_transform.basis.z * velocidad * delta
	if ya_golpeo:
		return
	for otra in get_overlapping_areas():
		if otra.is_in_group("proyectil"):
			if otra.duenio == duenio:
				continue
			chocar(otra)
			return
		if not otra.is_in_group("hurtbox"):
			continue
		var victima = otra.get_parent()
		if victima == duenio:
			continue
		if not victima.has_method("recibir_golpe"):
			continue
		ya_golpeo = true
		var info = datos.duplicate()
		info["desde"] = duenio.global_position if duenio != null else global_position
		info["punto"] = global_position
		estallar(victima, info)
		return


func estallar(victima, info):
	if impacto != null:
		var fx = impacto.instantiate()
		get_tree().current_scene.add_child(fx)
		fx.global_position = global_position
		fx.finished.connect(fx.queue_free)
		fx.play()
	victima.recibir_golpe(info)
	apagar()

func chocar(otra):
	ya_golpeo = true
	if impacto != null:
		var fx = impacto.instantiate()
		get_tree().current_scene.add_child(fx)
		fx.global_position = (global_position + otra.global_position) * 0.5
		fx.finished.connect(fx.queue_free)
		fx.play()
	if otra.has_method("apagar"):
		otra.apagar()
	apagar()

func apagar():
	ya_golpeo = true
	set_deferred("monitoring", false)
	queue_free()
