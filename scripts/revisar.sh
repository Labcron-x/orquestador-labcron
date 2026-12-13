#!/usr/bin/env bash
# Uso: revisar.sh [--arreglar] [--tsv]   Tabla de comprobaciones de la skill y del router (✔ bien · ! aviso · ✘ falla).
#   --arreglar aplica solo los arreglos seguros: crea la configuración, quita un candado viejo, poda worktrees
#   borrados, limpia copias de trabajo ya integradas y enciende el router si está compilado. Lo demás lo indica.
#   --tsv: una fila por línea «marca<TAB>comprobación<TAB>detalle<TAB>arreglable(1|0)», sin encabezado (para el panel).
set -u
source "$(dirname "$0")/comun.sh" ""
ARREGLAR=""; TSV=""
for opcion in "$@"; do
  case $opcion in --arreglar) ARREGLAR=1 ;; --tsv) TSV=1 ;; esac
done
fallas=0
fila() {  # <✔|!|✘> <comprobación> <detalle> [arreglo seguro: comando]
  local marca=$1 nombre=$2 detalle=$3 arreglo=${4:-}
  if [ -n "$arreglo" ] && [ -n "$ARREGLAR" ] && [ "$marca" != ✔ ]; then
    if bash -c "$arreglo" >/dev/null 2>&1; then marca=✔; detalle="arreglado: $detalle"; else detalle="no se pudo arreglar: $detalle"; fi
  elif [ -n "$arreglo" ] && [ "$marca" != ✔ ]; then
    detalle="$detalle → orq revisar --arreglar"
  fi
  [ "$marca" = ✘ ] && fallas=$((fallas + 1))
  if [ -n "$TSV" ]; then
    printf '%s\t%s\t%s\t%s\n' "$marca" "$nombre" "${detalle% → orq revisar --arreglar}" "$([ -n "$arreglo" ] && [ "$marca" != ✔ ] && echo 1 || echo 0)"
  else
    printf '  %s  %-30s %s\n' "$marca" "$nombre" "$detalle"
  fi
}

[ -n "$TSV" ] || echo "Revisión de la skill y del router"
# 1. Configuración.
if [ -f "$CONFIG" ]; then fila ✔ "Configuración" "$CONFIG"
else fila ✘ "Configuración" "falta $CONFIG" "mkdir -p '$(dirname "$CONFIG")' && cp '$DIR_SKILL/config.ejemplo' '$CONFIG'"; fi

# 2. Agentes de ORQ_PRIORIDAD: instalados y con cuota.
for a in ${ORQ_PRIORIDAD:-}; do
  [[ " ${ORQ_DESACTIVADOS:-} " == *" $a "* ]] && continue
  if ! salida=$( (cargar_agente "$a") 2>&1 ); then fila ! "Agente $a" "${salida:-no está instalado}"
  elif hasta=$(agotado_hasta "$a"); then fila ! "Agente $a" "sin cuota por $(texto_espera "$hasta") (se salta solo)"
  else fila ✔ "Agente $a" "listo"; fi
done

# 3. Copias de trabajo del repo actual.
if RAIZ=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null | sed 's#/\.git$##') && [ -n "$RAIZ" ]; then
  REPO=$(basename "$RAIZ"); PADRE=$(padre_worktrees "$RAIZ")
  if git -C "$RAIZ" worktree list --porcelain | grep -q '^prunable'; then
    fila ! "Worktrees borrados" "git aún los registra" "git -C '$RAIZ' worktree prune"
  fi
  for wt in "$PADRE/wt-$REPO-"*; do
    [ -d "$wt" ] || continue
    id=${wt##*/wt-"$REPO"-}
    if ! git -C "$RAIZ" rev-parse -q --verify "agente/$id" >/dev/null; then
      fila ! "Copia $id" "carpeta suelta sin rama (ya limpiada)" "rm -rf '$wt'"
    elif git -C "$RAIZ" branch --merged HEAD --format='%(refname:short)' | grep -qx "agente/$id"; then
      fila ! "Copia $id" "ya integrada, sigue en disco" "cd '$RAIZ' && bash '$DIR_SCRIPTS/limpiar.sh' '$id'"
    else
      fila ! "Copia $id" "sin integrar: integra con orq integrar $id o descarta con FORZAR=1 orq limpiar $id (se archiva)"
    fi
  done
fi

# 4. Router Labcron LLM.
DIR_LLM=${LABCRON_LLM_DIR:-$HOME/labcron-llmapi}
URL=${LABCRON_URL:-${FREELLM_URL:-http://localhost:3001}}; URL=${URL%/}
if [ -d "$DIR_LLM/.git" ]; then
  candado="$DIR_LLM/.labcron-actualizando"
  if [ -f "$candado" ]; then
    edad=$(( $(date +%s) - $(cat "$candado" 2>/dev/null || echo 0) ))
    if [ "$edad" -gt 1800 ]; then fila ✘ "Candado de actualización" "de una actualización cortada hace $((edad / 60)) min" "rm -f '$candado'"
    else fila ! "Candado de actualización" "actualizando ahora (hace $((edad / 60)) min)"; fi
  fi
  marca="$DIR_LLM/node_modules/.labcron-compilado"
  head=$(git -C "$DIR_LLM" rev-parse HEAD 2>/dev/null)
  if [ ! -f "$marca" ]; then fila ✘ "Router compilado" "sin compilar → orq labcron-llm actualizar"
  elif [ "$(cat "$marca")" != "$head" ]; then
    fila ✘ "Router compilado" "compilado ${head:+$(cut -c1-7 "$marca")} ≠ código ${head:0:7} → orq labcron-llm actualizar"
  else fila ✔ "Router compilado" "al día (${head:0:7})"; fi
  if [ "$(curl -s -m 3 -o /dev/null -w '%{http_code}' "$URL/v1/openapi.json" 2>/dev/null)" = 200 ]; then fila ✔ "Router encendido" "$URL"
  elif [ -f "$DIR_LLM/server/dist/index.js" ]; then fila ! "Router encendido" "apagado ($URL)" "bash '$DIR_SCRIPTS/labcron-llm.sh' iniciar"
  else fila ! "Router encendido" "apagado y sin compilar ($URL)"; fi
fi

[ -n "$TSV" ] || echo
if [ "$fallas" -gt 0 ]; then [ -n "$TSV" ] || echo "Fallas: $fallas"; exit 1; fi
[ -n "$TSV" ] || echo "Sin fallas."
