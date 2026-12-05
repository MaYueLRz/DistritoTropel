# Texturas de la arena Portal de Suba v4 (herramienta, no va en el repo del juego).
# Todo se genera aquí; las únicas fotos que se mezclan son las CC0 que ya están en el repo
# (concreto Concrete030 de ambientCG y ladrillo de Poly Haven) y los tags de grafiti del menú del juego.
# Uso: python3 gen_texturas_v4.py <carpeta_repo>
import sys, os, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops
from scipy import ndimage

REPO = sys.argv[1] if len(sys.argv) > 1 else "/home/claude/v4"
SAL = os.path.join(REPO, "arenas/portal_suba/v4")
FOTOS = os.path.join(REPO, "Animaciones y Personajes")
os.makedirs(SAL, exist_ok=True)
ANTON = "/home/claude/entrega/herramientas/Anton-Regular.ttf"
INTER_B = "/usr/share/fonts/opentype/inter/Inter-Bold.otf"
INTER_X = "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf"
if not os.path.exists(INTER_X):
    INTER_X = INTER_B
rng = np.random.default_rng(1145)
random.seed(1145)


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
    """Ruido fractal 0..1 que se repite en los bordes."""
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


# ------------------------------------------------------------------ adoquines
def adoquin(nombre, metros, largo, ancho, colores, junta_color, trabado=True, px=2048, rotar=False, sucio=1.0):
    h = w = px
    ppm = px / metros
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float64)
    bw, bh = largo * ppm, ancho * ppm
    fila = np.floor(yy / bh)
    off = (fila % 2) * bw * 0.5 if trabado else 0.0
    col = np.floor((xx + off) / bw)
    u = (xx + off) - col * bw
    v = yy - fila * bh
    j = 0.0035 * ppm  # media junta (arena fina)
    borde = np.minimum(np.minimum(u, bw - u), np.minimum(v, bh - v))
    ladrillo = np.clip((borde - j) / (0.006 * ppm), 0, 1)
    # color por ladrillo
    t = hash2(col, fila, 1)
    t2 = hash2(col, fila, 2)
    paleta = np.array(colores, dtype=np.float64)
    idx = np.clip((t * len(colores)).astype(int), 0, len(colores) - 1)
    base = paleta[idx]
    base = base * (0.9 + 0.2 * t2)[..., None]
    # grano y manchas dentro del ladrillo
    grano = ruido(h, w, px / 90, 3)
    fino = rng.random((h, w))
    base = base * (0.88 + 0.18 * grano)[..., None] * (0.95 + 0.08 * fino)[..., None]
    # esquinas gastadas: más claras/oscuras en el borde
    filo = np.clip(1 - (borde - j) / (0.02 * ppm), 0, 1)
    base = base * (1 - 0.18 * filo)[..., None]
    junta = np.array(junta_color, dtype=np.float64) * (0.8 + 0.4 * ruido(h, w, px / 40, 3))[..., None]
    col_rgb = base * ladrillo[..., None] + junta * (1 - ladrillo[..., None])
    # mugre: zonas grandes más oscuras, manchas y chicles
    mugre = ruido(h, w, px / 3, 4)
    col_rgb *= (1 - 0.22 * sucio * np.clip(mugre - 0.35, 0, 1) / 0.65)[..., None]
    manchas = ruido(h, w, px / 10, 4)
    col_rgb *= (1 - 0.16 * sucio * np.clip((manchas - 0.62) / 0.25, 0, 1))[..., None]
    n_chicles = int(260 * sucio * (metros / 4) ** 2)
    img = Image.fromarray(np.clip(col_rgb, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    for _ in range(n_chicles):
        x, y = rng.integers(0, w), rng.integers(0, h)
        r = rng.uniform(1.5, 4.5) * ppm / 512
        g = int(rng.uniform(70, 110))
        d.ellipse([x - r, y - r, x + r, y + r], fill=(g, g - 4, g - 6))
    col_rgb = np.asarray(img).astype(np.float64)
    alto = ladrillo * 0.8 + 0.2 * grano * ladrillo
    alto = ndimage.gaussian_filter(alto, 1.2)
    rug = (0.82 + 0.1 * (1 - ladrillo) + 0.06 * fino) * 255
    if rotar:
        col_rgb = np.rot90(col_rgb)
        alto = np.rot90(alto)
        rug = np.rot90(rug)
    guardar(nombre, col_rgb)
    guardar(nombre + "_n", normal_de_altura(alto, 6.0))
    guardar(nombre + "_r", np.repeat(rug[..., None], 3, -1))


# ------------------------------------------------------------------ asfalto
def asfalto():
    px, metros = 2048, 8.0
    h = w = px
    base = 62 + 14 * ruido(h, w, px / 6, 5) + 10 * ruido(h, w, px / 60, 3)
    piedra = rng.random((h, w))
    base += 38 * (piedra > 0.965) + 20 * (piedra > 0.93) - 10 * (piedra < 0.05)
    base = ndimage.gaussian_filter(base, 0.6)
    # parches de reparación más oscuros (rectangulares, como en Bogotá)
    img = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8)).convert("RGB")
    d = ImageDraw.Draw(img, "RGBA")
    for _ in range(7):
        x, y = rng.integers(0, w), rng.integers(0, h)
        a, b = rng.integers(80, 360), rng.integers(80, 300)
        d.rectangle([x, y, x + a, y + b], fill=(38, 38, 40, 150))
    # manchas de aceite
    for _ in range(40):
        x, y = rng.integers(0, w), rng.integers(0, h)
        r = rng.integers(10, 45)
        d.ellipse([x - r, y - r * 0.6, x + r, y + r * 0.6], fill=(20, 20, 22, 60))
    # grietas
    for _ in range(26):
        x, y = float(rng.integers(0, w)), float(rng.integers(0, h))
        ang = rng.uniform(0, math.tau)
        pts = [(x, y)]
        for k in range(rng.integers(10, 40)):
            ang += rng.normal(0, 0.45)
            x += math.cos(ang) * 9
            y += math.sin(ang) * 9
            pts.append((x, y))
        d.line(pts, fill=(22, 22, 24, 200), width=2)
    arr = np.asarray(img).astype(np.float64)
    tono = np.array([1.0, 1.0, 1.04])
    arr = arr * tono
    # desgaste más claro donde pasan las llantas (franjas a lo largo de x)
    yy = np.arange(h)[:, None]
    for c in [0.3, 0.7]:
        arr *= (1 + 0.07 * np.exp(-((yy / h - c) ** 2) / 0.003))[..., None]
    guardar("asfalto", arr)
    alto = ndimage.gaussian_filter(rng.random((h, w)), 0.8) + 0.3 * (piedra > 0.95)
    guardar("asfalto_n", normal_de_altura(alto, 2.5))


