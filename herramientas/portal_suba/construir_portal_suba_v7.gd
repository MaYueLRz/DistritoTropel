extends SceneTree

# Constructor de la arena Portal de Suba, versión 4 (herramienta, no va en el repo del juego).
# Uso: godot --path . -s res://construir_portal_suba.gd
# (sin --headless: los árboles usan MultiMesh y sus copias solo se guardan con el render encendido)
# Guarda res://arenas/portal_suba.tscn
#
# Plano según Street View y las fotos de Maps (la cámara de pelea arranca mirando hacia -z):
#   -z (adelante, a 16 m): una sola línea de fachadas. A la izquierda el SuperCADE (bloque gris
#       con la franja azul y grafitis abajo) y a la derecha el acceso al Portal (vidrio, columnas
#       rojas y cubierta curva). Detrás solo asoman las cubiertas de las plataformas.
#   +x (derecha): Calle 145 / Avenida Suba con taxis, carros, buses azules del SITP.
#   +z (atrás): Avenida Ciudad de Cali. El cruce con 4 semáforos queda atrás a la derecha
#       y en la esquina de enfrente está Alpaso Plaza.
#   -x (izquierda): parqueadero y Plaza Imperial.
#   La troncal de TransMilenio va una calle más atrás del portal: desde la plaza no se ve.

const T = "res://arenas/portal_suba/"
const V = "res://arenas/portal_suba/v4/"
const G = "res://arenas/portal_suba/gente/"

const FACHADA_Z = -16.0
const CADE_X0 = -48.0
const CADE_X1 = -6.0
const PORTAL_X0 = -6.0
const PORTAL_X1 = 24.0
# Calle 145 (Avenida Suba): corre en z
const SUBA_X = 40.0
const SUBA_MIN = 30.0
const SUBA_MAX = 50.0
# Avenida Ciudad de Cali: corre en x
const CALI_Z = 44.0
const CALI_MIN = 33.0
const CALI_MAX = 55.0
const ANDEN = 4.0
const LARGO = 260.0
const LIMITE_TRAFICO = 170.0
const RADIO_PELEA = 10.6

var raiz
var rnd = RandomNumberGenerator.new()
var m = {}
var semaforos = {}
var cache_colores = {}
var cache_tex = {}
var mallas_compartidas = {}
var repetidas = {}
var mallas_arbol = {}
var vehiculos = {}


# ================================================================ materiales
func tex(ruta):
	if cache_tex.has(ruta):
		return cache_tex[ruta]
	var t = null
	for ext in [".jpg", ".png"]:
		if ResourceLoader.exists(ruta + ext):
			t = load(ruta + ext)
			break
	if t == null:
		push_error("falta la textura " + ruta)
	cache_tex[ruta] = t
	return t


# Textura repetida en el mundo (las piezas vecinas quedan alineadas). metros puede ser número o Vector3.
func mat_mundo(nombre, metros, color = Color.WHITE, rugosidad = 0.9, normal = "", fuerza_normal = 1.0):
	var mt = StandardMaterial3D.new()
	mt.albedo_texture = tex(nombre)
	mt.albedo_color = color
	mt.roughness = rugosidad
	mt.uv1_triplanar = true
	mt.uv1_world_triplanar = true
	var e = metros if metros is Vector3 else Vector3(metros, metros, metros)
	mt.uv1_scale = Vector3(1.0 / e.x, 1.0 / e.y, 1.0 / e.z)
	mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if normal != "":
		mt.normal_enabled = true
		mt.normal_texture = tex(normal)
		mt.normal_scale = fuerza_normal
	return mt


# Textura pegada a la malla (cuadros, letreros): escala en veces que se repite
func mat_uv(nombre, repetir = Vector2.ONE, color = Color.WHITE, rugosidad = 0.85):
	var mt = StandardMaterial3D.new()
	mt.albedo_texture = tex(nombre)
	mt.albedo_color = color
	mt.roughness = rugosidad
	mt.uv1_scale = Vector3(repetir.x, repetir.y, 1.0)
	mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mt


func mat_recorte(nombre, color = Color.WHITE, doble = true):
	var mt = mat_uv(nombre, Vector2.ONE, color, 0.9)
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mt.alpha_scissor_threshold = 0.45
	if doble:
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mt


func mat_transparente(nombre, repetir = Vector2.ONE, color = Color.WHITE):
	var mt = mat_uv(nombre, repetir, color, 0.9)
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mt


func mat_color(color, rugosidad = 0.8, metal = 0.0):
	var clave = str(color) + "/" + str(rugosidad) + "/" + str(metal)
	if cache_colores.has(clave):
		return cache_colores[clave]
	var mt = StandardMaterial3D.new()
	cache_colores[clave] = mt
	mt.albedo_color = color
	mt.roughness = rugosidad
	mt.metallic = metal
	if color.a < 1.0:
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mt


