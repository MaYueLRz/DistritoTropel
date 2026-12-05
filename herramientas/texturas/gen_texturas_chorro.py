# Texturas de la arena Chorro de Quevedo (herramienta, no va en el repo del juego).
# Todo se genera aquí con código; solo se reutilizan las fotos CC0 y el grafiti que ya estaban en el repo.
# Uso: python3 gen_texturas_chorro.py <carpeta_repo> ['funcion();otra()']
import sys, os, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage
from scipy.spatial import cKDTree

REPO = sys.argv[1] if len(sys.argv) > 1 else "/home/claude/v4"
SAL = os.path.join(REPO, "arenas/chorro_quevedo")
os.makedirs(SAL, exist_ok=True)
ANTON = "/home/claude/entrega/herramientas/Anton-Regular.ttf"
INTER_B = "/usr/share/fonts/opentype/inter/Inter-Bold.otf"
INTER_X = "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf"
if not os.path.exists(INTER_X):
    INTER_X = INTER_B
rng = np.random.default_rng(1538)
random.seed(1538)


def guardar(nombre, arr, jpg=True, calidad=88):
    if isinstance(arr, np.ndarray):
        arr = np.clip(arr, 0, 255).astype(np.uint8)
        im = Image.fromarray(arr)
    else:
        im = arr
    if jpg and im.mode == "RGB":
        im.save(os.path.join(SAL, nombre + ".jpg"), quality=calidad, optimize=True)
    else:
        im.save(os.path.join(SAL, nombre + ".png"), optimize=True)
    print("ok", nombre, im.size, im.mode)


def ruido(h, w, escala, octavas=4, semilla=None):
    r = np.random.default_rng(semilla if semilla is not None else rng.integers(1 << 30))
    total = np.zeros((h, w))
    amp, suma = 1.0, 0.0
    for o in range(octavas):
        ch = max(2, int(h / escala * (2 ** o)))
        cw = max(2, int(w / escala * (2 ** o)))
        base = r.random((ch, cw))
        base = np.tile(base, (3, 3))
        z = ndimage.zoom(base, (h * 3 / base.shape[0], w * 3 / base.shape[1]), order=3, mode="wrap")
        z = z[h:2 * h, w:2 * w]
        total += amp * z
        suma += amp
        amp *= 0.5
    total /= suma
    total = (total - total.min()) / (total.max() - total.min() + 1e-9)
    return total


def normal_de_altura(alto, fuerza=4.0):
    gy, gx = np.gradient(alto)
    nx = -gx * fuerza
    ny = gy * fuerza
    nz = np.ones_like(alto)
    l = np.sqrt(nx * nx + ny * ny + nz * nz)
    n = np.stack([nx / l, ny / l, nz / l], -1)
    return (n * 0.5 + 0.5) * 255


def hash2(a, b, s=0):
    v = np.sin(a * 12.9898 + b * 78.233 + s * 37.719) * 43758.5453
    return v - np.floor(v)


# ------------------------------------------------------------------ empedrado colonial (piedras redondeadas)
def voronoi_celdas(px, n, jitter=0.38, semilla=3):
    r = np.random.default_rng(semilla)
    gi, gj = np.meshgrid(np.arange(n), np.arange(n), indexing="ij")
    pts = np.stack([(gj + 0.5 + r.uniform(-jitter, jitter, gj.shape)) / n, (gi + 0.5 + r.uniform(-jitter, jitter, gi.shape)) / n], -1).reshape(-1, 2)
    ids = np.arange(n * n)
    # copias a los lados para que se repita sin costura
    todos, todos_id = [], []
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            todos.append(pts + np.array([dx, dy]))
            todos_id.append(ids)
    todos = np.concatenate(todos)
    todos_id = np.concatenate(todos_id)
    arbol = cKDTree(todos)
    ys, xs = np.mgrid[0:px, 0:px]
    q = np.stack([(xs.ravel() + 0.5) / px, (ys.ravel() + 0.5) / px], -1)
    d, i = arbol.query(q, k=2)
    d1 = d[:, 0].reshape(px, px)
    d2 = d[:, 1].reshape(px, px)
    celda = todos_id[i[:, 0]].reshape(px, px)
    return d1, d2, celda


def empedrado():
    px, metros = 2048, 4.0
    n = 17  # ~23 cm por piedra
    d1, d2, celda = voronoi_celdas(px, n)
    ppm = px / metros
    sep = (d2 - d1) * metros  # distancia al borde de la piedra, en metros
    domo = np.clip(sep / 0.035, 0, 1)
    domo = domo ** 0.6
    t = hash2(celda, celda * 0.37, 4)
    t2 = hash2(celda, celda * 0.11, 9)
    paleta = np.array([(118, 112, 104), (132, 124, 112), (104, 100, 96), (142, 132, 118), (96, 94, 92), (126, 116, 104), (150, 140, 124)], dtype=np.float64)
    idx = np.clip((t * len(paleta)).astype(int), 0, len(paleta) - 1)
    base = paleta[idx] * (0.88 + 0.22 * t2)[..., None]
    grano = ruido(px, px, px / 80, 4)
    fino = rng.random((px, px))
    base *= (0.85 + 0.28 * grano)[..., None] * (0.94 + 0.1 * fino)[..., None]
    # cada piedra más clara arriba y más oscura en el borde
    base *= (0.74 + 0.30 * domo)[..., None]
    # juntas con tierra y algo de musgo
    tierra = np.array([70, 62, 52], dtype=np.float64) * (0.8 + 0.4 * ruido(px, px, px / 30, 3))[..., None]
    musgo = np.clip((ruido(px, px, px / 6, 4) - 0.62) / 0.22, 0, 1)
    tierra = tierra * (1 - 0.5 * musgo[..., None]) + np.array([60, 82, 40]) * 0.5 * musgo[..., None]
    m = np.clip((sep - 0.006) / 0.014, 0, 1)[..., None]
    rgb = base * m + tierra * (1 - m)
    # mugre general y manchas húmedas
    rgb *= (1 - 0.22 * np.clip(ruido(px, px, px / 3, 4) - 0.4, 0, 1) / 0.6)[..., None]
    humedo = np.clip((ruido(px, px, px / 5, 3) - 0.66) / 0.2, 0, 1)
    rgb *= (1 - 0.22 * humedo)[..., None]
    guardar("empedrado", rgb)
    alto = ndimage.gaussian_filter(domo + 0.08 * grano, 1.2)
    guardar("empedrado_n", normal_de_altura(alto, 7.0))
    rug = (0.78 + 0.18 * (1 - domo) + 0.05 * fino - 0.25 * humedo) * 255
    guardar("empedrado_r", np.repeat(rug[..., None], 3, -1))


