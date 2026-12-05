extends SceneTree

# Constructor de la arena Chorro de Quevedo (La Candelaria) - herramienta, no va en el repo del juego.
# Uso: godot --path . -s res://construir_chorro_quevedo.gd   (sin --headless; el render queda encendido por los MultiMesh)
# Guarda res://arenas/chorro_quevedo.tscn
#
# Plano (la cámara de pelea arranca mirando hacia -z):
#   -z (adelante): a la izquierda la ermita blanca de San Miguel del Príncipe con sus escaleras; en el centro la
#       calle del Embudo, que sube entre casas hacia la ladera de los cerros; a la derecha la pared del mural con
#       la fuente de piedra y el payaso en monociclo.
#   +x y -x: filas de casas coloniales de dos pisos con balcones, un bar de chicha y un restaurante con mesas afuera.
#   +z (atrás): la calle 13 baja entre las casas.
#   Banderas de países cruzan la plaza, como en el lugar real.

const T = "res://arenas/portal_suba/"
const V = "res://arenas/portal_suba/v4/"
const G = "res://arenas/portal_suba/gente/"
const E = "res://arenas/chorro_quevedo/"

const RADIO_PELEA = 9.0
const ALTO_PISO = 7.0
const LIMITE_TRAFICO = 40.0
const LARGO = 260.0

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

func flujo(padre, nombre, eje, velocidad, semaforo, linea_pare, desplazar = Vector3.ZERO, limite = LIMITE_TRAFICO):
	var f = grupo(padre, nombre, desplazar)
	f.set_script(load("res://trafico.gd"))
	f.eje = eje
	f.velocidad = velocidad
	f.limite = limite
	f.linea_pare = linea_pare
	if semaforo != null:
		f.semaforo = f.get_path_to(semaforo) if f.is_inside_tree() else NodePath("")
		f.set_meta("semaforo", semaforo)
	return f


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


func peaton(padre, pos, giro, quieta, variante):
	var p = nodo(padre, Node3D.new(), "Persona", pos, Vector3(0, giro, 0))
	p.set_script(load("res://peaton.gd"))
	p.animaciones = load(G + "Soldier.glb")
	p.quieta = quieta
	p.set_meta("factor", rnd.randf_range(0.85, 1.15))
	p.set_meta("largo", 0.6)
	p.estatura = rnd.randf_range(0.95, 1.05)
	if variante % 2 == 0:
		# Michelle con ropa de calle bogotana (chaqueta, jean o pantalón oscuro y tenis)
		p.modelo = load(G + "Michelle.glb")
		var k = (variante / 2) % 5
		p.ropa = load(G + ("michelle_bogota_0.png" if k == 0 else "michelle_ropa_" + str(k) + ".png"))
	else:
		# El señor: abrigo, jean o pantalón de paño y sombrero de fieltro (muy de La Candelaria; el pelo viene en el mismo modelo)
		p.modelo = load(G + "readyplayer.me.glb")
		var chaquetas = [Color(0.12, 0.13, 0.20), Color(0.10, 0.10, 0.11), Color(0.30, 0.20, 0.14), Color(0.26, 0.29, 0.22), Color(0.36, 0.09, 0.12), Color(0.34, 0.35, 0.37), Color(0.55, 0.42, 0.28)]
		var pantalones = [Color(0.17, 0.26, 0.42), Color(0.10, 0.10, 0.11), Color(0.22, 0.33, 0.50), Color(0.30, 0.30, 0.32), Color(0.40, 0.33, 0.24)]
		var sombreros = [Color(0.10, 0.10, 0.10), Color(0.30, 0.22, 0.16), Color(0.22, 0.22, 0.24)]
		var pieles = [Color(1, 1, 1), Color(0.90, 0.80, 0.72), Color(0.80, 0.68, 0.58), Color(0.98, 0.90, 0.84)]
		var k = variante / 2
		p.texturas = {"Wolf3D_Outfit_Top": load(G + "rpm_chaqueta_gris.jpg"), "Wolf3D_Outfit_Bottom": load(G + "rpm_pantalon_gris.jpg"), "Wolf3D_Headwear": load(G + "rpm_sombrero_gris.jpg")}
		p.colores = {"Wolf3D_Outfit_Top": chaquetas[k % chaquetas.size()], "Wolf3D_Outfit_Bottom": pantalones[(k * 3 + 1) % pantalones.size()], "Wolf3D_Headwear": sombreros[(k * 5 + 2) % sombreros.size()]}
		p.piel = pieles[(k * 7 + 1) % pieles.size()]
		p.ocultar = ["EyeLeft", "EyeRight", "Wolf3D_Teeth"]
		if k % 3 == 1:
			p.ocultar.append("Wolf3D_Beard")
	plano(p, "Sombra", Vector3(0, 0.03, 0), Vector2(1.1, 1.1), m.sombra)
	return p


func cable(padre, a, b, caida):
	var n = 4
	for i in n:
		var t0 = float(i) / n
		var t1 = float(i + 1) / n
		var p0 = a.lerp(b, t0) + Vector3(0, -caida * sin(PI * t0), 0)
		var p1 = a.lerp(b, t1) + Vector3(0, -caida * sin(PI * t1), 0)
		var d = p1 - p0
		var mi = caja(padre, "Cable", (p0 + p1) * 0.5, Vector3(d.length(), 0.035, 0.035), m.cable, Vector3.ZERO, false)
		mi.basis = Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.RIGHT) * Basis(Vector3.UP, PI * 0.5)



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


