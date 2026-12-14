---
name: instagram
description: Gestión semanal del Instagram del negocio: mide, revisa las cuentas y prepara la pieza, las historias y la interacción de la semana en un informe para aprobar; con `ejecutar`, publica, sigue, comenta y programa solo lo aprobado
argument-hint: "[preparar] | ejecutar | cuentas"
---
Gestión semanal del perfil de Instagram del proyecto, en dos momentos:

- **`preparar`** (por defecto; los lunes): mide la semana, revisa las cuentas y prepara el material en un informe. Solo lee Instagram y escribe ficheros en la Carpeta.
- **`ejecutar`** (en una sesión con el usuario, después de que revise el informe): publica, sigue, comenta y programa historias, solo lo aprobado y tal como se aprobó.
- **`cuentas`** (una vez al mes): revisión completa de seguidos y seguidores, en su propio informe.

Instagram es un servicio real y el perfil es público: nada que actúe en la cuenta (publicar, seguir, dejar de seguir, comentar, programar, dar «me gusta») se hace en `preparar` ni en `cuentas`, y en `ejecutar` solo tras el sí del usuario en la conversación.

## 0. Datos del proyecto

Lee el bloque **Instagram** de `## Marketing` del `CLAUDE.md` del proyecto (formato en el README del plugin). Si falta, o le falta la Cuenta o la Carpeta, dilo y para. Usa también, si están, la Analítica, los Eventos y las Exclusiones de la misma sección.

Lee de la Carpeta la Estrategia (público, grupos de cuentas, frecuencia, temas, idioma, reglas de texto), el registro semanal (`informes/registro.md`) y el informe semanal más reciente (`informes/*-semana.md`): sus listas de seguidores y su sección «Ejecutado» son el punto de partida.

## 1. Navegador

Antes del primer paso con el navegador, lee el skill de Claude in Chrome y sigue sus reglas (pestaña propia, sin diálogos, cerrar las pestañas al terminar).

- Si hay varios navegadores conectados y ninguno elegido, pregunta cuál con la lista de navegadores conectados. Sin nadie delante (una pasada programada), no elijas: apunta en el informe que la parte de Instagram no se hizo y por qué, y sigue con lo que no la necesita (la Analítica del paso 2.1).
- Comprueba que la cuenta activa en `instagram.com` es la Cuenta (el enlace «Perfil» de la barra lateral lleva a `/<Cuenta>/`). Si es otra, no cambies de cuenta: dilo y sigue sin Instagram.
- Lee con el texto de la página y JavaScript de solo lectura; no pulses nada que no sea abrir una lista o navegar.

## 2. Modo `preparar`

### 2.1 Medición de la semana

La semana es de lunes a domingo, la anterior al día de la pasada.

| Dato | De dónde |
|---|---|
| Publicaciones, seguidores, seguidos | Cabecera del perfil |
| Visualizaciones, interacciones, visitas al perfil, clics en el enlace | `instagram.com/accounts/insights/?timeframe=7`. Tarda unos segundos en cargar las cifras: espera y vuelve a leer hasta que aparezcan «Profile visits» o «Visitas al perfil» |
| Visitas con los Orígenes del bloque Instagram | Analítica: con Umami, `<carpeta del plugin>/scripts/umami-visitas.py` (la carpeta del plugin está dos niveles por encima de la carpeta base de este skill) con `python3 -I`, los datos de Analítica (`--clave` con la ruta del fichero, nunca su contenido), `--desde` y `--hasta` de la semana, `--json` y las Exclusiones como `--excluir`. Cuenta las visitas cuyo `utm_source`/`utm_medium` coincide con cada Origen y, aparte, las que llegan sin UTM con un referrer de Instagram (`instagram.com`, `l.instagram.com`) |
| Reservas atribuidas | De esas mismas visitas, las que tienen el evento de conversión de Eventos |
| Horas dedicadas | El usuario, en `ejecutar` |

Escribe la fila de la semana en `informes/registro.md`, con `—` en lo que no se pudo leer y en las horas. Si la fila ya existe, actualízala.

### 2.2 Cuentas

- **Seguidores**: lee la lista completa (el diálogo de `/<Cuenta>/followers/`, desplazándolo hasta el final) y compárala con la del informe anterior: nuevos y perdidos. De cada nuevo, quién es y si conviene seguirlo de vuelta según los grupos de la Estrategia.
- **Propuesta de cuentas a seguir**, como mucho las que marque la Estrategia por semana, en el orden de sus grupos y empezando por las que ya tienen relación con el negocio. Antes de proponer una, abre su perfil: que existe, que publica (la última publicación, de los últimos meses) y que es quien parece (nombre, localidad, bio). Nada de usuarios deducidos sin abrirlos.
- **Seguidos que no encajan**: si aparece uno nuevo que contradice el posicionamiento de la Estrategia, avísalo. La lista completa se revisa en `cuentas`.

### 2.3 Pieza de la semana

- **Tema**: el siguiente de la Estrategia que no se haya publicado, mirando la rejilla del perfil y las secciones «Ejecutado» de los informes.
- **Creatividad**: con el proceso de Creatividades del bloque Instagram (ficha, HTML por pieza y exportación a imagen). Si ya hay una pieza hecha para ese tema, se usa esa y se dice su versión. Una pieza nueva va como versión nueva, sin pisar las anteriores.
- **Texto**, en el idioma y con las reglas de la Estrategia (sin lenguaje sanitario si lo dice); hashtags y ubicación según la Estrategia; si va en colaboración con otra cuenta.
- **Sin material que convenza** (sin fotos nuevas): propón igualmente una pieza, tipográfica o con las fotos que haya, y dilo. Si al usuario no le convence, esa semana solo van historias.

