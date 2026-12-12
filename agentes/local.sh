# OpenCode usa el modelo local (Strata o llama.cpp) de Labcron → Arranque › Modelo local.
# Strata toma la clave y el puerto del config personal o del último arranque (%LOCALAPPDATA%\Strata\launch).
# llama.cpp toma la clave de LLAMACPP_KEY o de ~/.labcron/motor-local/api-key.
# Con local/auto, llama.cpp prioriza el ID que Labcron guarda en ~/.labcron/motor-local/modelo-elegido.
# El archivo contiene una línea <org>/<repo>:<CUANT>.
BIN=$(command -v opencode)
MODELO_DEF=${LOCAL_MODELO:-local/auto}
ESCALA=${LOCAL_ESCALA:-local/auto}
INSTALAR="npm i -g opencode-ai. Luego enciende el modelo local (Strata o llama.cpp) en Labcron → Arranque › Modelo local"
LOGIN="sin login: usa la clave local de Strata o llama.cpp"
FUERTE="modelo local (Strata o llama.cpp) en tu GPU, sin cuota ni internet, para tareas chicas y pruebas"
VIGILAR_CUOTA=0
VIGILAR_MAX_MIN=${LOCAL_VIGILAR_MAX_MIN:-120}
VIGILAR_CIRCULO=${LOCAL_CIRCULO:-3}  # misma herramienta y entrada 3 veces = en círculo; 0 lo apaga
STRATA_AVANCE=""
LLAMACPP_AVANCE=""
MODELO_LOCAL=""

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

strata_modelo() {
  local catalogo
  [ -n "$key" ] || return 1
  catalogo=$(curl -fsS -m 3 -H "Authorization: Bearer $key" "$url/v1/models" 2>/dev/null) || return 1
  node -e 'try {
    const id = JSON.parse(require("fs").readFileSync(0, "utf8")).data?.[0]?.id;
    if (typeof id === "string" && id) console.log(id);
    else process.exitCode = 1;
  } catch { process.exitCode = 1; }' <<< "$catalogo"
}

