extends "res://herramientas/portal_suba/portal_suba_mobiliario.gd"

# Formas del Portal de Suba: suelo y plaza, SuperCADE, estación del Portal, barrio y cielo.
# Orden de construcción (lo llama construir_portal_suba.gd):
#   construir_suelo -> construir_supercade -> construir_portal -> construir_mobiliario ->
#   construir_verde -> construir_entorno -> construir_horizonte
# Las formas de la plaza salen de plano_v7.json (trazado de la captura satelital, en metros;
# origen = centro del círculo de pelea, +x este, +z sur).

# Medidas del plano (metros)
const FACHADA_Z = -16.0
const CADE_X0 = -48.0
const CADE_X1 = -6.0
const PORTAL_X0 = -6.0
const PORTAL_X1 = 24.0
const RADIO_PELEA = 10.6
const INCLINACION = 13.7   # las plataformas del Portal están giradas 13,7° respecto al norte

# Datos del plano (los llena cargar_plano() en construir_portal_suba.gd)
var ladrillo = []
var verdes = []
var cupula = []
var arboles_plano = []


# true si el punto está sobre el ladrillo de la plaza y NO sobre un prado. Evita poner mobiliario encima del pasto.
func en_plaza(p):
	return en_poligono(p, ladrillo) and not en_poligono(p, verdes)


# ================================================================ suelo, plaza y prados
func construir_suelo():
	var g = grupo(raiz, "Suelo")
	var cuerpo = StaticBody3D.new()
	nodo(g, cuerpo, "Piso")
	var forma = CollisionShape3D.new()
	var caja_forma = BoxShape3D.new()
	caja_forma.size = Vector3(60, 0.2, 60)
	forma.shape = caja_forma
	nodo(cuerpo, forma, "Colision", Vector3(0, -0.1, 0))

	# Límite invisible de la pelea: un anillo de paredes delgadas (el borde se ve en el piso)
	var limite = StaticBody3D.new()
	nodo(g, limite, "Limite")
	var lados = 36
	for i in lados:
		var a = TAU * i / lados
		var f = CollisionShape3D.new()
		var b = BoxShape3D.new()
		b.size = Vector3(2.0 * (RADIO_PELEA + 0.3) * tan(PI / lados) + 0.1, 3.0, 0.4)
		f.shape = b
		nodo(limite, f, "Pared", Vector3(sin(a) * (RADIO_PELEA + 0.5), 1.5, cos(a) * (RADIO_PELEA + 0.5)), Vector3(0, rad_to_deg(a), 0))

	# Calles: todo lo que no es plaza ni prado es asfalto (la Calle 145 y la Av. Ciudad de Cali del mapa)
	piso(g, "SueloLejano", -460, 460, -460, 460, -0.2, mat_color(Color(0.36, 0.37, 0.36), 1.0))
	piso(g, "Asfalto", -330, 330, -330, 330, -0.1, m.asfalto)
	# Plaza de adoquín de arcilla, con la forma de la foto
	for b in ladrillo:
		tapa_poligono(g, "Plaza", b, 0.0, m.adoquin)
	# Prados con sardinel
	for v in verdes:
		tapa_poligono(g, "Prado", v, 0.17, m.pasto)
		paredes_poligono(g, "SardinelPrado", v, -0.05, 0.17, m.sardinel, false)
	# Mural real pintado en el piso del Portal de Suba ("Prohibido Rendirse"), recortado de una foto aérea. Mide 18 x 15,95 m: ocupa cerca de 3/4 del ring (21,2 m de diámetro); el resto queda en ladrillo.
	plano(g, "MuralPiso", Vector3(0, 0.006, 0), Vector2(18.0, 15.95), mat_transparente(V + "prohibido_rendirse_piso"))
	# Anillo gris que marca el borde del ring
	malla_lista(g, "CirculoPelea", anillo(RADIO_PELEA, RADIO_PELEA + 1.1, 96, m.adoquin_gris), Vector3(0, 0.008, 0), Vector3.ZERO, false)


