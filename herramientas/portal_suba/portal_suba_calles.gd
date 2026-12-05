extends "res://herramientas/portal_suba/portal_suba_formas.gd"

# Calles y barrio del lado sur del Portal de Suba (lo que queda a la espalda del jugador).
# Se sacó del mapa de Google: la Avenida Calle 145 pasa en diagonal por el sur de la plaza (dos calzadas
# con separador verde) y la Avenida Ciudad de Cali baja hacia el suroccidente. Al otro lado de la Calle 145
# quedan Alpaso Plaza (el edificio azul grande) y casas; al occidente, el centro comercial Plaza Imperial.
#
# Reglas de este archivo:
#   - Ninguna imagen se dibuja por código: las fachadas y los logos son fotos reales de internet
#     (ver arenas/portal_suba/CREDITOS_IMAGENES.txt). Todo lo demás son colores lisos.
#   - Pocas piezas y pocos materiales: casas y carros son cajas que 'fusionar' junta por color.
#   - Usa su propio dado ('dado') para no cambiar los números al azar del resto de la arena.

const ANGULO_145 = 35.8                 # inclinación de la Calle 145 (grados, medida desde el eje x hacia +z)
const PUNTO_145 = Vector2(-43.0, 68.0)  # punto del eje de la avenida (entre sus dos calzadas)
const CALZADA_145 = 18.5                # distancia del eje al centro de cada calzada
const BORDE_145 = 24.0                  # distancia del eje al borde exterior de la calzada
const INICIO_CALI = Vector2(-130.0, 0.0) # la Av. Ciudad de Cali sale del cruce y baja hacia el suroccidente
const FIN_CALI = Vector2(-215.0, 215.0)

var dado = RandomNumberGenerator.new()


# ================================================================ geometría de las calles
# Punto del mundo (x, z) a 't' metros a lo largo del eje de la Calle 145 y a 'lado' metros hacia el sur (a la derecha del sentido +t).
func eje(t, lado):
	var a = deg_to_rad(ANGULO_145)
	return PUNTO_145 + Vector2(cos(a), sin(a)) * t + Vector2(-sin(a), cos(a)) * lado


# Igual, pero sobre el eje de la Av. Ciudad de Cali ('s' metros desde el cruce, 'lado' hacia la derecha de quien baja).
func eje_cali(s, lado):
	var e = (FIN_CALI - INICIO_CALI).normalized()
	return INICIO_CALI + e * s + Vector2(-e.y, e.x) * lado


func giro_cali():
	var e = (FIN_CALI - INICIO_CALI).normalized()
	return rad_to_deg(atan2(-e.y, e.x))


# Franja plana (caja baja) a lo largo de la Calle 145: de t0 a t1 y de lado0 a lado1. Su cara de arriba queda a 'techo'.
func franja_145(padre, nombre, t0, t1, lado0, lado1, techo, mat):
	var c = eje((t0 + t1) * 0.5, (lado0 + lado1) * 0.5)
	return caja(padre, nombre, Vector3(c.x, techo - 0.1, c.y), Vector3(t1 - t0, 0.2, lado1 - lado0), mat, Vector3(0, -ANGULO_145, 0), false)


func franja_cali(padre, nombre, s0, s1, lado0, lado1, techo, mat):
	var c = eje_cali((s0 + s1) * 0.5, (lado0 + lado1) * 0.5)
	return caja(padre, nombre, Vector3(c.x, techo - 0.1, c.y), Vector3(s1 - s0, 0.2, lado1 - lado0), mat, Vector3(0, giro_cali(), 0), false)


# Raya discontinua sobre el asfalto: rayitas de 3 m cada 9 m.
func rayas_145(padre, t0, t1, lado, mat):
	var t = t0
	while t < t1:
		var c = eje(t, lado)
		plano(padre, "Raya", Vector3(c.x, -0.05, c.y), Vector2(3.0, 0.15), mat, Vector3(0, -ANGULO_145, 0))
		t += 9.0


func rayas_cali(padre, s0, s1, lado, mat):
	var s = s0
	while s < s1:
		var c = eje_cali(s, lado)
		plano(padre, "Raya", Vector3(c.x, -0.05, c.y), Vector2(3.0, 0.15), mat, Vector3(0, giro_cali(), 0))
		s += 9.0


