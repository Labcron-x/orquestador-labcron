<div align="center">

# Orquestador Labcron

### Un equipo de IAs trabajando para ti, con Claude como jefe de proyecto.

**Tú pides el resultado en español. Claude lo divide en tareas, se las reparte a varias IAs que trabajan al mismo
tiempo, revisa lo que entregan y te devuelve el trabajo terminado.**

`5 agentes de IA` · `trabajo en paralelo` · `~10.000 millones de tokens gratis al mes con Labcron LLM` · `instalación en 2 comandos`

</div>

---

## ¿Por qué usarlo?

| Sin orquestador | Con Orquestador Labcron |
|---|---|
| Una sola IA hace todo, paso a paso | **Varias IAs trabajan a la vez**, cada una en su propia copia del proyecto |
| Se acaba la cuota y te quedas esperando | **Nunca te quedas sin IA:** si una se agota, el trabajo pasa a otra, y con Labcron LLM tienes decenas de proveedores gratis de respaldo |
| Gastas los tokens caros de Claude en trabajo rutinario | **Claude solo piensa y revisa.** El trabajo pesado lo hacen agentes gratuitos o más baratos |
| Tienes que revisar todo tú | **Claude valida cada entrega** antes de integrarla: pruebas, cambios y reportes |
| Miedo a que la IA rompa algo o publique sin permiso | **Seguro por diseño:** los agentes no pueden subir código ni publicar, y las revisiones corren en solo lectura |

## ¿Qué puede hacer por ti?

- 💻 **Programar:** nuevas funciones, correcciones y pruebas, en paralelo.
- 🔍 **Revisar código** sin tocar nada, con una IA distinta de la que lo escribió.
- 🌐 **Probar tu web** en el navegador: flujos, errores, rendimiento y vista móvil.
- 🧑‍💼 **Trabajar en sistemas con tu usuario:** llenar formularios y cargar datos en administradores. Tú inicias sesión; la IA nunca ve tu contraseña.
- 📄 **Documentos:** Word, Excel, PowerPoint y PDF.
- 🔎 **Investigar:** comparar opciones, resumir y leer documentación.
- 🎨 **Marketing:** imágenes, posts, anuncios, videos, noticias con SEO y reportes de métricas. Nada se publica sin tu aprobación.

## Empieza en 2 comandos

```bash
git clone https://github.com/Labcron-x/orquestador-labcron.git ~/.claude/skills/orquestar-agentes
bash ~/.claude/skills/orquestar-agentes/instalar.sh
```

Luego, en Claude Code:

```
/orquestar-agentes Agrega el login con Google y sus pruebas
```

Y listo: Claude arma el plan, lanza a los agentes y te avisa cuando todo está integrado.

