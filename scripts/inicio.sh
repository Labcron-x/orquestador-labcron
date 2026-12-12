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
  awk '
    { sub(/\r$/, "") }
    /^## / {
      seccion = substr($0, 4)
      sub(/[[:blank:]]+$/, "", seccion)
      tabla = 0
      next
    }
    seccion == "Siguiente paso" {
      if (++lineas <= 25) print
    }
    seccion == "Tablero" && $0 !~ /\|/ { tabla = 0; next }
    seccion == "Tablero" {
      fila = $0
      gsub(/\\\|/, "_", fila)
      sub(/^[[:blank:]]*\|?[[:blank:]]*/, "", fila)
      sub(/\|[[:blank:]]*$/, "", fila)
      if (fila ~ /^:?-+:?[[:blank:]]*(\|[[:blank:]]*:?-+:?[[:blank:]]*)*$/) {
        tabla = 1
      } else if (tabla) {
        sub(/^.*\|[[:blank:]]*/, "", fila)
        if (fila !~ /^Hecha/ && abiertas < 15) tablero[++abiertas] = $0
      }
    }
    END {
      if (lineas > 25) printf "… (%d líneas más en docs/agentes/ESTADO.md)\n", lineas - 25
      if (abiertas) {
        print "Tablero abierto:"
        for (i = 1; i <= abiertas; i++) print tablero[i]
      } else {
        print "Tablero: nada abierto."
      }
    }
  ' "$estado"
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
