extends "res://herramientas/portal_suba/portal_suba_arboles.gd"

# Mobiliario urbano del Portal de Suba: farolas, bancas, canecas, ventas ambulantes,
# carpas y bicicleteros. Cada función arma UNA pieza en la posición que le pasan;
# dónde se pone cada una lo decide portal_suba_formas.gd.


# Arco de aluminio para amarrar bicicletas, con una bicicleta (dos ruedas, marco, sillín y manubrio) si 'con_bici' es true.
func bicicletero(padre, pos, con_bici):
	var b = grupo(padre, "Bicicletero", pos)
	var t = TorusMesh.new()
	t.inner_radius = 0.36
	t.outer_radius = 0.42
	t.rings = 16
	t.ring_segments = 6
	malla(b, "Arco", t, m.aluminio, Vector3(0, 0.38, 0), Vector3(90, 90, 0), false)
	if con_bici:
		var bici = grupo(b, "Bici", Vector3(0.25, 0, 0.0), Vector3(0, 90, 0))
		var colores = [Color(0.7, 0.1, 0.1), Color(0.1, 0.2, 0.5), Color(0.1, 0.1, 0.1), Color(0.8, 0.8, 0.8), Color(0.2, 0.5, 0.3)]
		var mc = mat_color(colores[rnd.randi() % colores.size()], 0.4, 0.5)
		for rx in [-0.52, 0.52]:
			var r = TorusMesh.new()
			r.inner_radius = 0.29
			r.outer_radius = 0.34
			r.rings = 20
			r.ring_segments = 6
			malla(bici, "Rueda", r, m.caucho, Vector3(rx, 0.34, 0), Vector3(90, 0, 0), false)
		caja(bici, "Marco", Vector3(0, 0.58, 0), Vector3(0.95, 0.05, 0.05), mc, Vector3(0, 0, 8), false)
		caja(bici, "Tubo", Vector3(-0.18, 0.5, 0), Vector3(0.05, 0.5, 0.05), mc, Vector3(0, 0, -20), false)
		caja(bici, "Sillin", Vector3(-0.25, 0.8, 0), Vector3(0.22, 0.05, 0.1), m.negro, Vector3.ZERO, false)
		caja(bici, "Manubrio", Vector3(0.42, 0.92, 0), Vector3(0.05, 0.05, 0.5), m.negro, Vector3.ZERO, false)


# Poste de alumbrado público con uno o dos brazos y su lámpara. 'doble' decide si tiene brazo a los dos lados.
func farola(padre, pos, giro = 0.0, doble = false):
	var f = grupo(padre, "Farola", pos, Vector3(0, giro, 0))
	cilindro(f, "Poste", Vector3(0, 4.5, 0), 0.08, 0.14, 9.0, m.aluminio, Vector3.ZERO, 10)
	for lado in ([-1, 1] if doble else [1]):
		caja(f, "Brazo", Vector3(lado * 0.8, 8.85, 0), Vector3(1.6, 0.08, 0.08), m.aluminio, Vector3(0, 0, lado * 8.0), false)
		caja(f, "Lampara", Vector3(lado * 1.6, 8.95, 0), Vector3(0.75, 0.12, 0.32), m.aluminio, Vector3.ZERO, false)
		caja(f, "Led", Vector3(lado * 1.6, 8.88, 0), Vector3(0.6, 0.03, 0.24), m.lampara, Vector3.ZERO, false)


# Banca de concreto con tablas de madera y su sombra de contacto.
func banca(padre, pos, giro = 0.0):
	var b = grupo(padre, "Banca", pos, Vector3(0, giro, 0))
	caja(b, "Base", Vector3(-0.8, 0.22, 0), Vector3(0.35, 0.44, 0.5), m.concreto)
	caja(b, "Base", Vector3(0.8, 0.22, 0), Vector3(0.35, 0.44, 0.5), m.concreto)
	for k in 4:
		caja(b, "Tabla", Vector3(0, 0.47, -0.18 + k * 0.12), Vector3(2.1, 0.05, 0.1), m.madera)
	sombra_blob(b, Vector3(0, 0.02, 0), 2.8, 1.4)


# Caneca verde con tapa.
func caneca(padre, pos):
	cilindro(padre, "Caneca", pos + Vector3(0, 0.45, 0), 0.28, 0.24, 0.9, m.caneca, Vector3.ZERO, 12)
	cilindro(padre, "Tapa", pos + Vector3(0, 0.93, 0), 0.3, 0.3, 0.06, m.gris_medio, Vector3.ZERO, 12)