# ================================================================ materiales del Chorro de Quevedo
var pared_cache = {}


func pared_color(c):
	var clave = str(c)
	if not pared_cache.has(clave):
		pared_cache[clave] = mat_mundo(E + "pared_encalada", 4.0, c, 0.95, E + "pared_encalada_n", 0.5)
	return pared_cache[clave]


func crear_materiales_chorro():
	m.empedrado = mat_mundo(E + "empedrado", 4.0, Color(1, 1, 1), 0.9, E + "empedrado_n", 0.9)
	m.empedrado.roughness_texture = tex(E + "empedrado_r")
	m.sillar = mat_mundo(E + "sillar", 2.0, Color(1, 1, 1), 0.92, E + "sillar_n", 0.7)
	m.anillo = mat_mundo(E + "anillo_piedra", 2.0, Color(1.0, 0.98, 0.94), 0.9)
	m.pared = pared_color(Color(1.0, 0.99, 0.97))
	m.teja = mat_mundo(E + "teja", 2.0, Color(1, 1, 1), 0.8, E + "teja_n", 0.8)
	m.madera_t = mat_mundo(E + "madera", 1.5, Color(1, 1, 1), 0.8, E + "madera_n", 0.5)
	m.fachadas = []
	for i in 6:
		m.fachadas.append(mat_uv(E + "fachada_" + str(i), Vector2.ONE, Color.WHITE, 0.92))
	m.fachadas_bar = []
	for i in 3:
		m.fachadas_bar.append(mat_uv(E + "fachada_bar_" + str(i), Vector2.ONE, Color.WHITE, 0.9))
	m.ermita = mat_uv(E + "ermita_fachada", Vector2.ONE, Color.WHITE, 0.93)
	m.mural_chorro = mat_uv(E + "mural_chorro", Vector2.ONE, Color(0.97, 0.97, 0.97), 0.9)
	m.banderas = mat_recorte(E + "banderas")
	m.letreros = [mat_uv(E + "letrero_chicha"), mat_uv(E + "letrero_cafe"), mat_uv(E + "letrero_hostal"), mat_uv(E + "letrero_arte")]
	m.tablero = mat_uv(E + "tablero_menu", Vector2.ONE, Color.WHITE, 0.8)
	m.placa = mat_uv(E + "placa_plazoleta", Vector2.ONE, Color.WHITE, 0.5)
	m.agua = mat_color(Color(0.55, 0.78, 0.88, 0.55), 0.05, 0.1)
	m.agua_chorro = mat_color(Color(0.86, 0.95, 1.0, 0.5), 0.1)
	m.hierro = mat_color(Color(0.08, 0.08, 0.09), 0.5, 0.6)
	m.bronce = mat_color(Color(0.42, 0.30, 0.14), 0.4, 0.8)
	m.payaso_rojo = mat_color(Color(0.85, 0.12, 0.14), 0.7)
	m.payaso_amarillo = mat_color(Color(0.95, 0.80, 0.15), 0.7)
	m.payaso_azul = mat_color(Color(0.15, 0.30, 0.75), 0.7)
	m.piel = mat_color(Color(0.93, 0.82, 0.74), 0.8)
	m.tinta_suelo = mat_color(Color(0.30, 0.34, 0.26), 1.0)
	m.pasto_ladera = mat_mundo(V + "pasto", 6.0, Color(0.72, 0.84, 0.62), 1.0)
	m.mantel = mat_color(Color(0.93, 0.93, 0.9), 0.9)
	m.tintes = [Color(1.0, 0.99, 0.97), Color(1.0, 0.9, 0.66), Color(0.74, 0.86, 0.97), Color(0.97, 0.78, 0.68), Color(0.82, 0.93, 0.78), Color(1.0, 0.95, 0.74)]


# ================================================================ casas coloniales
func fronton(padre, ancho, fondo, y, subida, mat):
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [-1.0, 1.0]:
		var x = s * ancho * 0.5
		tri(st, Vector3(x, y, 0), Vector3(x, y, -fondo), Vector3(x, y + subida, -fondo * 0.5), Vector3(s, 0, 0),
			Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0))
	malla_lista(padre, "Fronton", cerrar(st, mat))


func techo_dos_aguas(padre, ancho, fondo, y, subida, alero, alero_lado):
	var mitad = fondo * 0.5
	var corrida = mitad + alero
	var caida = subida * alero / mitad
	var alto_total = subida + caida
	var largo = sqrt(corrida * corrida + alto_total * alto_total)
	var ang = rad_to_deg(atan2(alto_total, corrida))
	var ancho_t = ancho + alero_lado * 2.0
	var yc = y + (subida - caida) * 0.5 + 0.08
	caja(padre, "Agua", Vector3(0, yc, (alero - mitad) * 0.5), Vector3(ancho_t, 0.14, largo), m.teja, Vector3(ang, 0, 0))
	caja(padre, "Agua", Vector3(0, yc, (-mitad - fondo - alero) * 0.5), Vector3(ancho_t, 0.14, largo), m.teja, Vector3(-ang, 0, 0))
	caja(padre, "Cumbrera", Vector3(0, y + subida + 0.12, -mitad), Vector3(ancho_t, 0.2, 0.42), m.teja)
	caja(padre, "Cenefa", Vector3(0, y - caida, alero), Vector3(ancho_t, 0.22, 0.12), m.madera_t, Vector3.ZERO, false)
	var n = int(ancho / 1.3)
	for i in n:
		var x = -ancho * 0.5 + (i + 0.5) * ancho / n
		caja(padre, "Canecillo", Vector3(x, y - caida - 0.14, alero * 0.5), Vector3(0.14, 0.14, alero), m.madera_t, Vector3.ZERO, false)
	fronton(padre, ancho, fondo, y, subida, m.pared)


