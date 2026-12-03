extends Control
@export var Canciones : Array[AudioStream]=[]
@export var Volumen = -8.0
var azar = RandomNumberGenerator.new()
func _ready():
	$Botones/Jugar.pressed.connect(jugar)
	$Botones/Salir.pressed.connect(salir)
	$VentanaControles.hide()
	$VentanaCreditos.hide()
	$Botones/Controles.pressed.connect(abrir_controles)
	$Botones/Creditos.pressed.connect(abrir_creditos)
	$VentanaControles/Letrero/Volver.pressed.connect(cerrar)
	$VentanaCreditos/Letrero/Volver.pressed.connect(cerrar)
	azar.randomize()
	$Musica.volume_db = Volumen
	$Musica.finished.connect(poner_cancion)
	poner_cancion()
	for boton in $Botones.get_children():
		boton.mouse_entered.connect(boton.grab_focus)
		boton.focus_entered.connect(crecer.bind(boton, 1.08))
		boton.focus_exited.connect(crecer.bind(boton, 1.0))
	$Botones/Jugar.grab_focus()
	flotar_logo()
func jugar():
	Juego.localidad = "Bogotá"
	Juego.lugar = "Escoge tu localidad"
	Juego.escena_destino = "res://seleccion_localidad.tscn"
	get_tree().change_scene_to_file("res://pantalla_carga.tscn")
func  salir():
	get_tree().quit()
func abrir_controles():
	$VentanaControles.show()
func abrir_creditos():
	$VentanaCreditos.show()
func cerrar():
	$VentanaControles.hide()
	$VentanaCreditos.hide()
func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel"):
		cerrar()
func poner_cancion():
	if Canciones.size() == 0 :
		return
	var numero = azar.randi_range(0,Canciones.size()-1)
	if  Canciones.size() > 1 and Canciones[numero] == $Musica.stream:
		numero = (numero+1) % Canciones.size()
	$Musica.stream = Canciones[numero]
	$Musica.play()
func crecer(boton,tamano):
	boton.pivot_offset = boton.size/2
	var animacion = create_tween()
	animacion.tween_property(boton,"scale",Vector2(tamano,tamano),0.1)
func flotar_logo():
	var y = $Logo.position.y
	var animacion =create_tween().set_loops()
	animacion.tween_property($Logo,"position:y",y+8,1.2)
	animacion.tween_property($Logo, "position:y", y, 1.2)
	
