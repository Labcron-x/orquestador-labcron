#!/usr/bin/env bash
# Uso: lanzar.sh <agente> <ID> [modelo] [rama-base]
#   agente: agy | opencode | gemini-cli | codex | labcron   (ver agentes.sh)
#   modelo: vacío o "-" = el de por defecto del agente
# Desde el repo. Para no bloquear, usa fondo.sh. Termina con el resumen del agente.
# SETUP="cmd" reemplaza la instalación de dependencias; SETUP=: la salta.
set -u
SIN_META=1 source "$(dirname "$0")/comun.sh" "${2:?Uso: lanzar.sh <agente> <ID> [modelo] [rama-base]}"
cargar_agente "$1" || exit $?
if hasta=$(agotado_hasta "$AGENTE"); then
  echo "$AGENTE sin cuota por $(texto_espera "$hasta") más (se renueva a las $(date -d "@$hasta" +%H:%M 2>/dev/null || echo '?'))."
  if [ "${ORQ_RELEVO:-1}" != 0 ] && relevo=$(relevo_agente "$AGENTE"); then
    echo "Relevo: lo hace $relevo (siguiente activo de ORQ_PRIORIDAD, con su modelo por defecto)."
    cargar_agente "$relevo" || exit $?
    set -- "$relevo" "$2" - "${4:-}"
  else
    echo "No hay otro agente activo con cuota en ORQ_PRIORIDAD: elige otro o espera."; exit 5
  fi
fi
MODELO=${3:-}; [ "$MODELO" = - ] && MODELO=""
MODELO=${MODELO:-$MODELO_DEF}
BASE=${4:-$(git -C "$RAIZ" rev-parse --abbrev-ref HEAD)}

[ -f "$RAIZ/$TAREA" ] || { echo "Falta $TAREA"; exit 2; }
unset MODO
determinar_modo || exit $?
# La tarea va en un commit de la rama base: si queda sin seguimiento, el merge de agente/<ID> choca con ella.
if [ "$BASE" = "$(git -C "$RAIZ" rev-parse --abbrev-ref HEAD)" ] && ! git -C "$RAIZ" ls-files --error-unmatch "$TAREA" >/dev/null 2>&1; then
  git -C "$RAIZ" add "$TAREA" && git -C "$RAIZ" commit -q -m "docs(agentes): tarea $ID" -- "$TAREA" \
    && echo "Commit de $TAREA en $BASE." || echo "AVISO: no se pudo hacer commit de $TAREA; hazlo antes de integrar."
fi

if [ ! -d "$WT" ]; then
  git -C "$RAIZ" worktree add -q "$WT" -b "agente/$ID" "$BASE" || exit 2
fi
bloquear_push
mkdir -p "$WT/docs/agentes/tareas" "$WT/docs/agentes/reportes" "$WT/.agentes"
[ -f "$WT/$TAREA" ] || cp "$RAIZ/$TAREA" "$WT/$TAREA"
[ -f "$RAIZ/AGENTS.md" ] && [ ! -f "$WT/AGENTS.md" ] && cp "$RAIZ/AGENTS.md" "$WT/AGENTS.md"
cp "$DIR_SKILL"/guias/*.md "$WT/.agentes/" 2>/dev/null
EXCLUDE="$RAIZ/.git/info/exclude"
for patron in .playwright-mcp/ .agentes/; do
  grep -qx "$patron" "$EXCLUDE" 2>/dev/null || echo "$patron" >> "$EXCLUDE"
done

printf 'AGENTE=%q\nMODELO=%q\nBASE=%q\nMODO=%q\n' "$AGENTE" "$MODELO" "$BASE" "$MODO" > "$LOG.meta"

cd "$WT" || exit 2
{
  if [ -n "${SETUP:-}" ]; then bash -c "$SETUP"
  elif [ -f pnpm-lock.yaml ]; then pnpm install --frozen-lockfile
  elif [ -f package-lock.json ]; then npm ci
  elif [ -f yarn.lock ]; then yarn install --frozen-lockfile
  elif [ -f bun.lock ] || [ -f bun.lockb ]; then bun install
  elif [ -f uv.lock ]; then uv sync
  elif [ -f requirements.txt ]; then pip install -q -r requirements.txt
  fi
} > "$LOG.setup.log" 2>&1 || { echo "Falló la instalación ($LOG.setup.log):"; tail -20 "$LOG.setup.log"; exit 3; }

PROMPT="$MARCA Lee AGENTS.md y la tarea $ID (archivo $ID.md en docs/agentes/tareas) y ejecútala dentro de este directorio. Si la tarea es de documentos (PDF, Word, Excel, PowerPoint), sigue .agentes/documentos.md. Corre la verificación que pide la tarea. Escribe el reporte en $REPORTE. No corras git: el commit se hace solo al terminar."
if [ "$MODO" = lectura ]; then
  PROMPT="$MARCA Lee AGENTS.md y la tarea $ID (archivo $ID.md en docs/agentes/tareas). MODO SOLO LECTURA: no modifiques, crees ni borres archivos. Solo lee e investiga dentro de este directorio, sin comandos que cambien algo. No corras git. No escribas el reporte en un archivo: tu respuesta final es el reporte completo."
fi

echo "Lanzando $ID con $AGENTE (${MODELO:-modelo por defecto}) desde $BASE..."
# Sin fondo.sh, la tarea igual queda registrada mientras corre: así el panel del chat agente de Labcron la muestra.
# Al terminar se marca como informada, porque quien la lanzó ya vio el resultado.
if [ -z "${ORQ_EN_FONDO:-}" ]; then
  FONDO=${ORQ_FONDO:-$HOME/.cache/orquestar-agentes/fondo}
  registro=$FONDO/$REPO-$ID
  if mkdir -p "$FONDO" 2>/dev/null && rm -f "$registro.fin" "$registro.informada" 2>/dev/null; then
    date +%s > "$registro.inicio"
    # En Git Bash el panel necesita el PID de Windows, no el de MSYS.
    { cat "/proc/$$/winpid" 2>/dev/null || echo $$; } > "$registro.pid"
    echo "Lanzando $ID con $AGENTE (${MODELO:-modelo por defecto}) desde $BASE..." > "$registro.salida"
    trap 'estado=$?; printf "%s\n" "$estado" > "$registro.fin"; touch "$registro.informada"' EXIT
  fi
fi
ejecutar_agente lanzar "$PROMPT" "$MODELO" || exit $?
commit_pendiente || exit $?
cd "$RAIZ" && bash "$DIR_SCRIPTS/resumen.sh" "$ID"
