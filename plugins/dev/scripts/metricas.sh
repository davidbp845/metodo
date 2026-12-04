#!/usr/bin/env bash
# Métricas de proceso de un proyecto con `## Método` en una ventana, como un objeto JSON en una
# línea. Las usa /dev:retro-metodo para juntar todos los proyectos en una tabla; son las mismas
# que mira /dev:retro en uno solo, en la forma que se puede sumar y comparar entre retros.
#
#   metricas.sh <carpeta del proyecto> <inicio AAAA-MM-DD> [--detalle]
#
# Lee del `## Método` el tablero y, si lo hay, el campo Repo (repo de GitHub y carpeta del
# código). Con Repos por área, mide además cada repo de ese campo y suma (`repos_area` los nombra).
# Un dato que no se puede obtener sale como null, nunca como 0. `fix_max` es el issue con
# más commits `fix` en la ventana y cuántos lleva (`{issue, fix}`), null si ningún `fix` tiene pie.
#
# Repo compartido (`compartido`): alguno de los 100 últimos issues actualizados del repo está en
# un tablero que no es el del proyecto. Se mira fuera de la ventana para que los proyectos del
# mismo repo lo vean igual aunque uno no haya tenido actividad. Si lo es, los issues (cerrados,
# wontfix, abiertos, reaperturas) son solo los del tablero propio, archivados incluidos, y los
# commits son los que citan en el pie `Issue:` un issue del tablero; los que no citan ninguno de
# un tablero van en `repo_sin_tablero`, que es el mismo en todos los proyectos del repo y la retro
# cuenta una vez. Un repo no compartido da `repo_sin_tablero: null` y sus commits son todos.
#
# Con `--detalle` (lo usa /dev:retro; /dev:retro-metodo no lo pide) el objeto lleva además
# `cerrados_detalle` (los issues cerrados completados: `{n, repo, titulo, areas}`, con las
# etiquetas de Etiquetas de área que tengan), y `detalle`: `calientes` (ficheros tocados 5 veces o
# más en los repos del proyecto y los de Repos relacionados: `{repo, fichero, veces}`),
# `commits_repos` (commits de cada una de esas carpetas, por nombre de carpeta) y `retoques`
# (comentarios `**Retoque:**` de la ventana en el issue paraguas de cada zona de la tabla de
# Retoques: `{zona, nuevos}`; null sin tabla o sin poder leer el paraguas).
#
# `coste`: tokens y minutos de las sesiones de Claude Code abiertas en la carpeta del proyecto, en
# total y por issue (cómo se atribuyen, en coste.sh); null si la máquina no tiene esos registros.
set -u
. "$(dirname "$0")/gh-tablero.sh"

# Si coste.sh falla o no da JSON, `coste` sale null y el resto de métricas sigue.
coste() {
	local c
	c=$(bash "$(dirname "$0")/coste.sh" "$carpeta" "$inicio") && printf '%s' "$c" | jq -e . >/dev/null 2>&1 || c=null
	printf '%s' "$c"
}

carpeta=${1:?uso: metricas.sh <carpeta> <inicio AAAA-MM-DD> [--detalle]}
inicio=${2:?uso: metricas.sh <carpeta> <inicio AAAA-MM-DD> [--detalle]}
detalle_pedido=false
[ "${3:-}" = --detalle ] && detalle_pedido=true
claude_md="$carpeta/CLAUDE.md"
[ -f "$claude_md" ] || { echo "No existe $claude_md" >&2; exit 1; }

scripts=$(dirname "$0")
read -r owner numero _ <<<"$("$scripts/metodo.sh" tablero "$carpeta" 2>/dev/null)"
# Repos del proyecto (metodo.sh repos): `área  owner/repo  carpeta  Verificación`; el primero es
# el de Repo o la raíz, y los demás los de Repos por área.
repos=$("$scripts/metodo.sh" repos "$carpeta")
areas=$(printf '%s\n' "$repos" | tail -n +2)