func mat_luz(color, energia = 1.5):
	var mt = StandardMaterial3D.new()
	mt.albedo_color = color
	mt.emission_enabled = true
	mt.emission = color
	mt.emission_energy_multiplier = energia
	return mt


func mat_letrero(nombre, brillo = 0.15, transparente = false):
	var mt = mat_uv(nombre, Vector2.ONE, Color.WHITE, 0.55)
	mt.emission_enabled = true
	mt.emission_texture = tex(nombre)
	mt.emission_energy_multiplier = brillo
	if transparente:
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mt.alpha_scissor_threshold = 0.5
	return mt


func crear_materiales():
	m.adoquin = mat_mundo(V + "adoquin_arcilla", 4.0, Color(0.92, 0.9, 0.9), 0.88, V + "adoquin_arcilla_n", 0.8)
	m.adoquin.roughness_texture = tex(V + "adoquin_arcilla_r")
	m.adoquin_gris = mat_mundo(V + "adoquin_gris", 4.0, Color(0.95, 0.95, 0.95), 0.9, V + "adoquin_gris_n", 0.7)
	m.anden = mat_mundo(V + "adoquin_gris", 3.0, Color(1.02, 1.0, 0.97), 0.9, V + "adoquin_gris_n", 0.5)
	m.asfalto = mat_mundo(V + "asfalto", 8.0, Color(0.95, 0.95, 0.97), 0.92, V + "asfalto_n", 0.6)
	m.pasto = mat_mundo(V + "pasto", 4.0, Color(0.95, 0.97, 0.92), 1.0)
	m.panel_cade = mat_mundo(V + "concreto_paneles", 6.0, Color(0.98, 0.98, 0.98), 0.85, V + "concreto_paneles_n", 0.6)
	m.concreto = mat_mundo(V + "concreto_paneles", 6.0, Color(1.05, 1.04, 1.0), 0.9)
	m.vidrio_cortina = mat_mundo(V + "vidrio_cortina", 6.4, Color.WHITE, 0.12)
	m.vidrio_cortina.metallic = 0.35
	m.lamina = mat_mundo(V + "lamina_ondulada", 2.0, Color(0.86, 0.88, 0.9), 0.45, V + "lamina_ondulada_n", 0.8)
	m.lamina.metallic = 0.5
	m.lamina_azul = mat_mundo(V + "lamina_ondulada", 2.0, Color(0.42, 0.58, 0.78), 0.45, V + "lamina_ondulada_n", 0.8)
	m.lamina_azul.metallic = 0.4
	m.alpaso = mat_mundo(V + "alpaso_paneles", 8.0, Color(1, 1, 1), 0.45)
	m.alpaso.metallic = 0.45
	m.imperial = mat_mundo(V + "imperial_baldosa", 7.2, Color.WHITE, 0.7)
	m.fach = []
	for i in 3:
		m.fach.append(mat_mundo(V + "fachada_res_" + str(i), Vector3(7.0, 12.0, 7.0), Color.WHITE, 0.92))
	m.mural = mat_uv(V + "mural_flores", Vector2.ONE, Color(0.95, 0.95, 0.95), 0.9)
	m.grafiti = mat_transparente(V + "grafiti_zocalo", Vector2(2, 1))
	m.grafiti_corto = mat_transparente(V + "grafiti_zocalo", Vector2(1, 1))
	m.pilon = mat_uv(T + "pilon_portal", Vector2.ONE, Color.WHITE, 0.6)
	m.cubo_t = mat_letrero(V + "cubo_t", 0.2)
	m.cebra = mat_transparente(T + "cebra")
	m.linea = mat_transparente(T + "linea_discontinua", Vector2(LARGO * 2.0 / 6.0, 1))
	m.guia = mat_uv(T + "guia_tactil", Vector2(40, 1), Color(0.95, 0.85, 0.5))
	m.sombra = mat_transparente(T + "sombra")
	m.sombra.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.tapa = mat_uv(V + "tapa", Vector2.ONE, Color.WHITE, 0.7)
	m.afiches = mat_uv(V + "afiches", Vector2(1, 1), Color(0.95, 0.95, 0.95), 0.9)
	m.frutas = mat_uv(V + "frutas", Vector2.ONE, Color.WHITE, 0.8)
	m.lona = mat_uv(V + "lona", Vector2.ONE, Color(0.97, 0.97, 0.97), 0.9)
	m.sombrillas = [mat_uv(V + "sombrilla_roja"), mat_uv(V + "sombrilla_azul"), mat_uv(V + "sombrilla_verde")]
	# Hojas: recorte con transparencia, sin cara trasera apagada
	m.hojas_urapan = mat_recorte(V + "hojas_urapan")
	m.hojas_eucalipto = mat_recorte(V + "hojas_eucalipto")
	m.hojas_sauce = mat_recorte(V + "hojas_sauce")
	m.palma_hoja = mat_recorte(V + "palma_hoja")
	for k in ["hojas_urapan", "hojas_eucalipto", "hojas_sauce", "palma_hoja"]:
		m[k].backlight_enabled = true
		m[k].backlight = Color(0.18, 0.24, 0.12)
	m.corteza = mat_uv(V + "corteza", Vector2(2, 1), Color.WHITE, 1.0)
	m.corteza_clara = mat_uv(V + "corteza_clara", Vector2(2, 1), Color.WHITE, 1.0)
	m.palma_tronco = mat_uv(V + "palma_tronco", Vector2(1, 2), Color.WHITE, 1.0)
	# Vehículos
	m.llanta = mat_recorte(V + "llanta", Color.WHITE, false)
	m.carro_frente = mat_recorte(V + "carro_frente_atras", Color.WHITE, false)
	m.carro_frente.uv1_scale = Vector3(0.5, 1.0, 1.0)
	m.carro_atras = mat_recorte(V + "carro_frente_atras", Color.WHITE, false)
	m.carro_atras.uv1_scale = Vector3(0.5, 1.0, 1.0)
	m.carro_atras.uv1_offset = Vector3(0.5, 0, 0)
	m.bus_frente = mat_uv(V + "bus_sitp_frente", Vector2.ONE, Color.WHITE, 0.35)
	m.bus_lado = [mat_uv(V + "bus_sitp_lado_a", Vector2.ONE, Color.WHITE, 0.35), mat_uv(V + "bus_sitp_lado_b", Vector2.ONE, Color.WHITE, 0.35)]
	m.taxi_lado = [mat_uv(V + "taxi_lado_a", Vector2.ONE, Color.WHITE, 0.3), mat_uv(V + "taxi_lado_b", Vector2.ONE, Color.WHITE, 0.3)]
	for k in [m.taxi_lado[0], m.taxi_lado[1], m.bus_lado[0], m.bus_lado[1]]:
		k.metallic = 0.25
	m.pinturas = [Color(0.80, 0.80, 0.82), Color(0.13, 0.13, 0.14), Color(0.34, 0.36, 0.40), Color(0.56, 0.10, 0.12),
		Color(0.17, 0.26, 0.46), Color(0.66, 0.66, 0.62), Color(0.92, 0.92, 0.90), Color(0.40, 0.42, 0.30)]
	m.carro_lado = {}
	m.carro_borde = {}
	for c in m.pinturas:
		var a = mat_uv(V + "carro_lado_a", Vector2.ONE, c, 0.3)
		var b = mat_uv(V + "carro_lado_b", Vector2.ONE, c, 0.3)
		a.metallic = 0.35
		b.metallic = 0.35
		m.carro_lado[c] = [a, b]
		m.carro_borde[c] = mat_color(c * 0.97, 0.3, 0.35)
	m.amarillo_taxi = mat_color(Color(0.93, 0.76, 0.10), 0.3, 0.25)
	m.azul_bus = mat_color(Color(0.13, 0.34, 0.63), 0.35, 0.25)
	# Colores lisos
	m.vidrio_carro = mat_color(Color(0.10, 0.12, 0.15), 0.08, 0.6)
	m.vidrio_oscuro = mat_color(Color(0.10, 0.13, 0.16), 0.1, 0.5)
	m.vidrio_claro = mat_color(Color(0.55, 0.62, 0.68, 0.45), 0.06, 0.3)
	m.negro = mat_color(Color(0.06, 0.06, 0.07), 0.85)
	m.caucho = mat_color(Color(0.08, 0.08, 0.09), 0.95)
	m.blanco = mat_color(Color(0.92, 0.92, 0.90), 0.75)
	m.blanco_metal = mat_color(Color(0.88, 0.89, 0.90), 0.4, 0.3)
	m.gris_claro = mat_color(Color(0.72, 0.72, 0.70), 0.85)
	m.gris_medio = mat_color(Color(0.48, 0.49, 0.50), 0.8)
	m.aluminio = mat_color(Color(0.62, 0.64, 0.66), 0.35, 0.8)
	m.marco = mat_color(Color(0.22, 0.23, 0.25), 0.45, 0.6)
	m.rojo_columna = mat_color(Color(0.70, 0.16, 0.12), 0.5, 0.2)
	m.rojo_tm = mat_color(Color(0.73, 0.10, 0.13), 0.45, 0.2)
	m.azul_cade = mat_color(Color(0.09, 0.38, 0.66), 0.5, 0.1)
	m.azul_imperial = mat_color(Color(0.13, 0.30, 0.62), 0.5, 0.2)
	m.interior = mat_color(Color(0.20, 0.21, 0.23), 0.9)
	m.piso_interior = mat_color(Color(0.62, 0.61, 0.58), 0.4)
	m.amarillo_muro = mat_color(Color(0.86, 0.68, 0.22), 0.8)
	m.lampara = mat_luz(Color(1.0, 0.97, 0.88), 0.5)
	m.faro = mat_luz(Color(1.0, 0.96, 0.85), 1.6)
	m.stop = mat_luz(Color(0.95, 0.05, 0.05), 1.2)
	m.sardinel = mat_mundo(V + "concreto_paneles", 3.0, Color(1.12, 1.1, 1.06), 0.9)
	m.metal = mat_color(Color(0.38, 0.40, 0.42), 0.45, 0.7)
	m.verde_reja = mat_color(Color(0.14, 0.30, 0.20), 0.6, 0.4)
	m.madera = mat_color(Color(0.42, 0.28, 0.17), 0.85)
	m.poste_concreto = mat_mundo(V + "concreto_paneles", 2.0, Color(1.0, 0.98, 0.94), 0.95)
	m.cable = mat_color(Color(0.05, 0.05, 0.06), 1.0)
	m.tanque = mat_color(Color(0.16, 0.26, 0.52), 0.6)
	m.tanque_negro = mat_color(Color(0.10, 0.10, 0.12), 0.7)
	m.parapeto = mat_color(Color(0.55, 0.52, 0.48), 0.95)
	m.bandera = [mat_color(Color(0.95, 0.80, 0.10), 0.9), mat_color(Color(0.05, 0.22, 0.58), 0.9), mat_color(Color(0.76, 0.10, 0.14), 0.9)]
	m.caneca = mat_color(Color(0.16, 0.42, 0.26), 0.6, 0.2)
	m.hidrante = mat_color(Color(0.90, 0.72, 0.10), 0.6, 0.2)
	m.ruta_colores = [m.rojo_tm, mat_color(Color(0.13, 0.36, 0.66)), mat_color(Color(0.92, 0.70, 0.12)), mat_color(Color(0.20, 0.55, 0.30))]
	m.carpa_azul = mat_color(Color(0.20, 0.36, 0.62), 0.8)
	m.local = []
	for k in range(1, 5):
		m.local.append(T + "local_" + str(k))