func balcon(padre, ancho, y):
	var x0 = -ancho * 0.5 + 0.9 / 8.0 * ancho
	var x1 = -ancho * 0.5 + 7.1 / 8.0 * ancho
	var largo = x1 - x0
	var cx = (x0 + x1) * 0.5
	caja(padre, "PisoBalcon", Vector3(cx, y, 0.5), Vector3(largo + 0.2, 0.12, 1.0), m.madera_t)
	caja(padre, "Pasamanos", Vector3(cx, y + 1.0, 0.94), Vector3(largo + 0.2, 0.07, 0.09), m.madera_t, Vector3.ZERO, false)
	caja(padre, "BaseReja", Vector3(cx, y + 0.12, 0.94), Vector3(largo + 0.2, 0.07, 0.07), m.madera_t, Vector3.ZERO, false)
	for lado in [-1.0, 1.0]:
		caja(padre, "Lateral", Vector3(cx + lado * (largo * 0.5 + 0.05), y + 0.55, 0.5), Vector3(0.07, 0.07, 0.9), m.madera_t, Vector3.ZERO, false)
		caja(padre, "Lateral", Vector3(cx + lado * (largo * 0.5 + 0.05), y + 1.0, 0.5), Vector3(0.09, 0.07, 0.9), m.madera_t, Vector3.ZERO, false)
	var n = int(largo / 0.2)
	for i in n + 1:
		caja(padre, "Baluste", Vector3(x0 - 0.1 + i * (largo + 0.2) / n, y + 0.55, 0.94), Vector3(0.04, 0.9, 0.04), m.madera_t, Vector3.ZERO, false)
	for i in 4:
		var x = x0 + i * largo / 3.0
		caja(padre, "Ménsula", Vector3(x, y - 0.32, 0.4), Vector3(0.12, 0.12, 0.8), m.madera_t, Vector3(35, 0, 0), false)
		caja(padre, "Poste", Vector3(x, y + 0.55, 0.94), Vector3(0.09, 1.1, 0.09), m.madera_t, Vector3.ZERO, false)


# Cara de la casa hacia +z (el giro la pone mirando a donde sea); el origen está en el centro de la fachada, a nivel de calle
func casa(padre, x, y, z, giro, ancho, variante, tipo = "balcones", tinte = 0, ciega = false):
	var c = grupo(padre, "Casa", Vector3(x, y, z), Vector3(0, giro, 0))
	var fondo = 9.0
	var alto = ALTO_PISO
	var mat_p = pared_color(m.tintes[tinte % m.tintes.size()])
	caja(c, "Cuerpo", Vector3(0, alto * 0.5, -fondo * 0.5), Vector3(ancho, alto, fondo), mat_p)
	var cim = 0.35 + maxf(y, 0.0) * 0.5 + 0.8
	caja(c, "Cimiento", Vector3(0, -cim * 0.5 + 0.02, -fondo * 0.5), Vector3(ancho + 0.1, cim, fondo + 0.1), m.sillar)
	var fm = m.fachadas_bar[variante % 3] if tipo == "local" else m.fachadas[variante % 6]
	lamina(c, "Fachada", Vector3(0, alto * 0.5, 0.03), Vector2(ancho, alto), fm)
	techo_dos_aguas(c, ancho, fondo, alto, 2.0, 0.9, 0.3)
	if tipo != "local" and not ciega:
		balcon(c, ancho, alto - 3.4)
	if tipo == "local":
		# aviso perpendicular a la fachada, como los de los bares de La Candelaria
		var lx = ancho * 0.5 - 0.6
		caja(c, "BrazoAviso", Vector3(lx, 4.4, 0.55), Vector3(0.06, 0.06, 1.1), m.hierro, Vector3.ZERO, false)
		for lado in [0.0, 180.0]:
			lamina(c, "Aviso", Vector3(lx + 0.035 * (1 if lado == 0.0 else -1), 4.0, 0.7), Vector2(1.4, 0.5), m.letreros[variante % 4], Vector3(0, 90 + lado, 0))
	var r = rnd.randf()
	if r < 0.5:
		caja(c, "Chimenea", Vector3(ancho * 0.25, alto + 3.0, -fondo * 0.7), Vector3(0.6, 1.8, 0.6), mat_p)
		caja(c, "ChimeneaTapa", Vector3(ancho * 0.25, alto + 3.95, -fondo * 0.7), Vector3(0.85, 0.12, 0.85), m.teja, Vector3.ZERO, false)
	return c


func casas_fila(padre, eje, fijo, desde, anchos, giro, variantes, tipos = [], tintes = []):
	var s = desde
	var i = 0
	for a in anchos:
		var centro = s + a * 0.5
		var tipo = tipos[i] if i < tipos.size() else "balcones"
		var tinte = tintes[i] if i < tintes.size() else (i + int(desde)) % 6
		var pos = Vector3(fijo, 0, centro) if eje == "z" else Vector3(centro, 0, fijo)
		pos.y = h_terreno(pos.z)
		casa(padre, pos.x, pos.y, pos.z, giro, a, variantes[i % variantes.size()], tipo, tinte)
		s += a
		i += 1


