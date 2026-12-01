#!/usr/bin/env bash
# Lector único de la sección `## Método` del CLAUDE.md de un proyecto, para los scripts y los
# skills del plugin. La carpeta (por defecto, la actual) puede ser cualquiera dentro del proyecto:
# vale el CLAUDE.md con `## Método` más cercano hacia arriba.
#
#   metodo.sh raiz [carpeta]
#       Carpeta del proyecto: la de ese CLAUDE.md.
#   metodo.sh campo <campo>[/<subcampo>] [carpeta]
#       Texto del campo tras los dos puntos y, debajo, una línea por elemento de su lista anidada,
#       sin el guion. Con subcampo (`Demo/Fichero`), solo el texto de ese elemento. Una aclaración
#       entre paréntesis tras el nombre (`Verificación (desde ...)`) se queda al principio del
#       texto. Sale con 1 si el campo no está.
#   metodo.sh tablero [carpeta]
#       `<owner> <número> <límite de In review>`, con límite 10 si el campo falta. Sale con 1 si
#       el campo Tablero no da owner y número.
#   metodo.sh repos [carpeta]
#       Una línea por repo, separada por tabuladores: `<área> <owner/repo> <carpeta> <Verificación>`.
#       La primera es la del campo Repo (o la raíz, sin él), con área `-`; después, una por línea
#       de Repos por área, con su Verificación o vacía. La carpeta es absoluta. Sin campo Repo, el
#       repo sale como `-`: es el de `gh repo view` en la raíz, que aquí no se consulta.
#   metodo.sh issue <número | owner/repo#número> [carpeta]
#       Datos de un issue, `clave=valor` por línea: owner, tablero, limite, repo, area, carpeta,
#       verificacion, item, status y size (vacíos si no está en el tablero; size, también si el
#       tablero no tiene el campo Size o el item no lo tiene puesto). Con un número
#       suelto, el repo es el del item del tablero con ese número en un repo del proyecto; si hay
#       más de uno, sale con error y pide owner/repo#número.
#
# Sale con 2 si no encuentra un CLAUDE.md con `## Método`. Vale para el bash 3.2 de macOS.
set -u

uso() {
	sed -n '2,/^$/s/^# \{0,1\}//p' "$0" >&2
	exit 2
}

# Carpeta del CLAUDE.md con `## Método` desde $1 hacia arriba. La carpeta puede no existir aún
# (un Write que crea carpetas): se empieza por la primera que exista.
raiz() {
	local d=$1
	while [ ! -d "$d" ]; do d=$(dirname "$d"); done
	d=$(CDPATH='' cd -- "$d" && pwd) || return 2
	while :; do
		if [ -f "$d/CLAUDE.md" ] && grep -q '^## Método' "$d/CLAUDE.md"; then
			printf '%s\n' "$d"
			return 0
		fi
		[ "$d" = / ] && break
		d=$(dirname "$d")
	done
	echo "No hay un CLAUDE.md con ## Método en $1 ni más arriba" >&2
	return 2
}

# Líneas de la sección `## Método`, sin retornos de carro.
seccion() { tr -d '\r' <"$1/CLAUDE.md" | awk '/^## Método/ { p = 1; next } /^## / { p = 0 } p'; }

# Valor de un campo (y de un subcampo, si lo hay) de la sección que llega por stdin.
campo() {
	local nombre=$1 subcampo=''
	case $nombre in */*) subcampo=${nombre#*/} nombre=${nombre%%/*} ;; esac
	awk -v nombre="$nombre" -v subcampo="$subcampo" '
		# «nombre: valor» o «nombre (aclaración): valor»; deja el valor en VALOR.
		function coincide(texto, n,   resto) {
			if (index(texto, n) != 1) return 0
			resto = substr(texto, length(n) + 1)
			if (resto ~ /^:/) sub(/^:[ \t]*/, "", resto)
			else if (resto ~ /^ \([^)]*\):/) sub(/^ /, "", resto)
			else return 0
			sub(/[ \t]+$/, "", resto)
			VALOR = resto
			return 1
		}
		/^- / {
			if (dentro) exit
			if (coincide(substr($0, 3), nombre)) {
				dentro = 1
				if (subcampo == "" && VALOR != "") print VALOR
			}
			next
		}
		dentro && /^[ \t]+- / {
			linea = $0
			sub(/^[ \t]+- /, "", linea)
			sub(/[ \t]+$/, "", linea)
			if (subcampo == "") print linea
			else if (coincide(linea, subcampo)) { print VALOR; hallado = 1; exit }
		}
		END { if (subcampo == "") exit !dentro; exit !hallado }'
}

