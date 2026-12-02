#!/usr/bin/env bash
# Lista los comandos disponibles: los de `.claude/commands/` y `.claude/skills/` del proyecto (el
# directorio actual) y los skills de cada plugin del repo del método activo (`dev` siempre, y cada
# `<plugin>@metodo` con valor `true` en `enabledPlugins` de `~/.claude/settings.json`,
# `.claude/settings.json` o `.claude/settings.local.json` del proyecto). Salida agrupada y ordenada:
#
#   - `/nombre [argumento]` — descripción.
set -u
raiz=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)   # carpeta plugins/ del repo del método
proyecto=${CLAUDE_PROJECT_DIR:-$PWD}

# Valor de un campo del frontmatter (entre comillas o sin ellas, en una línea).
campo() {
  awk -v c="$2" '
    NR == 1 && $0 != "---" { exit }
    NR > 1 && $0 == "---" { exit }
    index($0, c ": ") == 1 {
      v = substr($0, length(c) + 3)
      if (v ~ /^".*"$/) v = substr(v, 2, length(v) - 2)
      print v; exit
    }' "$1"
}

# linea <fichero> <nombre completo>
linea() {
  local f=$1 n=$2 d a
  d=$(campo "$f" description); a=$(campo "$f" argument-hint)
  printf -- '- `/%s%s` — %s\n' "$n" "${a:+ $a}" "$d"
}

bloque() {  # bloque <título> y, por stdin, líneas "nombre<TAB>fichero"
  local t=$1 n f salida=""
  while IFS=$'\t' read -r n f; do
    [ -n "$n" ] && salida+="$(linea "$f" "$n")"$'\n'
  done < <(sort -t$'\t' -k1,1)
  [ -n "$salida" ] && printf '%s\n%s\n' "$t" "$salida"
}

# Proyecto
{
  for f in "$proyecto"/.claude/commands/*.md; do
    [ -f "$f" ] && printf '%s\t%s\n' "$(basename "$f" .md)" "$f"
  done
  for f in "$proyecto"/.claude/skills/*/SKILL.md; do
    [ -f "$f" ] || continue
    n=$(campo "$f" name); [ -n "$n" ] || n=$(basename "$(dirname "$f")")
    printf '%s\t%s\n' "$n" "$f"
  done
} | bloque "Proyecto"

# Plugins activos del método
activos=" dev "
for s in "$HOME/.claude/settings.json" "$proyecto/.claude/settings.json" "$proyecto/.claude/settings.local.json"; do
  [ -f "$s" ] || continue
  activos+=$(jq -r '(.enabledPlugins // {}) | to_entries[] | select(.value == true and (.key | endswith("@metodo"))) | " " + (.key | sub("@metodo$"; "")) + " "' "$s" 2>/dev/null | tr -d '\n')
done
for p in dev $(ls "$raiz" | grep -vx dev); do
  case "$activos" in *" $p "*) ;; *) continue ;; esac
  for f in "$raiz/$p"/skills/*/SKILL.md; do
    [ -f "$f" ] && printf '%s\t%s\n' "$p:$(campo "$f" name)" "$f"
  done | bloque "Plugin $p"
done