# ================================================================ ayudas para armar nodos
func nodo(padre, n, nombre, pos = Vector3.ZERO, rot = Vector3.ZERO):
	n.name = nombre
	padre.add_child(n, true)
	n.owner = raiz
	n.position = pos
	n.rotation_degrees = rot
	return n


func malla(padre, nombre, mesh, mat, pos, rot = Vector3.ZERO, sombra = true):
	var mi = MeshInstance3D.new()
	if mat != null:
		mesh.material = mat
	mi.mesh = mesh
	if not sombra:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return nodo(padre, mi, nombre, pos, rot)


func malla_lista(padre, nombre, mesh, pos = Vector3.ZERO, rot = Vector3.ZERO, sombra = true):
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	if not sombra:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return nodo(padre, mi, nombre, pos, rot)


func caja(padre, nombre, pos, tam, mat, rot = Vector3.ZERO, sombra = true):
	var bm = BoxMesh.new()
	bm.size = tam
	return malla(padre, nombre, bm, mat, pos, rot, sombra)


func bloque(padre, nombre, desde, hasta, mat, sombra = true):
	return caja(padre, nombre, (desde + hasta) * 0.5, (hasta - desde).abs(), mat, Vector3.ZERO, sombra)


func lamina(padre, nombre, pos, tam, mat, rot = Vector3.ZERO, sombra = false):
	var q = QuadMesh.new()
	q.size = tam
	return malla(padre, nombre, q, mat, pos, rot, sombra)


