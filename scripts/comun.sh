# Variables y funciones comunes. Uso: source comun.sh [ID]   (desde un repo git, salvo consultar.sh)
DIR_SCRIPTS=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
DIR_SKILL=$(dirname "$DIR_SCRIPTS")
CONFIG=${ORQ_CONFIG:-$HOME/.config/orquestar-agentes/config}
[ -f "$CONFIG" ] && source "$CONFIG"

# Carpeta de los worktrees y registros de un repo: junto al repo, salvo que el repo esté instalado como skill
# (<...>/skills/<repo>): ahí Claude Code cargaría cada worktree como una skill más. ORQ_WT_PADRE la fija a mano.
padre_worktrees() {  # <raíz del repo>
  local padre
  padre=$(dirname "$1")
  if [ -n "${ORQ_WT_PADRE:-}" ]; then padre=$ORQ_WT_PADRE
  elif [ "$(basename "$padre")" = skills ]; then padre="$HOME/.local/share/orquestar-agentes/worktrees"; fi
  printf '%s\n' "$padre"
}

# Nombres viejos o cortos → adaptador en agentes/.
normalizar_agente() {
  case $1 in
    gemini|antigravity) echo agy ;;
    oc) echo opencode ;;
    gcli|gemini_cli) echo gemini-cli ;;
    freellm|freellmapi|labcron-llm) echo labcron ;;
    strata) echo local ;;
    *) echo "$1" ;;
  esac
}

cargar_agente() {  # <nombre>
  AGENTE=$(normalizar_agente "$1")
  local f="$DIR_SKILL/agentes/$AGENTE.sh"
  [ -f "$f" ] || { echo "Agente desconocido: $1. Disponibles: $(ls "$DIR_SKILL/agentes" | sed 's/\.sh$//' | tr '\n' ' ')"; return 2; }
  BIN=""; MODELO_DEF=""; ESCALA=""
  unset VIGILAR_CUOTA VIGILAR_MAX_MIN VIGILAR_CIRCULO VIGILAR_DENEGADAS
  unset -f agente_vivo
  source "$f"
  [ -n "$BIN" ] && { [ -x "$BIN" ] || command -v "$BIN" >/dev/null; } || {
    echo "$AGENTE no está instalado. Instalar: $INSTALAR · Luego: $LOGIN"; return 3; }
}

# Los PID de fondo son nativos en Windows (Start-Process), y de bash en Unix.
fondo_vivo() {  # <ruta sin extensión>
  local pid
  pid=$(cat "$1.pid" 2>/dev/null) || return 1
  [[ "$pid" =~ ^[1-9][0-9]*$ ]] || return 1
  case $OSTYPE in
    msys*|cygwin*) ORQ_PID="$pid" powershell.exe -NoProfile -Command 'if (Get-Process -Id $env:ORQ_PID -ErrorAction SilentlyContinue) { exit 0 } else { exit 1 }' >/dev/null 2>&1 ;;
    *) kill -0 "$pid" 2>/dev/null ;;
  esac
}

# Siguiente modelo de la escala del agente (para "+").
siguiente_modelo() {  # <modelo actual>
  local m siguiente=0
  for m in $ESCALA; do
    [ $siguiente = 1 ] && { echo "$m"; return; }
    [ "$m" = "$1" ] && siguiente=1
  done
  [ $siguiente = 1 ] && echo "TOPE" || echo "${ESCALA%% *}"
}

if [ -n "${1:-}" ]; then
  ID=$1
  RAIZ=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null | sed 's#/\.git$##')
  [ -n "$RAIZ" ] || { echo "No estás en un repo git (para preguntas sin repo usa consultar.sh)"; exit 2; }
  REPO=$(basename "$RAIZ")
  MARCA="[orq-claude $REPO/$ID]"
  PADRE=$(padre_worktrees "$RAIZ")
  mkdir -p "$PADRE"
  WT="$PADRE/wt-$REPO-$ID"
  LOG="$PADRE/$REPO-$ID"
  TAREA="docs/agentes/tareas/$ID.md"
  REPORTE="docs/agentes/reportes/$ID.md"
  [ -z "${SIN_META:-}" ] && [ -f "$LOG.meta" ] && source "$LOG.meta"
fi

