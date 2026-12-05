extends "res://herramientas/portal_suba/portal_suba_materiales.gd"

# Árboles del Portal de Suba.
# Cada tipo de árbol (urapán, eucalipto, sauce, palma, arbusto) se dibuja UNA sola vez
# con tarjetas de hojas (cuadrados con textura recortada) y un tronco hecho de prismas.
# Luego se pone en muchos sitios con un MultiMesh: miles de árboles, un solo dibujo por tipo.

var repetidas = {}     # nombre del grupo -> tipo de malla y lista de posiciones
var mallas_arbol = {}  # tipo -> malla ya dibujada (para no repetir el trabajo)


# ================================================================ tronco y árboles
func tronco(st, p0, p1, r0, r1, lados = 8):
	var d = (p1 - p0).normalized()
	var a = d.cross(Vector3.FORWARD if absf(d.y) > 0.9 else Vector3.UP).normalized()
	var b = d.cross(a).normalized()
	var largo = (p1 - p0).length()
	for i in lados:
		var t0 = TAU * i / lados
		var t1 = TAU * (i + 1) / lados
		var n0 = a * cos(t0) + b * sin(t0)
		var n1 = a * cos(t1) + b * sin(t1)
		var q0 = p0 + n0 * r0
		var q1 = p0 + n1 * r0
		var q2 = p1 + n1 * r1
		var q3 = p1 + n0 * r1
		var nm = (n0 + n1).normalized()
		tri(st, q0, q1, q2, nm, Vector2(float(i) / lados, largo / 2.0), Vector2(float(i + 1) / lados, largo / 2.0), Vector2(float(i + 1) / lados, 0), n0, n1, n1)
		tri(st, q0, q2, q3, nm, Vector2(float(i) / lados, largo / 2.0), Vector2(float(i + 1) / lados, 0), Vector2(float(i) / lados, 0), n0, n1, n0)


# Dibuja UN árbol de cierto tipo (urapan, eucalipto, sauce, palma, arbusto): un tronco con ramas y muchas tarjetas de hojas repartidas sobre un elipsoide.
# Usa un dado propio con semilla = hash(tipo), así cada tipo sale siempre igual. El resultado se guarda en 'mallas_arbol'.
func malla_arbol(tipo):
	if mallas_arbol.has(tipo):
		return mallas_arbol[tipo]
	var r = RandomNumberGenerator.new()
	r.seed = hash(tipo)
	var mm = ArrayMesh.new()
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hojas = SurfaceTool.new()
	hojas.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat_tronco = m.corteza
	var mat_hojas = m.hojas_urapan
	if tipo == "urapan" or tipo == "eucalipto" or tipo == "sauce":
		var alto = {"urapan": 4.2, "eucalipto": 7.5, "sauce": 3.2}[tipo]
		var copa = {"urapan": Vector3(3.0, 2.3, 3.0), "eucalipto": Vector3(2.4, 4.0, 2.4), "sauce": Vector3(3.2, 2.6, 3.2)}[tipo]
		mat_hojas = {"urapan": m.hojas_urapan, "eucalipto": m.hojas_eucalipto, "sauce": m.hojas_sauce}[tipo]
		mat_tronco = m.corteza_clara if tipo == "eucalipto" else m.corteza
		# TRONCO: un prisma que empieza grueso abajo (0,24 m) y termina fino arriba (0,13 m).
		tronco(st, Vector3.ZERO, Vector3(0, alto, 0), 0.24 if tipo != "eucalipto" else 0.3, 0.13)
		var centro = Vector3(0, alto + copa.y * 0.55, 0)
		# ramas que salen hacia la copa
		for i in 5:
			var ang = TAU * i / 5.0 + r.randf_range(-0.3, 0.3)
			var desde = Vector3(0, alto * r.randf_range(0.65, 0.95), 0)
			var hasta = centro + Vector3(cos(ang) * copa.x * 0.55, r.randf_range(-0.4, 0.8), sin(ang) * copa.z * 0.55)
			tronco(st, desde, hasta, 0.09, 0.03, 5)
		# tarjetas de hojas sobre un elipsoide
		var n_tarjetas = {"urapan": 34, "eucalipto": 30, "sauce": 22}[tipo]
		# HOJAS: cada 'tarjeta' es un cuadrado con la textura recortada de hojas. Se reparten al azar
		# sobre un elipsoide (la copa), cada una girada a un lado distinto. Con ~30 tarjetas la copa se ve
		# llena y casi no cuesta triángulos.
		for i in n_tarjetas:
			var dir = Vector3(r.randf_range(-1, 1), r.randf_range(-0.6, 1), r.randf_range(-1, 1)).normalized()
			var p = centro + Vector3(dir.x * copa.x, dir.y * copa.y, dir.z * copa.z) * r.randf_range(0.45, 0.85)
			var base_u = Vector3(r.randf_range(-1, 1), r.randf_range(-0.3, 0.3), r.randf_range(-1, 1)).normalized()
			var base_v = dir.cross(base_u).normalized()
			if base_v.length() < 0.1:
				base_v = Vector3.UP
			var tam = r.randf_range(2.2, 3.2) if tipo != "eucalipto" else r.randf_range(2.0, 2.8)
			cuad(hojas, p - base_u * tam * 0.5 - base_v * tam * 0.5, p + base_u * tam * 0.5 - base_v * tam * 0.5,
				p + base_u * tam * 0.5 + base_v * tam * 0.5, p - base_u * tam * 0.5 + base_v * tam * 0.5, dir)
		if tipo == "sauce":
			# cortinas de hojas que cuelgan
			for i in 14:
				var ang = TAU * i / 14.0
				var p = centro + Vector3(cos(ang) * copa.x * 0.8, -1.2, sin(ang) * copa.z * 0.8)
				var lateral = Vector3(-sin(ang), 0, cos(ang))
				var afuera = Vector3(cos(ang), 0, sin(ang))
				cuad(hojas, p - lateral * 1.0 - Vector3(0, 1.6, 0), p + lateral * 1.0 - Vector3(0, 1.6, 0), p + lateral * 1.0 + Vector3(0, 1.6, 0), p - lateral * 1.0 + Vector3(0, 1.6, 0), afuera)
	elif tipo == "palma":
		mat_tronco = m.palma_tronco
		mat_hojas = m.palma_hoja
		var alto = 4.6
		tronco(st, Vector3.ZERO, Vector3(0, alto * 0.5, 0), 0.5, 0.42, 12)
		tronco(st, Vector3(0, alto * 0.5, 0), Vector3(0, alto, 0), 0.42, 0.46, 12)
		var tope = Vector3(0, alto + 0.2, 0)
		for i in 26:
			var ang = TAU * i / 26.0 + r.randf_range(-0.1, 0.1)
			var sube = r.randf_range(0.2, 0.9)
			var dir = Vector3(cos(ang), 0, sin(ang))
			var lateral = Vector3(-sin(ang), 0, cos(ang))
			var largo = r.randf_range(3.2, 4.2)
			var ancho = 0.85
			var pasos = 4
			var prev = tope
			for k in pasos:
				var t1 = float(k + 1) / pasos
				var p1 = tope + dir * largo * t1 + Vector3(0, sube * largo * t1 - 1.6 * t1 * t1 * largo * 0.45, 0)
				var n = (p1 - prev).cross(lateral).normalized()
				if n.y < 0:
					n = -n
				var w0 = ancho * (1.0 - 0.6 * float(k) / pasos)
				var w1 = ancho * (1.0 - 0.6 * t1)
				cuad(hojas, prev - lateral * w0, prev + lateral * w0, p1 + lateral * w1, p1 - lateral * w1, n,
					Vector2(0, float(k) / pasos), Vector2(1, float(k) / pasos), Vector2(1, t1), Vector2(0, t1))
				prev = p1
	elif tipo == "arbusto":
		mat_hojas = m.hojas_urapan
		for i in 9:
			var dir = Vector3(r.randf_range(-1, 1), r.randf_range(0.0, 1), r.randf_range(-1, 1)).normalized()
			var p = Vector3(0, 0.6, 0) + dir * 0.45
			var bu = Vector3(r.randf_range(-1, 1), 0, r.randf_range(-1, 1)).normalized()
			var bv = dir.cross(bu).normalized()
			cuad(hojas, p - bu * 0.75 - bv * 0.75, p + bu * 0.75 - bv * 0.75, p + bu * 0.75 + bv * 0.75, p - bu * 0.75 + bv * 0.75, dir)
		tronco(st, Vector3.ZERO, Vector3(0, 0.4, 0), 0.05, 0.03, 5)
	cerrar(st, mat_tronco, mm)
	cerrar(hojas, mat_hojas, mm)
	mallas_arbol[tipo] = mm
	return mm