func plano(padre, nombre, pos, tam, mat, rot = Vector3.ZERO, sombra = false):
	var p = PlaneMesh.new()
	p.size = tam
	return malla(padre, nombre, p, mat, pos, rot, sombra)


func piso(padre, nombre, x0, x1, z0, z1, y, mat):
	return plano(padre, nombre, Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5), Vector2(absf(x1 - x0), absf(z1 - z0)), mat)


func cilindro(padre, nombre, pos, r_arriba, r_abajo, alto, mat, rot = Vector3.ZERO, lados = 10, sombra = true):
	var c = CylinderMesh.new()
	c.top_radius = r_arriba
	c.bottom_radius = r_abajo
	c.height = alto
	c.radial_segments = lados
	c.rings = 1
	return malla(padre, nombre, c, mat, pos, rot, sombra)


func esfera(padre, nombre, pos, radio, mat, achatar = 1.0, sombra = true):
	var s = SphereMesh.new()
	s.radius = radio
	s.height = radio * 2.0 * achatar
	s.radial_segments = 12
	s.rings = 6
	return malla(padre, nombre, s, mat, pos, Vector3.ZERO, sombra)


func grupo(padre, nombre, pos = Vector3.ZERO, rot = Vector3.ZERO):
	return nodo(padre, Node3D.new(), nombre, pos, rot)


func sombra_blob(padre, pos, tx, tz):
	plano(padre, "Sombra", pos, Vector2(tx, tz), m.sombra)


