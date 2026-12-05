extends SceneTree

# Utilidades 3D comunes a los constructores de arenas (Portal de Suba, Chorro de Quevedo).
# Este archivo no construye nada por sí solo: solo trae las "herramientas de taller":
#   - armar nodos y mallas sencillas (caja, lámina, plano, cilindro),
#   - dibujar triángulos y cuadrados a mano con SurfaceTool,
#   - triangular polígonos del plano trazado,
#   - fusionar mallas que comparten material (menos dibujos = más FPS).
# Los constructores heredan de aquí con "extends" (ver portal_suba_materiales.gd).

# Estado que comparten todas las piezas
var raiz                              # nodo raíz de la arena que se está armando
var rnd = RandomNumberGenerator.new() # dado de la arena (semilla fija: sale siempre igual)
var m = {}                            # diccionario de materiales: m.adoquin, m.blanco...
var mallas_compartidas = {}           # mallas fusionadas idénticas (se reutilizan)


# ================================================================ ayudas para armar nodos
# Agrega un nodo 'n' como hijo de 'padre', le pone nombre, posición y giro (en grados).
# 'owner = raiz' es lo que hace que el nodo se guarde dentro del .tscn al final.
func nodo(padre, n, nombre, pos = Vector3.ZERO, rot = Vector3.ZERO):
	n.name = nombre
	padre.add_child(n, true)
	n.owner = raiz
	n.position = pos
	n.rotation_degrees = rot
	return n


# Crea un MeshInstance3D con la malla 'mesh' y el material 'mat'. sombra=false: no proyecta sombra (ahorra FPS en cosas pequeñas o planas).
func malla(padre, nombre, mesh, mat, pos, rot = Vector3.ZERO, sombra = true):
	var mi = MeshInstance3D.new()
	if mat != null:
		mesh.material = mat
	mi.mesh = mesh
	if not sombra:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return nodo(padre, mi, nombre, pos, rot)


# Igual que malla(), pero para mallas que ya traen su material adentro (las hechas a mano con SurfaceTool).
func malla_lista(padre, nombre, mesh, pos = Vector3.ZERO, rot = Vector3.ZERO, sombra = true):
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	if not sombra:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return nodo(padre, mi, nombre, pos, rot)


# Caja de tamaño 'tam' centrada en 'pos'. Es la pieza básica de casi todos los edificios.
func caja(padre, nombre, pos, tam, mat, rot = Vector3.ZERO, sombra = true):
	var bm = BoxMesh.new()
	bm.size = tam
	return malla(padre, nombre, bm, mat, pos, rot, sombra)


# Caja definida por dos esquinas opuestas (desde, hasta) en vez de centro y tamaño. Más fácil para medir sobre el plano.
func bloque(padre, nombre, desde, hasta, mat, sombra = true):
	return caja(padre, nombre, (desde + hasta) * 0.5, (hasta - desde).abs(), mat, Vector3.ZERO, sombra)


# Cuadro vertical (QuadMesh) que mira hacia +z. Se usa para letreros, murales y vidrios: la imagen sale completa, sin los cortes de una caja.
func lamina(padre, nombre, pos, tam, mat, rot = Vector3.ZERO, sombra = false):
	var q = QuadMesh.new()
	q.size = tam
	return malla(padre, nombre, q, mat, pos, rot, sombra)


# Rectángulo horizontal (PlaneMesh) de tamaño 'tam' en el plano x-z. Sirve para suelos y sombras.
func plano(padre, nombre, pos, tam, mat, rot = Vector3.ZERO, sombra = false):
	var p = PlaneMesh.new()
	p.size = tam
	return malla(padre, nombre, p, mat, pos, rot, sombra)


# Plano horizontal definido por sus límites (x0, x1, z0, z1) a la altura y.
func piso(padre, nombre, x0, x1, z0, z1, y, mat):
	return plano(padre, nombre, Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5), Vector2(absf(x1 - x0), absf(z1 - z0)), mat)


# Cilindro o cono (si los radios son distintos). Pocos lados (10 por defecto) porque a la distancia no se nota y cuesta menos.
func cilindro(padre, nombre, pos, r_arriba, r_abajo, alto, mat, rot = Vector3.ZERO, lados = 10, sombra = true):
	var c = CylinderMesh.new()
	c.top_radius = r_arriba
	c.bottom_radius = r_abajo
	c.height = alto
	c.radial_segments = lados
	c.rings = 1
	return malla(padre, nombre, c, mat, pos, rot, sombra)


# Nodo vacío (Node3D) para agrupar piezas y moverlas juntas. También ordena el árbol de la escena.
func grupo(padre, nombre, pos = Vector3.ZERO, rot = Vector3.ZERO):
	return nodo(padre, Node3D.new(), nombre, pos, rot)


