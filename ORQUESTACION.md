# Referencia de orquestación

## 1. Agentes

Cada agente es un adaptador en `agentes/<nombre>.sh`; `scripts/agentes.sh` muestra cuáles están instalados.

| Agente | CLI | Cuenta | Fuerte en | Permisos sin interfaz (por defecto → config) |
|---|---|---|---|---|
| `agy` | Antigravity CLI | Google | código, UI, navegador | edita; comandos solo exactos de su lista → `AGY_FLAGS="--dangerously-skip-permissions"` (ignora su deny) |
| `opencode` | `opencode` | ninguna (modelos `opencode/*` gratis) | comandos libres, pruebas, docs, investigación | todo salvo deny; `OPENCODE_FLAGS="--auto"` evita preguntas |
| `gemini-cli` | `gemini` | Google (gratis) | contexto largo, reemplazo de agy | `auto_edit` → `GEMINI_CLI_APROBACION=yolo` |
| `labcron` | `opencode` + router [Labcron LLM](https://github.com/Labcron-x/labcron-llmapi) local | keys gratis de proveedores (Groq, Cerebras, Google, OpenRouter...) en su panel | respaldo cuando los demás se quedan sin cuota: el router salta de proveedor en cada 429; se arranca solo | igual que `opencode` (`OPENCODE_FLAGS`) |
| `codex` | `codex` | ChatGPT (pago) | **2.º en inteligencia tras Claude**: tareas complejas, depuración difícil, refactors grandes, revisión de lo delicado, documentos (plugins propios) | `workspace-write`: solo el worktree, sin red |
| `local` | `opencode` + modelo local (Strata o llama.cpp) | ninguna: enciende el motor en Labcron → Arranque › Modelo local | pruebas y tareas en forma de receta (parche o comandos ya probados; ver `guias/modelos-locales.md`) sin cuota ni internet. Razonamiento `low` por defecto y vigilante por avance del motor cuando está disponible. Se activa como **Modelo local** en Labcron → Orquestador → Prioridad de agentes | igual que `opencode` (`OPENCODE_FLAGS`) |

`LOCAL_MODELO=local/auto` usa Strata si responde y, en su defecto, llama.cpp. En llama.cpp prioriza el modelo disponible que Labcron guarda en `~/.labcron/motor-local/modelo-elegido`. Si no hay una elección válida, usa el modelo cargado o el primero disponible del catálogo. Los modelos en descarga o incompletos quedan fuera de la selección automática. Usa `strata/<paquete>` o `strata/auto` para fijar Strata y `llamacpp/<org>/<repo>:<CUANT>` para fijar un modelo instalado de llama.cpp. Strata toma su clave del último arranque o de `STRATA_KEY`. llama.cpp la lee de `~/.labcron/motor-local/api-key` o de `LLAMACPP_KEY`.

`LOCAL_CONTEXTO_MIN` fija el mínimo de tokens para lanzar OpenCode con llama.cpp. El valor por defecto es `32768`. En el config personal puedes indicar otro entero no negativo o usar `LOCAL_CONTEXTO_MIN=0` para desactivar el mínimo. Si `/props` confirma un contexto menor, el agente devuelve código 7 antes de lanzar OpenCode. Si `/props` no informa el contexto, el agente continúa con 8192 tokens y muestra un aviso.

Alias aceptados: `gemini`/`antigravity` → `agy`, `oc` → `opencode`, `gcli` → `gemini-cli`, `freellm` → `labcron`, `strata` → `local`.

**Modo lectura** (`**Modo:** lectura`, o tareas `REV-*`/`INV-*`, o `ORQ_MODO=lectura`): cada adaptador arranca en solo
lectura real (agy/OpenCode/Gemini en modo `plan`, Codex con sandbox `read-only`). Si el worktree cambia igual, el
resumen marca `ALERTA: modo lectura violado`. La respuesta
final queda como reporte con commit. Cada prompt lleva la marca `[orq-claude <repo>/<ID>]`: el vigilante solo detiene
procesos de este orquestador.
Activar `labcron`: [guias/labcron-llm.md](guias/labcron-llm.md).

**Agregar otro agente** (Aider, Cursor CLI, Crush, Goose...): crea `agentes/<nombre>.sh` copiando uno existente.
Define `BIN`, `MODELO_DEF`, `ESCALA`, `INSTALAR`, `LOGIN`, `FUERTE` y las funciones `agente_lanzar <prompt> <modelo>`,
`agente_reintentar <prompt> <modelo> <sesión>` y `agente_modelos`. La salida va a un registro; `extraer.js` ya entiende
JSON de agy, OpenCode, Gemini CLI, Codex y el `stream-json` de Claude (si no, toma el texto final).

**Seguridad:** `lanzar.sh` deja el `pushurl` de cada remoto del worktree en `no-push://...`, así que un push falla
aunque el agente corra cualquier comando, y `resumen.sh` marca **ALERTA** si lo intentó. Las reglas deny (git push,
merge, rebase, reset --hard, clean, worktree, rm -rf, publish, prisma reset, ssh, scp, vercel, gh) están en agy y
OpenCode; **agy con `--dangerously-skip-permissions` no las respeta** (probado), por eso existe el bloqueo de push.

**agy sin el flag:** en modo `-p` solo acepta el **comando exacto** de su lista: `command(npm test)` deja pasar
`npm test`, no `npm test src`. Un comando sin regla corta toda la ejecución. `instalar.sh` agrega los comandos de
verificación habituales.

## 2. Elegir y cambiar modelo

| Tarea | agy | opencode | otros |
|---|---|---|---|
| Mecánica: renombrar, docs, pruebas simples | `gemini-3.8-flash-low` | `opencode/big-pickle` | defecto |
| Un módulo con pruebas, UI normal | `gemini-3.8-flash-medium` | `opencode/big-pickle` | defecto |
| Difícil: dinero, concurrencia, seguridad, algoritmos, refactor grande | — | — | **`codex`** (`@high`) |
| Falló dos veces | `claude-sonnet-5-5-high` (cuota de Google) | `opencode/nemotron-3-ultra-free` | `codex` (`@high`) |
| Último recurso antes de Claude | — | — | `codex` `@xhigh` |

- **Codex**: el modelo se escribe `<modelo>@<esfuerzo>`; `@high` (defecto) y `@xhigh` usan el modelo de
  `~/.codex/config.toml`. Gasta la cuota de ChatGPT: no lo uses para lo mecánico.

- Modelo al lanzar: 3.er argumento de `lanzar.sh` (`-` = el de por defecto).
- Al reintentar: `+` sube al siguiente de `ESCALA`, un nombre lo fija, `-` repite. Con un 4.º argumento cambia de
  agente y el nuevo retoma el mismo worktree.
- Por defecto y escalas, por persona: `~/.config/orquestar-agentes/config` (`AGY_MODELO`, `AGY_ESCALA`, ...).
- Los nombres cambian: `bash scripts/agentes.sh <agente>` lista los disponibles.

## 3. Scripts

Desde el repo. En `..` quedan `wt-<repo>-<ID>/` y `<repo>-<ID>.{jsonl,meta,setup.log}`.

| Script | Qué hace |
|---|---|
| `inicio.sh` | Arranque de sesión en una llamada: `actualizar.sh`, `agentes.sh --corto` y, en un repo, "Siguiente paso", tablero abierto, cambios sin commit y `wt-*` sueltos |
| `agentes.sh [agente\|--corto]` | Instalados, modelo por defecto, escala, fortalezas; con agente, sus modelos |
| `lanzar.sh <agente> <ID> [modelo\|-] [base]` | Worktree + rama `agente/<ID>`, push bloqueado, tarea, `AGENTS.md` y guías en `.agentes/`, dependencias según lockfile (`SETUP="cmd"` / `SETUP=:`), lanza, commit y resumen |
| `resumen.sh <ID>` | Respuesta final, denegadas, ALERTA de push, errores, commits, diff, sin commit, reporte |
| `reintentar.sh <ID> "<msg>" [modelo\|+\|-] [agente]` | Misma conversación (o agente nuevo en el mismo worktree), commit y resumen |
| `limpiar.sh <ID>` | Quita worktree, rama y registros (`FORZAR=1` si no está integrada) |
| `integrar.sh <ID> [--sin-limpiar]` | Merge `--no-ff` de `agente/<ID>` en la rama base y limpieza; si hay conflicto aborta y lista archivos |
| `guardar.sh "<mensaje>" [rutas]` | Commit de `docs/agentes` y `AGENTS.md` (o de las rutas dadas) |
| `fondo.sh lanzar\|reintentar\|consultar ...` | Lo mismo que lanzar/reintentar/consultar, en un proceso independiente que sobrevive al cierre de la sesión |
| `esperar-fondo.sh [clave...] [--max SEG] [--todas]` | Espera sin tokens a que termine alguna (o todas) e imprime su resumen una vez (124 = plazo, 2 = nada pendiente) |
| `consumo.sh [días\|todo]` | Tokens (entrada, caché, salida, razonamiento), costo si el CLI lo da, fallos y tiempo por agente y modelo; más sesiones de Codex y su límite. Registro en `~/.local/share/orquestar-agentes/consumo.jsonl` (`ORQ_CONSUMO=off` lo apaga) |
| `orq.sh <comando> [args]` | Entrada única a todos los scripts |
| `verificar.sh` · `pruebas.sh` | Verificación local (sintaxis, ShellCheck, adaptadores) y pruebas sin git ni agentes reales (las corre el CI) |
| `labcron-llm.sh [instalar\|iniciar\|detener\|panel\|clave\|prueba\|actualizar\|configurar]` | Router Labcron LLM: instalación completa, arranque en segundo plano, estado, clave y prueba real |
| `consultar.sh <agente> "<pregunta>" [modelo\|-] [archivos]` | Consulta sin repo en una carpeta temporal; imprime solo la respuesta |

## 4. Tipos de tarea

- **Implementar** (`<MOD>-<n>`): la normal.
- **Revisión cruzada** (`REV-<ID>`): revisa `git diff <base>..agente/<ID>` **sin editar código** y lista hallazgos
  con archivo:línea y gravedad. Claude comprueba solo los graves.
- **Navegador** (`E2E-<ID>`): levanta la app, la recorre con Playwright MCP y reporta (capturas en
  `docs/agentes/reportes/`). La tarea dice URL, usuario de prueba y pasos.
- **Documentos** (`DOC-<ID>`): genera o edita PDF/Word/Excel/PowerPoint según `.agentes/documentos.md`; la tarea
  dice ruta de salida y contenido.
- **Investigación** (`INV-<tema>`): mejor con `consultar.sh`; reporte corto con fuentes.

## 5. Documentos (PDF, Word, Excel, PowerPoint)

- **Agentes:** guía `guias/documentos.md` (se copia a `.agentes/` de cada worktree o consulta, y como skill
  `documentos` en agy y OpenCode), MCP `markitdown` (convierte PDF/docx/xlsx/pptx a Markdown), librerías `pypdf`,
  `pdfplumber`, `reportlab`, `python-docx`, `openpyxl`, `pandas`, `python-pptx`, y LibreOffice + `pandoc`.
  Codex trae además sus plugins de documentos.
- Las skills `pdf`/`docx`/`xlsx`/`pptx` de Anthropic **no** se copian a los agentes: su licencia lo prohíbe.
- **Claude valida** gastando poco: `python -m markitdown <archivo>` y leer solo lo necesario; los PDF con `Read`
  (`pages`); en Excel, recalcular con LibreOffice y buscar `#REF!`/`#DIV/0!`/`#VALUE!`/`#NAME?`; para revisar a fondo,
  cargar la skill de Claude del formato.

## 6. Problemas conocidos

- Windows: `git worktree remove` no borra los `node_modules` de pnpm (`limpiar.sh` usa `rmdir`). Si una carpeta
  queda, hay una terminal o un editor abierto dentro.
- Consola de Windows con acentos rotos: `PYTHONUTF8=1` (lo pone `instalar.sh`); los archivos están bien.
- Dos agentes con Playwright a la vez: solo con `--isolated` (ya configurado).
- Generación de código previa (p. ej. `prisma generate`): en `SETUP`.
- Ahorro: nunca leas el registro completo; si el resumen no basta, `tail -c 3000` del `.jsonl`.

## 7. Equipo

La skill es un repo git: cada persona la clona en `~/.claude/skills/orquestar-agentes` y corre `bash instalar.sh`
(ver README.md). Lo personal (permisos, modelos, agente preferido) vive en `~/.config/orquestar-agentes/config`, no en
el repo. Para actualizar: `git pull` y volver a correr `instalar.sh`.

Si un repo trae su propia `.claude/skills/orquestar-agentes` (versión vieja por proyecto), choca con esta por el
nombre: bórrala o renómbrala y deja lo propio del proyecto (instalación, verificación) en `docs/agentes/ESTADO.md`
y `AGENTS.md`.

## 8. Más skills

`skills/<nombre>/` guarda otras skills del equipo con la misma lógica de reparto. `scripts/instalar-skills.sh` las copia
a `~/.claude/skills/` y marca cada copia con `.origen-orquestador`, para no pisar skills ajenas. Una skill nueva se crea
con `scripts/nueva-skill.sh`, según la convención de `skills/README.md`: es genérica y lo propio del proyecto va en el
repo del proyecto. Su `SKILL.md` dice qué pasos delega en agentes y cuáles hace Claude.