# ================================================================ mallas hechas a mano
# Agrega un triángulo con la cara hacia 'n' (Godot dibuja la cara de adelante en sentido horario)
func tri(st, a, b, c, n, ua, ub, uc, na = null, nb = null, nc = null):
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t = b
		b = c
		c = t
		var tu = ub
		ub = uc
		uc = tu
		var tn = nb
		nb = nc
		nc = tn
	for p in [[a, ua, na], [b, ub, nb], [c, uc, nc]]:
		st.set_normal(n if p[2] == null else p[2])
		st.set_uv(p[1])
		st.add_vertex(p[0])


func cuad(st, a, b, c, d, n, ua = Vector2(0, 1), ub = Vector2(1, 1), uc = Vector2(1, 0), ud = Vector2(0, 0)):
	tri(st, a, b, c, n, ua, ub, uc)
	tri(st, a, c, d, n, ua, uc, ud)


func cerrar(st, mat, malla_base = null):
	st.generate_tangents()
	var mm = st.commit(malla_base)
	mm.surface_set_material(mm.get_surface_count() - 1, mat)
	return mm


# Perfil 2D (x, y) en sentido antihorario, extruido en z con ancho 'ancho'.
# Las dos caras usan 'lados' [mat +z, mat -z] con u = x a lo largo del rectángulo 'marco' y v de arriba a abajo.
# 'bordes' dice qué material lleva cada borde (índice -> material, null = no se dibuja); los demás usan 'borde'.
func extruir(perfil, ancho, lados, borde, marco, bordes = {}):
	var mm = ArrayMesh.new()
	var w = ancho * 0.5
	var idx = Geometry2D.triangulate_polygon(perfil)
	for s in [1.0, -1.0]:
		var st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n = Vector3(0, 0, s)
		for k in range(0, idx.size(), 3):
			var pts = []
			var uvs = []
			for j in 3:
				var p = perfil[idx[k + j]]
				pts.append(Vector3(p.x, p.y, w * s))
				var u = (p.x - marco.position.x) / marco.size.x
				uvs.append(Vector2(u if s > 0 else 1.0 - u, 1.0 - (p.y - marco.position.y) / marco.size.y))
			tri(st, pts[0], pts[1], pts[2], n, uvs[0], uvs[1], uvs[2])
		cerrar(st, lados[0] if s > 0 else lados[1], mm)
	# bordes agrupados por material
	var por_mat = {}
	for i in perfil.size():
		var mat = bordes[i] if bordes.has(i) else borde
		if mat == null:
			continue
		if not por_mat.has(mat):
			por_mat[mat] = []
		por_mat[mat].append(i)
	for mat in por_mat:
		var st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in por_mat[mat]:
			var p0 = perfil[i]
			var p1 = perfil[(i + 1) % perfil.size()]
			var d = (p1 - p0).normalized()
			var n = Vector3(d.y, -d.x, 0.0)
			cuad(st, Vector3(p0.x, p0.y, w), Vector3(p1.x, p1.y, w), Vector3(p1.x, p1.y, -w), Vector3(p0.x, p0.y, -w), n)
		cerrar(st, mat, mm)
	return mm


# Anillo plano (para el círculo de la plaza); u, v con la posición en el mundo
func anillo(r0, r1, segmentos, mat, escala_uv = 4.0):
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segmentos:
		var a0 = TAU * i / segmentos
		var a1 = TAU * (i + 1) / segmentos
		var p = [Vector3(cos(a0) * r0, 0, sin(a0) * r0), Vector3(cos(a1) * r0, 0, sin(a1) * r0),
			Vector3(cos(a1) * r1, 0, sin(a1) * r1), Vector3(cos(a0) * r1, 0, sin(a0) * r1)]
		var u = []
		for q in p:
			u.append(Vector2(q.x, q.z) / escala_uv)
		cuad(st, p[0], p[1], p[2], p[3], Vector3.UP, u[0], u[1], u[2], u[3])
	return cerrar(st, mat)