# ================================================================ SuperCADE (la cúpula azul del norte)
func construir_supercade():
	var g = grupo(raiz, "Supercade")
	var pts = cupula[0]
	var alto = 11.0
	paredes_poligono(g, "Paredes", pts, 0.0, alto, m.panel_cade)
	tapa_poligono(g, "Techo", pts, alto + 0.02, m.lamina_azul, true)
	paredes_poligono(g, "Remate", pts, alto - 0.5, alto + 0.5, m.gris_claro)
	# La cara que mira a la plaza: el borde largo más cercano al círculo de pelea
	var sentido = 1.0 if area_firmada(pts) > 0.0 else -1.0
	# El SuperCADE es un polígono con varios lados. Se busca el lado largo que mira hacia el círculo
	# de pelea y está más cerca de él: ahí va la fachada (entrada, franja azul, letrero y grafiti).
	# Se descartan los lados cortos (< 9 m) y los que miran hacia el lado contrario.
	var mejor = -1
	var mejor_d = 1e9
	for i in pts.size():
		var a = pts[i]
		var b = pts[(i + 1) % pts.size()]
		var e = b - a
		if e.length() < 9.0:
			continue
		var n2 = Vector2(e.y, -e.x).normalized() * sentido
		var medio = (a + b) * 0.5
		if n2.dot(-medio) <= 0.2:
			continue
		var d = medio.length()
		if d < mejor_d:
			mejor_d = d
			mejor = i
	var a = pts[mejor]
	var b = pts[(mejor + 1) % pts.size()]
	var e = b - a
	var n2 = Vector2(e.y, -e.x).normalized() * sentido
	var medio = (a + b) * 0.5
	var largo = e.length()
	# 'Cara' es un grupo puesto en el centro de ese lado y girado para que su +z mire a la plaza.
	# Todo lo de la fachada se mide en esa coordenada local: x a lo largo del muro, y hacia arriba.
	var cara = grupo(g, "Cara", Vector3(medio.x, 0, medio.y), Vector3(0, rad_to_deg(atan2(n2.x, n2.y)), 0))
	print("cara del SuperCADE: ", medio, " largo ", largo)
	# Entrada de vidrio, franja azul con el nombre y grafiti en el zócalo
	bloque(cara, "FranjaAzul", Vector3(-largo * 0.5 + 0.6, 7.7, -0.05), Vector3(largo * 0.5 - 0.6, 10.7, 0.14), m.azul_cade)
	var ancho_letrero = largo - 2.4
	lamina(cara, "Letrero", Vector3(0, 9.2, 0.16), Vector2(ancho_letrero, ancho_letrero * 402.0 / 2048.0), mat_letrero(V + "letrero_supercade", 0.12))
	lamina(cara, "Grafiti", Vector3(0, 1.05, 0.03), Vector2(largo - 0.6, 2.1), m.grafiti)
	bloque(cara, "Vitrina", Vector3(-largo * 0.5 + 1.0, 0.0, 0.0), Vector3(-largo * 0.5 + 6.0, 4.0, 0.22), m.vidrio_cortina)
	for px in [-largo * 0.5 + 1.6, -largo * 0.5 + 3.0]:
		bloque(cara, "Puerta", Vector3(px, 0, 0.2), Vector3(px + 1.2, 2.6, 0.26), m.vidrio_oscuro, false)
	bloque(cara, "Alero", Vector3(-largo * 0.5 + 0.4, 4.2, 0.0), Vector3(-largo * 0.5 + 6.6, 4.45, 2.6), m.aluminio)
	# Banderas de Colombia y Bogotá junto a la entrada
	for i in 3:
		var bx = largo * 0.5 - 2.5 - i * 2.6
		cilindro(cara, "Asta", Vector3(bx, 5.0, 1.4), 0.04, 0.06, 10.0, m.aluminio)
		var franjas = [[0.5, 0], [0.25, 1], [0.25, 2]] if i != 1 else [[0.5, 0], [0.5, 2]]
		var y_top = 9.8
		for fr in franjas:
			caja(cara, "Bandera", Vector3(bx + 0.72, y_top - fr[0] * 0.5, 1.4), Vector3(1.4, fr[0], 0.03), m.bandera[fr[1]], Vector3.ZERO, false)
			y_top -= fr[0]
	# Bicicleteros con bicicletas
	var bx2 = -largo * 0.5 + 8.0
	while bx2 < largo * 0.5 - 6.0:
		bicicletero(cara, Vector3(bx2, 0, 1.1), rnd.randf() < 0.7)
		bx2 += 1.4
	# Aires y tanque en el techo
	for i in 4:
		caja(g, "Aire", Vector3(medio.x - 6.0 + i * 3.0, alto + 1.0, medio.y - 16.0 - (i % 2) * 5.0), Vector3(2.4, 1.1, 1.6), m.aluminio)