def sillar():
    # bloques de piedra (pila de la fuente, escalones y zócalos): 2 m x 2 m
    px = 1024
    h = w = px
    ppm = px / 2.0
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float64)
    bh = 0.30 * ppm
    fila = np.floor(yy / bh)
    anchos = 0.42 + 0.22 * hash2(fila, fila * 0.7, 3)
    bw = anchos * ppm
    off = hash2(fila, fila, 8) * bw
    col = np.floor((xx + off) / bw)
    u = (xx + off) - col * bw
    v = yy - fila * bh
    borde = np.minimum(np.minimum(u, bw - u), np.minimum(v, bh - v))
    cara = np.clip((borde - 0.004 * ppm) / (0.01 * ppm), 0, 1)
    t = hash2(col, fila, 1)
    base = np.stack([128 + 24 * t, 124 + 22 * t, 114 + 18 * t], -1) * (0.9 + 0.2 * ruido(h, w, px / 25, 3))[..., None]
    base *= (0.9 + 0.14 * rng.random((h, w)))[..., None]
    base *= (0.78 + 0.22 * cara)[..., None]
    base *= (1 - 0.3 * np.clip((ruido(h, w, px / 6, 3) - 0.6) / 0.3, 0, 1))[..., None]
    guardar("sillar", base)
    guardar("sillar_n", normal_de_altura(ndimage.gaussian_filter(cara + 0.1 * ruido(h, w, 6, 2), 1.0), 5.0))


# ------------------------------------------------------------------ pared encalada, teja y madera
def pared_encalada():
    px = 1024  # 4 m
    base = 226 - 18 * ruido(px, px, px / 5, 4) - 10 * ruido(px, px, px / 40, 3)
    base += 6 * (rng.random((px, px)) - 0.5)
    rgb = np.stack([base * 1.0, base * 0.985, base * 0.95], -1)
    # chorreados de humedad y manchas
    ch = ruido(px, 64, 14, 3, semilla=11)
    ch = ndimage.zoom(ch, (1, px / 64), order=1)
    rgb *= (1 - 0.16 * np.clip(ch - 0.5, 0, 1) / 0.5)[..., None]
    # parches donde se cayó el revoque (se ve el ladrillo)
    img = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(img, "RGBA")
    for _ in range(5):
        x, y = rng.integers(0, px), rng.integers(0, px)
        pts = [(x + math.cos(a) * rng.uniform(18, 48), y + math.sin(a) * rng.uniform(14, 36)) for a in np.linspace(0, math.tau, 9)[:-1]]
        d.polygon(pts, fill=(158, 98, 74, 190))
    arr = np.asarray(img).astype(np.float64)
    guardar("pared_encalada", arr)
    alto = ndimage.gaussian_filter(rng.random((px, px)), 1.4) * 0.7 + ruido(px, px, px / 12, 3)
    guardar("pared_encalada_n", normal_de_altura(alto, 2.2))


def teja():
    px = 1024  # 2 m
    ppm = px / 2.0
    yy, xx = np.mgrid[0:px, 0:px].astype(np.float64)
    ancho = 0.17 * ppm  # ancho de cada canal
    alto_fila = 0.40 * ppm
    fila = np.floor(yy / alto_fila)
    off = (fila % 2) * ancho * 0.5
    col = np.floor((xx + off) / ancho)
    u = ((xx + off) - col * ancho) / ancho  # 0..1 a lo ancho del canal
    v = (yy - fila * alto_fila) / alto_fila  # 0..1 a lo largo
    curva = np.sin(np.pi * u)  # canal curvo
    t = hash2(col, fila, 6)
    t2 = hash2(col, fila, 17)
    paleta = np.array([(168, 82, 52), (150, 66, 44), (182, 98, 60), (138, 60, 42), (160, 74, 48)], dtype=np.float64)
    idx = np.clip((t * len(paleta)).astype(int), 0, len(paleta) - 1)
    base = paleta[idx] * (0.85 + 0.22 * t2)[..., None]
    base *= (0.62 + 0.45 * curva)[..., None]
    # sombra del traslape al final de cada teja
    base *= (1 - 0.45 * np.clip((v - 0.85) / 0.15, 0, 1))[..., None]
    base *= (0.9 + 0.2 * ruido(px, px, px / 30, 3))[..., None]
    musgo = np.clip((ruido(px, px, px / 5, 4) - 0.58) / 0.25, 0, 1)
    base = base * (1 - 0.65 * musgo[..., None]) + np.array([70, 88, 42]) * 0.65 * musgo[..., None] * (0.8 + 0.4 * rng.random((px, px)))[..., None]
    sucio = np.clip((ruido(px, px, px / 3, 3) - 0.5) / 0.5, 0, 1)
    base *= (1 - 0.2 * sucio)[..., None]
    guardar("teja", base)
    alto = curva * 0.8 - 0.25 * np.clip((v - 0.85) / 0.15, 0, 1) + 0.1 * rng.random((px, px))
    guardar("teja_n", normal_de_altura(ndimage.gaussian_filter(alto, 1.0), 4.0))


