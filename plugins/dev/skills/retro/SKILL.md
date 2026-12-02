---
name: retro
description: Retrospectiva del periodo (por defecto 14 días) a partir de commits e issues, con hasta 3 mejoras de proceso que solo entran si el patrón se repite
argument-hint: ventana, 14d por defecto (ej. 7d, 30d, 2w)
---
Retrospectiva del trabajo en la ventana "$ARGUMENTS" (`14d` por defecto; acepta `Nd` o `Nw`). Un único desarrollador + Claude, commits `tipo(ámbito): resumen` con pie `Issue: #NN`, tablero en GitHub Projects. Mide lo que ayuda a decidir qué cambiar en el proceso, no productividad: nada de rankings, horas pico ni líneas por hora.

Los scripts del plugin (`metodo.sh`, `tablero.sh`, `latido.sh`...) están en `${CLAUDE_SKILL_DIR}/../../scripts/` y explican su uso en la cabecera. Lo que depende de Repo y [Repos por área](../../README.md#repos-por-área) sale de `metodo.sh`: `metodo.sh issue <número>` da el tablero, el repo, la carpeta del código y la Verificación de un issue (si el número está en más de un repo, sale con error: pregunta cuál y usa `owner/repo#número`), y `metodo.sh repos`, el repo y la carpeta de cada área. Los `gh` de un issue llevan `-R <su repo>`, y `doc/`, el código, la Verificación y los commits son los de su carpeta.

Es solo lectura salvo el paso 6. Lee antes la sección `## Método` del `CLAUDE.md` del proyecto (tablero, repos relacionados, retoques, metodología, documentación). La carpeta de las retros es `<Documentación>/C7-Cierre/retros/`, con la carpeta del campo **Documentación** (`doc/` si no lo tiene).

1. **Ventana**: fecha de inicio a partir de la fecha de hoy que da el sistema, alineada a medianoche (`--since "AAAA-MM-DDT00:00:00"`). Si el argumento no tiene forma `Nd`/`Nw`, enseña el uso y termina.
2. **Datos**, antes de interpretar nada: `${CLAUDE_SKILL_DIR}/../../scripts/metricas.sh <carpeta del proyecto> <inicio AAAA-MM-DD> --detalle` (la misma medida que usa `/dev:retro-metodo`, con el detalle de esta retro). Da una línea JSON; un `null` es un dato que no se pudo obtener y se escribe "no disponible", nunca 0. Las reglas de medida (reaperturas sin las de menos de 2 minutos, repo compartido, Repos por área) viven en el script: no se recalculan aquí. Además:
   - `cerrados_detalle`: issues completados con su etiqueta de área; `detalle.calientes`, `detalle.commits_repos` y `detalle.retoques`, como dice la cabecera del script.
   - La retro anterior más reciente en la carpeta de las retros, si existe.
3. **Métricas**, en una tabla corta, cada fila con su dato real del JSON:
   - Issues cerrados (`cerrados`, `wontfix`) y abiertos; saldo neto del Backlog.
   - Issues esperando en **In review** (`in_review`) y antigüedad del más viejo (`in_review_dias`): es la revisión del usuario, el cuello de botella típico.
   - `reaperturas` y `fix_tardio` (commits `fix` que citan un issue cerrado antes de la ventana: señal de verificación insuficiente).
   - Commits por tipo (`por_tipo`) y por repo (`detalle.commits_repos`), y `fix_max`, el issue con más commits `fix` y cuántos. Si `fix` supera el 50 % de `codigo`, señálalo, y di si sale sobre todo de ese issue: entonces es la cola de una funcionalidad, no un deterioro general.
   - Puntos calientes (`detalle.calientes`: ficheros tocados 5+ veces).
   - `sin_issue`: commits sin pie `Issue: #NN` que no son `docs`/`chore` (trabajo fuera del tablero). Con `compartido: true`, los de `repo_sin_tablero` son del repo y no de este proyecto.
   - Retoques nuevos por zona (`detalle.retoques`, `null` si no hay tabla de Retoques) y si se repite el mismo tipo de retoque.
4. **Comparación con la retro anterior**, si la hay: delta de las métricas comparables y, para cada una de sus mejoras, `hecha` / `parcial` / `pendiente` / `descartada` con la evidencia. Si es la primera, dilo en una línea.
   - Una mejora `hecha` se juzga por el dato que la motivó: si no se ha movido y ya ha pasado una ventana entera, propón quitar la regla o el paso que añadió (en el informe, como mejora que resta).
   - Una mejora `pendiente` no es deuda: si el patrón que la motivó no ha vuelto a salir, pasa a `descartada` y no se arrastra.
5. **Informe** en la conversación, en este orden y sin secciones vacías:
   - Una frase de resumen del periodo.
   - Lo entregado: issues cerrados agrupados por etiqueta de área, uno por línea con su número.
   - La tabla de métricas y, si aplica, la comparación.
   - Patrones: 2–4 observaciones concretas apoyadas en datos. Sin elogios genéricos.
   - **Mejoras**: como mucho 3, y ninguna es un resultado válido («sin mejoras: el proceso no da señales que cambiar»). Una mejora cambia el proceso, y solo entra si su patrón se repite: 2 casos o más en la ventana, o el mismo patrón que ya señaló la retro anterior. Un fallo suelto es un bug y va como issue normal, no como mejora. Cada una lleva:
     - el dato que la motiva y el coste que evita (fallos, rondas de revisión, reaperturas);
     - si añade una regla, un paso o un campo, qué sustituye o qué dato de la retro siguiente dirá si ha servido;
     - dónde se aplica, empezando por el propio proyecto: su `## Método` (Verificaciones extra), su metodología, una memoria de feedback o el destino que su Metodología dé al aprendizaje (p. ej. una nota técnica). Va al repo del método común solo si el mismo patrón sale también en otro proyecto (en sus retros o en la última de `local/retros/` del método); si no, se aplica en el proyecto y se anota como «candidata a común» para que `/dev:retro-metodo` la recoja si se repite.
     Una mejora que quita una regla o un paso que no ha servido cuenta igual que una que añade.
6. **Guardar**: escribe `AAAA-MM-DD.md` en la carpeta de las retros (sufijo `-2` si ya existe) con la ventana, la tabla de métricas y las mejoras literales (o «sin mejoras»). Commit local `docs(retro): retrospectiva AAAA-MM-DD`. El skill no hace push, pero la retro sube con los demás commits del repo cuando el usuario sube: solo lleva métricas, números de issue y hashes, nunca datos reales.
7. Pregunta qué mejoras convertir en issue, memoria o cambio de skill, y solo tras confirmación invoca `dev:crear-issue` (Skill tool) o escribe la memoria. Editar un skill, un `CLAUDE.md` o el repo del método sigue necesitando confirmación explícita. Revisa también si alguna memoria de feedback del proyecto vale para todos y propón pasarla al método común.

Si la ventana no tiene commits ni issues cerrados, dilo, sugiere una ventana más larga y termina sin guardar nada.