# ================================================================ Portal de Suba: edificio de acceso y plataformas (tiras largas al este, inclinadas como en la foto)
func plataforma(padre, uc, v0, v1, mitad):
	var largo = v1 - v0
	var p = grupo(padre, "Plataforma", Vector3(uc, 0, (v0 + v1) * 0.5), Vector3(0, -90, 0))
	bloque(p, "Losa", Vector3(-largo * 0.5, 0, -3.0), Vector3(largo * 0.5, 0.9, 3.0), m.concreto)
	malla_lista(p, "Cubierta", boveda(-largo * 0.5, largo * 0.5, -mitad, mitad, 11.2, 1.8, 0.25, m.lamina, m.blanco, m.blanco_metal, 10))
	var x = -largo * 0.5 + 3.0
	while x < largo * 0.5:
		cilindro(p, "Columna", Vector3(x, 5.8, 0), 0.3, 0.3, 11.6, m.rojo_columna, Vector3.ZERO, 12)
		for lado in [-1.0, 1.0]:
			caja(p, "Brazo", Vector3(x, 11.0, lado * mitad * 0.4), Vector3(0.25, 0.25, mitad * 0.8), m.rojo_columna, Vector3(lado * 14.0, 0, 0), false)
		x += 12.0
	return p


# Arma el edificio de acceso del Portal y sus plataformas. Todo va dentro de un grupo 'Estaciones' girado 13,7° (INCLINACION), como en la captura satelital.
# Se trabaja en coordenadas locales: x = perpendicular a las tiras, z = a lo largo de ellas.
func construir_portal():
	var est = grupo(raiz, "Estaciones", Vector3.ZERO, Vector3(0, INCLINACION, 0))
	# Coordenadas locales: x = hacia el este (perpendicular a las tiras), z = a lo largo de ellas
	var U0 = 30.0
	var V0 = -4.0
	var VA = -95.0
	var VB = 115.0
	# Cuerpo largo del edificio de acceso (28 m de ancho) a los lados de la fachada de vidrio
	bloque(est, "CuerpoNorte", Vector3(U0, 0, VA), Vector3(U0 + 28.0, 8.0, V0 - 6.0), m.panel_cade)
	bloque(est, "CuerpoSur", Vector3(U0, 0, V0 + 31.0), Vector3(U0 + 28.0, 8.0, VB), m.panel_cade)
	bloque(est, "CuerpoFondo", Vector3(U0 + 14.0, 0, V0 - 6.0), Vector3(U0 + 28.0, 8.0, V0 + 31.0), m.panel_cade)
	bloque(est, "TechoNorte", Vector3(U0 - 0.2, 8.0, VA), Vector3(U0 + 28.2, 8.3, V0 - 6.0), m.blanco_metal)
	bloque(est, "TechoSur", Vector3(U0 - 0.2, 8.0, V0 + 31.0), Vector3(U0 + 28.2, 8.3, VB), m.blanco_metal)
	bloque(est, "TechoFondo", Vector3(U0 + 13.8, 8.0, V0 - 6.0), Vector3(U0 + 28.2, 8.3, V0 + 31.0), m.blanco_metal)
	grafiti_lateral(est, U0, V0)
	# La fachada: el mismo edificio con vidrio, mural y letrero de antes, girado para mirar hacia la plaza (oeste)
	var acc = grupo(est, "EdificioAcceso", Vector3(U0 + FACHADA_Z, 0, V0), Vector3(0, -90, 0))
	var x0 = PORTAL_X0
	var x1 = PORTAL_X1
	var zf = FACHADA_Z
	var zb = -30.0
	bloque(acc, "MuroMural", Vector3(x0, 0, zf - 0.5), Vector3(1.0, 6.6, zf), m.concreto)
	lamina(acc, "Mural", Vector3((x0 + 1.0) * 0.5, 2.55, zf + 0.02), Vector2(6.6, 4.5), m.mural)
	lamina(acc, "Grafiti", Vector3((x0 + 1.0) * 0.5, 0.75, zf + 0.03), Vector2(7.0, 1.4), m.grafiti_corto)
	bloque(acc, "Banda", Vector3(x0, 6.6, zf - 0.4), Vector3(x1, 10.0, zf), m.blanco_metal)
	bloque(acc, "FranjaRoja", Vector3(x0, 6.6, zf + 0.0), Vector3(x1, 6.82, zf + 0.04), m.rojo_tm, false)
	lamina(acc, "Letrero", Vector3(12.5, 7.55, zf + 0.03), Vector2(19.0, 1.78), mat_letrero(V + "letrero_portal_v4", 0.15))
	var vid = lamina(acc, "Vidrio", Vector3((1.0 + x1) * 0.5, 3.3, zf), Vector2(x1 - 1.0, 6.6), m.vidrio_cortina)
	vid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for px in [9.0, 11.4, 13.8, 16.2]:
		bloque(acc, "Puerta", Vector3(px, 0, zf + 0.02), Vector3(px + 2.2, 2.7, zf + 0.06), m.vidrio_oscuro, false)
		bloque(acc, "MarcoPuerta", Vector3(px - 0.06, 0, zf + 0.02), Vector3(px + 0.06, 2.8, zf + 0.12), m.aluminio, false)
	bloque(acc, "Dintel", Vector3(9.0, 2.7, zf + 0.02), Vector3(18.4, 2.85, zf + 0.12), m.aluminio, false)
	bloque(acc, "PisoInterior", Vector3(1.0, 0.0, zb), Vector3(x1, 0.04, zf), m.piso_interior)
	bloque(acc, "MuroFondo", Vector3(x0, 0, zb - 0.4), Vector3(x1, 10.6, zb), m.amarillo_muro)
	bloque(acc, "Cielo", Vector3(x0, 6.4, zb), Vector3(x1, 6.6, zf), m.blanco, false)
	var tx = 3.0
	while tx < 21.0:
		bloque(acc, "Torniquete", Vector3(tx - 0.1, 0, -21.5), Vector3(tx + 0.1, 1.0, -20.6), m.aluminio, false)
		bloque(acc, "Brazo", Vector3(tx, 0.85, -21.1), Vector3(tx + 0.5, 0.9, -21.05), m.aluminio, false)
		tx += 1.3
	for i in 4:
		var rx = 2.0 + i * 5.2
		bloque(acc, "TableroRutas", Vector3(rx, 2.6, zb + 0.02), Vector3(rx + 4.0, 3.7, zb + 0.08), m.blanco, false)
		bloque(acc, "TableroColor", Vector3(rx, 3.5, zb + 0.09), Vector3(rx + 4.0, 3.7, zb + 0.11), m.ruta_colores[i], false)
	for zl in [-19.0, -23.0, -27.0]:
		bloque(acc, "LuzTecho", Vector3(2.0, 6.32, zl - 0.15), Vector3(x1 - 1.0, 6.4, zl + 0.15), m.lampara, false)
	# Cubierta curva con columnas rojas delante de la fachada
	var cub = grupo(est, "Cubierta", Vector3(U0 + FACHADA_Z, 0, V0), Vector3(0, -90, 0))
	malla_lista(cub, "Boveda", boveda(x0 - 2.0, x1 + 1.5, -34.0, -10.6, 8.4, 2.6, 0.35, m.lamina, m.blanco, m.blanco_metal))
	for cx in [-4.0, 3.5, 11.0, 18.5, 23.0]:
		cilindro(cub, "Columna", Vector3(cx, 4.3, -12.6), 0.32, 0.32, 8.6, m.rojo_columna, Vector3.ZERO, 16)
		cilindro(cub, "Capitel", Vector3(cx, 8.7, -12.6), 0.55, 0.32, 0.4, m.rojo_columna, Vector3.ZERO, 16)
		cilindro(cub, "Base", Vector3(cx, 0.15, -12.6), 0.45, 0.45, 0.3, m.gris_medio, Vector3.ZERO, 16)
	bloque(cub, "Canal", Vector3(x0 - 2.0, 8.15, -10.9), Vector3(x1 + 1.5, 8.5, -10.5), m.blanco_metal, false)
	# Plataformas de las troncales (cubiertas largas y blancas, una tras otra hacia el este)
	plataforma(est, 70.5, VA - 10.0, VB + 10.0, 10.0)
	plataforma(est, 115.0, VA - 10.0, VB + 10.0, 9.0)
	plataforma(est, 132.0, VA - 10.0, VB + 10.0, 9.0)
	plataforma(est, 150.0, VA - 10.0, VB + 10.0, 8.0)


