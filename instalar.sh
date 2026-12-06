#!/usr/bin/env bash
# Instala la skill orquestar-agentes para una persona del equipo. Se corre en su propia terminal (bash / Git Bash):
#
#   git clone <repo> ~/.claude/skills/orquestar-agentes
#   bash ~/.claude/skills/orquestar-agentes/instalar.sh [--agentes "agy opencode gemini-cli codex"] [--documentos] [--libreoffice]
#
# Hace: instala los CLI de agentes que falten; con --documentos, las librerías de Python y pandoc (~500 MB);
# con --libreoffice, además LibreOffice (~800 MB más: pasar a PDF y recalcular Excel). Luego
# configura en cada CLI los MCP (Playwright, Chrome DevTools, markitdown, Context7), las reglas deny y la skill de documentos,
# crea tu config personal e instala y arranca siempre el router Labcron LLM (obligatorio; si falla, termina con error). Respalda cada archivo que toca como *.bak-orq. Se puede correr varias veces.
set -u
DIR_SKILL=$(cd "$(dirname "$0")" && pwd)
AGENTES="opencode gemini-cli"
DOCUMENTOS=0
LIBREOFFICE=0
LABCRON_ERROR=0
while [ $# -gt 0 ]; do
  case $1 in
    --agentes) AGENTES=$2; shift 2 ;;
    --documentos) DOCUMENTOS=1; shift ;;
    --libreoffice) DOCUMENTOS=1; LIBREOFFICE=1; shift ;;
    --sin-programas) shift ;;  # antiguo: ahora los programas de documentos son opcionales por defecto
    --sin-labcron) echo "AVISO: --sin-labcron ya no existe; Labcron LLM es obligatorio"; shift ;;
    *) echo "Opción desconocida: $1"; exit 2 ;;
  esac
done
paso() { printf '\n\033[1m▸ %s\033[0m\n' "$1"; }
falta() { ! command -v "$1" >/dev/null 2>&1; }
programa() {  # <comando> <id winget> <paquete apt> <args brew...>
  local cmd=$1 id=$2 apt=$3; shift 3
  if command -v winget >/dev/null; then
    winget list --id "$id" -e >/dev/null 2>&1 || winget install --id "$id" -e --silent --accept-package-agreements --accept-source-agreements
  elif command -v brew >/dev/null; then
    if falta "$cmd"; then brew install "$@"; fi
  elif falta "$cmd"; then
    echo "Instala $apt con tu gestor de paquetes (p. ej. sudo apt install $apt)."
  fi
}

paso "Requisitos"
for c in git node npm; do falta $c && { echo "Falta $c: instálalo y vuelve a correr."; exit 2; }; done
echo "git, node y npm listos."
if [ $DOCUMENTOS = 1 ]; then
  PY=$(command -v python || command -v python3) || { echo "Falta Python 3: instálalo y vuelve a correr con --documentos."; exit 2; }
  echo "$("$PY" --version) listo para documentos."
fi

if [ "$(basename "$(dirname "$DIR_SKILL")")" != skills ]; then
  echo "AVISO: la skill debe quedar en ~/.claude/skills/orquestar-agentes (está en $DIR_SKILL)."
fi

paso "CLI de agentes: $AGENTES"
for a in $AGENTES; do
  case $a in
    opencode)   falta opencode && npm i -g opencode-ai ;;
    gemini-cli) falta gemini && npm i -g @google/gemini-cli ;;
    codex)      falta codex && npm i -g @openai/codex ;;
    labcron)    ;;  # se instala siempre en su propio paso (obligatorio)
    agy)        falta agy && falta agy.exe && echo "agy: instala Antigravity CLI desde la web de Google Antigravity (no va por npm)." ;;
    *) echo "No sé instalar '$a': agrega su adaptador en agentes/$a.sh." ;;
  esac
done

if [ $DOCUMENTOS = 1 ]; then
  paso "Librerías de documentos (Python)"
  "$PY" -m pip install -q pypdf pdfplumber reportlab python-docx openpyxl pandas python-pptx     "markitdown[all]" markitdown-mcp && echo "Listas."
  paso "pandoc"
  programa pandoc JohnMacFarlane.Pandoc pandoc pandoc
  if [ $LIBREOFFICE = 1 ]; then
    paso "LibreOffice (~800 MB)"
    programa soffice TheDocumentFoundation.LibreOffice libreoffice --cask libreoffice
  fi
fi

paso "Configurar los agentes (MCP, reglas deny, skill de documentos)"
if [ $DOCUMENTOS = 1 ]; then node "$DIR_SKILL/scripts/configurar-agentes.js" "$DIR_SKILL" --documentos
else node "$DIR_SKILL/scripts/configurar-agentes.js" "$DIR_SKILL"; fi

