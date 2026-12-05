#!/usr/bin/env python3
"""Texturas originales para la arena Portal de Suba (todo generado por código)."""
import sys, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SALIDA = sys.argv[1] if len(sys.argv) > 1 else "/home/claude/work4/arenas/portal_suba"
rng = np.random.default_rng(7)
random.seed(7)
F_BOLD = "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"
F_ANTON = "/home/claude/work4/Anton-Regular.ttf"


def ruido_tile(n, corte, semilla):
    """Ruido que se repite sin costuras: pasa el ruido blanco por un filtro en frecuencia."""
    r = np.random.default_rng(semilla)
    a = r.standard_normal((n, n))
    f = np.fft.fft2(a)
    fx = np.fft.fftfreq(n)[:, None]
    fy = np.fft.fftfreq(n)[None, :]
    filtro = np.exp(-((fx ** 2 + fy ** 2) * (n / corte) ** 2))
    b = np.real(np.fft.ifft2(f * filtro))
    b = (b - b.min()) / (b.max() - b.min() + 1e-9)
    return b


def a_img(arr):
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))


def sin_borde(img, rgb):
    """Pone un color parecido al fondo en los píxeles transparentes para que no salgan bordes oscuros."""
    a = np.asarray(img.convert("RGBA")).copy()
    vacio = a[..., 3] == 0
    a[vacio, 0] = rgb[0]
    a[vacio, 1] = rgb[1]
    a[vacio, 2] = rgb[2]
    return Image.fromarray(a, "RGBA")


def bordes_vacios(img, filas=4):
    """Deja transparentes las filas de arriba y abajo: al repetir la textura no se mezclan."""
    a = np.asarray(img.convert("RGBA")).copy()
    a[:filas, :, 3] = 0
    a[-filas:, :, 3] = 0
    return Image.fromarray(a, "RGBA")


COLOR_RELLENO = {"mosaico_piso": (200, 100, 90), "cebra": (240, 240, 236), "linea_discontinua": (240, 240, 236),
                 "panorama_cerros": (196, 214, 232), "panorama_ciudad": (196, 214, 232)}


def guardar(img, nombre):
    if nombre in ("panorama_cerros", "panorama_ciudad"):
        img = bordes_vacios(img)
    if nombre in COLOR_RELLENO:
        img = sin_borde(img, COLOR_RELLENO[nombre])
    img.save(f"{SALIDA}/{nombre}.png", optimize=True)
    print("ok", nombre, img.size)


def multiplicar(base, k):
    return base * k[..., None]