# Dos grafitis en el zócalo del muro largo del edificio de acceso, lejos de la fachada principal.
func grafiti_lateral(est, U0, V0):
	# Un poco de grafiti en el zócalo del muro largo, lejos de la fachada
	lamina(est, "GrafitiMuro", Vector3(U0 - 0.03, 0.9, V0 - 40.0), Vector2(34.0, 1.8), m.grafiti, Vector3(0, -90, 0))
	lamina(est, "GrafitiMuro", Vector3(U0 - 0.03, 0.9, V0 + 60.0), Vector2(34.0, 1.8), m.grafiti, Vector3(0, -90, 0))


# ================================================================ mobiliario: sólo sobre la plaza
func construir_mobiliario():
	var g = grupo(raiz, "Mobiliario")
	var ventas = grupo(raiz, "Ventas")
	var x = -100.0
	while x < 30.0:
		var z = -60.0
		while z < 80.0:
			# Se recorre una rejilla de 26 m con un poco de azar. Una farola solo se pone si el punto queda
			# sobre la plaza (no en el pasto) y fuera del círculo de pelea (15 m).
			var p = Vector2(x + rnd.randf_range(-3, 3), z + rnd.randf_range(-3, 3))
			if p.length() > 15.0 and en_plaza(p) and en_plaza(p + Vector2(2.5, 0)):
				farola(g, Vector3(p.x, 0, p.y), rnd.randf_range(0, 90))
			z += 26.0
		x += 26.0
	var puestos = 0
	var intentos = 0
	var tipos = ["frutas", "tinto", "dulces"]
	# MUESTREO POR RECHAZO: se sortean puntos al azar y se descartan los que caen sobre el pasto,
	# el asfalto o dentro del círculo de pelea; se repite hasta tener los 9 puestos (o 400 intentos).
	while puestos < 9 and intentos < 400:
		intentos += 1
		var p = Vector2(rnd.randf_range(-45, 22), rnd.randf_range(-25, 45))
		if p.length() < 15.0 or not en_plaza(p) or not en_plaza(p + Vector2(2, 2)) or not en_plaza(p - Vector2(2, 2)):
			continue
		venta(ventas, Vector3(p.x, 0, p.y), tipos[puestos % 3], rnd.randf_range(0, 360))
		puestos += 1
	# Carpas blancas de eventos
	var c = 0
	intentos = 0
	while c < 3 and intentos < 400:
		intentos += 1
		var p = Vector2(rnd.randf_range(-40, 10), rnd.randf_range(14, 50))
		if en_plaza(p) and en_plaza(p + Vector2(3, 0)) and en_plaza(p - Vector2(3, 0)) and p.length() > 16.0:
			carpa(ventas, Vector3(p.x, 0, p.y), 0.0)
			c += 1
	# Bancas y canecas
	var b = 0
	intentos = 0
	while b < 8 and intentos < 600:
		intentos += 1
		var p = Vector2(rnd.randf_range(-60, 22), rnd.randf_range(-30, 60))
		if p.length() > 14.5 and en_plaza(p) and en_plaza(p + Vector2(1.5, 0)) and en_plaza(p - Vector2(1.5, 0)):
			banca(g, Vector3(p.x, 0, p.y), rnd.randf_range(0, 360))
			caneca(g, Vector3(p.x + 2.0, 0, p.y))
			b += 1


