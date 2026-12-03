extends Control

const CONSEJOS = [
	"Si te tumban, pega apenas te levantes: sale la onda expansiva y te quitas al otro de encima.",
	"Bloquear con C te quita casi todo el daño, pero si te pegan mucho, la guardia se rompe.",
	"Correr (V) te acerca rápido, pero mientras corres no estás mirando al rival.",
	"La empanada cura. El refajo también. El yox... pruébelo y verá.",
	"Recoge los objetos de la arena y úsalos con R y T (O y P si eres el jugador 2).",
	"Si se acaba el tiempo, gana el que tenga más vida. No te quedes quieto.",
	"Gana el primero que se lleve 2 rondas. Una mala ronda no es el fin.",
	"Con Esc pausas la pelea, por si llega la mamá a pedir el computador.",
]

const SI_FALLA = "res://seleccion_localidad.tscn"

@export var tiempo_minimo = 2.5

var ruta = ""
var reloj = 0.0
var mostrado = 0.0
var bus_y = 0.0


func _ready():
	bus_y = $Bus.position.y
	ruta = Juego.escena_destino
	$Localidad.text = str(Juego.localidad).to_upper()
	$Lugar.text = str(Juego.lugar).to_upper()
	$Consejos/VBox/Texto.text = CONSEJOS.pick_random()

	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.4)

	if ruta == "" or not ResourceLoader.exists(ruta):
		print("pantalla de carga: no existe ", ruta)
		set_process(false)
		get_tree().change_scene_to_file.call_deferred(SI_FALLA)
		return
	ResourceLoader.load_threaded_request(ruta)


func _process(delta):
	reloj += delta

	var progreso = []
	var estado = ResourceLoader.load_threaded_get_status(ruta, progreso)
	var real = progreso[0] if progreso.size() > 0 else 0.0
	if estado == ResourceLoader.THREAD_LOAD_LOADED:
		real = 1.0
	elif estado == ResourceLoader.THREAD_LOAD_FAILED or estado == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		print("pantalla de carga: falló ", ruta)
		set_process(false)
		get_tree().change_scene_to_file(SI_FALLA)
		return

	var por_tiempo = clampf(reloj / tiempo_minimo, 0.0, 1.0)
	mostrado = move_toward(mostrado, minf(real, por_tiempo), delta * 1.5)

	$Barra.value = mostrado * 100.0
	$Porcentaje.text = "%d%%" % int(mostrado * 100.0)
	$Cargando.text = "CARGANDO" + ".".repeat(int(reloj * 3.0) % 4)

	$Bus.position.x = $Barra.position.x + $Barra.size.x * mostrado - $Bus.size.x * 0.9
	$Bus.position.y = bus_y + sin(reloj * 25.0) * 1.5

	if estado == ResourceLoader.THREAD_LOAD_LOADED and mostrado >= 1.0:
		set_process(false)
		get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(ruta))
