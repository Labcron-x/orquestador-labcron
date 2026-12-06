# Labcron LLM: agentes con cuota gratis que no se acaba

**Labcron LLM** ([labcron-llmapi](https://github.com/Labcron-x/labcron-llmapi), basado en FreeLLMAPI, MIT) es un
router que corre en tu PC y junta en una sola API los niveles gratis de decenas de proveedores de IA: Groq,
Cerebras, Google AI Studio, OpenRouter, Mistral, NVIDIA y muchos más. Cuando un proveedor agota su cuota (error
429), el router salta solo al siguiente. El orquestador lo usa como el agente **`labcron`**, que corre con OpenCode.

```
Claude ──reparte──▶ lanzar.sh labcron <ID> ──▶ OpenCode ──▶ Labcron LLM (localhost:3001) ──▶ Groq / Cerebras / Google / ...
```

## Activarlo (una vez por persona)

Requisitos: tener ya instalada la skill (ver README), git y bash (en Windows, Git Bash). Node no hace falta: si el
tuyo no es 20-24, el instalador baja un Node 22 portátil en `~/.labcron-node` sin tocar el que tienes.

**1. Instalar y arrancar el router.** Si instalaste la skill con `instalar.sh`, esto ya está hecho: pasa al paso 2.
Si no (o si falló), corre esto; clona, compila, instala OpenCode, configura el proveedor y arranca:

```bash
bash ~/.claude/skills/orquestar-agentes/scripts/labcron-llm.sh instalar
```

Si el repo `labcron-llmapi` es privado, el dueño debe darte acceso en GitHub y tú iniciar sesión con `gh auth login`.

**2. Crear tu cuenta local** (solo existe en tu PC):

```bash
bash ~/.claude/skills/orquestar-agentes/scripts/labcron-llm.sh panel
```

Se abre http://localhost:3001. Crea tu usuario y contraseña.

**3. Agregar keys gratis de proveedores** en la página **Keys** del panel. Cada key suma su cuota al grupo; con
más keys tienes más cuota. Para código conviene empezar por estos:

| Proveedor | Dónde sacar la key gratis |
|---|---|
| Groq | https://console.groq.com/keys |
| Cerebras | https://cloud.cerebras.ai |
| Google AI Studio | https://aistudio.google.com/apikey |
| OpenRouter | https://openrouter.ai/keys (modelos `:free`) |
| Mistral | https://console.mistral.ai |
| NVIDIA | https://build.nvidia.com |

**4. Guardar tu clave unificada.** Cópiala del encabezado de la página Keys (empieza con `freellmapi-`) y guárdala:

```bash
bash ~/.claude/skills/orquestar-agentes/scripts/labcron-llm.sh clave freellmapi-xxxxxxxx
```

Queda en `~/.config/orquestar-agentes/config` como `LABCRON_KEY`. Es tuya: no la subas a ningún repo.

**5. Comprobar** que todo funciona:

```bash
bash ~/.claude/skills/orquestar-agentes/scripts/labcron-llm.sh prueba
```

Debe mostrar ✔ en todo y `respuesta: OK`.

## Usarlo

No tienes que hacer nada más. Claude manda trabajo a `labcron` cuando los demás agentes se quedan sin cuota, o
cuando tú se lo pides ("usa labcron"). Si el router está apagado, el agente lo arranca solo. A mano:

```bash
bash ~/.claude/skills/orquestar-agentes/scripts/lanzar.sh labcron <ID>        # tarea en un repo
bash ~/.claude/skills/orquestar-agentes/scripts/consultar.sh labcron "<pregunta>"
```

Modelos (rutas del router): `labcron/auto:balanced` (por defecto: equilibra fiabilidad, velocidad e inteligencia), `auto:reliable`, `auto:fast`, `auto:smart` (el más capaz, pero se agota antes),
y `auto:coding` (un perfil que puedes crear en el panel). En un reintento, `+` sube al siguiente modo.

## Si se acaban los tokens de Claude

En el panel, sección **Orquestador** (http://localhost:3001/orquestador):

- **Suscripción Pro/Max:** elige la conversación que estabas haciendo y pulsa **Seguir con Labcron**. Se abre en una
  terminal nueva la **misma conversación, con todo su historial**, usando los modelos gratis del router. También puedes
  escribir en la carpeta del proyecto: `claude-labcron --continue`.
- **API key de Anthropic:** pega tu `sk-ant-…` y los modelos de Claude que usas, y pulsa **Activar Claude primero**.
  Desde entonces abre Claude Code con `claude-labcron`: responde Claude mientras haya saldo y, cuando se acaba, el
  router salta solo a los gratis en la misma petición, sin perder la conversación.

`claude-labcron` queda instalado como comando global (Git Bash, PowerShell y cmd) con `labcron-llm.sh instalar`,
`configurar` o `comando`. Los modelos gratis piensan peor que Claude: úsalos para terminar lo que estabas haciendo.

## Comandos

| Comando (`labcron-llm.sh ...`) | Qué hace |
|---|---|
| *(sin argumento)* | Estado: router, OpenCode, clave, modelos listos y qué falta |
| `instalar` | Todo lo del paso 1; se puede repetir sin problema |
| `reparar` | Reinstala el router desde cero y conserva tu cuenta, tus keys y tu base |
| `iniciar` / `detener` | Arranca o detiene el router (queda en segundo plano aunque cierres la terminal) |
| `panel` | Abre el panel (y arranca el router si hace falta) |
| `clave <clave>` | Guarda la clave unificada (la comprueba antes) |
| `prueba` | Estado y una llamada real al router |
| `actualizar` | Trae la última versión del router, la compila y lo reinicia |
| `configurar` | Agrega el proveedor `labcron` a OpenCode e instala el comando `claude-labcron` |
| `comando` | Instala solo el comando global `claude-labcron` |

Config opcional en `~/.config/orquestar-agentes/config`: `LABCRON_URL` (por defecto `http://localhost:3001`),
`LABCRON_LLM_DIR` (por defecto `~/labcron-llmapi`), `LABCRON_LLM_REPO`, `LABCRON_MODELO` y `LABCRON_ESCALA`.

`labcron-llm.sh desinstalar` apaga el router, guarda la cuenta, las keys, la base, la configuración personal y las consultas en `~/Labcron-respaldo-<fecha>/`, y quita el router y sus archivos locales. Para restaurar, reinstala y detén el router antes de copiar `router/.env` y `router/data` del respaldo a `~/labcron-llmapi/.env` y `~/labcron-llmapi/server/data`. Después arráncalo. Conserva juntos `.env` y la base porque `.env` contiene la clave que descifra las keys.

## Problemas

- **Pantalla en blanco en el panel**: pulsa **Ctrl + Shift + R** (o el botón *Recargar* del aviso que aparece a los
  10 s). Si sigue, corre `labcron-llm.sh`: si marca "el panel no carga", corre `labcron-llm.sh actualizar`.
- **"0 modelos listos"**: no agregaste keys de proveedores, o todas están en enfriamiento. Agrega más en Keys.
- **"rechaza la clave"**: copia otra vez la clave unificada (no la licencia `fla_...`) y guárdala con `clave`.
- **No arranca**: revisa `~/labcron-llmapi/labcron.log.err`. Si el puerto 3001 está ocupado, cambia `PORT` en
  `~/labcron-llmapi/.env` y `LABCRON_URL` en tu config, y luego `labcron-llm.sh configurar`.
- **Windows muestra "ERROR: El sistema no ha podido encontrar la clave... del Registro"** al arrancar: es la
  detección de proxy de Windows y no afecta al router.