func h_terreno(z):
	return maxf(0.0, (-26.0 - z) * 0.16)


# ================================================================ suelo: plaza, calles, calle del Embudo que sube, ladera
func construir_suelo():
	var g = grupo(raiz, "Suelo")
	var cuerpo = StaticBody3D.new()
	nodo(g, cuerpo, "Piso")
	var forma = CollisionShape3D.new()
	var caja_forma = BoxShape3D.new()
	caja_forma.size = Vector3(60, 0.2, 60)
	forma.shape = caja_forma
	nodo(cuerpo, forma, "Colision", Vector3(0, -0.1, 0))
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
	# Empedrado de la plaza y de la calle que baja hacia la 13
	piso(g, "Plaza", -80.0, 80.0, -26.0, 95.0, 0.0, m.empedrado)
	piso(g, "SueloLejano", -460, 460, -460, 460, -0.4, m.tinta_suelo)
	# Calle del Embudo y barrio: la tierra sube (16 cm por cada metro)
	var ang = rad_to_deg(atan(0.16))
	var largo_rampa = 74.0 / cos(deg_to_rad(ang))
	var cz = -63.0
	var cy = h_terreno(cz)
	plano(g, "RampaCalle", Vector3(0, cy, cz), Vector2(24.0, largo_rampa), m.empedrado, Vector3(ang, 0, 0))
	for lado in [-1.0, 1.0]:
		plano(g, "RampaLado", Vector3(lado * 46.0, cy - 0.02, cz), Vector2(68.0, largo_rampa), m.pasto_ladera, Vector3(ang, 0, 0))
	# Ladera de los cerros
	var ang2 = 24.0
	var corrida = 110.0
	var largo2 = corrida / cos(deg_to_rad(ang2))
	var y0 = h_terreno(-100.0)
	plano(g, "Ladera", Vector3(0, y0 + corrida * 0.5 * tan(deg_to_rad(ang2)), -100.0 - corrida * 0.5), Vector2(420.0, largo2), m.pasto_ladera, Vector3(ang2, 0, 0))
	# Círculo donde se pelea y marca del centro (piedra más clara)
	malla_lista(g, "CirculoPelea", anillo(RADIO_PELEA, RADIO_PELEA + 0.7, 96, m.anillo), Vector3(0, 0.009, 0), Vector3.ZERO, false)
	malla_lista(g, "CirculoCentro", anillo(2.4, 2.8, 48, m.anillo), Vector3(0, 0.009, 0), Vector3.ZERO, false)
	# Andén de piedra pegado a las fachadas
	for s in [-1.0, 1.0]:
		caja(g, "Anden", Vector3(s * 14.1, 0.05, 0.5), Vector3(1.8, 0.1, 28.8), m.sillar)
	caja(g, "AndenSur", Vector3(-10.0, 0.05, 14.1), Vector3(10.0, 0.1, 1.8), m.sillar)
	caja(g, "AndenSur", Vector3(10.0, 0.05, 14.1), Vector3(10.0, 0.1, 1.8), m.sillar)


# ================================================================ ermita de San Miguel del Príncipe
func construir_ermita():
	var g = grupo(raiz, "Ermita", Vector3(-7.0, 0, 0))
	var zf = -17.5
	var ancho = 7.0
	var fondo = 9.0
	var alto = 5.5
	caja(g, "Plataforma", Vector3(0, 0.3, -21.5), Vector3(10.0, 0.6, 12.0), m.sillar)
	caja(g, "Escalon", Vector3(0, 0.2, -15.275), Vector3(5.6, 0.4, 0.45), m.sillar)
	caja(g, "Escalon", Vector3(0, 0.1, -14.825), Vector3(5.6, 0.2, 0.45), m.sillar)
	var c = grupo(g, "Nave", Vector3(0, 0.6, zf))
	caja(c, "Cuerpo", Vector3(0, alto * 0.5, -fondo * 0.5), Vector3(ancho, alto, fondo), m.pared)
	lamina(c, "Fachada", Vector3(0, alto * 0.5, 0.03), Vector2(ancho, alto), m.ermita)
	techo_dos_aguas(c, ancho, fondo, alto, 2.4, 0.5, 0.35)
	# espadaña: el muro que sube sobre la fachada y sostiene la campana
	caja(c, "Espadana", Vector3(0, alto + 1.75, -0.3), Vector3(2.6, 3.9, 0.6), m.pared)
	caja(c, "Hueco", Vector3(0, alto + 2.0, 0.0), Vector3(0.9, 1.2, 0.1), m.negro, Vector3.ZERO, false)
	cilindro(c, "Arco", Vector3(0, alto + 2.6, 0.0), 0.45, 0.45, 0.1, m.negro, Vector3(90, 0, 0), 16, false)
	cilindro(c, "Campana", Vector3(0, alto + 2.15, -0.15), 0.06, 0.3, 0.5, m.bronce, Vector3.ZERO, 12, false)
	caja(c, "Remate", Vector3(0, alto + 3.8, -0.3), Vector3(3.0, 0.18, 0.8), m.teja)
	caja(c, "CruzV", Vector3(0, alto + 4.3, -0.3), Vector3(0.1, 0.9, 0.1), m.hierro, Vector3.ZERO, false)
	caja(c, "CruzH", Vector3(0, alto + 4.5, -0.3), Vector3(0.5, 0.1, 0.1), m.hierro, Vector3.ZERO, false)
	# rejas bajas a los lados de la plataforma y dos bancas de piedra
	for lado in [-1.0, 1.0]:
		caja(g, "Muro", Vector3(lado * 5.2, 0.8, -21.5), Vector3(0.4, 1.6, 12.0), m.sillar)
		caja(g, "Banca", Vector3(lado * 3.9, 0.42, -13.2), Vector3(1.8, 0.4, 0.5), m.sillar)


