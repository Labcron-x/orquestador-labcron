# ORQ1 — Vigilante por agente: el local no se corta mientras Strata avance; cuota solo en errores

**Contexto:** el vigilante (`vigilar_agente` en `scripts/comun.sh`) trata igual a todos los agentes: corta si el
registro no crece en `ORQ_VIGILAR_SEG × ORQ_VIGILAR_CICLOS` (300 s × 2) o si en el registro aparece una frase de
cuota (`patron`). Dos problemas medidos:
1. **Falsos positivos de cuota** (tres veces): el agente lee un archivo o una página que contiene «limit_exceeded» o
   «quota reached» (p. ej. un ESTADO.md o el código de un router) y el vigilante lo corta aunque está sano.
2. **El agente `local`** (`agentes/local.sh`: OpenCode → Strata, modelo en la GPU de la PC, una petición a la vez)
   puede pasar más de 10 min sin escribir en el registro mientras Strata lee un prompt largo (~80-110 tokens/s) o
   piensa. No tiene cuota. El vigilante lo corta estando sano.

**Archivos permitidos:** `scripts/comun.sh`, `scripts/extraer.js`, `agentes/local.sh`, `scripts/pruebas.sh`,
`SKILL.md`, `ORQUESTACION.md`, `config.ejemplo`, `docs/agentes/reportes/ORQ1.md`. Nada fuera de aquí.
**Agente / modelo:** codex · @high
**Modo:** escritura

## Objetivo

1. **Cuota solo en errores** (todos los agentes): el `patron` de cuota debe contar solo si aparece en un error que
   reporta el CLI o el proveedor, no en lo que el agente lee o en la salida de sus herramientas. Debe seguir
   detectando: líneas de texto plano (stderr) y eventos JSON de error de OpenCode (`"type":"error"`), Codex
   (`"type":"error"`, `turn.failed`), Gemini CLI / Claude (`"type":"result"` con error o `is_error`), agy. No debe
   detectar: el contenido de herramientas (OpenCode `"type":"tool_use"` con `state.output`, Codex
   `command_execution`/`aggregated_output`, `tool_result`, `function_call_output`) ni el texto de respuesta del
   modelo. Mira cómo `scripts/extraer.js` ya entiende estos formatos y reutilízalo (p. ej. un modo
   `--bloqueo <desde>` que imprime la frase encontrada solo en errores). Revisa cada 15 s como hoy (un `node` cada
   15 s está bien).
2. **Ganchos por adaptador**, opcionales, que define el archivo de `agentes/<nombre>.sh` y `cargar_agente` limpia
   antes de cargar otro (así `reintentar.sh` con otro agente no hereda los del anterior):
   - `VIGILAR_CUOTA=0` → no buscar frases de cuota (por defecto 1).
   - función `agente_vivo` → cuando el registro no creció en una revisión, el vigilante la llama; si devuelve 0, esa
     revisión cuenta como actividad (no suma a `quietos`).
   - `VIGILAR_MAX_MIN` → tope total de minutos; al pasarlo, corta con motivo «tiempo máximo (N min)». Vacío = sin tope.
3. **`agentes/local.sh`**:
   - `VIGILAR_CUOTA=0`, `VIGILAR_MAX_MIN=${LOCAL_VIGILAR_MAX_MIN:-120}`.
   - `agente_vivo`: consulta `GET <url>/metrics` de Strata con `Authorization: Bearer <clave>` (curl `-m 5`). El
     vigilante corre en el shell padre, NO en el subshell donde `local_listo` exporta `STRATA_KEY`/`STRATA_BASE_URL`:
     obtén url y clave igual que `local_listo` (`STRATA_URL`/`STRATA_KEY` del config o `strata_arranque port|api_key`).
     El JSON trae `live: { state, prompt_read, generated, elapsed_s, ... }` (`state` es `idle` cuando no atiende nada).
     Está vivo si `state` no es `idle` y el avance (`prompt_read`, `generated`, `elapsed_s`) cambió desde la llamada
     anterior (guárdalo en una variable global del shell). Si Strata no responde o está `idle` → no vivo. Nunca
     imprimas la clave.
   - Razonamiento por defecto `low` en lugar de `off` (`${LOCAL_RAZONAMIENTO:-low}`), con el muestreo de razonamiento
     (`temperature 1.0, top_p 0.95, top_k 20, presence_penalty 0`) para todo lo que no sea `off`. Ajusta los
     comentarios (medido: con `low` cada paso chico tardó 5 min; con `high` el modelo pensaba miles de tokens).
