#!/usr/bin/env bash
# Labcron LLM (labcron-llmapi) para el orquestador: instalar, arrancar, configurar y probar.
# Uso: labcron-llm.sh               estado (router, clave, OpenCode, modelos listos) y qué falta
#      labcron-llm.sh instalar      clona el router, Node 22 si hace falta, compila, instala OpenCode, configura y arranca
#      labcron-llm.sh reparar       reinstala el router desde cero y conserva la cuenta, las keys y la base
#      labcron-llm.sh desinstalar   respalda la cuenta, las keys y la base, y quita el router y sus archivos locales
#      labcron-llm.sh iniciar       arranca el router en segundo plano (si está apagado) y espera a que responda
#      labcron-llm.sh detener       detiene el router
#      labcron-llm.sh panel         abre el panel en el navegador (cuenta local, keys de proveedores, clave unificada)
#      labcron-llm.sh clave <clave> guarda la clave unificada en tu config personal (la comprueba si el router está arriba)
#      labcron-llm.sh configurar    agrega el proveedor "labcron" a OpenCode
#      labcron-llm.sh prueba        estado + una llamada real a /v1/chat/completions
#      labcron-llm.sh actualizar    sincroniza el router con GitHub, recompila y reinicia; si falla, vuelve a la versión anterior
#      con LABCRON_LLM_DESARROLLO=1 nunca toca git en la copia del router (compila lo que hay)
set -u
source "$(dirname "$0")/comun.sh" ""
URL=${LABCRON_URL:-${FREELLM_URL:-http://localhost:3001}}; URL=${URL%/}
KEY=${LABCRON_KEY:-${FREELLMAPI_KEY:-}}
DIR=${LABCRON_LLM_DIR:-$HOME/labcron-llmapi}
REPO=${LABCRON_LLM_REPO:-https://github.com/Labcron-x/labcron-llmapi.git}
NODE_DIR="$HOME/.labcron-node"
PUERTO=$(printf '%s' "$URL" | sed -nE 's#^https?://[^/:]+:([0-9]+).*#\1#p'); PUERTO=${PUERTO:-3001}
LOG="$DIR/labcron.log"
# Mientras actualizar compila, iniciar espera en vez de encender archivos a medio compilar.
CANDADO="$DIR/.labcron-actualizando"
esperar_candado() {
  [ -n "${CANDADO_PROPIO:-}" ] && return 0
  local tope=$(( SECONDS + ${LABCRON_ESPERA_CANDADO_SEG:-900} )) avisado=''
  while [ -f "$CANDADO" ]; do
    # Un candado de más de 30 min es de una actualización que se cortó: no bloquea.
    [ $(( $(date +%s) - $(cat "$CANDADO" 2>/dev/null || echo 0) )) -gt 1800 ] && return 0
    [ -z "$avisado" ] && { echo "Labcron se está actualizando; espero a que termine para encenderlo..." >&2; avisado=1; }
    [ "$SECONDS" -ge "$tope" ] && { echo "Labcron sigue actualizándose; vuelve a intentar en unos minutos."; return 1; }
    sleep "${LABCRON_ESPERA_CANDADO_PASO:-5}"
  done
}
candado_activo() { [ -f "$CANDADO" ] && [ $(( $(date +%s) - $(cat "$CANDADO" 2>/dev/null || echo 0) )) -le 1800 ]; }

# ── Vuelta atrás y recibos de actualización ──────────────────────────────────────
# Una sola copia de la versión que funciona mientras dura la actualización: el compilado y la base se copian; las
# dependencias se mueven (renombrar es instantáneo y no duplica espacio). Si todo sale bien, se borra entera.
RESPALDO="$DIR/.labcron-respaldo"
RECIBOS="$DIR/.labcron-recibos"
DIRS_DEP=(node_modules server/node_modules client/node_modules cli/node_modules)
DIRS_DIST=(server/dist client/dist cli/dist)
DB_ARCHIVOS=(server/data/freeapi.db server/data/freeapi.db-wal server/data/freeapi.db-shm)

compilado_valido() {
  [ -f "$DIR/node_modules/.labcron-compilado" ] && [ -f "$DIR/server/dist/index.js" ] && [ -f "$DIR/client/dist/index.html" ]
}
respaldar() {  # guarda la versión que funciona; sin versión buena no hay a qué volver (no es error)
  compilado_valido || return 0
  rm -rf "$RESPALDO" && mkdir -p "$RESPALDO" || return 1
  local d
  for d in "${DIRS_DIST[@]}" "${DB_ARCHIVOS[@]}"; do
    [ -e "$DIR/$d" ] || continue
    mkdir -p "$RESPALDO/$(dirname "$d")" && cp -Rp "$DIR/$d" "$RESPALDO/$d" || return 1
  done
  for d in "${DIRS_DEP[@]}"; do
    [ -d "$DIR/$d" ] || continue
    mkdir -p "$RESPALDO/dep/$(dirname "$d")" && mv "$DIR/$d" "$RESPALDO/dep/$d" || return 1
  done
  echo listo > "$RESPALDO/.completo"
}
restaurar() {  # [con_base]: vuelve a la versión respaldada; con_base también la base (la versión nueva llegó a arrancar)
  [ -d "$RESPALDO" ] || return 1
  local d
  for d in "${DIRS_DEP[@]}"; do
    [ -d "$RESPALDO/dep/$d" ] || continue
    rm -rf "${DIR:?}/$d" && mv "$RESPALDO/dep/$d" "$DIR/$d" || return 1
  done
  for d in "${DIRS_DIST[@]}"; do
    [ -d "$RESPALDO/$d" ] || continue
    rm -rf "${DIR:?}/$d" && cp -Rp "$RESPALDO/$d" "$DIR/$d" || return 1
  done
  if [ "${1:-}" = con_base ]; then
    for d in "${DB_ARCHIVOS[@]}"; do
      rm -f "${DIR:?}/$d"
      [ -f "$RESPALDO/$d" ] && { cp -p "$RESPALDO/$d" "$DIR/$d" || return 1; }
    done
  fi
  return 0
}
recibo() {  # <resultado: en_curso|correcta|revertida|fallida|interrumpida> [etapa] [motivo] → $RECIBO (últimos 20)
  mkdir -p "$RECIBOS" 2>/dev/null || return 0
  RECIBO=${RECIBO:-$RECIBOS/$(date +%Y%m%d-%H%M%S).json}
  R_RESULTADO=$1 R_ETAPA=${2:-} R_MOTIVO=${3:-} R_INICIO=${INICIO_ACT:-} R_DESDE=${DESDE:-} \
  R_HASTA=$(git -C "$DIR" rev-parse --short HEAD 2>/dev/null) R_LOG="$DIR/instalacion.log" \
    node_cualquiera -e '
      const e = process.env, n = v => v || null;
      require("fs").writeFileSync(process.argv[1], JSON.stringify({
        inicio: n(e.R_INICIO), fin: e.R_RESULTADO === "en_curso" ? null : new Date().toISOString(),
        resultado: e.R_RESULTADO, etapa: n(e.R_ETAPA), motivo: n(e.R_MOTIVO),
        desde: n(e.R_DESDE), hasta: n(e.R_HASTA), log: e.R_LOG }, null, 2) + "\n");' "$RECIBO" 2>/dev/null || :
  ls -1 "$RECIBOS"/*.json 2>/dev/null | sort | head -n -20 | while read -r viejo; do rm -f "$viejo"; done
}
volver_atras() {  # <etapa> <motivo> [con_base]
  if [ -f "$RESPALDO/.completo" ] && restaurar "${3:-}" && rm -f "$RESPALDO/.completo"; then
    if iniciar; then
      echo "Volví a la versión anterior: Labcron sigue funcionando."
      recibo revertida "$1" "$2; se volvió a la versión anterior"
      rm -rf "$RESPALDO"
      return 0
    fi
  fi
  recibo fallida "$1" "$2"
}
# Si una actualización se cortó (PC apagada a mitad), vuelve a la versión que funcionaba antes de encender.
reanudar_si_cortada() {
  [ -f "$RESPALDO/.completo" ] || return 0
  [ -n "${CANDADO_PROPIO:-}" ] && return 0
  candado_activo && return 0
  echo "Una actualización anterior se cortó: vuelvo a la versión que funcionaba..."
  restaurar con_base && rm -f "$RESPALDO/.completo" || { echo "No pude volver a la versión anterior (queda en $RESPALDO)."; return 1; }
  rm -rf "$RESPALDO"
  local ultimo
  ultimo=$(ls -1 "$RECIBOS"/*.json 2>/dev/null | sort | tail -1)
  if [ -n "$ultimo" ] && grep -q '"resultado": "en_curso"' "$ultimo"; then
    node_cualquiera -e '
      const fs = require("fs"), f = process.argv[1], r = JSON.parse(fs.readFileSync(f, "utf8"));
      Object.assign(r, { resultado: "interrumpida", fin: new Date().toISOString(),
        motivo: "la actualización se cortó; se volvió a la versión anterior" });
      fs.writeFileSync(f, JSON.stringify(r, null, 2) + "\n");' "$ultimo" 2>/dev/null || :
  fi
  rm -f "$CANDADO"
}

MODELO=${LABCRON_MODELO:-labcron/auto:balanced}; MODELO=${MODELO#labcron/}
WIN=""; case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*) WIN=1 ;; esac

vivo() {
  local respuesta codigo origen destino puerto modo=${1:-}
  [ "$modo" = local ] && set -- --noproxy '*'
  respuesta=$(curl -s -m 5 "$@" -w '\n%{http_code} %{local_ip} %{remote_ip} %{remote_port}' "$URL/v1/openapi.json" 2>/dev/null) || return 1
  read -r codigo origen destino puerto <<< "${respuesta##*$'\n'}"
  [ "$codigo" = 200 ] || return 1
  # Para detener un PID local, la respuesta tiene que venir de este equipo y puerto.
  if [ "$modo" = local ]; then
    [ "$origen" = "$destino" ] && [ "$puerto" = "$PUERTO" ] || return 1
  fi
  grep -Eq '"title"[[:space:]]*:[[:space:]]*"(Labcron|FreeLLMAPI)"' <<< "${respuesta%$'\n'*}"
}
# El panel carga de verdad: la página pide su JS principal y el servidor lo entrega como JavaScript
# (si falta, el servidor devuelve HTML y el navegador muestra una pantalla en blanco).
panel_ok() {
  local js tipo
  js=$(curl -s -m 8 "$URL/" 2>/dev/null | grep -o 'assets/index-[^"]*\.js' | head -1)
  [ -n "$js" ] || return 1
  tipo=$(curl -s -m 8 -o /dev/null -w '%{http_code} %{content_type}' "$URL/$js" 2>/dev/null)
  case $tipo in 200\ *javascript*) return 0 ;; *) return 1 ;; esac
}

# ── Node portátil (el router usa better-sqlite3 nativo y no acepta Node 25+) ─────
node_valido() { local v; v=$("$1" -v 2>/dev/null | sed -E 's/^v([0-9]+).*/\1/'); [ -n "$v" ] && [ "$v" -ge 20 ] && [ "$v" -le 24 ]; }
buscar_node() {  # deja en NODE_BIN la carpeta con node/npm usable, o vacío
  NODE_BIN=""
  local n d
  for d in "$NODE_DIR"/node-v2*/ "$NODE_DIR"/node-v2*/bin/; do
    [ -f "$d/npm" ] || continue
    for n in "$d/node.exe" "$d/node"; do [ -f "$n" ] && node_valido "$n" && { NODE_BIN=${d%/}; return 0; }; done
  done
  return 1
}
descargar_node() {
  local so arq ext v nombre sha
  case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*) so=win; ext=zip ;; Darwin) so=darwin; ext=tar.gz ;; *) so=linux; ext=tar.xz ;; esac
  case "$(uname -m)" in arm64|aarch64) arq=arm64 ;; *) arq=x64 ;; esac
  v=$(curl -fsS https://nodejs.org/dist/index.json | grep -oE '"version"[[:space:]]*:[[:space:]]*"v22\.[0-9]+\.[0-9]+"' | head -1 | sed -E 's/.*"(v22\.[0-9]+\.[0-9]+)"$/\1/')
  [ -n "$v" ] || { echo "No pude consultar nodejs.org"; return 1; }
  nombre="node-$v-$so-$arq.$ext"
  echo "Descargando Node $v portátil en $NODE_DIR (no toca tu Node instalado)..."
  mkdir -p "$NODE_DIR" && cd "$NODE_DIR" || return 1
  curl -fsSLO "https://nodejs.org/dist/$v/$nombre" || return 1
  sha=$(curl -fsSL "https://nodejs.org/dist/$v/SHASUMS256.txt" | grep " $nombre\$")
  if command -v sha256sum >/dev/null; then echo "$sha" | sha256sum -c - >/dev/null; else echo "$sha" | shasum -a 256 -c - >/dev/null; fi \
    || { echo "Checksum de Node inválido: descarta $NODE_DIR/$nombre"; rm -f "$nombre"; return 1; }
  case $ext in zip) unzip -q -o "$nombre" ;; *) tar -xf "$nombre" ;; esac
  rm -f "$nombre"; cd - >/dev/null || true
}
con_node() { PATH="$NODE_BIN:$PATH" "$@"; }
# Para configurar los agentes y leer JSON basta cualquier Node.
node_cualquiera() { if command -v node >/dev/null; then node "$@"; else buscar_node && con_node node "$@"; fi; }