# ================================================================ materiales de esta parte
# Material para fotos recortadas (fachadas, logos): se ven aunque haya sombra y el fondo recortado queda transparente.
func mat_foto(nombre, emision):
	var mt = mat_uv(nombre, Vector2.ONE, Color.WHITE, 1.0)
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mt.alpha_scissor_threshold = 0.5
	mt.emission_enabled = true
	mt.emission_texture = tex(nombre)
	mt.emission_energy_multiplier = emision
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mt


func crear_materiales_calles():
	m.raya = mat_color(Color(0.90, 0.90, 0.86), 0.9)
	m.raya_amarilla = mat_color(Color(0.88, 0.70, 0.12), 0.9)
	m.anden_liso = mat_color(Color(0.62, 0.61, 0.58), 0.95)
	m.lote = mat_color(Color(0.38, 0.47, 0.25), 1.0)
	m.explanada = mat_color(Color(0.70, 0.69, 0.66), 0.9)
	m.foto_alpaso = mat_foto(V + "alpaso_fachada", 0.45)
	m.foto_imperial = mat_foto(V + "plaza_imperial_fachada", 0.45)
	m.logo_alpaso = mat_foto(V + "logo_alpaso", 0.8)
	m.logo_imperial = mat_foto(V + "logo_plaza_imperial", 0.8)
	m.casa = []
	for c in [Color(0.78, 0.70, 0.58), Color(0.70, 0.45, 0.35), Color(0.82, 0.78, 0.66), Color(0.60, 0.62, 0.66),
			Color(0.74, 0.55, 0.40), Color(0.68, 0.72, 0.62), Color(0.85, 0.82, 0.78), Color(0.55, 0.40, 0.35)]:
		m.casa.append(mat_color(c, 0.95))
	m.techo_casa = mat_color(Color(0.42, 0.40, 0.38), 0.95)
	m.cuerpo_oscuro = mat_color(Color(0.16, 0.18, 0.22), 0.4, 0.3)


# ================================================================ punto de entrada de esta parte
func construir_calles():
	crear_materiales_calles()
	dado.seed = 2145
	var g = grupo(raiz, "Calles")
	calle_145(g)
	avenida_cali(g)
	edificios_sur(g)
	barrio_sur(g)
	vehiculos(g)
	farolas_sur(g)


# Avenida Calle 145: separador verde en el medio, andén y lote verde al sur, rayas en las dos calzadas.
func calle_145(padre):
	var g = grupo(padre, "Calle145")
	# El separador verde del medio (el del plano ya tiene árboles; este lo prolonga)
	franja_145(g, "Separador", -260.0, 300.0, -CALZADA_145 + 5.0, CALZADA_145 - 5.0, 0.16, m.pasto)
	# Rayas de carril: tres carriles por calzada
	for lado in [-1, 1]:
		for dl in [-1.6, 1.6]:
			rayas_145(g, -250.0, 290.0, lado * CALZADA_145 + dl, m.raya)
	# Andén del costado sur, lote verde y explanada frente a Alpaso
	franja_145(g, "Anden", -250.0, 300.0, BORDE_145, BORDE_145 + 4.5, 0.12, m.anden_liso)
	franja_145(g, "Lote", -250.0, 300.0, BORDE_145 + 4.5, 42.0, 0.08, m.lote)
	franja_145(g, "Explanada", -42.0, 18.0, 42.0, 54.0, 0.09, m.explanada)


# Avenida Ciudad de Cali: baja desde el cruce en el suroccidente, con línea amarilla en el medio.
func avenida_cali(padre):
	var g = grupo(padre, "Cali")
	franja_cali(g, "LineaCentral", 35.0, 290.0, -0.15, 0.15, -0.04, m.raya_amarilla)
	for lado in [-5.5, 5.5]:
		rayas_cali(g, 35.0, 290.0, lado, m.raya)
	# Un andén de 4,5 m a cada lado de la calzada (que mide 28 m de ancho)
	franja_cali(g, "AndenDerecho", 40.0, 290.0, 14.0, 18.5, 0.12, m.anden_liso)
	franja_cali(g, "AndenIzquierdo", 40.0, 290.0, -18.5, -14.0, 0.12, m.anden_liso)