# ================================================================ pared de la fuente con el mural y el payaso en monociclo
func construir_fuente():
	var g = grupo(raiz, "Fuente")
	caja(g, "Pared", Vector3(8.8, 2.3, -14.75), Vector3(12.4, 4.6, 0.5), m.pared)
	caja(g, "Remate", Vector3(8.8, 4.7, -14.75), Vector3(12.7, 0.22, 0.8), m.teja)
	lamina(g, "Mural", Vector3(8.0, 2.35, -14.48), Vector2(10.0, 4.5), m.mural_chorro)
	# la pila de piedra
	var px = 8.0
	var pz = -11.9
	cilindro(g, "Pila", Vector3(px, 0.38, pz), 1.6, 1.75, 0.76, m.sillar, Vector3.ZERO, 12)
	cilindro(g, "Agua", Vector3(px, 0.64, pz), 1.4, 1.4, 0.02, m.agua, Vector3.ZERO, 24, false)
	cilindro(g, "Pedestal", Vector3(px, 0.95, pz), 0.28, 0.38, 1.4, m.sillar, Vector3.ZERO, 10)
	cilindro(g, "Taza", Vector3(px, 1.72, pz), 0.75, 0.32, 0.22, m.sillar, Vector3.ZERO, 16)
	cilindro(g, "Chorro", Vector3(px, 2.06, pz), 0.045, 0.06, 0.55, m.agua_chorro, Vector3.ZERO, 8, false)
	# la cortina de agua que cae de la taza: hilos delgados, no un cono
	for i in 16:
		var ang = TAU * i / 16.0
		cilindro(g, "Hilo", Vector3(px + cos(ang) * 0.74, 1.2, pz + sin(ang) * 0.74), 0.014, 0.01, 1.1, m.agua_chorro, Vector3.ZERO, 5, false)
	cilindro(g, "Espuma", Vector3(px, 0.66, pz), 0.95, 0.95, 0.015, m.agua_chorro, Vector3.ZERO, 20, false)
	# payaso en monociclo encima de la pared
	var cy = grupo(g, "Payaso", Vector3(8.0, 4.8, -14.7))
	cilindro(cy, "Rueda", Vector3(0, 0.45, 0), 0.45, 0.45, 0.1, m.caucho, Vector3(90, 0, 0), 20)
	cilindro(cy, "Aro", Vector3(0, 0.45, 0), 0.34, 0.34, 0.12, m.payaso_amarillo, Vector3(90, 0, 0), 20)
	caja(cy, "Horquilla", Vector3(0, 0.95, 0), Vector3(0.06, 0.9, 0.06), m.metal)
	cilindro(cy, "Cuerpo", Vector3(0, 1.45, 0), 0.18, 0.46, 0.7, m.payaso_rojo, Vector3.ZERO, 12)
	cilindro(cy, "Cuello", Vector3(0, 1.82, 0), 0.26, 0.26, 0.08, m.blanco, Vector3.ZERO, 12)
	esfera(cy, "Cabeza", Vector3(0, 2.0, 0), 0.19, m.piel)
	esfera(cy, "Nariz", Vector3(0, 1.98, 0.18), 0.06, m.payaso_rojo)
	cilindro(cy, "Sombrero", Vector3(0, 2.34, 0), 0.0, 0.2, 0.35, m.payaso_azul, Vector3.ZERO, 12)
	caja(cy, "BrazoI", Vector3(-0.4, 1.6, 0), Vector3(0.7, 0.09, 0.09), m.payaso_amarillo, Vector3(0, 0, 25))
	caja(cy, "BrazoD", Vector3(0.4, 1.6, 0), Vector3(0.7, 0.09, 0.09), m.payaso_amarillo, Vector3(0, 0, -25))


# ================================================================ mobiliario: faroles, mesas de bares, ventas
func farol_colonial(padre, pos):
	var f = grupo(padre, "Farol", pos)
	cilindro(f, "Poste", Vector3(0, 1.7, 0), 0.05, 0.08, 3.4, m.hierro, Vector3.ZERO, 8)
	cilindro(f, "Base", Vector3(0, 0.2, 0), 0.14, 0.18, 0.4, m.hierro, Vector3.ZERO, 8)
	caja(f, "Caja", Vector3(0, 3.65, 0), Vector3(0.34, 0.5, 0.34), m.lampara, Vector3.ZERO, false)
	caja(f, "Marco", Vector3(0, 3.65, 0), Vector3(0.38, 0.54, 0.38), m.hierro, Vector3.ZERO, false)
	caja(f, "Marco2", Vector3(0, 3.65, 0), Vector3(0.36, 0.5, 0.36), m.lampara, Vector3.ZERO, false)
	cilindro(f, "Tapa", Vector3(0, 4.0, 0), 0.02, 0.3, 0.22, m.hierro, Vector3.ZERO, 4, false)