# Mancha oscura y suave en el piso que finge la sombra de contacto de un objeto (barata: un solo plano con textura).
func sombra_blob(padre, pos, tx, tz):
	plano(padre, "Sombra", pos, Vector2(tx, tz), m.sombra)


# ================================================================ mallas hechas a mano
# ================================================================ mallas hechas a mano
# Agrega un triángulo con la cara hacia 'n' (Godot dibuja la cara de adelante en sentido horario)
func tri(st, a, b, c, n, ua, ub, uc, na = null, nb = null, nc = null):
	# Godot dibuja la cara de adelante cuando los puntos van en sentido horario visto de frente.
	# Si el triángulo quedó al revés (su normal calculada apunta contra 'n'), se intercambian b y c
	# (y sus UV y normales) para que la cara visible sea la que queremos.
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


# Dibuja un cuadrilátero como dos triángulos. Los puntos a, b, c, d van en orden alrededor del cuadro.
func cuad(st, a, b, c, d, n, ua = Vector2(0, 1), ub = Vector2(1, 1), uc = Vector2(1, 0), ud = Vector2(0, 0)):
	tri(st, a, b, c, n, ua, ub, uc)
	tri(st, a, c, d, n, ua, uc, ud)


# Termina una malla hecha con SurfaceTool: calcula las tangentes (para el normal map), la convierte en ArrayMesh y le pone el material.
func cerrar(st, mat, malla_base = null):
	st.generate_tangents()
	var mm = st.commit(malla_base)
	mm.surface_set_material(mm.get_surface_count() - 1, mat)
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


# ================================================================ polígonos del plano trazado
func pts2(p):
	var r = PackedVector2Array()
	for q in p:
		r.append(Vector2(q[0], q[1]))
	return r


# Área de un polígono con signo: positiva si sus puntos van en sentido antihorario, negativa si van al revés. Sirve para saber hacia dónde mira cada pared.
func area_firmada(pts):
	var a = 0.0
	for i in pts.size():
		var p = pts[i]
		var q = pts[(i + 1) % pts.size()]
		a += p.x * q.y - q.x * p.y
	return a * 0.5


# Tapa horizontal de un polígono (x, z) a la altura y
func tapa_poligono(padre, nombre, pts, y, mat, sombra = false):
	# TRIANGULACIÓN: una malla solo sabe dibujar triángulos. Geometry2D.triangulate_polygon recibe
	# los puntos del polígono (x, z) y devuelve una lista de índices de 3 en 3: cada trío es un triángulo.
	# Así un contorno trazado de la foto satelital se convierte en el suelo de la plaza.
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
	# Si el polígono va en sentido antihorario el área es positiva. Con eso se sabe hacia qué lado
	# mira cada pared (hacia afuera del polígono) sin importar en qué orden se trazaron los puntos.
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
		# Normal de la pared: el borde 'e' girado 90°, normalizado y con el sentido corregido.
		var n2 = Vector2(e.y, -e.x).normalized() * sentido
		var n = Vector3(n2.x, 0, n2.y)
		var u0 = largo_acum / 4.0
		var u1 = (largo_acum + e.length()) / 4.0
		cuad(st, Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y), n,
			Vector2(u0, (y1 - y0) / 4.0), Vector2(u1, (y1 - y0) / 4.0), Vector2(u1, 0), Vector2(u0, 0))
		largo_acum += e.length()
	return malla_lista(padre, nombre, cerrar(st, mat), Vector3.ZERO, Vector3.ZERO, sombra)


# Devuelve true si el punto 'p' está dentro de alguno de los polígonos de 'lista'.
func en_poligono(p, lista):
	for q in lista:
		if Geometry2D.is_point_in_polygon(p, q):
			return true
	return false


# ================================================================ fusionar mallas quietas
# ================================================================ fusionar mallas quietas
# Junta las mallas de un grupo que comparten material: cientos de dibujos en vez de miles.
func fusionar(g):
	# FUSIONAR: junta todas las mallas del grupo que usan el mismo material (y la misma opción de
	# sombra) en una sola malla. Antes: miles de objetos = miles de dibujos por cuadro. Después:
	# unas decenas. Las piezas ya no se pueden mover por separado (por eso solo se fusiona lo quieto).
	# Pasos: 1) recorrer las mallas y pasar cada una a las coordenadas del grupo, 2) agruparlas por
	# material con SurfaceTool.append_from, 3) borrar las originales, 4) crear una malla nueva por material.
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
		# Si dos grupos dan exactamente la misma malla, se reutiliza una sola (ahorra memoria).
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


# Después de fusionar, borra los nodos que quedaron sin hijos (grupos vacíos) para que la escena no cargue nodos inútiles.
func borrar_vacios(n):
	for h in n.get_children():
		borrar_vacios(h)
		if h.get_child_count() == 0 and h.get_class() == "Node3D" and h.get_script() == null:
			n.remove_child(h)
			h.free()
