# Genera el cielo nublado de Bogotá (equirectangular 2048x1024) para PanoramaSkyMaterial.
# Uso: python3 gen_cielo.py carpeta_salida
import sys, numpy as np
from PIL import Image

W, H = 2048, 1024
rng = np.random.default_rng(7)
RED = 256
lat = rng.random((RED, RED)).astype(np.float32)

def ruido(x, y):
	# ruido de valor con interpolación suave sobre una red que se repite
	xi = np.floor(x).astype(np.int64); yi = np.floor(y).astype(np.int64)
	fx = x - xi; fy = y - yi
	fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy)
	a = lat[yi % RED, xi % RED]; b = lat[yi % RED, (xi + 1) % RED]
	c = lat[(yi + 1) % RED, xi % RED]; d = lat[(yi + 1) % RED, (xi + 1) % RED]
	return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy

def fbm(x, y, octavas=6):
	t = np.zeros_like(x); amp = 0.5; f = 1.0; total = 0
	for o in range(octavas):
		t += amp * ruido(x * f + o * 17.3, y * f - o * 9.1)
		total += amp; amp *= 0.5; f *= 2.03
	return t / total

u = (np.arange(W) + 0.5) / W
v = (np.arange(H) + 0.5) / H
U, V = np.meshgrid(u, v)
fi = (U - 0.5) * 2 * np.pi            # azimut
th = (0.5 - V) * np.pi                # elevación (+ arriba)
dx = np.cos(th) * np.sin(fi); dy = np.sin(th); dz = -np.cos(th) * np.cos(fi)

# Proyección a un plano de nubes para que se achiquen hacia el horizonte
alto = np.maximum(dy, 0.11)
px = dx / alto * 1.6; pz = dz / alto * 1.6
n = fbm(px * 1.3 + 40, pz * 1.3 + 40)
n2 = fbm(px * 4.0 + 7, pz * 4.0 - 3, 4)
cob = np.clip((n - 0.33) / 0.24, 0, 1)            # cobertura alta: casi todo nublado
cob = cob ** 0.8
cob = np.maximum(cob, 0.7 * np.clip(dy, 0, 1) ** 3)   # arriba más cerrado
dens = np.clip((n - 0.50) / 0.30, 0, 1)           # zonas más espesas = más oscuras

# Cielo de fondo (huecos entre nubes): azul grisoso
cielo = np.stack([138 + 40 * (1 - dy), 158 + 34 * (1 - dy), 182 + 22 * (1 - dy)], -1)
# Nubes: blanco sucio arriba, gris en las partes densas
luz = 0.86 + 0.14 * n2
gris = np.stack([(222 - 48 * dens) * luz, (224 - 47 * dens) * luz, (228 - 44 * dens) * luz], -1)
col = cielo * (1 - cob[..., None]) + gris * cob[..., None]

# Bruma hacia el horizonte (Bogotá casi siempre tiene el horizonte lechoso)
bruma = np.clip(1 - dy / 0.36, 0, 1) ** 1.6
cerca = np.clip((0.14 - dy) / 0.05, 0, 1)
peso = np.maximum(bruma * 0.8, cerca)[..., None]
col = col * (1 - peso) + np.array([200, 203, 207]) * peso

# Resplandor del sol detrás de las nubes
sol = np.array([np.cos(np.radians(50)) * np.sin(np.radians(25)), np.sin(np.radians(50)), np.cos(np.radians(50)) * np.cos(np.radians(25))])
cosang = dx * sol[0] + dy * sol[1] + dz * sol[2]
brillo = np.clip(cosang, 0, 1) ** 24 * 0.35 + np.clip(cosang, 0, 1) ** 4 * 0.08
col = col + 255 * brillo[..., None] * (0.6 + 0.4 * (1 - cob[..., None]))

# Debajo del horizonte: gris del suelo
abajo = dy < 0
col[abajo] = np.array([150, 152, 155]) * 1.0
img = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8))
img.save(sys.argv[1] + "/cielo_nublado.png")
print("cielo listo")
