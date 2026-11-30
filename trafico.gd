extends Node3D

# Mueve a sus hijos (carros, buses, motos o gente) por una calle recta, en el eje x o en el z,
# y los devuelve al otro extremo cuando se pasan del límite.
# El signo de la velocidad marca el sentido: positivo va hacia +x (o +z), negativo hacia -x (o -z).
# Si tiene semáforo, frenan antes de la línea de pare cuando está en rojo
# y nunca se montan sobre el de adelante en el mismo carril.

@export var velocidad = 9.0          # metros por segundo
@export var limite = 130.0           # al pasar de este valor del eje vuelve al otro lado
@export var eje = "x"                # "x" o "z"
@export var semaforo: NodePath       # vacío = nunca para
@export var linea_pare = 0.0         # coordenada del eje donde se detiene el frente del vehículo
@export var distancia_frenado = 24.0 # desde qué distancia empieza a frenar si está en rojo
@export var espacio = 2.2            # metros libres con el de adelante
@export var aceleracion = 3.0        # al arrancar, en m/s cada segundo
@export var frenado = 3.5            # frenado cómodo con el que calcula a qué velocidad llegar
@export var frenado_maximo = 9.0     # frenado de emergencia si algo se le atraviesa

var luz = null


func _ready():
	if not semaforo.is_empty():
		luz = get_node_or_null(semaforo)
		if luz == null:
			print(name, ": no encontré el semáforo ", semaforo)


func _physics_process(delta):
	var sentido = signf(velocidad)
	# Agrupa por carril (la otra coordenada) para que cada fila respete al de adelante
	var carriles = {}
	for vehiculo in get_children():
		var clave = snappedf(lateral(vehiculo), 0.5)
		if not carriles.has(clave):
			carriles[clave] = []
		carriles[clave].append(vehiculo)

	for clave in carriles:
		var fila = carriles[clave]
		fila.sort_custom(func(a, b): return avance(a) > avance(b))
		var de_adelante = null
		for vehiculo in fila:
			var deseada = absf(velocidad) * vehiculo.get_meta("factor", 1.0)
			var frente = avance(vehiculo) + vehiculo.get_meta("largo", 1.0) * 0.5
			var hasta_linea = linea_pare * sentido - frente
			if debe_parar(hasta_linea, vehiculo.get_meta("rapidez", deseada)):
				deseada = minf(deseada, velocidad_para_frenar(hasta_linea - 0.4))
			if de_adelante != null:
				var cola = avance(de_adelante) - de_adelante.get_meta("largo", 1.0) * 0.5
				var hueco = cola - frente - espacio
				if hueco <= 0.0:
					deseada = 0.0      # quedó pegado (por ejemplo al volver al inicio): espera a que se abra
				else:
					deseada = minf(deseada, velocidad_para_frenar(hueco) + de_adelante.get_meta("rapidez", 0.0))
			var actual = vehiculo.get_meta("rapidez", deseada)
			var cambio = aceleracion if deseada > actual else frenado_maximo
			var rapidez = move_toward(actual, deseada, cambio * delta)
			vehiculo.set_meta("rapidez", rapidez)
			mover(vehiculo, rapidez * sentido * delta)
			de_adelante = vehiculo


# La velocidad máxima con la que todavía alcanza a frenar en esa distancia (v² = 2·a·d)
func velocidad_para_frenar(distancia):
	return sqrt(2.0 * frenado * maxf(distancia, 0.0))


# Rojo: para si todavía no pasó la línea. Amarillo: para solo si alcanza a frenar sin brusquedad.
func debe_parar(hasta_linea, rapidez):
	if luz == null or hasta_linea < -0.3 or hasta_linea > distancia_frenado:
		return false
	if luz.en_rojo():
		return true
	if luz.en_amarillo():
		return hasta_linea > rapidez * rapidez / (2.0 * frenado_maximo * 0.6)
	return false


# Qué tan adelante va un vehículo en su sentido de marcha
func avance(vehiculo):
	return coordenada(vehiculo) * signf(velocidad)


func coordenada(vehiculo):
	return vehiculo.position.z if eje == "z" else vehiculo.position.x


func lateral(vehiculo):
	return vehiculo.position.x if eje == "z" else vehiculo.position.z


func mover(vehiculo, paso):
	var nueva = coordenada(vehiculo) + paso
	if velocidad > 0.0 and nueva > limite:
		nueva = -limite
	elif velocidad < 0.0 and nueva < -limite:
		nueva = limite
	if eje == "z":
		vehiculo.position.z = nueva
	else:
		vehiculo.position.x = nueva