# El modo guardado se conserva al reintentar; ORQ_MODO lo puede forzar.
determinar_modo() {
  MODO=${ORQ_MODO:-${MODO:-}}
  if [ -z "$MODO" ]; then
    MODO=escritura
    if [[ "$ID" = REV-* || "$ID" = INV-* ]] || grep -qxE '\*\*Modo:\*\* lectura[[:space:]]*' "$RAIZ/$TAREA"; then
      MODO=lectura
    fi
  fi
  case $MODO in lectura|escritura) export MODO ;;
    *) echo "Modo inválido: $MODO (usa lectura o escritura)."; return 2 ;;
  esac
}

# El agente no debe publicar nada: los remotos del worktree apuntan a una URL que no existe.
# (agy con --dangerously-skip-permissions ignora su lista deny; esto lo frena igual.)
bloquear_push() {
  git -C "$RAIZ" config extensions.worktreeConfig true
  local r
  for r in $(git -C "$WT" remote); do
    git -C "$WT" config --worktree "remote.$r.pushurl" "no-push://bloqueado-por-el-orquestador"
  done
}

# Commit de lo que el agente dejó sin commit.
commit_pendiente() {
  if [ "${MODO:-escritura}" = lectura ]; then
    local cambios cabeza archivos
    cambios=$(git -C "$WT" status --porcelain) || return 1
    cabeza=$(git -C "$WT" rev-parse HEAD) || return 1
    if [ "$cabeza" != "$LECTURA_HEAD" ]; then
      archivos=$(git -C "$WT" diff --name-only "$LECTURA_HEAD" "$cabeza") || return 1
      cambios="${cambios}${cambios:+$'\n'}commits: ${archivos:-sin cambios de archivos} (HEAD cambió: $LECTURA_HEAD → $cabeza)"
    fi
    if [ -n "$cambios" ]; then
      printf 'ALERTA: modo lectura violado: %s\n' "${cambios//$'\n'/; }" | tee -a "$LOG.jsonl"
    fi
    mkdir -p "$WT/$(dirname "$REPORTE")" || return 1
    node "$DIR_SCRIPTS/extraer.js" "$LOG.jsonl" --respuesta > "$WT/$REPORTE" || return 1
    git -C "$WT" add -- "$REPORTE" || return 1
    if ! git -C "$WT" diff --cached --quiet -- "$REPORTE"; then
      git -C "$WT" commit -q -m "docs(agentes): $ID reporte de lectura" -- "$REPORTE" || return 1
    fi
    return 0
  fi
  [ -z "$(git -C "$WT" status --porcelain)" ] && return 0
  git -C "$WT" add -A
  git -C "$WT" commit -q -m "chore(agentes): $ID cambios de ${AGENTE:-agente} (${MODELO:-por defecto})" \
    && echo "Commit automático de lo pendiente." || echo "AVISO: falló el commit automático (¿hooks?)."
}