# Ruta absoluta de la carpeta $2 relativa a la raíz $1, sin barra final.
carpeta_de() {
	local rel=${2%/} ruta
	case $rel in
	'' | .) printf '%s' "$1"; return ;;
	./*) rel=${rel#./} ;;
	esac
	ruta="$1/$rel"
	(CDPATH='' cd -- "$ruta" 2>/dev/null && pwd) || printf '%s' "$ruta"
}

tablero() {
	local sec=$1 t owner numero limite
	t=$(printf '%s\n' "$sec" | campo Tablero | head -1)
	owner=$(printf '%s' "$t" | sed -n 's/.*owner `\([^`]*\)`.*/\1/p')
	numero=$(printf '%s' "$t" | sed -n 's/.*número `\([0-9][0-9]*\)`.*/\1/p')
	limite=$(printf '%s\n' "$sec" | campo 'Límite de In review' | head -1 | sed -n 's/^\([0-9][0-9]*\).*/\1/p')
	if [ -z "$owner" ] || [ -z "$numero" ]; then
		echo "El campo Tablero del ## Método no da owner y número" >&2
		return 1
	fi
	printf '%s %s %s\n' "$owner" "$numero" "${limite:-10}"
}

repos() {
	local r=$1 sec=$2 repo rel area verificacion
	# Campo Repo: `owner/repo` en `carpeta` (lo demás de la línea es una nota).
	IFS=$'\t' read -r repo rel <<EOF
$(printf '%s\n' "$sec" | campo Repo | head -1 | awk '{
	repo = "-"; rel = "."
	if (match($0, /`[^`]*`/)) { repo = substr($0, RSTART + 1, RLENGTH - 2); resto = substr($0, RSTART + RLENGTH) }
	if (match(resto, / en `[^`]*`/)) rel = substr(resto, RSTART + 5, RLENGTH - 6)
	print repo "\t" rel
}')
EOF
	verificacion=$(printf '%s\n' "$sec" | campo Verificación | awk 'NR > 1 { printf "; " } { printf "%s", $0 }')
	printf '%s\t%s\t%s\t%s\n' - "${repo:--}" "$(carpeta_de "$r" "${rel:-.}")" "$verificacion"
	# Repos por área: `etiqueta`: `owner/repo` en `carpeta`[, Verificación `orden`].
	printf '%s\n' "$sec" | campo 'Repos por área' | awk '{
		if (!match($0, /^`[^`]*`:/)) next
		area = substr($0, 2, RLENGTH - 3); resto = substr($0, RLENGTH + 1)
		if (!match(resto, /`[^`]*`/)) next
		repo = substr(resto, RSTART + 1, RLENGTH - 2); resto = substr(resto, RSTART + RLENGTH)
		rel = "."
		if (match(resto, / en `[^`]*`/)) rel = substr(resto, RSTART + 5, RLENGTH - 6)
		verificacion = ""
		if (match(resto, /Verificación /)) verificacion = substr(resto, RSTART + RLENGTH)
		print area "\t" repo "\t" rel "\t" verificacion
	}' | while IFS=$'\t' read -r area repo rel verificacion; do
		printf '%s\t%s\t%s\t%s\n' "$area" "$repo" "$(carpeta_de "$r" "$rel")" "$verificacion"
	done
}

minusculas() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

issue() {
	local arg=$1 r=$2 sec=$3 t owner numero limite lista principal n fijo items candidatos cuantos
	local repo item status size etiquetas linea area carpeta verificacion
	t=$(tablero "$sec") || return 1
	read -r owner numero limite <<<"$t"
	lista=$(repos "$r" "$sec")
	principal=$(printf '%s\n' "$lista" | head -1 | cut -f2)
	if [ "$principal" = - ]; then
		principal=$(cd "$r" && gh repo view --json nameWithOwner -q .nameWithOwner 2>/dev/null)
		[ -n "$principal" ] || { echo "Sin campo Repo y sin repo de GitHub en $r" >&2; return 1; }
		lista=$(printf '%s\n' "$lista" | awk -F'\t' -v OFS='\t' -v p="$principal" 'NR == 1 { $2 = p } { print }')
	fi
	fijo=''
	case $arg in
	*/*#*) fijo=${arg%#*} n=${arg##*#} ;;
	*) n=${arg#\#} ;;
	esac
	case $n in '' | *[!0-9]*) echo "Número de issue no válido: $arg" >&2; return 1 ;; esac
	if [ -n "$fijo" ] && ! printf '%s\n' "$lista" | cut -f2 | grep -qixF -- "$fijo"; then
		echo "$fijo no es un repo del proyecto (campos Repo y Repos por área)" >&2
		return 1
	fi

	items=$(gh project item-list "$numero" --owner "$owner" --format json --limit 500) || {
		echo "No se pudo leer el tablero $owner/$numero" >&2
		return 1
	}
	# Items con ese número en un repo del proyecto (o en el dado): el tablero puede tener otros
	# repos con los mismos números. Campos separados por \x1f: con tabuladores, `read` juntaría
	# los vacíos (un item sin Size ni etiquetas).
	candidatos=$(printf '%s' "$items" | jq -r --argjson n "$n" \
		--arg repos "$(if [ -n "$fijo" ]; then printf '%s' "$fijo"; else printf '%s\n' "$lista" | cut -f2; fi)" '
		($repos | ascii_downcase | split("\n")) as $propios
		| .items[] | select(.content.number == $n and ((.content.repository // "" | ascii_downcase) as $r | $propios | index($r)))
		| [.content.repository, .id, (.status // ""), (.size // ""), ((.labels // []) | join(","))]
		| join("\u001f")')
	cuantos=$(printf '%s' "$candidatos" | grep -c .)
	if [ "$cuantos" -gt 1 ]; then
		echo "El #$n está en el tablero en más de un repo del proyecto ($(printf '%s\n' "$candidatos" | cut -d$'\x1f' -f1 | paste -sd, - | sed 's/,/, /g')): usa owner/repo#$n" >&2
		return 1
	fi
	if [ "$cuantos" -eq 1 ]; then
		IFS=$'\x1f' read -r repo item status size etiquetas <<<"$candidatos"
	elif [ -n "$fijo" ]; then
		repo=$fijo item='' status='' size='' etiquetas=''
	elif [ "$(printf '%s\n' "$lista" | cut -f2 | tr '[:upper:]' '[:lower:]' | sort -u | grep -c .)" -eq 1 ]; then
		repo=$principal item='' status='' size='' etiquetas=''
	else
		echo "El #$n no está en el tablero $owner/$numero: usa owner/repo#$n" >&2
		return 1
	fi

	# Línea de repos del issue: la de una etiqueta de área suya con ese repo; si no, la de Repo
	# si es ese repo; si no, la primera de Repos por área con ese repo.
	linea=$(printf '%s\n' "$lista" | awk -F'\t' -v repo="$(minusculas "$repo")" -v etiquetas=",$etiquetas," '
		tolower($2) != repo { next }
		NR > 1 && index(etiquetas, "," $1 ",") { print; hallada = 1; exit }
		!primera { primera = $0 }
		NR == 1 { principal = $0 }
		END { if (!hallada) print (principal != "" ? principal : primera) }')
	IFS=$'\t' read -r area _ carpeta verificacion <<<"$linea"
	[ "$area" = - ] && area=''
	printf 'owner=%s\ntablero=%s\nlimite=%s\nrepo=%s\narea=%s\ncarpeta=%s\nverificacion=%s\nitem=%s\nstatus=%s\nsize=%s\n' \
		"$owner" "$numero" "$limite" "$repo" "$area" "$carpeta" "$verificacion" "$item" "$status" "$size"
}

orden=${1:-}
[ -n "$orden" ] || uso
shift
case $orden in
raiz | tablero | repos) [ $# -le 1 ] || uso; carpeta=${1:-.} ;;
campo | issue) [ $# -ge 1 ] && [ $# -le 2 ] || uso; carpeta=${2:-.} ;;
*) uso ;;
esac
r=$(raiz "$carpeta") || exit 2
case $orden in
raiz) printf '%s\n' "$r" ;;
campo) seccion "$r" | campo "$1" ;;
tablero) tablero "$(seccion "$r")" ;;
repos) repos "$r" "$(seccion "$r")" ;;
issue) issue "$1" "$r" "$(seccion "$r")" ;;
esac
