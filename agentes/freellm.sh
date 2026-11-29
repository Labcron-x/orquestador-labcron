# FreeLLMAPI: servidor local OpenAI-compatible que junta los niveles gratis de decenas de proveedores
# (Groq, Cerebras, Google AI Studio, OpenRouter, Mistral, NVIDIA, Cloudflare...) y salta al siguiente
# cuando uno da 429/5xx. https://github.com/tashfeenahmed/freellmapi (MIT)
# Se maneja con OpenCode usando el proveedor "freellmapi" (lo agrega configurar-agentes.js).
# Guía, estado y prueba: bash ~/.claude/skills/orquestar-agentes/scripts/freellm.sh
BIN=$(command -v opencode)
MODELO_DEF=${FREELLM_MODELO:-freellmapi/auto:smart}
ESCALA=${FREELLM_ESCALA:-"freellmapi/auto:fast freellmapi/auto:balanced freellmapi/auto:smart freellmapi/auto:reliable"}
INSTALAR="npm i -g opencode-ai · FreeLLMAPI: app de Microsoft Store (9PBN6G8K2B7F) o Docker; guía: bash ~/.claude/skills/orquestar-agentes/scripts/freellm.sh"
LOGIN="en el panel de FreeLLMAPI (http://localhost:3001) agrega keys gratis de proveedores y copia la clave unificada a FREELLMAPI_KEY en ~/.config/orquestar-agentes/config"
FUERTE="respaldo sin cuota propia: rota entre decenas de proveedores gratis; código, pruebas, docs y consultas cuando agy, gemini-cli u opencode se quedan sin cuota"

FREELLM_URL=${FREELLM_URL:-http://localhost:3001}

# Corta antes de lanzar si el servidor no responde o la clave no sirve: así no se gasta un intento.
freellm_listo() {
  [ -n "${FREELLMAPI_KEY:-}" ] || { echo "FREELLMAPI_KEY vacía: ponla en ~/.config/orquestar-agentes/config (bash ~/.claude/skills/orquestar-agentes/scripts/freellm.sh)"; return 7; }
  curl -fsS -m 8 -o /dev/null -H "Authorization: Bearer $FREELLMAPI_KEY" "$FREELLM_URL/v1/models?available=true" 2>/dev/null \
    || { echo "FreeLLMAPI no responde en $FREELLM_URL o la clave es inválida. Abre la app FreeLLMAPI y revisa: bash ~/.claude/skills/orquestar-agentes/scripts/freellm.sh"; return 7; }
}

# OpenCode lee la clave de {env:FREELLMAPI_KEY} (el config personal no exporta variables).
agente_lanzar() {
  freellm_listo || return $?
  FREELLMAPI_KEY=$FREELLMAPI_KEY opencode run ${OPENCODE_FLAGS:-} --agent build -m "$2" --format json "$1" < /dev/null
}
agente_reintentar() {
  freellm_listo || return $?
  FREELLMAPI_KEY=$FREELLMAPI_KEY opencode run ${OPENCODE_FLAGS:-} --agent build -m "$2" ${3:+-s "$3"} --format json "$1" < /dev/null
}
agente_modelos() {
  freellm_listo || return $?
  echo "Rutas del router: freellmapi/auto  freellmapi/auto:fast  freellmapi/auto:balanced  freellmapi/auto:smart  freellmapi/auto:reliable  freellmapi/auto:<perfil>"
  echo "Modelos listos ahora (fija uno con freellmapi/<id>; agrégalo antes a OpenCode si no es auto*):"
  curl -fsS -m 15 -H "Authorization: Bearer $FREELLMAPI_KEY" "$FREELLM_URL/v1/models?available=true" \
    | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{try{for(const m of JSON.parse(s).data||[])console.log("  "+m.id)}catch{console.log("  (respuesta no JSON)")}})'
}
