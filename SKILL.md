---
name: orquestar-agentes
description: Claude orquesta y delega en agentes de CLI (Antigravity/agy, OpenCode, Gemini CLI, Codex, Labcron LLM) para ahorrar tokens de Claude. Usar en CUALQUIER proyecto o consulta con trabajo delegable, de código o no: implementar, probar en navegador, crear o revisar documentos (PDF, Word, Excel, PowerPoint), investigar, resumir, revisar código. Divide en tareas, elige agente y modelo (y los cambia o escala si falla), lanza en paralelo en worktrees, valida con un resumen corto e integra. También al retomar con "Lee docs/agentes/ESTADO.md y continúa".
---

# Orquestar agentes

Claude **no hace** lo que un agente pueda hacer: decide, reparte, valida e integra. Los agentes trabajan y se
comunican por archivos, no por chat. Referencia (agentes, modelos, permisos, problemas): [ORQUESTACION.md](ORQUESTACION.md),
solo la sección que necesites.

`$S` = `~/.claude/skills/orquestar-agentes`. Corre los scripts con la herramienta **Bash** (en Windows es Git Bash;
desde PowerShell `~` no se expande y `bash` puede ser el de WSL) y escribe la ruta completa en cada llamada: las
variables no pasan de una llamada a otra. Entrada única opcional: `bash $S/scripts/orq.sh <comando> [args]`
(`orq lanzar`, `orq integrar`, `orq consumo`...). **Al empezar la sesión** corre una sola vez, desde la carpeta de
trabajo, `bash $S/scripts/inicio.sh`: actualiza la skill (git pull, MCP nuevos y, si Labcron LLM está instalado, lo
arranca, sin abrir su panel; si dice "reinicia Claude Code", avísale al usuario), dice qué agentes están instalados, su
modelo y para qué es fuerte cada uno y, si la carpeta es un repo con `docs/agentes/ESTADO.md`, muestra su "Siguiente
paso", las tareas abiertas del tablero, los cambios sin commit y los worktrees `wt-*` que quedaron. No corras aparte
`actualizar.sh` ni `agentes.sh` (`agentes.sh <agente>` lista los modelos de uno). **Sin tarea** (te invocaron sin pedir
nada): no leas nada más (ni diff, ni config, ni `git log`, ni ESTADO.md completo); resume en 3 a 5 líneas lo que mostró
`inicio.sh` y pregunta qué hacer. Para `labcron`, el estado y lo que falta
lo da `bash $S/scripts/labcron-llm.sh` (cuenta del panel, keys de proveedores y clave los hace el usuario:
[guias/labcron-llm.md](guias/labcron-llm.md)). Si falta alguno, dile al usuario
el comando de instalación y el login que imprime (no los corras tú: piden cuenta).
Para pruebas de navegador
que miden consola, red o rendimiento, los agentes usan el MCP `chrome-devtools`; para recorrer flujos, `playwright`.

## ¿Tarea en un repo o consulta suelta?

- **Consulta** (investigar, comparar, resumir o revisar un documento, responder una pregunta): sin repo ni worktree.
  ```bash
  bash $S/scripts/consultar.sh <agente> "<pregunta>" [modelo|-] [archivos...]
  ```
  Imprime solo la respuesta final. Para preguntas independientes, lanza varias a la vez con `run_in_background`.
- **Trabajo en un repo**: el ciclo de abajo.

## Al empezar en un repo

1. Si existe `docs/agentes/ESTADO.md`, `inicio.sh` ya mostró su "Siguiente paso": sigue desde ahí y abre el
   archivo solo si la tarea necesita más (notas del proyecto, tablero completo). No leas chats anteriores.
2. Si no existe, prepara el repo **una vez**: copia `$S/plantillas/ESTADO.md` a `docs/agentes/ESTADO.md` y llena
   "Notas del proyecto" mirando solo `package.json`/README/CLAUDE.md; si no hay `AGENTS.md`, créalo desde
   `$S/plantillas/AGENTS.md` con los comandos de verificación del proyecto; crea `docs/agentes/{tareas,reportes}/`;
   guarda con `bash $S/scripts/guardar.sh "preparar orquestación"`.

## Repartir

Jerarquía de inteligencia: **Claude > Codex (ChatGPT de pago) > agy / OpenCode / Gemini CLI / Labcron**. Codex es el
agente para lo complejo; lo rutinario va a los gratuitos para no gastar la cuota de ChatGPT.

