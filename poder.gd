extends Node
# Barra de poder ("emputez") de cada peleador. La barra vacía de abajo de la vida en el HUD
# (dibujo.gd / hud_juego.gd) lee `personaje.emputez`, que sale de aquí.
#
# Idea (sacada de Street Fighter, Mortal Kombat y Tekken, a nuestro estilo):
#   * SE LLENA peleando: pegar (SF/MK), recibir golpes (Ultra de SF4 / Rage de Tekken, para que
#     el que va perdiendo pueda remontar) y bloquear (un poquito, a los dos).
#   * SE GASTA con los poderes: hechizos, embestida con armadura y la onda expansiva.
#     Los golpes normales, el bloqueo y los esquives laterales siguen siendo gratis.
#   * Está partida en 4 bloques de 25 (como las 3-4 barritas de SF/MK) y se ve en el HUD.
#   * Con la barra llena (100) el tercer hechizo sale CARGADO: gasta todo, pega mucho más fuerte
#     y rompe la guardia (el "Super" de SF).
#   * Entre rondas se conserva la mitad (como SF3/SFxT), y cada ronda arranca con 1 bloque.

signal cambio(energia)
signal fallo
signal lleno

const PartidaScript = preload("res://partida.gd")
const MAXIMO = 100.0
const BLOQUE = 25.0

@export var inicio = 25.0                 # lo mínimo con lo que arranca cada ronda (1 bloque)
@export var conserva_ronda = 0.5          # fracción que pasa a la ronda siguiente

# ----- cuánto se gana -----
@export var gana_pegar = 3.0              # al conectar un golpe: base + danio * factor
@export var gana_pegar_danio = 0.3
@export var gana_pegar_bloqueado = 2.0    # si el rival se tapó
@export var gana_recibir = 2.0            # al recibirlo: base + danio * factor (remontada)
@export var gana_recibir_danio = 0.4
@export var gana_bloquear = 2.0           # al tapar un golpe

var energia = 0.0
var aviso_fallo = 0.0      # cuenta atrás: el HUD parpadea en rojo mientras sea > 0
var aviso_gasto = 0.0
var estaba_lleno = false
var lado = 0

@onready var pj = get_parent()


func _ready():
	lado = 2 if str(pj.get("sufijo")) != "" else 1
	energia = clampf(maxf(inicio, PartidaScript.guardada_de(lado) * conserva_ronda), 0.0, MAXIMO)
	estaba_lleno = energia >= MAXIMO


func _process(delta):
	aviso_fallo = maxf(aviso_fallo - delta, 0.0)
	aviso_gasto = maxf(aviso_gasto - delta, 0.0)


func puede(costo):
	return energia + 0.001 >= costo


# Gasta o avisa (parpadeo rojo en el HUD) si no alcanza. Devuelve si se pudo.
func gastar(costo):
	if not puede(costo):
		avisar_fallo()
		return false
	energia = maxf(energia - costo, 0.0)
	aviso_gasto = 0.4
	estaba_lleno = false
	cambio.emit(energia)
	return true


func gastar_todo():
	var gastado = energia
	energia = 0.0
	aviso_gasto = 0.6
	estaba_lleno = false
	cambio.emit(energia)
	return gastado


func avisar_fallo():
	aviso_fallo = 0.35
	fallo.emit()


func ganar(cantidad):
	if cantidad <= 0.0:
		return
	energia = minf(energia + cantidad, MAXIMO)
	cambio.emit(energia)
	if energia >= MAXIMO and not estaba_lleno:
		estaba_lleno = true
		lleno.emit()


func esta_lleno():
	return energia >= MAXIMO - 0.001


func bloques():
	return int(energia / BLOQUE)


# Lo llama el que pega cuando su golpe conecta (o lo tapan).
func al_conectar(danio, bloqueado):
	if bloqueado:
		ganar(gana_pegar_bloqueado)
	else:
		ganar(gana_pegar + danio * gana_pegar_danio)


# Lo llama el que recibe el golpe.
func al_recibir(danio, bloqueado):
	if bloqueado:
		ganar(gana_bloquear)
	else:
		ganar(gana_recibir + danio * gana_recibir_danio)