# Cubierta curva (bóveda): arco en el plano zy extruido a lo largo de x
func boveda(x0, x1, z0, z1, y_borde, flecha, espesor, mat_arriba, mat_abajo, mat_canto, pasos = 14):
	var mm = ArrayMesh.new()
	var puntos = []
	for i in pasos + 1:
		var t = float(i) / pasos
		puntos.append(Vector2(lerpf(z0, z1, t), y_borde + flecha * sin(PI * t)))
	for cara in [[mat_arriba, 0.0, 1.0], [mat_abajo, -espesor, -1.0]]:
		var st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var largo = 0.0
		for i in pasos:
			var p0 = puntos[i]
			var p1 = puntos[i + 1]
			var d = (p1 - p0)
			var n = Vector3(0, d.x, -d.y).normalized() * cara[2]
			var y0 = p0.y + cara[1]
			var y1 = p1.y + cara[1]
			var l1 = largo + d.length()
			cuad(st, Vector3(x0, y0, p0.x), Vector3(x1, y0, p0.x), Vector3(x1, y1, p1.x), Vector3(x0, y1, p1.x), n,
				Vector2(0, largo / 2.0), Vector2((x1 - x0) / 2.0, largo / 2.0), Vector2((x1 - x0) / 2.0, l1 / 2.0), Vector2(0, l1 / 2.0))
			largo = l1
		var mt = cara[0]
		cerrar(st, mt, mm)
	# cantos de los dos extremos y del frente
	var st2 = SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pasos:
		var p0 = puntos[i]
		var p1 = puntos[i + 1]
		for x in [x0, x1]:
			var n = Vector3(-1 if x == x0 else 1, 0, 0)
			cuad(st2, Vector3(x, p0.y, p0.x), Vector3(x, p1.y, p1.x), Vector3(x, p1.y - espesor, p1.x), Vector3(x, p0.y - espesor, p0.x), n)
	for k in [0, pasos]:
		var p = puntos[k]
		var n = Vector3(0, 0, -1 if k == 0 else 1)
		cuad(st2, Vector3(x0, p.y, p.x), Vector3(x1, p.y, p.x), Vector3(x1, p.y - espesor, p.x), Vector3(x0, p.y - espesor, p.x), n)
	cerrar(st2, mat_canto, mm)
	return mm




# ================================================================ plano trazado de la foto satelital
var ladrillo = []
var verdes = []
var cupula = []
var arboles_plano = []


func pts2(p):
	var r = PackedVector2Array()
	for q in p:
		r.append(Vector2(q[0], q[1]))
	return r


func cargar_plano():
	var f = FileAccess.open("res://herramientas/portal_suba/plano_v7.json", FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	for b in d.brick:
		ladrillo.append(pts2(b))
	for v in d.green:
		verdes.append(pts2(v))
	for c in d.dome:
		cupula.append(pts2(c))
	arboles_plano = d.trees


func area_firmada(pts):
	var a = 0.0
	for i in pts.size():
		var p = pts[i]
		var q = pts[(i + 1) % pts.size()]
		a += p.x * q.y - q.x * p.y
	return a * 0.5


# Tapa horizontal de un polígono (x, z) a la altura y
func tapa_poligono(padre, nombre, pts, y, mat, sombra = false):
	var idx = Geometry2D.triangulate_polygon(pts)
	if idx.is_empty():
		push_warning("no pude triangular " + nombre)
		return null
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, idx.size(), 3):
		var a = pts[idx[i]]
		var b = pts[idx[i + 1]]
		var c = pts[idx[i + 2]]
		tri(st, Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(c.x, y, c.y), Vector3.UP, a * 0.25, b * 0.25, c * 0.25)
	return malla_lista(padre, nombre, cerrar(st, mat), Vector3.ZERO, Vector3.ZERO, sombra)


# Paredes verticales alrededor de un polígono, de y0 a y1
func paredes_poligono(padre, nombre, pts, y0, y1, mat, sombra = true):
	var sentido = 1.0 if area_firmada(pts) > 0.0 else -1.0
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var largo_acum = 0.0
	for i in pts.size():
		var a = pts[i]
		var b = pts[(i + 1) % pts.size()]
		var e = b - a
		if e.length() < 0.01:
			continue
		var n2 = Vector2(e.y, -e.x).normalized() * sentido
		var n = Vector3(n2.x, 0, n2.y)
		var u0 = largo_acum / 4.0
		var u1 = (largo_acum + e.length()) / 4.0
		cuad(st, Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y), n,
			Vector2(u0, (y1 - y0) / 4.0), Vector2(u1, (y1 - y0) / 4.0), Vector2(u1, 0), Vector2(u0, 0))
		largo_acum += e.length()
	return malla_lista(padre, nombre, cerrar(st, mat), Vector3.ZERO, Vector3.ZERO, sombra)


func en_poligono(p, lista):
	for q in lista:
		if Geometry2D.is_point_in_polygon(p, q):
			return true
	return false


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
	# El dibujo del piso en el círculo de la pelea (la figura de la mujer) y los anillos
	plano(g, "PlazaMujer", Vector3(0, 0.006, 0), Vector2(34.0, 34.0), mat_transparente(V + "mujer_plaza"))
	malla_lista(g, "CirculoPelea", anillo(RADIO_PELEA, RADIO_PELEA + 1.1, 96, m.adoquin_gris), Vector3(0, 0.008, 0), Vector3.ZERO, false)
	malla_lista(g, "CirculoCentro", anillo(2.6, 3.1, 48, m.adoquin_gris), Vector3(0, 0.008, 0), Vector3.ZERO, false)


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
const INCLINACION = 13.7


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
			var p = Vector2(x + rnd.randf_range(-3, 3), z + rnd.randf_range(-3, 3))
			if p.length() > 15.0 and en_plaza(p) and en_plaza(p + Vector2(2.5, 0)):
				farola(g, Vector3(p.x, 0, p.y), rnd.randf_range(0, 90))
			z += 26.0
		x += 26.0
	var puestos = 0
	var intentos = 0
	var tipos = ["frutas", "tinto", "dulces"]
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
	fila_x(g, -230.0, 220.0, 112.0, 12.0, 24.0, 16.0, -1)
	fila_x(g, -230.0, 220.0, 150.0, 24.0, 48.0, 18.0, -1)
	fila_z(g, -140.0, 110.0, -232.0, 12.0, 30.0, 16.0, -1)
	fila_z(g, -140.0, 110.0, -270.0, 24.0, 48.0, 18.0, -1)
	fila_z(g, -140.0, 110.0, 205.0, 18.0, 40.0, 16.0, -1)
	fila_z(g, -140.0, 110.0, 240.0, 24.0, 54.0, 18.0, -1)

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