def madera():
    W, H = 512, 1024  # 1 m x 2 m (tablas verticales)
    ppm = W
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float64)
    n = 6
    tabla = np.floor(xx / (W / n))
    u = (xx % (W / n)) / (W / n)
    veta = ndimage.gaussian_filter(rng.random((H, W)), (60, 1.5))
    veta = (veta - veta.min()) / (veta.max() - veta.min())
    nudo = ruido(H, W, 120, 3)
    t = hash2(tabla, tabla, 2)
    base = (0.5 + 0.35 * veta + 0.18 * (nudo - 0.5))
    rgb = np.stack([base * (92 + 20 * t), base * (58 + 14 * t), base * (36 + 10 * t)], -1)
    rgb *= (1 - 0.5 * (np.minimum(u, 1 - u) < 0.02))[..., None]
    guardar("madera", rgb)
    guardar("madera_n", normal_de_altura(ndimage.gaussian_filter(veta * 0.6 + (np.minimum(u, 1 - u) > 0.03) * 0.7, 1.0), 3.0))


# ------------------------------------------------------------------ fachadas coloniales de dos pisos (8 m x 7 m)
def fachada(nombre, pared, zocalo, postigo, tipo, rotulo=None, rotulo_color=(30, 30, 30), rotulo_fondo=(240, 230, 200)):
    W, H = 1024, 896
    ppm = W / 8.0
    base = np.zeros((H, W, 3))
    ruid = 0.9 + 0.2 * ruido(H, W, 260, 3)
    fino = 0.95 + 0.1 * rng.random((H, W))
    for c in range(3):
        base[..., c] = pared[c] * ruid * fino
    # humedad que sube desde el piso
    yy = np.arange(H)[:, None]
    hum = np.clip((yy - H * 0.78) / (H * 0.22), 0, 1)
    base *= (1 - 0.22 * hum * (0.4 + ruido(H, W, 40, 3)))[..., None]
    # chorreados bajo el alero y bajo los balcones
    ch = ndimage.zoom(ruido(H, 90, 12, 3, semilla=hash((nombre, 1)) % 1000), (1, W / 90), order=1)
    base *= (1 - 0.14 * np.clip(ch - 0.55, 0, 1) / 0.45)[..., None]
    img = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(img, "RGBA")
    r = random.Random(hash(nombre) % 100000)

    def m(x):
        return x * ppm

    madera_c = (74, 46, 28)
    madera_c2 = (96, 62, 38)
    # franja bajo el alero (sombra) y cornisa entre pisos
    for k in range(int(m(0.35))):
        d.line([0, k, W, k], fill=(30, 20, 14, int(110 * (1 - k / m(0.35)))))
    y_cor = m(3.35)
    d.rectangle([0, y_cor, W, y_cor + m(0.16)], fill=tuple(int(v * 0.88) for v in pared) + (255,))
    d.rectangle([0, y_cor + m(0.16), W, y_cor + m(0.2)], fill=(40, 30, 24, 120))
    # zócalo
    y_z = m(7.0) - m(0.85)
    d.rectangle([0, y_z, W, H], fill=zocalo + (255,))
    d.rectangle([0, y_z - 4, W, y_z + 2], fill=tuple(int(v * 0.7) for v in zocalo) + (255,))

    def ventana(x, y, w, h, postigos=True, reja=False, vidrio=(70, 86, 98)):
        d.rectangle([x - 8, y - 8, x + w + 8, y + h + 8], fill=(238, 232, 218, 255))
        d.rectangle([x, y, x + w, y + h], fill=(32, 36, 40, 255))
        for k in range(int(h)):
            g = 1 - 0.55 * (k / h)
            d.line([x, y + k, x + w, y + k], fill=(int(vidrio[0] * g + 25), int(vidrio[1] * g + 22), int(vidrio[2] * g + 20), 255))
        d.line([x + w / 2, y, x + w / 2, y + h], fill=(238, 232, 218, 255), width=6)
        d.line([x, y + h * 0.5, x + w, y + h * 0.5], fill=(238, 232, 218, 255), width=5)
        if postigos:
            pw = w * 0.42
            for lado in (0, 1):
                px0 = x - pw - 8 if lado == 0 else x + w + 8
                d.rectangle([px0, y - 8, px0 + pw, y + h + 8], fill=postigo + (255,), outline=tuple(int(v * 0.6) for v in postigo) + (255,), width=3)
                for k in range(1, 6):
                    yy_ = y - 8 + k * (h + 16) / 6
                    d.line([px0 + 5, yy_, px0 + pw - 5, yy_], fill=tuple(int(v * 0.72) for v in postigo) + (255,), width=3)
        if reja:
            for s in range(0, int(w) + 1, 16):
                d.line([x + s, y, x + s, y + h], fill=(20, 20, 22, 255), width=4)
            for yy_ in (y + h * 0.3, y + h * 0.7):
                d.line([x - 4, yy_, x + w + 4, yy_], fill=(20, 20, 22, 255), width=4)
        # alféizar
        d.rectangle([x - 14, y + h + 8, x + w + 14, y + h + 18], fill=(176, 168, 156, 255))
        # maticas
        if r.random() < 0.45:
            for s in range(4):
                cx = x + w * (0.15 + 0.23 * s)
                d.ellipse([cx - 14, y + h - 22, cx + 14, y + h + 8], fill=(r.choice([(210, 50, 70), (240, 190, 40), (230, 120, 170), (250, 250, 250)]) + (255,)))
                d.ellipse([cx - 22, y + h - 6, cx + 22, y + h + 14], fill=(54, 100, 46, 255))

    def puerta_balcon(x, y, w, h):
        d.rectangle([x - 8, y - 8, x + w + 8, y + h + 8], fill=(238, 232, 218, 255))
        for lado in (0, 1):
            x0 = x + lado * w / 2
            d.rectangle([x0, y, x0 + w / 2, y + h], fill=postigo + (255,), outline=tuple(int(v * 0.55) for v in postigo) + (255,), width=3)
            d.rectangle([x0 + 8, y + 8, x0 + w / 2 - 8, y + h * 0.55], fill=(66, 84, 98, 255))
            d.line([x0 + w / 4, y + 8, x0 + w / 4, y + h * 0.55], fill=postigo + (255,), width=3)
            for k in range(1, 5):
                yy_ = y + h * 0.58 + k * (h * 0.42 - 8) / 5
                d.line([x0 + 8, yy_, x0 + w / 2 - 8, yy_], fill=tuple(int(v * 0.7) for v in postigo) + (255,), width=3)

    def puerta(x, y, w, h, arco=False):
        d.rectangle([x - 12, y - 12, x + w + 12, y + h + 4], fill=(224, 216, 200, 255))
        d.rectangle([x - 6, y - 6, x + w + 6, y + h + 4], fill=(36, 24, 16, 255))
        d.rectangle([x, y, x + w, y + h], fill=madera_c + (255,))
        if arco:
            d.pieslice([x - 6, y - w / 2 - 6, x + w + 6, y + w / 2 + 6], 180, 360, fill=(224, 216, 200, 255))
            d.pieslice([x, y - w / 2, x + w, y + w / 2], 180, 360, fill=madera_c + (255,))
        for lado in (0, 1):
            x0 = x + lado * w / 2
            d.rectangle([x0 + 6, y + 8, x0 + w / 2 - 6, y + h * 0.42], fill=madera_c2 + (255,), outline=(40, 26, 16, 255), width=3)
            d.rectangle([x0 + 6, y + h * 0.48, x0 + w / 2 - 6, y + h - 8], fill=madera_c2 + (255,), outline=(40, 26, 16, 255), width=3)
            for sy in range(int(y + 16), int(y + h - 12), 26):
                for sx in (x0 + 14, x0 + w / 2 - 14):
                    d.ellipse([sx - 3, sy - 3, sx + 3, sy + 3], fill=(150, 126, 70, 255))
        d.ellipse([x + w / 2 - 14, y + h * 0.5 - 6, x + w / 2 - 4, y + h * 0.5 + 4], fill=(205, 170, 70, 255))

    # segundo piso
    y2 = m(0.95)
    h2 = m(2.0)
    if tipo in ("balcones", "mixta"):
        puerta_balcon(m(1.2), y2 - m(0.1), m(1.5), h2 + m(0.1))
        puerta_balcon(m(5.3), y2 - m(0.1), m(1.5), h2 + m(0.1))
        ventana(m(3.4), y2 + m(0.2), m(1.2), m(1.3), postigos=False)
    else:
        ventana(m(1.1), y2, m(1.3), h2 - m(0.2))
        ventana(m(3.35), y2, m(1.3), h2 - m(0.2))
        ventana(m(5.6), y2, m(1.3), h2 - m(0.2))
    # primer piso
    y1 = m(3.9)
    if tipo == "balcones":
        puerta(m(0.9), y1 + m(0.2), m(1.5), m(2.6) - m(0.2), arco=True)
        ventana(m(3.4), y1 + m(0.6), m(1.4), m(1.5), postigos=False, reja=True)
        ventana(m(5.6), y1 + m(0.6), m(1.4), m(1.5), postigos=False, reja=True)
    elif tipo == "local":
        # gran vano de local (bar / café) con puerta doble y vitrina
        d.rectangle([m(0.8), y1 - m(0.1), m(7.2), m(7.0) - m(0.3)], fill=(30, 22, 18, 255))
        puerta(m(1.0), y1 + m(0.1), m(1.7), m(2.55), arco=False)
        d.rectangle([m(3.1), y1 + m(0.3), m(7.0), y1 + m(2.2)], fill=(52, 66, 76, 255), outline=(224, 216, 200, 255), width=8)
        for k in range(4):
            d.line([m(3.1) + (m(3.9)) * (k + 1) / 5, y1 + m(0.3), m(3.1) + (m(3.9)) * (k + 1) / 5, y1 + m(2.2)], fill=(224, 216, 200, 255), width=5)
        # luz cálida adentro
        for k in range(int(m(1.9))):
            d.line([m(3.1) + 8, y1 + m(0.3) + k, m(7.0) - 8, y1 + m(0.3) + k], fill=(250, 200, 120, int(50 + 70 * (1 - k / m(1.9)))))
    else:  # mixta
        puerta(m(0.9), y1 + m(0.2), m(1.5), m(2.6) - m(0.2), arco=False)
        puerta(m(5.8), y1 + m(0.2), m(1.5), m(2.6) - m(0.2), arco=True)
        ventana(m(3.4), y1 + m(0.6), m(1.5), m(1.5), postigos=False, reja=True)
    # rótulo pintado sobre la puerta o el vano
    if rotulo:
        f = ImageFont.truetype(ANTON, int(m(0.52)))
        tb = f.getbbox(rotulo)
        tw, th = tb[2] - tb[0], tb[3] - tb[1]
        cx = W / 2 if tipo == "local" else m(4.0)
        d.rectangle([cx - tw / 2 - 20, y_cor + m(0.3), cx + tw / 2 + 20, y_cor + m(0.3) + th + 24], fill=rotulo_fondo + (255,), outline=(30, 24, 20, 255), width=4)
        d.text((cx - tw / 2 - tb[0], y_cor + m(0.3) + 12 - tb[1]), rotulo, font=f, fill=rotulo_color + (255,))
    # faroles de hierro
    for x in (m(2.9), m(7.4)):
        d.line([x, y1 - 10, x, y1 + 30], fill=(20, 20, 22, 255), width=4)
        d.rectangle([x - 9, y1 + 18, x + 9, y1 + 52], fill=(250, 220, 140, 255), outline=(20, 20, 22, 255), width=3)
    arr = np.asarray(img).astype(np.float64)
    # parches de revoque caído
    alto = np.ones((H, W))
    guardar(nombre, arr)