# ------------------------------------------------------------------ concreto en paneles (SuperCADE)
def concreto_paneles():
    foto = Image.open(os.path.join(FOTOS, "Mall+2_Concrete030_2K_Color.jpg")).convert("L").resize((1024, 1024))
    f = np.asarray(foto).astype(np.float64)
    f = (f - f.mean()) / (f.std() + 1e-6)
    px = 2048
    f = np.tile(f, (2, 2))
    base = 146 + 13 * f + 8 * (ruido(px, px, 400, 3) - 0.5)
    yy, xx = np.mgrid[0:px, 0:px]
    # paneles de 3 m x 1.5 m en una textura de 6 m x 6 m
    pw, ph = px / 2, px / 4
    pid = (xx // pw) * 10 + (yy // ph)
    var = hash2(pid, pid * 0.37, 5)
    base *= 0.95 + 0.09 * var
    # chorreados verticales que bajan desde cada junta horizontal
    chorro = ruido(px, 64, 30, 3, semilla=7)
    chorro = ndimage.zoom(chorro, (1, px / 64), order=1)
    dentro = (yy % ph) / ph
    base -= 16 * np.clip(chorro - 0.55, 0, 1) * (1 - dentro) ** 1.5
    # suciedad abajo (salpicadura) y juntas
    jx = np.minimum(xx % pw, pw - xx % pw)
    jy = np.minimum(yy % ph, ph - yy % ph)
    junta = (np.minimum(jx, jy) < 4)
    base[junta] = base[junta] * 0.55
    rgb = np.stack([base * 0.99, base * 1.0, base * 1.01], -1)
    guardar("concreto_paneles", rgb)
    alto = ndimage.gaussian_filter(f * 0.15 + (~junta) * 1.0, 1.0)
    guardar("concreto_paneles_n", normal_de_altura(alto, 3.0))


# ------------------------------------------------------------------ ladrillo de fachada con ventanas
def fachada_residencial(nombre, variante):
    foto = Image.open(os.path.join(FOTOS, "stacked_brick_wall_diff_2k.jpg")).convert("RGB")
    # tile de 7 m (2 ventanas) x 12 m (4 pisos) a 1024 x 1756 px
    W, H = 1024, 1756
    ppm = W / 7.0
    lad = foto.resize((int(foto.width * ppm * 2.0 / foto.width), int(foto.height * ppm * 2.0 / foto.width)))  # la foto cubre ~2 m
    base = Image.new("RGB", (W, H))
    for y in range(0, H, lad.height):
        for x in range(0, W, lad.width):
            base.paste(lad, (x, y))
    arr = np.asarray(base).astype(np.float64)
    tonos = [(1.0, 0.92, 0.86), (1.06, 0.9, 0.8), (0.95, 0.9, 0.88)]
    arr *= np.array(tonos[variante % 3])
    arr *= (0.9 + 0.2 * ruido(H, W, 300, 3))[..., None]
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    piso = H / 4
    cortinas = [(232, 226, 210), (190, 60, 50), (70, 90, 140), (230, 220, 170), (120, 120, 125), (240, 240, 240), (160, 110, 70)]
    for p in range(4):
        y0 = p * piso
        # placa de concreto entre pisos
        d.rectangle([0, y0, W, y0 + 0.22 * ppm], fill=(150, 146, 140))
        for b in range(2):
            cx = (b + 0.5) * W / 2
            ww, wh = 1.6 * ppm, 1.35 * ppm
            x0, y1 = cx - ww / 2, y0 + 0.95 * ppm
            # vano, marco blanco o gris
            marco = (235, 235, 232) if variante != 1 else (60, 60, 62)
            d.rectangle([x0 - 6, y1 - 6, x0 + ww + 6, y1 + wh + 6], fill=marco)
            # vidrio con reflejo del cielo (claro arriba, oscuro abajo)
            for k in range(int(wh)):
                t = k / wh
                g = int(150 - 95 * t)
                d.line([x0, y1 + k, x0 + ww, y1 + k], fill=(g - 6, g, g + 8))
            # cortina en parte de la ventana
            if random.random() < 0.8:
                c = random.choice(cortinas)
                lado = random.random() < 0.5
                cw = ww * random.uniform(0.3, 0.6)
                cx0 = x0 if lado else x0 + ww - cw
                d.rectangle([cx0, y1, cx0 + cw, y1 + wh], fill=c)
                for s in range(int(cw / 10)):
                    xs = cx0 + s * 10
                    d.line([xs, y1, xs, y1 + wh], fill=tuple(int(v * 0.85) for v in c))
            # divisiones de la ventana
            d.line([cx, y1, cx, y1 + wh], fill=marco, width=5)
            d.line([x0, y1 + wh * 0.35, x0 + ww, y1 + wh * 0.35], fill=marco, width=4)
            # alfeizar
            d.rectangle([x0 - 12, y1 + wh + 6, x0 + ww + 12, y1 + wh + 16], fill=(170, 166, 160))
            # rejas en el primer piso
            if p == 3 and variante != 2:
                for s in range(0, int(ww), 14):
                    d.line([x0 + s, y1, x0 + s, y1 + wh], fill=(30, 30, 32), width=3)
            # matas o ropa colgada a veces
            if random.random() < 0.15:
                d.rectangle([x0 + 10, y1 + wh - 30, x0 + 60, y1 + wh + 6], fill=(60, 110, 50))
    guardar(nombre, img)


# ------------------------------------------------------------------ vidrio de fachada (portal y locales)
def vidrio_cortina():
    W, H = 1024, 1024  # 6.4 m x 6.4 m
    ppm = W / 6.4
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float64)
    cielo = 175 - 70 * (yy / H) + 18 * (ruido(H, W, 200, 3) - 0.5)
    rgb = np.stack([cielo * 0.92, cielo * 0.98, cielo * 1.05], -1)
    # interior que se alcanza a ver abajo: más oscuro y con luces
    interior = np.clip((yy / H - 0.45) * 2.2, 0, 1)
    rgb *= (1 - 0.55 * interior)[..., None]
    img = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(img, "RGBA")
    # reflejos diagonales
    for _ in range(5):
        x = rng.integers(-200, W)
        d.polygon([(x, 0), (x + 90, 0), (x - 160, H), (x - 250, H)], fill=(255, 255, 255, 22))
    # parales cada 1.6 m y travesaños
    for k in range(5):
        x = k * 1.6 * ppm
        d.rectangle([x - 5, 0, x + 5, H], fill=(58, 60, 64, 255))
    for y in [0.0, 2.7, 4.6]:
        yp = H - y * ppm
        d.rectangle([0, yp - 5, W, yp + 5], fill=(58, 60, 64, 255))
    guardar("vidrio_cortina", img)