# ================================================================ árboles del plano
func construir_verde():
	var g = grupo(raiz, "Verde")
	for t in arboles_plano:
		var p = Vector2(t[0], t[1])
		if p.length() < RADIO_PELEA + 1.5:
			continue
		# Los árboles que caen sobre un prado van a 17 cm de altura (el sardinel del prado); los de la plaza, a ras de piso.
		var y = 0.17 if en_poligono(p, verdes) else 0.0
		var r = rnd.randf()
		var tipo = "urapan"
		if r > 0.82:
			tipo = "eucalipto"
		elif r > 0.7:
			tipo = "sauce"
		elif r > 0.6:
			tipo = "palma"
		arbol(Vector3(t[0], y, t[1]), tipo, clampf(t[2] * 0.75, 0.6, 1.4))
		if rnd.randf() < 0.25 and y > 0.0:
			arbol(Vector3(t[0] + 1.5, y, t[1] + 1.0), "arbusto", rnd.randf_range(0.8, 1.2))


# ================================================================ el barrio detrás: bloques lejanos
func construir_entorno():
	var g = grupo(raiz, "Entorno")
	# Cuadras de ladrillo y conjuntos más allá de las calles del plano
	fila_x(g, -230.0, 220.0, -140.0, 15.0, 42.0, 18.0, -1)
	fila_x(g, -230.0, 220.0, -175.0, 24.0, 54.0, 18.0, -1)
	# Estas dos filas del sur (z = 112 y 150) quedaban encima de la Calle 145 nueva. Se arman igual y se botan,
	# para que el dado 'rnd' gaste los mismos números y los demás edificios queden idénticos.
	var descartar = grupo(g, "Descartar")
	fila_x(descartar, -230.0, 220.0, 112.0, 12.0, 24.0, 16.0, -1)
	fila_x(descartar, -230.0, 220.0, 150.0, 24.0, 48.0, 18.0, -1)
	g.remove_child(descartar)
	descartar.free()
	fila_z(g, -140.0, 110.0, -232.0, 12.0, 30.0, 16.0, -1)
	fila_z(g, -140.0, 110.0, -270.0, 24.0, 48.0, 18.0, -1)
	fila_z(g, -140.0, 110.0, 205.0, 18.0, 40.0, 16.0, -1)
	fila_z(g, -140.0, 110.0, 240.0, 24.0, 54.0, 18.0, -1)