def ermita_fachada():
    W, H = 1024, 804  # 7 m x 5.5 m
    ppm = W / 7.0
    base = 236 - 14 * ruido(H, W, 180, 4) - 8 * ruido(H, W, 25, 3)
    rgb = np.stack([base, base * 0.99, base * 0.96], -1)
    ch = ndimage.zoom(ruido(H, 70, 10, 3, semilla=5), (1, W / 70), order=1)
    rgb *= (1 - 0.14 * np.clip(ch - 0.55, 0, 1) / 0.45)[..., None]
    img = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(img, "RGBA")

    def m(x):
        return x * ppm

    # zócalo de piedra
    d.rectangle([0, m(5.0), W, H], fill=(150, 142, 130, 255))
    for k in range(0, int(W), 70):
        d.line([k, m(5.0), k, H], fill=(110, 104, 94, 255), width=2)
    d.line([0, m(5.25), W, m(5.25)], fill=(110, 104, 94, 255), width=2)
    # puerta de arco con tachuelas
    x, y, w, h = m(2.65), m(2.2), m(1.7), m(2.8)
    d.rectangle([x - 14, y - w / 2 - 14, x + w + 14, y + h], fill=(206, 198, 184, 255))
    d.rectangle([x, y, x + w, y + h], fill=(70, 44, 26, 255))
    d.pieslice([x, y - w / 2, x + w, y + w / 2], 180, 360, fill=(70, 44, 26, 255))
    for lado in (0, 1):
        x0 = x + lado * w / 2
        for k in range(5):
            d.line([x0 + 6, y - w / 4 + k * (h + w / 4) / 5, x0 + w / 2 - 6, y - w / 4 + k * (h + w / 4) / 5], fill=(40, 24, 14, 255), width=3)
        for sy in range(int(y - w / 5), int(y + h - 10), 30):
            for sx in (x0 + 16, x0 + w / 2 - 16):
                d.ellipse([sx - 3, sy - 3, sx + 3, sy + 3], fill=(160, 134, 76, 255))
    d.line([x + w / 2, y - w / 2, x + w / 2, y + h], fill=(30, 18, 10, 255), width=4)
    # óculo y ventanas laterales pequeñas
    cx, cy, r = W / 2, m(1.05), m(0.42)
    d.ellipse([cx - r - 12, cy - r - 12, cx + r + 12, cy + r + 12], fill=(206, 198, 184, 255))
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(46, 58, 70, 255))
    d.line([cx - r, cy, cx + r, cy], fill=(206, 198, 184, 255), width=5)
    d.line([cx, cy - r, cx, cy + r], fill=(206, 198, 184, 255), width=5)
    for xx in (m(0.9), m(5.6)):
        d.rectangle([xx - 10, m(2.6) - 10, xx + m(0.5) + 10, m(3.7) + 10], fill=(206, 198, 184, 255))
        d.rectangle([xx, m(2.6), xx + m(0.5), m(3.7)], fill=(40, 48, 58, 255))
        for s in range(0, int(m(0.5)), 14):
            d.line([xx + s, m(2.6), xx + s, m(3.7)], fill=(20, 20, 22, 255), width=3)
    # molduras
    d.rectangle([0, 0, W, 14], fill=(210, 202, 190, 255))
    d.rectangle([0, m(0.2), W, m(0.2) + 8], fill=(214, 206, 194, 255))
    # nicho con una cruz pequeña
    d.rectangle([cx - 20, m(1.75) - 8, cx + 20, m(1.75) + 40], fill=(196, 188, 174, 255))
    guardar("ermita_fachada", np.asarray(img).astype(np.float64))