if [ -n "${METRICAS_PAR+x}" ]; then
	repo=${METRICAS_PAR%%$'\t'*}
	codigo=${METRICAS_PAR#*$'\t'}
else
	repo=$(printf '%s\n' "$repos" | head -1 | cut -f2)
	codigo=$(printf '%s\n' "$repos" | head -1 | cut -f3)
	[ "$repo" = - ] && repo=$(cd "$carpeta" && gh repo view --json nameWithOwner -q .nameWithOwner 2>/dev/null)
fi

# Detalle de la retro de un proyecto (`--detalle`): ficheros calientes, commits por carpeta y
# retoques nuevos por zona, como objeto JSON. Los issues cerrados con su área van en cada pasada.
detalle() {
	local sec carpetas c n calientes='[]' commits_repos='{}' rel
	sec=$("$scripts/metodo.sh" campo "Repos relacionados" "$carpeta" 2>/dev/null | grep -o '`[^`]*`' | tr -d '`')
	carpetas=$(
		printf '%s\n' "$repos" | cut -f3
		for rel in $sec; do (cd "$carpeta" && cd "$rel" 2>/dev/null && pwd); done
	)
	while IFS= read -r c; do
		[ -n "$c" ] && git -C "$c" rev-parse --git-dir >/dev/null 2>&1 || continue
		n=$(git -C "$c" log --no-merges --since "${inicio}T00:00:00" --format=%h | grep -c .)
		commits_repos=$(jq -c --arg k "$(basename "$c")" --argjson n "$n" '. + {($k): $n}' <<<"$commits_repos")
		calientes=$(git -C "$c" log --no-merges --since "${inicio}T00:00:00" --name-only --format= | grep . | sort | uniq -c |
			jq -R -s -c --arg r "$(basename "$c")" --argjson ya "$calientes" '$ya + [split("\n")[] | select(length > 0)
				| capture("^ *(?<veces>[0-9]+) (?<fichero>.*)$") | select(.veces | tonumber >= 5)
				| {repo: $r, fichero, veces: (.veces | tonumber)}]')
	done < <(printf '%s\n' "$carpetas" | awk '!v[$0]++')
	calientes=$(jq -c 'sort_by(-.veces, .fichero)' <<<"$calientes")
	jq -n -c --argjson calientes "$calientes" --argjson commits_repos "$commits_repos" --argjson retoques "$(retoques)" \
		'{calientes: $calientes, commits_repos: $commits_repos, retoques: $retoques}'
}

# Retoques nuevos por zona: filas de la tabla de Retoques de `## Método` (`| Zona | "Paraguas" | ...`).
retoques() {
	local filas zona titulo n com total='[]' repo_r
	filas=$(tr -d '\r' <"$claude_md" | awk '/^## Método/ { p = 1; next } /^## / { p = 0 } p && /^\| *Zona *\|/ { t = 1; next } t && /^\|[ -|]*$/ { next } t && /^\|/ { print; next } { t = 0 }' |
		awk -F'|' '{ gsub(/^ +| +$/, "", $2); gsub(/^ +| +$/, "", $3); gsub(/"/, "", $3); print $2 "\t" $3 }')
	[ -n "$filas" ] || { printf null; return; }
	repo_r=$(printf '%s\n' "$repos" | head -1 | cut -f2)
	[ "$repo_r" = - ] && repo_r=$repo
	while IFS=$'\t' read -r zona titulo; do
		n=$(gh issue list -R "$repo_r" --state all --search "\"$titulo\" in:title" --json number,title -q "[.[] | select(.title == \"$titulo\")][0].number // empty" 2>/dev/null)
		[ -n "$n" ] || { printf null; return; }
		com=$(gh api --paginate "repos/$repo_r/issues/$n/comments?since=${inicio}T00:00:00Z&per_page=100" \
			--jq '.[] | select(.body | startswith("**Retoque:**")) | select(.created_at >= "'"${inicio}"'T00:00:00Z") | 1' 2>/dev/null) || { printf null; return; }
		total=$(printf '%s' "$com" | jq -s -c --arg z "$zona" --argjson ya "$total" '$ya + [{zona: $z, nuevos: length}]')
	done <<<"$filas"
	printf '%s' "$total"
}

# Con Repos por área, cada repo se mide en una pasada propia (METRICAS_PAR = `repo<TAB>carpeta`) y
# se suman: los issues y commits de cada repo son distintos, el tablero es el mismo.
if [ -n "$areas" ] && [ -z "${METRICAS_PAR+x}" ]; then
	{ printf '%s\t%s\n' "$repo" "$codigo"; printf '%s\n' "$areas" | cut -f2,3; } |
		awk -F'\t' 'NF == 2 && $1 != "" && !visto[$1]++' | while IFS= read -r par; do
		METRICAS_PAR=$par bash "$0" "$carpeta" "$inicio" ${3:-}
	done | jq -s -c '
		def suma(f): if any(.[]; f == null) then null else (map(f) | add) end;
		.[0] + {
			repo: .[0].repo, repos_area: [.[1:][].repo],
			cerrados: suma(.cerrados), wontfix: suma(.wontfix), abiertos: suma(.abiertos), reaperturas: suma(.reaperturas),
			compartido: any(.[]; .compartido),
			commits: suma(.commits), fix: suma(.fix), codigo: suma(.codigo), sin_issue: suma(.sin_issue), fix_tardio: suma(.fix_tardio),
			por_tipo: (if any(.[]; .por_tipo == null) then null else (map(.por_tipo | to_entries) | add | group_by(.key) | map({(.[0].key): (map(.value) | add)}) | add // {}) end),
			fix_max: ([.[].fix_max | select(. != null)] | sort_by(-.fix, .issue) | .[0]),
			repo_sin_tablero: .[0].repo_sin_tablero
		} + (if .[0].cerrados_detalle then {cerrados_detalle: (map(.cerrados_detalle) | add)} else {} end)' |
		jq -c --argjson coste "$(coste)" --argjson detalle "$(if $detalle_pedido; then detalle; else echo null; fi)" \
			'. + {coste: $coste} + (if $detalle == null then {} else {detalle: $detalle} end)'
	exit
fi

nulo() { [ -n "$1" ] && printf '%s' "$1" || printf null; }

# Tableros (`owner/número`) de los issues, como objeto JSON {"12": ["owner/4"], ...}. Se usa
# `projectItems` y no la lectura del tablero porque incluye los items archivados.
# Sin argumentos, los 100 últimos actualizados; con `--desde`, todos los actualizados desde el
# inicio; con números, esos (uno que no existe sale sin tablero).
items_tableros='projectItems(first: 20) { nodes { project { number owner { ... on User { login } ... on Organization { login } } } } }'
tableros_de() {
	local consulta
	case "${1:-}" in
	'') consulta="issues(first: 100, orderBy: {field: UPDATED_AT, direction: DESC}) { nodes { number $items_tableros } }" ;;
	--desde) consulta="issues(first: 100, after: \$endCursor, filterBy: {since: \"${inicio}T00:00:00Z\"}) { pageInfo { hasNextPage endCursor } nodes { number $items_tableros } }" ;;
	*) consulta=$(for n in "$@"; do printf 'i%s: issueOrPullRequest(number: %s) { ... on Issue { number %s } ... on PullRequest { number %s } } ' "$n" "$n" "$items_tableros" "$items_tableros"; done) ;;
	esac
	local variables=''
	[ "${1:-}" = --desde ] && variables='($endCursor: String)'
	local args=(-f "query=query$variables { repository(owner: \"${repo%%/*}\", name: \"${repo#*/}\") { $consulta } }")
	[ "${1:-}" = --desde ] && args=(--paginate "${args[@]}")
	# Con un número inexistente gh sale con error pero da el resto de la respuesta.
	gh api graphql "${args[@]}" 2>/dev/null | jq -s -c '[.[].data.repository // {} | (.issues.nodes // [.[]]) | .[]
		| select(. != null) | {(.number | tostring): [.projectItems.nodes[].project | "\(.owner.login)/\(.number)"]}] | add // {}'
}