# Pide un árbol en la posición 'pos' con un giro y un tamaño un poco al azar (para que no se vean clonados). No lo crea todavía: lo anota en la lista de repeticiones junto con su sombra.
func arbol(pos, tipo = "urapan", escala = 1.0):
	var t = Transform3D(Basis(Vector3.UP, rnd.randf_range(0, TAU)).scaled(Vector3.ONE * escala * rnd.randf_range(0.88, 1.12)), pos)
	repetir("Arboles_" + tipo, tipo, t)
	if tipo != "arbusto":
		var s = 6.0 * escala if tipo != "palma" else 5.0 * escala
		repetir("SombrasArboles", "sombra", Transform3D(Basis.from_scale(Vector3(s, 1, s)), pos + Vector3(0, 0.025, 0)))


# Anota una copia (una posición y escala) en la lista 'nombre'. Todas las copias de un mismo tipo se dibujan luego juntas.
func repetir(nombre, tipo, t):
	if not repetidas.has(nombre):
		repetidas[nombre] = {"tipo": tipo, "copias": []}
	repetidas[nombre].copias.append(t)


# Convierte cada lista de copias en un MultiMeshInstance3D: la tarjeta le dice a la GPU 'dibuja esta malla N veces en estas posiciones'. Por eso cientos de árboles cuestan casi como uno solo.
func crear_repetidas(padre):
	for nombre in repetidas:
		var r = repetidas[nombre]
		var malla_base = null
		var sombra = true
		if r.tipo == "sombra":
			malla_base = PlaneMesh.new()
			malla_base.size = Vector2(1, 1)
			malla_base.material = m.sombra
			sombra = false
		else:
			malla_base = malla_arbol(r.tipo)
		var mmesh = MultiMesh.new()
		# MultiMesh: una sola malla + una lista de posiciones. 'instance_count' es cuántas copias;
		# set_instance_transform guarda dónde va cada una.
		mmesh.transform_format = MultiMesh.TRANSFORM_3D
		mmesh.mesh = malla_base
		mmesh.instance_count = r.copias.size()
		for i in r.copias.size():
			mmesh.set_instance_transform(i, r.copias[i])
		var mmi = MultiMeshInstance3D.new()
		mmi.multimesh = mmesh
		if not sombra:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nodo(padre, mmi, nombre)