func tarjeta(st, centro, tam, base, n):
	var u = base.x * tam * 0.5
	var v = base.y * tam * 0.5
	cuad(st, centro - u - v, centro + u - v, centro + u + v, centro - u + v, n, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))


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


func arbol(pos, tipo = "urapan", escala = 1.0):
	var t = Transform3D(Basis(Vector3.UP, rnd.randf_range(0, TAU)).scaled(Vector3.ONE * escala * rnd.randf_range(0.88, 1.12)), pos)
	repetir("Arboles_" + tipo, tipo, t)
	if tipo != "arbusto":
		var s = 6.0 * escala if tipo != "palma" else 5.0 * escala
		repetir("SombrasArboles", "sombra", Transform3D(Basis.from_scale(Vector3(s, 1, s)), pos + Vector3(0, 0.025, 0)))


func repetir(nombre, tipo, t):
	if not repetidas.has(nombre):
		repetidas[nombre] = {"tipo": tipo, "copias": []}
	repetidas[nombre].copias.append(t)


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


# ================================================================ mobiliario y ventas
func farola(padre, pos, giro = 0.0, doble = false):
	var f = grupo(padre, "Farola", pos, Vector3(0, giro, 0))
	cilindro(f, "Poste", Vector3(0, 4.5, 0), 0.08, 0.14, 9.0, m.aluminio, Vector3.ZERO, 10)
	for lado in ([-1, 1] if doble else [1]):
		caja(f, "Brazo", Vector3(lado * 0.8, 8.85, 0), Vector3(1.6, 0.08, 0.08), m.aluminio, Vector3(0, 0, lado * 8.0), false)
		caja(f, "Lampara", Vector3(lado * 1.6, 8.95, 0), Vector3(0.75, 0.12, 0.32), m.aluminio, Vector3.ZERO, false)
		caja(f, "Led", Vector3(lado * 1.6, 8.88, 0), Vector3(0.6, 0.03, 0.24), m.lampara, Vector3.ZERO, false)


func banca(padre, pos, giro = 0.0):
	var b = grupo(padre, "Banca", pos, Vector3(0, giro, 0))
	caja(b, "Base", Vector3(-0.8, 0.22, 0), Vector3(0.35, 0.44, 0.5), m.concreto)
	caja(b, "Base", Vector3(0.8, 0.22, 0), Vector3(0.35, 0.44, 0.5), m.concreto)
	for k in 4:
		caja(b, "Tabla", Vector3(0, 0.47, -0.18 + k * 0.12), Vector3(2.1, 0.05, 0.1), m.madera)
	sombra_blob(b, Vector3(0, 0.02, 0), 2.8, 1.4)


func caneca(padre, pos):
	cilindro(padre, "Caneca", pos + Vector3(0, 0.45, 0), 0.28, 0.24, 0.9, m.caneca, Vector3.ZERO, 12)
	cilindro(padre, "Tapa", pos + Vector3(0, 0.93, 0), 0.3, 0.3, 0.06, m.gris_medio, Vector3.ZERO, 12)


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


func paradero(padre, pos, giro):
	var p = grupo(padre, "Paradero", pos, Vector3(0, giro, 0))
	for x in [-2.6, 2.6]:
		caja(p, "Poste", Vector3(x, 1.3, -0.6), Vector3(0.1, 2.6, 0.1), m.aluminio)
	caja(p, "Techo", Vector3(0, 2.65, 0), Vector3(6.0, 0.1, 1.8), m.vidrio_claro)
	caja(p, "Viga", Vector3(0, 2.6, -0.6), Vector3(6.0, 0.12, 0.12), m.aluminio)
	lamina(p, "Fondo", Vector3(0, 1.4, -0.62), Vector2(5.0, 2.0), m.vidrio_claro)
	lamina(p, "Afiche", Vector3(2.0, 1.4, -0.6), Vector2(1.1, 1.7), m.afiches)
	cilindro(p, "PosteSenal", Vector3(3.2, 1.6, 0.4), 0.04, 0.04, 3.2, m.aluminio)
	lamina(p, "Senal", Vector3(3.2, 3.0, 0.43), Vector2(1.0, 0.5), mat_letrero(V + "letrero_sitp", 0.1))
	caja(p, "Banca", Vector3(-0.6, 0.45, -0.35), Vector3(3.6, 0.06, 0.4), m.aluminio)
	sombra_blob(p, Vector3(0, 0.02, 0), 7.0, 3.0)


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