# ------------------------------------------------------------------ mural grande de la pared de la fuente (10 m x 4.5 m)
def mural_chorro():
    W, H = 2048, 922
    yy = np.linspace(0, 1, H)[:, None].repeat(W, 1)
    rgb = np.stack([28 + 50 * yy, 60 + 60 * yy, 130 + 50 * (1 - yy)], -1)
    img = Image.fromarray(rgb.astype(np.uint8))
    d = ImageDraw.Draw(img, "RGBA")
    # montañas
    for capa, col in enumerate([(30, 90, 90), (24, 120, 90), (20, 70, 60)]):
        pts = [(0, H)]
        for x in range(0, W + 1, 64):
            pts.append((x, H * (0.55 + 0.1 * capa) - 120 * math.sin(x / 260 + capa * 2) - 60 * math.sin(x / 110 + capa)))
        pts.append((W, H))
        d.polygon(pts, fill=col + (255,))
    # sol grande con rayos (geometría muisca estilizada)
    cx, cy, R = W * 0.5, H * 0.38, 190
    for k in range(24):
        a = k / 24 * math.tau
        a2 = a + 0.1
        d.polygon([(cx + math.cos(a) * R * 1.1, cy + math.sin(a) * R * 1.1), (cx + math.cos(a) * R * 1.9, cy + math.sin(a) * R * 1.9),
                   (cx + math.cos(a2) * R * 1.1, cy + math.sin(a2) * R * 1.1)], fill=(250, 190, 40, 255), outline=(60, 20, 10, 255))
    d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=(250, 210, 60, 255), outline=(60, 20, 10, 255), width=8)
    d.ellipse([cx - R * 0.72, cy - R * 0.72, cx + R * 0.72, cy + R * 0.72], fill=(240, 120, 40, 255), outline=(60, 20, 10, 255), width=6)
    # rostro sencillo dentro del sol
    d.ellipse([cx - 70, cy - 40, cx - 20, cy + 6], fill=(40, 20, 20, 255))
    d.ellipse([cx + 20, cy - 40, cx + 70, cy + 6], fill=(40, 20, 20, 255))
    d.polygon([(cx - 14, cy + 6), (cx + 14, cy + 6), (cx, cy + 56)], fill=(160, 40, 30, 255), outline=(40, 20, 20, 255))
    d.arc([cx - 70, cy + 40, cx + 70, cy + 110], 10, 170, fill=(40, 20, 20, 255), width=10)
    # colibríes
    def colibri(x, y, esc, c1, c2):
        d.polygon([(x, y), (x - 90 * esc, y - 50 * esc), (x - 40 * esc, y + 10 * esc)], fill=c1 + (255,), outline=(20, 20, 20, 255))
        d.polygon([(x, y), (x + 90 * esc, y - 60 * esc), (x + 40 * esc, y + 14 * esc)], fill=c1 + (255,), outline=(20, 20, 20, 255))
        d.ellipse([x - 38 * esc, y - 18 * esc, x + 38 * esc, y + 24 * esc], fill=c2 + (255,), outline=(20, 20, 20, 255), width=3)
        d.ellipse([x + 30 * esc, y - 28 * esc, x + 62 * esc, y + 2 * esc], fill=c2 + (255,), outline=(20, 20, 20, 255), width=3)
        d.line([(x + 60 * esc, y - 14 * esc), (x + 130 * esc, y - 8 * esc)], fill=(20, 20, 20, 255), width=4)
        d.polygon([(x - 36 * esc, y + 4 * esc), (x - 110 * esc, y + 40 * esc), (x - 70 * esc, y + 4 * esc)], fill=c1 + (255,), outline=(20, 20, 20, 255))
    colibri(W * 0.2, H * 0.3, 1.5, (60, 200, 120), (30, 140, 200))
    colibri(W * 0.82, H * 0.24, 1.3, (230, 60, 110), (250, 150, 40))
    # flores grandes
    cols = [(235, 60, 110), (250, 150, 40), (250, 220, 60), (230, 40, 50), (180, 80, 210), (60, 180, 230)]
    for _ in range(18):
        x, y = rng.integers(60, W - 60), rng.integers(int(H * 0.55), H - 40)
        Rr = rng.integers(40, 100)
        c = random.choice(cols)
        n = 7
        for k in range(n):
            a = k / n * math.tau
            px_, py_ = x + math.cos(a) * Rr * 0.55, y + math.sin(a) * Rr * 0.55
            pts = []
            for s in range(14):
                t = s / 14 * math.tau
                ex, ey = math.cos(t) * Rr * 0.5, math.sin(t) * Rr * 0.26
                pts.append((px_ + ex * math.cos(a) - ey * math.sin(a), py_ + ex * math.sin(a) + ey * math.cos(a)))
            d.polygon(pts, fill=c + (255,), outline=(25, 15, 30, 255))
        d.ellipse([x - Rr * 0.2, y - Rr * 0.2, x + Rr * 0.2, y + Rr * 0.2], fill=(250, 210, 50, 255), outline=(60, 30, 10, 255), width=3)
    # greca en la parte de abajo
    for k in range(0, W, 64):
        d.rectangle([k, H - 40, k + 32, H - 8], fill=(20, 20, 20, 255))
        d.rectangle([k + 32, H - 40, k + 64, H - 8], fill=(240, 220, 120, 255))
    arr = np.asarray(img).astype(np.float64) * (0.9 + 0.14 * ruido(H, W, 90, 3))[..., None]
    guardar("mural_chorro", arr)