¿PC con Windows desde cero? Usa el [instalador paso a paso](#instalar-en-windows-clientes-nuevos): instala todo lo que
falta y deja el ícono **Labcron** en el Escritorio.

---

## Cómo funciona

```
              Tú ──▶ "Haz X"
                       │
                 ┌─────▼─────┐
                 │  Claude   │  piensa, divide, revisa e integra
                 └─────┬─────┘
       ┌───────┬───────┼───────┬────────┐
       ▼       ▼       ▼       ▼        ▼
     agy  OpenCode  Gemini   Codex   Labcron LLM ──▶ Groq · Google · Cerebras · OpenRouter · ...
       (cada uno en su copia del proyecto, al mismo tiempo)
```

**Claude orquesta y los agentes de CLI hacen el trabajo.** Los agentes disponibles son Antigravity (`agy`), OpenCode,
Gemini CLI, Codex y **Labcron LLM** (`labcron`, la cuota gratis de decenas de proveedores), y puedes agregar otros.
Sirve para cualquier proyecto y para consultas sueltas. Más detalle en
[Qué puedes orquestar](#qué-puedes-orquestar).

## Instalar en Windows (clientes nuevos)

Un solo instalador deja todo listo y al día, paso a paso. Abre **PowerShell** (no hace falta como administrador) y
pega:

```powershell
irm https://raw.githubusercontent.com/Labcron-x/orquestador-labcron/main/instalar.ps1 | iex
```

O baja [`Instalar-Labcron.cmd`](Instalar-Labcron.cmd) junto con [`instalar.ps1`](instalar.ps1) en la misma carpeta y
haz doble clic.

Si falla la compilación del router, marca **Reparar** en `Labcron-Setup.exe` o corre `Instalar-Labcron.cmd -Reparar` para reinstalarlo desde cero y conservar tu cuenta, tus keys y tu base.

Para quitar Labcron de Windows, marca **Desinstalar Labcron** en `Labcron-Setup.exe` o corre `Instalar-Labcron.cmd -Desinstalar` y escribe `SI`. El respaldo de tu cuenta, tus keys y tu base queda en `Labcron-respaldo-<fecha>` dentro de tu carpeta de usuario. Git, Node.js y los CLI de agentes se conservan.

Muestra cada paso como "Paso N de 11" con ✓ (listo), ↓ (instalando), ↑ (hay versión nueva) o ✗ (falta, y qué hacer).
Instala lo que falta y **actualiza lo que ya estaba**:

1. winget (si falta, abre Microsoft Store para instalar "Instalador de aplicación").
2. Git for Windows, que incluye Git Bash.
3. Node.js LTS.
4. Claude Code (instalador oficial) o, si ya está, `claude update`.
5. Codex (y pone al día OpenCode y Gemini CLI si están).
6. Esta skill (orquestador de Claude) con `instalar.sh`: agentes, MCP y el router **Labcron LLM** corriendo.
7. La skill **orq-code** (`orquestar-codex`) para Codex.
8. El router Labcron LLM al día.
9. La carpeta `~\proyectos`, donde el panel busca tus proyectos.
10. El ícono **Labcron** en el Escritorio y en el menú Inicio.
11. Resumen, y lo único que queda para ti: crear tu cuenta y agregar keys en el panel, iniciar sesión en `claude` y
    correr `codex login`. El instalador nunca pide contraseñas ni keys.

Se puede volver a correr cuando quieras: completa lo que falte y actualiza el resto. El registro queda en
`%TEMP%\labcron-instalar.log`.

| Opción | Qué hace |
|---|---|
| `-Revisar` | Solo muestra qué falta y qué tiene versión nueva; no instala ni cambia nada |
| `-Actualizar` | Solo actualiza lo que ya está instalado (es lo que abre el panel al elegir **Actualizar**) |

Con las opciones, desde la carpeta del instalador: `powershell -ExecutionPolicy Bypass -File instalar.ps1 -Revisar`.
Sin bajar nada: `& ([scriptblock]::Create((irm https://raw.githubusercontent.com/Labcron-x/orquestador-labcron/main/instalar.ps1))) -Revisar`.

**El ícono Labcron** arranca el router si está apagado y abre el panel en `/inicio` como una app (ventana propia de
Edge). Desde ahí eliges la carpeta del proyecto y abres **Claude**, **Claude gratis (Labcron)** u **orq-code (Codex)**
en una terminal, y ves la lista de lo que falta, con un botón para completarlo.

## Instalar (cada persona del equipo)

Requisitos: git, Node.js y bash (en Windows, Git Bash). Python 3 solo si usas `--documentos` o `--libreoffice`.

```bash
git clone https://github.com/Labcron-x/orquestador-labcron.git ~/.claude/skills/orquestar-agentes
bash ~/.claude/skills/orquestar-agentes/instalar.sh
```

### Qué instala sin opciones

- Dos agentes, si faltan: **OpenCode** y **Gemini CLI**. Los demás se eligen con `--agentes` (abajo).
- En cada CLI de agente: los MCP Playwright, Chrome DevTools y Context7, y las reglas que bloquean push, borrados,
  publicación y despliegues.
- En Claude Code (todos tus proyectos): el MCP `chrome-devtools`, y una línea en `~/.claude/CLAUDE.md` para que Claude
  use la skill siempre que haya trabajo delegable.
- El router **Labcron LLM** instalado y corriendo, y su panel abierto (ver abajo). Se instala siempre: no se puede omitir, y si falla la instalación termina con error.
- La guía de documentos como skill de los agentes (solo texto), las skills del equipo (`skills/`) y tu config personal
  en `~/.config/orquestar-agentes/config`.

**No instala nada de documentos:** ni librerías de Python, ni pandoc, ni LibreOffice. Son opcionales.

### Opciones

| Opción | Qué agrega | Espacio aprox. |
|---|---|---|
| `--agentes "..."` | Elige los agentes en lugar de los dos por defecto: `agy opencode gemini-cli codex`. `agy` no va por npm: el instalador avisa que lo bajes de la web de Antigravity | según el agente |
| `--documentos` | Librerías de Python (pypdf, python-docx, openpyxl, python-pptx, pandas, markitdown), pandoc y el MCP markitdown: los agentes leen y crean PDF, Word, Excel y PowerPoint | ~500 MB |
| `--libreoffice` | Todo lo de `--documentos` más LibreOffice. Solo hace falta para pasar documentos a PDF y recalcular fórmulas de Excel; sin él, el agente entrega el archivo y anota lo que no pudo convertir | ~500 MB + ~800 MB |

```bash
bash ~/.claude/skills/orquestar-agentes/instalar.sh --agentes "agy opencode gemini-cli codex"   # elegir agentes
bash ~/.claude/skills/orquestar-agentes/instalar.sh --documentos                                # sumar documentos
```

Se puede correr varias veces (por ejemplo, para sumar una opción después): solo agrega lo que falta y respalda cada
archivo que toca como `*.bak-orq`.

Después inicia sesión una vez en cada CLI que instalaste: `gemini`, `codex login`, `agy`. OpenCode con modelos
`opencode/*` no lo pide.

### Activar Labcron LLM (cuota gratis que no se acaba)

[Labcron LLM](https://github.com/Labcron-x/labcron-llmapi) es un router local que junta los niveles gratis de decenas
de proveedores (Groq, Cerebras, Google AI Studio, OpenRouter, Mistral, NVIDIA...) y cambia de proveedor cuando uno se
agota. El instalador ya lo deja corriendo en http://localhost:3001; falta lo que pide cuenta:

1. En el panel: crea tu cuenta local y en **Keys** agrega keys gratis de proveedores.
2. Copia la clave unificada y guárdala: `bash ~/.claude/skills/orquestar-agentes/scripts/labcron-llm.sh clave <clave>`
3. Comprueba: `bash ~/.claude/skills/orquestar-agentes/scripts/labcron-llm.sh prueba`

Al empezar cada sesión, el orquestador arranca el router si está apagado; el panel se abre con el ícono Labcron
(para que se abra también en cada sesión: `LABCRON_PANEL=1` en tu config personal).

**Llevar tus keys a otra PC:** en el panel, **Keys → Exportar → Cifrado**, pon una contraseña y se descarga
`super-key.labcron` (cifrado en el navegador con AES-256). En la otra PC: **Keys → Añadir clave → Archivos**, sube el
archivo, pon la contraseña, **Desbloquear** e **Importar**. Abre el panel por `localhost`, no por la IP de la red.

Guía completa: [guias/labcron-llm.md](guias/labcron-llm.md).

### ¿Se acabaron los tokens de Claude? Sigue sin perder la conversación

En el panel, sección **Orquestador**: con suscripción, pulsa **Seguir con Labcron** en la conversación que estabas
haciendo (o escribe `claude-labcron --continue` en la carpeta del proyecto) y sigues con los modelos gratis, con todo el
historial. Con API key de Anthropic, **Claude primero** lo hace automático: Claude mientras haya saldo, gratis después.

## Usar

En Claude Code:

```
/orquestar-agentes <lo que quieres hacer>
/orquestar-agentes Lee docs/agentes/ESTADO.md y continúa con el siguiente paso.
```

Con la línea en `CLAUDE.md`, Claude usa la skill aunque no escribas el comando.

## Qué puedes orquestar

Pide el resultado en español; Claude decide quién hace cada parte, lanza a los agentes (varios a la vez si se puede),
revisa lo que entregan y te informa.

| Qué | Quién lo hace | Ejemplo |
|---|---|---|
| **Programar**: implementar, corregir, refactorizar, escribir pruebas | agy, OpenCode o Labcron, cada uno en su worktree; lo complejo, Codex. Claude valida e integra | `Agrega el login con Google y sus pruebas` |
| **Revisar código** sin tocar nada (modo lectura) | un agente distinto del que lo escribió, en solo lectura real | `Revisa el último cambio del carrito` |
| **Probar en el navegador**: flujos, capturas, errores de consola, red, rendimiento, vista móvil | agy u OpenCode con Playwright y Chrome DevTools | `Revisa en móvil que el inicio no tenga errores de consola` |
| **Trabajar en un sistema con tu usuario** (administradores, portales, formularios con login) | **Claude** con Chrome DevTools: abre una ventana, tú inicias sesión y él llena, guarda y verifica. Los agentes preparan en paralelo lo que no necesita sesión | `Carga en el administrador las carreras de chiclayo.json y verifica` |
| **Documentos**: Word, Excel, PowerPoint y PDF | OpenCode, Codex u otro agente (requiere `--documentos`) | `Arma un Excel de inscritos por campus y un resumen en Word` |
| **Investigar y consultar** sin repo | OpenCode (Context7), Gemini CLI (búsqueda de Google) o Labcron | `Compara tres pasarelas de pago para Perú` |
| **Imágenes**: ilustraciones, fondos, maquetas | agy | `Genera 3 fondos sin personas para la portada` |
| **Marketing: preparar piezas** (posts, anuncios, textos por red, UTM) | agy (imágenes), OpenCode u otro (textos); skills `disenar-posts`, `disenar-videos`, `crear-noticias` | `Prepara 3 anuncios de admisión para Instagram con su UTM` |
| **Marketing: publicar y crear campañas** en Meta, Google Ads o TikTok | **Claude**, solo con tu aprobación; las campañas se crean pausadas y las activas tú | `Crea pausada la campaña de admisión en Meta` |
| **Métricas y reportes** | Claude trae los datos; los agentes los analizan y arman el Excel o PDF | `Arma el reporte semanal de Meta y Google Ads` |
| **Muchas tareas a la vez** | varios agentes en segundo plano; Claude espera sin gastar tokens y los integra uno por uno | `Haz las tareas 1 a 5 del plan en paralelo` |

- **Tu contraseña nunca pasa por la IA:** inicias sesión tú en la ventana que abre Claude (perfil aparte que se borra al
  cerrarla). Los agentes no pueden: trabajan en segundo plano con navegadores aislados.
- **Publicar y gastar es solo con tu aprobación.** Los agentes nunca publican (sus reglas lo bloquean). Los tokens de
  las plataformas van en tu config o fuera del repo, nunca en un prompt ni en git.

## Modo lectura y seguridad

- Las tareas de revisión e investigación (`REV-*`, `INV-*` o `**Modo:** lectura`) arrancan en **solo lectura real**:
  modo `plan` en agy, OpenCode y Gemini; sandbox `read-only` en Codex. Si el worktree cambia igual, el
  resumen marca `ALERTA: modo lectura violado`.
- Cada agente trabaja en su worktree con el **push bloqueado**; Claude revisa el diff antes de integrar.
- Cada prompt lleva la marca `[orq-claude <repo>/<ID>]`: el vigilante solo detiene procesos de este orquestador y puede
  convivir con [orquestar-codex](https://github.com/Labcron-x/orquestar-codex) en la misma PC.

## Consumo (telemetría)

Cada vez que un agente trabaja (tarea, reintento o consulta) se anota cuántos tokens gastó, con qué modelo, si falló y
cuánto tardó. Para verlo, pregúntale a Claude "¿cuánto llevo consumido?" o corre:

```bash
bash ~/.claude/skills/orquestar-agentes/scripts/consumo.sh [días|todo]   # 7 días por defecto
```

```
Agentes
Agente    Modelo               Ejec.  Fallos (codigo≠0)  Entrada   Caché  Salida  Razon.  Costo US$  Tiempo (min)
opencode  opencode/big-pickle      2                  0   312.5k  252.4k     824     224     0.0000           1.8
```

| Columna | Qué es |
|---|---|
| Ejec. / Fallos | Veces que se usó ese agente y modelo, y cuántas terminaron con error o detenidas por el vigilante |
| Entrada / Caché | Tokens que leyó el modelo; Caché es la parte que salió de caché |
| Salida / Razon. | Tokens que escribió y de razonamiento interno |
| Costo US$ | Solo si el CLI lo informa (OpenCode sí). `—` = no lo informa; no se estiman precios |

También muestra las sesiones de Codex de la PC y su límite de ChatGPT. El registro queda en
`~/.local/share/orquestar-agentes/consumo.jsonl` (`ORQ_CONSUMO="off"` en tu config lo apaga).

## Comandos

Claude los corre solo; tú también puedes. Entrada única: `bash ~/.claude/skills/orquestar-agentes/scripts/orq.sh <comando>`.

| Comando | Qué hace |
|---|---|
| `inicio` | Arranque de sesión en una llamada (actualizar, agentes y siguiente paso del repo) |
| `agentes` | Agentes instalados, modelos y fortalezas |
| `lanzar` / `reintentar` / `resumen` | Ciclo de una tarea en su worktree |
| `fondo` / `esperar-fondo` | Lo mismo en un proceso independiente, y esperar sin gastar tokens |
| `integrar` / `limpiar` / `guardar` | Merge de la rama del agente, limpieza y commit de `docs/agentes` |
| `consultar` | Pregunta suelta sin repo |
| `consumo` | Telemetría de tokens |
| `labcron-llm` | Router Labcron LLM: instalar, iniciar, detener, panel, clave, prueba, actualizar |
| `claude-labcron` | Claude Code con los modelos del router (`--continue` sigue la última conversación) |
| `esperar` / `esperar-gh` | Esperas con plazo (CI, deploy) |
| `verificar` | Verificación local de la skill |

## Personalizar

Tu config personal está en `~/.config/orquestar-agentes/config` (ver `config.ejemplo`). Ahí defines **qué agente**
hace cada función, **los modelos** por defecto y la escala para subir de modelo, **los permisos** (cuánto pueden hacer
los agentes sin preguntar; el push queda bloqueado siempre), el modo por defecto y el registro de consumo.

Para sumar otro agente, crea `agentes/<nombre>.sh` (ORQUESTACION.md § 1).

## Más skills del equipo

El repo también trae otras skills, en `skills/`, que siguen la misma lógica (Claude decide y valida, los agentes
trabajan). `instalar.sh` las copia a `~/.claude/skills/`. Detalle: [skills/README.md](skills/README.md).

| Skill | Para qué |
|---|---|
| `disenar-posts` | Posts y anuncios para Facebook e Instagram, del pin de Pinterest a Figma y al PNG con caption |
| `disenar-videos` | Videos verticales (TikTok, Reels, Stories) con guion, Figma Motion y ffmpeg |
| `crear-noticias` | Noticias verificadas con SEO para la web y redes |

Para crear otra: `bash scripts/nueva-skill.sh <nombre> "<cuándo usarla>"` y luego `bash scripts/instalar-skills.sh`.

## Estructura

| Ruta | Qué es |
|---|---|
| `SKILL.md` | Lo que lee Claude |
| `ORQUESTACION.md` | Referencia: agentes, modelos, scripts, tipos de tarea, documentos, problemas |
| `agentes/*.sh` | Un adaptador por CLI (`agy`, `opencode`, `gemini-cli`, `codex`, `labcron`) |
| `agentes/solo-lectura.txt` | Instrucción de solo lectura para los CLI sin modo plan |
| `scripts/` | `orq`, lanzar, fondo, esperar, resumen, integrar, consumo, labcron-llm, configuración, verificación y pruebas |
| `plantillas/` | `AGENTS.md`, `ESTADO.md`, tarea y esqueleto de skill |
| `guias/` | Documentos, skills externas y Labcron LLM |
| `skills/<nombre>/` | Otras skills del equipo |

## Créditos

Basado en `claude-orquestador`. El modo lectura, el consumo y el trabajo en segundo plano vienen de
[orquestar-codex](https://github.com/Labcron-x/orquestar-codex), inspirados en parte en
[delegate-skills](https://github.com/amElnagdy/delegate-skills) (MIT, Ahmed Mohammed).

## Ahorro de tokens

- Cada llamada de Claude reenvía todo su contexto (instrucciones, herramientas y conectores), decenas de miles de
  tokens, casi todos de caché. Reducir las llamadas baja el gasto. Por eso el arranque se hace en una sola con `inicio.sh`.
- Invoca la skill con `/orquestar-agentes <qué hacer>`. Sin tarea, Claude solo resume el arranque y pregunta qué hacer.
- Cada conector de claude.ai o MCP activo (Figma, Gmail, Drive...) suma sus herramientas a cada llamada. En Claude Code,
  usa `/mcp` para desactivar los que no uses en esa sesión y `/context` para ver qué ocupa el contexto.
- Mantén corto el "Siguiente paso" de `ESTADO.md` y borra lo hecho para que `inicio.sh` pueda mostrarlo entero en cada
  arranque.
- `orq consumo` muestra el gasto de los agentes. El panel ya no se abre en cada arranque (`LABCRON_PANEL=1` lo
  vuelve a abrir); eso solo cambia las ventanas que se abren, sin afectar al consumo de tokens.

## Contribuir

Todo cambio entra por PR a `main` y lo valida el CI en GitHub Actions (secretos, scripts, pruebas y estructura). Ver
[CONTRIBUIR.md](CONTRIBUIR.md).