# Alpaso Plaza (cara que da a la avenida = foto real recortada), Plaza Imperial y el centro comercial blanco del occidente.
func edificios_sur(padre):
	var g = grupo(padre, "Edificios")
	# --- Alpaso Plaza: de frente a la Calle 145
	var p = eje(-14.0, 68.0)
	var a = grupo(g, "AlpasoPlaza", Vector3(p.x, 0, p.y), Vector3(0, -ANGULO_145, 0))
	# Detrás de la foto: la base baja y ancha y el núcleo alto y angosto, para no sobrar por los lados de la foto
	caja(a, "Base", Vector3(0, 8.0, 0), Vector3(40.0, 16.0, 28.0), m.cuerpo_oscuro)
	caja(a, "Nucleo", Vector3(0, 15.0, 2.0), Vector3(18.0, 30.0, 20.0), m.cuerpo_oscuro)
	# La foto es 1024 x 782: 44 m de ancho -> 33,6 m de alto. Mira hacia la avenida (-z local)
	lamina(a, "Fachada", Vector3(0, 16.8, -14.1), Vector2(44.0, 33.6), m.foto_alpaso, Vector3(0, 180, 0))
	letrero_azotea(a, "LogoAlpaso", Vector3(0, 0, -6.0), 30.0, 5.0, 14.0, m.logo_alpaso, 462.0 / 186.0)

	# --- Plaza Imperial: al occidente de la Av. Ciudad de Cali, mirando hacia el cruce (+x)
	var pi_ = grupo(g, "PlazaImperialCC", Vector3(-214.0, 0, 28.0), Vector3(0, -90, 0))
	# La foto es 1024 x 418: 52 m de ancho -> 21,2 m de alto
	caja(pi_, "Cuerpo", Vector3(0, 9.5, 0), Vector3(50.0, 19.0, 24.0), m.gris_claro)
	lamina(pi_, "Fachada", Vector3(0, 10.6, -12.1), Vector2(52.0, 21.2), m.foto_imperial, Vector3(0, 180, 0))
	letrero_azotea(pi_, "LogoImperial", Vector3(8.0, 0, -4.0), 19.0, 5.0, 15.0, m.logo_imperial, 263.0 / 88.0)

	# --- Centro comercial blanco (Sym Suba) detrás de Plaza Imperial
	caja(g, "CentroBlanco", Vector3(-226.0, 9.0, 92.0), Vector3(26.0, 18.0, 26.0), m.blanco)
	caja(g, "CentroBlancoTecho", Vector3(-226.0, 18.3, 92.0), Vector3(26.6, 0.6, 26.6), m.gris_medio, Vector3.ZERO, false)


# Logo sobre la azotea: el letrero va en dos postes (que arrancan en la azotea, a 'y_base') y mira hacia la avenida (-z local).
func letrero_azotea(padre, nombre, pos, y_base, alto_poste, ancho, mat, relacion):
	var alto = ancho / relacion
	var g = grupo(padre, nombre, Vector3(pos.x, y_base, pos.z))
	for dx in [-0.35, 0.35]:
		cilindro(g, "Poste", Vector3(dx * ancho, alto_poste * 0.5, 0), 0.12, 0.12, alto_poste, m.aluminio, Vector3.ZERO, 6, false)
	lamina(g, "Logo", Vector3(0, alto_poste + alto * 0.5, 0), Vector2(ancho, alto), mat, Vector3(0, 180, 0))


# ================================================================ casas
# Casa de 2 o 3 pisos: caja de color liso, techo plano y una franja oscura de ventanas hacia la calle (-z local).
func casa(padre, x, z, ancho, alto, fondo):
	var mc = m.casa[dado.randi() % m.casa.size()]
	caja(padre, "Casa", Vector3(x, alto * 0.5, z), Vector3(ancho, alto, fondo), mc)
	caja(padre, "Techo", Vector3(x, alto + 0.15, z), Vector3(ancho + 0.3, 0.3, fondo + 0.3), m.techo_casa, Vector3.ZERO, false)
	for piso in int(alto / 3.0):
		caja(padre, "Ventanas", Vector3(x, 1.7 + piso * 3.0, z - fondo * 0.5 - 0.03), Vector3(ancho * 0.7, 1.0, 0.06), m.vidrio_oscuro, Vector3.ZERO, false)


# Llena un rectángulo (a lo largo del eje de la Calle 145) con filas de casas separadas por calles de 5 m.
func filas_de_casas(padre, t0, t1, lado0, lado1):
	var lado = lado0
	while lado + 11.0 <= lado1:
		var fondo = dado.randf_range(11.0, 13.0)
		var t = t0
		while true:
			var ancho = dado.randf_range(7.0, 10.0)
			if t + ancho > t1:
				break
			casa(padre, t + ancho * 0.5, lado + fondo * 0.5, ancho, (2 + dado.randi() % 2) * 3.0, fondo)
			t += ancho + dado.randf_range(0.3, 1.2)
		lado += fondo + 5.0


