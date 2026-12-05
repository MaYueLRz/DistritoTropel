# Contexto para continuar el trabajo — Distrito Tropel (arenas)

Este archivo resume todo lo hecho en otro chat de Claude con acceso al computador de Nicolás. Léelo completo antes de actuar.

## 1. Quién es el usuario y cómo trabajar con él
- Nicolás Daza Rivera (GitHub `ndaza654`), grupo 18A "Distrito Tropel". Compañeros: Samuel (`MaYueL`, dueño del repo) y Juan Gaona (`JuanGaonaStudent`).
- Habla español de Colombia. Quiere respuestas CORTAS y prácticas, en español. Sin tecnicismos innecesarios.
- Él hace los commits y pushes con GitHub Desktop. Tú nunca haces push por él.
- Para la sustentación quiere honestidad total sobre qué es descargado (foto real) y qué es generado con código. Siempre conserva las fuentes y licencias en `arenas/*/CREDITOS_IMAGENES.txt` (los créditos no le importan como adorno, pero la fuente sí se guarda).
- Antes de editar cosas grandes, muéstrale un plan o una lámina de comparación y espera su "va". No hagas varias cosas a la vez sin avisar.
- Ya dijo: "yo te doy los permisos que necesites".
- Los peatones están QUITADOS de todas las arenas (por los FPS). No los vuelvas a poner.

## 2. Proyecto
- Juego de pelea 3D 1 contra 1 en Godot 4.7.2 mono (renderizador GL Compatibility). Tema: "arenas bogotanas por localidad".
- Repo: https://github.com/MaYueLRz/DistritoTropel (rama `main`). Local de Nicolás: `C:\Users\nicol\OneDrive\Desktop\DistritoTropel`.
- Arenas hechas: `arenas/chorro_quevedo.tscn` (La Candelaria) y `arenas/portal_suba.tscn` (Suba). Las dos se generan con scripts de GDScript que construyen la escena y la guardan como `.tscn`.

## 3. Estado actual
### Portal de Suba (listo, falta limpiar el script y cambiar texturas)
- Se rehízo (v7) con la FORMA REAL sacada de una captura satelital de Google Maps de Nicolás: plaza de ladrillo con el prado al noroeste, cúpula azul del SuperCADE al norte, edificio de acceso del Portal al este y cuatro cubiertas largas inclinadas 13,7°, círculo de pelea (radio 10,6 m) en el centro con el dibujo de la "mujer" de la plaza (34 m), asfalto alrededor, bloques de barrio lejanos.
- Las formas salen de `herramientas/portal_suba/plano_v7.json` (polígonos de plaza, prados, cúpula y lista de árboles, en metros, origen = centro del círculo, +x este, +z sur).
- Imágenes reales ya integradas: mural "Sintiendo Mi Suba" (Subarsivos, bogota.gov.co), letrero SuperCADE, letrero SALIDA BUSES / TransMilenio / PORTAL SUBA, logo SITP, grafiti del zócalo (La Pepita), mural del Chorro (CC0), dibujo de la plaza (de su captura).
- Nicolás ya aprobó la forma ("me gustó más") y la va a probar en Godot.

### Chorro de Quevedo (a reconstruir)
- El `.tscn` actual tiene fachadas, ermita con campanario y casas INVENTADAS con código. Se descubrió que la plaza real es otra: plaza pequeña con la pila de piedra en el centro, un edificio de dos pisos rojo con marcos amarillos, casas blancas coloniales de teja, murales y un letrero de azulejo. La ermita real es la del Humilladero (pequeña y blanca).
- Los cerros del fondo se QUITARON a pedido de Nicolás (el nodo `Cerros` ya no está en `chorro_quevedo.tscn`; si se regenera con el script, hay que quitar `construir_horizonte()` otra vez). Él prefiere cielo + casas.

