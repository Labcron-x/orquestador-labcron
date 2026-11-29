# orquestar-agentes

Skill de Claude Code: Claude orquesta y los agentes de CLI hacen el trabajo, para gastar menos tokens de Claude.
Los agentes son Antigravity (`agy`), OpenCode, Gemini CLI, Qwen Code, Codex u otro que agregues. Sirve para
cualquier proyecto (código, pruebas de navegador, documentos) y para consultas sueltas (investigar, resumir,
revisar archivos).

## Instalar (cada persona del equipo)

Requisitos: git, Node.js, Python 3 y bash (en Windows, Git Bash).

```bash
git clone https://github.com/Labcron-x/oquestado-labcron.git ~/.claude/skills/orquestar-agentes
bash ~/.claude/skills/orquestar-agentes/instalar.sh
# opciones: --agentes "opencode gemini-cli qwen codex"   --sin-programas   --sin-labcron
```

El instalador hace esto:

- instala los CLI que falten;
- instala las librerías de documentos y LibreOffice/pandoc;
- agrega a cada CLI los MCP: Playwright, Chrome DevTools, markitdown y Context7;
- agrega a Claude Code (alcance usuario, todos los proyectos) el MCP `chrome-devtools`;
- agrega las reglas que bloquean push, borrados, publicación y despliegues;
- instala la skill de documentos;
- crea tu config personal;
- instala y arranca el router **Labcron LLM** (agente `labcron`) y abre su panel (`--sin-labcron` lo salta);
- agrega a `~/.claude/CLAUDE.md` una línea para que Claude use la skill en todo proyecto.

Respalda cada archivo que toca como `*.bak-orq` y se puede correr varias veces.

**Cuota gratis que no se acaba con Labcron LLM (agente `labcron`):** un router local que junta los niveles gratis de
decenas de proveedores y cambia de proveedor cuando uno se agota. `instalar.sh` ya lo deja corriendo; para activarlo
solo creas tu cuenta en el panel, agregas keys y guardas tu clave:
[guias/labcron-llm.md](guias/labcron-llm.md) (empieza con `bash ~/.claude/skills/orquestar-agentes/scripts/labcron-llm.sh instalar`).

Después inicia sesión una vez en cada CLI (`gemini`, `codex login`, `agy`; `qwen` solo con API key de pago). OpenCode con modelos
`opencode/*` no lo pide.

## Usar

En Claude Code:

```
/orquestar-agentes <lo que quieres hacer>
/orquestar-agentes Lee docs/agentes/ESTADO.md y continúa con el siguiente paso.
```

## Personalizar

Tu config personal está en `~/.config/orquestar-agentes/config` (ver `config.ejemplo`). Ahí defines:

- **qué agente** hace cada función;
- **los modelos** por defecto y la escala para subir de modelo;
- **los permisos:** cuánto pueden hacer los agentes sin preguntar. Es tu decisión, y el push queda bloqueado siempre.

Para sumar otro agente, crea `agentes/<nombre>.sh` (ORQUESTACION.md § 1).

## Más skills del equipo

El repo también trae otras skills, en `skills/`, que siguen la misma lógica (Claude decide y valida, los agentes
trabajan). `instalar.sh` las copia a `~/.claude/skills/`. Detalle y cómo agregar una nueva: [skills/README.md](skills/README.md).

| Skill | Para qué |
|---|---|
| `disenar-posts` | Posts y anuncios para Facebook e Instagram, del pin de Pinterest a Figma y al PNG con caption |

Para crear otra: `bash scripts/nueva-skill.sh <nombre> "<cuándo usarla>"` y luego `bash scripts/instalar-skills.sh`.

## Estructura

| Ruta | Qué es |
|---|---|
| `SKILL.md` | Lo que lee Claude |
| `skills/<nombre>/` | Otras skills del equipo (se instalan con `scripts/instalar-skills.sh`) |
| `plantillas/skill/` | Esqueleto de una skill nueva (`scripts/nueva-skill.sh`) |
| `ORQUESTACION.md` | Referencia: agentes, modelos, scripts, tipos de tarea, documentos, problemas |
| `agentes/*.sh` | Un adaptador por CLI |
| `scripts/` | `agentes`, `lanzar`, `resumen`, `reintentar`, `limpiar`, `consultar` y la configuración |
| `plantillas/` | `AGENTS.md`, `ESTADO.md` y tarea para cada repo |
| `guias/documentos.md` | Guía de PDF/Word/Excel/PowerPoint para los agentes |

## Contribuir

Todo cambio entra por PR a `main` y lo valida el runner del servidor. Ver [CONTRIBUIR.md](CONTRIBUIR.md).