# Palo con una sombrilla en forma de cono. La usan las ventas ambulantes.
func sombrilla(padre, pos, mat, radio = 1.3):
	cilindro(padre, "Palo", pos + Vector3(0, 1.2, 0), 0.025, 0.025, 2.4, m.aluminio, Vector3.ZERO, 6)
	var cono = CylinderMesh.new()
	cono.top_radius = 0.03
	cono.bottom_radius = radio
	cono.height = 0.5
	cono.radial_segments = 16
	cono.rings = 1
	cono.cap_bottom = false
	malla(padre, "Sombrilla", cono, mat, pos + Vector3(0, 2.45, 0))


# Venta ambulante de plaza. Hay tres tipos: 'frutas' (carro de madera), 'tinto' (carrito con termos) y 'dulces' (puesto con mostrador).
func venta(padre, pos, tipo, giro = 0.0):
	var p = grupo(padre, "Venta", pos, Vector3(0, giro, 0))
	if tipo == "frutas":
		caja(p, "Carro", Vector3(0, 0.55, 0), Vector3(1.6, 0.7, 0.9), m.madera)
		caja(p, "Frutas", Vector3(0, 0.95, 0), Vector3(1.5, 0.12, 0.8), m.frutas)
		for x in [-0.6, 0.6]:
			cilindro(p, "Rueda", Vector3(x, 0.25, 0.48), 0.25, 0.25, 0.08, m.caucho, Vector3(90, 0, 0), 12)
		sombrilla(p, Vector3(0, 0, 0), m.sombrillas[0])
	elif tipo == "tinto":
		caja(p, "Carro", Vector3(0, 0.6, 0), Vector3(1.1, 0.9, 0.7), m.blanco_metal)
		cilindro(p, "Termo", Vector3(-0.25, 1.25, 0), 0.12, 0.12, 0.4, m.rojo_tm)
		cilindro(p, "Termo", Vector3(0.05, 1.25, 0), 0.12, 0.12, 0.4, m.aluminio)
		caja(p, "Aviso", Vector3(0, 0.7, 0.36), Vector3(0.9, 0.5, 0.02), m.afiches, Vector3.ZERO, false)
		sombrilla(p, Vector3(0.1, 0, 0), m.sombrillas[1], 1.1)
	else:
		caja(p, "Puesto", Vector3(0, 0.5, 0), Vector3(1.8, 1.0, 0.9), m.verde_reja)
		caja(p, "Mostrador", Vector3(0, 1.03, 0), Vector3(1.9, 0.06, 1.0), m.blanco)
		for i in 6:
			caja(p, "Dulces", Vector3(-0.7 + i * 0.28, 1.12, 0), Vector3(0.22, 0.12, 0.3), m.ruta_colores[i % 4], Vector3.ZERO, false)
		sombrilla(p, Vector3(0, 0, 0), m.sombrillas[2], 1.4)
	caneca(p, Vector3(1.1, 0, 0.3))
	sombra_blob(p, Vector3(0, 0.02, 0), 3.2, 3.0)
	return p


# Carpa blanca de eventos con cuatro patas, techo piramidal, mesa y mantel.
func carpa(padre, pos, giro = 0.0):
	var c = grupo(padre, "Carpa", pos, Vector3(0, giro, 0))
	for x in [-1.45, 1.45]:
		for z in [-1.45, 1.45]:
			cilindro(c, "Pata", Vector3(x, 1.2, z), 0.03, 0.03, 2.4, m.aluminio, Vector3.ZERO, 6)
	var techo = CylinderMesh.new()
	techo.top_radius = 0.05
	techo.bottom_radius = 2.12
	techo.height = 0.9
	techo.radial_segments = 4
	techo.rings = 1
	malla(c, "Techo", techo, m.lona, Vector3(0, 2.85, 0), Vector3(0, 45, 0))
	caja(c, "Faldon", Vector3(0, 2.3, 1.5), Vector3(3.0, 0.3, 0.02), m.lona, Vector3.ZERO, false)
	caja(c, "Mesa", Vector3(0, 0.75, 0.4), Vector3(2.2, 0.05, 0.8), m.blanco)
	caja(c, "Mantel", Vector3(0, 0.45, 0.8), Vector3(2.2, 0.6, 0.02), m.carpa_azul, Vector3.ZERO, false)
	sombra_blob(c, Vector3(0, 0.02, 0), 4.2, 4.2)