func silla(padre, pos, giro):
	var s = grupo(padre, "Silla", pos, Vector3(0, giro, 0))
	caja(s, "Asiento", Vector3(0, 0.46, 0), Vector3(0.4, 0.04, 0.4), m.madera_t, Vector3.ZERO, false)
	caja(s, "Espaldar", Vector3(0, 0.78, -0.19), Vector3(0.4, 0.4, 0.04), m.madera_t, Vector3.ZERO, false)
	for x in [-0.17, 0.17]:
		for z in [-0.17, 0.17]:
			caja(s, "Pata", Vector3(x, 0.22, z), Vector3(0.04, 0.44, 0.04), m.madera_t, Vector3.ZERO, false)


func mesa(padre, pos, mat_sombrilla, sillas = 3):
	var t = grupo(padre, "Mesa", pos)
	cilindro(t, "Tablero", Vector3(0, 0.76, 0), 0.5, 0.5, 0.04, m.mantel, Vector3.ZERO, 14, false)
	cilindro(t, "Pata", Vector3(0, 0.38, 0), 0.04, 0.04, 0.76, m.metal, Vector3.ZERO, 6, false)
	for i in sillas:
		var a = TAU * i / sillas + rnd.randf_range(-0.3, 0.3)
		silla(t, Vector3(sin(a) * 0.75, 0, cos(a) * 0.75), rad_to_deg(a) + 180.0)
	if mat_sombrilla != null:
		sombrilla(t, Vector3(0, 0, 0), mat_sombrilla, 1.5)


func construir_mobiliario():
	var g = grupo(raiz, "Mobiliario")
	for p in [Vector3(-13.0, 0, -12.6), Vector3(13.0, 0, -12.0), Vector3(-13.0, 0, 13.0), Vector3(13.0, 0, 13.0), Vector3(0.0, 0, -13.2)]:
		farol_colonial(g, p)
	# Café de la fachada ocre (izquierda): mesas con sombrillas blancas
	mesa(g, Vector3(-12.5, 0, 1.4), m.blanco)
	mesa(g, Vector3(-12.6, 0, 4.4), m.blanco)
	mesa(g, Vector3(-12.3, 0, 7.4), m.blanco)
	mesa(g, Vector3(-12.8, 0, -2.0), m.blanco)
	# Bar de chicha (derecha): mesas con sombrillas de colores y el tablero del menú
	mesa(g, Vector3(12.4, 0, 2.2), m.sombrillas[0])
	mesa(g, Vector3(12.7, 0, 5.4), m.sombrillas[1])
	mesa(g, Vector3(12.3, 0, 8.4), m.sombrillas[0])
	caja(g, "TableroPata", Vector3(13.3, 0.9, 0.2), Vector3(0.06, 1.8, 0.06), m.madera_t, Vector3.ZERO, false)
	lamina(g, "Tablero", Vector3(13.3, 1.5, 0.28), Vector2(0.75, 1.1), m.tablero, Vector3(0, -90, 0))
	lamina(g, "Tablero", Vector3(13.3, 1.5, 0.12), Vector2(0.75, 1.1), m.tablero, Vector3(0, 90, 0))
	# Grafitis (los mismos tags del menú de pausa) en el muro bajo de la ermita y en la tapia
	lamina(g, "Grafiti", Vector3(-1.58, 0.95, -21.5), Vector2(11.0, 1.4), m.grafiti, Vector3(0, 90, 0))
	lamina(g, "Grafiti", Vector3(-13.3, 1.5, -15.24), Vector2(3.1, 1.5), m.grafiti_corto)
	lamina(g, "Grafiti", Vector3(-13.3, 1.5, -15.76), Vector2(3.1, 1.5), m.grafiti_corto, Vector3(0, 180, 0))
	# Placa de la plazoleta en la esquina
	lamina(g, "Placa", Vector3(14.93, 2.4, -10.6), Vector2(1.5, 0.5), m.placa, Vector3(0, -90, 0))
	# Materas redondas con arbustos
	for p in [Vector3(-4.2, 0, -12.9), Vector3(3.9, 0, 12.6), Vector3(-5.6, 0, 12.8)]:
		cilindro(g, "Matera", p + Vector3(0, 0.3, 0), 0.7, 0.75, 0.6, m.sillar, Vector3.ZERO, 14)
		arbol(p + Vector3(0, 0.55, 0), "arbusto", 0.9)
	# Vendedores ambulantes
	var ventas = grupo(raiz, "Ventas")
	venta(ventas, Vector3(10.2, 0, -8.2), "tinto", -25.0)
	venta(ventas, Vector3(-10.4, 0, 11.6), "frutas", 30.0)
	# Cuentero: la tela donde se sienta y los libros
	caja(g, "Tela", Vector3(-7.0, 0.01, -12.4), Vector3(1.6, 0.02, 1.2), m.rojo_columna, Vector3(0, 8, 0), false)