paso "MCP de Claude Code (usuario: todos los proyectos)"
if falta claude; then echo "Falta el CLI claude: instala Claude Code y vuelve a correr."
elif grep -qs '"chrome-devtools"' "$HOME/.claude.json"; then echo "chrome-devtools ya está."
else claude mcp add -s user chrome-devtools -- npx -y chrome-devtools-mcp@latest && echo "chrome-devtools agregado."; fi

paso "Config personal"
CONFIG=$HOME/.config/orquestar-agentes/config
if [ -f "$CONFIG" ]; then echo "Ya existe: $CONFIG"
else mkdir -p "$(dirname "$CONFIG")" && cp "$DIR_SKILL/config.ejemplo" "$CONFIG" && echo "Creada: $CONFIG (revisa la sección de permisos)"; fi
command -v setx >/dev/null && setx PYTHONUTF8 1 >/dev/null 2>&1

paso "Router Labcron LLM (obligatorio: decenas de proveedores gratis tras un solo endpoint)"
if bash "$DIR_SKILL/scripts/labcron-llm.sh" instalar; then LABCRON_OK=1
else
  LABCRON_ERROR=1
  echo "ERROR: el router no quedó listo. Reintenta con: bash $DIR_SKILL/scripts/labcron-llm.sh instalar"
fi

# La clave puede venir de una instalación anterior (config o entorno): si está lista no se vuelve a pedir.
CLAVE=1
if [ "$LABCRON_ERROR" = 0 ]; then bash "$DIR_SKILL/scripts/labcron-llm.sh" lista >/dev/null 2>&1; CLAVE=$?; fi

paso "Skills del equipo (skills/*)"
bash "$DIR_SKILL/scripts/instalar-skills.sh"

paso "Claude usa la skill en todo proyecto"
MD=$HOME/.claude/CLAUDE.md
LINEA="- Para cualquier tarea o consulta que se pueda delegar, usa la skill orquestar-agentes: Claude reparte el trabajo entre los agentes del CLI y valida; no implementa lo que un agente pueda hacer."
if grep -qs "orquestar-agentes" "$MD"; then echo "Ya está en $MD"
else mkdir -p "$(dirname "$MD")" && printf '\n%s\n' "$LINEA" >> "$MD" && echo "Agregado a $MD"; fi

paso "Estado"
bash "$DIR_SKILL/scripts/agentes.sh"
cat <<'EOF'

Falta solo iniciar sesión una vez en cada CLI que vayas a usar (en tu terminal):
  opencode auth login   (opcional: los modelos opencode/* gratis no lo piden)
  gemini                (en la carpeta que contiene tus repos: Login with Google + Trust parent folder)
  codex login           (cuenta de ChatGPT)
  agy                   (cuenta de Google)
Documentos opcionales: vuelve a correr instalar.sh con --documentos (Python + pandoc, ~500 MB) o --libreoffice
(lo mismo más LibreOffice, ~800 MB más, para pasar a PDF y recalcular fórmulas de Excel).
Después, en Claude Code: /orquestar-agentes <lo que quieras hacer>
EOF
if [ "${LABCRON_SIN_PANEL:-}" = 1 ]; then
  echo "El panel Labcron se abre al terminar el instalador: ahí completas cuenta, keys y clave."
elif [ "${LABCRON_OK:-0}" = 1 ] && [ "$CLAVE" = 0 ]; then
  echo
  echo "Labcron LLM ya tiene tu clave: no hace falta configurarla de nuevo."
elif [ "${LABCRON_OK:-0}" = 1 ] && [ "$CLAVE" = 4 ]; then
  echo
  echo "Labcron LLM: tu clave sirve, pero faltan keys de proveedores. Agrégalas en Keys, en el panel que se abre ahora."
  bash "$DIR_SKILL/scripts/labcron-llm.sh" panel >/dev/null 2>&1
elif [ "${LABCRON_OK:-0}" = 1 ]; then
  cat <<EOF

Router Labcron LLM corriendo en http://localhost:3001. Para activarlo (una vez):
  1. En el panel que se abre ahora: crea tu cuenta local y en Keys agrega keys gratis de proveedores.
  2. Copia la clave unificada (freellmapi-...) y guárdala:
       bash $DIR_SKILL/scripts/labcron-llm.sh clave <clave>
  3. Comprueba: bash $DIR_SKILL/scripts/labcron-llm.sh prueba
Guía: $DIR_SKILL/guias/labcron-llm.md
EOF
  bash "$DIR_SKILL/scripts/labcron-llm.sh" panel >/dev/null 2>&1
fi
if [ "$LABCRON_ERROR" = 1 ]; then exit 1; fi
