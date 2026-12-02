#!/usr/bin/env bash
# Imprime un apartado de un documento markdown: desde su encabezado hasta el siguiente del mismo
# nivel o superior. Vale para `metodologia.md` y para el documento de metodología del proyecto.
#
#   seccion.sh <fichero> <apartado> [<apartado>...]
#       El apartado se da por el comienzo del texto de su encabezado (`C1`, `C2`, `Nivel B`): casa
#       con `### C1. Análisis`, no con `### C10`. Se ignoran los encabezados dentro de bloques de
#       código. Un apartado que no está no da nada y no es un error: así un proyecto sin ese
#       apartado en su documento deja solo la parte común. Sale con 2 si el fichero no existe.
set -u
[ "$#" -ge 2 ] || { echo "uso: seccion.sh <fichero> <apartado>..." >&2; exit 2; }
f=$1; shift
[ -f "$f" ] || { echo "seccion.sh: no existe $f" >&2; exit 2; }
for a in "$@"; do
  awk -v a="$a" '
    /^```/ { fence = !fence }
    !fence && /^#+ / {
      n = match($0, /[^#]/) - 1
      t = substr($0, n + 2)
      if (on && n <= nivel) on = 0
      if (!on && index(t, a) == 1 && substr(t, length(a) + 1, 1) !~ /[A-Za-z0-9]/) { on = 1; nivel = n }
    }
    on { print }
  ' "$f"
done