### 2.4 Historias

Las que marque la Estrategia (temas, frecuencia), cada una con su imagen a 1080 × 1920 hecha con el mismo proceso, su día y su hora. Las de compartir una publicación ajena se proponen con el enlace a la publicación: solo se pueden compartir desde el móvil, las hace el usuario.

### 2.5 Interacción

Abre los perfiles de los grupos prioritarios de la Estrategia (el socio, las cuentas con relación) y lista sus publicaciones de la semana con las que vale la pena interactuar, cada una con su enlace y un comentario propuesto con sentido (no «👏» ni «¡Genial!»). Que quepa en el tiempo de interacción de la Estrategia.

### 2.6 Informe

Escribe `informes/AAAA-MM-DD-semana.md` (fecha de la pasada; sufijo `-2` si ya existe) con, por este orden y sin secciones vacías:

1. **Medición**: la fila del registro y, en una o dos frases, qué cambió respecto a la semana anterior. Con pocos datos (menos de unas 30 visitas), sin tasas.
2. **Cuentas**: seguidores nuevos y perdidos, y la lista completa de seguidores (la necesita el informe siguiente).
3. **Pieza**: tema, ruta de la imagen, texto completo, hashtags, ubicación y colaboración.
4. **Historias**: ruta de cada imagen, día y hora.
5. **Interacción**: enlace y comentario propuesto.
6. **Para aprobar**: una casilla por acción de `ejecutar`, con su texto exacto: `- [ ] Publicar <pieza> con el texto de la sección Pieza`, `- [ ] Seguir @<usuario>`, `- [ ] Comentar <enlace>: «<texto>»`, `- [ ] Programar historia <imagen> el <día> a las <hora>`. Lo que hace el usuario desde el móvil va aparte, sin casilla.
7. **No hecho**: lo que no se pudo leer o preparar, y por qué.

Si la Carpeta está en un repo git, haz commit del informe, del registro y de las piezas nuevas (`docs(instagram): informe semanal AAAA-MM-DD`). Sin push si la Carpeta no tiene remoto.

En la conversación, el resumen: la medición en una línea, la pieza propuesta y cuántas acciones quedan para aprobar. Sin nadie delante, el informe es el resultado.

## 3. Modo `ejecutar`

1. Lee el informe semanal más reciente. Las acciones son las casillas marcadas de «Para aprobar», con los textos tal como quedaron en el informe (el usuario puede haberlos corregido).
2. Enséñale la lista en la conversación y pide un sí explícito. El informe no es el permiso: lo es su respuesta. Lo que pida cambiar se cambia en el informe antes de ejecutar.
3. Ejecuta en este orden, comprobando cada acción en la página después de hacerla:
   - **Publicación**, desde la web de Instagram («Crear»): sube la imagen o el carrusel, pega el texto, pon la ubicación y la colaboración. Si la web no permite algo (programar, colaboración), usa Meta Business Suite («Crear publicación»). Antes del último botón, captura la vista previa y compárala con el informe; si algo no coincide (recorte, texto, ubicación que no aparece), para y pregunta.
   - **Seguir**: cada cuenta aprobada, desde su perfil.
   - **Comentarios**: el texto aprobado, sin cambiar una letra.
   - **Historias**: en Meta Business Suite, «Crear historia» (`business.facebook.com/latest/story_composer/`), destino la Cuenta, «Programar» con el día y la hora aprobados. La primera vez, comprueba en la vista previa que el 1080 × 1920 no sale recortado.
4. Pregunta las horas dedicadas a la semana y escríbelas en el registro.
5. Añade al informe la sección **Ejecutado**: cada acción con hecho o no hecho y el motivo. Commit como en el paso 2.6 (`docs(instagram): ejecutado AAAA-MM-DD`).

Si una acción falla o la página no responde como se espera, no la repitas a ciegas: déjala como no hecha, sigue con las demás y dilo al final.

## 4. Modo `cuentas`

Revisión completa, una vez al mes o cuando el usuario la pida:

1. Lee la lista completa de seguidos y de seguidores. Si el número de la cabecera no coincide con las filas de la lista, dilo (suelen ser cuentas desactivadas o restringidas).
2. Reparte los seguidos en los grupos de la Estrategia, más «personales» y «contradicen el posicionamiento». Marca con «?» lo que no has comprobado.
3. Seguidores: los que se siguen de vuelta y los que no, y las sugerencias de Instagram que encajen.
4. Escribe `informes/AAAA-MM-DD-revision-seguidos.md` con las tablas y una lista de propuestas (dejar de seguir, seguir), y commit como en el paso 2.6.
5. Dejar de seguir o seguir, solo lo que el usuario confirme en la conversación.

## 5. Revisión de la prueba

Si el bloque Instagram tiene Revisión y la fecha ya llegó, `preparar` añade al informe una sección **Revisión** con el registro completo delante: reservas atribuidas frente a horas dedicadas, y las opciones que dé la Estrategia para esa revisión. La decisión es del usuario.

## Nunca

- Actuar en la cuenta sin el sí del usuario en la misma sesión, ni con una pasada programada.
- Leer o responder mensajes directos.
- Comprar seguidores, promocionar publicaciones o crear anuncios.
- Seguir y dejar de seguir en masa, ni pasar del número de cuentas nuevas por semana de la Estrategia.
- Cambiar el perfil (nombre, bio, enlace, foto) o la configuración de la cuenta.
