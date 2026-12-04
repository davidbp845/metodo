#!/usr/bin/env bash
# Pasos fijos del tablero de GitHub Projects de un proyecto con `## Método`, para los skills y las
# sesiones desatendidas. El tablero, los repos y el límite salen de metodo.sh; la carpeta (por
# defecto, la actual) puede ser cualquiera dentro del proyecto.
#
#   tablero.sh estado <issue> <Status> [carpeta]
#       Pasa el item del issue (número, o owner/repo#número) al Status dado, localizado por número
#       y repo (`metodo.sh issue`). Con In review espera a la automatización del tablero, vuelve a
#       leer y deshace una vez su paso a Done y la reapertura del issue que eso provoque (solo
#       vuelve a cerrar un issue que estaba cerrado al empezar). Sale con error si no hay
#       exactamente un item, o si el issue queda abierto o en Done.
#   tablero.sh cola [carpeta]
#       Cola de revisión y Ready de la rama actual de la carpeta del código, `clave=valor` por
#       línea: in_review, limite, rama, ready (los de esta rama), otras_ramas (los de otras ramas),
#       una línea `issue=<owner/repo>#<número> <título>` por cada Ready de la rama y una
#       `otra_rama=<owner/repo>#<número> <título>` por cada uno de otra. En la rama
#       principal (la de origin/HEAD; sin remoto, main o master) cuentan los Ready sin etiqueta
#       `rama:*`; en otra, los que llevan `rama:<rama>`.
#   tablero.sh lista <Status> [carpeta]
#       Los items sin archivar del tablero en ese Status (sin distinguir mayúsculas), en el orden
#       del tablero: una línea por item, separada por tabuladores:
#       `<id del item> <owner/repo>#<número> <título>`, con `borrador` en vez de la referencia si
#       no es un issue ni un PR.
#
# TABLERO_ESPERA: segundos que se espera a la automatización tras pasar a In review (5).
# Vale para el bash 3.2 de macOS.
set -u

aqui=$(CDPATH='' cd -- "$(dirname "$0")" && pwd)
. "$aqui/gh-tablero.sh"
uso() {
	sed -n '2,/^$/s/^# \{0,1\}//p' "$0" >&2
	exit 2
}

estado() {
	local issue=$1 pedido=$2 carpeta=$3 datos owner numero repo item n ids proyecto campo opcion status
	local inicial s e puestos cerrado
	datos=$("$aqui/metodo.sh" issue "$issue" "$carpeta") || exit 1
	valor() { printf '%s\n' "$datos" | sed -n "s/^$1=//p"; }
	owner=$(valor owner) numero=$(valor tablero) repo=$(valor repo) item=$(valor item)
	n=${issue##*#}
	[ -n "$item" ] || { echo "El #$n de $repo no está en el tablero $owner/$numero" >&2; exit 1; }

	# Ids del tablero, del campo Status y de la opción pedida (sin distinguir mayúsculas).
	ids=$(gql -f owner="$owner" -F numero="$numero" -f query='
		query($owner: String!, $numero: Int!) { repositoryOwner(login: $owner) { ... on ProjectV2Owner {
		  projectV2(number: $numero) { id field(name: "Status") { ... on ProjectV2SingleSelectField { id options { id name } } } } } } }' \
		--jq '.data.repositoryOwner.projectV2') || { echo "No se pudo leer el tablero $owner/$numero" >&2; exit 1; }
	proyecto=$(printf '%s' "$ids" | jq -r '.id // empty')
	campo=$(printf '%s' "$ids" | jq -r '.field.id // empty')
	opcion_de() { printf '%s' "$ids" | jq -r --arg s "$1" '.field.options[]? | select((.name | ascii_downcase) == ($s | ascii_downcase)) | "\(.id)\t\(.name)"'; }
	IFS=$'\t' read -r opcion status <<<"$(opcion_de "$pedido")"
	if [ -z "$proyecto" ] || [ -z "$campo" ] || [ -z "$opcion" ]; then
		echo "El tablero $owner/$numero no tiene el Status «$pedido»" >&2
		exit 1
	fi
	poner() {
		local error
		error=$(gh project item-edit --project-id "$proyecto" --id "$item" --field-id "$campo" --single-select-option-id "$opcion" 2>&1 >/dev/null) && return 0
		printf '%s\n' "$error" >&2
		aviso_limite "$error"
		return 1
	}
	# Status del item y estado del issue (OPEN o CLOSED), en s y e.
	leer() {
		local salida
		salida=$(gql -f id="$item" -f query='query($id: ID!) { node(id: $id) { ... on ProjectV2Item {
			fieldValueByName(name: "Status") { ... on ProjectV2ItemFieldSingleSelectValue { name } }
			content { ... on Issue { state } ... on PullRequest { state } } } } }' \
			--jq '[.data.node.fieldValueByName.name // "-", .data.node.content.state // "-"] | @tsv') || {
			echo "No se pudo leer el item de $repo#$n" >&2
			return 1
		}
		IFS=$'\t' read -r s e <<<"$salida"
	}

	if [ "$status" != "In review" ]; then
		poner || exit 1
		echo "$repo#$n: $status"
		return 0
	fi

	leer || exit 1
	inicial=$e
	poner || exit 1
	puestos=1 cerrado=0
	while :; do
		sleep "${TABLERO_ESPERA:-5}"
		leer || exit 1
		# Done de la automatización «item closed → Done»: se deshace una vez, y otra más si volver
		# a cerrar el issue lo devuelve a Done.
		if [ "$s" != "In review" ] && [ "$puestos" -lt $((2 + cerrado)) ]; then
			poner || exit 1
			puestos=$((puestos + 1))
			continue
		fi
		# Sacarlo de Done puede reabrir el issue en GitHub.
		if [ "$e" = OPEN ] && [ "$inicial" = CLOSED ] && [ "$cerrado" = 0 ]; then
			gh issue close "$n" -R "$repo" >/dev/null || exit 1
			cerrado=1
			continue
		fi
		break
	done
	if [ "$e" = OPEN ]; then
		echo "$repo#$n queda abierto (Status: $s)" >&2
		exit 1
	fi
	if [ "$s" != "In review" ]; then
		echo "$repo#$n queda en $s" >&2
		exit 1
	fi
	echo "$repo#$n: In review"
}