# ================================================================ árboles
func construir_verde():
	var g = grupo(raiz, "Verde")
	arbol(Vector3(-12.2, 0, -6.4), "urapan", 0.95)
	arbol(Vector3(12.0, 0, -5.6), "sauce", 0.85)
	arbol(Vector3(-2.0, 0, 13.0), "urapan", 0.75)
	# Eucaliptos de la ladera
	for i in 38:
		var z = rnd.randf_range(-102.0, -190.0)
		var x = rnd.randf_range(-85.0, 85.0)
		if absf(x) < 8.0:
			x += 18.0 * signf(x if x != 0.0 else 1.0)
		var y = h_terreno(-100.0) + (-100.0 - z) * tan(deg_to_rad(24.0))
		var t = Transform3D(Basis(Vector3.UP, rnd.randf_range(0, TAU)).scaled(Vector3.ONE * rnd.randf_range(2.0, 3.2)), Vector3(x, y - 0.3, z))
		repetir("Arboles_eucalipto", "eucalipto", t)
	for i in 16:
		var z = rnd.randf_range(-28.0, -90.0)
		var x = rnd.randf_range(14.0, 60.0) * (1.0 if rnd.randf() < 0.5 else -1.0)
		var t = Transform3D(Basis(Vector3.UP, rnd.randf_range(0, TAU)).scaled(Vector3.ONE * rnd.randf_range(1.2, 1.8)), Vector3(x, h_terreno(z), z))
		repetir("Arboles_eucalipto", "eucalipto", t)


# ================================================================ banderas de países y cables
func cuerda_banderas(padre, a, b, caida):
	var n = 14
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var largo = a.distance_to(b)
	var d = b - a
	d.y = 0.0
	var lado = d.normalized().cross(Vector3.UP)
	for i in n:
		var t0 = float(i) / n
		var t1 = float(i + 1) / n
		var p0 = a.lerp(b, t0) + Vector3(0, -caida * sin(PI * t0), 0)
		var p1 = a.lerp(b, t1) + Vector3(0, -caida * sin(PI * t1), 0)
		cuad(st, p0 + Vector3(0, -0.86, 0), p1 + Vector3(0, -0.86, 0), p1 + Vector3(0, 0.24, 0), p0 + Vector3(0, 0.24, 0), lado,
			Vector2(t0 * largo / 28.0, 1), Vector2(t1 * largo / 28.0, 1), Vector2(t1 * largo / 28.0, 0), Vector2(t0 * largo / 28.0, 0))
		var q = (p0 + p1) * 0.5
		var dd = p1 - p0
		var mi = caja(padre, "Cuerda", q, Vector3(dd.length(), 0.03, 0.03), m.cable, Vector3.ZERO, false)
		mi.basis = Basis.looking_at(dd.normalized(), Vector3.UP) * Basis(Vector3.UP, PI * 0.5)
	malla_lista(padre, "Banderas", cerrar(st, m.banderas), Vector3.ZERO, Vector3.ZERO, false)


func construir_banderas():
	var g = grupo(raiz, "Banderas")
	for z in [-9.0, -1.0, 7.0, 12.5]:
		cuerda_banderas(g, Vector3(-14.8, 6.3, z), Vector3(14.8, 6.3, z), 1.3)
	for z in [-32.0, -44.0]:
		cuerda_banderas(g, Vector3(-2.1, 6.2 + h_terreno(z), z), Vector3(2.1, 6.2 + h_terreno(z), z), 0.5)
	for z in [30.0, 48.0]:
		cuerda_banderas(g, Vector3(-4.9, 6.3, z), Vector3(4.9, 6.3, z), 0.7)
	# cables de la luz cruzando
	for z in [-4.0, 4.0, 10.0]:
		cable(g, Vector3(-14.8, 6.8, z), Vector3(14.8, 6.9, z + 1.0), 1.0)


# ================================================================ las casas de la plaza, de las calles y de la ladera
func construir_casas():
	var g = grupo(raiz, "Casas")
	# Oriente (derecha): casas mirando a -x; el bar de chicha en el medio
	casas_fila(g, "z", 15.0, -14.0, [9.5, 9.5, 10.0], -90.0, [1, 6, 4], ["balcones", "local", "mixta"], [1, 0, 5])
	# Occidente (izquierda): mirando a +x; el café con mesas y sombrillas blancas
	casas_fila(g, "z", -15.0, -14.0, [9.5, 9.5, 10.0], 90.0, [2, 1, 3], ["balcones", "local", "mixta"], [2, 1, 3])
	# Sur: esquinas de la calle 13 que baja
	casa(g, -10.0, 0, 15.0, 180.0, 10.0, 4, "balcones", 3)
	casa(g, 10.0, 0, 15.0, 180.0, 10.0, 5, "mixta", 4)
	# La calle 13 que se aleja hacia el sur
	casas_fila(g, "z", -5.0, 24.0, [9.0, 9.0, 9.0, 9.0, 9.0], 90.0, [1, 3, 2, 5, 0], [], [0, 3, 2, 1, 4])
	casas_fila(g, "z", 5.0, 24.0, [9.0, 9.0, 9.0, 9.0, 9.0], -90.0, [4, 0, 5, 3, 2], [], [4, 1, 5, 0, 3])
	# Calle del Embudo (norte): sube y se angosta
	casas_fila(g, "z", -2.2, -62.0, [9.0, 9.0, 9.0, 9.0], 90.0, [5, 2, 4, 1], [], [1, 2, 0, 3])
	casas_fila(g, "z", 2.2, -62.0, [9.0, 9.0, 9.0, 9.0, 9.0], -90.0, [3, 0, 5, 2, 1], [], [3, 5, 0, 4, 2])
	casa(g, 0.0, h_terreno(-64.0), -64.0, 0.0, 8.0, 1, "balcones", 1)
	# muro (tapia) a la izquierda de la ermita
	caja(g, "Tapia", Vector3(-13.3, 1.8, -15.5), Vector3(3.2, 3.6, 0.5), m.pared)
	caja(g, "TapiaTeja", Vector3(-13.3, 3.7, -15.5), Vector3(3.5, 0.2, 0.8), m.teja)
	# Barrio detrás: filas de casas que suben por la ladera de cara a la plaza
	var z = -34.0
	var fila = 0
	while z > -92.0:
		var x = 12.0
		var k = 0
		while x < 56.0:
			var a = 8.5 + float((k * 3 + fila) % 3)
			casa(g, x + a * 0.5, h_terreno(z), z, 0.0, a, (k + fila) % 6, "balcones", (k * 2 + fila) % 6, true)
			x += a + 0.4
			k += 1
		x = -12.0
		k = 0
		while x > -56.0:
			var a2 = 8.5 + float((k * 2 + fila) % 3)
			casa(g, x - a2 * 0.5, h_terreno(z), z, 0.0, a2, (k * 2 + fila + 3) % 6, "balcones", (k + fila * 2 + 1) % 6, true)
			x -= a2 + 0.4
			k += 1
		z -= 17.0
		fila += 1