# ------------------------------------------------------------------ lámina ondulada (cubiertas)
def lamina_ondulada():
    W, H = 512, 512  # 2 m x 2 m
    xx = np.arange(W)[None, :].repeat(H, 0).astype(np.float64)
    onda = np.sin(xx / W * 2 * math.pi * 26)
    base = 168 + 20 * onda + 14 * (ruido(H, W, 120, 3) - 0.5)
    rgb = np.stack([base * 0.98, base, base * 1.02], -1)
    guardar("lamina_ondulada", rgb)
    guardar("lamina_ondulada_n", normal_de_altura(np.sin(xx / W * 2 * math.pi * 26) * 1.0, 3.0))


# ------------------------------------------------------------------ fachadas de los centros comerciales
def alpaso():
    W, H = 1024, 1024  # 8 m x 8 m
    ppm = W / 8
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float64)
    panel = np.floor(xx / ppm)
    base = 150 + 25 * hash2(panel, 3, 9)[..., None].squeeze() + 6 * (ruido(H, W, 200, 2) - 0.5)
    rgb = np.stack([base * 0.97, base, base * 1.03], -1)
    img = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    # perforaciones cuya densidad dibuja ondas (como la lámina perforada real)
    paso = 10
    for y in range(4, H, paso):
        for x in range(4, W, paso):
            dens = 0.5 + 0.5 * math.sin(x / W * 6.0 + y / H * 3.0) * math.cos(y / H * 4.0)
            r = 1.2 + 3.0 * dens
            d.ellipse([x - r, y - r, x + r, y + r], fill=(70, 74, 80))
    for k in range(9):
        d.line([k * ppm, 0, k * ppm, H], fill=(95, 98, 104), width=4)
    guardar("alpaso_paneles", img)


def imperial():
    W, H = 1024, 1024  # 7.2 m x 7.2 m, baldosas de 1.2 m
    ppm = W / 7.2
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float64)
    bid = np.floor(xx / (1.2 * ppm)) * 7 + np.floor(yy / (1.2 * ppm))
    v = hash2(bid, 1, 3)
    base = np.stack([224 + 0 * v, 212 + 4 * v, 184 + 6 * v], -1) * (0.95 + 0.06 * v)[..., None]
    base *= (0.93 + 0.1 * ruido(H, W, 300, 3))[..., None]
    jx = (xx % (1.2 * ppm)) < 3
    jy = (yy % (1.2 * ppm)) < 3
    base[jx | jy] *= 0.75
    guardar("imperial_baldosa", base)