# --- Issues: una sola llamada con todo lo actualizado desde el inicio (sin PRs) ---
issues=null
if [ -n "$repo" ]; then
	issues=$(gh api --paginate "repos/$repo/issues?state=all&since=${inicio}T00:00:00Z&per_page=100" \
		--jq '.[] | select(.pull_request | not) | {n: .number, titulo: .title, etiquetas: [.labels[].name], creado: .created_at, cerrado: .closed_at, motivo: .state_reason}' \
		2>/dev/null | jq -s . 2>/dev/null) || issues=null
	[ -n "$issues" ] || issues=null
fi

# Una reapertura a menos de 2 minutos del cierre anterior del mismo issue no cuenta: es GitHub,
# que reabre el issue cuando cerrar-issue saca de Done el item que su automatización acaba de
# mover ahí, no un fallo de verificación.
reabiertos=""
reaperturas=null
if [ -n "$repo" ]; then
	eventos=$(gh api --paginate "repos/$repo/issues/events?per_page=100" \
		--jq '.[] | select(.event == "closed" or .event == "reopened") | {n: .issue.number, e: .event, t: .created_at}' \
		2>/dev/null) && reabiertos=$(printf '%s' "$eventos" | jq -s -r --arg inicio "${inicio}T00:00:00Z" 'group_by(.n)[] | sort_by(.t) | . as $ev
			| range(length) as $i | $ev[$i] | select(.e == "reopened" and .t >= $inicio)
			| select($i == 0 or $ev[$i - 1].e != "closed" or ((.t | fromdate) - ($ev[$i - 1].t | fromdate)) >= 120)
			| .n') && reaperturas=$(printf '%s' "$reabiertos" | grep -c .)
fi

# --- Repo compartido: tableros de los issues, para quedarse con los del propio ---
propio="$owner/$numero"
compartido=false
tableros='{}'
if [ -n "$repo" ] && [ -n "$owner" ] && [ -n "$numero" ]; then
	if [ "$(tableros_de | jq --arg p "$propio" '[.[][] | select(. != $p)] | length > 0')" = true ]; then
		compartido=true
		tableros=$(tableros_de --desde)
	fi
fi
# Completa `tableros` con los issues citados que no se actualizaron en la ventana.
completar_tableros() {
	local faltan
	faltan=$(printf '%s\n' "$@" | sort -un | jq -R -r --argjson t "$tableros" 'select(length > 0 and ($t[.] == null))')
	[ -n "$faltan" ] || return 0
	tableros=$(jq -c -n --argjson a "$tableros" --argjson b "$(tableros_de $faltan)" '$a + $b')
}
if [ "$compartido" = true ]; then
	completar_tableros $reabiertos
	reaperturas=$(printf '%s\n' $reabiertos | jq -R --argjson t "$tableros" --arg p "$propio" \
		'select(length > 0) | select(($t[.] // []) | index($p))' | grep -c .)
	[ "$issues" = null ] || issues=$(printf '%s' "$issues" | jq -c --argjson t "$tableros" --arg p "$propio" \
		'map(select(($t[.n | tostring] // []) | index($p)))')
fi

# --- Tablero: cuántos por Status y antigüedad del In review más viejo ---
tablero_json=null
in_review_dias=null
if [ -n "$owner" ] && [ -n "$numero" ]; then
	# El aviso del límite de uso sale por stderr y el dato queda null.
	items=$(items_tablero "$owner" "$numero") || items=""
	if [ -n "$items" ]; then
		tablero_json=$(printf '%s' "$items" | jq -c '[.items[] | .status // "Sin Status"] | group_by(.) | map({(.[0]): length}) | add // {}')
		hoy=$(date -u +%s)
		mas_viejo=""
		for ref in $(printf '%s' "$items" | jq -r '.items[] | select(.status == "In review" and .content.number != null) | "\(.content.repository)/issues/\(.content.number)"'); do
			c=$(gh api "repos/$ref" --jq '.closed_at // empty' 2>/dev/null)
			[ -n "$c" ] || continue
			if [ -z "$mas_viejo" ] || [[ "$c" < "$mas_viejo" ]]; then mas_viejo=$c; fi
		done
		if [ -n "$mas_viejo" ]; then
			in_review_dias=$(( (hoy - $(jq -n --arg d "$mas_viejo" '$d | fromdateiso8601')) / 86400 ))
		fi
	fi
fi

# --- Commits del repo del código (sin merges) ---
commits=null
if git -C "$codigo" rev-parse --git-dir >/dev/null 2>&1; then
	commits=$(git -C "$codigo" log --no-merges --since "${inicio}T00:00:00" \
		--format='%h%x1f%s%x1f%b%x1e' |
		jq -R -s 'split("\u001e") | map(ltrimstr("\n")) | map(select(length > 0) | split("\u001f")
			| {h: .[0], tipo: (.[1] | capture("^(?<t>[a-z]+)[(!:]").t // "otro"),
			   issues: (.[2] // "" | [scan("(?m)^Issues?:[^\n]*")] | join(" ") | [scan("#([0-9]+)")[0] | tonumber])})')
fi

# fix que citan un issue cerrado antes de la ventana: señal de verificación insuficiente.
tardios=null
if [ "$commits" != null ] && [ -n "$repo" ]; then
	tardios=
	# Issues ya consultados, como « n=0 n=1 »: el bash 3.2 de macOS no tiene arrays asociativos.
	cerrado_antes=' '
	while read -r h citados; do
		tardio=0
		for n in $citados; do
			case "$cerrado_antes" in
			*" $n="[01]" "*) ;;
			*)
				c=$(gh api "repos/$repo/issues/$n" --jq '.closed_at // empty' 2>/dev/null)
				v=0
				[ -n "$c" ] && [[ "$c" < "${inicio}T00:00:00Z" ]] && v=1
				cerrado_antes="$cerrado_antes$n=$v "
				;;
			esac
			case "$cerrado_antes" in *" $n=1 "*) tardio=1 ;; esac
		done
		[ "$tardio" = 1 ] && tardios="$tardios$h"$'\n'
	done < <(printf '%s' "$commits" | jq -r '.[] | select(.tipo == "fix" and (.issues | length) > 0) | "\(.h) \(.issues | map(tostring) | join(" "))"')
	tardios=$(printf '%s' "$tardios" | jq -R -s -c 'split("\n") | map(select(length > 0))')
fi

# En un repo compartido, cada commit va al tablero de los issues que cita; el que no cita
# ninguno de un tablero, a `repo_sin_tablero`.
if [ "$commits" != null ] && [ "$compartido" = true ]; then
	completar_tableros $(printf '%s' "$commits" | jq -r '.[].issues[]')
	commits=$(printf '%s' "$commits" | jq -c --argjson t "$tableros" --arg p "$propio" \
		'map(.tableros = ([.issues[] | $t[tostring] // [] | .[]] | unique)
			| .de = (if .tableros == [] then "repo" elif (.tableros | index($p)) then "propio" else "otro" end))')
fi

etiquetas_area=$("$scripts/metodo.sh" campo "Etiquetas de área" "$carpeta" 2>/dev/null | grep -o '`[^`]*`' | tr -d '`' | jq -R -s -c 'split("\n") | map(select(length > 0))')
[ -n "$etiquetas_area" ] || etiquetas_area='[]'

jq -n -c \
	--arg proyecto "$(basename "$carpeta")" --arg repo "$repo" --arg inicio "${inicio}T00:00:00Z" \
	--argjson issues "$issues" --argjson todos "$commits" --argjson tablero "$tablero_json" --argjson compartido "$compartido" \
	--argjson detalle_pedido "$detalle_pedido" --argjson areas "$etiquetas_area" \
	--argjson reaperturas "$(nulo "$reaperturas")" --argjson tardios "$tardios" --argjson in_review_dias "$(nulo "$in_review_dias")" '
	def cerrados_en_ventana: [$issues[] | select(.cerrado != null and .cerrado >= $inicio)];
	# Métricas de un conjunto de commits: las del proyecto y, si el repo es compartido, las del repo sin tablero.
	def de_commits:
		. as $commits
		| def de_codigo: [$commits[] | select(.tipo != "docs" and .tipo != "chore")];
		{
			commits: (if $commits == null then null else ($commits | length) end),
			por_tipo: (if $commits == null then null else ($commits | group_by(.tipo) | map({(.[0].tipo): length}) | add // {}) end),
			fix: (if $commits == null then null else ($commits | map(select(.tipo == "fix")) | length) end),
			codigo: (if $commits == null then null else (de_codigo | length) end),
			sin_issue: (if $commits == null then null else (de_codigo | map(select(.issues == [])) | length) end),
			fix_tardio: (if $commits == null or $tardios == null then null else ([$commits[] | select(.h as $h | $tardios | index($h))] | length) end),
			# Issue con más commits fix: dice si la tasa de fix se reparte o es la cola de un solo issue.
			fix_max: (if $commits == null then null
				else [$commits[] | select(.tipo == "fix") | .issues | unique | .[]] | group_by(.)
					| map({issue: .[0], fix: length}) | sort_by(-.fix, .issue) | .[0] end)
		};
	def commits_de(de): if $todos == null then null else [$todos[] | select(.de == de)] end;
	{
		proyecto: $proyecto,
		repo: (if $repo == "" then null else $repo end),
		cerrados: (if $issues == null then null else (cerrados_en_ventana | map(select(.motivo != "not_planned")) | length) end),
		wontfix: (if $issues == null then null else (cerrados_en_ventana | map(select(.motivo == "not_planned")) | length) end),
		abiertos: (if $issues == null then null else ([$issues[] | select(.creado >= $inicio)] | length) end),
		tablero: $tablero,
		in_review: (if $tablero == null then null else ($tablero["In review"] // 0) end),
		in_review_dias: $in_review_dias,
		reaperturas: $reaperturas,
		compartido: $compartido
	}
	+ (if $compartido then (commits_de("propio") | de_commits) else ($todos | de_commits) end)
	+ {repo_sin_tablero: (if $compartido and $todos != null then (commits_de("repo") | de_commits) else null end)}
	+ (if $detalle_pedido then {cerrados_detalle: (if $issues == null then null else
		[cerrados_en_ventana[] | select(.motivo != "not_planned") | {n, repo: $repo, titulo, areas: (.etiquetas | map(select(. as $e | $areas | index($e))))}] end)} else {} end)' |
	if [ -n "${METRICAS_PAR+x}" ]; then cat
	else jq -c --argjson coste "$(coste)" --argjson detalle "$(if $detalle_pedido; then detalle; else echo null; fi)" \
		'. + {coste: $coste} + (if $detalle == null then {} else {detalle: $detalle} end)'; fi
