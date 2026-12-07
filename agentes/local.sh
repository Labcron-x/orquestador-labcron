# Modelo local de Strata (Qwen4-35B-A3B en la GPU de esta PC), directo y SIN el enrutado de Labcron LLM.
# Strata lo instala y enciende Labcron (panel → Modelos locales). Se maneja con OpenCode usando el proveedor
# "strata" (lo agrega configurar-agentes.js). Sin cuota ni internet, pero lento (~10 t/s) y de a una petición.
# Clave y puerto: STRATA_KEY / STRATA_URL del config personal; si faltan, los del último arranque de Strata
# (%LOCALAPPDATA%\Strata\launch\*.json). strata/auto = el paquete que Strata tenga encendido.
BIN=$(command -v opencode)
MODELO_DEF=${LOCAL_MODELO:-strata/auto}
ESCALA=${LOCAL_ESCALA:-"strata/auto"}
INSTALAR="npm i -g opencode-ai; luego en el panel de Labcron: Modelos locales → Strata → instalar y encender"
LOGIN="no pide login: la clave la toma de Strata (o de STRATA_KEY en el config personal)"
FUERTE="modelo local en tu GPU (Strata), sin router, cuota ni internet; lento y de a una tarea: cosas chicas y pruebas"
VIGILAR_CUOTA=0
VIGILAR_MAX_MIN=${LOCAL_VIGILAR_MAX_MIN:-120}
STRATA_AVANCE=""

# Lee port y api_key del arranque más reciente de Strata (sin imprimir la clave).
strata_arranque() {  # <campo>
  local dir="${LOCALAPPDATA:-$HOME/AppData/Local}/Strata/launch"
  [ -d "$dir" ] || return 1
  node -e '
    const fs = require("fs"), path = require("path");
    const [dir, campo] = process.argv.slice(1);
    const archivos = fs.readdirSync(dir).filter(f => f.endsWith(".json") && !f.endsWith(".choices.json"))
      .map(f => path.join(dir, f)).sort((a, b) => fs.statSync(b).mtimeMs - fs.statSync(a).mtimeMs);
    for (const f of archivos) {
      try { const j = JSON.parse(fs.readFileSync(f, "utf8")); if (j.api_key && j.port) { console.log(j[campo]); process.exit(0); } } catch {}
    }
    process.exit(1);' "$dir" "$1" 2>/dev/null
}

strata_conexion() {  # Completa url y key en la función que llama.
  url=${STRATA_URL:-}; [ -n "$url" ] || url="http://127.0.0.1:$(strata_arranque port || echo 3012)"
  url=${url%/}; url=${url%/v1}
  key=${STRATA_KEY:-}; [ -n "$key" ] || key=$(strata_arranque api_key) || key=""
}

agente_vivo() {
  local url key metricas anterior=$STRATA_AVANCE
  STRATA_AVANCE=""
  strata_conexion
  if [ -n "$key" ] && metricas=$(curl -fsS -m 5 -H "Authorization: Bearer $key" "$url/metrics" 2>/dev/null); then
    STRATA_AVANCE=$(node -e '
      try {
        const {state, prompt_read, generated, elapsed_s} = JSON.parse(require("fs").readFileSync(0, "utf8")).live;
        const avance = [prompt_read, generated, elapsed_s];
        if (typeof state === "string" && state && state !== "idle" && avance.every(Number.isFinite))
          console.log(JSON.stringify(avance));
      } catch {}' <<< "$metricas") || return 1
  fi
  [ -n "$STRATA_AVANCE" ] && [ "$STRATA_AVANCE" != "$anterior" ]
}

# Antes de lanzar: Strata encendido, clave aceptada y el modelo pedido es el que está cargado.
# Deja listo MODELO_LOCAL (strata/<id>) para OpenCode.
local_listo() {  # <modelo pedido>
  local url key servido
  strata_conexion
  [ -n "$key" ] || { echo "No encuentro la clave de Strata. ¿Lo encendiste alguna vez desde Labcron → Modelos locales? (o pon STRATA_KEY en el config personal)"; return 7; }
  servido=$(curl -fsS -m 8 -H "Authorization: Bearer $key" "$url/v1/models" 2>/dev/null \
    | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{try{const m=(JSON.parse(s).data||[])[0];if(m&&m.id)console.log(m.id)}catch{}})')
  [ -n "$servido" ] || { echo "Strata no responde en $url (o rechaza la clave). Enciéndelo en Labcron → Modelos locales."; return 7; }
  local pedido=${1:-strata/auto}; pedido=${pedido#strata/}
  if [ "$pedido" != auto ] && [ "$pedido" != "$servido" ]; then
    echo "Strata tiene encendido $servido, no $pedido. Cambia el paquete en Labcron → Modelos locales o usa strata/auto."; return 7
  fi
  export STRATA_KEY=$key STRATA_BASE_URL="$url/v1"
  MODELO_LOCAL="strata/$servido"
  # Sin MCP: sus herramientas suman ~15k tokens que Strata relee a ~80 t/s (≈3 min más por llamada). LOCAL_MCP=1 los deja.
  # Con low, un paso chico medido tardó 5 min. Con high, el modelo llegó a pensar miles de tokens.
  # LOCAL_RAZONAMIENTO=off|low|high|xhigh (por defecto low) viaja como reasoning_effort en cada llamada.
  OPENCODE_CONFIG_CONTENT=$(node -e '
    const [modelo, esfuerzo, mcp] = process.argv.slice(1);
    // Muestreo que recomienda la ficha de Qwen4-35B-A3B en Strata, sin y con razonamiento.
    const muestreo = esfuerzo === "off"
      ? { temperature: 0.7, top_p: 0.8, top_k: 20, presence_penalty: 1.5 }
      : { temperature: 1.0, top_p: 0.95, top_k: 20, presence_penalty: 0 };
    const c = { provider: { strata: { models: { [modelo]: { options: { reasoningEffort: esfuerzo, ...muestreo } } } } } };
    if (mcp !== "1") c.mcp = Object.fromEntries(["playwright", "markitdown", "context7", "chrome-devtools"].map(n => [n, { enabled: false }]));
    console.log(JSON.stringify(c));' "$servido" "${LOCAL_RAZONAMIENTO:-low}" "${LOCAL_MCP:-0}") || return 7
  export OPENCODE_CONFIG_CONTENT
}

# OpenCode lee {env:STRATA_KEY} y {env:STRATA_BASE_URL} (el config personal no exporta variables).
agente_lanzar() {
  local_listo "$2" || return $?
  local tipo=build flags=()
  if [ "${MODO:-escritura}" = lectura ]; then tipo=plan; else read -r -a flags <<< "${OPENCODE_FLAGS:-}"; fi
  opencode run "${flags[@]}" --agent "$tipo" -m "$MODELO_LOCAL" --format json "$1" < /dev/null
}
agente_reintentar() {
  local_listo "$2" || return $?
  local tipo=build flags=()
  if [ "${MODO:-escritura}" = lectura ]; then tipo=plan; else read -r -a flags <<< "${OPENCODE_FLAGS:-}"; fi
  opencode run "${flags[@]}" --agent "$tipo" -m "$MODELO_LOCAL" ${3:+-s "$3"} --format json "$1" < /dev/null
}
agente_modelos() {
  echo "strata/auto (el paquete encendido)  strata/qwen4-35b-a3b-compact  strata/qwen4-35b-a3b-balanced  strata/qwen4-35b-a3b-ultra"
  local_listo strata/auto && echo "Encendido ahora: $MODELO_LOCAL"
}
