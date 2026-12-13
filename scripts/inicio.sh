#!/usr/bin/env bash
# Uso: inicio.sh   Arranque de sesión desde la carpeta de trabajo.
set -u
DIR=$(cd "$(dirname "$0")" && pwd) || exit 2

bash "$DIR/actualizar.sh" || :
bash "$DIR/agentes.sh" --corto

if ! raiz=$(git rev-parse --show-toplevel 2>/dev/null); then
  echo "Carpeta sin git: consulta suelta o elige un repo."
  exit 0
fi

nombre=$(basename "$raiz")
estado="$raiz/docs/agentes/ESTADO.md"
if [ -f "$estado" ]; then
  printf '── %s: Siguiente paso (docs/agentes/ESTADO.md)\n' "$nombre"
  awk -f "$DIR/estado.awk" "$estado"
else
  printf 'Repo %s: sin docs/agentes/ESTADO.md (prepararlo antes del primer reparto).\n' "$nombre"
fi

if cambios=$(git status --porcelain) && [ -n "$cambios" ]; then
  printf 'Cambios sin commit: %s archivo(s)\n' "$(awk 'END { print NR }' <<< "$cambios")"
fi

worktrees=""
padre=$(dirname "$raiz")
if [ -n "${ORQ_WT_PADRE:-}" ]; then padre=$ORQ_WT_PADRE
elif [ "$(basename "$padre")" = skills ]; then padre="$HOME/.local/share/orquestar-agentes/worktrees"; fi
for wt in "$padre/wt-$nombre-"*; do
  [ -d "$wt" ] && worktrees="${worktrees}${worktrees:+, }${wt##*/}"
done
if [ -n "$worktrees" ]; then
  printf 'Worktrees sin integrar: %s\n' "$worktrees"
fi
