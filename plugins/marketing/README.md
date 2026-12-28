# Plugin `marketing`

Revisión de campañas de pago y del tráfico que traen, y gestión semanal de Instagram y de LinkedIn. Los skills son los mismos para todos los proyectos; lo que cambia entre proyectos lo leen de la sección `## Marketing` del `CLAUDE.md` del proyecto.

Se instala con `/plugin install marketing --marketplace davidbp845/metodo`.

| Skill | Qué hace |
|---|---|
| `/marketing:revisar-ads` | Ordena y convierte las exportaciones de Google Ads y Search Console, dice cuáles faltan, las cruza con la analítica web, da el informe y lo guarda; con `verificar`, comprueba un cambio aplicado en Ads contra lo propuesto |
| `/marketing:instagram` | Mide la semana, revisa las cuentas y prepara la pieza, las historias y la interacción en un informe para aprobar; con `ejecutar`, publica, sigue, comenta y programa solo lo aprobado, y con `cuentas`, revisa la lista completa de seguidos y seguidores |
| `/marketing:linkedin` | Sin abrir LinkedIn: apunta la medición que da el usuario, prepara el borrador del post y redacta comentarios y mensajes en un informe; con `perfil`, revisa los textos del perfil |

## Scripts

| Script | Qué hace |
|---|---|
| `scripts/ads-descargas.mjs` | Baja las exportaciones de Google Ads y Search Console y las ordena en `<Carpeta>/datos/AAAA-MM-DD/`, manejando un Chromium abierto con `--remote-debugging-port` y la sesión iniciada. Solo lee la cuenta; sin dependencias (Node ≥ 22); `--help` da las opciones |
| `scripts/umami-visitas.py` | Lista las visitas de Umami una a una (origen, `utm_term`, ciudad, páginas, eventos) y, con `--pagina` y `--profundidad`, cuenta hasta dónde baja cada una en la landing, por origen. Solo lectura y solo biblioteca estándar; `--help` da las opciones |

## Carpeta de datos de Ads

Las exportaciones y los informes llevan cifras de gasto y datos de visitas, así que no van a ningún repo: la Carpeta está en el `.gitignore` del proyecto y entra en las copias de seguridad de la máquina.

```
<Carpeta>/
├── checklist-descargas.md           # opcional: qué bajar y dónde, con los datos del proyecto
├── datos/AAAA-MM-DD/                # exportaciones de Ads del rango completo, del día en que se bajaron
│   ├── desde-cambio/                # las de Ads desde el último cambio aplicado
│   └── search-console/
└── informes/AAAA-MM-DD-revision-ads.md
```

## Sección `## Marketing` del proyecto

Los skills la leen al empezar. `/marketing:revisar-ads` para si falta la Carpeta; `/marketing:instagram`, si falta el bloque Instagram o su Cuenta o su Carpeta; `/marketing:linkedin`, si falta el bloque LinkedIn o su Carpeta o su Estrategia.

```markdown
## Marketing

- Carpeta: `ads/` (ignorada por git)
- Campaña: «Búsqueda · Nombre» (ID `NNNN`), desde AAAA-MM-DD
- Analítica: Umami en `https://stats.ejemplo.org`, website `<id>`, equipo `<id>`; usuario de solo lectura `lector`, contraseña en `~/.umami-lector/clave.txt`
- Eventos: conversión `reserva-creada`; embudo `chat-abierto`, `chat-primer-mensaje`
- Landing: `/masaje-ciudad/`; profundidad `landing-precios`, `landing-resenas`, `landing-final`
- Medición de conversiones: `doc/A2-ADR/NNNN-medicion.md`
- Exclusiones:
  - Firefox de Android en Ciudad: el móvil del dueño
- Instagram:
  - Cuenta: `negocio.ejemplo`
  - Carpeta: `../impresos/instagram/`
  - Estrategia: `estrategia.md`
  - Creatividades: ficha en `ficha.md`; piezas en `propio/`, exportadas a imagen con `propio/exportar.sh`
  - Orígenes: `utm_source=instagram&utm_medium=bio` (enlace de la bio), `utm_source=socio&utm_medium=instagram` (historias del socio)
  - Revisión: AAAA-MM-DD
