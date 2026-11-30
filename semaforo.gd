extends Node3D

# Semáforo que cambia solo de verde a amarillo a rojo.
# Prende todas las luces que se llamen Rojo..., Amarillo... o Verde... (puede tener varias cabezas).
# El tráfico le pregunta con en_rojo() y en_amarillo() si debe parar.

enum Fase { VERDE, AMARILLO, ROJO }

@export var tiempo_verde = 7.0
@export var tiempo_amarillo = 1.5
@export var tiempo_rojo = 8.0
@export var desfase = 0.0         # segundos adelantados, para que no cambien todos a la vez
@export var brillo = 2.5

var reloj = 0.0
var fase = Fase.VERDE
var luces = {}


func _ready():
	for nombre in ["Rojo", "Amarillo", "Verde"]:
		luces[nombre] = find_children(nombre + "*", "MeshInstance3D", true, false)
	reloj = desfase
	fase = fase_en(reloj)
	encender_fase()


func _physics_process(delta):
	reloj += delta
	var nueva = fase_en(reloj)
	if nueva != fase:
		fase = nueva
		encender_fase()


func en_rojo():
	return fase == Fase.ROJO


func en_amarillo():
	return fase == Fase.AMARILLO


# Qué fase toca en un momento dado del ciclo
func fase_en(tiempo):
	var ciclo = tiempo_verde + tiempo_amarillo + tiempo_rojo
	var t = fmod(tiempo, ciclo)
	if t < tiempo_verde:
		return Fase.VERDE
	if t < tiempo_verde + tiempo_amarillo:
		return Fase.AMARILLO
	return Fase.ROJO


func encender_fase():
	match fase:
		Fase.VERDE:
			luz("Rojo", false)
			luz("Amarillo", false)
			luz("Verde", true)
		Fase.AMARILLO:
			luz("Rojo", false)
			luz("Amarillo", true)
			luz("Verde", false)
		Fase.ROJO:
			luz("Rojo", true)
			luz("Amarillo", false)
			luz("Verde", false)


func luz(nombre, prendida):
	for lente in luces.get(nombre, []):
		var material = lente.mesh.material
		material.emission_energy_multiplier = brillo if prendida else 0.0
		material.albedo_color = material.emission * (1.0 if prendida else 0.22)