### Fotos de referencia del Chorro (Wikimedia Commons, categoría "Plazoleta del Chorro de Quevedo")
Libres CC0: `Plaza del Chorro de Quevedo 01.jpg`, `Plaza del Chorro de Quevedo 02.jpg`, `La Candelaria, Bogota.jpg`, `Mural en la Plaza del Chorro de Quevedo.jpg`.
CC BY-SA: `Plaza Chorro de Quevedo.JPG` (4000x3000, 4.0), `Plaza del Chorro de Quevedo.JPG`, `Plaza del Chorro de Quevedo de Bogotá.JPG`, `Pila Chorro de Quevedo.JPG`, `Letreros de la plaza del chorro de Quevedo. Bogotá. Colombia..jpg` (azulejos), `Vista aérea Bogotá - 22 - Chorro de Quevedo.jpg` (4000x2250, 4.0, sirve para el trazado de la planta), `Plaza del Chorro de Quevedo - vista panorámica.jpg`, `Bogotá Colombia, chorro de Quevedo - panoramio.jpg`, `Bogota - Plazza del Chorro de Quevedo (1) y (2).JPG`, `Ermita del Humilladero plazoleta del Chorro de Quevedo Bogotá (2).JPG`.

## 4. Plan acordado con Nicolás (ya aprobado salvo lo marcado)
1. Las FORMAS 3D se siguen haciendo con scripts (más fácil). Lo que se reemplaza por fotos reales son las TEXTURAS/imágenes (suelos, paredes, techos, fachadas, vegetación, letreros, cielo y fondos, detalles). Las formas y las fotos se hacen juntas pieza por pieza (las medidas salen de la foto) y no todas las formas primero.
2. "Trabajo de campo" = buscar en internet (Commons, Mapillary, satélite). NO tiene que ir en persona.
3. Para materiales que repiten sin costura (adoquín, teja, asfalto) vale usar bancos libres CC0 (ambientCG, Poly Haven). Para fachadas y murales, solo fotos de Bogotá. Los letreros inventados se quedan hasta encontrar uno real equivalente.
4. Orden: Chorro (reconstrucción con fotos reales) → suelos de las dos arenas → techos/lámina/vidrio del Portal y casas del barrio → vegetación → letreros, cielo y detalles.
5. Antes de editar el Chorro, mostrar a Nicolás una lámina con el trazado y las fotos que se usarían, y esperar su "va".
6. Cada pieza: antes/después + medir FPS + aprobación + anotar fuente y licencia.
7. Pendiente de confirmar: si reconstruir el Chorro como el real (recomendado) o dejarlo estilizado y solo cambiar texturas. Nicolás aún no contestó esto explícitamente: pregúntale con una sola pregunta corta.

## 5. Tareas inmediatas (en este orden)
A. LIMPIAR y DIVIDIR `herramientas/portal_suba/construir_portal_suba_v7.gd` (1240 líneas; unas 70 son código muerto: `esfera`, `extruir`, `tarjeta`, `paradero`; 142 líneas vacías). Proponer y hacer esta división:
   - `portal_suba_formas.gd` (~300 líneas: suelo, SuperCADE, portal/plataformas, mobiliario),
   - `portal_suba_materiales.gd` (~200 líneas: `crear_materiales`, `mat_*`),
   - `portal_suba_arboles.gd` (~150 líneas: `malla_arbol`, `arbol`, `crear_repetidas`),
   - `utilidades_3d.gd` (triángulos, mallas, `fusionar`, comunes con el Chorro).
   Comprobar que la arena resultante es idéntica (reconstruir y comparar renders).
B. DOCUMENTAR para que Nicolás pueda SUSTENTAR: comentarios en español en cada bloque del código (qué construye y por qué) + una guía en documento: flujo completo, qué hace cada función, qué datos entran, glosario (malla, material, nodo, MultiMesh, triplanar, triangulación), y tabla "real vs generado". Explicación por bloques/funciones; línea por línea solo en las partes difíciles (trazado del plano, triangulación de polígonos, árboles repetidos). Luego hacer lo mismo con el Chorro cuando esté reconstruido.
C. Reconstruir el Chorro con fotos reales (ver sección 4).
D. Pendientes menores: avisar a Samuel que `TorreColpatria.tscn` tiene un `BotonLocalidad` conectado a la función inexistente `_on_boton_localidades_pressed`; advertencia en `sonido.gd` línea 367; los FPS nunca se midieron en el PC real (pedirle a Nicolás el valor con Depuración → Mostrar FPS); el estado estático de `partida` no se reinicia si se sale a mitad de una pelea.

