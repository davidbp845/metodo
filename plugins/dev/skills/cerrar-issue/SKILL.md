---
name: cerrar-issue
description: Cierra un issue verificado y cambia su Status a In review
argument-hint: número de issue
---
Los scripts del plugin (`metodo.sh`, `tablero.sh`, `latido.sh`...) están en `${CLAUDE_SKILL_DIR}/../../scripts/` y explican su uso en la cabecera. Lo que depende de Repo y [Repos por área](../../README.md#repos-por-área) sale de `metodo.sh`: `metodo.sh issue <número>` da el tablero, el repo, la carpeta del código y la Verificación de un issue (si el número está en más de un repo, sale con error: pregunta cuál y usa `owner/repo#número`), y `metodo.sh repos`, el repo y la carpeta de cada área. Los `gh` de un issue llevan `-R <su repo>`, y `doc/`, el código, la Verificación y los commits son los de su carpeta.

Cierra el issue `$ARGUMENTS` del tablero indicado en la sección `## Método` del `CLAUDE.md` del proyecto:
1. Si la carpeta del código (la de `metodo.sh issue $ARGUMENTS`) es un submódulo de la raíz del proyecto y la raíz no tiene remoto (un contenedor local), mira el puntero: `git -C <raíz> status --short <carpeta>`. Si sale modificado, haz su commit en la raíz (solo el puntero, `git add <carpeta>`, con el pie del issue), como permite la política de `CLAUDE.md`; si no se puede, dilo en el resumen. No cierres con el puntero pendiente sin decirlo.
2. Comenta en el issue qué se implementó y cómo se verificó (comandos de Verificación, verificaciones extra, comprobaciones manuales). En un `bug`, di también dónde más aparecía el mismo fallo y qué se hizo con cada sitio, o que no aparece en ningún otro. Si el proyecto tiene Metodología, sigue el índice de la verificación de C5: el de la parte común (`${CLAUDE_SKILL_DIR}/../../metodologia.md`) con lo que añada el documento del proyecto. Si ya se comentó el plan al empezar, este es el comentario de cierre con los resultados. Un issue de un área de **Repos por área** sin Verificación propia no tiene verificación automática: el comentario dice qué tiene que revisar el usuario en In review.
   Los hashes que cita el comentario se copian de `git -C <repo> log --format='%h %s'` de cada repo, nunca de memoria ni del resumen de otro paso. Antes de publicarlo, `git -C <repo> cat-file -t <hash>` de cada uno tiene que dar `commit` en el repo donde dice el comentario que está.
3. Cierra el issue (`gh issue close`).
4. Pon su Status a **In review** con `tablero.sh estado $ARGUMENTS "In review"`, nunca a Done salvo que el usuario lo pida para este issue. El script localiza el item por número y repo, espera a la automatización del tablero «item closed → Done», que puede pisarlo, y deshace una vez su paso a Done y la reapertura del issue que eso provoque. Si sale con error (no hay un solo item, o el issue queda abierto o en Done), dilo en el resumen en vez de insistir.
   Quita el latido del issue, si se fijó al empezar: `latido.sh quitar $ARGUMENTS` (sin latido fijado, no hace nada).
5. Sube los commits: `git push` sin forzar en la carpeta del código y en cada repo relacionado con commits del issue. Si la rama no tiene rama remota o el push se rechaza, no hagas pull, rebase ni fuerces: dilo en el resumen.
6. Si una ADR de `doc/A2-ADR/` cita este issue en su `## Estado`, sigue en `Propuesta` y ya tiene todos sus issues cerrados, pregunta si pasa a `Aceptada`: aceptar una decisión es del usuario. Si dice que sí, cambia la primera palabra de su Estado y su fila del índice `README.md`, con commit local `docs(adr): ...`.
7. Termina con un resumen ejecutivo de dos o tres líneas: el issue cerrado con su enlace y solo lo que necesita al usuario (una ADR por aceptar, un push que no salió). El detalle está en el comentario del issue y no se repite.

Si el issue no está terminado y verificado, dilo en vez de cerrarlo.