llamacpp_conexion() {  # Completa url y key en la función que llama.
  local archivo="$HOME/.labcron/motor-local/api-key"
  url=${LLAMACPP_URL:-http://127.0.0.1:${LABCRON_MOTOR_LOCAL_PUERTO:-3011}}
  url=${url%/}; url=${url%/v1}
  key=${LLAMACPP_KEY:-}
  if [ -z "$key" ] && [ -r "$archivo" ]; then
    key=$(< "$archivo"); key=${key%$'\r'}
  fi
}

llamacpp_get() {  # <ruta> [opciones de curl]
  curl -q -fsS -m 3 -H "${key:+Authorization: Bearer $key}" "$url/$1" "${@:2}" 2>/dev/null
}

llamacpp_modelos() {  # <local/auto|llamacpp/id|listar>
  local catalogo
  catalogo=$(llamacpp_get models) || return 1
  node -e '
    try {
      const fs = require("fs");
      const [pedido, archivo] = process.argv.slice(1);
      const {data} = JSON.parse(fs.readFileSync(0, "utf8"));
      const modelos = data.filter(m => typeof m?.id === "string" && m.id && m.status?.value !== "downloading");
      const instalados = modelos.filter(m => m.status?.value !== "incomplete");
      const cargado = instalados.find(m => m.status?.value === "loaded");
      if (pedido === "listar") {
        for (const m of instalados) console.log(`llamacpp/${m.id}`);
        console.log(cargado ? `Encendido ahora: llama.cpp · llamacpp/${cargado.id}` : "Encendido ahora: llama.cpp (sin modelo cargado)");
      } else if (pedido === "local/auto") {
        let elegido = "";
        try { elegido = fs.readFileSync(archivo, "utf8").replace(/\r/g, "").trim(); } catch {}
        const modelo = instalados.find(m => m.id === elegido) ?? cargado ?? instalados[0];
        if (modelo) console.log(modelo.id);
      } else {
        const modelo = modelos.find(m => `llamacpp/${m.id}` === pedido);
        if (modelo) console.log(modelo.id);
      }
    } catch { process.exitCode = 1; }' "$1" "$HOME/.labcron/motor-local/modelo-elegido" <<< "$catalogo"
}

llamacpp_contexto() {  # <id>
  local respuesta contexto
  if respuesta=$(llamacpp_get props -G --data-urlencode "model=$1") && contexto=$(node -e '
    try {
      const n = JSON.parse(require("fs").readFileSync(0, "utf8")).default_generation_settings?.n_ctx;
      if (Number.isSafeInteger(n) && n > 0) console.log(n);
      else process.exitCode = 1;
    } catch { process.exitCode = 1; }' <<< "$respuesta"); then
    printf '%s\n' "$contexto"
    return 0
  fi
  respuesta=$(llamacpp_get models) || return 1
  node -e '
    try {
      const {data} = JSON.parse(require("fs").readFileSync(0, "utf8"));
      const args = data.find(m => m?.id === process.argv[1])?.status?.args;
      if (!Array.isArray(args)) process.exit(1);
      const i = args.findIndex(arg => arg === "--ctx-size" || arg === "-c");
      const valor = i >= 0 ? args[i + 1] : undefined;
      const n = typeof valor === "string" && /^\d+$/.test(valor) ? Number(valor) : NaN;
      if (Number.isSafeInteger(n) && n > 0) console.log(n);
      else process.exitCode = 1;
    } catch { process.exitCode = 1; }' -- "$1" <<< "$respuesta"
}

strata_vivo() {  # Con url y key del vigilante.
  local metricas anterior=$STRATA_AVANCE
  STRATA_AVANCE=""
  if [ -n "$key" ] && metricas=$(curl -fsS -m 5 -H "Authorization: Bearer $key" "$url/metrics" 2>/dev/null); then
    STRATA_AVANCE=$(node -e '
      try {
        const {state, prompt_read, generated, elapsed_s} = JSON.parse(require("fs").readFileSync(0, "utf8")).live;
        // Mientras piensa, Strata deja prompt_read en null (solo cuenta generated): un campo vacío no es inactividad.
        const avance = [prompt_read, generated, elapsed_s].map(v => Number.isFinite(v) ? v : null);
        if (typeof state === "string" && state && state !== "idle" && avance.some(v => v !== null))
          console.log(JSON.stringify(avance));
      } catch {}' <<< "$metricas") || return 1
  fi
  [ -n "$STRATA_AVANCE" ] && [ "$STRATA_AVANCE" != "$anterior" ]
}

llamacpp_vivo() {  # Con url y key del vigilante.
  local modelo=$1 slots avance anterior=$LLAMACPP_AVANCE
  slots=$(llamacpp_get slots -G --data-urlencode "model=$modelo" --data-urlencode autoload=false) || return 1
  avance=$(node -e '
    try {
      const slots = JSON.parse(require("fs").readFileSync(0, "utf8"));
      const avance = slots.flatMap(s => {
        if (s?.is_processing !== true) return [];
        const generados = Array.isArray(s.next_token)
          ? s.next_token.find(p => Array.isArray(p) && p[0] === "n_decoded")?.[1] : s.next_token?.n_decoded;
        const tokens = [s.n_prompt_tokens_processed, generados].map(n => Number.isSafeInteger(n) && n > 0 ? n : 0);
        return tokens.some(Boolean) ? [[s.id, s.id_task, ...tokens]] : [];
      });
      if (avance.length) console.log(JSON.stringify([process.argv[1], avance]));
    } catch { process.exitCode = 1; }' "$modelo" <<< "$slots") || return 1
  LLAMACPP_AVANCE=$avance
  [ -n "$LLAMACPP_AVANCE" ] && [ "$LLAMACPP_AVANCE" != "$anterior" ]
}

agente_vivo() {
  # El lanzamiento corre en segundo plano. El vigilante usa el pedido del orquestador.
  local pedido=${MODELO_LOCAL:-${MODELO:-$MODELO_DEF}} url key servido
  case $pedido in
    strata/*) strata_conexion; strata_vivo; return $? ;;
    local/auto)
      strata_conexion
      if strata_modelo >/dev/null; then strata_vivo; return $?; fi
      llamacpp_conexion
      servido=$(llamacpp_modelos local/auto) || return 1 ;;
    llamacpp/*) llamacpp_conexion; servido=${pedido#llamacpp/} ;;
    *) return 1 ;;
  esac
  [ -n "$servido" ] && llamacpp_vivo "$servido"
}

# Resuelve motor y modelo y prepara el proveedor de OpenCode.
local_listo() {  # <modelo pedido>
  local pedido=${1:-$MODELO_DEF} url key servido="" motor=strata contexto=""
  local contexto_min=${LOCAL_CONTEXTO_MIN:-32768}
  MODELO_LOCAL=""
  case $pedido in
    local/auto|strata/*)
      strata_conexion
      servido=$(strata_modelo) || servido=""
      if [[ "$pedido" = strata/* ]]; then
        [ -n "$servido" ] || { echo "Strata no responde o falta su clave. Enciéndelo en Labcron → Arranque › Modelo local."; return 7; }
        if [ "$pedido" != strata/auto ] && [ "$pedido" != "strata/$servido" ]; then
          echo "Strata tiene encendido strata/$servido. Elige $pedido en Labcron → Arranque › Modelo local o usa strata/auto."
          return 7
        fi
      fi ;;
    llamacpp/*) ;;
    *) echo "Modelo local inválido. Usa local/auto, strata/<paquete> o llamacpp/<org>/<repo>:<CUANT>."; return 7 ;;
  esac
  if [ -n "$servido" ]; then
    export STRATA_KEY=$key STRATA_BASE_URL="$url/v1"
    # Contexto que sirve Strata (para fijar el tope de salida sin achicar la ventana).
    contexto=$(curl -fsS -m 3 "$url/health" 2>/dev/null | node -e 'try { const n = JSON.parse(require("fs").readFileSync(0, "utf8")).max_context; if (Number.isSafeInteger(n) && n > 0) console.log(n); } catch {}') || contexto=""
  else
    motor=llamacpp
    llamacpp_conexion
    if ! llamacpp_get health >/dev/null; then
      if [ "$pedido" = local/auto ]; then
        echo "Enciende Strata o llama.cpp en Labcron → Arranque › Modelo local."
      else
        echo "llama.cpp no responde. Enciéndelo en Labcron → Arranque › Modelo local."
      fi
      return 7
    fi
    if ! servido=$(llamacpp_modelos "$pedido"); then
      echo "No pude listar los modelos de llama.cpp. Revisa el motor y su clave en Labcron → Arranque › Modelo local."
      return 7
    fi
    [ -n "$servido" ] || { echo "llama.cpp no tiene un modelo disponible para $pedido. Instálalo en Labcron → Arranque › Modelo local."; return 7; }
    if ! contexto=$(llamacpp_contexto "$servido"); then
      echo "No pude leer el contexto de llama.cpp para $servido. Revisa Labcron → Modelos Locales › llama.cpp."
      return 7
    fi
    [ "$contexto_min" -ge 0 ] 2>/dev/null || contexto_min=32768
    if [ "$contexto" -lt "$contexto_min" ]; then
      echo "llama.cpp tiene $contexto tokens de contexto; el agente local necesita al menos $contexto_min. Súbelo en Labcron → Modelos Locales › llama.cpp › Contexto." >&2
      return 7
    fi
    export LLAMACPP_KEY=$key LLAMACPP_BASE_URL="$url/v1"
  fi
  # Sin MCP por defecto para ahorrar contexto. LOCAL_MCP=1 conserva sus herramientas.
  OPENCODE_CONFIG_CONTENT=$(node -e '
    const [motor, modelo, esfuerzo, mcp, contexto, salidaMax] = process.argv.slice(1);
    const opciones = { reasoningEffort: esfuerzo };
    const proveedor = { models: { [modelo]: { options: opciones } } };
    if (motor === "strata") {
      // Muestreo recomendado para Qwen4-35B-A3B en Strata.
      Object.assign(opciones, esfuerzo === "off"
        ? { temperature: 0.7, top_p: 0.8, top_k: 20, presence_penalty: 1.5 }
        : { temperature: 1.0, top_p: 0.95, top_k: 20, presence_penalty: 0 });
      // Strata deja pensar hasta el 75 % de max_tokens (24 000 de 32 000: unos 15 min a 28 t/s en una tarjeta de 8 GB).
      // Un tope de salida chico acota el razonamiento de cada paso. LOCAL_SALIDA_MAX=0 lo quita.
      const salida = Number(salidaMax), context = Number(contexto) || 131072;
      if (Number.isSafeInteger(salida) && salida > 0) proveedor.models[modelo].limit = { context, output: salida };
    } else {
      const context = Number(contexto);
      proveedor.npm = "@ai-sdk/openai-compatible";
      proveedor.name = "llama.cpp (local)";
      proveedor.options = { baseURL: "{env:LLAMACPP_BASE_URL}", apiKey: "{env:LLAMACPP_KEY}" };
      // Reserva para la respuesta la misma proporción de contexto que usa Strata.
      Object.assign(proveedor.models[modelo], { name: modelo, tool_call: true,
        limit: { context, output: Math.max(1, Math.floor(context / 4)) } });
    }
    const c = { provider: { [motor]: proveedor } };
    if (mcp !== "1") c.mcp = Object.fromEntries(["playwright", "markitdown", "context7", "chrome-devtools"].map(n => [n, { enabled: false }]));
    console.log(JSON.stringify(c));' "$motor" "$servido" "${LOCAL_RAZONAMIENTO:-low}" "${LOCAL_MCP:-0}" "$contexto" "${LOCAL_SALIDA_MAX:-12000}") || return 7
  MODELO_LOCAL="$motor/$servido"
  export OPENCODE_CONFIG_CONTENT
}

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
  local url key servido
  echo "local/auto (el motor encendido)"
  echo "strata/auto (el paquete encendido)  strata/qwen4-35b-a3b-compact  strata/qwen4-35b-a3b-balanced  strata/qwen4-35b-a3b-ultra"
  strata_conexion
  if servido=$(strata_modelo); then echo "Encendido ahora: Strata · strata/$servido"; fi
  llamacpp_conexion
  if llamacpp_get health >/dev/null; then
    if llamacpp_modelos listar; then return 0; fi
    echo "llama.cpp está encendido. Revisa el motor y su clave en Labcron → Arranque › Modelo local para listar sus modelos."
    return 7
  fi
  [ -n "$servido" ] && return 0
  echo "Enciende Strata o llama.cpp en Labcron → Arranque › Modelo local."
  return 7
}