# ------------------------------------------------------------------ banderas de países en cuerdas
def banderas():
    W, H = 4096, 160
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    fw, fh, sep = 118, 88, 14

    def horiz(cols, pesos=None):
        def f(x, y):
            tot = sum(pesos or [1] * len(cols))
            yy = y
            for c, p in zip(cols, pesos or [1] * len(cols)):
                hh = fh * p / tot
                d.rectangle([x, yy, x + fw, yy + hh], fill=c + (255,))
                yy += hh
        return f

    def vert(cols):
        def f(x, y):
            for i, c in enumerate(cols):
                d.rectangle([x + i * fw / len(cols), y, x + (i + 1) * fw / len(cols), y + fh], fill=c + (255,))
        return f

    def brasil(x, y):
        d.rectangle([x, y, x + fw, y + fh], fill=(0, 150, 60, 255))
        d.polygon([(x + fw / 2, y + 8), (x + fw - 12, y + fh / 2), (x + fw / 2, y + fh - 8), (x + 12, y + fh / 2)], fill=(250, 220, 40, 255))
        d.ellipse([x + fw / 2 - 18, y + fh / 2 - 18, x + fw / 2 + 18, y + fh / 2 + 18], fill=(30, 60, 140, 255))

    def japon(x, y):
        d.rectangle([x, y, x + fw, y + fh], fill=(245, 245, 245, 255))
        d.ellipse([x + fw / 2 - 22, y + fh / 2 - 22, x + fw / 2 + 22, y + fh / 2 + 22], fill=(190, 20, 40, 255))

    def usa(x, y):
        for i in range(7):
            d.rectangle([x, y + i * fh / 7, x + fw, y + (i + 1) * fh / 7], fill=((190, 30, 45) if i % 2 == 0 else (245, 245, 245)) + (255,))
        d.rectangle([x, y, x + fw * 0.42, y + fh * 4 / 7], fill=(40, 50, 120, 255))

    def uk(x, y):
        d.rectangle([x, y, x + fw, y + fh], fill=(30, 50, 130, 255))
        d.line([x, y, x + fw, y + fh], fill=(245, 245, 245, 255), width=14)
        d.line([x + fw, y, x, y + fh], fill=(245, 245, 245, 255), width=14)
        d.rectangle([x + fw / 2 - 10, y, x + fw / 2 + 10, y + fh], fill=(245, 245, 245, 255))
        d.rectangle([x, y + fh / 2 - 10, x + fw, y + fh / 2 + 10], fill=(245, 245, 245, 255))
        d.rectangle([x + fw / 2 - 6, y, x + fw / 2 + 6, y + fh], fill=(200, 30, 45, 255))
        d.rectangle([x, y + fh / 2 - 6, x + fw, y + fh / 2 + 6], fill=(200, 30, 45, 255))

    col = (252, 209, 22), (0, 56, 147), (206, 17, 38)
    lista = [horiz(list(col), [2, 1, 1]), vert([(0, 104, 71), (245, 245, 245), (206, 17, 38)]), horiz([(116, 172, 223), (245, 245, 245), (116, 172, 223)]),
             horiz([(206, 17, 38), (245, 245, 245), (206, 17, 38)], [1, 2, 1]), brasil, vert([(0, 85, 164), (245, 245, 245), (239, 65, 53)]),
             horiz([(0, 0, 0), (221, 0, 0), (255, 206, 0)]), horiz([(170, 21, 27), (241, 191, 0), (170, 21, 27)], [1, 2, 1]), usa, japon,
             vert([(0, 146, 70), (245, 245, 245), (206, 43, 55)]), horiz(list(col), [2, 1, 1]), uk,
             horiz([(206, 17, 38), (245, 245, 245), (0, 56, 147)]), horiz([(0, 56, 147), (245, 245, 245), (206, 17, 38)], [1, 1, 1]), horiz([(206, 17, 38), (0, 122, 61), (252, 209, 22)])]
    x = 20
    i = 0
    while x + fw < W - 10:
        lista[i % len(lista)](x, 40)
        # pliegue de sombra
        d.line([x + fw * 0.5, 40, x + fw * 0.5, 40 + fh], fill=(0, 0, 0, 40), width=3)
        x += fw + sep
        i += 1
    d.line([0, 36, W, 36], fill=(30, 30, 30, 255), width=4)
    guardar("banderas", img, jpg=False)