| Función | Agente (config: `ORQ_*`) |
|---|---|
| **Tareas complejas**: algoritmos, concurrencia, seguridad, dinero, depuración difícil, refactors grandes o de varios módulos, backend difícil, diseño de arquitectura a implementar | `codex` (`ORQ_COMPLEJO`) |
| Implementar código y UI, pruebas de navegador | `agy` (`ORQ_IMPLEMENTA`) |
| En paralelo: comandos libres, migraciones, pruebas, documentos, docs | `opencode` (`ORQ_PARALELO`) |
| Revisión cruzada del diff de otro agente (`REV-<ID>`, sin editar código) | `opencode` (`ORQ_REVISA`); `codex` si es delicado o complejo |
| Consultas e investigación | `opencode` con Tavily/Context7 (`ORQ_CONSULTA`) |
| Implementar en paralelo o sin cuota de agy/OpenCode | `opencode` (`ORQ_PARALELO`), `labcron` |
| Se acabó la cuota o están ocupados | `labcron` (Labcron LLM: rota entre decenas de proveedores gratis; se arranca solo), `gemini-cli` (`codex` solo si es complejo) |
| Imágenes (ilustraciones, fondos, maquetas) | `agy` (genera imágenes) |
| Sistemas web con la sesión del usuario (administradores, portales, formularios con login) | **Claude**, no se delega (ver abajo) |

- A `local` (modelos locales de Labcron) dale siempre una **receta**, nunca un objetivo: Claude diseña el cambio, lo prueba en una copia y lo entrega como parche (`git apply`) o `sed` ya probados, un comando por paso, con prohibición de explorar, verificación corta y razonamiento `low`. Una tarea local a la vez. Plantilla `$S/plantillas/tarea-local.md`; reglas y mediciones en [guias/modelos-locales.md](guias/modelos-locales.md). Si la receta falla, corrígela o pasa la tarea a otro agente; no subas el razonamiento.
- **Sistemas con la sesión del usuario:** los navegadores de los agentes son aislados y corren en segundo plano; nadie
  puede iniciar sesión ahí. Hazlo tú con el MCP `chrome-devtools`: abre la página, pide al usuario que inicie sesión
  en esa ventana y te avise; nunca pidas ni escribas su contraseña. Delega en paralelo lo que no necesita sesión
  (comparar listas, armar datos, revisar la página pública) y verifica al final en la página.
- **Marketing:** los agentes preparan piezas (imágenes con `agy`, textos, UTM) y analizan métricas. Publicar, crear
  campañas o gastar presupuesto lo haces tú, solo con aprobación explícita del usuario y con las campañas en pausa.
  Los tokens de las plataformas van fuera del repo y de los prompts.
- **Modo de tarea:** **escritura** para implementar; **lectura** (`**Modo:** lectura` en la tarea, o prefijo `REV-`/`INV-`)
  para revisiones, investigación y auditorías: el agente arranca en solo lectura real (modo plan, sandbox read-only)
  y si aun así cambia algo, el resumen marca `ALERTA: modo lectura violado`. Su respuesta queda como reporte.

- Claude define **antes** los contratos compartidos (tipos, API, esquema) y nunca deja dos tareas en paralelo tocando
  los mismos archivos. Lo delicado (dinero, auth, seguridad, datos personales, migraciones) lo revisa Claude a fondo.
- Modelo: el más barato que alcance (ORQUESTACION.md § 2). En la tarea puedes sugerir agente y modelo.
- Ahorro de tokens: si hay `graphify-out/`, úsalo para elegir archivos en vez de leer código; cada tarea lleva la
  escalera de Ponytail y, si aplica, el nombre de la skill de agent-skills del tipo de tarea
  ([guias/skills-externas.md](guias/skills-externas.md)).

## Ciclo por tarea

1. **Tarea:** `docs/agentes/tareas/<ID>.md` desde `$S/plantillas/tarea.md`: objetivo, modo, archivos permitidos, contrato,
   criterios y verificación. Corta: el agente no ve esta conversación.
2. **Lanzar** desde el repo, con `run_in_background: true` (avisa al terminar; no hagas polling):
   ```bash
   bash $S/scripts/lanzar.sh <agente> <ID> [modelo|-] [rama-base]
   ```
   Hace commit de la tarea en la rama base si no lo tiene, crea `../wt-<repo>-<ID>`, bloquea el push, instala dependencias (`SETUP="..."` lo cambia), lanza, hace commit y
   resume. Una llamada por tarea; varias a la vez si son independientes. Si la tarea debe sobrevivir al cierre de la
   sesión, usa `bash $S/scripts/fondo.sh lanzar <agente> <ID> ...` y luego `bash $S/scripts/esperar-fondo.sh [clave...]`
   (con `run_in_background`; código 124 = plazo sin terminar, vuelve a llamar).
   **Vigilante (sin tokens):** `lanzar.sh` y `reintentar.sh` revisan en bash cada 5 min (`ORQ_VIGILAR_SEG=300`) que el
   registro del agente crezca. Tras 2 revisiones sin actividad (`ORQ_VIGILAR_CICLOS=2`, 10 min) o un bloqueo conocido,
   detienen el agente, imprimen `ALERTA: agente colgado (...)` y salen con código 124. Las frases de cuota solo cuentan
   en errores del CLI o del proveedor. `local` omite la búsqueda de cuota y sigue activo mientras Strata avance, con un
   tope total de `LOCAL_VIGILAR_MAX_MIN` (120 min por defecto). No hagas polling tú. Al ver la ALERTA, reintenta según el escalado.
