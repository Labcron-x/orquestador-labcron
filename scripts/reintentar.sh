#!/usr/bin/env bash
# Uso: reintentar.sh <ID> "<qué falló y qué corregir>" [modelo|+|-] [agente]
#   modelo "+": sube al siguiente de la escala del agente · "-" o vacío: el mismo modelo
#   agente distinto: otro agente retoma la tarea en el mismo worktree (sesión nueva)
# Para no bloquear, usa fondo.sh.
set -u
source "$(dirname "$0")/comun.sh" "${1:?Uso: reintentar.sh <ID> \"<error>\" [modelo|+|-] [agente]}"
MENSAJE=${2:?Falta el mensaje con el error}
[ -f "$LOG.meta" ] || { echo "No hay $LOG.meta: lanza primero con lanzar.sh"; exit 2; }
determinar_modo || exit $?
AGENTE_ANTERIOR=$AGENTE
cargar_agente "${4:-$AGENTE}" || exit $?

PEDIDO=${3:--}
if [ "$AGENTE" != "$AGENTE_ANTERIOR" ]; then
  [ "$PEDIDO" = - ] || [ "$PEDIDO" = + ] && MODELO=$MODELO_DEF || MODELO=$PEDIDO
  SESION=""
  PROMPT="$MARCA Otro agente empezó esta tarea y no la terminó bien. Lee AGENTS.md, la tarea $ID (archivo $ID.md en docs/agentes/tareas), el reporte $REPORTE si existe y el historial de esta rama. Problema: $MENSAJE
Corrige dentro de este directorio, corre la verificación de la tarea y actualiza $REPORTE. No corras git."
else
  case $PEDIDO in
    +) MODELO=$(siguiente_modelo "$MODELO")
       [ "$MODELO" = TOPE ] && { echo "$AGENTE ya está en el modelo más alto de su escala: cambia de agente o resuélvelo Claude."; exit 4; }
       [ -n "$MODELO" ] || { echo "$AGENTE no tiene escala de modelos: pasa el modelo a mano (agentes.sh $AGENTE)."; exit 4; } ;;
    -) ;;
    *) MODELO=$PEDIDO ;;
  esac
  SESION=$(node "$DIR_SCRIPTS/extraer.js" "$LOG.jsonl" --sesion)
  PROMPT="$MARCA La validación de la tarea $ID (archivo $ID.md en docs/agentes/tareas) falló: $MENSAJE
Corrige dentro de este directorio, vuelve a correr la verificación de la tarea y actualiza $REPORTE. No corras git."
fi
# Pistas del intento anterior (ORQ_PISTAS=0 las apaga): el agente no repite a ciegas lo que ya falló.
if [ "${ORQ_PISTAS:-1}" != 0 ] && [ "$MODO" != lectura ]; then
  PASOS=$(node "$DIR_SCRIPTS/extraer.js" "$LOG.jsonl" --pasos 8 2>/dev/null)
  CAMBIOS=$(git -C "$WT" status --short 2>/dev/null | head -15)
  COMMITS=$(git -C "$WT" log --oneline "$BASE..HEAD" 2>/dev/null | head -5)
  PISTAS=""
  [ -n "$PASOS" ] && PISTAS+=$'\nÚltimos pasos del intento anterior:\n'"$PASOS"
  [ -n "$CAMBIOS" ] && PISTAS+=$'\nArchivos cambiados sin commit:\n'"$CAMBIOS"
  [ -n "$COMMITS" ] && PISTAS+=$'\nCommits ya hechos en esta rama:\n'"$COMMITS"
  [ -n "$PISTAS" ] && PROMPT+=$'\n\nPistas (no repitas lo que ya falló):'"${PISTAS:0:2500}"
fi
if [ "$MODO" = lectura ]; then
  PROMPT="$MARCA Revisa AGENTS.md, la tarea $ID (archivo $ID.md en docs/agentes/tareas) y el reporte $REPORTE si existe. Problema: $MENSAJE
MODO SOLO LECTURA: no modifiques, crees ni borres archivos. Solo lee e investiga dentro de este directorio, sin comandos que cambien algo. No corras git. No escribas el reporte en un archivo: tu respuesta final es el reporte completo."
fi
printf 'AGENTE=%q\nMODELO=%q\nBASE=%q\nMODO=%q\n' "$AGENTE" "$MODELO" "$BASE" "$MODO" > "$LOG.meta"

cd "$WT" || exit 2
bloquear_push
echo "Reintentando $ID con $AGENTE (${MODELO:-modelo por defecto}), sesión ${SESION:-nueva}..."
if [ -z "$SESION" ] && [ "$AGENTE" != "$AGENTE_ANTERIOR" ]; then
  echo "----- cambio de agente: $AGENTE_ANTERIOR → $AGENTE -----" >> "$LOG.jsonl"
  ejecutar_agente nuevo "$PROMPT" "$MODELO" || exit $?
else
  ejecutar_agente reintentar "$PROMPT" "$MODELO" "$SESION" || exit $?
fi
commit_pendiente || exit $?
cd "$RAIZ" && bash "$DIR_SCRIPTS/resumen.sh" "$ID"
