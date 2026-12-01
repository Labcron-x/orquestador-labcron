#!/usr/bin/env bash
# Abre Claude Code usando el router Labcron LLM en vez de los tokens de tu cuenta de Claude.
# Uso: claude-labcron [argumentos de claude]      (p. ej. --continue, --resume <id>, -p "pregunta")
#  · Con suscripción Pro/Max: cuando llegues al límite, en la carpeta del proyecto corre
#      claude-labcron --continue
#    y sigues la MISMA conversación con los modelos gratis del router.
#  · Con API key de Anthropic: si en el panel activaste "Claude primero" (cadena claude-primero), se usa
#    sola: Claude mientras haya saldo y los gratis cuando se acaba, sin cambiar de comando.
set -u
DIR_SCRIPTS=$(cd "$(dirname "$(readlink -f "$0" 2>/dev/null || echo "$0")")" && pwd)
source "$DIR_SCRIPTS/comun.sh" ""
URL=${LABCRON_URL:-http://localhost:3001}; URL=${URL%/}
KEY=${LABCRON_KEY:-${FREELLMAPI_KEY:-}}
command -v claude >/dev/null || { echo "Falta Claude Code (claude). Instálalo y vuelve a intentar."; exit 2; }
[ -n "$KEY" ] || { echo "Falta tu clave de Labcron: bash $DIR_SCRIPTS/labcron-llm.sh clave <clave>"; exit 2; }
# Arranca el router si está apagado.
[ "$(curl -s -m 5 -o /dev/null -w '%{http_code}' "$URL/v1/models" 2>/dev/null)" != 000 ] || bash "$DIR_SCRIPTS/labcron-llm.sh" iniciar >&2 || exit 1

export ANTHROPIC_BASE_URL="$URL" ANTHROPIC_AUTH_TOKEN="$KEY"
unset ANTHROPIC_API_KEY
# El router no reenvía los controles del modo auto que hace el servidor de Anthropic: Claude Code usa los suyos
# y no muestra el aviso de facturación del clasificador (se puede quitar si el router los reenvía algún día).
export CLAUDE_CODE_AUTO_MODE_SERVER=0
# Cadena "Claude primero" (modo API key): usarla si existe en el router.
if [ -z "${ANTHROPIC_MODEL:-}" ] && curl -fsS -m 8 -H "Authorization: Bearer $KEY" "$URL/v1/models" 2>/dev/null | grep -q '"auto:claude-primero"'; then
  export ANTHROPIC_MODEL="auto:claude-primero" ANTHROPIC_SMALL_FAST_MODEL="auto:claude-primero"
  echo "Labcron: Claude primero y modelos gratis de respaldo (auto:claude-primero)." >&2
else
  echo "Labcron: usando los modelos gratis del router ($URL)." >&2
fi
exec claude "$@"
