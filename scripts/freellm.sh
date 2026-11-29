#!/usr/bin/env bash
# FreeLLMAPI para el orquestador: estado, guía de instalación y prueba.
# Uso: freellm.sh            estado (servidor, clave, OpenCode, modelos listos) y qué falta
#      freellm.sh prueba     además, una llamada real a /v1/chat/completions con el modelo por defecto
#      freellm.sh configurar agrega el proveedor "freellmapi" a OpenCode (lo hace también actualizar.sh)
set -u
source "$(dirname "$0")/comun.sh" ""
URL=${FREELLM_URL:-http://localhost:3001}
MODELO=${FREELLM_MODELO:-freellmapi/auto:smart}; MODELO=${MODELO#freellmapi/}
falta=0; api=0
ok() { echo "  ✔ $*"; }
no() { echo "  ✘ $*"; falta=1; }

if [ "${1:-}" = configurar ]; then
  FREELLM_URL=$URL node "$DIR_SCRIPTS/configurar-agentes.js" "$DIR_SKILL"; exit $?
fi

echo "FreeLLMAPI ($URL)"
command -v opencode >/dev/null && ok "OpenCode instalado" || no "OpenCode no está instalado: npm i -g opencode-ai"

oc=$(ls "$HOME/.config/opencode/opencode.jsonc" "$HOME/.config/opencode/opencode.json" 2>/dev/null | head -1)
if [ -n "$oc" ] && grep -q '"freellmapi"' "$oc"; then ok "proveedor freellmapi en $oc"
else no "OpenCode sin proveedor freellmapi: bash $DIR_SCRIPTS/freellm.sh configurar"; fi

if curl -fsS -m 5 -o /dev/null "$URL" 2>/dev/null; then ok "servidor responde"
else no "el servidor no responde en $URL (abre la app FreeLLMAPI o el contenedor)"; fi

if [ -z "${FREELLMAPI_KEY:-}" ]; then
  no "FREELLMAPI_KEY vacía en ${CONFIG}"
else
  modelos=$(curl -fsS -m 10 -H "Authorization: Bearer $FREELLMAPI_KEY" "$URL/v1/models?available=true" 2>/dev/null)
  if [ -n "$modelos" ]; then
    n=$(printf '%s' "$modelos" | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{try{console.log((JSON.parse(s).data||[]).filter(m=>!/^(auto|fusion)/.test(m.id)).length)}catch{console.log(0)}})')
    if [ "$n" -gt 0 ]; then ok "clave válida · $n modelos listos"; api=1
    else no "clave válida pero 0 modelos listos: agrega keys de proveedores en el panel ($URL → Keys)"; fi
  else
    no "la clave unificada no funciona (401) o el servidor falló"
  fi
fi

if [ "${1:-}" = prueba ] && [ $api = 1 ]; then
  echo "Prueba con $MODELO..."
  r=$(curl -sS -m 120 -H "Authorization: Bearer $FREELLMAPI_KEY" -H "Content-Type: application/json" \
    -d "{\"model\":\"$MODELO\",\"messages\":[{\"role\":\"user\",\"content\":\"Responde solo: OK\"}],\"max_tokens\":20}" \
    -D - "$URL/v1/chat/completions" 2>&1)
  quien=$(printf '%s' "$r" | grep -i '^x-.*\(model\|provider\|platform\)' | tr -d '\r' | head -3)
  texto=$(printf '%s' "$r" | sed -n '/^{/,$p' | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{try{const j=JSON.parse(s);console.log(j.choices?.[0]?.message?.content ?? JSON.stringify(j.error||j).slice(0,300))}catch{console.log(s.slice(0,300))}})')
  echo "  respuesta: $texto"; [ -n "$quien" ] && echo "$quien" | sed 's/^/  /'
fi

if [ $falta = 1 ]; then cat <<EOF

Para dejarlo listo (una vez):
 1. Instala FreeLLMAPI. En Windows: la app de Microsoft Store (busca "FreeLLMAPI", id 9PBN6G8K2B7F),
    o el .exe de https://github.com/tashfeenahmed/freellmapi/releases/latest. Con Docker:
    curl -fsSL https://freellmapi.co/install.sh | bash   (lee el script antes)
 2. Abre $URL, crea tu cuenta local y en Keys agrega keys GRATIS de proveedores. Las más útiles para código:
    Groq (console.groq.com), Cerebras (cloud.cerebras.ai), Google AI Studio (aistudio.google.com/apikey),
    OpenRouter (openrouter.ai/keys), Mistral (console.mistral.ai), NVIDIA (build.nvidia.com).
    Cada key que agregas suma su cuota gratis al grupo; el router salta a otra cuando una se agota.
 3. Copia la clave unificada (freellmapi-...) del encabezado de Keys y ponla en ${CONFIG}:
      FREELLMAPI_KEY="freellmapi-..."
 4. npm i -g opencode-ai  y luego  bash $DIR_SCRIPTS/freellm.sh configurar
 5. Comprueba:  bash $DIR_SCRIPTS/freellm.sh prueba
Después úsalo como cualquier agente:  lanzar.sh freellm <ID>  ·  consultar.sh freellm "<pregunta>"
EOF
fi
exit $falta