# ------------------------------------------------------------------ letreros y tableros
def letrero_banda(nombre, texto, fondo, color, fuente=ANTON, tam=150, ancho=1024, alto=256, adorno=None, sub=None):
    img = Image.new("RGB", (ancho, alto), fondo)
    d = ImageDraw.Draw(img)
    d.rectangle([6, 6, ancho - 7, alto - 7], outline=tuple(int(v * 0.6) for v in color), width=6)
    f = ImageFont.truetype(fuente, tam)
    tb = f.getbbox(texto)
    tw, th = tb[2] - tb[0], tb[3] - tb[1]
    y = (alto - th) / 2 - tb[1] - (18 if sub else 0)
    d.text(((ancho - tw) / 2 - tb[0], y), texto, font=f, fill=color)
    if sub:
        f2 = ImageFont.truetype(INTER_B, int(tam * 0.28))
        tb2 = f2.getbbox(sub)
        d.text(((ancho - (tb2[2] - tb2[0])) / 2 - tb2[0], alto - (tb2[3] - tb2[1]) - 26), sub, font=f2, fill=color)
    arr = np.asarray(img).astype(np.float64) * (0.86 + 0.18 * ruido(alto, ancho, 70, 3))[..., None]
    guardar(nombre, arr)


def tablero_menu():
    W, H = 512, 768
    img = Image.new("RGB", (W, H), (34, 38, 36))
    d = ImageDraw.Draw(img)
    d.rectangle([10, 10, W - 11, H - 11], outline=(150, 112, 70), width=14)
    f1 = ImageFont.truetype(ANTON, 86)
    f2 = ImageFont.truetype(INTER_B, 44)
    d.text((40, 40), "CHICHA", font=f1, fill=(250, 232, 190))
    d.text((40, 140), "del día", font=f2, fill=(250, 200, 120))
    items = [("Chicha", "$6.000"), ("Cerveza", "$7.000"), ("Fritanga", "$18.000"), ("Tamal", "$12.000"), ("Aguapanela", "$4.000"), ("Tinto", "$2.500")]
    for i, (n, p) in enumerate(items):
        d.text((40, 230 + i * 78), n, font=f2, fill=(245, 245, 240))
        d.text((300, 230 + i * 78), p, font=f2, fill=(250, 220, 120))
        d.line([40, 230 + i * 78 + 56, W - 40, 230 + i * 78 + 56], fill=(110, 110, 100), width=2)
    arr = np.asarray(img).astype(np.float64) * (0.85 + 0.2 * ruido(H, W, 40, 3))[..., None]
    guardar("tablero_menu", arr)


def placa_plazoleta():
    W, H = 768, 256
    img = Image.new("RGB", (W, H), (26, 70, 120))
    d = ImageDraw.Draw(img)
    d.rectangle([8, 8, W - 9, H - 9], outline=(240, 240, 240), width=6)
    f1 = ImageFont.truetype(INTER_X, 54)
    f2 = ImageFont.truetype(INTER_B, 34)
    d.text((36, 38), "Plazoleta del", font=f2, fill=(240, 240, 240))
    d.text((36, 86), "CHORRO DE QUEVEDO", font=f1, fill=(255, 255, 255))
    d.text((36, 170), "Calle 13 con Carrera 2 · La Candelaria", font=f2, fill=(240, 220, 120))
    guardar("placa_plazoleta", img)


# ------------------------------------------------------------------ cerros orientales (panorama pintado)
def cerros():
    W, H = 4096, 768
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    u = np.arange(W) / W
    # la montaña grande queda frente al centro de la imagen (u = 0.5) y baja hacia los lados
    pico = np.exp(-((u - 0.5) ** 2) / (2 * 0.17 ** 2))
    base = 0.16 + 0.62 * pico
    cresta = base + 0.05 * ruido(1, W, 90, 4, semilla=3)[0] + 0.025 * ruido(1, W, 20, 3, semilla=4)[0]
    cresta = ndimage.gaussian_filter1d(cresta, 6)
    top = (H * (1 - cresta)).astype(int)
    arr = np.zeros((H, W, 4))
    yy = np.arange(H)[:, None]
    dentro = yy >= top[None, :]
    prof = (yy - top[None, :]) / H
    verde = np.array([42, 78, 46])
    oscuro = np.array([22, 48, 34])
    clar = np.array([112, 134, 76])
    bosque = ruido(H, W, 38, 4, semilla=8)
    claros = np.clip((ruido(H, W, 140, 3, semilla=9) - 0.55) / 0.25, 0, 1)
    col = verde * (0.75 + 0.5 * bosque)[..., None]
    col = col * (1 - 0.6 * claros[..., None]) + clar * 0.6 * claros[..., None] * (0.8 + 0.4 * bosque)[..., None]
    # eucaliptos: manchitas oscuras alargadas
    pun = rng.random((H, W)) > 0.985
    pun = ndimage.maximum_filter(pun, size=(5, 3))
    col = np.where(pun[..., None], oscuro * 0.8, col)
    # luz y bruma: más claro y azulado hacia abajo y hacia arriba de la cresta
    bruma = np.clip(1 - prof * 3.0, 0, 1)[..., None] * 0.35 + 0.1
    col = col * (1 - bruma) + np.array([176, 190, 202]) * bruma
    arr[..., :3] = col
    arr[..., 3] = np.where(dentro, 255, 0)
    # difuminar el borde superior y el pie
    alfa = ndimage.gaussian_filter(arr[..., 3], 1.4)
    pie = np.clip((H - yy) / (H * 0.18), 0, 1)
    arr[..., 3] = alfa * pie
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(img)
    # santuario de Monserrate: iglesita blanca y antena en la cima
    ci = int(W * 0.58)
    ty = int(top[ci])
    d.rectangle([ci - 22, ty - 34, ci + 22, ty], fill=(236, 232, 222, 255))
    d.polygon([(ci - 26, ty - 34), (ci, ty - 56), (ci + 26, ty - 34)], fill=(170, 80, 56, 255))
    d.rectangle([ci - 5, ty - 46, ci + 5, ty - 34], fill=(236, 232, 222, 255))
    ca = int(W * 0.47)
    ta = int(top[ca])
    d.line([ca, ta, ca, ta - 70], fill=(200, 200, 205, 255), width=4)
    d.line([ca - 10, ta - 20, ca + 10, ta - 20], fill=(200, 200, 205, 255), width=3)
    d.line([ca - 8, ta - 44, ca + 8, ta - 44], fill=(200, 200, 205, 255), width=3)
    # sendero que sube en zigzag
    pts = [(int(W * (0.52 + 0.012 * math.sin(k * 0.9))), int(top[int(W * 0.52)] + 25 + k * 14)) for k in range(30)]
    d.line(pts, fill=(160, 140, 100, 160), width=3)
    guardar("cerros_candelaria", img, jpg=False)


