# Labcron LLM (labcron-llmapi): router local OpenAI-compatible que junta los niveles gratis de decenas de
# proveedores (Groq, Cerebras, Google AI Studio, OpenRouter, Mistral, NVIDIA...) y salta al siguiente cuando
# uno da 429/5xx. Repo: https://github.com/Labcron-x/labcron-llmapi (basado en FreeLLMAPI, MIT).
# Se maneja con OpenCode usando el proveedor "labcron" (lo agrega configurar-agentes.js).
# Instalar, arrancar, estado y prueba: bash ~/.claude/skills/orquestar-agentes/scripts/labcron-llm.sh
BIN=$(command -v opencode)
MODELO_DEF=${LABCRON_MODELO:-labcron/auto:balanced}
ESCALA=${LABCRON_ESCALA:-"labcron/auto:balanced labcron/auto:reliable labcron/auto:fast labcron/auto:smart"}
INSTALAR="bash ~/.claude/skills/orquestar-agentes/scripts/labcron-llm.sh instalar   (instala OpenCode, el router y lo deja configurado)"
LOGIN="abre el panel (bash ~/.claude/skills/orquestar-agentes/scripts/labcron-llm.sh panel), agrega keys gratis de proveedores y guarda la clave unificada con: labcron-llm.sh clave <clave>"
FUERTE="respaldo sin cuota propia: rota entre decenas de proveedores gratis; código, pruebas, docs y consultas cuando agy, gemini-cli u opencode se quedan sin cuota"

LABCRON_URL=${LABCRON_URL:-${FREELLM_URL:-http://localhost:3001}}
LABCRON_KEY=${LABCRON_KEY:-${FREELLMAPI_KEY:-}}

# Antes de lanzar: arranca el router si está apagado y comprueba la clave, así no se gasta un intento.
labcron_listo() {
  [ -n "$LABCRON_KEY" ] || { echo "LABCRON_KEY vacía. Guárdala con: bash ~/.claude/skills/orquestar-agentes/scripts/labcron-llm.sh clave <clave-del-panel>"; return 7; }
  local s="$HOME/.claude/skills/orquestar-agentes/scripts/labcron-llm.sh"
  [ -n "${DIR_SKILL:-}" ] && s="$DIR_SKILL/scripts/labcron-llm.sh"
  [ "$(curl -s -m 5 -o /dev/null -w '%{http_code}' "$LABCRON_URL/v1/models" 2>/dev/null)" != 000 ] \
    || bash "$s" iniciar >&2 || return 7
  curl -fsS -m 8 -o /dev/null -H "Authorization: Bearer $LABCRON_KEY" "$LABCRON_URL/v1/models?available=true" 2>/dev/null \
    || { echo "Labcron LLM no acepta la clave en $LABCRON_URL. Revisa: bash $s"; return 7; }
}

# OpenCode lee la clave de {env:LABCRON_KEY} (el config personal no exporta variables).
agente_lanzar() {
  labcron_listo || return $?
  local tipo=build flags=()
  local mod=(-m "$2"); [[ $2 == *@* ]] && mod=(-m "${2%@*}" --variant "${2##*@}")
  if [ "${MODO:-escritura}" = lectura ]; then tipo=plan; else read -r -a flags <<< "${OPENCODE_FLAGS:-}"; fi
  LABCRON_KEY=$LABCRON_KEY opencode run "${flags[@]}" --agent "$tipo" "${mod[@]}" --format json "$1" < /dev/null
}
agente_reintentar() {
  labcron_listo || return $?
  local tipo=build flags=()
  local mod=(-m "$2"); [[ $2 == *@* ]] && mod=(-m "${2%@*}" --variant "${2##*@}")
  if [ "${MODO:-escritura}" = lectura ]; then tipo=plan; else read -r -a flags <<< "${OPENCODE_FLAGS:-}"; fi
  LABCRON_KEY=$LABCRON_KEY opencode run "${flags[@]}" --agent "$tipo" "${mod[@]}" ${3:+-s "$3"} --format json "$1" < /dev/null
}
agente_modelos() {
  labcron_listo || return $?
  echo "Rutas del router: labcron/auto  labcron/auto:fast  labcron/auto:balanced  labcron/auto:smart  labcron/auto:reliable  labcron/auto:coding"
  echo "Modelos listos ahora (para fijar uno, agrégalo a OpenCode como labcron/<id>):"
  curl -fsS -m 15 -H "Authorization: Bearer $LABCRON_KEY" "$LABCRON_URL/v1/models?available=true" \
    | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{try{for(const m of JSON.parse(s).data||[])console.log("  "+m.id)}catch{console.log("  (respuesta no JSON)")}})'
}
