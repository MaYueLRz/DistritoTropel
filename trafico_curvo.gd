extends Node3D

# Mueve a sus hijos (carros, taxis, buses) por una calle curva. La calle es la lista de puntos 'puntos'
# (de oeste a este o de sur a norte, como se dibujó). Los vehículos miran hacia +x en su modelo.
# 'sentido' = 1 recorre los puntos en orden y = -1 en sentido contrario; siempre van por la derecha.
# Cuando llegan al final de la calle vuelven al otro extremo. Nunca se montan sobre el de adelante.

@export var puntos: PackedVector3Array
@export var sentido = 1
@export var carril = 2.4          # metros desde el centro de la calle hasta el centro de su carril
@export var velocidad = 9.0       # metros por segundo
@export var espacio = 2.5         # metros libres con el de adelante
@export var aceleracion = 3.0
@export var frenado = 4.0
@export var altura = 0.2

var acum = PackedFloat32Array()
var largo_total = 0.0
var vehiculos = []


func _ready():
	acum.append(0.0)
	for i in range(1, puntos.size()):
		acum.append(acum[i - 1] + puntos[i].distance_to(puntos[i - 1]))
	largo_total = acum[acum.size() - 1]
	vehiculos = get_children()
	var n = vehiculos.size()
	for i in n:
		var v = vehiculos[i]
		v.set_meta("p", largo_total * float(i) / maxf(n, 1.0))   # reparte los carros a lo largo de la calle
		v.set_meta("rapidez", 0.0)
	_colocar_todos()


func _physics_process(delta):
	if vehiculos.size() == 0:
		return
	var orden = vehiculos.duplicate()
	orden.sort_custom(func(a, b): return a.get_meta("p") < b.get_meta("p"))
	var n = orden.size()
	for i in n:
		var v = orden[i]
		var delante = orden[(i + 1) % n]
		var deseada = velocidad * v.get_meta("factor", 1.0)
		if n > 1:
			var hueco = fposmod(delante.get_meta("p") - v.get_meta("p"), largo_total) \
				- (v.get_meta("largo", 4.0) + delante.get_meta("largo", 4.0)) * 0.5 - espacio
			if hueco <= 0.0:
				deseada = 0.0
			else:
				deseada = minf(deseada, sqrt(2.0 * frenado * hueco) + delante.get_meta("rapidez", 0.0))
		var actual = v.get_meta("rapidez")
		var cambio = aceleracion if deseada > actual else 9.0
		var rapidez = move_toward(actual, deseada, cambio * delta)
		v.set_meta("rapidez", rapidez)
		v.set_meta("p", fposmod(v.get_meta("p") + rapidez * delta, largo_total))
	_colocar_todos()


func _colocar_todos():
	for v in vehiculos:
		_colocar(v)


func _colocar(v):
	var p = v.get_meta("p")
	if sentido < 0:
		p = largo_total - p
	var i = _indice(p)
	var a = puntos[i]
	var b = puntos[mini(i + 1, puntos.size() - 1)]
	var tramo = acum[mini(i + 1, acum.size() - 1)] - acum[i]
	var t = 0.0 if tramo <= 0.0 else (p - acum[i]) / tramo
	var pos = a.lerp(b, t)
	var tangente = b - a
	tangente.y = 0.0
	if tangente.length() < 0.001:
		return
	tangente = tangente.normalized()
	var adelante = tangente * sentido
	var derecha = adelante.cross(Vector3.UP)
	var base = Basis(adelante, Vector3.UP, derecha)
	v.transform = Transform3D(base, Vector3(pos.x, altura, pos.z) + derecha * carril)


func _indice(p):
	var lo = 0
	var hi = acum.size() - 2
	while lo < hi:
		var mid = (lo + hi + 1) / 2
		if acum[mid] <= p:
			lo = mid
		else:
			hi = mid - 1
	return lo