procesos_de_tarea() {  # <ID> → PIDs de Windows con la marca de este orquestador, repo y tarea.
  ORQ_MARCA="[orq-claude $REPO/$1]" powershell.exe -NoProfile -Command 'Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -match [regex]::Escape($env:ORQ_MARCA) -and $_.Name -ne "powershell.exe" } | ForEach-Object { $_.ProcessId }' 2>/dev/null | tr -d '\r'
}
detener_agente() {  # <pid de bash> [ID]: en Windows se busca el exe del agente por la marca.
  local wp
  if [ -n "${2:-}" ] && command -v powershell.exe >/dev/null; then
    for wp in $(procesos_de_tarea "$2"); do taskkill //F //T //PID "$wp" >/dev/null 2>&1; done
  fi
  wp=$(cat "/proc/$1/winpid" 2>/dev/null) && taskkill //F //T //PID "$wp" >/dev/null 2>&1
  pkill -P "$1" 2>/dev/null; kill "$1" 2>/dev/null
}
# Cuota agotada: se recuerda hasta que se renueva para no relanzar a un agente que va a fallar igual.
DIR_AGOTADOS=${ORQ_AGOTADOS:-$HOME/.local/share/orquestar-agentes/agotados}
marcar_agotado() {  # <agente> [segundos hasta que vuelve; sin dato = ORQ_AGOTADO_MIN (30) min]
  local seg=${2:-}
  [[ $seg =~ ^[0-9]+$ ]] || seg=$(( ${ORQ_AGOTADO_MIN:-30} * 60 ))
  mkdir -p "$DIR_AGOTADOS" && echo $(( $(date +%s) + seg )) > "$DIR_AGOTADOS/$1"
}
agotado_hasta() {  # <agente>: imprime la hora (epoch) si sigue agotado; si ya volvió, borra la marca
  local f="$DIR_AGOTADOS/$1" hasta
  hasta=$(cat "$f" 2>/dev/null) || return 1
  if [[ $hasta =~ ^[0-9]+$ ]] && (( hasta > $(date +%s) )); then echo "$hasta"; return 0; fi
  rm -f "$f"; return 1
}
texto_espera() {  # <epoch> → "3 h 12 min" o "25 min"
  local s=$(( $1 - $(date +%s) )); (( s < 0 )) && s=0
  if (( s >= 3600 )); then echo "$((s / 3600)) h $((s % 3600 / 60)) min"; else echo "$(( (s + 59) / 60 )) min"; fi
}
relevo_agente() {  # <agente agotado>: primer agente de ORQ_PRIORIDAD activo, instalado y con cuota
  local a
  for a in ${ORQ_PRIORIDAD:-}; do
    [ "$a" = "$1" ] && continue
    [[ " ${ORQ_DESACTIVADOS:-} " == *" $a "* ]] && continue
    agotado_hasta "$a" >/dev/null && continue
    ( cargar_agente "$a" >/dev/null 2>&1 ) || continue
    echo "$a"; return 0
  done
  return 1
}
# Vigilante sin tokens: revisa errores de cuota cada 15 s y actividad cada ORQ_VIGILAR_SEG (300 s).
vigilar_agente() {  # <pid> <registro> [bytes previos: solo se revisa lo que escribe este intento]
  local pid=$1 log=$2 desde=${3:-0} seg=${ORQ_VIGILAR_SEG:-300} ciclos=${ORQ_VIGILAR_CICLOS:-2}
  local previo=$desde quietos=0 inicio=$SECONDS revision=$SECONDS cuota=$SECONDS paso=15 tope="" tam motivo="" bloqueo="" circulo="" negadas=""
  if (( seg > 0 && seg < paso )); then paso=$seg; fi
  if [[ ${VIGILAR_MAX_MIN:-} =~ ^[0-9]+$ ]]; then tope=$((10#$VIGILAR_MAX_MIN * 60)); fi
  while kill -0 "$pid" 2>/dev/null; do
    sleep "$paso"
    if [ "${VIGILAR_CUOTA:-1}" != 0 ] && (( SECONDS - cuota >= 15 )); then
      cuota=$SECONDS
      bloqueo=$(node "$DIR_SCRIPTS/extraer.js" "$log" --bloqueo "$desde" 2>/dev/null) || bloqueo=""
    fi
    # VIGILAR_CIRCULO=N (lo fija el adaptador local): corta si repite N veces la misma herramienta con la misma entrada.
    if [[ ${VIGILAR_CIRCULO:-0} =~ ^[0-9]+$ ]] && (( 10#${VIGILAR_CIRCULO:-0} > 1 )); then
      circulo=$(node "$DIR_SCRIPTS/extraer.js" "$log" --circulo "$desde" "$VIGILAR_CIRCULO" 2>/dev/null) || circulo=""
    fi
    # VIGILAR_DENEGADAS=N (3 por defecto; 0 lo apaga): corta tras N permisos negados seguidos.
    if [[ ${VIGILAR_DENEGADAS:-3} =~ ^[0-9]+$ ]] && (( 10#${VIGILAR_DENEGADAS:-3} > 1 )); then
      negadas=$(node "$DIR_SCRIPTS/extraer.js" "$log" --denegadas "$desde" "${VIGILAR_DENEGADAS:-3}" 2>/dev/null) || negadas=""
    fi
    if [ -n "$bloqueo" ]; then
      motivo="bloqueo conocido: $bloqueo"
      [ -n "${AGENTE:-}" ] && marcar_agotado "$AGENTE" "$(node "$DIR_SCRIPTS/extraer.js" "$log" --renueva "$desde" 2>/dev/null)"
    elif [ -n "$circulo" ]; then
      motivo="en círculo: $circulo"
    elif [ -n "$negadas" ]; then
      motivo="$negadas; relánzalo con otra instrucción o adjunta lo que necesita"
    elif ! kill -0 "$pid" 2>/dev/null; then
      break
    elif [ -n "$tope" ] && (( SECONDS - inicio >= tope )); then
      motivo="tiempo máximo ($VIGILAR_MAX_MIN min)"
    elif (( SECONDS - revision >= seg )); then
      revision=$SECONDS; tam=$(wc -c 2>/dev/null < "$log" || echo 0)
      if [ "$tam" -ne "$previo" ] || { declare -F agente_vivo >/dev/null && agente_vivo; }; then
        quietos=0
      else
        quietos=$((quietos + 1))
      fi
      previo=$tam
      [ $quietos -ge "$ciclos" ] && motivo="sin actividad en el registro por $((seg * ciclos)) s"
    fi
    if [ -n "$motivo" ]; then
      echo "ALERTA: agente colgado ($motivo). Detenido por el vigilante." | tee -a "$log"
      detener_agente "$pid" "${ID:-}"; return 1
    fi
  done
}

registrar_consumo() {  # <tipo> <modelo pedido> <estado> <segundos> <bytes previos>
  [ "${ORQ_CONSUMO:-}" = off ] && return 0
  node - "$DIR_SCRIPTS/extraer.js" "$LOG.jsonl" "${ORQ_CONSUMO:-$HOME/.local/share/orquestar-agentes/consumo.jsonl}" \
    "${REPO:-consulta}" "${ID:-${ORQ_CONSULTA_NOMBRE:-}}" "$1" "${AGENTE:-}" "${2:-${MODELO_DEF:-predeterminado}}" "$3" "$4" "$5" >/dev/null 2>&1 <<'NODE' || :
const fs = require('fs'), path = require('path'), {execFileSync} = require('child_process');
const [extraer, log, destino, repo, id, tipo, agente, pedido, codigo, seg, previo] = process.argv.slice(2);
const usos = JSON.parse(execFileSync(process.execPath, [extraer, log, '--uso', '--desde', previo], {encoding: 'utf8'}));
const filas = usos.length ? usos : [{entrada: 0, cache: 0, salida: 0, razonamiento: 0, costo: null, sin_datos: true}];
const fecha = new Date().toISOString();
fs.mkdirSync(path.dirname(destino), {recursive: true});
fs.appendFileSync(destino, filas.map(u => JSON.stringify({fecha, repo, id: id || path.basename(path.dirname(log)),
  tipo, agente, ...u, modelo: u.modelo || pedido || 'predeterminado', codigo: Number(codigo), seg: Number(seg)})).join('\n') + '\n');
NODE
}

ejecutar_agente() {  # <lanzar|nuevo|reintentar> <prompt> <modelo> [sesión] → salida a "$LOG.jsonl"
  local inicio=$SECONDS pid estado previo=0        # nuevo = sesión nueva (otro agente) agregada al mismo registro
  if [ "${MODO:-escritura}" = lectura ] && [ -n "${WT:-}" ]; then
    LECTURA_HEAD=$(git -C "$WT" rev-parse HEAD) || return 1
  fi
  if [ "$1" != lanzar ] && [ -f "$LOG.jsonl" ]; then previo=$(wc -c < "$LOG.jsonl"); fi
  case $1 in
    lanzar) agente_lanzar "$2" "$3" > "$LOG.jsonl" 2>&1 & ;;
    nuevo) agente_lanzar "$2" "$3" >> "$LOG.jsonl" 2>&1 & ;;
    *) agente_reintentar "$2" "$3" "${4:-}" >> "$LOG.jsonl" 2>&1 & ;;
  esac
  pid=$!
  if vigilar_agente "$pid" "$LOG.jsonl" "$previo"; then wait "$pid"; estado=$?; else wait "$pid" 2>/dev/null; estado=124; fi
  registrar_consumo "$1" "$3" "$estado" "$((SECONDS - inicio))" "$previo" 2>/dev/null || :
  echo "Código de salida: $estado · $(( (SECONDS - inicio) / 60 )) min"
}