func fila_x(padre, xa, xb, z, alto_min, alto_max, fondo, locales):
	var x = xa
	while x < xb:
		var w = rnd.randf_range(12.0, 22.0)
		edificio(padre, x + w * 0.5, z, w, roundf(rnd.randf_range(alto_min, alto_max) / 3.0) * 3.0, fondo, m.fach[rnd.randi() % m.fach.size()], locales)
		x += w + rnd.randf_range(0.0, 3.0)


func fila_z(padre, za, zb, x, alto_min, alto_max, fondo, locales):
	var z = za
	while z < zb:
		var d = rnd.randf_range(12.0, 22.0)
		edificio(padre, x, z + d * 0.5, fondo, roundf(rnd.randf_range(alto_min, alto_max) / 3.0) * 3.0, d, m.fach[rnd.randi() % m.fach.size()], locales)
		z += d + rnd.randf_range(0.0, 3.0)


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


func construir_horizonte():
	var g = grupo(raiz, "Horizonte")
	panorama(g, "CiudadLejana", "panorama_ciudad", 300.0, 60.0, 26.0, 3.0, Color(0.70, 0.73, 0.77))
	panorama(g, "Cerros", "panorama_cerros", 420.0, 130.0, 40.0, 2.0, Color(0.62, 0.67, 0.72))


# ================================================================ fusionar mallas quietas
# Junta las mallas de un grupo que comparten material: cientos de dibujos en vez de miles.
func fusionar(g):
	var mallas = g.find_children("*", "MeshInstance3D", true, false)
	var juntas = {}
	var materiales = {}
	for mi in mallas:
		var t = Transform3D.IDENTITY
		var n = mi
		while n != g:
			t = n.transform * t
			n = n.get_parent()
		for s in mi.mesh.get_surface_count():
			var mat = mi.mesh.surface_get_material(s)
			if mat == null and mi.mesh is PrimitiveMesh:
				mat = mi.mesh.material
			var clave = str(mat.get_instance_id()) + ("s" if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else "n")
			if not juntas.has(clave):
				juntas[clave] = SurfaceTool.new()
				materiales[clave] = [mat, mi.cast_shadow]
			juntas[clave].append_from(mi.mesh, s, t)
	for mi in mallas:
		if is_instance_valid(mi):
			mi.get_parent().remove_child(mi)
			mi.free()
	borrar_vacios(g)
	var k = 0
	for clave in juntas:
		var malla_junta = juntas[clave].commit()
		malla_junta.surface_set_material(0, materiales[clave][0])
		var firma = clave + str(malla_junta.get_aabb()) + str(malla_junta.surface_get_array_len(0))
		if mallas_compartidas.has(firma):
			malla_junta = mallas_compartidas[firma]
		else:
			mallas_compartidas[firma] = malla_junta
		var nueva = MeshInstance3D.new()
		nueva.mesh = malla_junta
		nueva.cast_shadow = materiales[clave][1]
		nodo(g, nueva, "Junta" + str(k))
		k += 1


func borrar_vacios(n):
	for h in n.get_children():
		borrar_vacios(h)
		if h.get_child_count() == 0 and h.get_class() == "Node3D" and h.get_script() == null:
			n.remove_child(h)
			h.free()




func _initialize():
	rnd.seed = 145
	cargar_plano()
	raiz = Node3D.new()
	raiz.name = "PortalSuba"
	raiz.set_script(load("res://portal_suba.gd"))
	root.add_child(raiz)
	crear_materiales()
	construir_suelo()
	construir_supercade()
	construir_portal()
	construir_mobiliario()
	construir_verde()
	construir_entorno()
	construir_horizonte()
	crear_repetidas(raiz.get_node("Verde"))
	for nombre in ["Suelo", "Mobiliario", "Ventas", "Entorno", "Supercade", "Estaciones"]:
		fusionar(raiz.get_node(nombre))
	root.remove_child(raiz)
	var paquete = PackedScene.new()
	var res = paquete.pack(raiz)
	print("pack: ", res)
	var guardado = ResourceSaver.save(paquete, "res://arenas/portal_suba.tscn")
	print("guardado: ", guardado)
	var cuenta = 0
	var pila = [raiz]
	while pila.size() > 0:
		var n = pila.pop_back()
		cuenta += 1
		for h in n.get_children():
			pila.push_back(h)
	print("nodos en la arena: ", cuenta)
	quit()
