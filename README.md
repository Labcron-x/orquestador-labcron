<div align="center">

<img src="assets/banner.png" alt="Orquestador + Labcron Router LLM" width="100%">

# Orquestador + Labcron Router LLM

### Varias IAs trabajando para ti, con Claude como jefe de proyecto.

**Tú pides el resultado en español. Claude lo divide, se lo reparte a varias IAs que trabajan a la vez, revisa lo que entregan y te lo devuelve terminado.**
Además, el **Labcron Router LLM** suma la cuota gratis de decenas de proveedores y el instalador de Windows deja todo listo con el ícono **Labcron** en el Escritorio.

![Plataformas](https://img.shields.io/badge/Windows%20%7C%20macOS%20%7C%20Linux-374151)
![Tokens gratis](https://img.shields.io/badge/%2B1.000%20millones-tokens%20gratis%2Fmes-16a34a)
![Claude Code](https://img.shields.io/badge/Claude%20Code-skill-7c3aed)

[![Descargar para Windows](https://img.shields.io/badge/⬇_Descargar_para_Windows-Labcron--Setup.exe-16a34a?style=for-the-badge&logo=windows)](https://github.com/Labcron-x/orquestador-labcron/releases/latest/download/Labcron-Setup.exe)

[**Instalar**](#instalación) · [Qué incluye](#qué-incluye-todo-en-uno) · [Orquestadores](#orquestadores) · [Skills](#skills) · [Strata](#strata) · [REA](#rea) · [Cómo funciona](#cómo-funciona) · [English](README.en.md)

</div>

---

## El problema → la solución

Trabajar con una sola IA tiene tres frenos conocidos:

- **La cuota se acaba.** Justo cuando más la necesitas, te deja esperando.
- **Una sola IA lo hace todo.** Avanza paso a paso, sin ayuda, y tarda.
- **Gastas tokens caros en lo rutinario.** Lo de todos los días no necesita el modelo más potente.

Labcron los resuelve: **Claude piensa, reparte y valida**, las tareas se hacen entre varias IAs en paralelo y el router aporta cuota gratis de decenas de proveedores. Tú solo pides y apruebas.

| Sin Labcron | Con Labcron |
|---|---|
| Una sola IA hace todo, paso a paso | **Varias IAs trabajan a la vez**, cada una en su propia copia del proyecto |
| Se acaba la cuota y te quedas esperando | **No te quedas sin IA:** si un proveedor se agota, el router salta a otro de la cuota gratis |
| Gastas los tokens caros de Claude en trabajo rutinario | **Claude solo piensa y revisa.** El trabajo pesado lo hacen agentes gratuitos o más baratos |
| Tienes que revisar todo tú | **Claude valida cada entrega** antes de integrarla: pruebas, cambios y reportes |
| Miedo a que la IA rompa algo o publique sin permiso | **Seguro por diseño:** los agentes no pueden subir código ni publicar, y las revisiones corren en solo lectura |

## Qué incluye (todo en uno)

| 🤖 **Orquestador** | 🔀 **Labcron Router LLM** |
|---|---|
| Claude como jefe que divide, reparte y valida. | Más de 1.000 millones de tokens gratis al mes, y crece con cada key de tu equipo. |
| Varias IAs en paralelo, cada una en su copia. | 46 proveedores y 438 modelos gratuitos. |
| Resultado completo, no piezas sueltas. | Un solo `/v1` compatible con OpenAI, con tus keys cifradas. |
| 🧠 **Modelos locales (Strata)** | 🎨 **Skills de marketing** |
| Corre modelos en tu GPU, sin cuota ni internet. | Posts y anuncios para Facebook e Instagram. |
| Ideal para pruebas y tareas chicas. | Videos verticales para TikTok, Reels y Stories. |
| Se enciende desde el panel cuando lo necesitas. | Noticias verificadas con SEO para tu web y redes. |

<!-- CAPTURA: docs/img/panel-modelos.png -->



<a id="orquestadores"></a>
## 🧭 Dos orquestadores: Claude y Codex

Elige quién lidera el equipo: ambos reparten trabajo entre varios agentes en paralelo y conviven en la misma máquina sin tocarse.

| | Claude (orquestar-agentes) | Codex (orquestar-codex / orq-code) |
|---|---|---|
| **Quién es el jefe** | Claude (Claude Code) piensa, reparte, valida e integra | Codex piensa, reparte, valida e integra |
| **Cómo se usa** | Skill `orquestar-agentes` con `/orquestar-agentes ...` en Claude Code | Skill `orquestar-codex` (orq-code) con `$orquestar-codex ...` en Codex |
| **Agentes que reparte** | agy, OpenCode, Gemini CLI, Labcron y más | agy, OpenCode, Gemini CLI y Labcron LLM |
| **Conviene si...** | Tienes plan de Claude (Pro o superior) | Tienes plan de ChatGPT / prefieres Codex como jefe |

- **El instalador de Windows instala ambos** (`orquestar-agentes` y `orq-code`), listos para usar.
- **Conviven sin tocarse:** cada uno tiene su propia config; puedes usar los dos en la misma máquina.
- **Mismo modelo de trabajo:** el jefe piensa, reparte, valida e integra; los agentes trabajan en paralelo, cada uno en su copia, y **nada se publica sin tu aprobación**.

Ejemplos: `/orquestar-agentes Agrega el login con Google y sus pruebas` · `$orquestar-codex Corrige el error del carrito y agrega su prueba`

<a id="skills"></a>
## 🎨 Skills: marketing y +500 más

Crea piezas de marketing con la línea gráfica de tu proyecto y suma el catálogo del panel para instalar más.

- **Posts y anuncios** (Facebook e Instagram): de una referencia a piezas con tu marca en Figma, exportadas a PNG con caption y UTM.
- **Videos verticales** (TikTok, Reels y Stories): guion de 15-20 s, escenas animadas y montaje a MP4 con el texto por red.
- **Noticias verificadas con SEO**: busca en fuentes confiables, confirma cada dato con fuentes oficiales y deja el texto listo para la web y redes, con portada.
- **Nada se publica sin tu aprobación:** Claude decide y valida; los agentes buscan, redactan y preparan.
- **Catálogo del panel:** «+500 skills, comandos y agentes» (332 skills, 99 comandos y 72 agentes listos para instalar en tus agentes desde la página Skills del panel).

Ejemplo: `/orquestar-agentes Prepara 3 anuncios para Instagram de mi tienda con su UTM`

**Cómo activarlo**
1. Instala las skills: `bash ~/.claude/skills/orquestar-agentes/scripts/instalar-skills.sh` (el instalador ya las copia).
2. Para los posts o videos, crea `docs/marketing/linea-grafica.md` en tu proyecto desde la plantilla de la skill y completa tu marca.
3. Para más skills, abre la página **Skills** del panel e instala las que necesites.


<a id="strata"></a>
## 🧠 Modelos locales con Strata

IA en tu propia GPU: sin cuota, sin internet y privado. **Qwen4-35B-A3B (35B, MoE) trabaja como un agente más del equipo que orquesta Claude** (el agente `local`).

- **Corre Qwen4-35B-A3B (35B, MoE) en tarjetas gráficas desde 6 GB**: paquete **Compact, Balanced o Ultra** y el panel marca el recomendado para tu PC y si cabe.
- **Sin cuota ni conexión:** los modelos corren en tu PC; la primera descarga es de 23 a 40 GB (solo la primera vez).
- **Privado:** lo que pides se queda en tu equipo.
- **Se instala sin permisos de administrador**, elige solo un disco con espacio y se enciende desde el panel (Modelos locales), con botón de encendido y **Monitor de Strata** para verlo trabajar.
- **El orquestador lo usa como agente `local`** para tareas chicas y pruebas, directo desde tu tarjeta gráfica (sin router). Honesto: más lento que la nube y atiende una tarea a la vez.
- **Solo Windows x64** (por ahora).

Ejemplo: `/orquestar-agentes resume este README` (con el agente `local` activo en la prioridad del orquestador).

**Cómo activarlo**
1. Abre el panel en **Modelos locales** y descarga/enciende Strata (elige paquete; la primera descarga es de 23 a 40 GB).
2. En **Orquestador → Prioridad de agentes** activa el agente `local` y elige el razonamiento (Bajo recomendado).
3. Pide una tarea chica; si necesitas velocidad o tareas grandes, usa los agentes de la nube.

<a id="rea"></a>
## 🔬 REA · Ingeniería inversa (opcional)

Analiza binarios y aplicaciones con tus agentes de IA, incluso empaquetados `.asar`.

- **Analiza binarios y aplicaciones** (incluidos `.asar`) desde la página `/rea` del panel o como herramientas para tus agentes.
- **~270 herramientas** para ingeniería inversa disponibles para los agentes cuando el módulo está encendido.
- **Viene apagado por defecto:** solo atiende pedidos locales y, al apagarlo, REA se detiene.
- **Se compila aparte:** `npm run rea:build` (pide Node `^22.23.4 || ^24.22.1 || >=26.12.1`). No va en Docker ni en la app de escritorio.
- **Suma ~270 herramientas al contexto** de cada agente conectado, por eso es opcional.

> **Aviso:** Úsalo con apps y binarios propios o que tengas permiso de analizar. REA es de [morluto](https://github.com/morluto/rea), licencia MIT.

Ejemplo: `/orquestar-agentes analiza el .asar de mi app y dime qué hace su proceso principal`

**Cómo activarlo**
1. En la carpeta del router compila la copia incluida: `cd ~/labcron-llmapi` y luego `npm run rea:build`.
2. Abre `/rea` en el panel y enciende el interruptor MCP (solo local).
3. Pide un análisis; apágalo cuando termines para liberar el contexto de los agentes.

## Cómo funciona

```mermaid
flowchart LR
    A[Tú pides el resultado] --> B[Claude divide y reparte]
    B --> C[Agentes en paralelo<br/>agy, OpenCode, Codex...]
    C --> D[Modelos de:<br/>Labcron Router LLM · 46 proveedores gratis<br/>Strata · tu GPU<br/>tu plan · Google/ChatGPT]
    D --> E[Claude revisa e integra]
    E --> F[Resultado terminado]
```

1. **Pides el resultado** en español, con `/orquestar-agentes`.
2. **Claude divide** el trabajo en tareas y elige el agente para cada una.
3. **Las IAs trabajan en paralelo**, cada una en su copia, con su propio plan, el Labcron Router LLM o Strata.
4. **Claude revisa e integra** lo que entregan y te avisa cuando está listo.

<!-- CAPTURA: docs/img/orquestador-en-accion.png -->

## Instalación

### Windows desde cero

No hace falta saber programar. Si es tu primera vez:

1. **Descarga** [`Labcron-Setup.exe`](https://github.com/Labcron-x/orquestador-labcron/releases/latest/download/Labcron-Setup.exe).
2. **Ábrelo con doble clic.** No pide permisos de administrador.
   > [!NOTE]
   > El instalador aún no tiene firma digital, así que Windows puede mostrar «Windows protegió su PC»: haz clic en **Más información → Ejecutar de todas formas**. Es normal en programas nuevos sin firma.
3. **Elige Instalar** y sigue el avance «Paso N de 11» (✓ listo, ↓ instalando, ↑ hay versión nueva, ✗ falta y qué hacer).
4. **Busca el ícono Labcron** en el Escritorio y en el menú Inicio. Doble clic: arranca el router y abre el panel en tu navegador.
5. **Crea tu cuenta** en el panel y agrega tus keys (siguiente apartado).

Para actualizar, vuelve a correr [`Labcron-Setup.exe`](https://github.com/Labcron-x/orquestador-labcron/releases/latest/download/Labcron-Setup.exe): actualiza lo que ya tenías.

<details>
<summary>¿Prefieres la terminal?</summary>

Abre **PowerShell** y pega:

```powershell
irm https://raw.githubusercontent.com/Labcron-x/orquestador-labcron/main/instalar.ps1 | iex
```

¿Prefieres doble clic? Baja [`Instalar-Labcron.cmd`](Instalar-Labcron.cmd) junto con [`instalar.ps1`](instalar.ps1) en la misma carpeta y ejecuta el `.cmd`.

</details>

> ¿Algo falla? Marca **Reparar** en [`Labcron-Setup.exe`](https://github.com/Labcron-x/orquestador-labcron/releases/latest/download/Labcron-Setup.exe) o corre `Instalar-Labcron.cmd -Reparar`. Puedes volver a correr el instalador cuando quieras: completa lo que falte y actualiza el resto.

Para quitarlo: marca **Desinstalar Labcron** en [`Labcron-Setup.exe`](https://github.com/Labcron-x/orquestador-labcron/releases/latest/download/Labcron-Setup.exe) o corre `Instalar-Labcron.cmd -Desinstalar` y escribe `SI`. Tu cuenta, keys y base quedan respaldadas en `Labcron-respaldo-<fecha>` en tu carpeta de usuario.

### Ya uso Claude Code

Dos comandos en tu terminal:

```bash
git clone https://github.com/Labcron-x/orquestador-labcron.git ~/.claude/skills/orquestar-agentes
bash ~/.claude/skills/orquestar-agentes/instalar.sh
```

### Activar Labcron Router LLM

El instalador ya deja el router corriendo en http://localhost:3001. Solo falta lo que pide cuenta:

1. En el panel, **crea tu cuenta local** y en **Keys** agrega keys gratis de proveedores (Groq, Cerebras, Google AI Studio, OpenRouter, Mistral, NVIDIA...).

   > 👥 **¿Trabajas en equipo?** Cada persona puede agregar su propia key del mismo proveedor: el panel suma la cuota
   > de todas y reparte las peticiones entre ellas. Más personas, más tokens para todos. Usa solo keys de cuentas
   > propias de cada integrante: los proveedores no permiten varias cuentas gratis de una misma persona.

2. **Copia la clave unificada** y guárdala:
   ```bash
   bash ~/.claude/skills/orquestar-agentes/scripts/labcron-llm.sh clave <clave>
   ```
3. **Comprueba** que responde:
   ```bash
   bash ~/.claude/skills/orquestar-agentes/scripts/labcron-llm.sh prueba
   ```

¿Se acabó la cuota de Claude a mitad de una conversación? En el panel, **Orquestador → Seguir con Labcron** continúa la misma charla con modelos gratis, con todo el historial.

### ✅ Comprueba que funciona

En Claude Code, pide algo chico:

```
/orquestar-agentes Crea un archivo saludo.txt que diga "Hola desde Labcron"
```

Deberías ver a Claude repartir la tarea, a un agente hacerla y el archivo `saludo.txt` creado al final.

## Ejemplos de uso

Pídelo en español dentro de Claude Code:

- **Código:** `/orquestar-agentes Agrega el login con Google y sus pruebas` → función implementada y probada.
- **Revisión:** `/orquestar-agentes Revisa el último cambio del carrito` → hallazgos con archivo y línea, sin tocar nada.
- **Web:** `/orquestar-agentes Revisa en móvil que el inicio no tenga errores de consola` → capturas y errores de red.
- **Documento:** `/orquestar-agentes Arma un Excel de ventas por mes y un resumen en Word` → dos archivos listos.
- **Marketing:** `/orquestar-agentes Prepara 3 anuncios para Instagram de mi tienda con su UTM` → piezas y textos por red.
- **Investigación:** `/orquestar-agentes Compara tres pasarelas de pago para mi país` → comparación con fuentes.

## Agentes incluidos

| Agente | Para qué es fuerte | Costo |
|---|---|---|
| **agy** (Antigravity) | Código, UI y navegador | Tu cuenta de Google (gratis) |
| **OpenCode** | Comandos libres, pruebas, documentos e investigación | Gratis con modelos `opencode/*` |
| **Gemini CLI** | Contexto largo, reemplazo de agy | Gratis con cuenta de Google |
| **Labcron** | Respaldo cuando los demás se quedan sin cuota | Gratis con keys de proveedores |
| **Codex** | Tareas complejas, depuración difícil y revisiones delicadas | Tu plan de ChatGPT |
| **Strata** (`local`) | Pruebas y tareas chicas sin cuota ni internet | Gratis, en tu GPU |

## Seguridad y control

- **Nada se publica sin tu aprobación.** Los agentes preparan; tú decides qué sale.
- **Sin push:** cada agente trabaja en su propia copia con el push bloqueado, y Claude revisa el diff antes de integrar.
- **Modo lectura:** las revisiones e investigaciones corren en solo lectura real; si algo cambia, el resumen lo marca con alerta.
- **Tu contraseña no pasa por la IA:** inicias sesión tú en la ventana que abre Claude, con un perfil aparte que se borra al cerrarla.
- **Keys cifradas:** el router guarda las keys con AES-256-GCM y tus programas solo ven una clave unificada.

## Preguntas frecuentes

<details>
<summary>¿Es gratis?</summary>

El orquestador y sus skills son gratis. Claude Code requiere tu plan de Claude. El router suma la cuota gratis de los proveedores para los que agregues keys. Codex usa tu plan de ChatGPT; puedes seguir con modelos gratis desde el panel.
</details>

<details>
<summary>¿Necesito Claude de pago?</summary>

Sí: Claude Code necesita un plan de Claude (Pro o superior) o una API key de Anthropic. Si se acaba la cuota a mitad de una conversación, **Seguir con Labcron** la continúa con modelos gratis; con API key, **Claude primero** usa Claude mientras haya saldo y luego pasa a gratis.
</details>

<details>
<summary>¿Qué pasa si se acaba la cuota?</summary>

El router cambia de proveedor cuando uno se agota; si todos llegan a su límite, espera al reinicio de cuota o agrega keys de más proveedores. Para una conversación de Claude, usa **Seguir con Labcron**.
</details>

<details>
<summary>¿Funciona sin internet?</summary>

Para trabajar sin cuota ni conexión están los modelos locales de **Strata**, que corren en tu GPU. El resto de agentes y proveedores necesita internet.
</details>

<details>
<summary>¿Qué pasa con mis datos?</summary>

El router es local y para una sola persona: tus keys quedan cifradas en tu PC y las peticiones van directo a los proveedores que activaste. Revisa los términos de cada proveedor, porque algunos niveles gratuitos usan datos para entrenar.
</details>

<details>
<summary>¿Funciona en Mac o Linux?</summary>

Sí. En Windows usa Git Bash; en macOS y Linux, bash. El instalador gráfico ([`Labcron-Setup.exe`](https://github.com/Labcron-x/orquestador-labcron/releases/latest/download/Labcron-Setup.exe)) y `Instalar-Labcron.cmd` son solo para Windows, pero el resto se instala con `instalar.sh`.
</details>

<details>
<summary>¿Puedo agregar otro agente?</summary>

Sí. Crea un adaptador en `agentes/<nombre>.sh` copiando uno existente. El detalle está en [ORQUESTACION.md](ORQUESTACION.md).
</details>

<details>
<summary>¿Tengo que saber programar para instalarlo?</summary>

No. En Windows basta con descargar [`Labcron-Setup.exe`](https://github.com/Labcron-x/orquestador-labcron/releases/latest/download/Labcron-Setup.exe) y abrirlo con doble clic; el instalador muestra qué falta en cada paso.
</details>

## Documentación avanzada

- **Comandos:** entrada única `orq.sh` para iniciar sesión, lanzar, integrar y consultar. Tabla completa en [ORQUESTACION.md](ORQUESTACION.md).
- **Personalizar:** qué agente hace cada función, modelos y permisos en `~/.config/orquestar-agentes/config`. Detalle en [ORQUESTACION.md](ORQUESTACION.md).
- **Estructura:** `SKILL.md`, `ORQUESTACION.md`, `agentes/`, `scripts/`, `plantillas/`, `guias/` y `skills/`. Detalle en [ORQUESTACION.md](ORQUESTACION.md).
- **Consumo (telemetría):** tokens, costos y tiempos por agente con `scripts/consumo.sh`. Detalle en [ORQUESTACION.md](ORQUESTACION.md).
- **Ahorro de tokens:** arranque en una llamada, contexto corto y conectores apagados. Detalle en [ORQUESTACION.md](ORQUESTACION.md).

Guías y repos:

- [ORQUESTACION.md](ORQUESTACION.md) — referencia de agentes, modelos, scripts y tipos de tarea.
- [guias/labcron-llm.md](guias/labcron-llm.md) — guía completa del router.
- [skills/README.md](skills/README.md) — las skills de marketing del equipo.
- [Repositorio del router](https://github.com/Labcron-x/labcron-llmapi) — instalación, API y mantenimiento.

## Créditos y licencia

El orquestador se basa en `claude-orquestador`. El modo lectura, el consumo y el trabajo en segundo plano vienen de [orquestar-codex](https://github.com/Labcron-x/orquestar-codex), inspirados en parte en [delegate-skills](https://github.com/amElnagdy/delegate-skills) (MIT, Ahmed Mohammed).


### Contribuir

Todo cambio entra por PR a `main` y lo valida el CI en GitHub Actions (secretos, scripts, pruebas y estructura). Ver [CONTRIBUIR.md](CONTRIBUIR.md).