3. **Validar** con el resumen (no abras el registro): reporte, commits y `diff --stat` dentro de lo permitido,
   denegadas, **ALERTA** de push o de modo lectura violado, consumo de tokens, cambios sin commit. Corre **tú** la verificación en el worktree. Documentos:
   ORQUESTACION.md § 5.
4. **Si falla**, en segundo plano:
   ```bash
   bash $S/scripts/reintentar.sh <ID> "<error concreto>" [modelo|+|-] [agente]
   ```
   Escalado: mismo modelo (`-`) una vez → `+` (siguiente modelo de la escala) → otro agente gratis (`labcron`,
   `gemini-cli`...) o `codex` (4.º argumento; sigue en el mismo worktree) → `codex` con `+` (`@xhigh`) → Claude.
5. **Integrar:** `bash $S/scripts/integrar.sh <ID>` desde la rama base: merge `--no-ff` de `agente/<ID>` y limpieza (si hay
   conflicto aborta, lista los archivos y sale con 1; `--sin-limpiar` conserva el worktree). Actualiza el tablero de ESTADO.md.

## Esperas externas (CI, deploy, servidores)

Nunca esperes algo sin plazo: lo que se espera puede no ocurrir nunca (un disparador `workflow_run` que no se activa,
un runner ocupado, un deploy que no arranca). Corre la espera en segundo plano con los scripts, que no gastan tokens:

```bash
bash $S/scripts/esperar-gh.sh <owner/repo> <workflow.yml> <sha> [plazo_aparecer=600] [plazo_total=1800]
bash $S/scripts/esperar.sh "<qué se espera>" <plazo_seg> <comando de chequeo...>
```

- `esperar-gh.sh` falla con **3** si la ejecución no aparece (el disparador no funcionó; avisa si el workflow tiene
  `workflow_dispatch`), con **124** si no termina a tiempo y con **1** si termina en fallo.
- Tras un merge que debe desplegar: espera el CI **y** el workflow de deploy. Si el deploy no aparece, no lo des por
  hecho: dile al usuario, lánzalo a mano con `gh workflow run` si está autorizado y deja anotado que el disparador
  automático falla.
- Al terminar un deploy, verifica el resultado en el destino (p. ej. `esperar.sh` con un chequeo del commit en el
  servidor o del HTTP de la app), no solo el verde del workflow.
- Si una espera ya en curso no va a servir (filtro mal escrito, plazo absurdo), córtala y lanza otra; no confíes en
  un vigilante que no avisa.

## Publicar una versión

Pide autorización explícita al usuario antes de publicar. Escribe primero las notas o usa `--notas-auto`
y revisa el archivo generado antes de repetir el comando. `--notas-auto` usa el primer agente instalado
de `ORQ_PRIORIDAD` (separada por espacios), o el agente de consulta si no hay una lista configurada.
Desde el repo del proyecto, usa el script en segundo plano para ejecutar la publicación completa:

```bash
bash "$S/scripts/publicar.sh" <versión> [--prueba] [--conservar '<regex>'] [--sin-docker] [--notas-auto] [--simular] &
```

Configura la rama, los archivos de versión y notas, los workflows, el mínimo de archivos y los reintentos en
`docs/agentes/publicar.conf`, siguiendo [plantillas/publicar.conf](plantillas/publicar.conf).
Salidas: **0** publicada o simulación completa, **1** fallo, **2** notas listas para revisar, **3** requisito pendiente.

## Entre tareas

- Si algo falla sin motivo claro (agente que no arranca, router viejo o apagado, copias sueltas), corre
  `bash $S/scripts/revisar.sh`: tabla con el arreglo de cada fila; `--arreglar` aplica solo los seguros.
- Corre `bash $S/scripts/consumo.sh [días|todo]` al cerrar un lote o si el usuario pregunta por gasto: tokens, fallos y
  tiempo por agente y modelo. Si un agente acumula fallos, prefiere otros.
- Al cerrar cada lote: ESTADO.md al día (tablero, decisiones, errores y arreglos, bloqueado y siguiente paso concreto; conserva lo anterior y agrega, no reescribas) y `bash $S/scripts/guardar.sh "<mensaje>"`, para que cualquier resumen de
  contexto o sesión nueva retome desde ahí. Revisa `ls ..`: no deben quedar `wt-*` integrados.
- Encadena el siguiente paso sin preguntar, **salvo** si toca un servidor, producción o despliegue; si necesita una
  decisión del usuario; o si no está claro. Ahí te detienes y preguntas.
- Si el usuario quiere cortar: espera a los agentes en curso, deja ESTADO.md al día y dile que retome con
  `/orquestar-agentes Lee docs/agentes/ESTADO.md y continúa con el siguiente paso.`

**Nunca** hagas push sin pedido explícito (puede desplegar). Los agentes no pueden: sus worktrees tienen el push
bloqueado y sus CLI, reglas deny.