# ================================================================ el barrio detrás
func edificio(padre, x, z, ancho, alto, fondo, mat, locales = -1):
	# locales: hacia dónde da el primer piso comercial (0: -z, 1: +z, 2: -x, 3: +x, -1: no tiene)
	var g = grupo(padre, "Edificio", Vector3(x, 0, z))
	caja(g, "Cuerpo", Vector3(0, alto * 0.5, 0), Vector3(ancho, alto, fondo), mat)
	caja(g, "Parapeto", Vector3(0, alto + 0.3, 0), Vector3(ancho + 0.3, 0.6, fondo + 0.3), m.parapeto, Vector3.ZERO, false)
	var r = rnd.randf()
	if r < 0.5:
		cilindro(g, "Tanque", Vector3(rnd.randf_range(-ancho * 0.3, ancho * 0.3), alto + 1.4, rnd.randf_range(-fondo * 0.3, fondo * 0.3)), 1.0, 1.0, 1.8, m.tanque if rnd.randf() < 0.5 else m.tanque_negro)
	if r > 0.3:
		cilindro(g, "Antena", Vector3(ancho * 0.3, alto + 2.5, fondo * 0.2), 0.03, 0.05, 4.0, m.metal)
	if r > 0.6:
		caja(g, "CuartoTecho", Vector3(-ancho * 0.2, alto + 1.2, 0), Vector3(ancho * 0.3, 2.0, fondo * 0.4), m.gris_claro)
	if locales >= 0:
		var lado = [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0)][locales]
		var ancho_cara = ancho if locales < 2 else fondo
		var pos = Vector3(lado.x * (ancho * 0.5 + 0.05), 2.1, lado.z * (fondo * 0.5 + 0.05))
		var giro = [180.0, 0.0, -90.0, 90.0][locales]
		var mt = mat_uv(m.local[rnd.randi() % m.local.size()], Vector2(maxf(1.0, roundf(ancho_cara / 12.0)), 1.0), Color.WHITE, 0.8)
		lamina(g, "Locales", pos, Vector2(ancho_cara, 4.2), mt, Vector3(0, giro, 0))
		caja(g, "Alero", pos + lado * 0.6 + Vector3(0, 2.2, 0), Vector3(ancho_cara if locales < 2 else 1.2, 0.12, 1.2 if locales < 2 else ancho_cara), m.gris_claro, Vector3.ZERO, false)
	return g