func barrio_sur(padre):
	# Grupo girado como la Calle 145: x local = a lo largo de la avenida, z local = hacia el sur
	var g = grupo(padre, "Casas", Vector3(PUNTO_145.x, 0, PUNTO_145.y), Vector3(0, -ANGULO_145, 0))
	filas_de_casas(g, 24.0, 130.0, 58.0, 100.0)    # al lado de Alpaso, hacia el oriente
	filas_de_casas(g, -52.0, 130.0, 112.0, 190.0)  # detrás de Alpaso
	filas_de_casas(g, 150.0, 290.0, 40.0, 150.0)   # más lejos, hacia el suroriente
	# Casas del occidente, detrás de Plaza Imperial (ejes del mundo: x hacia el oriente, z hacia el sur)
	var o = grupo(padre, "CasasOccidente")
	var z = -40.0
	while z < 70.0:
		var ancho = dado.randf_range(7.0, 10.0)
		casa(o, -246.0, z + ancho * 0.5, 12.0, (2 + dado.randi() % 2) * 3.0, ancho)
		z += ancho + dado.randf_range(0.3, 1.2)


# ================================================================ carros (cajas de color liso, pocos)
func carro(padre, p, giro, color):
	var g = grupo(padre, "Carro", Vector3(p.x, 0, p.y), Vector3(0, giro, 0))
	var mc = mat_color(color, 0.35, 0.3)
	caja(g, "Bajos", Vector3(0, 0.3, 0), Vector3(4.2, 0.35, 1.7), m.caucho, Vector3.ZERO, false)
	caja(g, "Carroceria", Vector3(0, 0.85, 0), Vector3(4.4, 0.7, 1.8), mc, Vector3.ZERO, false)
	caja(g, "Cabina", Vector3(-0.2, 1.5, 0), Vector3(2.4, 0.62, 1.62), m.vidrio_carro, Vector3.ZERO, false)


# Bus de TransMilenio: rojo, con la franja de ventanas oscura.
func bus(padre, p, giro):
	var g = grupo(padre, "Bus", Vector3(p.x, 0, p.y), Vector3(0, giro, 0))
	caja(g, "Bajos", Vector3(0, 0.45, 0), Vector3(17.6, 0.5, 2.4), m.caucho, Vector3.ZERO, false)
	caja(g, "Cuerpo", Vector3(0, 1.85, 0), Vector3(18.0, 2.5, 2.6), m.rojo_tm, Vector3.ZERO, false)
	caja(g, "Ventanas", Vector3(0, 2.25, 0), Vector3(17.2, 0.9, 2.64), m.vidrio_oscuro, Vector3.ZERO, false)


func vehiculos(padre):
	var g = grupo(padre, "Vehiculos")
	var colores = m.pinturas
	# Calle 145: la calzada sur va hacia el suroriente (+t) y la norte hacia el noroccidente (-t)
	for lado in [-1, 1]:
		var giro = -ANGULO_145 if lado > 0 else 180.0 - ANGULO_145
		for i in 5:
			var t = -100.0 + i * 45.0 + dado.randf_range(-8.0, 8.0)
			var carril = [-3.2, 0.0, 3.2][dado.randi() % 3]
			carro(g, eje(t, lado * CALZADA_145 + carril), giro, colores[dado.randi() % colores.size()])
	bus(g, eje(-30.0, CALZADA_145 + 3.2), -ANGULO_145)
	bus(g, eje(55.0, -CALZADA_145 - 3.2), 180.0 - ANGULO_145)
	# Av. Ciudad de Cali: los que bajan van por el costado derecho, los que suben por el otro
	for s in [90.0, 150.0, 210.0]:
		carro(g, eje_cali(s, 4.5), giro_cali(), colores[dado.randi() % colores.size()])
		carro(g, eje_cali(s + 25.0, -4.5), giro_cali() + 180.0, colores[dado.randi() % colores.size()])


# Postes de alumbrado a lo largo del andén sur de la Calle 145 (con el brazo hacia la calle)
func farolas_sur(padre):
	var g = grupo(padre, "Farolas")
	var t = -120.0
	while t <= 140.0:
		var p = eje(t, BORDE_145 + 2.0)
		farola(g, Vector3(p.x, 0.12, p.y), 90.0 - ANGULO_145)
		t += 40.0