- LinkedIn:
  - Carpeta: `linkedin/` (`informes/`, ignorada por git)
  - Estrategia: `estrategia.md`
  - Orígenes: `utm_source=linkedin&utm_medium=post` (enlaces de los posts), `utm_source=linkedin&utm_medium=perfil` (enlace del perfil)
  - Revisión: AAAA-MM-DD
```

| Campo | Obligatorio | Uso |
|---|---|---|
| Carpeta | Para `revisar-ads` | Dónde viven `datos/` e `informes/` de Ads, relativa a la raíz del proyecto |
| Campaña | No | Nombre, ID y fecha de inicio: el rango «desde el inicio» de las exportaciones |
| Analítica | No | Herramienta, URL, identificadores y dónde está la credencial (nunca la credencial). Sin él, el skill no cruza los clics con visitas y lo dice |
| Eventos | No | Evento de conversión y eventos previos del embudo |
| Landing | No | Ruta de la página de destino de los anuncios y, si la web los envía, los eventos que marcan hasta dónde baja la visita, de arriba abajo. Sin él, el skill no mide la profundidad |
| Medición de conversiones | No | Documento que decide cómo se miden las conversiones. Con él, el skill no recomienda una etiqueta de conversiones que ese documento descarta |
| Exclusiones | No | Visitas que no son clientes (dispositivos propios, robots conocidos), cada una con cómo reconocerla |
| Instagram | Para `instagram` | Bloque del perfil de Instagram, con los subcampos de la tabla siguiente |
| LinkedIn | Para `linkedin` | Bloque del perfil de LinkedIn, con los subcampos de su tabla |

### Bloque Instagram

| Subcampo | Obligatorio | Uso |
|---|---|---|
| Cuenta | Sí | Usuario del perfil, sin `@`. El skill comprueba que es la cuenta activa en el navegador antes de leer nada |
| Carpeta | Sí | Carpeta de trabajo, relativa a la raíz del proyecto. Dentro van la Estrategia, las piezas y `informes/` (`registro.md`, `AAAA-MM-DD-semana.md`, `AAAA-MM-DD-revision-seguidos.md`). Puede estar en git: no lleva cifras de gasto, y el perfil, sus seguidores y sus estadísticas son del propio negocio |
| Estrategia | No | Documento, relativo a la Carpeta, con el público, los grupos de cuentas, la frecuencia, los temas, el idioma, las reglas del texto y el número de cuentas nuevas por semana. Sin él, el skill solo mide y revisa cuentas |
| Creatividades | No | Cómo se hacen las piezas: ficha, dónde van y cómo se exportan a imagen. Sin él, el skill propone el texto y deja la imagen al usuario |
| Orígenes | No | Parámetros UTM de los enlaces que llevan de Instagram a la web, cada uno con qué enlace es. Con la Analítica, el skill cuenta las visitas y las reservas de cada uno |
| Revisión | No | Fecha en que se decide si el perfil sigue con el ritmo de la Estrategia. Desde ese día, `preparar` añade la sección de revisión al informe |

### Bloque LinkedIn

| Subcampo | Obligatorio | Uso |
|---|---|---|
| Carpeta | Sí | Carpeta de trabajo, relativa a la raíz del proyecto. Dentro van la Estrategia e `informes/` (`registro.md`, `AAAA-MM-DD-semana.md`, `AAAA-MM-DD-perfil.md`). `informes/` lleva nombres de personas y conversaciones: va en el `.gitignore` del proyecto y en las copias de seguridad de la máquina |
| Estrategia | Sí | Documento, relativo a la Carpeta, con el objetivo y qué cuenta como resultado, el público, los temas y de dónde sale su material, la frecuencia y el tiempo semanal, el idioma, las reglas del texto y la discreción (qué no se dice en público) |
| Orígenes | No | Parámetros UTM de los enlaces que llevan de LinkedIn a la web, cada uno con qué enlace es. Con la Analítica, el skill cuenta las visitas de cada uno |
| Revisión | No | Fecha en que se decide si se sigue con el ritmo de la Estrategia. Desde ese día, `preparar` añade la sección de revisión al informe |