## 6. Cómo correr las cosas (técnico)
- Se necesita Godot 4.7 para Linux (binario `Godot_v4.7-stable_linux.x86_64`) y `xvfb-run` para renderizar sin pantalla. Clona el repo: `git clone https://github.com/MaYueLRz/DistritoTropel` y trabaja en una COPIA de prueba.
- Reimportar recursos: `godot --headless --editor --quit --path .` (si cambias una textura, borra antes `.godot/imported/<nombre>*`).
- Construir la arena (necesita render, NO headless, por los MultiMesh de árboles):
  `xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s res://herramientas/portal_suba/construir_portal_suba_v7.gd`
  El script guarda `res://arenas/portal_suba.tscn`. El plano se lee de `res://herramientas/portal_suba/plano_v7.json`.
- Scripts de revisión en `herramientas/revision/`: `cenital.gd` (vista desde arriba ortogonal, para comparar con la captura), `vistas.gd` (4 direcciones + aérea), `combate_shot.gd` (carga la escena de combate completa y captura; uso: `-- prefijo res://combate_portal_suba.tscn`). Pasa el prefijo de salida con `-- prefijo`. No llames a ningún script de prueba `juego.gd` (choca con el autoload del proyecto).
- Trampas conocidas: en un script `-s` (SceneTree) `_process` debe terminar con `return false`; las pruebas de render necesitan DirectionalLight3D y un WorldEnvironment con luz ambiente o salen negras; la PRIMERA captura de un render puede salir sin el suelo (capturar un par de frames después); el tonemapper AgX del juego aclara y desatura mucho: las texturas de fondo deben salir más oscuras de lo que parecen; `fusionar()` junta mallas por material en "JuntaN" (no se pueden editar sus tamaños después: escalar el nodo); los materiales `mat_mundo` son triplanar (no usan UV); las texturas con alfa se importan sin compresión con pérdida.
- Dimensiones del Portal: origen en el centro del círculo de pelea; la cámara de combate (`camara_combate.gd`) orbita a 12,5 m, altura 2 m, y empieza mirando hacia −z (norte). `portal_suba.gd` pone cielo, niebla, sol y la cámara.

## 7. Cómo conseguir fotos reales
- Wikimedia Commons: API `https://commons.wikimedia.org/w/api.php` (buscar con `generator=search&gsrnamespace=6`, miniaturas con `iiurlwidth` en tamaños estándar como 640 o 900; otros tamaños dan 404). Anota autor y licencia (`extmetadata`: `LicenseShortName`, `Artist`).
- Mapillary (`mapillary.com/app/?lat=&lng=&z=&mapStyle=Esri+satellite`): vista satelital y fotos a nivel de calle (zoom ≥ 17, clic exacto sobre la línea verde de captura).
- Pasos de procesamiento ya usados (ver `portal_suba/hacer_imagenes_reales.py`): recorte, enderezar perspectiva con OpenCV `getPerspectiveTransform`, quitar etiquetas con `cv2.inpaint`, espejo para que repita sin costura, máscara circular para el dibujo del piso.
- Trazado de planta desde una foto aérea/satelital: escala con la barra de 20 m del mapa, origen en el punto central, clasificar por color (asfalto, ladrillo, verde, techo claro, azul), `cv2.findContours` y `cv2.approxPolyDP`, guardar polígonos en metros en un JSON, triangularlos en Godot con `Geometry2D.triangulate_polygon`.

## 8. Mapa de archivos de `herramientas/`
- `portal_suba/construir_portal_suba_v7.gd` — script que construye el Portal de Suba (v7).
- `portal_suba/plano_v7.json` — polígonos y árboles trazados de la captura satelital.
- `portal_suba/hacer_imagenes_reales.py` — recorta y endereza las fotos reales (murales, letreros).
- `chorro/construir_chorro_quevedo.gd` — script que construye el Chorro actual (versión con fachadas inventadas; es lo que se va a rehacer).
- `texturas/gen_texturas_chorro.py`, `gen_texturas_v4.py`, `gen_portal_suba.py`, `gen_cielo.py` — generaban con código las texturas que se van a reemplazar por fotos.
- `revision/*.gd` — renders de comprobación.

## 9. Honestidad con lo ya hecho
- Reales: mural del Chorro, mural del Portal, letrero SuperCADE, letreros de la estación, logo SITP, banderas (SVG de Wikimedia compuestos), dibujo de la plaza de Suba (de su captura), forma del suelo del Portal (trazada de su captura).
- Generado con código: casi todo el resto (empedrado, paredes, tejas, fachadas, hojas, corteza, adoquín, asfalto, cielo, panorama de ciudad, árboles 3D, letreros del Chorro, afiches, frutas, sombrillas).