# Referencia y título de un item, para jq.
ref_jq='def ref: if .content.number then "\(.content.repository)#\(.content.number)" else "borrador" end;'

lista() {
	local status=$1 carpeta=$2 t owner numero items
	t=$("$aqui/metodo.sh" tablero "$carpeta") || exit 1
	read -r owner numero _ <<<"$t"
	items=$(items_tablero "$owner" "$numero") || {
		echo "No se pudo leer el tablero $owner/$numero" >&2
		exit 1
	}
	printf '%s' "$items" | jq -r --arg s "$status" "$ref_jq"'
		.items[] | select((.status // "" | ascii_downcase) == ($s | ascii_downcase))
		| [.id, ref, .title // ""] | @tsv'
}

cola() {
	local carpeta=$1 t owner numero limite codigo rama principal items
	t=$("$aqui/metodo.sh" tablero "$carpeta") || exit 1
	read -r owner numero limite <<<"$t"
	codigo=$("$aqui/metodo.sh" repos "$carpeta" | head -1 | cut -f3)
	rama=$(git -C "$codigo" branch --show-current 2>/dev/null)
	principal=$(git -C "$codigo" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null)
	principal=${principal#origin/}
	if [ -z "$principal" ]; then
		if git -C "$codigo" rev-parse --verify -q main >/dev/null; then principal=main; else principal=master; fi
	fi
	items=$(items_tablero "$owner" "$numero") || {
		echo "No se pudo leer el tablero $owner/$numero" >&2
		exit 1
	}
	printf '%s' "$items" | jq -r --arg rama "$rama" --arg principal "$principal" --argjson limite "$limite" "$ref_jq"'
		def linea: "\(ref) \(.title // "")";
		[.items[] | select(.status == "Ready")
			| ((.labels // []) | map(select(startswith("rama:")))) as $r
			| . + {mia: (if $rama == $principal then $r == [] else ($r | index("rama:" + $rama)) != null end)}] as $ready
		| "in_review=\([.items[] | select(.status == "In review")] | length)",
		  "limite=\($limite)",
		  "rama=\($rama)",
		  "ready=\([$ready[] | select(.mia)] | length)",
		  "otras_ramas=\([$ready[] | select(.mia | not)] | length)",
		  ($ready[] | select(.mia) | "issue=\(linea)"),
		  ($ready[] | select(.mia | not) | "otra_rama=\(linea)")'
}

case "${1:-}" in
estado) [ $# -ge 3 ] && [ $# -le 4 ] || uso; estado "$2" "$3" "${4:-.}" ;;
cola) [ $# -le 2 ] || uso; cola "${2:-.}" ;;
lista) [ $# -ge 2 ] && [ $# -le 3 ] || uso; lista "$2" "${3:-.}" ;;
*) uso ;;
esac