# ================================================================ gente
func mirar(desde, hacia):
	return rad_to_deg(atan2(hacia.x - desde.x, hacia.z - desde.z))


func construir_gente():
	var g = grupo(raiz, "Gente")
	var v = 0
	# El cuentero y su público delante de las escaleras de la ermita
	var cuentero = Vector3(-7.0, 0, -12.9)
	peaton(g, cuentero, 0.0, true, 1)
	v = 2
	for i in 5:
		var p = Vector3(-9.6 + i * 1.3, 0, -10.2 + rnd.randf_range(-0.25, 0.25))
		peaton(g, p, mirar(p, cuentero) + rnd.randf_range(-12, 12), true, v)
		v += 1
	# Los de las mesas del bar y del restaurante
	for p in [Vector3(11.6, 0, 3.0), Vector3(13.2, 0, 4.0), Vector3(11.8, 0, 7.2)]:
		peaton(g, p, 270.0 + rnd.randf_range(-25, 25), true, v)
		v += 1
	for p in [Vector3(-11.6, 0, 3.4), Vector3(-13.2, 0, 5.6), Vector3(-11.4, 0, 9.0)]:
		peaton(g, p, 90.0 + rnd.randf_range(-25, 25), true, v)
		v += 1
	# Mirando el mural a la entrada del callejón
	for p in [Vector3(4.2, 0, -13.0), Vector3(5.3, 0, -12.7)]:
		peaton(g, p, 180.0 + rnd.randf_range(-12, 12), true, v)
		v += 1
	# Gente caminando por los bordes de la plaza (fuera del círculo de pelea)
	var rutas = [["z", -1.1, 10.9, [-6.0, 5.0]], ["z", 1.2, -10.9, [-3.0, 8.0]], ["x", 1.2, 13.0, [-8.0, 7.0]]]
	for r in rutas:
		var f = flujo(raiz, "GenteCaminando", r[0], r[1], null, 0.0, Vector3.ZERO, 13.0)
		f.espacio = 0.7
		for s in r[3]:
			var pos = Vector3(s, 0, r[2]) if r[0] == "x" else Vector3(r[2], 0, s)
			var giro = (90.0 if r[1] > 0 else -90.0) if r[0] == "x" else (0.0 if r[1] > 0 else 180.0)
			peaton(f, pos, giro, false, v)
			v += 1
	print("personas: ", v)


# ================================================================ horizonte
func panorama2(padre, nombre, ruta, radio, alto, y_centro, repetir_veces, tinte, giro):
	var cm = CylinderMesh.new()
	cm.top_radius = radio
	cm.bottom_radius = radio
	cm.height = alto
	cm.radial_segments = 64
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	var pm = StandardMaterial3D.new()
	pm.albedo_texture = tex(ruta)
	pm.albedo_color = tinte
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	pm.disable_fog = true
	pm.uv1_scale = Vector3(repetir_veces, 1, 1)
	pm.texture_repeat = true
	return malla(padre, nombre, cm, pm, Vector3(0, y_centro, 0), Vector3(0, giro, 0), false)


func construir_horizonte():
	var g = grupo(raiz, "Horizonte")
	panorama2(g, "Cerros", E + "cerros_candelaria", 360.0, 250.0, 95.0, 1.0, Color(0.80, 0.86, 0.92), 0.0)


func _initialize():
	rnd.seed = 1538
	raiz = Node3D.new()
	raiz.name = "ChorroQuevedo"
	raiz.set_script(load("res://chorro_quevedo.gd"))
	root.add_child(raiz)
	crear_materiales()
	crear_materiales_chorro()
	construir_suelo()
	construir_ermita()
	construir_fuente()
	construir_casas()
	construir_mobiliario()
	construir_verde()
	construir_banderas()
	construir_gente()
	construir_horizonte()
	crear_repetidas(raiz.get_node("Verde"))
	for f in raiz.find_children("*", "Node3D", true, false):
		if f.has_meta("semaforo"):
			f.semaforo = f.get_path_to(f.get_meta("semaforo"))
			f.remove_meta("semaforo")
	for nombre in ["Suelo", "Ermita", "Fuente", "Mobiliario", "Ventas", "Banderas", "Casas"]:
		fusionar(raiz.get_node(nombre))
	root.remove_child(raiz)
	var paquete = PackedScene.new()
	var res = paquete.pack(raiz)
	print("pack: ", res)
	var guardado = ResourceSaver.save(paquete, "res://arenas/chorro_quevedo.tscn")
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