def barrio_ladera():
    # fila de casas que suben por la ladera, vista desde lejos (cartel para detrás de la ermita)
    W, H = 2048, 512
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    colores = [(236, 230, 214), (226, 184, 96), (92, 130, 168), (168, 204, 150), (214, 120, 90), (244, 214, 140), (236, 230, 214)]
    for fila in range(5):
        y0 = H - 40 - fila * 78
        x = -rng.integers(0, 60)
        while x < W:
            w = int(rng.integers(100, 190))
            h = int(rng.integers(60, 100))
            c = random.choice(colores)
            sombra = 1 - 0.1 * fila
            cc = tuple(int(v * sombra) for v in c)
            d.rectangle([x, y0 - h, x + w, y0], fill=cc + (255,), outline=(60, 50, 44, 255), width=2)
            d.polygon([(x - 8, y0 - h), (x + w * 0.5, y0 - h - 34), (x + w + 8, y0 - h)], fill=(150 - 10 * fila, 70, 46, 255), outline=(60, 30, 24, 255))
            for k in range(2):
                vx = x + w * (0.2 + 0.4 * k)
                d.rectangle([vx, y0 - h * 0.7, vx + 16, y0 - h * 0.7 + 22], fill=(40, 46, 56, 255))
            x += w + int(rng.integers(0, 10))
    arr = np.asarray(img).astype(np.float64)
    arr[..., 3] = ndimage.gaussian_filter(arr[..., 3], 0.8)
    guardar("barrio_ladera", Image.fromarray(arr.astype(np.uint8), "RGBA"), jpg=False)


def cobre():
    # piedra clara para el anillo de pelea (marca el límite en el suelo)
    px = 512
    base = 150 + 22 * ruido(px, px, 60, 3) + 12 * rng.random((px, px))
    rgb = np.stack([base, base * 0.97, base * 0.9], -1)
    guardar("anillo_piedra", rgb)


SOLO = sys.argv[2].split(";") if len(sys.argv) > 2 else None
if __name__ == "__main__" and SOLO:
    for nombre in SOLO:
        exec(nombre)
    sys.exit(0)
if __name__ == "__main__":
    empedrado()
    sillar()
    pared_encalada()
    teja()
    madera()
    blanco, ocre, azul, verde, terra, amar = (238, 234, 222), (224, 186, 112), (108, 146, 182), (146, 186, 140), (214, 128, 98), (242, 214, 136)
    fachada("fachada_0", blanco, (52, 70, 56), (46, 104, 70), "balcones")
    fachada("fachada_1", ocre, (92, 54, 40), (150, 52, 40), "mixta")
    fachada("fachada_2", azul, (40, 52, 70), (240, 232, 214), "balcones")
    fachada("fachada_3", amar, (96, 62, 40), (40, 96, 130), "mixta")
    fachada("fachada_4", terra, (58, 44, 38), (236, 228, 208), "balcones")
    fachada("fachada_5", verde, (60, 62, 52), (120, 62, 40), "mixta")
    fachada("fachada_bar_0", blanco, (58, 40, 30), (46, 104, 70), "local", rotulo="CHICHA Y CERVEZA", rotulo_color=(130, 30, 24))
    fachada("fachada_bar_1", ocre, (44, 52, 50), (150, 52, 40), "local", rotulo="CAFÉ & ARTESANÍAS", rotulo_color=(40, 60, 90))
    fachada("fachada_bar_2", azul, (60, 46, 40), (240, 232, 214), "local", rotulo="HOSTAL CANDELARIA", rotulo_color=(20, 20, 24), rotulo_fondo=(246, 220, 140))
    ermita_fachada()
    mural_chorro()
    banderas()
    letrero_banda("letrero_chicha", "CHICHA", (150, 38, 28), (255, 232, 180), sub="la de siempre")
    letrero_banda("letrero_cafe", "CAFÉ", (36, 52, 70), (250, 230, 170), sub="tinto · aromática · postres")
    letrero_banda("letrero_hostal", "HOSTAL", (246, 220, 140), (30, 30, 34), sub="camas desde $25.000")
    letrero_banda("letrero_arte", "ARTESANÍAS", (50, 104, 74), (252, 244, 214), tam=130)
    tablero_menu()
    placa_plazoleta()
    cerros()
    barrio_ladera()
    cobre()
