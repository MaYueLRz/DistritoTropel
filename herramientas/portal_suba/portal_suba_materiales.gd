extends "res://herramientas/utilidades_3d.gd"

# Materiales del Portal de Suba.
# Aquí se decide con qué imagen y qué color se pinta cada cosa. Los dos tipos de textura:
#   - mat_mundo: la imagen se repite "en el mundo" (triplanar), así las piezas vecinas
#     quedan alineadas (adoquín, asfalto, paredes). No necesita UV.
#   - mat_uv: la imagen se pega a la malla (letreros, murales, árboles).

const T = "res://arenas/portal_suba/"
const V = "res://arenas/portal_suba/v4/"
const G = "res://arenas/portal_suba/gente/"


# Largo de las calles y de la raya discontinua (metros)
const LARGO = 260.0

# Para no cargar dos veces lo mismo
var cache_colores = {}  # materiales de color liso ya creados
var cache_tex = {}      # texturas ya cargadas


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


# Material para hojas y rejas: los píxeles transparentes de la imagen se recortan (alpha scissor), sin los problemas de orden de la transparencia normal. 'doble' = se ve por las dos caras.
func mat_recorte(nombre, color = Color.WHITE, doble = true):
	var mt = mat_uv(nombre, Vector2.ONE, color, 0.9)
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mt.alpha_scissor_threshold = 0.45
	if doble:
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mt


# Material con transparencia suave (alfa) para calcomanías sobre el piso: cebra, rayas, dibujo de la plaza.
func mat_transparente(nombre, repetir = Vector2.ONE, color = Color.WHITE):
	var mt = mat_uv(nombre, repetir, color, 0.9)
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mt


# Material de color liso. Se guarda en 'cache_colores' para reutilizar el mismo material en vez de crear uno por pieza (menos materiales = menos dibujos).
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


# Material que emite luz propia (lámparas, faros). No ilumina otras cosas: solo se ve brillante.
func mat_luz(color, energia = 1.5):
	var mt = StandardMaterial3D.new()
	mt.albedo_color = color
	mt.emission_enabled = true
	mt.emission = color
	mt.emission_energy_multiplier = energia
	return mt


# Material de letrero: la imagen más un poco de brillo propio para que se lea aunque haya sombra.
func mat_letrero(nombre, brillo = 0.15, transparente = false):
	var mt = mat_uv(nombre, Vector2.ONE, Color.WHITE, 0.55)
	mt.emission_enabled = true
	mt.emission_texture = tex(nombre)
	mt.emission_energy_multiplier = brillo
	if transparente:
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mt.alpha_scissor_threshold = 0.5
	return mt


# Crea TODOS los materiales de la arena y los guarda en el diccionario 'm' (m.adoquin, m.asfalto, m.blanco...). Va primero porque todas las demás funciones usan 'm'.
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