recompilar_si_cambio_node() {
  local version
  version=$(con_node node -v) || return 1
  [ "$(cat "$DIR/.labcron-node" 2>/dev/null)" = "$version" ] && return 0
  ( cd "$DIR" && con_node npm rebuild better-sqlite3 ) >> "$DIR/instalacion.log" 2>&1 \
    || { echo "No pude recompilar better-sqlite3 para el Node del router. Corre: bash $DIR_SCRIPTS/labcron-llm.sh actualizar"; return 1; }
  printf '%s\n' "$version" > "$DIR/.labcron-node"
}

fijar_puerto() {
  local archivo="$DIR/.env" patron='^[[:blank:]]*(export[[:blank:]]+)?PORT[[:blank:]]*='
  if grep -Eq "$patron" "$archivo" 2>/dev/null; then
    local editar=(-i)
    case $OSTYPE in darwin*|*bsd*) editar+=('') ;; esac
    sed -E "${editar[@]}" "s/$patron.*/PORT=$PUERTO/" "$archivo"
  else
    ( umask 077; printf '\nPORT=%s\n' "$PUERTO" >> "$archivo" )
  fi
}

# ── Arrancar / detener ──────────────────────────────────────────────────────────
pids_puerto() {
  if [ -n "$WIN" ]; then
    powershell.exe -NoProfile -Command "Get-NetTCPConnection -LocalPort $PUERTO -State Listen -ErrorAction SilentlyContinue | Select-Object -ExpandProperty OwningProcess" 2>/dev/null | tr -d '\r'
  else
    lsof -ti "tcp:$PUERTO" -sTCP:LISTEN 2>/dev/null
  fi | sort -u
}