# ------------------------------------------------------------------ adoquín rojo
def paver(n=512, pw=64, ph=32, colores=None, junta=(112, 58, 52), seed=1):
    r = random.Random(seed)
    img = Image.new("RGB", (n, n), junta)
    d = ImageDraw.Draw(img)
    filas = n // ph
    for j in range(filas):
        desfase = (pw // 2) if j % 2 else 0
        for i in range(-1, n // pw + 1):
            x0 = i * pw + desfase
            y0 = j * ph
            c = r.choice(colores)
            v = r.randint(-9, 9)
            col = tuple(max(0, min(255, c[k] + v)) for k in range(3))
            d.rectangle([x0 + 1, y0 + 1, x0 + pw - 2, y0 + ph - 2], fill=col)
            d.line([x0 + 1, y0 + 1, x0 + pw - 2, y0 + 1], fill=tuple(min(255, k + 12) for k in col))
    arr = np.asarray(img).astype(float)
    g = ruido_tile(n, 90, 11)
    fino = ruido_tile(n, 700, 12)
    k = 0.90 + 0.14 * g + 0.06 * (fino - 0.5)
    return a_img(multiplicar(arr, k))


ROJOS = [(196, 96, 86), (204, 104, 92), (188, 88, 80), (210, 112, 98)]
guardar(paver(colores=ROJOS, seed=3), "paver_rojo")


# ------------------------------------------------------------------ mosaico (calcomanía con transparencia)
def mosaico(n=1024, seed=5):
    r = random.Random(seed)
    cols = [(52, 160, 150), (112, 168, 62), (226, 168, 52), (230, 118, 48),
            (50, 100, 190), (46, 140, 120), (160, 60, 110)]
    s = 2
    masc = Image.new("L", (n * s, n * s), 0)
    color = Image.new("RGB", (n * s, n * s), (0, 0, 0))
    dm = ImageDraw.Draw(masc)
    dc = ImageDraw.Draw(color)
    for _ in range(11):
        cx, cy = r.uniform(0, n * s), r.uniform(0, n * s)
        base = r.uniform(110, 250) * s
        puntos = []
        k = r.randint(9, 15)
        ang0 = r.uniform(0, 6.28)
        for a in range(k):
            ang = ang0 + a * 6.2832 / k
            rad = base * r.uniform(0.55, 1.15)
            puntos.append((cx + math.cos(ang) * rad, cy + math.sin(ang) * rad * r.uniform(0.5, 1.0)))
        c = r.choice(cols)
        dm.polygon(puntos, fill=255)
        dc.polygon(puntos, fill=c)
    masc = masc.resize((n, n), Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.6))
    color = color.resize((n, n), Image.LANCZOS)
    # trama de adoquín encima del color
    trama = paver(n, 64, 32, [(255, 255, 255)], junta=(150, 150, 150), seed=9)
    ca = np.asarray(color).astype(float)
    ta = np.asarray(trama).astype(float) / 255.0
    ca = ca * (0.55 + 0.45 * ta)
    out = np.dstack([ca, np.asarray(masc).astype(float)])
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")


guardar(mosaico(), "mosaico_piso")


# ------------------------------------------------------------------ asfalto y concreto
def asfalto(n=512):
    g = ruido_tile(n, 60, 21)
    fino = ruido_tile(n, 900, 22)
    base = np.full((n, n, 3), (64, 66, 70), float)
    k = 0.82 + 0.28 * g + 0.22 * (fino - 0.5)
    arr = multiplicar(base, k)
    pun = rng.random((n, n)) > 0.985
    arr[pun] += 38
    pun2 = rng.random((n, n)) > 0.99
    arr[pun2] -= 26
    return a_img(arr)


guardar(asfalto(), "asfalto")


def concreto(n=512):
    g = ruido_tile(n, 70, 31)
    fino = ruido_tile(n, 800, 32)
    base = np.full((n, n, 3), (203, 195, 178), float)
    k = 0.86 + 0.22 * g + 0.10 * (fino - 0.5)
    arr = multiplicar(base, k)
    img = a_img(arr)
    d = ImageDraw.Draw(img)
    for i in range(0, n, 128):
        d.line([0, i, n, i], fill=(150, 144, 130), width=2)
        d.line([i, 0, i, n], fill=(150, 144, 130), width=2)
    return img


guardar(concreto(), "concreto")


# ------------------------------------------------------------------ fachadas con ventanas (tile de 6 m x 6 m)
def ventana(d, x, y, w, h, marco=(214, 212, 205), vidrio_a=(58, 84, 110), vidrio_b=(26, 40, 58)):
    d.rectangle([x - 4, y - 4, x + w + 3, y + h + 3], fill=marco)
    for t in range(h):
        f = t / max(1, h - 1)
        c = tuple(int(vidrio_a[i] * (1 - f) + vidrio_b[i] * f) for i in range(3))
        d.line([x, y + t, x + w - 1, y + t], fill=c)
    d.line([x + w // 2, y, x + w // 2, y + h], fill=marco, width=3)
    d.line([x, y + h // 3, x + w, y + h // 3], fill=marco, width=3)
    d.line([x - 6, y + h + 5, x + w + 6, y + h + 5], fill=(170, 168, 160), width=5)


def fachada_ladrillo(n=512, ladrillo=(150, 72, 56), mortero=(196, 180, 160), seed=41):
    r = random.Random(seed)
    img = Image.new("RGB", (n, n), mortero)
    d = ImageDraw.Draw(img)
    bw, bh = 21, 7
    for j in range(n // bh + 1):
        des = (bw // 2) if j % 2 else 0
        for i in range(-1, n // bw + 2):
            v = r.randint(-16, 14)
            c = tuple(max(0, min(255, ladrillo[k] + v + (r.randint(-6, 6) if k else 0))) for k in range(3))
            d.rectangle([i * bw + des + 1, j * bh + 1, i * bw + des + bw - 2, j * bh + bh - 2], fill=c)
    arr = np.asarray(img).astype(float)
    k = 0.88 + 0.22 * ruido_tile(n, 60, seed)
    img = a_img(multiplicar(arr, k))
    d = ImageDraw.Draw(img)
    for piso in range(2):
        y = piso * 256 + 70
        for cx in (128, 384):
            ventana(d, cx - 62, y, 124, 120)
        d.rectangle([0, piso * 256 + 244, n, piso * 256 + 256], fill=(190, 186, 176))
    return img


def fachada_pintada(n=512, color=(226, 190, 126), seed=51):
    g = ruido_tile(n, 120, seed)
    base = np.full((n, n, 3), color, float)
    arr = multiplicar(base, 0.90 + 0.16 * g)
    img = a_img(arr)
    d = ImageDraw.Draw(img)
    for piso in range(2):
        y = piso * 256 + 76
        for cx in (128, 384):
            ventana(d, cx - 56, y, 112, 116, marco=(246, 244, 238))
        d.rectangle([0, piso * 256 + 246, n, piso * 256 + 256], fill=tuple(int(c * 0.85) for c in color))
    return img


def fachada_oficina(n=512, seed=61):
    g = ruido_tile(n, 100, seed)
    base = np.full((n, n, 3), (168, 170, 172), float)
    img = a_img(multiplicar(base, 0.9 + 0.15 * g))
    d = ImageDraw.Draw(img)
    for piso in range(2):
        y = piso * 256 + 54
        d.rectangle([14, y, n - 14, y + 150], fill=(238, 238, 236))
        for t in range(150):
            f = t / 150
            c = (int(70 - 30 * f), int(110 - 40 * f), int(140 - 50 * f))
            d.line([20, y + 6 + t - 6 if t < 144 else y + 144, n - 20, y + 6 + t - 6 if t < 144 else y + 144], fill=c)
        for x in range(20, n - 20, 85):
            d.line([x, y + 6, x, y + 144], fill=(228, 228, 226), width=4)
    return img


guardar(fachada_ladrillo(), "fachada_ladrillo")
guardar(fachada_ladrillo(ladrillo=(176, 112, 72), mortero=(206, 192, 170), seed=43), "fachada_ladrillo_claro")
guardar(fachada_pintada(), "fachada_ocre")
guardar(fachada_pintada(color=(196, 214, 204), seed=52), "fachada_verde")
guardar(fachada_oficina(), "fachada_oficina")


# ------------------------------------------------------------------ vidrio
def vidrio(n=256):
    arr = np.zeros((n, n, 3))
    for y in range(n):
        f = y / n
        arr[y, :, :] = (np.array([120, 168, 198]) * (1 - f) + np.array([36, 66, 86]) * f)
    img = a_img(arr)
    ov = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    for x0 in (30, 120, 210):
        d.polygon([(x0, 0), (x0 + 26, 0), (x0 - 40, n), (x0 - 66, n)], fill=(255, 255, 255, 34))
    img = Image.alpha_composite(img.convert("RGBA"), ov).convert("RGB")
    d = ImageDraw.Draw(img)
    for x in range(0, n, 64):
        d.line([x, 0, x, n], fill=(40, 46, 52), width=4)
    d.line([0, n // 2, n, n // 2], fill=(40, 46, 52), width=3)
    return img


guardar(vidrio(), "vidrio")


# ------------------------------------------------------------------ mural original (2048x512)
def mural(w=2048, h=512, seed=77):
    r = random.Random(seed)
    s = 2
    W, H = w * s, h * s
    img = Image.new("RGB", (W, H), (30, 120, 150))
    d = ImageDraw.Draw(img)
    # fondo degradado turquesa -> violeta
    for x in range(W):
        f = x / W
        c = (int(26 + 120 * f), int(140 - 70 * f), int(160 + 20 * f))
        d.line([x, 0, x, H], fill=c)
    pal = [(250, 196, 40), (240, 90, 60), (250, 240, 220), (30, 30, 50), (80, 190, 120),
           (240, 120, 180), (60, 150, 230), (255, 150, 40), (130, 70, 180)]

    def blob(cx, cy, rx, ry, col, borde=True):
        pts = []
        k = r.randint(12, 20)
        for a in range(k):
            ang = a * 6.2832 / k
            m = r.uniform(0.82, 1.12)
            pts.append((cx + math.cos(ang) * rx * m, cy + math.sin(ang) * ry * m))
        d.polygon(pts, fill=col, outline=(20, 20, 30) if borde else None, width=int(7 * s) if borde else 0)

    # cerros estilizados abajo
    for i in range(7):
        x = i * W / 6
        blob(x, H * 0.95, W / 8, H * r.uniform(0.28, 0.5), r.choice([(40, 120, 90), (60, 150, 100), (30, 90, 100)]))
    # sol grande con rayos
    cx, cy = W * 0.62, H * 0.38
    for a in range(24):
        ang = a * 6.2832 / 24
        d.polygon([(cx + math.cos(ang - 0.07) * 150 * s, cy + math.sin(ang - 0.07) * 150 * s),
                   (cx + math.cos(ang) * 290 * s, cy + math.sin(ang) * 290 * s),
                   (cx + math.cos(ang + 0.07) * 150 * s, cy + math.sin(ang + 0.07) * 150 * s)],
                  fill=(255, 214, 90))
    blob(cx, cy, 140 * s, 140 * s, (255, 168, 40))
    blob(cx, cy, 92 * s, 92 * s, (255, 220, 100))
    # cara estilizada en el sol (ojos y boca)
    d.ellipse([cx - 52 * s, cy - 28 * s, cx - 22 * s, cy + 2 * s], fill=(25, 25, 40))
    d.ellipse([cx + 22 * s, cy - 28 * s, cx + 52 * s, cy + 2 * s], fill=(25, 25, 40))
    d.arc([cx - 50 * s, cy + 4 * s, cx + 50 * s, cy + 64 * s], 20, 160, fill=(25, 25, 40), width=9 * s)
    # figuras (flores, hojas, peces) repartidas
    for i in range(26):
        x = r.uniform(0, W)
        y = r.uniform(H * 0.1, H * 0.85)
        if abs(x - cx) < 280 * s and abs(y - cy) < 220 * s:
            continue
        tipo = r.choice(["flor", "hoja", "pez"])
        if tipo == "flor":
            col = r.choice(pal)
            for a in range(6):
                ang = a * 6.2832 / 6
                blob(x + math.cos(ang) * 46 * s, y + math.sin(ang) * 46 * s, 30 * s, 24 * s, col)
            blob(x, y, 24 * s, 24 * s, (250, 240, 200))
        elif tipo == "hoja":
            blob(x, y, r.uniform(26, 54) * s, r.uniform(70, 130) * s, r.choice([(70, 180, 110), (30, 140, 120), (150, 210, 90)]))
        else:
            c = r.choice(pal)
            blob(x, y, 90 * s, 42 * s, c)
            d.polygon([(x + 80 * s, y), (x + 150 * s, y - 40 * s), (x + 150 * s, y + 40 * s)], fill=c, outline=(20, 20, 30))
            d.ellipse([x - 62 * s, y - 14 * s, x - 42 * s, y + 6 * s], fill=(255, 255, 255), outline=(20, 20, 30), width=4)
    # trazos tipo aerosol
    img = img.filter(ImageFilter.GaussianBlur(0.8))
    arr = np.asarray(img).astype(float)
    arr += (np.random.default_rng(3).standard_normal(arr.shape[:2]) * 5)[..., None]
    img = a_img(arr).resize((w, h), Image.LANCZOS)
    return img


guardar(mural(), "mural")


# ------------------------------------------------------------------ letrero Supercade
def letrero_supercade(w=1024, h=128):
    img = Image.new("RGB", (w, h), (206, 34, 42))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, 150, h], fill=(236, 236, 232))
    f1 = ImageFont.truetype(F_BOLD, 26)
    d.text((75, 44), "BOGOTÁ", font=f1, fill=(30, 30, 30), anchor="mm")
    d.text((75, 82), "Alcaldía", font=ImageFont.truetype(F_BOLD, 17), fill=(120, 120, 120), anchor="mm")
    f2 = ImageFont.truetype(F_BOLD, 78)
    d.text((165 + (w - 165) / 2, h / 2 + 3), "SUPERCADE SUBA", font=f2, fill=(255, 255, 255), anchor="mm")
    d.rectangle([0, 0, w - 1, h - 1], outline=(240, 240, 240), width=4)
    return img


guardar(letrero_supercade(), "letrero_supercade")


# ------------------------------------------------------------------ pilón del portal
def pilon(w=256, h=1024):
    img = Image.new("RGB", (w, h), (176, 178, 180))
    arr = np.asarray(img).astype(float)
    grad = np.linspace(0.92, 1.05, w)[None, :, None]
    img = a_img(arr * grad)
    d = ImageDraw.Draw(img)
    # cabeza roja con un autobús esquemático (original)
    d.rectangle([0, 0, w, 256], fill=(200, 38, 40))
    d.rounded_rectangle([46, 84, 210, 172], radius=14, fill=(255, 255, 255))
    for i in range(4):
        d.rectangle([58 + i * 36, 96, 84 + i * 36, 124], fill=(200, 38, 40))
    d.ellipse([64, 158, 96, 190], fill=(40, 40, 44))
    d.ellipse([160, 158, 192, 190], fill=(40, 40, 44))
    # texto vertical "Portal de Suba" (se lee de arriba hacia abajo)
    f = ImageFont.truetype(F_BOLD, 112)
    t = Image.new("RGBA", (780, 150), (0, 0, 0, 0))
    ImageDraw.Draw(t).text((390, 75), "Portal de Suba", font=f, fill=(204, 40, 44), anchor="mm")
    t = t.rotate(-90, expand=True)
    img.paste(t, (w // 2 - t.size[0] // 2, 285), t)
    return img


guardar(pilon(), "pilon_portal")


# ------------------------------------------------------------------ cebra
def cebra(w=512, h=64):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ancho = w // 10
    for i in range(0, 10, 2):
        d.rectangle([i * ancho + 3, 0, (i + 1) * ancho - 3, h], fill=(244, 244, 240, 255))
    arr = np.asarray(img).astype(float)
    desg = (ruido_tile(64, 8, 5)[:, :1] > 0.18)
    arr[..., 3] *= np.where(np.repeat(desg, w, axis=1) | True, 1.0, 1.0)
    out = np.asarray(img).copy()
    mask = np.random.default_rng(9).random((h, w)) > 0.06
    out[..., 3] = (out[..., 3] * mask).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


guardar(cebra(), "cebra")


# ------------------------------------------------------------------ panoramas: cerros y ciudad lejana (se repiten horizontalmente)
def panorama_cerros(w=2048, h=256):
    x = np.arange(w)
    capas = [
        ((118, 144, 156), 0.55, [(3, 22), (5, 14), (11, 7)], 5),
        ((86, 124, 118), 0.42, [(2, 26), (7, 12), (13, 6)], 11),
        ((54, 98, 78), 0.30, [(4, 20), (9, 10), (17, 5)], 17),
    ]
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    base_arr = np.zeros((h, w, 4))
    for col, nivel, ondas, sem in capas:
        r = np.random.default_rng(sem)
        y = np.full(w, h * (1 - nivel))
        for k, amp in ondas:
            fase = r.uniform(0, 6.28)
            y += np.sin(2 * math.pi * k * x / w + fase) * amp
        for yy in range(h):
            m = yy >= y
            f = (yy - h * (1 - nivel)) / (h * nivel)
            c = np.array(col) * (1.0 - 0.18 * f)
            base_arr[yy, m, :3] = c
            base_arr[yy, m, 3] = 255
    ruido = ruido_tile(2048, 14, 3)[:h, :w]
    base_arr[..., :3] *= (0.90 + 0.18 * ruido)[..., None]
    # bruma que se aclara hacia abajo
    for yy in range(h):
        f = yy / h
        base_arr[yy, :, :3] = base_arr[yy, :, :3] * (1 - 0.35 * f) + np.array([200, 220, 235]) * 0.35 * f
    return Image.fromarray(np.clip(base_arr, 0, 255).astype(np.uint8), "RGBA")


guardar(panorama_cerros(), "panorama_cerros")


def panorama_ciudad(w=2048, h=256):
    r = random.Random(13)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    x = 0
    while x < w:
        bw = r.randint(34, 90)
        bh = r.randint(50, 200)
        c = r.choice([(176, 190, 204), (166, 182, 198), (186, 196, 208), (158, 174, 190)])
        d.rectangle([x, h - bh, min(w, x + bw), h], fill=c + (255,))
        for yy in range(h - bh + 8, h - 6, 14):
            for xx in range(x + 6, min(w, x + bw) - 8, 14):
                if r.random() > 0.35:
                    d.rectangle([xx, yy, xx + 6, yy + 6], fill=(206, 216, 226, 255))
        x += bw + r.randint(-4, 8)
    # una torre alta tipo Colpatria (silueta genérica) a la derecha
    tx = int(w * 0.72)
    d.rectangle([tx, 20, tx + 40, h], fill=(150, 168, 186, 255))
    d.polygon([(tx + 8, 20), (tx + 20, 2), (tx + 32, 20)], fill=(150, 168, 186, 255))
    return img


guardar(panorama_ciudad(), "panorama_ciudad")


# ------------------------------------------------------------------ nube y letrero de bus
def nube(w=512, h=256):
    r = random.Random(21)
    s = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(s)
    for _ in range(26):
        cx = r.uniform(110, w - 110)
        cy = r.uniform(h * 0.42, h * 0.72)
        rad = r.uniform(34, 72)
        d.ellipse([cx - rad, cy - rad * 0.8, cx + rad, cy + rad * 0.8], fill=255)
    d.rectangle([0, int(h * 0.80), w, h], fill=0)
    s = s.filter(ImageFilter.GaussianBlur(14))
    a = np.asarray(s).astype(float)
    a = np.clip((a - 40) * 1.5, 0, 255)
    yy = np.linspace(0, 1, h)[:, None]
    col = np.zeros((h, w, 3))
    col[...] = (np.array([255, 255, 255]) * (1 - 0.18 * yy)[..., None] + np.array([196, 210, 230]) * (0.18 * yy)[..., None])
    return Image.fromarray(np.dstack([col, a]).astype(np.uint8), "RGBA")


guardar(nube(), "nube")


def led_bus(w=256, h=64):
    img = Image.new("RGB", (w, h), (12, 8, 4))
    d = ImageDraw.Draw(img)
    d.text((w // 2, h // 2), "H15  SUBA", font=ImageFont.truetype(F_BOLD, 40), fill=(255, 176, 0), anchor="mm")
    return img


guardar(led_bus(), "led_bus")

def linea_discontinua(w=512, h=32):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 6, w // 2, h - 6], fill=(240, 240, 236, 255))
    return img


guardar(linea_discontinua(), "linea_discontinua")
print("listo")
