---
name: higiene-tablero
description: Repasa el tablero para proponer qué Done archivar, qué Backlog cerrar o mover, qué etiquetas de rama borrar y qué ADR y reglas podar, y avisa de los issues revisados con commits sin subir, sin actuar sin confirmación
---
Higiene periódica del tablero indicado en la sección `## Método` del `CLAUDE.md` del proyecto. Son cinco problemas distintos y ninguno se ejecuta sin confirmación del usuario: los dos primeros son decisiones de prioridad, no algo mecánico, el tercero sale del disco, el cuarto quita etiquetas y el quinto cambia decisiones y reglas.

Los scripts del plugin (`metodo.sh`, `tablero.sh`, `latido.sh`...) están en `${CLAUDE_SKILL_DIR}/../../scripts/` y explican su uso en la cabecera. Lo que depende de Repo y [Repos por área](../../README.md#repos-por-área) sale de `metodo.sh`: `metodo.sh issue <número>` da el tablero, el repo, la carpeta del código y la Verificación de un issue (si el número está en más de un repo, sale con error: pregunta cuál y usa `owner/repo#número`), y `metodo.sh repos`, el repo y la carpeta de cada área. Los `gh` de un issue llevan `-R <su repo>`, y `doc/`, el código, la Verificación y los commits son los de su carpeta.

1. **Done a archivar**: lista los issues en Status **Done** (`tablero.sh lista Done`, que da el id del item, `owner/repo#número` y título; cruzado por número y repo con `gh issue list --state closed --json number,title,closedAt` de cada repo para la fecha de cierre; ver [Item de un issue en el tablero](../../README.md#item-de-un-issue-en-el-tablero)). Señala como candidatos los cerrados hace más de ~3 meses (o el umbral que dé el usuario). Archivar no borra ni reabre: solo los saca de la vista por defecto.
2. **Backlog a revisar**: lista los issues en **Backlog** (`tablero.sh lista Backlog`) y, con un vistazo al título y las primeras líneas, da una señal tentativa para cada uno:
   - sigue vigente,
   - candidato a `wontfix` (contexto cambiado, resuelto en otro issue, decisión posterior que lo hizo irrelevante),
   - candidato a **Ready** si el alcance está claro y no depende de nada más.
3. **Commits sin subir**: `sin-subir.sh <carpeta del proyecto>`. Hace `git fetch` en la carpeta del código y en las de Repos relacionados, y da una línea por repo e issue del pie (`owner/repo#NN`) con el número de commits que aún no están en la rama remota. Cruza esas referencias con los issues en **In review** (`tablero.sh lista "In review"`) o **Done** del tablero y señala cada uno: su código solo está en local, no llega a otras máquinas ni pasa por el CI. Da aparte los `sin-pie` (commits sin issue) y las `sin-remota` (rama sin upstream), con su recuento por repo.
4. **Etiquetas de rama sin rama**: para cada etiqueta `rama:<nombre>` del repo (`gh label list --search rama: --json name`), mira si la rama sigue viva y sin integrar (`git -C <carpeta del código> branch -a --no-merged <rama principal>`). Si ya está integrada en la rama principal o no existe, propón borrar la etiqueta (ver [Ramas largas](../../README.md#ramas-largas)) y di cuántos issues abiertos la llevan todavía: esos pasan a ser de main.
5. **Decisiones y reglas a podar**: cada ADR y cada regla restringe lo que viene después, y solo se añaden. Si el proyecto tiene `doc/A2-ADR/`, lee cada ADR no `Superada` ni `Rechazada`:
   - superada o ampliada en parte por otra (su `## Estado` dice «superada en parte», «el punto X, superado por», «ampliada por» o parecido), con lo que hay que leer dos ficheros para saber qué rige: agrupa las cadenas y propón una ADR consolidadora por cadena con `/dev:crear-decision`, que repita lo vigente de todas;
   - aceptada pero que ya no describe el código (un fichero, módulo, comando o formato que cita no existe o hace otra cosa; compruébalo con `ls` o `grep` en la carpeta del código), propón revisarla: sustituirla o corregir el código.

   Si hay ADR vigentes y la visión (`<Documentación>/A1-Vision/`) no tiene arquitectura actual, propón crearla con `/dev:nueva-vision`, a partir de las ADR vigentes y del código: sin ella, saber cómo funciona el proyecto obliga a leer todas las ADR.

   Repasa también las reglas del documento de **Metodología** del proyecto, si lo tiene, y, en el repo del método común, las de `plugins/dev/metodologia.md` y `estilo/`: para cada una busca el fallo que evita, en su propio texto o en el `git log -L` de su línea. La que no tiene ninguno nombrable es candidata a quitarse. Da la lista con el fichero, la regla en una línea y por qué no se encontró motivo; no la edites.
6. Presenta las cinco listas y espera la decisión del usuario antes de tocar nada.
7. Tras confirmación explícita, ejecuta lo acordado issue por issue:
   - Archivar: `gh project item-archive <número> --owner <owner> --id <item-id>`, con el id que da `tablero.sh lista`.
   - Wontfix: skill `dev:cerrar-issue-wontfix` (Skill tool) para cada uno.
   - A Ready: `tablero.sh estado <issue> Ready`.
   - Subir: `git push` (sin forzar) del repo que el usuario haya confirmado; sube todos sus commits pendientes, no solo los de un issue.
   - Etiqueta de rama: `gh label delete <etiqueta> --yes`.
   - ADR consolidadora: skill `dev:crear-decision` (Skill tool) por cadena.
   - Regla a quitar: edición del documento y commit local (`docs(...): ...`), sin push. En el repo del método común, un issue con `dev:crear-issue` en su lugar: el cambio vale para todos los proyectos.
8. Resume: cuántos archivados, cuántos cerrados como wontfix, cuántos movidos a Ready, qué repos se subieron, qué etiquetas de rama se borraron, qué ADR y reglas se podaron y cuántos se quedaron igual.

Si no hay issues en Done ni en Backlog, ni commits sin subir, ni etiquetas de rama sin rama, ni ADR o reglas que podar, dilo y termina.