ocupante() {
  local pid nombre
  pid=$(pids_puerto | head -1)
  [ -n "$pid" ] || return 0
  if [ -n "$WIN" ]; then
    nombre=$(powershell.exe -NoProfile -Command "(Get-Process -Id $pid -ErrorAction SilentlyContinue).ProcessName" 2>/dev/null | tr -d '\r')
  else
    nombre=$(ps -o comm= -p "$pid" 2>/dev/null)
  fi
  printf '%s (PID %s)\n' "${nombre:-proceso desconocido}" "$pid"
}

iniciar() {
  esperar_candado || return 1
  reanudar_si_cortada || return 1
  vivo && { echo "Labcron LLM ya está corriendo en $URL"; return 0; }
  local ocupado
  ocupado=$(ocupante)
  if [ -n "$ocupado" ]; then
    echo "El puerto $PUERTO lo usa $ocupado. Labcron no lo cierra: cierra ese programa o elige otro puerto con LABCRON_URL=http://localhost:<puerto> en $CONFIG y vuelve a correr el instalador."
    return 1
  fi
  [ -f "$DIR/server/dist/index.js" ] && [ -f "$DIR/client/dist/index.html" ]     || { echo "El router o su panel no están compilados en $DIR. Corre: bash $DIR_SCRIPTS/labcron-llm.sh instalar"; return 1; }
  buscar_node || { echo "Falta el Node portátil del router. Corre: bash $DIR_SCRIPTS/labcron-llm.sh instalar"; return 1; }
  fijar_puerto && recompilar_si_cambio_node || return 1
  echo "Arrancando Labcron LLM en $URL (registro: $LOG)..."
  if [ -n "$WIN" ]; then
    # Win32_Process.Create (WMI) crea un proceso sin heredar los handles de esta terminal: sigue vivo al cerrarla y
    # no deja colgado a quien llamó (Start-Process heredaba la tubería y el llamador esperaba para siempre).
    local exe="$NODE_BIN/node.exe"
    local cmdline="cmd.exe /c \"\"$(cygpath -w "$exe")\" \"$(cygpath -aw "$DIR/server/dist/index.js")\" > \"$(cygpath -w "$LOG")\" 2> \"$(cygpath -w "$LOG.err")\"\""
    LABCRON_CMD=$cmdline LABCRON_CWD=$(cygpath -w "$DIR/server") powershell.exe -NoProfile -Command '
      $si = New-CimInstance -ClassName Win32_ProcessStartup -ClientOnly -Property @{ ShowWindow = [uint16]0 }
      $r = Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{
        CommandLine = $env:LABCRON_CMD; CurrentDirectory = $env:LABCRON_CWD; ProcessStartupInformation = $si }
      exit $r.ReturnValue' < /dev/null > /dev/null 2>&1 \
      || { echo "No pude arrancar el proceso"; return 1; }
  else
    ( cd "$DIR/server" && nohup "$NODE_BIN/node" dist/index.js > "$LOG" 2> "$LOG.err" < /dev/null & )
  fi
  local i; for i in $(seq 1 60); do
    if vivo; then
      panel_ok && { echo "Listo: panel y API en $URL"; return 0; }
      echo "AVISO: la API responde pero el panel no carga (compilación incompleta). Corre: bash $DIR_SCRIPTS/labcron-llm.sh actualizar"; return 0
    fi
    sleep 2
  done
  echo "No respondió en 120 s. Mira $LOG y $LOG.err"; tail -5 "$LOG.err" 2>/dev/null; return 1
}
detener() {
  local pid
  pid=$(pids_puerto)
  vivo local || { echo "No hay un router Labcron en $URL: no cierro nada."; return 0; }
  if ! [[ "$pid" =~ ^[1-9][0-9]*$ ]] || [ "$pid" != "$(pids_puerto)" ]; then
    echo "No pude identificar el proceso de Labcron en el puerto $PUERTO."
    return 1
  fi
  if [ -n "$WIN" ]; then
    taskkill //F //T //PID "$pid" >/dev/null 2>&1
  else
    kill "$pid"
  fi
  sleep 1; vivo local && { echo "Sigue respondiendo en $URL"; return 1; } || echo "Labcron LLM detenido."
}
apagar_para_reparar() {
  local dir=$DIR pid ocupado ruta_win
  if [ -n "$WIN" ]; then
    ruta_win=$(cygpath -aw "$DIR") || return 1
    [[ "$ruta_win" != *:\\ ]] || return 1
  else
    if [ -d "$DIR" ]; then
      dir=$(cd -- "$DIR" && pwd -P) || return 1
    elif [[ "$dir" != /* ]]; then
      dir="$PWD/$dir"
    fi
    [ "$dir" != / ] || return 1
  fi

  pid=$(pids_puerto)
  if [[ "$pid" =~ ^[1-9][0-9]*$ ]]; then
    ocupado=$(ocupante)
    if { vivo local || [[ "$ocupado" == "node (PID $pid)" || "$ocupado" == */"node (PID $pid)" ]]; } &&
       [ "$pid" = "$(pids_puerto)" ]; then
      if [ -n "$WIN" ]; then
        taskkill //F //T //PID "$pid" >/dev/null 2>&1 || [ "$pid" != "$(pids_puerto)" ] || return 1
      else
        kill "$pid" 2>/dev/null || [ "$pid" != "$(pids_puerto)" ] || return 1
      fi
    fi
  fi

  if [ -n "$WIN" ]; then
    LABCRON_RUTA_ROUTER="${ruta_win%\\}\\" powershell.exe -NoProfile -Command '
      $ErrorActionPreference = "Stop"
      $rutas = @($env:LABCRON_RUTA_ROUTER, ((Join-Path $env:USERPROFILE ".labcron") + "\"))
      $procesos = Get-CimInstance Win32_Process -Filter "Name = '\''node.exe'\'' OR Name = '\''llama-server.exe'\''"
      $comparacion = [StringComparison]::OrdinalIgnoreCase
      foreach ($proceso in $procesos) {
        foreach ($ruta in $rutas) {
          if (([string]$proceso.CommandLine).Replace("/", "\").IndexOf($ruta, $comparacion) -ge 0 -or
              ([string]$proceso.ExecutablePath).Replace("/", "\").IndexOf($ruta, $comparacion) -ge 0) {
            $id = $proceso.ProcessId
            taskkill.exe /F /T /PID $id | Out-Null
            if ($LASTEXITCODE -ne 0 -and (Get-Process -Id $id -ErrorAction SilentlyContinue)) { exit 1 }
            break
          }
        }
      }
      exit 0' < /dev/null
  else
    local rutas portatil exe='(node|llama-server)' codigo=0
    # Las rutas son literales. Ancla el ejecutable para no tomar editores o shells con esas rutas como argumentos.
    rutas=$(printf '%s\n' "${dir%/}/" "$HOME/.labcron/" | sed -E 's/[][\.^$*+?(){}|\\]/\\&/g' | paste -sd '|' -)
    portatil=$(printf '%s\n' "$NODE_DIR/" | sed -E 's/[][\.^$*+?(){}|\\]/\\&/g')
    pkill -f -- "^(($rutas)([^[:space:]]*/)?$exe([[:space:]]|$)|(($rutas|$portatil)?([^[:space:]]*/)?$exe)[[:space:]].*($rutas))" || codigo=$?
    [ "$codigo" -le 1 ]
  fi
}

limpiar_para_reparar() {
  [ -e "$DIR/.git" ] && [ -f "$DIR/package.json" ] || return 0
  local carpeta ruta
  for carpeta in node_modules server/node_modules client/node_modules cli/node_modules server/dist client/dist cli/dist; do
    ruta="$DIR/$carpeta"
    if { [[ "$carpeta" == */* ]] && [ -L "$DIR/${carpeta%%/*}" ]; } ||
       { { [ -e "$ruta" ] || [ -L "$ruta" ]; } &&
         { ! rm -r -- "$ruta" < /dev/null || [ -e "$ruta" ] || [ -L "$ruta" ]; }; }; then
      echo "No pude borrar $ruta."
      echo "Cierra los programas que usen esa carpeta (editor, terminal) o reinicia la PC y vuelve a reparar."
      return 1
    fi
  done
}

reparar() {
  apagar_para_reparar || { echo "No pude detener los procesos de Labcron en $DIR."; return 1; }
  limpiar_para_reparar || return 1
  instalar reparar
}

# Trabaja con rutas físicas y normaliza también las unidades y mayúsculas de Windows.
ruta_fisica() (
  cd -- "$1" && if [ -n "$WIN" ]; then cygpath -am "$(pwd -P)" | tr '[:upper:]' '[:lower:]'; else pwd -P; fi
)

informar_respaldo() {
  local ruta=$1
  [ -z "$WIN" ] || ruta=$(cygpath -aw "$ruta") || return 1
  echo "Respaldo: $ruta"
  echo 'Para restaurar, vuelve a instalar y deja el router apagado. Copia router/.env y router/data a ~/labcron-llmapi/.env y ~/labcron-llmapi/server/data, respectivamente, y arranca el router.'
  echo 'Guarda .env y data juntos: .env contiene la clave que descifra las keys de la base.'
  echo 'Puedes restaurar config en la ruta de tu configuración personal y consultas en ~/.labcron/consultas.'
}

desinstalar() (
  local casa router protegida ruta respaldo origen destino nombre bin script_cmd script_instalado script_shim script_bash
  local labcron="$HOME/.labcron" skill_instalada="$HOME/.claude/skills/orquestar-agentes"
  local config_normal="$HOME/.config/orquestar-agentes/config"
  local -a borrar=("$labcron" "$NODE_DIR")
  casa=$(ruta_fisica "$HOME") || return 1
  case $casa in ''|/|*:/) echo "Carpeta de usuario insegura: $HOME."; return 1 ;; esac
  if [ -n "${LABCRON_PERFIL_DESINSTALAR:-}" ] && [ "$casa" != "$(ruta_fisica "$LABCRON_PERFIL_DESINSTALAR")" ]; then
    echo "La carpeta de usuario de Git Bash no coincide con la del instalador: $HOME."
    return 1
  fi
  if [ -e "$DIR" ] || [ -L "$DIR" ]; then
    if [ -L "${DIR%/}" ] || ! router=$(ruta_fisica "$DIR") ||
       [[ -z "$router" || "$router" == / || "$router" == *:/ || "$casa/" == "${router%/}/"* ]]; then
      echo "Ruta del router insegura: $DIR."
      return 1
    fi
    for protegida in "$HOME/proyectos" "$HOME/.claude" "$HOME/.codex" "$HOME/.config" \
      "$HOME/.gemini" "$labcron" "$NODE_DIR" "${CODEX_HOME:-$HOME/.codex}"; do
      [ -d "$protegida" ] || continue
      protegida=$(ruta_fisica "$protegida") || return 1
      if [[ "$router/" == "${protegida%/}/"* || "$protegida/" == "$router/"* ]]; then
        echo "Ruta del router insegura: $DIR."
        return 1
      fi
    done
    if [ ! -e "$DIR/.git" ] || [ ! -f "$DIR/package.json" ]; then
      echo "No pude identificar el router en $DIR: faltan .git o package.json."
      return 1
    fi
    borrar=("$DIR" "${borrar[@]}")
  fi
  apagar_para_reparar || { echo "No pude detener los procesos de Labcron en $DIR."; return 1; }

  umask 077
  respaldo="$HOME/Labcron-respaldo-$(date +%Y%m%d-%H%M%S)"
  mkdir -- "$respaldo" && mkdir -- "$respaldo/router" ||
    { echo "No pude crear el respaldo en $respaldo."; return 1; }
  for nombre in env data config consultas config-predeterminada; do
    case $nombre in
      env) origen="$DIR/.env"; destino=router/.env ;;
      data) origen="$DIR/server/data"; destino=router/data ;;
      config) origen="$CONFIG"; destino=config ;;
      consultas) origen="$labcron/consultas"; destino=consultas ;;
      config-predeterminada)
        origen="$config_normal"; destino=$nombre
        [ "$origen" -ef "$CONFIG" ] && continue ;;
    esac
    if [ -e "$origen" ] || [ -L "$origen" ]; then
      if ! cp -RL -- "$origen" "$respaldo/$destino"; then
        echo "No pude respaldar $origen. Respaldo incompleto en $respaldo."
        return 1
      fi
    fi
  done
  if command -v npm >/dev/null && bin=$(npm prefix -g 2>/dev/null) && [ -n "$bin" ]; then
    [ -n "$WIN" ] || bin="$bin/bin"
    ruta="$bin/claude-labcron"
    if [ -f "$ruta" ]; then
      if [ -n "$WIN" ]; then
        script_shim=$(sed -nE 's/^exec bash "([^"]+)" "\$@"\r?$/\1/p' "$ruta")
        [ -z "$script_shim" ] || script_shim=$(cygpath -am -- "$script_shim") || script_shim=
      fi
      for script_instalado in "$DIR_SCRIPTS/claude-labcron.sh" "$skill_instalada/scripts/claude-labcron.sh"; do
        if [ -n "$WIN" ]; then
          [ -n "$script_shim" ] || break
          script_bash=$(cygpath -am -- "$script_instalado") || continue
          [ "${script_shim,,}" = "${script_bash,,}" ] || continue
        else
          tr -d '\r' < "$ruta" | grep -Fxq -- "exec bash \"$script_instalado\" \"\$@\"" || continue
        fi
        borrar+=("$ruta")
        break
      done
    fi
    if [ -n "$WIN" ]; then
      ruta="$bin/claude-labcron.cmd"
      for script_instalado in "$DIR_SCRIPTS/claude-labcron.sh" "$skill_instalada/scripts/claude-labcron.sh"; do
        script_cmd=$(cygpath -aw "$script_instalado") || return 1
        if [ -f "$ruta" ] && tr -d '\r' < "$ruta" | grep -Fiq -- "\"$script_cmd\" %*"; then
          borrar+=("$ruta")
          break
        fi
      done
    fi
  else
    echo 'quítalo a mano: prefijo global de npm → claude-labcron y claude-labcron.cmd, si apuntan a la skill'
  fi
  for nombre in crear-noticias disenar-posts disenar-videos; do
    ruta="$HOME/.claude/skills/$nombre"
    if [ -L "$HOME/.claude" ] || [ -L "$HOME/.claude/skills" ]; then
      [ -e "$ruta" ] && echo "quítalo a mano: $ruta → skill con marca .origen-orquestador"
      continue
    fi
    [ -f "$ruta/.origen-orquestador" ] || continue
    origen=$(cat -- "$ruta/.origen-orquestador")
    if [[ "$origen" == "$DIR_SKILL/skills/$nombre" || "$origen" == "$skill_instalada/skills/$nombre" ]]; then
      borrar+=("$ruta")
    fi
  done

  limpiar_config_al_desinstalar || { informar_respaldo "$respaldo"; return 1; }
  if [ -d "$labcron" ]; then
    echo 'Tamaño de los datos locales, incluidos los modelos:'
    du -h -d 2 -- "$labcron" || echo 'No pude calcularlo.'
  fi
  local fallo=0
  for ruta in "${borrar[@]}"; do
    if [ -z "$ruta" ] || [ "$ruta" = / ] || [ "$ruta" = "$HOME" ]; then
      echo "✗ Ruta insegura: $ruta"
      fallo=1
    elif [ -e "$ruta" ] || [ -L "$ruta" ]; then
      if rm -r -- "$ruta" < /dev/null; then echo "✓ Borrado: $ruta"
      else echo "✗ No pude borrar $ruta."; fallo=1; fi
    else
      echo "✓ Ya no existe: $ruta"
    fi
  done
  informar_respaldo "$respaldo" || return 1
  return "$fallo"
)

limpiar_config_al_desinstalar() {
  local -a archivos=("$HOME/.config/opencode/opencode.json" "$HOME/.config/opencode/opencode.jsonc" "$HOME/.claude/CLAUDE.md")
  local ruta
  if command -v node >/dev/null || buscar_node; then
    node_cualquiera - "$HOME" "${archivos[@]}" <<'JS' || return 1
const fs = require("fs");
const path = require("path");
const [casa, ...archivos] = process.argv.slice(2);
const lineaClaude = "- Para cualquier tarea o consulta que se pueda delegar, usa la skill orquestar-agentes: Claude reparte el trabajo entre los agentes del CLI y valida; no implementa lo que un agente pueda hacer.";
const cambios = [];
function escribir(archivo, contenido, modo) {
  const temporal = archivo + ".desinstalando-labcron";
  const fd = fs.openSync(temporal, "wx", modo);
  try {
    try { fs.writeFileSync(fd, contenido); } finally { fs.closeSync(fd); }
    fs.renameSync(temporal, archivo);
  } catch (error) {
    fs.unlinkSync(temporal);
    throw error;
  }
}
try {
  const casaReal = fs.realpathSync(casa);
  for (const archivo of archivos) {
    let estado;
    try { estado = fs.lstatSync(archivo); }
    catch (error) { if (error.code === "ENOENT") continue; throw error; }
    const claude = archivo === archivos[2];
    const entrada = claude ? "línea de orquestar-agentes" : "provider.labcron";
    const manual = () => console.log(`quítalo a mano: ${archivo} → ${entrada}`);
    const esperada = path.join(casaReal, path.relative(casa, archivo));
    if (!estado.isFile() || path.relative(fs.realpathSync(archivo), esperada)) { manual(); continue; }
    const original = fs.readFileSync(archivo, "utf8");
    let nuevo;
    if (claude) {
      const lineas = original.match(/[^\n]*\n|[^\n]+$/g) || [];
      nuevo = lineas.filter(linea => linea.trimEnd() !== lineaClaude).join("");
      if (nuevo === original) {
        if (original.includes("orquestar-agentes")) manual();
        continue;
      }
    } else {
      let config;
      try { config = JSON.parse(original.replace(/^\uFEFF/, "")); }
      catch {
        if (original.includes("labcron")) manual();
        continue;
      }
      if (!config?.provider || !Object.hasOwn(config.provider, "labcron")) continue;
      delete config.provider.labcron;
      nuevo = JSON.stringify(config, null, 2) + "\n";
    }
    cambios.push({ archivo, nuevo, modo: estado.mode });
  }
  // Deja todas las copias antes de modificar cualquier configuración.
  for (const { archivo, modo } of cambios) {
    const copia = archivo + ".antes-de-desinstalar";
    const estado = fs.lstatSync(copia, { throwIfNoEntry: false });
    if (estado && !estado.isFile()) throw new Error(`Ruta de respaldo ocupada: ${copia}`);
    escribir(copia, fs.readFileSync(archivo), modo);
  }
  for (const { archivo, nuevo, modo } of cambios) {
    escribir(archivo, nuevo, modo);
    console.log(`✓ Configuración limpia: ${archivo}`);
  }
} catch (error) {
  console.error(`✗ No pude respaldar o editar la configuración: ${error.message}`);
  process.exitCode = 1;
}
JS
  else
    for ruta in "${archivos[@]}"; do
      [ -f "$ruta" ] && echo "quítalo a mano: $ruta → provider.labcron o línea de orquestar-agentes"
    done
  fi

  for ruta in "${archivos[@]:0:2}"; do
    if grep -qsE '"(playwright|markitdown|context7|chrome-devtools|bash)"' "$ruta"; then
      echo "quítalo a mano: $ruta → MCP playwright, markitdown, context7, chrome-devtools, y reglas permission.bash agregadas"
    fi
  done
  for ruta in "$HOME/.gemini/settings.json" "$HOME/.gemini/config/mcp_config.json" "${CODEX_HOME:-$HOME/.codex}/config.toml"; do
    if grep -qsE 'playwright|markitdown|context7|chrome-devtools' "$ruta"; then
      echo "quítalo a mano: $ruta → MCP playwright, markitdown, context7 y chrome-devtools"
    fi
  done
  ruta="$HOME/.claude.json"
  grep -qs '"chrome-devtools"' "$ruta" && echo "quítalo a mano: $ruta → MCP chrome-devtools"
  ruta="$HOME/.gemini/antigravity-cli/settings.json"
  [ -f "$ruta" ] && echo "quítalo a mano: $ruta → reglas permissions.allow y permissions.deny agregadas"
  for ruta in "$HOME/.config/opencode/skills/documentos/SKILL.md" "$HOME/.gemini/config/skills/documentos/SKILL.md"; do
    [ -f "$ruta" ] && echo "quítalo a mano: $ruta → skill documentos, si la instaló el orquestador"
  done
  return 0
}

abrir() {
  if [ -n "$WIN" ]; then cmd.exe //c start "" "$1"; elif command -v open >/dev/null; then open "$1"; else xdg-open "$1" >/dev/null 2>&1 & fi
}

# ── Config personal ─────────────────────────────────────────────────────────────
guardar_clave() {
  local k=${1:-}; [ -n "$k" ] || { echo "Uso: labcron-llm.sh clave <clave-unificada-del-panel>"; return 2; }
  if vivo; then
    curl -fsS -m 8 -o /dev/null -H "Authorization: Bearer $k" "$URL/v1/models" 2>/dev/null \
      || { echo "El router rechazó esa clave (copia la clave unificada del encabezado de Keys)."; return 1; }
  fi
  mkdir -p "$(dirname "$CONFIG")"; touch "$CONFIG"
  if grep -q '^LABCRON_KEY=' "$CONFIG"; then
    local t; t=$(mktemp); grep -v '^LABCRON_KEY=' "$CONFIG" > "$t"; cat "$t" > "$CONFIG"; rm -f "$t"
  fi
  printf 'LABCRON_KEY="%s"\n' "$k" >> "$CONFIG"
  chmod 600 "$CONFIG" 2>/dev/null
  echo "Clave guardada en $CONFIG"
}

configurar() { LABCRON_URL=$URL node_cualquiera "$DIR_SCRIPTS/configurar-agentes.js" "$DIR_SKILL"; instalar_comando; }

# Comando global "claude-labcron" (bash y Windows) en la carpeta de binarios globales de npm, que ya está en el PATH.
instalar_comando() {
  [ -f "$DIR_SCRIPTS/claude-labcron.sh" ] || return 0
  local bin; bin=$(npm prefix -g 2>/dev/null) || return 0
  [ -n "$WIN" ] || bin="$bin/bin"
  [ -d "$bin" ] || return 0
  printf '#!/usr/bin/env bash\nexec bash "%s" "$@"\n' "$DIR_SCRIPTS/claude-labcron.sh" > "$bin/claude-labcron" && chmod +x "$bin/claude-labcron"
  if [ -n "$WIN" ]; then
    # bin\bash.exe de Git (no usr\bin\bash.exe): arma el PATH con las utilidades de Git aunque se llame desde cmd o PowerShell.
    local gb; gb="$(cygpath -w /)\\bin\\bash.exe"
    [ -f "$(cygpath -u "$gb")" ] || gb=$(cygpath -w "$(command -v bash)")
    printf '@echo off\r\n"%s" "%s" %%*\r\n' "$gb" "$(cygpath -w "$DIR_SCRIPTS/claude-labcron.sh")" > "$bin/claude-labcron.cmd"
  fi
  echo "Comando claude-labcron instalado en $bin"
}

contar_paquetes() {
  local manifiesto cantidad=0
  for manifiesto in node_modules/[!@]*/package.json node_modules/@*/*/package.json; do
    [ -f "$manifiesto" ] || continue
    (( cantidad += 1 ))
  done
  printf '%s\n' "$cantidad"
}

avance_compilacion() {
  local porcentaje=$1 texto=$2 ahora=$SECONDS linea barra='' i
  if [ -t 1 ]; then
    for ((i=0; i<20; i++)); do
      if (( i < porcentaje / 5 )); then barra+='█'; else barra+='░'; fi
    done
    printf -v linea '  [%s] %3d%% %s · %d:%02d' "$barra" "$porcentaje" "$texto" \
      "$(( (ahora - inicio) / 60 ))" "$(( (ahora - inicio) % 60 ))"
    printf '\r%s%*s' "$linea" "$(( ancho > ${#linea} ? ancho - ${#linea} : 0 ))" ''
    ancho=${#linea}
  elif [[ "$fase" != "$fase_mostrada" ]] ||
       { (( ahora - salida >= 5 )) && [[ "$porcentaje $texto" != "$avance_mostrado" ]]; }; then
    printf 'PROGRESO %d %s · %d:%02d\n' "$porcentaje" "$texto" \
      "$(( (ahora - inicio) / 60 ))" "$(( (ahora - inicio) % 60 ))"
    fase_mostrada=$fase avance_mostrado="$porcentaje $texto" salida=$ahora
  fi
}

fase_compilada() {
  local tiempo=$(( SECONDS - inicio ))
  if (( ancho )); then printf '\r%*s\r' "$ancho" ''; ancho=0; fi
  printf '  ✓ %s (%d:%02d)\n' "$1" "$(( tiempo / 60 ))" "$(( tiempo % 60 ))"
}

vigilar_npm() {
  local pid winpid='' cantidad tamano ahora porcentaje pausa
  local ultimo=$SECONDS fase_anterior=$fase inicio_fase=$SECONDS
  local cantidad_anterior tamano_anterior
  cantidad_anterior=$(contar_paquetes)
  tamano_anterior=$(wc -c < "$log")
  ( con_node npm "$@" ) >> "$log" 2>&1 &
  pid=$!
  if [ -n "$WIN" ]; then read -r winpid 2>/dev/null < "/proc/$pid/winpid" || winpid=''; fi
  sleep "$(( limite < 2 ? limite : 2 ))"
  while :; do
    ahora=$SECONDS
    while (( fase >= 2 && fase < 5 )) && [ "${dist[fase]}" -nt "$marca" ]; do
      if (( fase < 4 )); then fase_compilada "${terminada[fase]}"; fi
      (( fase += 1 ))
      inicio_fase=$ahora
      if (( fase < 5 )); then avance_compilacion "${base[fase]}" "${etapa[fase]}"; fi
    done
    if ! kill -0 "$pid" 2>/dev/null; then wait "$pid"; return $?; fi

    cantidad=$(contar_paquetes)
    tamano=$(wc -c < "$log")
    if [[ "$cantidad $tamano $fase" != "$cantidad_anterior $tamano_anterior $fase_anterior" ]]; then
      ultimo=$ahora cantidad_anterior=$cantidad tamano_anterior=$tamano fase_anterior=$fase
    fi
    if (( ahora - ultimo >= limite )); then
      if ! kill -0 "$pid" 2>/dev/null; then wait "$pid"; return $?; fi
      if [ -z "$WIN" ] || ! [[ "$winpid" =~ ^[1-9][0-9]*$ ]] ||
         ! taskkill //F //T //PID "$winpid" >> "$log" 2>&1; then
        kill -KILL -- "-$pid" 2>/dev/null || kill -KILL "$pid" 2>/dev/null
      fi
      wait "$pid" 2>/dev/null
      printf 'No avanzó en %s s: lo detuve.\n' "$limite" >> "$log"
      sin_avance=1
      return 1
    fi

    if (( fase < 2 )); then
      porcentaje=$(( esperados ? 58 * cantidad / esperados : 0 ))
      (( porcentaje > 58 )) && porcentaje=58
      avance_compilacion "$porcentaje" "${etapa[fase]} ($(( cantidad < esperados ? cantidad : esperados )) de $esperados)"
    elif (( fase < 5 )); then
      porcentaje=$(( base[fase] + (base[fase+1] - base[fase]) * (ahora - inicio_fase) / duracion[fase] ))
      (( porcentaje >= base[fase+1] )) && porcentaje=$(( base[fase+1] - 1 ))
      avance_compilacion "$porcentaje" "${etapa[fase]}"
    fi
    pausa=$(( limite - (ahora - ultimo) ))
    (( pausa > 2 )) && pausa=2
    sleep "$pausa"
  done
}

# npm necesita encontrar el destino del comando antes de compilar la CLI.
asegurar_bin_cli() {
  local archivo="$DIR/cli/dist/index.js"
  [[ -f "$DIR/cli/package.json" && ! -e "$archivo" && ! -L "$archivo" ]] || return 0
  ( set -C; mkdir -p -- "${archivo%/*}" && printf '%s\n' '#!/usr/bin/env node' > "$archivo" ) >> "$log" 2>&1 \
    || printf 'Aviso: no pude crear el provisional %s.\n' "$archivo" >> "$log"
}

compilar() (
  cd "$DIR" || return 1
  local log="$DIR/instalacion.log" marca='' codigo=0 sin_avance=0
  local inicio=$SECONDS fase=0 fase_mostrada=-1 salida=0 avance_mostrado='' ancho=0
  local esperados limite=${LABCRON_LLM_SIN_AVANCE_SEG:-300}
  local etapa=('Instalando dependencias' 'Reintentando dependencias' 'Compilando el servidor' 'Compilando la CLI' 'Compilando el panel')
  local dist=('' '' server/dist/index.js cli/dist/index.js client/dist/index.html)
  local terminada=('' '' 'Servidor compilado' 'CLI compilada' 'Panel compilado')
  local base=(0 0 60 75 80 99) duracion=(0 0 25 5 40)
  local ci=(ci --no-audit --no-fund --loglevel=error)
  : > "$log" || return 1
  [[ "$limite" =~ ^[1-9][0-9]*$ ]] || limite=300
  # Bash da al trabajo de npm su propio grupo para poder detenerlo completo.
  set -m
  esperados=$(con_node node -e '
    const admite = (lista, valor) => !lista || (!lista.includes("!" + valor) &&
      (lista.includes("any") || lista.includes(valor) || lista.every(x => x.startsWith("!"))));
    const { packages } = require("./package-lock.json");
    console.log(Object.entries(packages).filter(([ruta, paquete]) =>
      /^node_modules\/(?:@[^/]+\/[^/]+|[^/@][^/]*)$/.test(ruta) &&
      admite(paquete.os, process.platform) && admite(paquete.cpu, process.arch)).length);
  ' 2>> "$log") || esperados=0

  avance_compilacion 0 "${etapa[fase]} (0 de $esperados)"
  asegurar_bin_cli
  if ! vigilar_npm "${ci[@]}"; then
    fase=1
    avance_compilacion 0 "${etapa[fase]} (0 de $esperados)"
    sleep 5
    asegurar_bin_cli
    vigilar_npm "${ci[@]}" || codigo=$?
  fi
  if (( codigo == 0 )); then
    fase_compilada 'Dependencias instaladas'
    # El provisional es anterior a esta marca y no cuenta como compilado.
    if marca=$(mktemp .labcron-build.XXXXXX); then
      fase=2
      avance_compilacion "${base[fase]}" "${etapa[fase]}"
      vigilar_npm run build --silent || codigo=$?
      rm -f "$marca"
      if (( codigo == 0 && fase == 5 )); then
        fase_compilada "${terminada[4]}"
        fase=6
        avance_compilacion 100 'Compilación terminada'
      fi
    else
      codigo=1
    fi
  fi
  (( ancho )) && printf '\n'
  if (( codigo != 0 && sin_avance )); then
    local espera="$limite s"
    (( limite % 60 == 0 )) && espera="$(( limite / 60 )) minutos"
    printf 'La instalación no avanzó en %s (¿antivirus o internet lento?). Vuelve a correr el instalador.\n' "$espera"
  fi
  return "$codigo"
)

poner_al_dia() {
  local rama cambios fecha
  git -C "$DIR" fetch -q origin main \
    || {
      echo "No pude bajar la versión nueva del router (¿sin internet?)"
      [ "${LABCRON_LLM_DESARROLLO:-}" = 1 ] && return 0
      return 1
    }
  if rama=$(git -C "$DIR" branch --show-current) &&
     cambios=$(git -C "$DIR" status --porcelain --untracked-files=no); then
    if [ "$rama" = main ] && [ -z "$cambios" ] && git -C "$DIR" merge-base --is-ancestor HEAD origin/main; then
      [ "${LABCRON_LLM_DESARROLLO:-}" = 1 ] && return 0
      git -C "$DIR" merge -q --ff-only --no-overwrite-ignore origin/main && return 0
    elif [ "${LABCRON_LLM_DESARROLLO:-}" = 1 ]; then
      echo "La copia del router tiene cambios propios o se separó de GitHub; en modo desarrollo no la toco y compilo lo que hay (LABCRON_LLM_DESARROLLO=1)."
      return 0
    elif fecha=$(date +%Y%m%d-%H%M%S) &&
         { [ -z "$cambios" ] || git -C "$DIR" stash push -q -m "labcron: respaldo $fecha"; } &&
         git -C "$DIR" branch -f "respaldo-$fecha" HEAD &&
         git -C "$DIR" checkout -q --no-overwrite-ignore -B main origin/main; then
      echo "La copia del router tenía cambios propios: quedaron en la rama respaldo-$fecha (y en git stash si había archivos modificados). La puse igual a GitHub."
      return 0
    fi
  fi
  echo "No pude poner el router al día con GitHub. Mira: git -C \"$DIR\" status"
  return 1
}

instalar() {
  command -v git >/dev/null || { echo "Falta git"; return 1; }
  if [ -d "$DIR/.git" ]; then
    echo "Router ya clonado en $DIR"
    poner_al_dia || return 1
  else
    echo "Clonando $REPO en $DIR..."
    git clone -q "$REPO" "$DIR" || { echo "No pude clonar $REPO. Si el repo es privado, pide acceso al dueño (o usa: gh auth login)."; return 1; }
  fi
  buscar_node || { descargar_node && buscar_node; } || { echo "No pude conseguir el Node portátil del router"; return 1; }
  echo "Node: $(con_node node -v) ($NODE_BIN)"
  if [ ! -f "$DIR/.env" ]; then
    printf 'ENCRYPTION_KEY=%s\nPORT=%s\nHOST=127.0.0.1\n' "$(con_node node -e 'console.log(require("crypto").randomBytes(32).toString("hex"))')" "$PUERTO" > "$DIR/.env" || return 1
    chmod 600 "$DIR/.env" 2>/dev/null
    echo "Creado $DIR/.env (clave de cifrado propia; no la compartas ni la subas)"
  else
    fijar_puerto || return 1
  fi
  local commit
  if [ "${1:-}" != reparar ] && [ "${LABCRON_LLM_DESARROLLO:-}" != 1 ] &&
     [ -f "$DIR/node_modules/.labcron-compilado" ] &&
     commit=$(git -C "$DIR" rev-parse HEAD) &&
     [ "$(cat "$DIR/node_modules/.labcron-compilado")" = "$commit" ] &&
     [ -f "$DIR/server/dist/index.js" ] && [ -f "$DIR/client/dist/index.html" ]; then
    echo "El router ya está compilado en esta versión: no recompilo."
  else
    if vivo local; then
      detener >/dev/null || { echo "No pude detener Labcron en $URL"; return 1; }
    fi
    if [ "${1:-}" = reparar ]; then
      ( cd "$DIR" && con_node npm cache verify ) || echo "AVISO: falló npm cache verify; sigo con la compilación."
    fi
    echo "Instalando dependencias y compilando (unos minutos)..."
    compilar \
      || { echo "Falló la instalación o la compilación. Mira $DIR/instalacion.log"; tail -15 "$DIR/instalacion.log"; return 1; }
    git -C "$DIR" rev-parse HEAD > "$DIR/node_modules/.labcron-compilado" || return 1
    [ -f "$DIR/client/dist/index.html" ] || { echo "La compilación no generó el panel (client/dist). Mira $DIR/instalacion.log"; return 1; }
  fi
  recompilar_si_cambio_node || return 1
  if ! command -v opencode >/dev/null; then
    echo "Instalando OpenCode (npm i -g opencode-ai)..."
    if command -v npm >/dev/null; then npm i -g opencode-ai --loglevel=error; else con_node npm i -g opencode-ai --loglevel=error; fi \
      || echo "AVISO: no pude instalar OpenCode; instálalo con: npm i -g opencode-ai"
  fi
  command -v opencode >/dev/null && configurar
  iniciar || return 1

  local codigo=0 linea
  linea=$(lista) || codigo=$?
  case $codigo in
    0) echo "Labcron LLM ya tiene tu clave: ${linea#Clave lista: } listos." ;;
    1)
    echo "$linea"
    cat <<EOF

Router instalado y corriendo. Falta lo que pide cuenta (una vez):
  1. bash $DIR_SCRIPTS/labcron-llm.sh panel   → crea tu cuenta local (usuario y contraseña tuyos).
  2. En Keys agrega keys GRATIS de proveedores (cada una suma su cuota al grupo):
     Groq (console.groq.com/keys), Cerebras (cloud.cerebras.ai), Google AI Studio (aistudio.google.com/apikey),
     OpenRouter (openrouter.ai/keys), Mistral (console.mistral.ai), NVIDIA (build.nvidia.com).
  3. Copia la clave unificada (encabezado de Keys) y guárdala:
     bash $DIR_SCRIPTS/labcron-llm.sh clave <clave>
  4. Comprueba: bash $DIR_SCRIPTS/labcron-llm.sh prueba
EOF
    ;;
    2)
    echo "$linea"
    echo "Clave guardada; router apagado. Arranca el router con: bash $DIR_SCRIPTS/labcron-llm.sh iniciar" ;;
    3)
    echo "$linea"
    cat <<EOF

El router rechaza la clave guardada. Vuelve a copiarla:
  1. bash $DIR_SCRIPTS/labcron-llm.sh panel   → crea tu cuenta local (usuario y contraseña tuyos).
  2. En Keys agrega keys GRATIS de proveedores.
  3. Copia la clave unificada y guárdala:
     bash $DIR_SCRIPTS/labcron-llm.sh clave <clave>
  4. Comprueba: bash $DIR_SCRIPTS/labcron-llm.sh prueba
EOF
    ;;
    4)
    echo "$linea"
    echo "Clave válida pero sin keys de proveedores. Agrega keys en el panel (Keys): bash $DIR_SCRIPTS/labcron-llm.sh panel" ;;
  esac
}

actualizar_router() {
  [ -d "$DIR/.git" ] || { echo "No está instalado en $DIR"; return 1; }
  INICIO_ACT=$(date -u +%Y-%m-%dT%H:%M:%SZ); RECIBO=""
  DESDE=$(cut -c1-7 "$DIR/node_modules/.labcron-compilado" 2>/dev/null)
  recibo en_curso descargar
  buscar_node || { descargar_node && buscar_node; } \
    || { echo "No pude conseguir el Node portátil del router"; recibo fallida descargar "no pude conseguir Node"; return 1; }
  poner_al_dia || { recibo fallida descargar "no pude bajar la versión nueva"; return 1; }
  detener >/dev/null || { echo "No pude detener Labcron en $URL"; recibo fallida detener "no pude detener el router"; return 1; }
  if ! respaldar; then
    echo "No pude guardar la versión actual antes de actualizar (¿antivirus o disco lleno?): la vuelvo a encender sin cambios."
    restaurar; rm -rf "$RESPALDO"; iniciar
    recibo fallida respaldar "no pude guardar la versión actual (¿antivirus o disco lleno?)"
    return 1
  fi
  recibo en_curso compilar
  if ! compilar || ! git -C "$DIR" rev-parse HEAD > "$DIR/node_modules/.labcron-compilado" || ! recompilar_si_cambio_node; then
    echo "Falló la compilación. Mira $DIR/instalacion.log"
    volver_atras compilar "falló la compilación (mira instalacion.log)"
    return 1
  fi
  # Si alguien lo encendió durante la compilación, corre la versión vieja: se reinicia con la nueva.
  vivo && { detener >/dev/null || return 1; }
  recibo en_curso arrancar
  if ! iniciar || ! panel_ok; then
    echo "La versión nueva no arrancó bien."
    detener >/dev/null
    volver_atras arrancar "la versión nueva no arrancó (mira labcron.log)" con_base
    return 1
  fi
  # Primero se quita la marca: si algo corta la limpieza, el próximo iniciar no vuelve atrás una versión que ya funcionó.
  rm -f "$RESPALDO/.completo"
  recibo correcta
  rm -rf "$RESPALDO"
}

actualizar() {
  date +%s > "$CANDADO" 2>/dev/null
  local r=0
  CANDADO_PROPIO=1 actualizar_router || r=$?
  rm -f "$CANDADO"
  return $r
}

lista() {
  [ -z "$KEY" ] && { echo "Sin clave unificada"; return 1; }
  if ! vivo; then
    echo "Clave guardada; router apagado"
    return 2
  fi
  local modelos n
  modelos=$(curl -fsS -m 10 -H "Authorization: Bearer $KEY" "$URL/v1/models?available=true" 2>/dev/null)
  if [ -z "$modelos" ]; then
    echo "El router rechaza la clave guardada"
    return 3
  fi
  n=$(printf '%s' "$modelos" | node_cualquiera -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{try{console.log((JSON.parse(s).data||[]).filter(m=>!/^(auto|fusion)/.test(m.id)).length)}catch{console.log(0)}})')
  n=${n:-0}
  if [ "$n" -gt 0 ]; then
    echo "Clave lista: $n modelos"
    return 0
  else
    echo "Clave válida pero sin keys de proveedores"
    return 4
  fi
}

estado() {
  local falta=0 api=0 oc modelos n
  ok() { echo "  ✔ $*"; }
  no() { echo "  ✘ $*"; falta=1; }
  echo "Labcron LLM ($URL)"
  [ -f "$DIR/server/dist/index.js" ] && ok "router instalado en $DIR" || no "router no instalado: bash $DIR_SCRIPTS/labcron-llm.sh instalar"
  command -v opencode >/dev/null && ok "OpenCode instalado" || no "OpenCode no está instalado: npm i -g opencode-ai"
  oc=$(ls "$HOME/.config/opencode/opencode.jsonc" "$HOME/.config/opencode/opencode.json" 2>/dev/null | head -1)
  if grep -qs '"labcron"' "$HOME/.config/opencode/opencode.jsonc" "$HOME/.config/opencode/opencode.json" 2>/dev/null; then ok "proveedor labcron en OpenCode"
  else no "OpenCode sin proveedor labcron: bash $DIR_SCRIPTS/labcron-llm.sh configurar"; fi
  vivo && ok "router responde" || no "router apagado: bash $DIR_SCRIPTS/labcron-llm.sh iniciar"
  if vivo; then
    panel_ok && ok "panel carga ($URL)" || no "el panel no carga (pantalla en blanco): bash $DIR_SCRIPTS/labcron-llm.sh actualizar"
  fi
  if [ -z "$KEY" ]; then
    no "sin clave unificada: bash $DIR_SCRIPTS/labcron-llm.sh panel y luego: labcron-llm.sh clave <clave>"
  elif vivo; then
    modelos=$(curl -fsS -m 10 -H "Authorization: Bearer $KEY" "$URL/v1/models?available=true" 2>/dev/null)
    if [ -n "$modelos" ]; then
      n=$(printf '%s' "$modelos" | node_cualquiera -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{try{console.log((JSON.parse(s).data||[]).filter(m=>!/^(auto|fusion)/.test(m.id)).length)}catch{console.log(0)}})')
      if [ "${n:-0}" -gt 0 ]; then ok "clave válida · $n modelos listos"; api=1
      else no "clave válida pero 0 modelos listos: agrega keys de proveedores en el panel (Keys)"; fi
    else no "el router rechaza la clave guardada: vuelve a copiarla con labcron-llm.sh clave <clave>"; fi
  fi
  if [ "${1:-}" = prueba ] && [ $api = 1 ]; then
    echo "Prueba con $MODELO..."
    local r t quien
    r=$(curl -sS -m 120 -D - -H "Authorization: Bearer $KEY" -H "Content-Type: application/json" \
      -d "{\"model\":\"$MODELO\",\"messages\":[{\"role\":\"user\",\"content\":\"Responde solo: OK\"}],\"max_tokens\":20}" \
      "$URL/v1/chat/completions" 2>&1)
    quien=$(printf '%s' "$r" | grep -i '^x-.*\(model\|provider\|platform\)' | tr -d '\r' | head -3)
    t=$(printf '%s' "$r" | sed -n '/^{/,$p' | node_cualquiera -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{try{const j=JSON.parse(s);console.log(j.choices?.[0]?.message?.content ?? JSON.stringify(j.error||j).slice(0,300))}catch{console.log(s.slice(0,300))}})')
    echo "  respuesta: $t"; [ -n "$quien" ] && echo "$quien" | sed 's/^/  /'
    # La prueba solo pasa si el router contestó con texto (no un JSON de error).
    case $t in \{*|"") echo "  ✘ el router no pudo responder: agrega keys de más proveedores o prueba otro modo (LABCRON_MODELO)"; falta=1 ;; esac
  fi
  [ $falta = 0 ] && echo "Todo listo: lanzar.sh labcron <ID>  ·  consultar.sh labcron \"<pregunta>\"" \
    || echo "Guía completa: $DIR_SKILL/guias/labcron-llm.md"
  return $falta
}

# Las pruebas cargan las funciones sin ejecutar ningún comando.
[ -n "${LABCRON_LLM_SOLO_FUNCIONES:-}" ] && return 0

case "${1:-}" in
  lista) lista ;;
  instalar) if [ "${LABCRON_LLM_REPARAR:-}" = 1 ]; then reparar; else instalar; fi ;;
  reparar) reparar ;;
  desinstalar) desinstalar ;;
  iniciar) iniciar ;;
  detener) detener ;;
  panel) vivo || iniciar || exit 1
         panel_ok || echo "AVISO: el panel no carga bien; si ves la pantalla en blanco corre: bash $DIR_SCRIPTS/labcron-llm.sh actualizar"
         echo "Abriendo $URL"; abrir "$URL/?v=$(date +%s)" ;;
  clave) guardar_clave "${2:-}" ;;
  configurar) configurar ;;
  comando) instalar_comando ;;
  actualizar) actualizar ;;
  prueba) estado prueba ;;
  ""|estado) estado ;;
  *) sed -n '3,14p' "$0"; exit 2 ;;
esac