# ------------------------------------------------------------------ letreros
def letrero_texto(nombre, texto, tam, fuente, color, fondo=None, pad=20, alto_img=None):
    f = ImageFont.truetype(fuente, tam)
    caja = f.getbbox(texto)
    w = caja[2] - caja[0] + 2 * pad
    h = (alto_img or (caja[3] - caja[1] + 2 * pad))
    img = Image.new("RGBA", (w, h), fondo or (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.text((pad - caja[0], (h - (caja[3] - caja[1])) / 2 - caja[1]), texto, font=f, fill=color)
    guardar(nombre, img, jpg=False)
    return img


def letrero_supercade():
    W, H = 2048, 256
    img = Image.new("RGB", (W, H), (22, 96, 168))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, 360, H], fill=(255, 255, 255))
    f1 = ImageFont.truetype(INTER_X, 70)
    d.text((40, 40), "BOGOTÁ", font=f1, fill=(22, 96, 168))
    f2 = ImageFont.truetype(INTER_B, 34)
    d.text((44, 140), "Alcaldía Mayor", font=f2, fill=(90, 90, 90))
    f3 = ImageFont.truetype(INTER_X, 150)
    d.text((440, 40), "SUPERCADE", font=f3, fill=(255, 255, 255))
    f4 = ImageFont.truetype(INTER_X, 90)
    d.text((1460, 92), "SUBA", font=f4, fill=(255, 255, 255))
    guardar("letrero_supercade", img)


def letrero_portal():
    W, H = 2048, 192
    img = Image.new("RGB", (W, H), (238, 238, 236))
    d = ImageDraw.Draw(img)
    d.rectangle([0, H - 26, W, H], fill=(186, 24, 34))
    d.rectangle([40, 24, 184, 168], fill=(186, 24, 34))
    ft = ImageFont.truetype(INTER_X, 120)
    d.text((70, 18), "T", font=ft, fill=(255, 255, 255))
    f = ImageFont.truetype(INTER_X, 118)
    d.text((240, 20), "PORTAL SUBA", font=f, fill=(60, 60, 64))
    f2 = ImageFont.truetype(INTER_B, 52)
    d.text((1300, 70), "Av. Suba con Av. Ciudad de Cali", font=f2, fill=(110, 110, 114))
    guardar("letrero_portal_v4", img)


