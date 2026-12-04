# Llamadas GraphQL a GitHub que comparten los scripts del plugin. Se carga con `.`, no se ejecuta.
# `gh project item-list` pide todos los campos de cada item y en un tablero grande cuesta cientos
# de puntos del cupo por hora de la cuenta; estas consultas piden solo lo que se usa.
# Vale para el bash 3.2 de macOS.

# Si el fallo con el texto $1 es por el límite de uso, lo dice por stderr con la hora a la que se
# renueva. `gh project` lo disfraza de `unknown owner type`, así que se mira también el cupo:
# la consulta REST de `rate_limit` no gasta.
aviso_limite() {
	local cupo quedan renueva
	cupo=$(gh api rate_limit --jq '.resources.graphql | "\(.remaining) \(.reset)"' 2>/dev/null) || cupo=''
	read -r quedan renueva <<EOF
$cupo
EOF
	if [ "$quedan" = 0 ]; then
		renueva=$(jq -n -r --argjson t "$renueva" '$t | strflocaltime("%H:%M")')
		echo "Límite de uso de la API GraphQL de GitHub agotado: se renueva a las $renueva" >&2
	elif printf '%s' "$1" | grep -qiE 'rate.?limit'; then
		echo "Límite de uso de GitHub alcanzado (secundario, por demasiadas peticiones seguidas): reintenta en unos minutos" >&2
	fi
}

# `gh api graphql` con los argumentos dados: la respuesta, por stdout. Si falla, da el error de gh
# (y el aviso del límite, si es eso) por stderr y sale con 1, con la respuesta parcial en stdout.
# Con GQL_PARCIAL=1, un fallo que solo es NOT_FOUND junto a datos no se anuncia: lo decide quien llama.
gql() {
	local errores salida rc=0
	errores=$(mktemp "${TMPDIR:-/tmp}/dev-gql.XXXXXX") || return 1
	salida=$(gh api graphql "$@" 2>"$errores") || rc=1
	printf '%s' "$salida"
	if [ "$rc" = 1 ]; then
		if [ "${GQL_PARCIAL:-}" != 1 ] || ! printf '%s' "$salida" | jq -e '.data != null and ((.errors // []) | length > 0 and all(.type == "NOT_FOUND"))' >/dev/null 2>&1; then
			cat "$errores" >&2
			aviso_limite "$salida $(cat "$errores")"
		fi
	fi
	rm -f "$errores"
	return "$rc"
}

# Items sin archivar del tablero $2 del owner $1, en el orden del tablero y con la forma de
# `gh project item-list --format json`, limitada a lo que leen los scripts:
# {"items": [{id, status, title, labels, content: {number, repository}}]}.
items_tablero() {
	local salida
	salida=$(gql --paginate -f owner="$1" -F numero="$2" -f query='
		query($owner: String!, $numero: Int!, $endCursor: String) { repositoryOwner(login: $owner) { ... on ProjectV2Owner {
		  projectV2(number: $numero) { items(first: 100, after: $endCursor) { pageInfo { hasNextPage endCursor } nodes {
		    id fieldValueByName(name: "Status") { ... on ProjectV2ItemFieldSingleSelectValue { name } }
		    content {
		      ... on Issue { number title repository { nameWithOwner } labels(first: 20) { nodes { name } } }
		      ... on PullRequest { number title repository { nameWithOwner } labels(first: 20) { nodes { name } } }
		      ... on DraftIssue { title }
		    } } } } } } }') || return 1
	printf '%s' "$salida" | jq -s -c -e '
		if any(.[]; .data.repositoryOwner.projectV2 == null) or length == 0 then empty else
		{items: [.[].data.repositoryOwner.projectV2.items.nodes[]
			| {id, status: .fieldValueByName.name, title: .content.title,
			   labels: [.content.labels.nodes[]?.name],
			   content: {number: .content.number, repository: .content.repository.nameWithOwner}}]} end'
}