4. **Documentación** (corta):
   - `SKILL.md`, en el párrafo del vigilante: el agente `local` no se corta mientras Strata avance (tope
     `LOCAL_VIGILAR_MAX_MIN`, 120 min) y las frases de cuota solo cuentan en errores.
   - `SKILL.md`, en «Repartir», una línea: al agente `local` solo tareas chicas: 1-2 archivos chicos (<~20 KB en total),
     con las líneas a tocar y lo que necesita de otros archivos escrito en la tarea, la orden de no explorar ni abrir
     otros archivos y una verificación acotada (solo la prueba o el lint del archivo, no la suite). Si es más grande,
     se parte en pasos o va a otro agente.
   - `ORQUESTACION.md`: la fila de `local` (razonamiento `low` por defecto, vigilante por avance de Strata).
   - `config.ejemplo`: `LOCAL_RAZONAMIENTO` (off|low|high|xhigh, por defecto low) y `LOCAL_VIGILAR_MAX_MIN`.
5. **Pruebas** en `scripts/pruebas.sh` (sin agentes reales, como las que ya hay alrededor de la línea 74):
   - una herramienta que leyó un archivo con «limit_exceeded» (evento OpenCode `tool_use`) → NO corta;
   - un evento de error de OpenCode con «quota exceeded» → corta con «bloqueo conocido»;
   - una línea de texto plano «RESOURCE_EXHAUSTED» → corta;
   - `VIGILAR_CUOTA=0` con una línea de error de cuota → no corta por cuota;
   - `agente_vivo` que devuelve 0 con el registro quieto → no corta por inactividad; que devuelve 1 → corta;
   - `VIGILAR_MAX_MIN` vencido → corta con «tiempo máximo».
   Usa `ORQ_VIGILAR_SEG` chico para que las pruebas duren segundos.

## Contrato (no cambiarlo)

Nombres `VIGILAR_CUOTA`, `agente_vivo`, `VIGILAR_MAX_MIN`, `LOCAL_VIGILAR_MAX_MIN`, `LOCAL_RAZONAMIENTO`. La firma de
`vigilar_agente <pid> <registro> [bytes previos]` y el texto «ALERTA: agente colgado (<motivo>). Detenido por el
vigilante.» no cambian (otros scripts lo buscan).

## Mínimo código (Ponytail)

Toma la primera opción que funcione completa: ¿hace falta? → ¿ya existe en el repo? → librería estándar o de la
plataforma → una línea clara → el mínimo código. Nada de opciones no pedidas; nunca recortes validación, manejo de
errores ni seguridad. En el reporte, una línea con lo que omitiste.

## Criterios de aceptación

- [ ] Leer un archivo con frases de cuota ya no corta a ningún agente; un error real de cuota sí.
- [ ] El agente `local` no se corta mientras Strata avance; sí si Strata está quieto o pasa el tope.
- [ ] Los demás agentes se comportan igual que antes (10 min sin actividad).
- [ ] `bash scripts/verificar.sh` y `bash scripts/pruebas.sh` pasan.

## Verificación (córrela y pega las últimas líneas en el reporte)

```bash
bash scripts/verificar.sh
bash scripts/pruebas.sh
```

## Reporte

`docs/agentes/reportes/ORQ1.md`: resumen, archivos tocados, salida de la verificación, dudas.