# Fila de edificios a lo largo del eje x (de 'xa' a 'xb') a la distancia z. Cada edificio tiene ancho y alto al azar; el alto se redondea a múltiplos de 3 m (un piso).
func fila_x(padre, xa, xb, z, alto_min, alto_max, fondo, locales):
	var x = xa
	while x < xb:
		var w = rnd.randf_range(12.0, 22.0)
		edificio(padre, x + w * 0.5, z, w, roundf(rnd.randf_range(alto_min, alto_max) / 3.0) * 3.0, fondo, m.fach[rnd.randi() % m.fach.size()], locales)
		x += w + rnd.randf_range(0.0, 3.0)


# Igual que fila_x, pero a lo largo del eje z y a la distancia x.
func fila_z(padre, za, zb, x, alto_min, alto_max, fondo, locales):
	var z = za
	while z < zb:
		var d = rnd.randf_range(12.0, 22.0)
		edificio(padre, x, z + d * 0.5, fondo, roundf(rnd.randf_range(alto_min, alto_max) / 3.0) * 3.0, d, m.fach[rnd.randi() % m.fach.size()], locales)
		z += d + rnd.randf_range(0.0, 3.0)


# Cilindro grande, sin tapas y sin niebla, con una imagen de fondo (la ciudad lejana o los cerros) que se ve por dentro. Es el truco para tener horizonte sin modelar cientos de edificios.
func panorama(padre, nombre, imagen, radio, alto, y_centro, repetir_veces, tinte):
	var cm = CylinderMesh.new()
	cm.top_radius = radio
	cm.bottom_radius = radio
	cm.height = alto
	cm.radial_segments = 64
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	var pm = StandardMaterial3D.new()
	pm.albedo_texture = tex(T + imagen)
	pm.albedo_color = tinte
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	pm.disable_fog = true
	pm.uv1_scale = Vector3(repetir_veces, 1, 1)
	pm.texture_repeat = true
	return malla(padre, nombre, cm, pm, Vector3(0, y_centro, 0), Vector3.ZERO, false)


# Pone los dos panoramas: la ciudad lejana (radio 300 m) y los cerros (radio 420 m).
func construir_horizonte():
	var g = grupo(raiz, "Horizonte")
	panorama(g, "CiudadLejana", "panorama_ciudad", 300.0, 60.0, 26.0, 3.0, Color(0.70, 0.73, 0.77))
	panorama(g, "Cerros", "panorama_cerros", 420.0, 130.0, 40.0, 2.0, Color(0.62, 0.67, 0.72))