def letrero_imperial():
    img = Image.new("RGBA", (2048, 300), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # emblema: corona simple de tres puntas
    d.polygon([(40, 250), (60, 70), (110, 170), (150, 40), (190, 170), (240, 70), (260, 250)], fill=(176, 26, 32))
    f = ImageFont.truetype(ANTON, 230)
    d.text((310, 10), "PLAZA IMPERIAL", font=f, fill=(176, 26, 32))
    guardar("letrero_imperial", img, jpg=False)


def letrero_alpaso():
    img = Image.new("RGBA", (1024, 300), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    f = ImageFont.truetype(INTER_X, 230)
    d.text((30, 0), "alpaso", font=f, fill=(255, 255, 255))
    f2 = ImageFont.truetype(INTER_B, 52)
    d.text((40, 236), "centro comercial", font=f2, fill=(255, 255, 255))
    guardar("letrero_alpaso", img, jpg=False)


def letrero_paradero():
    W, H = 512, 256
    img = Image.new("RGB", (W, H), (30, 104, 170))
    d = ImageDraw.Draw(img)
    f = ImageFont.truetype(INTER_X, 92)
    d.text((24, 20), "SITP", font=f, fill=(255, 255, 255))
    f2 = ImageFont.truetype(INTER_B, 34)
    d.text((26, 140), "Paradero  Portal Suba", font=f2, fill=(255, 255, 255))
    d.text((26, 190), "Rutas: 18-3  C11  E20", font=f2, fill=(255, 220, 90))
    guardar("letrero_sitp", img)


# ------------------------------------------------------------------ mural de flores (original)
def mural():
    W, H = 2048, 768
    yy = np.linspace(0, 1, H)[:, None].repeat(W, 1)
    rgb = np.stack([30 + 40 * yy, 40 + 30 * yy, 90 + 40 * (1 - yy)], -1)
    img = Image.fromarray(rgb.astype(np.uint8))
    d = ImageDraw.Draw(img, "RGBA")
    # manchas de fondo
    for _ in range(40):
        x, y, r = rng.integers(0, W), rng.integers(0, H), rng.integers(60, 200)
        c = random.choice([(40, 120, 110), (120, 60, 140), (200, 120, 40), (30, 70, 130)])
        d.ellipse([x - r, y - r, x + r, y + r], fill=c + (70,))
    # hojas
    for _ in range(70):
        x, y = rng.integers(0, W), rng.integers(H // 4, H)
        a = rng.uniform(0, math.tau)
        L = rng.integers(60, 160)
        p = [(x, y), (x + math.cos(a + 0.4) * L * 0.5, y + math.sin(a + 0.4) * L * 0.5),
             (x + math.cos(a) * L, y + math.sin(a) * L), (x + math.cos(a - 0.4) * L * 0.5, y + math.sin(a - 0.4) * L * 0.5)]
        d.polygon(p, fill=random.choice([(40, 150, 70, 255), (30, 110, 60, 255), (90, 170, 60, 255)]), outline=(10, 30, 20, 255))
    # flores
    colores = [(235, 60, 110), (250, 150, 40), (250, 220, 60), (230, 40, 50), (180, 80, 210), (250, 120, 170), (60, 180, 230)]
    for _ in range(26):
        cx, cy = rng.integers(80, W - 80), rng.integers(80, H - 60)
        R = rng.integers(50, 130)
        n = rng.integers(5, 9)
        c = random.choice(colores)
        c2 = tuple(min(255, int(v * 1.25)) for v in c)
        for k in range(n):
            a = k / n * math.tau + rng.uniform(-0.1, 0.1)
            px, py = cx + math.cos(a) * R * 0.55, cy + math.sin(a) * R * 0.55
            pts = []
            for s in range(16):
                t = s / 16 * math.tau
                ex, ey = math.cos(t) * R * 0.55, math.sin(t) * R * 0.28
                pts.append((px + ex * math.cos(a) - ey * math.sin(a), py + ex * math.sin(a) + ey * math.cos(a)))
            d.polygon(pts, fill=c + (255,), outline=(25, 15, 30, 255))
            d.line([(cx, cy), (px, py)], fill=c2 + (255,), width=3)
        r2 = R * 0.22
        d.ellipse([cx - r2, cy - r2, cx + r2, cy + r2], fill=(250, 210, 50, 255), outline=(60, 30, 10, 255), width=3)
    arr = np.asarray(img).astype(np.float64)
    arr *= (0.9 + 0.15 * ruido(H, W, 120, 3))[..., None]
    guardar("mural_flores", arr)


# ------------------------------------------------------------------ grafiti para zócalos (tags del menú del juego)
def grafiti():
    tags = Image.open(os.path.join(FOTOS, "marco_grafiti.png")).convert("RGBA")
    a = np.asarray(tags)[..., 3]
    # recortes con contenido: buscar componentes grandes
    lab, n = ndimage.label(ndimage.binary_dilation(a > 40, iterations=6))
    cajas = ndimage.find_objects(lab)
    recortes = []
    for c in cajas:
        hh, ww = c[0].stop - c[0].start, c[1].stop - c[1].start
        if hh > 30 and ww > 40:
            recortes.append(tags.crop((c[1].start, c[0].start, c[1].stop, c[0].stop)))
    W, H = 4096, 512  # 16 m x 2 m
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    x = 0
    while x < W:
        r = random.choice(recortes)
        esc = random.uniform(0.9, 1.6) * (H * 0.75) / max(r.height, 1)
        esc = min(esc, 380 / max(r.width, 1) * 1.8)
        rr = r.resize((max(1, int(r.width * esc)), max(1, int(r.height * esc))))
        if random.random() < 0.5:
            rr = rr.rotate(random.uniform(-8, 8), expand=True)
        y = int(H - rr.height - random.uniform(10, 120))
        img.alpha_composite(rr, (int(x), max(0, y)))
        x += rr.width * random.uniform(0.55, 1.1) + random.uniform(-20, 160)
    print("recortes de grafiti:", len(recortes))
    guardar("grafiti_zocalo", img, jpg=False)


# ------------------------------------------------------------------ vegetación
def hojas(nombre, verdes, n=2600, alargada=1.0):
    S = 1024
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # ramitas
    for _ in range(40):
        x, y = rng.integers(0, S), rng.integers(0, S)
        a = rng.uniform(0, math.tau)
        L = rng.integers(60, 200)
        d.line([(x, y), (x + math.cos(a) * L, y + math.sin(a) * L)], fill=(70, 55, 40, 255), width=3)
    # hojas en racimos (más densas hacia el centro de la tarjeta)
    for _ in range(n):
        r = abs(rng.normal(0, 0.3))
        a = rng.uniform(0, math.tau)
        x = S / 2 + math.cos(a) * r * S
        y = S / 2 + math.sin(a) * r * S
        if not (6 < x < S - 6 and 6 < y < S - 6):
            continue
        L = rng.uniform(14, 30) * alargada
        A = L * rng.uniform(0.35, 0.5) / alargada
        ang = rng.uniform(0, math.tau)
        c = verdes[rng.integers(0, len(verdes))]
        k = rng.uniform(0.75, 1.15)
        c = tuple(int(min(255, v * k)) for v in c) + (255,)
        pts = []
        for s in range(10):
            t = s / 10 * math.tau
            ex, ey = math.cos(t) * L * 0.5, math.sin(t) * A * 0.5
            pts.append((x + ex * math.cos(ang) - ey * math.sin(ang), y + ex * math.sin(ang) + ey * math.cos(ang)))
        d.polygon(pts, fill=c)
        d.line([pts[0], pts[5]], fill=tuple(int(v * 0.8) for v in c[:3]) + (255,), width=1)
    guardar(nombre, img, jpg=False)


def corteza(nombre, tono):
    W, H = 256, 1024
    r = ruido(H, W, 40, 4)
    fibra = ndimage.gaussian_filter(rng.random((H, W)), (14, 1.2))
    fibra = (fibra - fibra.min()) / (fibra.max() - fibra.min())
    base = 0.55 + 0.35 * r + 0.4 * (fibra - 0.5)
    rgb = np.stack([base * tono[0], base * tono[1], base * tono[2]], -1)
    guardar(nombre, rgb)
    guardar(nombre + "_n", normal_de_altura(fibra * 2.0, 4.0))


def palma_hoja():
    W, H = 256, 1024
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.line([(W / 2, 0), (W / 2, H)], fill=(150, 140, 70, 255), width=6)
    y = 30
    while y < H - 10:
        t = y / H
        L = (W / 2 - 6) * (0.35 + 0.65 * math.sin(math.pi * min(1, t * 1.15)))
        for lado in [-1, 1]:
            c = random.choice([(58, 104, 42), (70, 118, 46), (48, 92, 40), (86, 124, 52)])
            x1 = W / 2 + lado * L
            y1 = y + 70 * (0.5 + t)
            d.polygon([(W / 2, y), (x1, y1), (x1 - lado * 4, y1 + 6), (W / 2, y + 10)], fill=c + (255,))
        y += 9
    guardar("palma_hoja", img, jpg=False)


def palma_tronco():
    W, H = 512, 1024
    img = Image.new("RGB", (W, H), (110, 96, 78))
    d = ImageDraw.Draw(img)
    paso = 64
    for fila in range(-1, H // (paso // 2) + 2):
        for col in range(-1, W // paso + 2):
            cx = col * paso + (fila % 2) * paso / 2
            cy = fila * paso / 2
            c = int(rng.integers(90, 140))
            d.polygon([(cx, cy - 30), (cx + 30, cy), (cx, cy + 30), (cx - 30, cy)], fill=(c, int(c * 0.86), int(c * 0.68)), outline=(60, 50, 40))
    arr = np.asarray(img).astype(np.float64) * (0.85 + 0.3 * ruido(H, W, 100, 3))[..., None]
    guardar("palma_tronco", arr)


def pasto():
    S = 1024
    base = ruido(S, S, 120, 4)
    fino = ndimage.gaussian_filter(rng.random((S, S)), (2.5, 0.6))
    fino = (fino - fino.min()) / (fino.max() - fino.min())
    g = 0.55 + 0.25 * base + 0.35 * (fino - 0.5)
    rgb = np.stack([g * 92, g * 128, g * 58], -1)
    seco = np.clip((ruido(S, S, 180, 4) - 0.6) / 0.3, 0, 1)[..., None]
    rgb = rgb * (1 + seco * np.array([0.25, 0.08, 0.0]))
    guardar("pasto", rgb)


# ------------------------------------------------------------------ vehículos
def placa(d, x, y, w, h, texto):
    d.rectangle([x, y, x + w, y + h], fill=(250, 210, 40), outline=(20, 20, 20), width=3)
    f = ImageFont.truetype(INTER_X, int(h * 0.62))
    d.text((x + w * 0.08, y + h * 0.06), texto, font=f, fill=(15, 15, 15))
    f2 = ImageFont.truetype(INTER_B, int(h * 0.16))
    d.text((x + w * 0.3, y + h * 0.78), "BOGOTÁ D.C.", font=f2, fill=(15, 15, 15))


# Proporciones compartidas con el constructor (fracción del largo, frente a la derecha)
VENTANA = {"abajo_atras": 0.223, "abajo_frente": 0.761, "arriba_atras": 0.318, "arriba_frente": 0.648, "y0": 0.97, "y1": 1.40}
RUEDAS_CARRO = [0.19, 0.82]


def carro_lado(nombre, pintura, taxi=False, frente_derecha=True):
    # lado de un carro: L de largo x 1.5 m de alto -> 1024 x 352 (u a lo largo, v de arriba a abajo)
    W, H = 1024, 352
    ppv = H / 1.5
    def X(f):
        return (f if frente_derecha else 1 - f) * W
    def yv(y):
        return H - y * ppv
    img = Image.new("RGB", (W, H), pintura)
    d = ImageDraw.Draw(img)
    v = VENTANA
    d.polygon([(X(v["abajo_atras"]), yv(v["y0"])), (X(v["arriba_atras"]), yv(v["y1"])), (X(v["arriba_frente"]), yv(v["y1"])), (X(v["abajo_frente"]), yv(v["y0"]))], fill=(28, 32, 38))
    d.line([(X(0.49), yv(v["y0"])), (X(0.49), yv(v["y1"]))], fill=(15, 15, 15), width=10)
    d.polygon([(X(0.60), yv(1.0)), (X(0.64), yv(1.0)), (X(0.58), yv(1.36)), (X(0.54), yv(1.36))], fill=(78, 86, 96))
    oscuro = tuple(int(c * 0.55) for c in pintura)
    for f in [0.27, 0.49, 0.75]:
        d.line([(X(f), yv(0.28)), (X(f), yv(v["y0"]))], fill=oscuro, width=3)
    for f in [0.40, 0.64]:
        x = X(f)
        d.rectangle([x - 16, yv(0.82), x + 16, yv(0.82) + 8], fill=tuple(int(c * 0.6) for c in pintura))
    d.rectangle([0, yv(0.30), W, H], fill=(30, 30, 32))
    d.rectangle([0, yv(0.62), W, yv(0.60)], fill=tuple(int(c * 0.8) for c in pintura))
    for f in RUEDAS_CARRO:
        r = 0.38 * ppv
        d.ellipse([X(f) - r, yv(0.33) - r, X(f) + r, yv(0.33) + r], fill=(18, 18, 18))
    arr = np.asarray(img).astype(np.float64)
    yy = np.arange(H)[:, None] / H
    luz = 1.08 - 0.32 * np.clip((yy - 0.45) / 0.55, 0, 1) + 0.10 * np.exp(-((yy - 0.47) ** 2) / 0.0006)
    arr *= luz[..., None]
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    if taxi:
        f = ImageFont.truetype(INTER_X, 56)
        texto = "WFU 381"
        ancho = f.getbbox(texto)[2]
        d.text((X(0.62) - ancho / 2, yv(0.78)), texto, font=f, fill=(20, 20, 20))
        f2 = ImageFont.truetype(INTER_B, 24)
        texto2 = "SERVICIO PÚBLICO"
        ancho2 = f2.getbbox(texto2)[2]
        d.text((X(0.38) - ancho2 / 2, yv(0.52)), texto2, font=f2, fill=(20, 20, 20))
    guardar(nombre, img)


def carro_frente_atras():
    # Fondo transparente: el color del carro se ve detrás de farolas, rejilla, stops y placas
    W, H = 512, 256
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # frente
    d.rounded_rectangle([18, 66, 84, 112], 10, fill=(246, 246, 236, 255), outline=(60, 60, 60, 255), width=3)
    d.rounded_rectangle([172, 66, 238, 112], 10, fill=(246, 246, 236, 255), outline=(60, 60, 60, 255), width=3)
    d.rounded_rectangle([92, 112, 164, 156], 8, fill=(25, 25, 28, 255))
    for k in range(5):
        d.line([(96, 120 + k * 8), (160, 120 + k * 8)], fill=(70, 70, 74, 255), width=2)
    placa(d, 88, 176, 80, 38, "WFU 381")
    d.rectangle([0, 222, 255, H], fill=(30, 30, 32, 255))
    # atrás
    d.rounded_rectangle([270, 92, 336, 140], 8, fill=(205, 20, 22, 255), outline=(60, 20, 20, 255), width=3)
    d.rounded_rectangle([432, 92, 498, 140], 8, fill=(205, 20, 22, 255), outline=(60, 20, 20, 255), width=3)
    placa(d, 344, 150, 80, 38, "KJQ 512")
    d.rectangle([256, 222, W, H], fill=(30, 30, 32, 255))
    guardar("carro_frente_atras", img, jpg=False)


RUEDAS_BUS = [0.22, 0.79]


def bus_lado(nombre, frente_derecha=True):
    # bus zonal SITP de 12 m x 3.1 m -> 2048 x 530
    W, H = 2048, 530
    ppm = W / 12.0
    def X(f):
        return (f if frente_derecha else 1 - f) * W
    def yv(y):
        return H - y * ppm
    img = Image.new("RGB", (W, H), (34, 86, 160))
    d = ImageDraw.Draw(img)
    d.rectangle([0, yv(0.80), W, yv(0.50)], fill=(242, 190, 30))
    d.rectangle([0, yv(0.50), W, H], fill=(30, 34, 40))
    d.rectangle([0, yv(3.1), W, yv(2.88)], fill=(235, 235, 235))
    f = 0.04
    while f < 0.95:
        x0, x1 = sorted([X(f), X(f + 0.105)])
        d.rectangle([x0, yv(2.70), x1, yv(1.45)], fill=(25, 30, 36))
        d.rectangle([x0 + 10, yv(2.64), x0 + 40, yv(1.52)], fill=(58, 66, 76))
        f += 0.113
    for (a, b) in [(0.84, 0.94), (0.44, 0.54)]:
        x0, x1 = sorted([X(a), X(b)])
        d.rectangle([x0, yv(2.78), x1, yv(0.28)], fill=(40, 46, 54), outline=(205, 205, 205), width=5)
        d.line([((x0 + x1) / 2, yv(2.78)), ((x0 + x1) / 2, yv(0.28))], fill=(205, 205, 205), width=4)
    fnt = ImageFont.truetype(INTER_X, 96)
    texto = "SITP"
    ancho = fnt.getbbox(texto)[2]
    d.text((X(0.24) - ancho / 2, yv(1.40)), texto, font=fnt, fill=(255, 255, 255))
    f2 = ImageFont.truetype(INTER_B, 40)
    t2 = "Zonal  Z11-482"
    ancho2 = f2.getbbox(t2)[2]
    d.text((X(0.66) - ancho2 / 2, yv(1.25)), t2, font=f2, fill=(255, 255, 255))
    for fr in RUEDAS_BUS:
        r = 0.56 * ppm
        d.ellipse([X(fr) - r, yv(0.52) - r, X(fr) + r, yv(0.52) + r], fill=(15, 15, 15))
    guardar(nombre, img)


def cubo_t():
    S = 256
    img = Image.new("RGB", (S, S), (186, 24, 34))
    d = ImageDraw.Draw(img)
    f = ImageFont.truetype(INTER_X, 200)
    caja = f.getbbox("T")
    d.text(((S - caja[2] - caja[0]) / 2, (S - caja[3] - caja[1]) / 2 - 4), "T", font=f, fill=(255, 255, 255))
    guardar("cubo_t", img)


def lona():
    S = 256
    base = 236 + 10 * (ruido(S, S, 60, 3) - 0.5)
    guardar("lona", np.stack([base, base, base * 0.98], -1))


def bus_frente():
    W, H = 512, 640  # 2.5 m x 3.1 m
    img = Image.new("RGB", (W, H), (34, 86, 160))
    d = ImageDraw.Draw(img)
    d.rectangle([20, 30, W - 20, 110], fill=(15, 15, 15))
    f = ImageFont.truetype(INTER_B, 44)
    d.text((40, 45), "18-3 Portal Suba", font=f, fill=(255, 150, 30))
    d.rectangle([14, 120, W - 14, 400], fill=(28, 34, 42))
    d.polygon([(60, 130), (160, 130), (60, 380)], fill=(60, 70, 82))
    d.rectangle([0, 470, W, 520], fill=(242, 190, 30))
    d.rectangle([30, 430, 110, 460], fill=(250, 250, 235))
    d.rectangle([W - 110, 430, W - 30, 460], fill=(250, 250, 235))
    placa(d, 196, 540, 120, 60, "VDK 734")
    guardar("bus_sitp_frente", img)


def llanta():
    S = 256
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([4, 4, 252, 252], fill=(24, 24, 26, 255))
    d.ellipse([60, 60, 196, 196], fill=(150, 152, 156, 255))
    for k in range(5):
        a = k / 5 * math.tau
        d.line([(128, 128), (128 + math.cos(a) * 64, 128 + math.sin(a) * 64)], fill=(70, 72, 76, 255), width=14)
    d.ellipse([110, 110, 146, 146], fill=(100, 100, 104, 255))
    guardar("llanta", img, jpg=False)


# ------------------------------------------------------------------ calle y mobiliario
def afiches():
    S = 1024
    img = Image.new("RGB", (S, S), (200, 200, 200))
    d = ImageDraw.Draw(img)
    textos = [("CLASES DE\nINGLÉS", (250, 220, 40), (20, 20, 120)), ("SE ARRIENDA\nAPTO", (240, 240, 240), (200, 20, 20)),
              ("GRAN\nCONCIERTO\nSALSA", (220, 30, 120), (255, 240, 80)), ("COMPRAMOS\nORO", (20, 20, 20), (255, 200, 40)),
              ("SOAT\nTRÁMITES", (30, 140, 60), (255, 255, 255)), ("CLUB DE\nBOXEO", (240, 120, 20), (20, 20, 20)),
              ("ARREGLO\nCELULARES", (40, 90, 200), (255, 255, 255)), ("TINTO\n$1.500", (110, 60, 30), (255, 230, 180))]
    f = ImageFont.truetype(ANTON, 70)
    for i, (t, fondo, letra) in enumerate(textos):
        x0, y0 = (i % 4) * 256, (i // 4) * 512
        d.rectangle([x0, y0, x0 + 255, y0 + 511], fill=fondo)
        d.multiline_text((x0 + 16, y0 + 40), t, font=f, fill=letra, spacing=10)
        d.rectangle([x0 + 16, y0 + 420, x0 + 240, y0 + 470], fill=letra)
    arr = np.asarray(img).astype(np.float64) * (0.8 + 0.25 * ruido(S, S, 60, 3))[..., None]
    guardar("afiches", arr)


def sombrilla(nombre, c1, c2, gajos=8):
    S = 512
    img = Image.new("RGB", (S, S), c1)
    d = ImageDraw.Draw(img)
    for k in range(gajos):
        if k % 2:
            d.rectangle([k * S / gajos, 0, (k + 1) * S / gajos, S], fill=c2)
    guardar(nombre, img)


def frutas():
    S = 512
    img = Image.new("RGB", (S, S), (120, 90, 60))
    d = ImageDraw.Draw(img)
    colores = [(230, 60, 40), (250, 170, 30), (250, 220, 60), (90, 160, 50), (180, 40, 90), (240, 120, 40)]
    for _ in range(700):
        x, y, r = rng.integers(0, S), rng.integers(0, S), rng.integers(10, 22)
        c = random.choice(colores)
        d.ellipse([x - r, y - r, x + r, y + r], fill=c, outline=tuple(int(v * 0.7) for v in c))
        d.ellipse([x - r * 0.4, y - r * 0.6, x - r * 0.1, y - r * 0.3], fill=tuple(min(255, int(v * 1.3)) for v in c))
    guardar("frutas", img)


def tapa():
    S = 256
    img = Image.new("RGB", (S, S), (60, 60, 62))
    d = ImageDraw.Draw(img)
    d.ellipse([10, 10, 246, 246], fill=(70, 66, 60), outline=(40, 40, 40), width=6)
    for k in range(-5, 6):
        d.line([(128 + k * 20, 30), (128 + k * 20, 226)], fill=(55, 52, 48), width=6)
    f = ImageFont.truetype(INTER_B, 26)
    d.text((70, 112), "ACUEDUCTO", font=f, fill=(95, 90, 82))
    guardar("tapa", img)


SOLO = sys.argv[2].split(";") if len(sys.argv) > 2 else None
if __name__ == "__main__" and SOLO:
    for nombre in SOLO:
        exec(nombre)
    sys.exit(0)
if __name__ == "__main__":
    adoquin("adoquin_arcilla", 4.0, 0.2, 0.1,
            [(150, 68, 48), (162, 78, 56), (140, 62, 46), (172, 88, 62), (128, 58, 44), (158, 74, 50), (182, 98, 70)],
            (112, 104, 96))
    adoquin("adoquin_gris", 4.0, 0.2, 0.2, [(132, 132, 130), (122, 122, 121), (142, 141, 138), (112, 112, 112)], (80, 80, 80), trabado=False, px=1024)
    asfalto()
    concreto_paneles()
    for i in range(3):
        fachada_residencial("fachada_res_%d" % i, i)
    vidrio_cortina()
    lamina_ondulada()
    alpaso()
    imperial()
    letrero_supercade()
    letrero_portal()
    letrero_imperial()
    letrero_alpaso()
    letrero_paradero()
    mural()
    grafiti()
    hojas("hojas_urapan", [(52, 92, 40), (64, 104, 44), (44, 80, 36), (78, 112, 48), (36, 70, 34)])
    hojas("hojas_eucalipto", [(88, 112, 92), (100, 124, 98), (76, 98, 82), (112, 132, 104)], n=2200, alargada=1.6)
    hojas("hojas_sauce", [(96, 128, 58), (110, 140, 64), (84, 116, 52)], n=1800, alargada=2.0)
    corteza("corteza", (0.48, 0.42, 0.36))
    corteza("corteza_clara", (0.62, 0.58, 0.52))
    palma_hoja()
    palma_tronco()
    pasto()
    for lado, der in [("a", True), ("b", False)]:
        carro_lado("carro_lado_" + lado, (235, 235, 235), frente_derecha=der)
        carro_lado("taxi_lado_" + lado, (240, 196, 24), taxi=True, frente_derecha=der)
        bus_lado("bus_sitp_lado_" + lado, der)
    cubo_t()
    lona()
    carro_frente_atras()
    bus_frente()
    llanta()
    afiches()
    sombrilla("sombrilla_roja", (200, 30, 36), (240, 240, 236))
    sombrilla("sombrilla_azul", (30, 80, 170), (240, 240, 236))
    sombrilla("sombrilla_verde", (40, 130, 70), (250, 220, 60))
    frutas()
    tapa()
