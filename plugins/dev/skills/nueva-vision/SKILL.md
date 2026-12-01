---
name: nueva-vision
description: Actualiza el documento de visión (A1) para un cambio de alcance o estrategia, y abre issues de Backlog si ya es accionable
argument-hint: qué cambia en la visión (texto libre)
---
Actualiza el documento de visión del proyecto (`<Documentación>/A1-Vision/`, con la carpeta del campo **Documentación** de `## Método`, `doc/` si no lo tiene) para reflejar "$ARGUMENTS". Es un documento vivo: se actualiza cuando cambia la visión, no se cierra. Si el proyecto no tiene esa carpeta, dilo y pregunta si crearla.

Los scripts del plugin (`metodo.sh`, `tablero.sh`, `latido.sh`...) están en `${CLAUDE_SKILL_DIR}/../../scripts/` y explican su uso en la cabecera. Lo que depende de Repo y [Repos por área](../../README.md#repos-por-área) sale de `metodo.sh`: `metodo.sh issue <número>` da el tablero, el repo, la carpeta del código y la Verificación de un issue (si el número está en más de un repo, sale con error: pregunta cuál y usa `owner/repo#número`), y `metodo.sh repos`, el repo y la carpeta de cada área. Los `gh` de un issue llevan `-R <su repo>`, y `doc/`, el código, la Verificación y los commits son los de su carpeta.

1. Identifica qué ficheros de la visión afecta el cambio (índice en su `README.md`). Si toca varios, actualízalos todos.
2. Si lo que cambia contradice una ADR aceptada, o es una decisión de arquitectura cara de deshacer, que cruza capas o que cambia un puerto, una entidad o un formato que leen otros, no es visión: para y propón `/dev:crear-decision` en su lugar. Un cambio de arquitectura por debajo de ese umbral sí se escribe aquí, en la arquitectura actual.
3. Si el cambio depende del estado real del código (qué casos de uso o qué piezas existen hoy), audítalo antes de escribir; no lo supongas.
4. Reescribe la sección afectada como si siempre hubiera dicho eso: estado actual, sin historial de cómo se llegó ahí.
5. Valora si lo escrito ya es trabajo accionable (alcance claro, se sabe qué construir) o una idea sin compromiso. En el segundo caso va a "Ampliaciones futuras" y no genera issue.
6. Si es accionable, confirma con el usuario si se abren ya los issues de Backlog (o hazlo directamente si la conversación ya lo deja claro), con `dev:crear-issue` (Skill tool) por cada uno, enlazando a la sección de visión actualizada.
7. Haz commit local de la visión (`docs(vision): ...`). Nunca push.
8. Invoca el skill `dev:revisar-docs` (Skill tool) sin argumento, para que el resto de la documentación (README, Mapa de documentación) refleje la visión nueva.
9. Confirma con un resumen: ficheros tocados, issues creados con su enlace, y que los commits quedan locales.

Si el cambio no encaja con claridad en ninguna sección, pregunta antes de forzarlo.
